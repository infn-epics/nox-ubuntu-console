#!/bin/bash
#docker build --no-cache -t michelo/chaos-services:latest .
docker build -t michelo/epics-console:latest .
docker push michelo/epics-console:latest

# docker push michelo/ubuntu-console:latest
