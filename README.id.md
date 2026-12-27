# Flavenz Kernel untuk Xiaomi POCO F6 (Peridot)

<div align="center">

[![Kernel Version](https://img.shields.io/badge/Kernel-6.1.138--android14--11-blue.svg)](https://kernel.org)
[![Multi-ROM](https://img.shields.io/badge/Multi--ROM-HyperOS%20%C2%B7%20FlymeAIOS%20%C2%B7%20ColorOS%20%C2%B7%20AOSP-green.svg)](https://android.com)
[![Variant](https://img.shields.io/badge/Flavors-clean%20%C2%B7%20opt--in%20root-teal.svg)](#ikhtisar)
[![Droidspaces](https://img.shields.io/badge/Droidspaces-v7.5.0%20Ready-purple.svg)](#matriks-keamanan-kabi-droidspaces)
[![License](https://img.shields.io/badge/License-GPL--2.0-yellow.svg)](LICENSE)
[![Release](https://img.shields.io/github/v/release/ZxAlif-ID/Flavenz-Kernel-Peridot?logo=github)](https://github.com/ZxAlif-ID/Flavenz-Kernel-Peridot/releases/latest)

*Kernel GKI 6.1 bersih selaras stock untuk `peridot` — dirancang untuk stabilitas multi-ROM, bebas kunci manager root, dan dukungan container Droidspaces.*

**🌐 Bahasa / Language: [Bahasa Indonesia](README.id.md) | [English](README.md)**

</div>

---

> [!WARNING]
> **Pemberitahuan Proyek Hobi & Keselamatan (Wajib Dibaca Sebelum Flash)**
> - **Proyek hobi solo — TANPA tim tester khusus dan TANPA SLA.** Setiap build dirawat *best-effort* oleh satu pengembang.
> - **Prerelease CI (`v*-rc.N`, `v*-afdo.N`) hanya terverifikasi kompilasi (compile-verified) — BELUM boot-tested.** Rilis hanya dipromosikan ke `Latest` stabil (`vMAJOR.MINOR.PATCH`) setelah teruji di perangkat nyata.
> - **Uji dari RAM terlebih dulu:** Gunakan `fastboot boot` dengan `fla-boot-*.img` (dari workflow Boot-Test Image) sebelum mem-flash partisi; jika gagal boot dari RAM, reboot biasa langsung kembali ke kondisi semula.
> - **Selalu backup `boot` dan `init_boot`** sebelum mem-flash apa pun.

---

## 🌟 Ikhtisar

**Flavenz Kernel** adalah kernel GKI 6.1 kustom yang bersih untuk **Xiaomi POCO F6 / Redmi Turbo 3** (`peridot`) berbasis chipset Qualcomm Snapdragon 8s Gen 3 (`SM8635`).

Mulai **v2.0.0**, Flavenz Kernel berpusat pada core **`clean` yang netral (manager-agnostic)** dengan flavor opsional berbasis kebutuhan pribadi atau permintaan komunitas:

| Flavor | Base | Filosofi |
|---|---|---|
| **`clean`** (Core) | ACK murni `android14-6.1-lts` @ `0c3d559bcd85` (`6.1.138-android14-11`) + fragmen Droidspaces v7.5.0 | `schedutil` + `sugov` selaras stock, Droidspaces (`kABI-safe`) saja, **nol** root/hiding bawaan, **nol** tweak — bebas dipasangkan dengan manager root apa pun atau non-root |
| **Flavor opsional in-kernel** (mis. `bakasu-susfs` di `v2.1.0`) | Base `clean` yang sama + patchset opt-in yang di-pin | Ditambahkan secara dinamis sesuai pemakaian pribadi atau permintaan jika ada relawan beta tester |

- **Kebijakan Zero Bloat:** Bebas dari scheduler eksperimental (`BORE`, `ADIOS`), tanpa patch `BBRv3`/`CAKE`/`MGLRU`/`TEO`, dan tanpa wakelock blocker pihak ketiga (`BOEFFLA_WL_BLOCKER`).
- **Bebas Kunci Manager:** Ini proyek hobi pribadi — core kernel tetap netral dan tidak mewajibkan satu manager root tertentu.
- **Request Flavor Baru / Beta Testing:** Kalau butuh manager root atau patchset lain, silakan buka **Feature Request** di Issues lengkap dengan repo upstream, tag/commit yang di-pin, dan info perangkat/ROM. Penambahan flavor bersifat *best-effort* jika ada relawan yang memang mau membantu uji boot — **sukarela & tidak dibayar**, karena ini proyek hobi solo. Wajib backup `boot` dan `init_boot` sebelum menguji.
- **Arsip Historis:** Flavor lama `guidix-full` (dihapus `2026-09-13` setelah bootloop, `logs/recovery_20260913.log`) dan rilis lama berbasis tanggal telah dibersihkan dari halaman Releases; lihat [`docs/postmortem-v2.1-bootloop.md`](docs/postmortem-v2.1-bootloop.md) sebagai catatan pelajaran.

---

## 🧩 Arsitektur Multi-ROM & Pemisahan `boot` vs `init_boot`

Flavenz `v2.0.0` (`ack-clean`) memisahkan kernel GKI (`boot`) dari ramdisk dan solusi root milik ROM (`init_boot`):

| Partisi | Yang Dilakukan Flavenz `ack-clean` | Pilihan Pengguna |
|---|---|---|
| **`boot`** | Diganti oleh AnyKernel3 (`block=boot`, `is_slot_device=auto`) berisi `Image` Flavenz `6.1.138-android14-11` bersih + namespace Droidspaces (`schedutil`/`sugov`) | Image `boot` bersih yang sama kompatibel lintas **HyperOS**, **FlymeAIOS 12.6**, **ColorOS**, dan **AOSP** (Android 14/15/16) |
| **`init_boot`** | **Tidak disentuh** oleh AnyKernel3 (`init_boot`-agnostic) | Tetap pakai **`init_boot` stock non-root**, patch `init_boot` milik ROM sendiri dengan manager root LKM pilihanmu, atau pakai flavor opsional in-kernel jika tersedia |

> [!CAUTION]
> **JANGAN PERNAH melakukan cross-flash `init_boot` dari ROM atau build yang berbeda!**
> Selalu pertahankan atau patch `init_boot.img` yang diekstrak dari **ROM yang sama persis** yang sedang terpasang di perangkat Anda. Cross-flash `init_boot` memicu bootloop atau kerusakan layanan sistem apa pun kernel yang dipakai.

---

## 🛡️ Matriks Keamanan kABI Droidspaces

GKI 6.1 mewajibkan kompatibilitas Kernel ABI (kABI) yang ketat terhadap modul `vendor_dlkm` Xiaomi. Flavenz `v2.0.0` menerapkan pengaktifan config yang aman sekaligus **blokir keras (hard-fail) di CI** agar opsi perusak kABI tidak pernah lolos ke build:

### Diaktifkan (kABI-Safe)

| Config | Fungsi |
|---|---|
| `CONFIG_SYSVIPC=y` | System V IPC wajib + patch relokasi kABI GKI 6.1 (`ANDROID_KABI_RESERVE` slot 6/7/8) |
| `CONFIG_PID_NS=y`, `CONFIG_IPC_NS=y`, `CONFIG_USER_NS=y`, `CONFIG_NET_NS=y`, `CONFIG_UTS_NS=y` | Isolasi namespace Linux penuh untuk container Droidspaces |
| `CONFIG_POSIX_MQUEUE=y`, `CONFIG_DEVTMPFS=y`, `CONFIG_DEVTMPFS_MOUNT=y` | Antrean IPC container & manajemen device node |
| `CONFIG_TMPFS_POSIX_ACL=y`, `CONFIG_TMPFS_XATTR=y`, `CONFIG_NETFILTER_XT_MATCH_ADDRTYPE=y`, `CONFIG_NETFILTER_XT_MATCH_CONNBYTES=y` | Atribut filesystem container & dukungan match netfilter |
| `CONFIG_MACVLAN=y`, `CONFIG_IP6_NF_NAT=y`, `CONFIG_IP6_NF_TARGET_MASQUERADE=y`, `CONFIG_CGROUP_NET_PRIO=y` | Dukungan interface jaringan virtual, IPv6 NAT & cgroup net_prio stock GKI yang aman kABI |
| `CONFIG_LTO=y`, `CONFIG_LTO_CLANG=y`, `CONFIG_LTO_CLANG_THIN=y`, `CONFIG_KALLSYMS=y`, `CONFIG_KALLSYMS_ALL=y` | Optimasi ThinLTO & tabel simbol kernel lengkap |

### Diblokir Keras (Gerbang Anti-Bootloop / Kebijakan)

| Config | Status | Alasan |
|---|---|---|
| `CONFIG_CFS_BANDWIDTH` | **BLOKIR KERAS** | Mengubah layout `task_struct` / `cfs_rq` → merusak kABI `vendor_dlkm` → bootloop (insiden `2026-10-17`) |
| `CONFIG_CGROUP_PIDS` | **BLOKIR KERAS** | Mengubah layout kABI cgroup → bootloop di `peridot` (insiden `2026-10-17`) |
| `CONFIG_CGROUP_DEVICE` | **BLOKIR KERAS** | Terbukti berisiko bootloop pada GKI SM8635 `peridot` |
| `CONFIG_BRIDGE_NETFILTER` | **BLOKIR KERAS** | Risiko kerusakan hook netfilter / bootloop |
| `CONFIG_NF_TABLES` | **BLOKIR KERAS** | Tidak kompatibel dengan modul vendor `peridot` → risiko bootloop |
| `CONFIG_KSU*`, `CONFIG_BOEFFLA_WL_BLOCKER` | **BLOKIR KERAS** | Dilarang di `ack-clean` agar `boot` tetap murni dan `init_boot`-agnostic |

---

## 🏷️ Versi & Kanal Rilis (SemVer 2.0.0)

Mulai **v2.0.0**, seluruh tag dan aset rilis mengikuti **SemVer 2.0.0**:

| Kanal | Format Tag | Status GitHub Release | Arti |
|---|---|---|---|
| **Stabil** | `vMAJOR.MINOR.PATCH` (mis. `v2.0.0`) | `Latest` (`prerelease=false`) | Dipromosikan **hanya** setelah verifikasi boot di perangkat nyata |
| **Release Candidate** | `vMAJOR.MINOR.PATCH-rc.N` (mis. `v2.0.0-rc.1`) | `Pre-release` (`--prerelease`) | Build CI terverifikasi kompilasi; **BELUM boot-tested** |
| **AutoFDO** | `vMAJOR.MINOR.PATCH-afdo.N` (mis. `v2.0.0-afdo.1`) | `Pre-release` (`--prerelease`) | Build plumbing/profil AutoFDO; **BELUM boot-tested** |

### Aset Rilis Standar v2.1+ (ZIP-only)
- `Flavenz-Peridot-v<VER>-clean-droidspaces.zip` — Zip flashable AnyKernel3 (`boot` saja, tanpa root bawaan)
- `Flavenz-Peridot-v<VER>-<flavor-opsional>-droidspaces.zip` — Zip flashable AnyKernel3 untuk flavor opt-in yang aktif (mis. `bakasu-susfs` pada `v2.1.0`)
- `SHA256SUMS.txt` — Checksum SHA-256 untuk seluruh aset rilis

> **Catatan Pelajaran & Kebersihan Rilis:** Hanya build yang sudah *boot-verified* yang tampil di halaman Releases (`Latest`). Tag prerelease (`v*-rc.N`) dipakai bila perlu untuk pengujian. Analisis insiden dan pencegahan permanen ada di [`docs/postmortem-v2.1-bootloop.md`](docs/postmortem-v2.1-bootloop.md) (`logs/` dan `.github/workflows/build-autofdo.yml` dipertahankan sebagai catatan pelajaran).

---

## 📁 Struktur Repositori

```tree
Flavenz-Kernel-Peridot/
├── .github/
│   ├── ISSUE_TEMPLATE/              # Template bug report & feature request
│   └── workflows/                   # Workflow CI build, AutoFDO, boot-test image, patch & verifikasi
├── anykernel/                       # AnyKernel3 vendored (block=boot, fix bootconfig OrangeFox)
├── configs/
│   └── flavenz-droidspaces.fragment # Fragmen Droidspaces kABI-safe teraudit (base gki_defconfig ACK)
├── docs/
│   ├── benchmark/
│   │   └── benchmark-ack.md         # Data benchmark historis v1 (ack-full) AnTuTu (EN + ID)
│   ├── index.html                   # Laman GitHub Pages (laporan benchmark historis v1)
│   ├── kernel-context.md            # Dokumentasi teknis & log error (Bahasa Indonesia, kanon)
│   ├── kernel-context.en.md         # Terjemahan Inggris (sinkron dengan dokumen kanon ID)
│   └── perf_analysis.md             # Catatan profiling performa & termal perangkat
├── logs/                            # Log recovery & perbandingan zip (termasuk recovery_20260913.log)
├── media/
│   └── ack-build-kernel/            # Laporan HTML benchmark historis v1 & screenshot
├── modules/                         # Modul tuning performa pendamping (opsional untuk pengguna root)
├── patches/
│   ├── 001.GKI-below-6.12-fix_sysvipc_kabi_6_7_8.patch
│   └── 0001-kbuild-Add-AutoFDO-support-for-Clang-build-ACK-6.1.patch
├── scripts/
│   └── ci/
│       ├── pins.env                 # Pin commit ACK, Neutron Clang & checksum antman
│       ├── build-kernel.sh          # Skrip build ack-clean bersama (CI & lokal) + gerbang kABI
│       ├── build-boot-image.sh      # Repack Image menjadi fla-boot-*.img untuk uji RAM fastboot
│       └── patch_kernel_mmap.py     # Patcher MMAP sintetis untuk konversi perf.data AutoFDO
├── template/                        # Zip template AK3 referensi
├── flavenz_tools.sh                 # CLI interaktif di perangkat (dashboard, AutoFDO, dynamic GitHub DL)
├── flavenz_diag.sh                  # Skrip diagnostic dump di perangkat
├── flavenz_perf.sh                  # Skrip tuning userspace pendamping
├── CHANGELOG.md / CITATION.cff / CODE_OF_CONDUCT.md / CONTRIBUTING.md
├── LICENSE / README.md / README.id.md / SECURITY.md
```

> Source ACK upstream (`android14-6.1-lts` @ `0c3d559bcd85`) dan Neutron Clang diunduh serta diverifikasi checksum-nya saat build; `configs/`, `patches/`, dan `anykernel/` di-vendor langsung di repo ini untuk build yang deterministik.

---

## 📦 Unduhan & Cara Flash

### 1. Unduh & Verifikasi Integritas
1. Buka **[GitHub Releases](https://github.com/ZxAlif-ID/Flavenz-Kernel-Peridot/releases)** (atau gunakan `flavenz_tools.sh` di perangkat).
2. Pilih rilis **Stabil (`vMAJOR.MINOR.PATCH`)** untuk pemakaian harian; prerelease (`-rc.N` / `-afdo.N`) hanya terverifikasi kompilasi.
3. Unduh `Flavenz-Peridot-v<VER>-ack-clean-gki6.1.138-droidspaces-<DATE>.zip` dan `SHA256SUMS.txt`.
4. Verifikasi integritas: `sha256sum -c SHA256SUMS.txt`.

### 2. Disarankan: Uji Boot RAM-Only (`fastboot boot`)
Sebelum mem-flash secara permanen — terutama untuk prerelease `-rc.N` atau `-afdo.N` — uji via `fla-boot-*.img` (dihasilkan oleh workflow Boot-Test Image menggunakan header `boot.img` stock Anda):
```bash
fastboot boot fla-boot-<DATE>.img
```
Perintah ini menjalankan kernel dari RAM tanpa menulis ke partisi; reboot biasa langsung mengembalikan kernel sebelumnya.

### 3. Flash via Custom Recovery (`boot` saja)
1. Reboot ke custom recovery (**OrangeFox**, **TWRP**, atau **NEBULA**).
2. **Backup partisi `boot` dan `init_boot`** sebelum melanjutkan.
3. Flash `Flavenz-Peridot-v<VER>-ack-clean-gki6.1.138-droidspaces-<DATE>.zip` (hanya mem-flash `boot`; `init_boot` tidak tersentuh).
4. Wipe Dalvik/Cache (opsional) dan reboot ke System.
5. *(Opsional)* Pertahankan `init_boot` stock non-root, atau patch `init_boot` milik ROM Anda sendiri secara terpisah dengan root LKM pilihan (**BakaSU**, **KernelSU LKM**, atau **Magisk**).

---

## 📊 Benchmark — Referensi Historis (`v1 ack-full`)

> [!NOTE]
> Skor AnTuTu V12.0.1 di bawah adalah **Referensi Historis dari `v1` (`ack-full`, rilis `Flavenz-20260910`)**. Benchmark khusus **`v2` (`ack-clean`)** akan dipublikasikan setelah `v2.0.0` terverifikasi di perangkat pada berbagai ROM target.

| AnTuTu V12.0.1 (`v1 ack-full`) | Tanpa cooler | Dengan cooler | Δ |
|---|---:|---:|---:|
| **Total** | 1,644,070 | **1,813,737** | **+10,3%** |
| CPU | 471,867 | 545,611 | +15,6% |
| GPU (Adreno 735) | 446,626 | 446,506 | −0,0% |
| Memory | 353,002 | 400,412 | +13,4% |
| UX | 372,575 | 421,208 | +13,1% |

Suhu puncak: `40,3°C` → `33,8°C` dengan cooler aktif (`−6,5°C`). Rincian historis lengkap: **[docs/benchmark/benchmark-ack.md](docs/benchmark/benchmark-ack.md)** · HTML interaktif: **[media/ack-build-kernel/Antutu-Ack.html](media/ack-build-kernel/Antutu-Ack.html)** · **[GitHub Pages](https://zxalif-id.github.io/Flavenz-Kernel-Peridot/)**.

---

## ⚙️ Sorotan Pipeline Build

- **Satu Skrip Build Bersama (`scripts/ci/build-kernel.sh` + `scripts/ci/pins.env`):** CI dan build lokal memakai pin commit ACK (`0c3d559bcd85`), Neutron Clang (`30062026`) + verifikasi SHA-256 `antman`, `gki_defconfig` bawaan ACK + `configs/flavenz-droidspaces.fragment` (tanpa clone Mohithash karena driver board Xiaomi/QTI ada di `vendor_dlkm` ROM), supresi warning Clang 23 di `scripts/Makefile.extrawarn`, dan gerbang kABI yang identik.
- **Timestamp Build Sinkron ROM (`rom_build_date`):** Menurunkan `KBUILD_BUILD_TIMESTAMP` dari `ro.build.date` / `ro.build.date.utc` ROM target agar `uname -a` selaras dengan metadata build sistem (mencegah Duck Detector build-time drift).
- **Perbaikan Deteksi Slot Bootconfig OrangeFox:** Folder `anykernel/` vendored memakai `block=boot` + `is_slot_device=auto` dan menambal `tools/ak3-core.sh` dengan fallback `/system/bin/getprop` dan parsing `/proc/bootconfig`.
- **Gerbang Keamanan Prerelease:** Workflow rilis default memakai `--prerelease` (`compile-verified != boot-tested`). Promosi stabil (`vMAJOR.MINOR.PATCH`) menolak suffix `-` prerelease dan mewajibkan konfirmasi eksplisit.

Lihat **[docs/kernel-context.md](docs/kernel-context.md)** (kanon ID) atau **[docs/kernel-context.en.md](docs/kernel-context.en.md)** (EN) untuk arsitektur teknis lengkap dan log insiden historis.

---

## 🌐 Dokumentasi

| Dokumen | Bahasa | Isi |
|---|---|---|
| [README.md](README.md) | English | Ikhtisar, peringatan keselamatan, panduan `boot`/`init_boot`, unduhan |
| [docs/kernel-context.md](docs/kernel-context.md) | Bahasa Indonesia (kanon) | Arsitektur v2.0.0, matriks kABI, gerbang CI, log error historis |
| [docs/kernel-context.en.md](docs/kernel-context.en.md) | English | Terjemahan penuh `docs/kernel-context.md` |
| [docs/benchmark/benchmark-ack.md](docs/benchmark/benchmark-ack.md) | EN + ID | Data benchmark historis `v1 ack-full` AnTuTu V12.0.1 |
| [docs/perf_analysis.md](docs/perf_analysis.md) | Bahasa Indonesia | Catatan profiling performa & termal perangkat |
| [CHANGELOG.md](CHANGELOG.md) | English | Riwayat rilis SemVer 2.0.0 & Keep a Changelog 1.1.0 |
| [CONTRIBUTING.md](CONTRIBUTING.md) | EN + ID | Panduan pelaporan bug & PR |
| [SECURITY.md](SECURITY.md) | EN + ID | Kebijakan pelaporan kerentanan secara privat |

---

## ⚠️ Disclaimer

> [!IMPORTANT]
> **Ini proyek hobi solo, non-komersial.** Disediakan **APA ADANYA (AS-IS)**, **tanpa jaminan** dalam bentuk apa pun, tersurat maupun tersirat, serta **tanpa tim tester khusus maupun SLA**.
>
> - **Anda bertanggung jawab penuh atas apa pun yang Anda lakukan dengan kernel ini.** Bootloop, soft/hard brick, kehilangan data, atau ketidakstabilan sistem adalah **risiko Anda sepenuhnya**.
> - **Keamanan tidak diaudit formal maupun dijamin.** Flash sesuai pertimbangan sendiri.
> - Selalu backup partisi **`boot`** dan **`init_boot`** (serta data pribadi) sebelum mem-flash, dan uji prerelease lewat `fastboot boot` RAM-only terlebih dulu.

---

## 🤝 Kredit & Ucapan Terima Kasih

- **Google:** Android Common Kernel (`android14-6.1-lts`)
- **Qualcomm:** Baseline platform Snapdragon 8s Gen 3 (`SM8635`)
- **Mohithash:** Referensi awal defconfig GKI `peridot`
- **ravindu644 / Droidspaces:** Arsitektur namespace container & patch kABI SYSVIPC GKI 6.1
- **osm0sis:** Framework dasar AnyKernel3
- **Flavenz / ZxAlif-ID:** Pemeliharaan, rekayasa CI, gerbang kABI, dan packaging

---

## 📄 Lisensi

Didistribusikan di bawah **GNU General Public License v2.0** — lihat [LICENSE](LICENSE).
Source kernel upstream milik proyek masing-masing (Google ACK, Linux Kernel, Droidspaces, AnyKernel3).
