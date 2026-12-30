# syntax=docker/dockerfile:1

FROM node:26-trixie-slim

# Resolved by the workflow before each build; when left empty, the Dockerfile
# resolves the latest version itself for local builds.
ARG PI_WEB_VERSION=

ENV NODE_ENV=production \
    HOME=/home/node \
    SHELL=/bin/bash \
    PORT=30141 \
    PI_WEB_PASSWORD= \
    PI_WEB_HOSTNAME=0.0.0.0 \
    PI_WEB_APP_NAME="Pi Web" \
    PI_WEB_ALLOWED_HOSTS= \
    PI_WEB_SKIP_VERSION_CHECK=1 \
    PI_WEB_NO_OPEN=1 \
    PUID=1000 \
    PGID=1000

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl \
    && mkdir -p /etc/apt/keyrings /etc/apt/sources.list.d \
    && curl -fsSL -o /etc/apt/keyrings/githubcli-archive-keyring.gpg https://cli.github.com/packages/githubcli-archive-keyring.gpg \
    && chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" > /etc/apt/sources.list.d/github-cli.list \
    && chmod 644 /etc/apt/sources.list.d/github-cli.list \
    && curl -fsSL -o /etc/apt/keyrings/hugo.gpg https://hugo-apt.8hob.io/signing-key \
    && chmod 644 /etc/apt/keyrings/hugo.gpg \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/hugo.gpg] https://hugo-apt.8hob.io latest main" > /etc/apt/sources.list.d/hugo.list \
    && chmod 644 /etc/apt/sources.list.d/hugo.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
        bash \
        bash-completion \
        ca-certificates \
        curl \
        gettext \
        git \
        gh \
        iproute2 \
        iputils-ping \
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
    && printf '\n# Enable programmable completion for interactive bash shells.\nif ! shopt -oq posix; then\n  if [ -f /usr/share/bash-completion/bash_completion ]; then\n    . /usr/share/bash-completion/bash_completion\n  fi\nfi\n' >> /etc/bash.bashrc \
    && mkdir -p /opt/pi-web-home-seed/.pi/agent \
        /opt/pi-web-home-seed/pi-cwd \
    && if [ -d /etc/skel ]; then cp -a /etc/skel/. /opt/pi-web-home-seed/; fi \
    && chown -R node:node /opt/pi-web-home-seed \
    && mkdir -p /home/node/.pi/agent /home/node/pi-cwd \
    && chown -R node:node /home/node

# The entrypoint starts as root to apply PUID/PGID to the node user and then
# drops privileges to node before initializing an empty HOME and running pi-web.
USER root
WORKDIR /home/node

EXPOSE 30141

HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --retries=3 \
  CMD ["node", "-e", "fetch(`http://127.0.0.1:${process.env.PORT}`).then(r => process.exit(r.status < 500 ? 0 : 1)).catch(() => process.exit(1))"]

ENTRYPOINT ["/usr/local/bin/docker-entrypoint.sh"]
CMD ["pi-web"]
