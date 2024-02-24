# Author Andrea Michelotti andrea.michelotti@infn.it

# -------------------------------------
FROM ubuntu:22.04 as builder-phoebus
ARG PHOEBUS_RELEASE=4.7.3
ENV GIT_COMMIT=v${PHOEBUS_RELEASE}
RUN apt-get update && apt-get install --no-cache --no-install-recommends  -y maven git openjfx libopenjfx-jni libopenjfx-java openjdk-11-jdk  ca-certificates
RUN git clone https://github.com/ControlSystemStudio/phoebus.git -b $GIT_COMMIT --recurse-submodules /phoebus-src 
WORKDIR /phoebus-src
ENV JAVA_HOME=/usr/lib/jvm/java-11-openjdk-amd64
RUN mvn install -DskipTests

FROM ubuntu:22.04 as system
RUN apt-get update && apt-get install --no-cache --no-install-recommends -y wget nodejs curl git gnupg  ca-certificates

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
    && apt install -y --no-cache --no-install-recommends  --allow-unauthenticated software-properties-common curl apache2-utils \
        supervisor nginx sudo net-tools zenity xz-utils dbus-x11 x11-utils \
        mesa-utils libgl1-mesa-dri xvfb x11vnc xfonts-base xfonts-100dpi xfonts-75dpi \
        vim-tiny desktop-file-utils git \
        lxde gtk2-engines-murrine gtk2-engines-pixbuf arc-theme iputils-ping telnet ssh nodejs wget \
        openjfx libopenjfx-jni libopenjfx-java pip tini default-jre && rm -rf /var/lib/apt/lists/* 
COPY --from=builder-phoebus /phoebus-src/phoebus-product/target /phoebus
COPY --from=system /src/web/dist/ /usr/local/lib/web/frontend/
COPY rootfs /

RUN pip install setuptools wheel && pip install -U -r /usr/local/lib/web/backend/requirements-22.txt && pip install c2dataviewer && pip install pydm && pip install pvapy
ARG VNC_PASSWORD=epics
ARG RESOLUTION=1400x800
ARG USERADD=epics
ARG USERGROUP=control
ARG USERUID=1000
ARG USERGID=1000
ENV OPIHOME="/phoebus/interface/opi"
ENV OPISTART=start.sh
# ARG TINI_VERSION=v0.18.0
# ADD https://github.com/krallin/tini/releases/download/${TINI_VERSION}/tini /bin/tini
# RUN chmod +x /bin/tini
EXPOSE  80 5900
WORKDIR /phoebus
RUN ln -s product-${PHOEBUS_RELEASE}.jar product.jar; rm *.tar.gz
# assert that all dependencies can be resolved:
RUN jdeps --class-path './lib/*' --recursive product.jar | (! grep 'not found')

RUN     echo -n "${VNC_PASSWORD}" > /.password1 && \
	x11vnc -storepasswd $(cat /.password1) /.password2 && \
	chmod 400 /.password* && \
    sed -i 's/^command=x11vnc.*/& -rfbauth \/.password2/' /etc/supervisor/conf.d/supervisord.conf && \
    sed -i "s/1024x768/${RESOLUTION}/" /usr/local/bin/xvfb.sh

RUN groupadd -o -g ${USERGID} ${USERGROUP} && useradd --create-home --shell /bin/bash --user-group --groups adm,sudo,${USERGROUP} -u ${USERUID} ${USERADD} && \
    HOME=/home/${USERADD} && \
    echo "${USERADD}:${VNC_PASSWORD}" | chpasswd && \
    mkdir -p /home/${USERADD}/Desktop /home/${USERADD}/.config/lxsession/LXDE/ /home/${USERADD}/.local/share/applications && \
    chown -R ${USERADD}:${USERGROUP} ${HOME} && \
    sed -i -e "s|%USER%|${USERADD}|" -e "s|%HOME%|${HOME}|" /etc/supervisor/conf.d/supervisord.conf && \
    mkdir -p $HOME/.config/pcmanfm/LXDE/ && \
    ln -sf /usr/local/share/doro-lxde-wallpapers/desktop-items-0.conf $HOME/.config/pcmanfm/LXDE/ && \
    sed -i 's|worker_processes .*|worker_processes 1;|' /etc/nginx/nginx.conf && \
    echo "${USERADD} ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers  && \
    ln -sf /usr/bin/python3 /usr/bin/python 


# ENTRYPOINT ["java", "-jar", "/phoebus/product.jar", "-server", "4918"]
COPY phoebus /bin/
WORKDIR /home/${USERADD}
USER ${USERADD}
HEALTHCHECK --interval=60s --timeout=5s CMD curl --fail http://127.0.0.1:6079/api/health || exit 1
# ENTRYPOINT ["/start_simple.sh"]
CMD ["/start_simple.sh"]