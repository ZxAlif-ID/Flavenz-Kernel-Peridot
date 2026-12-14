---
name: Bug report
about: Flash failure, bootloop, Droidspaces check failure, or unexpected behavior
title: "[bug] "
labels:
  - bug
---

**Device / ROM / Root Stack**
- Device: (POCO F6 / Redmi Turbo 3 — `peridot`)
- ROM + version + build date: (e.g. HyperOS / FlymeAIOS 12.6 / ColorOS / AOSP, Android version, `ro.build.date`)
- Root / `init_boot` stack: (Stock non-root / BakaSU LKM / KernelSU LKM / Magisk / Other)

**Kernel build**
- Variant: `ack-clean` (v2.x) / Legacy `v1 ack-full` (specify if reporting against archived v1)
- Release tag or artifact / zip name: (e.g. `v2.0.0-rc.1`, `Flavenz-Peridot-v2.0.0-...zip`)
- CI run link (if relevant):
- Tested via `fastboot boot` RAM-only first?: (Yes / No / Bootloader blocked)

**What happened?**
A clear description of the failure (flash abort, bootloop, Droidspaces namespace failure, thermal/performance regression, ...).

**Steps to reproduce**
1. ...
2. ...

**Logs**
- For flash/boot failures attach the **full recovery log as text**
  (OrangeFox/TWRP → "Copy Log"). Do not paste screenshots of logs.
- Include `uname -a` and `cat /proc/version` (or `dmesg` / `pstore` if available).
- For Droidspaces issues, include Droidspaces check output.

**Checklist**
- [ ] The zip/Image was downloaded from **GitHub Releases** (raw asset, or extracted from Actions artifact if testing prerelease CI)
- [ ] `boot` and `init_boot` were backed up before flashing
- [ ] I did NOT cross-flash `init_boot` from a different ROM
- [ ] I understand this is a solo hobby project with no dedicated tester team or SLA
