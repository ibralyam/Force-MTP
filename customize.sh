#!/system/bin/sh
ui_print "- Force MTP v1.2 | @ibralyam"
rm -rf $MODPATH/standalone $MODPATH/META-INF
set_perm_recursive $MODPATH 0 0 0755 0644
for f in service.sh forcemtp.sh uninstall.sh;do set_perm $MODPATH/$f 0 0 0755;done
ui_print "- Reboot. Log: /data/local/tmp/forcemtp.log"
ui_print "- Status: /data/local/tmp/forcemtp.status"
