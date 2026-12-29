#!/bin/sh
set -eu

HOME="${HOME:-/home/node}"
SEED_DIR="/opt/pi-web-home-seed"

if [ ! -d "$HOME" ]; then
    echo "ERROR: HOME directory $HOME does not exist." >&2
    exit 1
fi

if [ ! -w "$HOME" ]; then
    echo "ERROR: HOME directory $HOME is not writable by uid $(id -u)." >&2
    echo "When bind-mounting a host directory, create it first and make it owned by UID 1000 (node), for example: sudo chown -R 1000:1000 <host-dir>" >&2
    exit 1
fi

if [ -d "$SEED_DIR" ]; then
    # Populate missing seed entries on first run. Never overwrite existing files.
    for entry in "$SEED_DIR"/.[!.]* "$SEED_DIR"/*; do
        [ -e "$entry" ] || continue
        name="${entry##*/}"
        if [ ! -e "$HOME/$name" ]; then
            cp -a "$entry" "$HOME/$name"
        fi
    done
fi

# Ensure runtime directories exist even if the directory already holds some
# (but not all) Pi Web state.
mkdir -p "$HOME/.pi/agent" "$HOME/.agents/skills" "$HOME/pi-cwd"

exec "$@"
