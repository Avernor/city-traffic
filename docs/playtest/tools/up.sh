#!/bin/bash
# up.sh NAME [appdir]
export PLAY=/tmp/play/$1 XDG_DATA_HOME=/tmp/play/$1/data; mkdir -p $PLAY; rm -f $PLAY/cmd $PLAY/out; touch $PLAY/out
cd ${2:-/home/user/city-traffic/app}
nohup xvfb-run -a -s "-screen 0 1280x600x24" godot --path . --audio-driver Dummy --fixed-fps 60 --resolution 1280x600 -s /tmp/play/driver.gd > $PLAY/log 2>&1 &
echo $! > $PLAY/pid
