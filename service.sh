#!/system/bin/sh
D=${0%/*}
[ -f $D/disable ]||sh $D/forcemtp.sh &
