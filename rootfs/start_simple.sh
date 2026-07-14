#!/bin/bash
# Startup script for VNC Desktop Console
# Phoebus and other applications to be installed via Ansible

user=$(id)
echo "* running as $user"

# Export environment variables for supervisor processes
env | sudo tee -a /etc/environment

# Run Ansible playbook if configured (as root to allow package installation)
if [ -n "$ANSIBLE_PLAYBOOK" ]; then
    echo "=== Running Ansible playbook: $ANSIBLE_PLAYBOOK ==="
    ANSIBLE_DIR="${ANSIBLE_DIR:-/phoebus/beamline-repo/opi/ansible}"
    
    if [ -d "$ANSIBLE_DIR" ]; then
        cd "$ANSIBLE_DIR"
        
        # Create localhost.yml if it doesn't exist
        # (written via sudo since the git-cloned repo dir is owned by root
        # and not group-writable by the non-root runtime user)
        if [ ! -f localhost.yml ]; then
            echo "Creating localhost.yml inventory file..."
            sudo tee localhost.yml > /dev/null << 'EOFYML'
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
            echo "Running: sudo ansible-playbook -i localhost.yml $ANSIBLE_PLAYBOOK"
            sudo ansible-playbook -i localhost.yml "$ANSIBLE_PLAYBOOK"
            ANSIBLE_EXIT=$?
            if [ $ANSIBLE_EXIT -ne 0 ]; then
                echo "WARNING: Ansible playbook failed with exit code $ANSIBLE_EXIT"
            fi
        else
            echo "WARNING: Ansible playbook $ANSIBLE_PLAYBOOK not found in $ANSIBLE_DIR"
            ls -la
        fi
        cd ~
    else
        echo "WARNING: Ansible directory $ANSIBLE_DIR not found"
    fi
    echo "=== Ansible configuration complete ==="
fi

# If OPI directory exists with a start script, configure it for autostart
if [[ -d "$OPIHOME" && -x "$OPIHOME/$OPISTART" ]]; then
    echo "@$OPIHOME/$OPISTART" >> ~/.config/lxsession/LXDE/autostart
    echo -e "[Desktop Entry]\nName=OPI Start\nExec=$OPIHOME/$OPISTART\nIcon=utilities-terminal\nType=Application\n" > ~/Desktop/opi-start.desktop
    chmod +x ~/Desktop/opi-start.desktop
    sudo sed -i "s|/usr/bin/lxterminal|/usr/bin/lxterminal -e $OPIHOME/$OPISTART|" /etc/supervisor/conf.d/supervisord.conf
fi

# Start supervisor (manages Xvfb, x11vnc, LXDE, nginx, etc.)
exec sudo /usr/bin/tini -s -- supervisord -n -c /etc/supervisor/supervisord.conf
