#!/bin/bash
user=`id`
echo "* running as $user"
echo -e "[Desktop Entry]\nName=Phoebus\nExec=phoebus\nIcon=\nType=Application\n" > ~/.local/share/applications/phoebus.desktop
echo "OPIHOME=$OPIHOME" | sudo tee -a /etc/environment
echo "OPISTART=$OPISTART" | sudo tee -a /etc/environment

if [[ -d "$OPIHOME" && -x "$OPIHOME/$OPISTART" ]] ; then
    echo "@$OPIHOME/$OPISTART" >> ~/.config/lxsession/LXDE/autostart
    echo -e "[Desktop Entry]\nName=Phoebus opi\nExec=$OPIHOME/$OPISTART\nIcon=\nType=Application\n" > ~/Desktop/phoebus.desktop
    sudo sed -i "s|/usr/bin/lxterminal|/usr/bin/lxterminal -e $OPIHOME/$OPISTART|" /etc/supervisor/conf.d/supervisord.conf


else
    echo -e "[Desktop Entry]\nName=Phoebus\nExec=phoebus\nIcon=\nType=Application\n" > ~/Desktop/phoebus.desktop
fi
chmod +x ~/Desktop/phoebus.desktop

sudo /bin/tini -s -- supervisord -n -c /etc/supervisor/supervisord.conf
