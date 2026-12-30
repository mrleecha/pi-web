# pi-web Docker image

Debian Trixie + Node.js 26 image for [pi-web](https://github.com/agegr/pi-web), published to GitHub Container Registry as multi-arch (`linux/amd64`, `linux/arm64`):

```
ghcr.io/mrleecha/pi-web:latest
```

The image includes `bash`, `bash-completion`, `bat`, `ca-certificates`, `curl`, `eza`, `gettext`, `git`, `jq`, `lsof`, `net-tools`, `openssh-client`, `procps`, `python3`, `ripgrep`, `sudo`, `vim`, and `wget`, plus the latest pi-web npm release. The `node` user has passwordless sudo.

## Run with Compose

Create the host directory that will be bind-mounted to `/home/node`, then start the service:

```sh
mkdir -p pi-home
chmod 700 pi-home
cp .env.example .env
# optionally set PI_WEB_PASSWORD in .env
docker compose up -d
```

Open <http://127.0.0.1:30141> (or the `PORT` you configured).

### PUID / PGID

The entrypoint starts as root only long enough to set the container's `node` user to `PUID`/`PGID` (default `1000:1000`) and then drops privileges to `node` before starting pi-web.

- **Linux host (bind mount)**: file ownership uses real numeric UID/GID. Set `PUID`/`PGID` to match the owner of the host directory, for example `PUID=1001` and `PGID=1001`, and make the host directory owned by that UID/GID.
- **OrbStack / macOS**: OrbStack dynamically maps bind-mount ownership, so leave `PUID=1000` and `PGID=1000` (do not set macOS `501:20`; GID 20 is used by `dialout` in Debian).
- Do not add `user:` to the Compose service; the entrypoint handles the UID/GID switch itself.

The container image's default user is `root` because the entrypoint needs to start as root; pi-web itself runs as `node`. To open a `node` shell manually:

```sh
docker compose exec -u node pi-web bash
```

## Bind mount behavior

`PI_WEB_HOME` (default `./pi-home`) is mounted at `/home/node`, so Pi Web configuration, credentials, sessions, skills and working files persist on the host and can be edited there directly.

On startup, the entrypoint:

- creates missing `.pi/agent`, `.agents/skills` and `pi-cwd` directories;
- copies missing skeleton files (such as `.bashrc` and `.profile`) on first run;
- never overwrites or deletes existing files in the host directory.

Use a dedicated directory rather than bind-mounting your real host `$HOME`. The directory contains sensitive data such as provider credentials and session history; keep it private and back it up appropriately.

## Shell aliases and completion

Interactive bash shells (including `docker compose exec -u node pi-web bash` and pi-web's web terminal) load `/etc/pi-web.bashrc` and `bash-completion`:

```sh
alias ls='eza -g --icons --git --group-directories-first'
alias ll='eza -glh --icons --git --group-directories-first'
alias l='eza -glah --icons --git --group-directories-first'
alias lt='eza --tree --level=2 --icons'
alias cat='batcat -pp'
```

## Environment variables

| Variable | Default | Notes |
| --- | --- | --- |
| `PI_WEB_PASSWORD` | unset | Optional browser login password. If exposed beyond localhost, set a strong password. |
| `PI_WEB_HOSTNAME` | `0.0.0.0` | Container listen address. |
| `PI_WEB_APP_NAME` | `Pi Web` | PWA / application name. |
| `PORT` | `30141` | Container listen port and host port mapped on `127.0.0.1`. |
| `PUID` | `1000` | UID assigned to the container's `node` user. |
| `PGID` | `1000` | GID assigned to the container's `node` user. |
| `PI_WEB_SKIP_VERSION_CHECK` | `1` | Fixed value in the image. |
| `PI_WEB_NO_OPEN` | `1` | Fixed value in the image. |

## Docker workflow

`.github/workflows/docker.yml` builds and pushes `ghcr.io/mrleecha/pi-web:latest` for `linux/amd64` and `linux/arm64` on pushes to `main` and on manual `workflow_dispatch`.

Each build resolves the latest pi-web npm release and passes the version as a build argument so Docker layer caching cannot keep a stale version.

## Local build and run

```sh
docker build -t pi-web:latest .
mkdir -p pi-home
docker run --rm -p 127.0.0.1:30141:30141 \
  -e PI_WEB_PASSWORD= \
  -v "$PWD/pi-home:/home/node" \
  pi-web:latest
```

To test passwordless sudo inside the container:

```sh
docker run --rm --user node --entrypoint sudo pi-web:latest -n whoami
```
