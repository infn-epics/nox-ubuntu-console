# Author Andrea Michelotti andrea.michelotti@infn.it
# Ubuntu 24.04 VNC Desktop Console for EPICS
# Phoebus and other applications to be installed via Ansible

# -------------------------------------
# Stage 1: Build web frontend
# -------------------------------------
FROM ubuntu:24.04 AS builder

ENV DEBIAN_FRONTEND=noninteractive

# Install Node.js 20.x (required by modern npm packages)
RUN apt-get update && apt-get install -y --no-install-recommends \
    wget \
    curl \
    git \
    gnupg \
    ca-certificates \
    && curl -fsSL https://deb.nodesource.com/setup_20.x | bash - \
    && apt-get install -y nodejs \
    && rm -rf /var/lib/apt/lists/*

# Install yarn via npm
RUN npm install -g yarn

COPY web /src/web
RUN cd /src/web && yarn install --ignore-engines && yarn build

# -------------------------------------
# Stage 2: Final image
# -------------------------------------
FROM ubuntu:24.04

LABEL maintainer="Andrea Michelotti <andrea.michelotti@infn.it>"
LABEL description="Ubuntu 24.04 VNC Desktop Console for EPICS"

ENV DEBIAN_FRONTEND=noninteractive

# Install system packages
RUN apt-get update && apt-get install -y --no-install-recommends \
    software-properties-common \
    curl \
    wget \
    git \
    ca-certificates \
    apache2-utils \
    supervisor \
    nginx \
    sudo \
    net-tools \
    zenity \
    xz-utils \
    dbus-x11 \
    x11-utils \
    mesa-utils \
    libgl1-mesa-dri \
    xvfb \
    x11vnc \
    xfonts-base \
    xfonts-100dpi \
    xfonts-75dpi \
    vim \
    desktop-file-utils \
    lxde \
    gtk2-engines-murrine \
    gtk2-engines-pixbuf \
    arc-theme \
    iputils-ping \
    telnet \
    openssh-client \
    tini \
    python3 \
    python3-pip \
    python3-venv \
    ansible \
    locales \
    && rm -rf /var/lib/apt/lists/* \
    && locale-gen en_US.UTF-8

# Set locale
ENV LANG=en_US.UTF-8
ENV LANGUAGE=en_US:en
ENV LC_ALL=en_US.UTF-8

# Copy web frontend from builder stage
COPY --from=builder /src/web/dist/ /usr/local/lib/web/frontend/

# Copy rootfs configuration files
COPY rootfs /

# Install Python dependencies using virtual environment (Ubuntu 24.04 requires this)
RUN python3 -m venv /opt/venv && \
    /opt/venv/bin/pip install --upgrade pip setuptools wheel && \
    /opt/venv/bin/pip install -r /usr/local/lib/web/backend/requirements-22.txt
ENV PATH="/opt/venv/bin:$PATH"

# Build arguments
ARG VNC_PASSWORD=epics
ARG RESOLUTION=1920x1080
ARG USERADD=epics 
ARG USERGROUP=epics
ARG USERHOME=/home/epics
ARG USERUID=1000
ARG USERGID=1000

# Environment variables
ENV OPIHOME="${USERHOME}/opi"
ENV OPISTART=start.sh

EXPOSE 80 5900

# Create user and group (handling existing GID/UID conflicts)
RUN groupadd -f -g ${USERGID} ${USERGROUP} || groupmod -n ${USERGROUP} $(getent group ${USERGID} | cut -d: -f1) && \
    if id ${USERUID} &>/dev/null; then \
        usermod -l ${USERADD} -d /home/${USERADD} -m -g ${USERGROUP} -aG adm,sudo $(id -nu ${USERUID}); \
    else \
        useradd --create-home --shell /bin/bash -g ${USERGROUP} --groups adm,sudo -u ${USERUID} ${USERADD}; \
    fi

# Configure VNC password
RUN echo -n "${VNC_PASSWORD}" > /.password1 && \
    x11vnc -storepasswd $(cat /.password1) /.password2 && \
    chmod 400 /.password* && \
    sed -i 's/^command=x11vnc.*/& -rfbauth \/.password2/' /etc/supervisor/conf.d/supervisord.conf

# Configure Xvfb resolution
RUN echo "#!/bin/sh" > /usr/local/bin/xvfb.sh && \
    echo "exec /usr/bin/Xvfb :1 -screen 0 ${RESOLUTION}x24" >> /usr/local/bin/xvfb.sh && \
    chmod +x /usr/local/bin/xvfb.sh

# Configure user environment
RUN HOME=${USERHOME} && \
    echo "${USERADD}:${VNC_PASSWORD}" | chpasswd && \
    mkdir -p ${USERHOME}/Desktop ${USERHOME}/.config/lxsession/LXDE/ ${USERHOME}/.local/share/applications && \
    mkdir -p ${USERHOME}/.config/pcmanfm/LXDE/ && \
    ln -sf /usr/local/share/doro-lxde-wallpapers/desktop-items-0.conf ${USERHOME}/.config/pcmanfm/LXDE/ 2>/dev/null || true && \
    sed -i -e "s|%USER%|${USERADD}|" -e "s|%HOME%|${USERHOME}|" /etc/supervisor/conf.d/supervisord.conf && \
    sed -i 's|worker_processes .*|worker_processes 1;|' /etc/nginx/nginx.conf && \
    chown -R ${USERADD}:${USERGROUP} ${USERHOME}

# Configure sudo for epics user (passwordless)
RUN echo "${USERADD} ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers && \
    visudo -c

# Symlink python3 to python for convenience
RUN ln -sf /usr/bin/python3 /usr/bin/python

WORKDIR ${USERHOME}
USER ${USERADD}

# Healthcheck
HEALTHCHECK --interval=60s --timeout=5s CMD curl --fail http://127.0.0.1:6079/api/health || exit 1

ENTRYPOINT ["/usr/bin/tini", "--"]
CMD ["/start_simple.sh"]