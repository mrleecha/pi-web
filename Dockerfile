# syntax=docker/dockerfile:1

FROM node:26-trixie-slim

# Resolved by the workflow before each build; when left empty, the Dockerfile
# resolves the latest version itself for local builds.
ARG PI_WEB_VERSION=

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
        bash-completion \
        bat \
        ca-certificates \
        curl \
        eza \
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
COPY pi-web.bashrc /etc/pi-web.bashrc
RUN chmod 0755 /usr/local/bin/docker-entrypoint.sh \
    && printf '\n# Enable programmable completion and Pi Web aliases.\nif ! shopt -oq posix; then\n  if [ -f /usr/share/bash-completion/bash_completion ]; then\n    . /usr/share/bash-completion/bash_completion\n  fi\nfi\n[ -r /etc/pi-web.bashrc ] && . /etc/pi-web.bashrc\nif [ -n "${PS1-}" ]; then\n  case "${PROMPT_COMMAND-}" in\n    *"/etc/pi-web.bashrc"*) ;;\n    *) PROMPT_COMMAND=". /etc/pi-web.bashrc${PROMPT_COMMAND:+; $PROMPT_COMMAND}" ;;\n  esac\nfi\n' >> /etc/bash.bashrc \
    && mkdir -p /opt/pi-web-home-seed/.pi/agent \
        /opt/pi-web-home-seed/.agents/skills \
        /opt/pi-web-home-seed/pi-cwd \
    && if [ -d /etc/skel ]; then cp -a /etc/skel/. /opt/pi-web-home-seed/; fi \
    && printf '\n[ -r /etc/pi-web.bashrc ] && . /etc/pi-web.bashrc\n' >> /opt/pi-web-home-seed/.bashrc \
    && chown -R node:node /opt/pi-web-home-seed \
    && mkdir -p /home/node/.pi/agent \
        /home/node/.agents/skills \
        /home/node/pi-cwd \
    && printf '\n[ -r /etc/pi-web.bashrc ] && . /etc/pi-web.bashrc\n' >> /home/node/.bashrc \
    && chown -R node:node /home/node

# The entrypoint starts as root to apply PUID/PGID to the node user and then
# drops privileges to node before initializing HOME and running pi-web.
USER root
WORKDIR /home/node

EXPOSE 30141

HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --retries=3 \
  CMD ["node", "-e", "fetch(`http://127.0.0.1:${process.env.PORT}`).then(r => process.exit(r.status < 500 ? 0 : 1)).catch(() => process.exit(1))"]

ENTRYPOINT ["/usr/local/bin/docker-entrypoint.sh"]
CMD ["pi-web"]
