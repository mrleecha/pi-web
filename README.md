# pi-web Docker image

Debian Trixie + Node.js 26 image for [pi-web](https://github.com/agegr/pi-web), published to GitHub Container Registry as multi-arch (`linux/amd64`, `linux/arm64`):

```
ghcr.io/mrleecha/pi-web:latest
```

The image includes `bash`, `bash-completion`, `ca-certificates`, `curl`, `gettext`, `git`, `iproute2`, `iputils-ping`, `jq`, `lsof`, `net-tools`, `openssh-client`, `procps`, `python3`, `ripgrep`, `sudo`, `vim`, and `wget`, plus the latest pi-web npm release. The `node` user has passwordless sudo.

## Run with Compose

Create the host directories that are bind-mounted into the container, then start the service:

```sh
mkdir -p pi-home/agent pi-home/cwd
chmod 700 pi-home/agent pi-home/cwd
cp .env.example .env
# optionally set PI_WEB_PASSWORD in .env
docker compose up -d
```

Open <http://127.0.0.1:30141> (or the `PORT` you configured).

### PUID / PGID

The entrypoint starts as root only long enough to set the container's `node` user to `PUID`/`PGID` (default `1000:1000`) and then drops privileges to `node` before starting pi-web.

- **Linux host (bind mount)**: file ownership uses real numeric UID/GID. Set `PUID`/`PGID` to match the owner of the host directories (`pi-home/agent` and `pi-home/cwd`), for example `PUID=1001` and `PGID=1001`, and make the host directories owned by that UID/GID.
- **OrbStack / macOS**: OrbStack dynamically maps bind-mount ownership, so leave `PUID=1000` and `PGID=1000` (do not set macOS `501:20`; GID 20 is used by `dialout` in Debian).
- Do not add `user:` to the Compose service; the entrypoint handles the UID/GID switch itself.

The container image's default user is `root` because the entrypoint needs to start as root; pi-web itself runs as `node`. To open a `node` shell manually:

```sh
docker compose exec -u node pi-web bash
```

## Persistence with bind mounts

`compose.yaml` bind-mounts the two runtime paths that hold persistent pi-web data:

| Host path | Container path | Contents |
| --- | --- | --- |
| `./pi-home/agent` | `/home/node/.pi/agent` | Pi/pi-web configuration, credentials, sessions, extensions, MCP settings, and other agent-scoped state |
| `./pi-home/cwd` | `/home/node/pi-cwd` | Default new-session directories (`~/pi-cwd/YYYYMMDD`) and the starter project |

The host directories can start empty: the container writes data into them as pi-web/pi is used, and existing files in them are left untouched. Do not bind-mount your entire host `$HOME`; keep these directories dedicated because they contain sensitive credentials and session history.

When running with `docker run`, mount the same two paths explicitly:

```sh
mkdir -p pi-agent pi-cwd
docker run --rm -p 127.0.0.1:30141:30141 \
  -e PI_WEB_PASSWORD= \
  -v "$PWD/pi-agent:/home/node/.pi/agent" \
  -v "$PWD/pi-cwd:/home/node/pi-cwd" \
  ghcr.io/mrleecha/pi-web:latest
```

Additional host paths can be bind-mounted as needed, for example:

- `~/.ssh:/home/node/.ssh` — SSH keys and `known_hosts` for cloning private repositories (ensure the container user can read the private key and write `known_hosts` when needed; permissions should be `700` on the directory and `600` on private keys)
- `~/.gitconfig:/home/node/.gitconfig` — Git configuration
- `~/.agents/skills:/home/node/.agents/skills` — only if you use global Agent Skills; the image does not pre-create this directory
- A project directory mounted at the same absolute path inside the container, if sessions should use it directly

The image does not pre-create `~/.agents/skills`; pi-web and pi create runtime data on demand.

## Bash completion

`bash-completion` is installed and enabled for interactive bash shells. No custom aliases are installed; `ls` uses bash's default color setup from the Debian `.bashrc`.

## Environment variables

| Variable | Default | Notes |
| --- | --- | --- |
| `PI_WEB_PASSWORD` | unset | Optional browser login password. If exposed beyond localhost, set a strong password. |
| `PI_WEB_HOSTNAME` | `0.0.0.0` | Container listen address. |
| `PI_WEB_APP_NAME` | `Pi Web` | PWA / application name. |
| `PORT` | `30141` | Container listen port and host port mapped on `127.0.0.1`. |
| `PUID` | `1000` | UID assigned to the container's `node` user. |
| `PGID` | `1000` | GID assigned to the container's `node` user. |

## Docker workflow

`.github/workflows/docker.yml` builds and pushes `ghcr.io/mrleecha/pi-web:latest` for `linux/amd64` and `linux/arm64` on pushes to `main` and on manual `workflow_dispatch`.

Each build resolves the latest pi-web npm release and passes the version as a build argument so Docker layer caching cannot keep a stale version.

## Local build and run

```sh
docker build -t pi-web:latest .
mkdir -p pi-home/agent pi-home/cwd
docker run --rm -p 127.0.0.1:30141:30141 \
  -e PI_WEB_PASSWORD= \
  -v "$PWD/pi-home/agent:/home/node/.pi/agent" \
  -v "$PWD/pi-home/cwd:/home/node/pi-cwd" \
  pi-web:latest
```

To test passwordless sudo inside the container:

```sh
docker run --rm --user node --entrypoint sudo pi-web:latest -n whoami
```
