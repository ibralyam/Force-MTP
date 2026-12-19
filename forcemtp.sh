#!/system/bin/sh
PATH=/system/bin:/system/xbin:/vendor/bin:/product/bin:$PATH
V=1.4.1;A=ibralyam
L=${FMTP_LOG:-/data/local/tmp/forcemtp.log};ST=${FMTP_STATUS:-/data/local/tmp/forcemtp.status};CF=${FMTP_CONF:-/data/local/tmp/forcemtp.conf};LK=${FMTP_LOCK:-/dev/.forcemtp.lock};SY=${FMTP_SYSFS:-/sys};CG=${FMTP_CFGFS:-/config}
BOOT_DELAY=10;POLL=1;SETTLE=3;STEP=2;CONFIGFS_FALLBACK=0;LOG_MAX=131072
[ -f $CF ]&&. $CF
mkdir $LK 2>/dev/null||exit 0
log(){ echo "$(date '+%m-%d %H:%M:%S') $*">>$L;}
gp(){ getprop $1;}
sdk=$(gp ro.build.version.sdk);sdk=${sdk:-0};SVC=${FMTP_SVC:-/system/bin/svc};[ -x $SVC ]||SVC=;SE=;pend=0
rot(){ [ -f $L ]||return;z=$(wc -c <$L 2>/dev/null);[ -n "$z" ]&&[ $z -gt $LOG_MAX ]&&mv -f $L $L.old;}
udc(){ for f in $SY/class/udc/*/state $SY/class/android_usb/android0/state;do [ -r $f ]&&{ cat $f;return;};done;echo unknown;}
fn(){ [ -n "$SVC" ]&&$SVC usb getFunctions 2>/dev/null;}
mtp(){ case "$(fn) $(gp sys.usb.state) $(gp sys.usb.config)" in *mtp*)return 0;;esac;return 1;}
usr(){ case "$(fn) $(gp sys.usb.config)" in *rndis*|*ptp*|*midi*|*accessory*|*audio_source*|*mass_storage*|*ums*)return 0;;esac;return 1;}
kg(){ o=$(dumpsys window 2>/dev/null|grep -E 'isKeyguardShowing|mShowingLockscreen'|head -n4);case "$o" in *isKeyguardShowing=true*|*mShowingLockscreen=true*)echo showing;;"")echo unknown;;*)echo unlocked;;esac;}
lk(){ G=$CG/usb_gadget/g1;[ -d $G ]||return 0;ls -l $G/configs/b.1 2>/dev/null|grep -q mtp;}
ok(){ mtp&&lk&&[ "$(udc)" = configured ];}
gd(){ G=$CG/usb_gadget/g1;[ -d $G ]||return;log "gadget: UDC=$(cat $G/UDC 2>/dev/null) id=$(cat $G/idVendor 2>/dev/null):$(cat $G/idProduct 2>/dev/null) os_desc_use=$(cat $G/os_desc/use 2>/dev/null) cfg=$(cat $G/configs/b.1/strings/0x409/configuration 2>/dev/null) links=$(ls -l $G/configs/b.1 2>/dev/null|grep -- "->"|sed "s/.* \([^ ]* -> .*\)/\1/"|tr "\n" " ")";}
dz(){ case "$1" in configured)echo "host enumerated the device";;"not attached")echo "UDC sees no host (cable/port/charger-only, or role switch)";;powered)echo "VBUS present but host never reset the bus (charger-only cable/port)";;default)echo "gadget bound but host did not address it (host driver/cable/descriptor issue, or gadget not really bound)";;addressed)echo "host addressed device but never configured it (host MTP driver/descriptor issue)";;suspended)echo "host suspended the bus";;*)echo "unknown UDC state '$1'";;esac;}
fin(){ log "RESULT: $1 - $2";gd;[ "$1" = OK ]&&log "HINT: phone side healthy. PC lists nothing? run report.sh (PC driver/cable issue likely)";[ "$1" = FAIL ]&&log "HINT: run report.sh for full diagnosis (Action button or su -c sh /data/adb/modules/force_mtp/report.sh)";{ echo time=$(date '+%Y-%m-%d %H:%M:%S');echo result=$1;echo "reason=$2";echo "android=$(gp ro.build.version.release) sdk=$sdk";echo udc=$(udc);echo "functions=$(fn)";echo selinux=$(getenforce 2>/dev/null);echo author=$A;}>$ST 2>/dev/null;}
cls(){ SE=;case "$2" in *SecurityException*|*ermission*|*denied*)SE="permission denied by framework/SELinux";;*"find service"*|*"not found"*|*"Service usb"*)SE="usb service not ready";;*Exception*|*Error*|*error*)SE="svc reported error";;esac;[ -z "$SE" ]&&[ "$1" != 0 ]&&SE="svc exit code $1";}
leg(){ [ "$(settings get global adb_enabled 2>/dev/null)" = 1 ]&&w=mtp,adb||w=mtp;log "legacy: setprop sys.usb.config none -> $w";setprop sys.usb.config none;r1=$?;sleep 1;setprop sys.usb.config $w;r2=$?;log "legacy: setprop rc=$r1/$r2 now='$(gp sys.usb.config)'";{ [ $r1 != 0 ]||[ $r2 != 0 ];}&&SE="setprop failed (SELinux/property_service denied)";}
sm(){ if [ "$sdk" -ge 26 ]&&[ -n "$SVC" ];then o=$($SVC usb setFunctions mtp true 2>&1);c=$?;log "svc usb setFunctions mtp true -> rc=$c out='$(echo "$o"|head -n2|tr '\n' ' '|cut -c1-200)'";cls $c "$o";else leg;fi;}
cfs(){ G=$CG/usb_gadget/g1;[ -d $G ]||{ log "configfs: no gadget dir";return 1;};f=;[ -d $G/functions/ffs.mtp ]&&f=ffs.mtp;[ -d $G/functions/mtp.gs0 ]&&f=mtp.gs0;[ -z "$f" ]&&{ log "configfs: no mtp function dir";return 1;};U=$(ls $SY/class/udc 2>/dev/null|head -n1);[ -z "$U" ]&&{ log "configfs: no UDC";return 1;};log "configfs: rebind with $f on $U";echo "">$G/UDC;find $G/configs/b.1 -maxdepth 1 -type l -exec rm {} \; 2>/dev/null;ln -s $G/functions/$f $G/configs/b.1/f1;[ -d $G/functions/ffs.adb ]&&[ "$(settings get global adb_enabled 2>/dev/null)" = 1 ]&&ln -s $G/functions/ffs.adb $G/configs/b.1/f2;echo $U>$G/UDC||log "configfs: bind failed (mtp daemon not ready? HAL owns gadget?)";}
dump(){
log "=============== Force MTP v$V by $A ==============="
log "github.com/ibralyam/Force-MTP"
case "$0" in */modules/force_mtp/*)m=module;;/vendor/*|/system/*)m=standalone-initrc;;*)m=unknown;;esac
g=none;[ -d /data/adb/magisk ]&&g=Magisk;[ -d /data/adb/ksu ]&&g=KernelSU;[ -d /data/adb/ap ]&&g=APatch
log "install mode : $m (root manager: $g) script=$0"
log "android      : $(gp ro.build.version.release) sdk=$sdk patch=$(gp ro.build.version.security_patch)"
log "rom          : $(gp ro.build.display.id)"
log "device       : $(gp ro.product.device) model=$(gp ro.product.model) platform=$(gp ro.board.platform)"
log "kernel       : $(uname -r)"
log "selinux      : $(getenforce 2>/dev/null||echo unknown)"
log "run as       : $(id 2>/dev/null)"
log "svc binary   : ${SVC:-MISSING} (path=$PATH)"
log "adb_enabled  : $(settings get global adb_enabled 2>/dev/null)"
log "usb props    : config=$(gp sys.usb.config) state=$(gp sys.usb.state) configfs=$(gp sys.usb.configfs) controller=$(gp sys.usb.controller) persist=$(gp persist.sys.usb.config)"
log "udc          : devices='$(ls $SY/class/udc 2>/dev/null|tr '\n' ' ')' state=$(udc)"
if [ -d $CG/usb_gadget/g1 ];then log "gadget g1    : UDC='$(cat $CG/usb_gadget/g1/UDC 2>/dev/null)' functions='$(ls $CG/usb_gadget/g1/functions 2>/dev/null|tr '\n' ' ')' links='$(ls $CG/usb_gadget/g1/configs/b.1 2>/dev/null|tr '\n' ' ')'";else log "gadget g1    : absent (HAL-managed or legacy android_usb)";fi
log "-- usb-related props --"
getprop|grep -i usb|head -n 40|while read -r l;do log "  $l";done
log "-- verdict on this Android --"
if [ "$sdk" -lt 26 ];then log "WARN sdk<26: 'svc usb setFunctions' unsupported, using legacy setprop path";elif [ -z "$SVC" ];then log "WARN svc missing: will rely on prop/configfs fallback only";else log "OK   sdk>=26 and svc present: primary method = svc usb setFunctions mtp";fi
[ "$sdk" -ge 29 ]&&log "NOTE sdk>=29: USB data can stay locked while screen is locked (framework policy)"
[ "$(getenforce 2>/dev/null)" = Enforcing ]&&log "NOTE SELinux Enforcing: root service may be denied svc/setprop (permissive recommended)"
log "================================================"
}
frc(){
SE=;log "--- cable attached: udc=$(udc) cfg=$(gp sys.usb.config) funcs='$(fn)' keyguard=$(kg) adb=$(settings get global adb_enabled 2>/dev/null)"
usr&&{ fin SKIP "user mode active (ptp/midi/rndis/accessory/ums), not overriding";return 0;}
ok&&{ fin OK "already MTP and host enumerated, nothing to do";pend=0;return 0;}
if mtp;then log "mtp already selected but udc=$(udc): host link stale -> will toggle";else log "mtp not active -> forcing";sm;sleep $STEP;ok&&{ fin OK "forced MTP and host enumerated (method: $([ "$sdk" -ge 26 ]&&echo svc||echo legacy-prop))";pend=0;return 0;};fi
log "toggle: reset functions then mtp"
[ "$sdk" -ge 26 ]&&[ -n "$SVC" ]&&{ $SVC usb setFunctions>>$L 2>&1;sleep 1;}
sm;sleep $STEP
ok&&{ fin OK "recovered after toggle (host link was stale)";pend=0;return 0;}
if [ "$CONFIGFS_FALLBACK" = 1 ];then cfs;sleep $STEP;ok&&{ fin OK "recovered via configfs fallback (svc/framework path did not work)";pend=0;return 0;};fi
s1=$(udc);k=$(kg)
if [ -n "$SE" ];then w="$SE";elif ! mtp;then w="framework did not accept MTP (functions='$(fn)' cfg=$(gp sys.usb.config))";elif ! lk;then w="props say MTP but gadget config has no mtp function linked (ffs/HAL not bound)";elif [ "$k" = showing ];then w="USB data locked by keyguard; will retry after unlock";pend=1;else w="$(dz "$s1")";fi
[ "$(getenforce 2>/dev/null)" = Enforcing ]&&w="$w; SELinux Enforcing may block"
[ "$CONFIGFS_FALLBACK" != 1 ]&&w="$w; try CONFIGFS_FALLBACK=1 in forcemtp.conf"
fin FAIL "$w (udc=$s1 keyguard=$k)"
}
until [ "$(gp sys.boot_completed)" = 1 ];do sleep 2;done
sleep $BOOT_DELAY;dump;fin WAITING "no cable event yet"
at=0;pv=;n=0
while :;do
st=$(udc)
if [ "$st" != "$pv" ];then log "udc: '$pv' -> '$st'";pv=$st
case "$st" in "not attached"|unknown|"")at=0;pend=0;;*)if [ $at = 0 ];then at=1;sleep $SETTLE;frc;rot;pv=$(udc);fi;;esac;fi
if [ $pend = 1 ]&&[ $at = 1 ]&&[ "$(kg)" != showing ];then log "keyguard gone, retry";pend=0;frc;pv=$(udc);fi
n=$((n+1));[ -n "$FMTP_TEST_LOOPS" ]&&[ $n -ge $FMTP_TEST_LOOPS ]&&break
sleep $POLL
done
