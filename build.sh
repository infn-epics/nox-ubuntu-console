#!/bin/bash
#docker build --no-cache -t michelo/epics-console:latest .
docker build -t michelo/epics-console:latest .
docker push michelo/epics-console:latest

# docker push michelo/ubuntu-console:latest
