#!/system/bin/sh
PATH=/system/bin:/system/xbin:/vendor/bin:/product/bin:$PATH
V=1.4.1;A=ibralyam
SY=${FMTP_SYSFS:-/sys};CG=${FMTP_CFGFS:-/config};FF=${FMTP_FFS:-/dev/usb-ffs};PR=${FMTP_PROC:-/proc};LD=${FMTP_LOGDIR:-/data/local/tmp};MD=${FMTP_MOD:-/data/adb/modules/force_mtp}
SVC=${FMTP_SVC:-/system/bin/svc};G=$CG/usb_gadget/g1
OD=${FMTP_OUT:-/sdcard/Download};[ -d "$OD" ]&&[ -w "$OD" ]||OD=$LD
mkdir -p "$OD" 2>/dev/null
O=$OD/forcemtp_report_$(date +%Y%m%d_%H%M%S).txt
gp(){ getprop $1;}
c1(){ [ -r "$1" ]&&cat "$1" 2>/dev/null;}
h(){ echo;echo "===== $1 =====";}
ok(){ echo "[OK]   $*";};wn(){ echo "[WARN] $*";};ft(){ echo "[FAIL] $*";};nf(){ echo "[INFO] $*";}
udc(){ for f in $SY/class/udc/*/state $SY/class/android_usb/android0/state;do [ -r $f ]&&{ cat $f;return;};done;echo unknown;}
sdk=$(gp ro.build.version.sdk);sdk=${sdk:-0};se=$(getenforce 2>/dev/null)
[ -x "$SVC" ]||SVC=
bb=0;sp=$(command -v svc 2>/dev/null);[ -n "$sp" ]&&case "$($sp 2>&1|head -n1)" in *BusyBox*)bb=1;;esac
us=$(udc);fn=;[ -n "$SVC" ]&&fn=$($SVC usb getFunctions 2>/dev/null)
du=$(dumpsys usb 2>/dev/null|grep -m1 current_functions)
mt=0;case "$fn $du $(gp sys.usb.state) $(gp sys.usb.config)" in *mtp*|*MTP*)mt=1;;esac
kg=unknown;o=$(dumpsys window 2>/dev/null|grep -E 'isKeyguardShowing|mShowingLockscreen'|head -n4);case "$o" in *isKeyguardShowing=true*|*mShowingLockscreen=true*)kg=showing;;"")kg=unknown;;*)kg=unlocked;;esac
gd=0;[ -d $G ]&&gd=1
vid=$(c1 $G/idVendor);pid=$(c1 $G/idProduct)
lk=$(ls -l $G/configs/b.1 2>/dev/null|grep -- '->'|sed 's/.* \([^ ]* -> .*\)/\1/'|tr '\n' ' ')
osu=$(c1 $G/os_desc/use);qws=$(c1 $G/os_desc/qw_sign);bvc=$(c1 $G/os_desc/b_vendor_code)
mtd=0;[ -d $FF/mtp ]&&mtd=1
hd=;for p in $PR/[0-9]*;do ls -l $p/fd 2>/dev/null|grep -q "usb-ffs/mtp"&&hd="$hd $(tr '\0' ' ' <$p/cmdline 2>/dev/null|cut -c1-60)";done
dm=$(ps -A -o PID,ARGS 2>/dev/null|grep '[f]orcemtp.sh'|head -n1)
ids='VID_xxxx&PID_xxxx';[ -n "$vid" ]&&[ -n "$pid" ]&&ids="VID_$(echo ${vid#0x}|tr '[:lower:]' '[:upper:]')&PID_$(echo ${pid#0x}|tr '[:lower:]' '[:upper:]')"
dx(){
hl=1
[ $sdk -lt 26 ]&&wn "Android sdk=$sdk <26: legacy setprop path, svc unsupported"
[ -z "$SVC" ]&&[ $sdk -ge 26 ]&&wn "/system/bin/svc missing"
[ $bb = 1 ]&&nf "BusyBox svc applet shadows Android svc in this shell (normal in root-manager shells; module calls /system/bin/svc directly)"
[ "$se" = Enforcing ]&&nf "SELinux Enforcing"
if [ -d $MD ];then
if [ -f $MD/disable ];then ft "module disabled ($MD/disable exists)";hl=0
elif [ -n "$dm" ];then ok "module daemon running"
else wn "module daemon not running (reboot, or see $LD/forcemtp.log)";fi
elif [ -f /vendor/bin/forcemtp.sh ]||[ -f /system/bin/forcemtp.sh ];then nf "standalone init service installed";[ -n "$dm" ]&&ok "daemon running"||wn "daemon not running (reboot; SELinux may block init service)"
else nf "module/service files not found (running from a copy?)";fi
case "$us" in
configured)ok "UDC configured: host enumerated the phone";;
"not attached")ft "UDC: no host (cable/port/charge-only cable, PC asleep, or USB data blocked)";hl=0;;
powered)ft "UDC powered: VBUS only, host never reset the bus (charge-only cable/port)";hl=0;;
default)ft "UDC default: host did not address the gadget (cable/port/host driver)";hl=0;;
addressed)ft "UDC addressed: host never configured it (host driver/descriptor problem)";hl=0;;
suspended)wn "UDC suspended by host";;
*)wn "UDC state '$us'";;
esac
if [ $mt = 1 ];then ok "framework MTP active (funcs='$fn' cfg=$(gp sys.usb.config))"
else ft "framework MTP NOT active (funcs='$fn' cfg=$(gp sys.usb.config)); try: svc usb setFunctions mtp true";hl=0;fi
[ $kg = showing ]&&wn "screen locked: USB data may stay blocked until unlock"
if [ $gd = 1 ];then
case "$lk" in *mtp*)ok "gadget links: $lk";;*)ft "gadget has no MTP function linked (links: ${lk:-none})";hl=0;;esac
if [ "$osu" = 1 ];then ok "os_desc/use=1";else ft "os_desc/use=${osu:-?}: MS OS descriptors off, Windows cannot bind MTP driver";hl=0;fi
if [ "$qws" = MSFT100 ];then ok "os_desc/qw_sign=MSFT100";else ft "os_desc/qw_sign='$qws' (expected MSFT100)";hl=0;fi
[ -n "$bvc" ]||wn "os_desc/b_vendor_code empty"
else nf "no configfs gadget g1 (HAL-managed/legacy android_usb): gadget checks skipped";fi
if [ $mtd = 1 ];then
if [ -n "$hd" ];then ok "MTP endpoints held by:$hd";else ft "no process holds $FF/mtp endpoints: MTP server not running (replug; try: am force-stop com.android.providers.media.module)";hl=0;fi
else nf "no $FF/mtp (kernel without ffs MTP?)";fi
if [ $hl = 1 ]&&[ "$us" = configured ];then
echo
echo "[PHONE SIDE HEALTHY] If the PC still lists nothing, the fault is on the PC side:"
echo "  1) Try another cable / USB 2.0 port / another PC."
echo "  2) Windows PowerShell:"
echo "     Get-PnpDevice -PresentOnly | ? InstanceId -match '$ids' | select Status,Class,FriendlyName,InstanceId | ft -auto -wrap"
echo "     expected: a WPD node (...&MI_00) = MTP and ...&MI_01 = ADB"
echo "  3) Only ONE node without '&MI_' (class AndroidUsbDeviceClass / 'ADB Interface'):"
echo "     a third-party Android/ADB driver (Tenorshare, old Google/Universal ADB ...) bound the whole device and blocked MTP."
echo "     PowerShell as Administrator:"
echo "     pnputil /enum-devices /instanceid \"USB\\$ids\\<serial>\" /drivers      (note oemNN.inf)"
echo "     pnputil /delete-driver oemNN.inf /uninstall /force      then replug / reboot"
echo "  4) Device Manager > View > Show hidden devices: remove ghost or '!' entries together with their driver."
fi
}
{
h "DIAGNOSIS";dx
h "ENV"
echo "Force MTP report v$V by $A (github.com/ibralyam/Force-MTP)"
echo "time    : $(date '+%Y-%m-%d %H:%M:%S')"
echo "android : $(gp ro.build.version.release) sdk=$sdk patch=$(gp ro.build.version.security_patch)"
echo "rom     : $(gp ro.build.display.id)"
echo "device  : $(gp ro.product.device) model=$(gp ro.product.model) platform=$(gp ro.board.platform)"
echo "kernel  : $(uname -r)"
echo "selinux : ${se:-unknown}"
echo "root    : $(id 2>/dev/null)"
mg=none;[ -d /data/adb/magisk ]&&mg=Magisk;[ -d /data/adb/ksu ]&&mg=KernelSU;[ -d /data/adb/ap ]&&mg=APatch
echo "manager : $mg"
echo "svc     : ${SVC:-MISSING} shadow_busybox=$bb"
echo "PATH    : $PATH"
echo "keyguard: $kg   adb_enabled=$(settings get global adb_enabled 2>/dev/null)"
h "MODULE STATE";echo "module dir: $([ -d $MD ]&&echo yes||echo no)  disabled: $([ -f $MD/disable ]&&echo yes||echo no)";echo "daemon: ${dm:-not running}"
h "forcemtp.status";c1 $LD/forcemtp.status
h "forcemtp.log (last 120)";tail -n 120 $LD/forcemtp.log 2>/dev/null
h "forcemtp_install.log (last 40)";tail -n 40 $LD/forcemtp_install.log 2>/dev/null
h "USB PROPS";getprop|grep -i usb
h "UDC";ls $SY/class/udc 2>/dev/null;echo "state=$us";for f in $SY/class/udc/*/current_speed;do [ -r $f ]&&echo "speed=$(cat $f)";done
h "GADGET"
for f in idVendor idProduct bcdUSB bcdDevice max_speed UDC os_desc/use os_desc/qw_sign os_desc/b_vendor_code configs/b.1/strings/0x409/configuration;do echo "$f=$(c1 $G/$f)";done
ls -l $G/configs/b.1 $G/os_desc 2>/dev/null
echo "functions: $(ls $G/functions 2>/dev/null|tr '\n' ' ')"
h "FFS";ls -lZ $FF/mtp $FF/adb 2>/dev/null||ls -l $FF/mtp $FF/adb 2>/dev/null;echo "mtp endpoint holders:${hd:- none}"
h "dumpsys usb";dumpsys usb 2>/dev/null|head -n 100
h "processes";ps -A 2>/dev/null|grep -iE 'mtp|media|usb'
h "logcat (usb/mtp)";o=$(logcat -d -b all 2>&1|grep -iE 'MtpService|MtpServer|MtpFfs|MtpDatabase|UsbDeviceManager|UsbHandler|UsbPort'|tail -n 150);[ -n "$o" ]&&echo "$o"||echo "(empty: logcat stripped or restricted on this ROM)"
h "dmesg (usb)";o=$(dmesg 2>&1|grep -iE 'usb|dwc3|f_fs|ffs|mtp|configfs'|tail -n 80);[ -n "$o" ]&&echo "$o"||echo "(empty: dmesg stripped or restricted on this kernel)"
h "END"
}>$O 2>&1
echo "Force MTP report v$V | @$A"
echo
dx
echo
echo "Saved: $O"
echo "Review before sharing publicly."
