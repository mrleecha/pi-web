# syntax=docker/dockerfile:1

FROM node:26-trixie-slim

# Resolved by the workflow before each build; when left empty, the Dockerfile
# resolves the latest versions itself for local builds.
ARG PI_WEB_VERSION=
ARG HUGO_VERSION=
ARG GH_VERSION=

ENV NODE_ENV=production \
    HOME=/home/node \
    SHELL=/bin/bash \
    PORT=30141 \
    PI_WEB_HOSTNAME=0.0.0.0 \
    PI_WEB_APP_NAME="Pi Web" \
    PI_WEB_SKIP_VERSION_CHECK=1 \
    PI_WEB_NO_OPEN=1

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        bash \
        ca-certificates \
        curl \
        gettext \
        git \
        jq \
        lsof \
        net-tools \
        openssh-client \
        procps \
        python3 \
        ripgrep \
        sudo \
        vim \
        wget \
    && rm -rf /var/lib/apt/lists/*

# GitHub CLI from the official GitHub releases.
RUN set -eux; \
    arch="$(dpkg --print-architecture)"; \
    gh_version="${GH_VERSION:-$(curl -fsSLI -o /dev/null -w '%{url_effective}' https://github.com/cli/cli/releases/latest | sed 's#.*/tag/v##')}"; \
    asset="gh_${gh_version}_linux_${arch}.tar.gz"; \
    base_url="https://github.com/cli/cli/releases/download/v${gh_version}"; \
    curl -fsSL -o "/tmp/${asset}" "${base_url}/${asset}"; \
    curl -fsSL -o /tmp/gh_checksums.txt "${base_url}/gh_${gh_version}_checksums.txt"; \
    expected="$(awk -v asset="${asset}" '$2 == asset {print $1}' /tmp/gh_checksums.txt)"; \
    [ -n "${expected}" ]; \
    actual="$(sha256sum "/tmp/${asset}" | awk '{print $1}')"; \
    [ "${actual}" = "${expected}" ]; \
    mkdir -p /tmp/gh; \
    tar -xzf "/tmp/${asset}" -C /tmp/gh --strip-components=1; \
    install -m 0755 /tmp/gh/bin/gh /usr/local/bin/gh; \
    rm -rf /tmp/gh "/tmp/${asset}" /tmp/gh_checksums.txt; \
    gh --version

# Hugo extended from the official gohugoio/hugo GitHub releases.
RUN set -eux; \
    arch="$(dpkg --print-architecture)"; \
    hugo_version="${HUGO_VERSION:-$(curl -fsSLI -o /dev/null -w '%{url_effective}' https://github.com/gohugoio/hugo/releases/latest | sed 's#.*/tag/v##')}"; \
    asset="hugo_extended_${hugo_version}_linux-${arch}.tar.gz"; \
    base_url="https://github.com/gohugoio/hugo/releases/download/v${hugo_version}"; \
    curl -fsSL -o "/tmp/${asset}" "${base_url}/${asset}"; \
    curl -fsSL -o /tmp/hugo_checksums.txt "${base_url}/hugo_${hugo_version}_checksums.txt"; \
    expected="$(awk -v asset="${asset}" '$2 == asset {print $1}' /tmp/hugo_checksums.txt)"; \
    [ -n "${expected}" ]; \
    actual="$(sha256sum "/tmp/${asset}" | awk '{print $1}')"; \
    [ "${actual}" = "${expected}" ]; \
    mkdir -p /tmp/hugo; \
    tar -xzf "/tmp/${asset}" -C /tmp/hugo; \
    install -m 0755 /tmp/hugo/hugo /usr/local/bin/hugo; \
    rm -rf /tmp/hugo "/tmp/${asset}" /tmp/hugo_checksums.txt; \
    hugo version

# pi-web from the official npm release.
RUN set -eux; \
    pi_web_version="${PI_WEB_VERSION:-$(npm view @agegr/pi-web version)}"; \
    npm install -g "@agegr/pi-web@${pi_web_version}" --ignore-scripts; \
    npm cache clean --force; \
    pi-web version

# Passwordless sudo for the node user.
RUN usermod -aG sudo node \
    && printf '%s\n' 'node ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/node \
    && chmod 0440 /etc/sudoers.d/node \
    && visudo -cf /etc/sudoers.d/node

COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh
RUN chmod 0755 /usr/local/bin/docker-entrypoint.sh \
    && mkdir -p /opt/pi-web-home-seed/.pi/agent \
        /opt/pi-web-home-seed/.agents/skills \
        /opt/pi-web-home-seed/pi-cwd \
    && if [ -d /etc/skel ]; then cp -a /etc/skel/. /opt/pi-web-home-seed/; fi \
    && chown -R node:node /opt/pi-web-home-seed \
    && mkdir -p /home/node/.pi/agent \
        /home/node/.agents/skills \
        /home/node/pi-cwd \
    && chown -R node:node /home/node

USER node
WORKDIR /home/node

EXPOSE 30141

HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --retries=3 \
  CMD ["node", "-e", "fetch(`http://127.0.0.1:${process.env.PORT}`).then(r => process.exit(r.status < 500 ? 0 : 1)).catch(() => process.exit(1))"]

ENTRYPOINT ["/usr/local/bin/docker-entrypoint.sh"]
CMD ["pi-web"]
