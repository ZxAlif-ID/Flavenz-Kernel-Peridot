# Contributing | Berkontribusi

English below — [Bahasa Indonesia](#bahasa-indonesia)

## English

Thanks for your interest in this project. Flavenz Kernel is a **solo hobby, non-commercial** GKI 6.1 (`ack-clean`) kernel build for the Xiaomi POCO F6 / Redmi Turbo 3 (`peridot`), with **no dedicated tester team and no SLA**, provided **AS-IS** — bug reports, device test feedback, and thoughtful pull requests are welcome.

### Reporting issues

- Use the **Bug report** template. Fill in device, ROM + Android version, `init_boot`/root stack (stock non-root, BakaSU LKM, KernelSU LKM, Magisk, etc.), the `ack-clean` release tag or zip name, and what happened.
- If you are reporting on-device test results for a `v2.x-rc.N` or `v2.x-afdo.N` prerelease, please note whether you tested via `fastboot boot` RAM-only first and attach `uname -a`.
- For **flash or boot failures**, attach the **full recovery log as text** (OrangeFox/TWRP → "Copy Log"). Screenshots of logs are hard to work with.
- Feature ideas → the **Feature request** template. Note the project's hard constraints: stock-aligned `schedutil`/`sugov` stability, `ack-clean` (`init_boot`-agnostic, no in-kernel root hooks), and strict Droidspaces kABI safety (no `CFS_BANDWIDTH`, `CGROUP_PIDS`, `CGROUP_DEVICE`, `BRIDGE_NETFILTER`, or `NF_TABLES`).

### Pull requests

- This repository holds **build orchestration** (GitHub Actions workflows & `scripts/ci/`), **vendored configs/patches** (`configs/`, `patches/`), **AnyKernel3 packaging** (`anykernel/`), and **documentation** — upstream kernel sources (`android14-6.1-lts`) are fetched at build time.
- Keep changes minimal and explain the *what* and *why*. Reference existing issues or CI runs where relevant.
- CI is **dispatch-only**: verification builds are dispatched manually by the maintainer after review, so a green check is not automatic on PRs. CI prereleases are compile-verified only until tested on a real device.

### Translations

`README.md` / `README.id.md` and `docs/kernel-context.md` / `docs/kernel-context.en.md` are maintained bilingually. If you change one language version, update its counterpart in the same PR.

---

## Bahasa Indonesia

Terima kasih sudah tertarik. Flavenz Kernel adalah proyek **hobi solo, non-komersial** (`ack-clean` GKI 6.1) untuk Xiaomi POCO F6 / Redmi Turbo 3 (`peridot`), **tanpa tim tester khusus dan tanpa SLA**, disediakan **APA ADANYA (AS-IS)** — laporan bug, umpan balik uji device, dan PR yang rapi selalu diterima.

**Laporan masalah** — pakai template **Bug report** (device, ROM + versi Android, stack root/`init_boot` — non-root stock / BakaSU LKM / KernelSU LKM / Magisk — tag rilis `ack-clean`/nama zip, dan kronologi). Untuk gagal flash/boot, lampirkan **`recovery.log` lengkap sebagai teks** (OrangeFox/TWRP → "Copy Log"), bukan screenshot. Usulan fitur → template **Feature request** (syarat mutlak: stabilitas `schedutil`/`sugov` ala stock, `ack-clean` tanpa hook root in-kernel, serta patuh daftar blokir kABI Droidspaces).

**Pull request** — repo ini berisi orkestrasi build (GitHub Actions & `scripts/ci/`), config/patch vendored (`configs/`, `patches/`), packaging AnyKernel3 (`anykernel/`), dan dokumentasi; source kernel upstream diunduh saat build. Buat perubahan minimal dengan penjelasan *apa* dan *kenapa*. CI hanya berjalan via dispatch manual (`workflow_dispatch`) oleh maintainer setelah review.

**Dokumen dua bahasa** — `README.md` ↔ `README.id.md` dan `docs/kernel-context.md` ↔ `docs/kernel-context.en.md` wajib sinkron EN ↔ ID dalam commit/PR yang sama.
