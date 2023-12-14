ARCH=`uname -s`
xhost +
if [ ! -d "$1" ];then 
    echo "## You must specify a valid directory"
    exit 1
fi

docker run --name edm -u `id -u`:`id -g` -ti -p 80:8090 --rm -e OPIHOME=/phoebus/opi/interface -v $1:/phoebus/opi/interface michelo/epics-console
