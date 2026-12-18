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

Every attach ends with `RESULT: OK | SKIP | FAIL - <reason>`.

## Config

`/data/local/tmp/forcemtp.conf` (optional):
BOOT_DELAY=10
POLL=1
SETTLE=3
STEP=2
CONFIGFS_FALLBACK=1
LOG_MAX=131072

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

sh build.sh
Output: `dist/Force_MTP_<version>.zip`. Pushing a `v*` tag builds and publishes a release via GitHub Actions.

## Credits

[ibralyam](https://github.com/ibralyam) - [Telegram](https://t.me/ibralyam)

MIT License.
