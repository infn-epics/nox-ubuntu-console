#!/bin/bash

if [ -n "$VNC_PASSWORD" ]; then
    echo -n "$VNC_PASSWORD" > /.password1
    x11vnc -storepasswd $(cat /.password1) /.password2
    chmod 400 /.password*
    sed -i 's/^command=x11vnc.*/& -rfbauth \/.password2/' /etc/supervisor/conf.d/supervisord.conf
    export VNC_PASSWORD=
fi

if [ -n "$X11VNC_ARGS" ]; then
    sed -i "s/^command=x11vnc.*/& ${X11VNC_ARGS}/" /etc/supervisor/conf.d/supervisord.conf
fi

if [ -n "$OPENBOX_ARGS" ]; then
    sed -i "s#^command=/usr/bin/openbox\$#& ${OPENBOX_ARGS}#" /etc/supervisor/conf.d/supervisord.conf
fi

if [ -n "$RESOLUTION" ]; then
    sed -i "s/1024x768/$RESOLUTION/" /usr/local/bin/xvfb.sh
fi

USER=${USER:-root}
HOME=/root
if [ "$USER" != "root" ]; then
    echo "* enable custom user: $USER"
    useradd --create-home --shell /bin/bash --user-group --groups adm,sudo $USER
    if [ -z "$PASSWORD" ]; then
        echo "  set default password to \"ubuntu\""
        PASSWORD=ubuntu
    fi
    HOME=/home/$USER
    echo "$USER:$PASSWORD" | chpasswd
    cp -r /root/{.config,.gtkrc-2.0,.asoundrc} ${HOME}
    chown -R $USER:$USER ${HOME}
    [ -d "/dev/snd" ] && chgrp -R adm /dev/snd
fi
sed -i -e "s|%USER%|$USER|" -e "s|%HOME%|$HOME|" /etc/supervisor/conf.d/supervisord.conf

# home folder
if [ ! -x "$HOME/.config/pcmanfm/LXDE/" ]; then
    mkdir -p $HOME/.config/pcmanfm/LXDE/
    ln -sf /usr/local/share/doro-lxde-wallpapers/desktop-items-0.conf $HOME/.config/pcmanfm/LXDE/
    chown -R $USER:$USER $HOME
fi

# nginx workers
sed -i 's|worker_processes .*|worker_processes 1;|' /etc/nginx/nginx.conf

# nginx ssl
if [ -n "$SSL_PORT" ] && [ -e "/etc/nginx/ssl/nginx.key" ]; then
    echo "* enable SSL"
	sed -i 's|#_SSL_PORT_#\(.*\)443\(.*\)|\1'$SSL_PORT'\2|' /etc/nginx/sites-enabled/default
	sed -i 's|#_SSL_PORT_#||' /etc/nginx/sites-enabled/default
fi

# nginx http base authentication
if [ -n "$HTTP_PASSWORD" ]; then
    echo "* enable HTTP base authentication"
    htpasswd -bc /etc/nginx/.htpasswd $USER $HTTP_PASSWORD
	sed -i 's|#_HTTP_PASSWORD_#||' /etc/nginx/sites-enabled/default
fi

# dynamic prefix path renaming
if [ -n "$RELATIVE_URL_ROOT" ]; then
    echo "* enable RELATIVE_URL_ROOT: $RELATIVE_URL_ROOT"
	sed -i 's|#_RELATIVE_URL_ROOT_||' /etc/nginx/sites-enabled/default
	sed -i 's|_RELATIVE_URL_ROOT_|'$RELATIVE_URL_ROOT'|' /etc/nginx/sites-enabled/default
fi

# clearup
PASSWORD=
HTTP_PASSWORD=

# Run Ansible playbook if configured
if [ -n "$ANSIBLE_PLAYBOOK" ]; then
    echo "=== Running Ansible playbook: $ANSIBLE_PLAYBOOK ==="
    ANSIBLE_DIR="${ANSIBLE_DIR:-/phoebus/beamline-repo/opi/ansible}"
    
    if [ -d "$ANSIBLE_DIR" ]; then
        cd "$ANSIBLE_DIR"
        
        # Create localhost.yml if it doesn't exist
        if [ ! -f localhost.yml ]; then
            echo "Creating localhost.yml inventory file..."
            cat > localhost.yml << 'EOFYML'
all:
  hosts:
    localhost:
      ansible_connection: local
      ansible_python_interpreter: "{{ ansible_playbook_python }}"
      ansible_become_method: sudo
      ansible_become_flags: "-H -S"
      ansible_pipelining: true
      skip_git_user_config: true
EOFYML
        fi
        
        if [ -f "$ANSIBLE_PLAYBOOK" ]; then
            echo "Running: ansible-playbook -i localhost.yml $ANSIBLE_PLAYBOOK"
            ansible-playbook -i localhost.yml "$ANSIBLE_PLAYBOOK"
            ANSIBLE_EXIT=$?
            if [ $ANSIBLE_EXIT -ne 0 ]; then
                echo "WARNING: Ansible playbook failed with exit code $ANSIBLE_EXIT"
            fi
        else
            echo "WARNING: Ansible playbook $ANSIBLE_PLAYBOOK not found in $ANSIBLE_DIR"
            ls -la
        fi
        cd /
    else
        echo "WARNING: Ansible directory $ANSIBLE_DIR not found"
    fi
    echo "=== Ansible configuration complete ==="
fi

exec /bin/tini -- supervisord -n -c /etc/supervisor/supervisord.conf
