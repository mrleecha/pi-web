#!/bin/sh
set -eu

PUID="${PUID:-1000}"
PGID="${PGID:-1000}"
HOME="${HOME:-/home/node}"
SEED_DIR="/opt/pi-web-home-seed"

case "$PUID" in
    ''|*[!0-9]*)
        echo "ERROR: PUID must be a positive integer (got '$PUID')." >&2
        exit 1
        ;;
esac
case "$PGID" in
    ''|*[!0-9]*)
        echo "ERROR: PGID must be a positive integer (got '$PGID')." >&2
        exit 1
        ;;
esac
if [ "$PUID" -lt 1 ] || [ "$PGID" -lt 1 ]; then
    echo "ERROR: PUID and PGID must be positive integers (got $PUID:$PGID)." >&2
    exit 1
fi

if [ "$(id -u)" -eq 0 ]; then
    node_uid="$(id -u node)"
    node_gid="$(id -g node)"

    if [ "$PUID" != "$node_uid" ]; then
        existing_user="$(getent passwd "$PUID" | cut -d: -f1 || true)"
        if [ -n "$existing_user" ] && [ "$existing_user" != "node" ]; then
            echo "ERROR: PUID $PUID is already used by user '$existing_user' inside the container." >&2
            exit 1
        fi
    fi

    group_mode="same"
    if [ "$PGID" != "$node_gid" ]; then
        existing_group="$(getent group "$PGID" | cut -d: -f1 || true)"
        if [ -n "$existing_group" ] && [ "$existing_group" != "node" ]; then
            group_mode="existing"
        else
            group_mode="rename"
        fi
    fi

    if [ "$PUID" != "$node_uid" ] || [ "$PGID" != "$node_gid" ]; then
        sed -i -E "s/^node:([^:]*):[0-9]+:[0-9]+:/node:\\1:${PUID}:${PGID}:/" /etc/passwd
    fi
    if [ "$group_mode" = "rename" ]; then
        sed -i -E "s/^node:([^:]*):[0-9]+:/node:\\1:${PGID}:/" /etc/group
    fi

    [ "$(id -u node)" = "$PUID" ] || { echo "ERROR: failed to set node UID to $PUID." >&2; exit 1; }
    [ "$(id -g node)" = "$PGID" ] || { echo "ERROR: failed to set node GID to $PGID." >&2; exit 1; }

    # Keep the image seed aligned with the runtime UID/GID. Never change the
    # ownership of a bind-mounted HOME directory; it belongs to the host.
    chown -R "$PUID:$PGID" "$SEED_DIR"
    if ! mountpoint -q "$HOME"; then
        chown -R "$PUID:$PGID" "$HOME"
    fi

    exec setpriv --reuid="$PUID" --regid="$PGID" --init-groups -- "$0" "$@"
fi

if [ ! -d "$HOME" ]; then
    echo "ERROR: HOME directory $HOME does not exist." >&2
    exit 1
fi

if [ ! -w "$HOME" ]; then
    echo "ERROR: HOME directory $HOME is not writable by uid $(id -u)." >&2
    echo "On Linux, make the bind-mounted host directory owned by PUID:PGID (default 1000:1000), or set PUID/PGID to match its owner." >&2
    echo "On OrbStack/macOS, leave PUID/PGID at their defaults (1000:1000)." >&2
    exit 1
fi

has_qualified_content() {
    for entry in "$HOME"/.[!.]* "$HOME"/*; do
        [ -e "$entry" ] || [ -L "$entry" ] || continue
        name="${entry##*/}"
        case "$name" in
            .DS_Store|Thumbs.db|lost+found)
                continue
                ;;
            *)
                return 0
                ;;
        esac
    done
    return 1
}

if ! has_qualified_content; then
    echo "[pi-web] HOME is empty; initializing it from the image seed."
    if [ -d "$SEED_DIR" ]; then
        for entry in "$SEED_DIR"/.[!.]* "$SEED_DIR"/*; do
            [ -e "$entry" ] || continue
            name="${entry##*/}"
            cp -a "$entry" "$HOME/$name"
        done
    fi
fi

for dir in "$HOME/.pi/agent" "$HOME/pi-cwd"; do
    if [ -e "$dir" ] && [ ! -w "$dir" ]; then
        echo "ERROR: directory $dir is not writable by uid $(id -u)." >&2
        echo "On Linux, make the bind-mounted host directory owned by PUID:PGID (default 1000:1000), or set PUID/PGID to match its owner." >&2
        exit 1
    fi
done

exec "$@"
