#!/bin/bash
#docker build --no-cache -t michelo/epics-console:latest .
docker build -t baltig.infn.it:4567/epics-containers/epics-docker-console:latest .
docker push baltig.infn.it:4567/epics-containers/epics-docker-console:latest
