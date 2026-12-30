# pi-web Docker image

Debian Trixie + Node.js 26 image for [pi-web](https://github.com/agegr/pi-web), published to GitHub Container Registry as multi-arch (`linux/amd64`, `linux/arm64`):

```
ghcr.io/mrleecha/pi-web:latest
```

The image includes `bash`, `ca-certificates`, `curl`, `gettext`, `git`, `gh`, `iproute2`, `iputils-ping`, `jq`, `lsof`, `net-tools`, `openssh-client`, `procps`, `python3`, `ripgrep`, `sudo`, `vim`, and `wget`, plus the latest pi-web npm release. The `node` user has passwordless sudo.

An APT repository is configured for GitHub CLI (`https://cli.github.com/packages`), with `gh` installed from it.

## Run with Compose

Create the host directory that will be bind-mounted to `/home/node`, then start the service:

```sh
mkdir -p pi-home
chmod 700 pi-home
docker compose up -d
```

Open <http://127.0.0.1:30141>.

No `.env` file is required: `compose.yaml` contains no environment variables and runs the image with its built-in defaults (including port `30141`). To override an environment variable, either pass it with `docker run -e ...` or add an `environment:` section to `compose.yaml` yourself.

### PUID / PGID

The entrypoint starts as root only long enough to set the container's `node` user to `PUID`/`PGID` (default `1000:1000`) and then drops privileges to `node` before starting pi-web.

- **Linux host (bind mount)**: file ownership uses real numeric UID/GID. Set `PUID`/`PGID` to match the owner of the host directory (`pi-home`), for example `PUID=1001` and `PGID=1001`, and make the host directory owned by that UID/GID.
- **OrbStack / macOS**: OrbStack dynamically maps bind-mount ownership, so leave the defaults (`1000:1000`; do not set macOS `501:20`; GID 20 is used by `dialout` in Debian).
- `compose.yaml` does not declare environment variables; pass these with `docker run -e PUID=... -e PGID=...` or add an `environment:` block to `compose.yaml` if you need to override them with Compose.
- Do not add `user:` to the Compose service; the entrypoint handles the UID/GID switch itself.

The container image's default user is `root` because the entrypoint needs to start as root; pi-web itself runs as `node`. To open a `node` shell manually:

```sh
docker compose exec -u node pi-web bash
```

## Persistence: bind-mount the entire `$HOME`

`compose.yaml` bind-mounts the host directory `./pi-home` to `/home/node` (the container's `$HOME`), so all Pi Web/pi configuration, credentials, sessions, skills, SSH keys, dotfiles, and working files under `$HOME` persist on the host and can be edited there directly.

Initialization behavior:

- **First start with an empty host directory**: the entrypoint fills it from the image seed: basic shell dotfiles (`.bashrc`, `.profile`, `.bash_logout`), `.pi/agent`, and `pi-cwd`. pi-web/pi then write their runtime data there as you use the service.
- **Later starts / container upgrades or recreations**: if the host directory contains any meaningful content (any entry other than `.DS_Store`, `Thumbs.db`, or `lost+found`), initialization is skipped and existing content is used as-is. Existing files are never overwritten.
- To force re-initialization, start with an empty (or metadata-only) host directory; back up or move existing data first.
- The image does not pre-create `~/.agents/skills`; create it inside the host directory only if you use global Agent Skills.

Use a dedicated host directory, not your real host `$HOME`. The directory contains sensitive data such as provider credentials and session history; keep it private (`700`) and back it up appropriately.

To place existing Pi/pi-web configuration into a fresh deployment, copy the previous `~/.pi/agent` (and optionally `.bashrc`, `.ssh`, `.gitconfig`, `.agents/skills`, `pi-cwd`, etc.) into `pi-home` before starting the container; it will be detected as existing content and used without initialization.

When running with `docker run`, mount the host directory at `/home/node`:

```sh
mkdir -p pi-home
docker run --rm -p 127.0.0.1:30141:30141 \
  -v "$PWD/pi-home:/home/node" \
  ghcr.io/mrleecha/pi-web:latest
```

Other paths such as `~/.ssh`, `~/.gitconfig`, `~/.agents/skills`, or project files can simply live inside the host `pi-home` directory (or be bind-mounted separately if desired).

## PATH and `$HOME/.local/bin`

If `$HOME/.local/bin` exists (for example created in the host `pi-home` directory), it is added to `PATH`:

- For the main container process and non-interactive shells via the image's `PATH` environment variable, so pi-web, its terminal/agent shells, `bash -c`, `sh -c`, and `docker exec` child processes inherit it.
- For login shells via `/etc/profile.d/00-home-local-bin.sh` (which runs after Debian's `/etc/profile` sets its default PATH).
- For non-login interactive bash shells via `/etc/bash.bashrc`, which sources the same profile script.

The directory is not pre-created by the image. The helper avoids prepending a duplicate when the user's login profile (for example the Debian `.profile` snippet) already adds `$HOME/.local/bin`; existing host homes and pi-web's login-shell terminal therefore keep a single entry. `bash-completion` is not installed; no custom shell aliases are configured, and `ls` uses bash's default color setup from the Debian `.bashrc`.

## Environment variables

The container accepts pi-web-related environment variables plus `PUID` and `PGID`. Built-in defaults:

| Variable | Default | Notes |
| --- | --- | --- |
| `PI_WEB_PASSWORD` | empty | Optional browser login password. If exposed beyond localhost, set a strong password. |
| `PI_WEB_HOSTNAME` | `0.0.0.0` | Container listen address. |
| `PI_WEB_APP_NAME` | `Pi Web` | PWA / application name. |
| `PI_WEB_ALLOWED_HOSTS` | empty | Comma-separated extra hostnames accepted by pi-web (for example a reverse proxy hostname). |
| `PORT` | `30141` | Container listen port; with `compose.yaml` the host port mapping is also `30141` on `127.0.0.1`. |
| `PI_WEB_SKIP_VERSION_CHECK` | `1` | Disables pi-web's update check. |
| `PI_WEB_NO_OPEN` | `1` | Prevents pi-web from trying to open a browser. |
| `PUID` | `1000` | UID assigned to the container's `node` user. |
| `PGID` | `1000` | GID assigned to the container's `node` user. |

Other pi-web environment variables can also be passed through. To change the listening port with `docker run`, pass `-e PORT=<port>` and adjust the `-p` host mapping accordingly; with `compose.yaml`, edit the port mapping or use `docker run`.

## Docker workflow

`.github/workflows/docker.yml` builds and pushes `ghcr.io/mrleecha/pi-web:latest` for `linux/amd64` and `linux/arm64` on pushes to `main` and on manual `workflow_dispatch`.

Each build resolves the latest pi-web npm release and passes the version as a build argument so Docker layer caching cannot keep a stale version.

## Local build and run

```sh
docker build -t pi-web:latest .
mkdir -p pi-home
docker run --rm -p 127.0.0.1:30141:30141 \
  -v "$PWD/pi-home:/home/node" \
  pi-web:latest
```

To test passwordless sudo inside the container:

```sh
docker run --rm --user node --entrypoint sudo pi-web:latest -n whoami
```
