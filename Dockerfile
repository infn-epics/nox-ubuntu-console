# Author Andrea Michelotti andrea.michelotti@infn.it

# -------------------------------------
FROM ubuntu:22.04 as system
ARG GIT_COMMIT=master
RUN apt-get update && apt-get install -y wget nodejs curl git gnupg
RUN wget https://github.com/ControlSystemStudio/phoebus/archive/$GIT_COMMIT.tar.gz
RUN tar -xf $GIT_COMMIT.tar.gz
RUN mv /phoebus-$GIT_COMMIT* /phoebus-src
COPY web /src/web
RUN curl -sS https://dl.yarnpkg.com/debian/pubkey.gpg | apt-key add - \
    && echo "deb https://dl.yarnpkg.com/debian/ stable main" | tee /etc/apt/sources.list.d/yarn.list \
    && apt-get update \
    && apt-get install -y yarn 

RUN cd /src/web && ls -latr && yarn --version && yarn && yarn build

# -------------------------------------
FROM openjdk:11-buster as builder
RUN apt-get update && apt-get install -y maven openjfx libopenjfx-jni libopenjfx-java
COPY --from=system /phoebus-src /phoebus-src
WORKDIR /phoebus-src
RUN mvn clean verify -f dependencies/pom.xml
RUN mvn -DskipTests clean install

# -------------------------------------
FROM system
ARG GIT_COMMIT=master
ENV DEBIAN_FRONTEND noninteractive
LABEL git_commit=$GIT_COMMIT
RUN apt update \
    && apt install -y --no-install-recommends  --allow-unauthenticated software-properties-common curl apache2-utils \
        supervisor nginx sudo net-tools zenity xz-utils dbus-x11 x11-utils \
        mesa-utils libgl1-mesa-dri xvfb x11vnc xfonts-base xfonts-100dpi xfonts-75dpi \
        vim-tiny desktop-file-utils git \
        lxde gtk2-engines-murrine gtk2-engines-pixbuf gtk2-engines-murrine arc-theme iputils-ping telnet ssh nodejs wget \
        openjfx libopenjfx-jni libopenjfx-java pip qtcreator default-jre
COPY --from=builder /phoebus-src/phoebus-product/target /phoebus
COPY --from=system /src/web/dist/ /usr/local/lib/web/frontend/
RUN pip install setuptools wheel && pip install -U -r /usr/local/lib/web/backend/requirements-22.txt && pip install c2dataviewer && pip install pydm && pip install pvapy
ARG VNC_PASSWORD=epics
ARG RESOLUTION=1400x800
ARG USERADD=epics
ARG USERGROUP=control
ARG USERUID=1003
ARG USERGID=10001
ENV OPIHOME="/phoebus/interface/opi"
ARG TINI_VERSION=v0.18.0
ADD https://github.com/krallin/tini/releases/download/${TINI_VERSION}/tini /bin/tini
RUN chmod +x /bin/tini
COPY rootfs /

RUN     echo -n "${VNC_PASSWORD}" > /.password1 && \
	x11vnc -storepasswd $(cat /.password1) /.password2 && \
	chmod 400 /.password* && \
    	sed -i 's/^command=x11vnc.*/& -rfbauth \/.password2/' /etc/supervisor/conf.d/supervisord.conf && \
        sed -i "s/1024x768/${RESOLUTION}/" /usr/local/bin/xvfb.sh

RUN groupadd -o -g ${USERGID} ${USERGROUP} && useradd --create-home --shell /bin/bash --user-group --groups adm,sudo,${USERGID} -u ${USERUID} ${USERADD} && \
    HOME=/home/${USERADD} && \
    echo "${USERADD}:${USERGROUP}" | chpasswd && \
    chown -R ${USERADD}:${USERGROUP} ${HOME} && \
    sed -i -e "s|%USER%|${USERADD}|" -e "s|%HOME%|${HOME}|" /etc/supervisor/conf.d/supervisord.conf && \
    mkdir -p $HOME/.config/pcmanfm/LXDE/ && \
    ln -sf /usr/local/share/doro-lxde-wallpapers/desktop-items-0.conf $HOME/.config/pcmanfm/LXDE/ && \
    chown -R ${USERADD}:${USERGROUP} ${HOME} && \
    sed -i 's|worker_processes .*|worker_processes 1;|' /etc/nginx/nginx.conf
RUN mkdir /home/${USERADD}/Desktop && echo "${USERADD} ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers && echo -e "@lxterminal\n@xhost +\n" >> /etc/xdg/lxsession/LXDE/autostart
RUN chown ${USERADD}:${USERGROUP} -R /home/${USERADD} && echo "${USERADD}:${VNC_PASSWORD}" | chpasswd

WORKDIR /phoebus
RUN ln -s product-*.*.*-SNAPSHOT.jar product.jar
# assert that all dependencies can be resolved:
RUN jdeps --class-path './lib/*' --recursive product.jar | (! grep 'not found')
# ENTRYPOINT ["java", "-jar", "/phoebus/product.jar", "-server", "4918"]
RUN echo "alias phoebus=\"java -jar /phoebus/product.jar\"" >> /etc/bash.bashrc
USER ${USERADD}
WORKDIR /home/${USERADD}

HEALTHCHECK --interval=30s --timeout=5s CMD curl --fail http://127.0.0.1:6079/api/health

ENTRYPOINT ["/start_simple.sh"]