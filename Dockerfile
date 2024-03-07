# Author Andrea Michelotti andrea.michelotti@infn.it

# -------------------------------------
ARG PHOEBUS_RELEASE=4.7.3

FROM baltig.infn.it:4567/epics-containers/phoebus-base-docker:${PHOEBUS_RELEASE} as system
## this image set as default user 'epics'
USER root
RUN apt-get update && apt-get install  --no-install-recommends -y wget nodejs curl git gnupg  ca-certificates

COPY web /src/web
RUN curl -sS https://dl.yarnpkg.com/debian/pubkey.gpg | apt-key add - \
    && echo "deb https://dl.yarnpkg.com/debian/ stable main" | tee /etc/apt/sources.list.d/yarn.list \
    && apt-get update \
    && apt-get install -y yarn 

RUN cd /src/web && ls -latr && yarn --version && yarn && yarn build

# -------------------------------------


# -------------------------------------
FROM system
ENV DEBIAN_FRONTEND noninteractive
RUN apt update \
    && apt install -y --no-install-recommends  --allow-unauthenticated software-properties-common curl apache2-utils \
        supervisor nginx sudo net-tools zenity xz-utils dbus-x11 x11-utils \
        mesa-utils libgl1-mesa-dri xvfb x11vnc xfonts-base xfonts-100dpi xfonts-75dpi \
        vim-tiny desktop-file-utils git \
        lxde gtk2-engines-murrine gtk2-engines-pixbuf arc-theme iputils-ping telnet ssh nodejs wget \
        pip tini && rm -rf /var/lib/apt/lists/* 
COPY --from=system /src/web/dist/ /usr/local/lib/web/frontend/
COPY rootfs /
# && pip install c2dataviewer && pip install pydm && pip install pvapy
RUN pip install setuptools wheel && pip install -U -r /usr/local/lib/web/backend/requirements-22.txt 
ARG VNC_PASSWORD=epics
ARG RESOLUTION=1400x800
ARG PHOEBUS_RELEASE=4.7.3
ARG USERADD=epics 
ARG USERGROUP=control
ARG USERHOME=/phoebus

ARG USERUID=1000
ARG USERGID=1000
# where to mount opi
ENV OPIHOME="/phoebus/opi" 
ENV OPISTART=start.sh
# ARG TINI_VERSION=v0.18.0
# ADD https://github.com/krallin/tini/releases/download/${TINI_VERSION}/tini /bin/tini
# RUN chmod +x /bin/tini
EXPOSE  80 5900
WORKDIR /phoebus
# assert that all dependencies can be resolved:

RUN echo -n "${VNC_PASSWORD}" > /.password1 && \
	x11vnc -storepasswd $(cat /.password1) /.password2 && \
	chmod 400 /.password* && \
    sed -i 's/^command=x11vnc.*/& -rfbauth \/.password2/' /etc/supervisor/conf.d/supervisord.conf && \
    echo "#!/bin/sh" > /usr/local/bin/xvfb.sh && \
    echo "exec /usr/bin/Xvfb :1 -screen 0 ${RESOLUTION}x24" >> /usr/local/bin/xvfb.sh && \
    chmod +x /usr/local/bin/xvfb.sh


# RUN groupadd -o -g ${USERGID} ${USERGROUP} && useradd --create-home --shell /bin/bash --user-group --groups adm,sudo,${USERGROUP} -u ${USERUID} ${USERADD} && 
RUN HOME=${USERHOME} && \
    echo "${USERADD}:${VNC_PASSWORD}" | chpasswd && \
    mkdir -p ${USERHOME}/Desktop ${USERHOME}/.config/lxsession/LXDE/ ${USERHOME}/.local/share/applications && \
    sed -i -e "s|%USER%|${USERADD}|" -e "s|%HOME%|${USERHOME}|" /etc/supervisor/conf.d/supervisord.conf && \
    mkdir -p ${USERHOME}/.config/pcmanfm/LXDE/ && \
    ln -sf /usr/local/share/doro-lxde-wallpapers/desktop-items-0.conf $HOME/.config/pcmanfm/LXDE/ && \
    sed -i 's|worker_processes .*|worker_processes 1;|' /etc/nginx/nginx.conf && \
    echo "${USERADD} ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers  && \
    ln -sf /usr/bin/python3 /usr/bin/python  && \
    chown -R ${USERADD}:${USERGROUP} ${USERHOME}



# ENTRYPOINT ["java", "-jar", "/phoebus/product.jar", "-server", "4918"]
COPY phoebus /bin/
WORKDIR ${USERHOME}
USER ${USERADD}
# HEALTHCHECK --interval=60s --timeout=5s CMD curl --fail http://127.0.0.1:6079/api/health || exit 1
# ENTRYPOINT ["/start_simple.sh"]
CMD ["/start_simple.sh"]