#!/bin/bash
# Startup script for VNC Desktop Console
# Phoebus and other applications to be installed via Ansible

user=$(id)
echo "* running as $user"

# Export environment variables for supervisor processes
env | sudo tee -a /etc/environment

# If OPI directory exists with a start script, configure it for autostart
if [[ -d "$OPIHOME" && -x "$OPIHOME/$OPISTART" ]]; then
    echo "@$OPIHOME/$OPISTART" >> ~/.config/lxsession/LXDE/autostart
    echo -e "[Desktop Entry]\nName=OPI Start\nExec=$OPIHOME/$OPISTART\nIcon=utilities-terminal\nType=Application\n" > ~/Desktop/opi-start.desktop
    chmod +x ~/Desktop/opi-start.desktop
    sudo sed -i "s|/usr/bin/lxterminal|/usr/bin/lxterminal -e $OPIHOME/$OPISTART|" /etc/supervisor/conf.d/supervisord.conf
fi

# Start supervisor (manages Xvfb, x11vnc, LXDE, nginx, etc.)
exec sudo /usr/bin/tini -s -- supervisord -n -c /etc/supervisor/supervisord.conf
