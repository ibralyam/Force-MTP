# Force MTP

Forces USB mode to **MTP** when a cable is attached.

Some custom ROMs keep USB debugging on but the PC never lists the phone in
file explorer, while the device's recovery (TWRP / OrangeFox) is detected
instantly. This module fixes that by driving the USB gadget from userspace.

One zip, two install modes:

| Mode | When | Result |
|---|---|---|
| Module | Magisk / KernelSU / APatch found | `/data/adb/modules/force_mtp` |
| Init service | No root manager (recovery flash) | `/vendor/bin/forcemtp.sh` + `/vendor/etc/init/forcemtp.rc` |

Android 8.0 - 16 (sdk 26+) uses `svc usb setFunctions`. Older Android falls
back to `setprop sys.usb.config`.

> Verified across multiple devices and ROMs (including Galaxy A52s). If something still fails, open an issue with the log files below.

## Install

- **Root manager:** flash the zip in the manager app (or in recovery).
- **No root:** flash in recovery. Needs writable `/vendor` or `/system`; SELinux enforcing works on verified ROMs, though permissive can help on stricter vendor policies.

Reboot.

## Logs

| File | Content |
|---|---|
| `/data/local/tmp/forcemtp_install.log` | What recovery did, why install failed |
| `/data/local/tmp/forcemtp.log` | Environment dump + result of every cable attach |
| `/data/local/tmp/forcemtp.status` | Last result |
| `Download/forcemtp_report_<date>.txt` | Full diagnosis (see below) |

Every attach ends with `RESULT: OK | SKIP | FAIL - <reason>`.

## Diagnosis report

Built-in report for troubleshooting. Run it **while the cable is plugged in and the screen unlocked**.

| How | Command / action |
|---|---|
| Root manager (Magisk 28+, KernelSU, APatch) | Tap **Action** on the module |
| Terminal (module install) | `su -c sh /data/adb/modules/force_mtp/report.sh` |
| Terminal (recovery/init install) | `su -c forcemtp-report.sh` |

Output: a verdict on screen and the full report in `Download/forcemtp_report_<date>.txt`. Review it before posting publicly.

The verdict checks, in order: UDC state, framework MTP, gadget function links, `os_desc` (MS OS descriptors), who holds the MTP endpoints, BusyBox `svc` shadowing, SELinux, daemon state. Each line is `[OK]`, `[WARN]`, `[FAIL]` or `[INFO]` with a reason.

### Phone side healthy but the PC shows nothing

If the verdict prints `[PHONE SIDE HEALTHY]`, the fault is on the PC. Known case on Windows: a third-party Android/ADB driver (for example an old Tenorshare or Google USB driver) binds the whole device by VID/PID, so Windows never splits it into composite interfaces and the MTP interface gets no driver.

Check in PowerShell (use the VID/PID from the report):

```
Get-PnpDevice -PresentOnly | ? InstanceId -match 'VID_18D1&PID_4EE2' | select Status,Class,FriendlyName,InstanceId | ft -auto -wrap
```

Healthy: a WPD node `...&MI_00` (MTP) and `...&MI_01` (ADB). Broken: one node without `&MI_`, class `AndroidUsbDeviceClass`. Fix in PowerShell as Administrator:

```
pnputil /enum-devices /instanceid "USB\VID_18D1&PID_4EE2\<serial>" /drivers
pnputil /delete-driver oemNN.inf /uninstall /force
```

Replug the cable, reboot if Windows asks.

## Config

`/data/local/tmp/forcemtp.conf` (optional):

```
BOOT_DELAY=10
POLL=1
SETTLE=3
STEP=2
CONFIGFS_FALLBACK=1
LOG_MAX=131072
```

## Behavior

- Polls `/sys/class/udc/*/state`
- On attach: `svc usb setFunctions mtp true`
- MTP selected but host not enumerating: toggles functions, then MTP again
- Screen-locked data lock: retries after unlock
- Leaves PTP / MIDI / RNDIS / accessory alone

## Uninstall

Module: remove in the manager.
Init service: `rm /vendor/bin/forcemtp.sh /vendor/etc/init/forcemtp.rc` (or `/system/...`).

## Build

```
sh build.sh
```

Output: `dist/Force_MTP_<version>.zip`. Pushing a `v*` tag builds and publishes a release via GitHub Actions.

## Credits

[ibralyam](https://github.com/ibralyam) - [Telegram](https://t.me/ibralyam)

MIT License.
