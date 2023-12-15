if [ ! -d "$1" ];then 
    echo "## You must specify a valid directory"
    exit 1
fi

docker run --name epics-console -ti -p 8090:80 --rm -e OPIHOME=/phoebus/opi/interface -v $1:/phoebus/opi/interface baltig.infn.it:4567/epics-containers/epics-docker-console:latest
