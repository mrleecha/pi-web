#!/bin/sh
set -eu

PUID="${PUID:-1000}"
PGID="${PGID:-1000}"
HOME="${HOME:-/home/node}"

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

    # Update image-owned home entries to the runtime UID/GID, but never cross
    # bind mounts (for example .pi/agent, pi-cwd or an optional .ssh mount).
    chown "$PUID:$PGID" "$HOME"
    for entry in "$HOME"/.[!.]* "$HOME"/*; do
        [ -e "$entry" ] || continue
        name="${entry##*/}"
        if [ "$name" = ".pi" ]; then
            chown "$PUID:$PGID" "$HOME/.pi"
            if [ -d "$HOME/.pi/agent" ] && ! mountpoint -q "$HOME/.pi/agent"; then
                chown -R "$PUID:$PGID" "$HOME/.pi/agent"
            fi
            continue
        fi
        if mountpoint -q "$entry" 2>/dev/null; then
            continue
        fi
        chown -R "$PUID:$PGID" "$entry"
    done

    exec setpriv --reuid="$PUID" --regid="$PGID" --init-groups -- "$0" "$@"
fi

if [ ! -d "$HOME" ]; then
    echo "ERROR: HOME directory $HOME does not exist." >&2
    exit 1
fi

if [ ! -w "$HOME" ]; then
    echo "ERROR: HOME directory $HOME is not writable by uid $(id -u)." >&2
    exit 1
fi

for dir in "$HOME/.pi/agent" "$HOME/pi-cwd"; do
    if [ ! -d "$dir" ]; then
        mkdir -p "$dir" || {
            echo "ERROR: could not create directory $dir." >&2
            exit 1
        }
    fi
    if [ ! -w "$dir" ]; then
        echo "ERROR: directory $dir is not writable by uid $(id -u)." >&2
        echo "On Linux, make the bind-mounted host directory owned by PUID:PGID (default 1000:1000), or set PUID/PGID to match its owner." >&2
        echo "On OrbStack/macOS, leave PUID/PGID at their defaults (1000:1000)." >&2
        exit 1
    fi
done

exec "$@"
