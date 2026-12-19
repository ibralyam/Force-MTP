# Changelog

## v1.4.1
- ASCII art banner in recovery installer and manager install console

## v1.4
- `report.sh` / Action button: full diagnosis report (phone side + PC-side hints), saved to Download
- Rule-based verdict: UDC, framework MTP, gadget links, os_desc, MTP server holders, BusyBox shadow
- Detects healthy phone side and prints PC checks (Windows driver hijack, pnputil fix)
- Log hints point to the report

## v1.3
- Fix: KernelSU/Magisk BusyBox `svc` applet shadowed Android `svc`; now calls `/system/bin/svc`
- Verify MTP via configfs link, not only props
- Log gadget state (id, os_desc, function links) on every result

## v1.2
- Compact code, no comments
- Credit `ibralyam` in installer banner, module.prop, runtime log, status file
- `updateJson` for in-manager updates

## v1.1
- Diagnostic logs: install log, runtime log with env dump, status file
- Failure reasons (SELinux, svc, keyguard, UDC state)
- Auto retry after unlock
- Legacy setprop path for Android < 8

## v1.0
- First release: dual-mode zip (root module / recovery init service)
