# pi-web Docker image

Debian Trixie + Node.js 26 image for [pi-web](https://github.com/agegr/pi-web), published to GitHub Container Registry as multi-arch (`linux/amd64`, `linux/arm64`):

```
ghcr.io/mrleecha/pi-web:latest
```

The image includes `bash`, `ca-certificates`, `git`, `openssh-client`, `curl`, `wget`, `gettext`, `gh`, `jq`, `net-tools`, `lsof`, `sudo`, `procps`, `python3`, `ripgrep`, `vim`, and Hugo extended. The `node` user has passwordless sudo.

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

The bind-mounted directory must be writable by UID 1000 (the container's `node` user). If your host user has another UID, adjust ownership:

```sh
sudo chown -R 1000:1000 pi-home
```

## Bind mount behavior

`PI_WEB_HOME` (default `./pi-home`) is mounted at `/home/node`, so Pi Web configuration, credentials, sessions, skills and working files persist on the host and can be edited there directly.

On startup, the entrypoint:

- creates missing `.pi/agent`, `.agents/skills` and `pi-cwd` directories;
- copies missing skeleton files (such as `.bashrc` and `.profile`) on first run;
- never overwrites or deletes existing files in the host directory.

Use a dedicated directory rather than bind-mounting your real host `$HOME`. The directory contains sensitive data such as provider credentials and session history; keep it private and back it up appropriately.

## Environment variables

| Variable | Default | Notes |
| --- | --- | --- |
| `PI_WEB_PASSWORD` | unset | Optional browser login password. If exposed beyond localhost, set a strong password. |
| `PI_WEB_HOSTNAME` | `0.0.0.0` | Container listen address. |
| `PI_WEB_APP_NAME` | `Pi Web` | PWA / application name. |
| `PORT` | `30141` | Container listen port and host port mapped on `127.0.0.1`. |
| `PI_WEB_SKIP_VERSION_CHECK` | `1` | Fixed value in the image. |
| `PI_WEB_NO_OPEN` | `1` | Fixed value in the image. |

## Docker workflow

`.github/workflows/docker.yml` builds and pushes `ghcr.io/mrleecha/pi-web:latest` for `linux/amd64` and `linux/arm64` on pushes to `main` and on manual `workflow_dispatch`.

Each build resolves the latest pi-web npm release, Hugo extended release, and GitHub CLI release, verifies the downloaded Hugo/gh archives with their published SHA-256 checksums, and passes the versions as build arguments so Docker layer caching cannot keep stale versions.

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
docker run --rm --entrypoint sudo pi-web:latest -n whoami
```
