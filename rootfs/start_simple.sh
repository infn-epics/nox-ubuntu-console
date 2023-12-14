#!/bin/bash
if [ [ -d "$OPIHOME" ] && [ -x "$OPIHOME/start.sh" ] ]; then
    sudo echo -e "[program:phoebus]\npriority=15\ndirectory=%HOME%\ncommand=%OPIHOME%/start.sh --profile LXDE\nuser=%USER%\n\
    environment=DISPLAY=\":1\",HOME=\"%HOME%\",USER=\"%USER%\"\n" >> /etc/supervisor/supervisord.conf
fi
sudo /bin/tini -- supervisord -n -c /etc/supervisor/supervisord.conf
