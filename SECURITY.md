# Security Policy

## Supported versions

This is a **solo hobby, non-commercial** project maintained best-effort with **no dedicated tester team, no bounty, and no SLA**. Only the **latest boot-verified stable GitHub Release** (or active `v2.x` prerelease under evaluation) is supported. Legacy `v1` (`Flavenz-2026*`, `ack-full`) releases and older CI artifacts are archived and provided as-is without updates.

## Reporting a vulnerability

Please use GitHub's private vulnerability reporting:

1. Open the repository → **Security** tab → **Report a vulnerability**.
2. Describe the issue, affected variant (`ack-clean` v2.x or archived `v1 ack-full`), release tag, ROM/root stack, and reproduction steps.

**Do not open a public issue** for anything that could be exploited on a device. Public reports will be handled with lower priority and may be removed.

## Scope

- This repository contains **build orchestration, vendored configs/patches, AnyKernel3 packaging, helper scripts, and documentation** — upstream Linux / ACK (`android14-6.1-lts`) kernel vulnerabilities belong to their respective upstream projects.
- In v2.x (`ack-clean`), root solutions (e.g., BakaSU, KernelSU LKM, Magisk) live in `init_boot`, outside this `boot`-only kernel image; report root-manager vulnerabilities to their respective upstream projects.
- **No bounty, no SLA.** Kernels and CI prereleases are provided **AS-IS** with no security guarantee — see the Disclaimer in [README.md](README.md). Always back up `boot` and `init_boot` before flashing, and test unverified builds via `fastboot boot` RAM-only first.

---

## Bahasa Indonesia

Proyek **hobi solo, non-komersial**, dirawat *best-effort* **tanpa tim tester khusus, tanpa bounty, dan tanpa SLA** — hanya **rilis stabil terbaru** (atau prerelease `v2.x` aktif) yang didukung. Rilis `v1` lama (`Flavenz-2026*`, `ack-full`) bersifat arsip tanpa pembaruan. Laporkan kerentanan secara privat lewat tab **Security → Report a vulnerability**; jangan buka issue publik untuk hal yang bisa dieksploitasi. Pada v2.x (`ack-clean`), modul root berada di `init_boot` (terpisah dari kernel `boot`), sehingga kerentanan manager root dilaporkan ke upstream masing-masing. Kernel disediakan **AS-IS** tanpa jaminan keamanan — selalu backup `boot` & `init_boot` sebelum flash.
