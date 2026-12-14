# Konteks Build & Arsitektur Kernel — Peridot (POCO F6)

> **Dokumen Kanon (Bahasa Indonesia)** — Terjemahan Inggris: [kernel-context.en.md](kernel-context.en.md).
> Wajib perbarui kedua dokumen secara bersamaan pada setiap perubahan.

---

## Ringkasan Arsitektur v2.0.0 (`ack-clean`)

Mulai **v2.0.0**, Flavenz Kernel beralih dari model `v1 ack-full` (in-kernel KSU-Next + SUSFS) ke arsitektur bersih **`ack-clean` + Droidspaces-only**:

- **Device:** Xiaomi POCO F6 / Redmi Turbo 3 (`peridot`), Qualcomm Snapdragon 8s Gen 3 (`SM8635`)
- **Kernel Base:** Pure ACK `android14-6.1-lts` @ `0c3d559bcd85` (`6.1.138-android14-11`)
- **Scheduler & Tuning:** `schedutil` + `sugov` standar GKI (**nol** `BORE`, `ADIOS`, `BBRv3`, `CAKE`, `MGLRU`, `TEO`, maupun `BOEFFLA_WL_BLOCKER`)
- **Multi-ROM Readiness:** **HyperOS**, **FlymeAIOS 12.6**, **ColorOS**, dan **AOSP** (Android 14/15/16)
- **Root Separation (`init_boot`-agnostic):**
  - Partisi **`boot`** di-flash dengan `Image` Flavenz `ack-clean` + Droidspaces via AnyKernel3 (`block=boot`, `is_slot_device=auto`).
  - Partisi **`init_boot`** **tidak disentuh** oleh installer. Pengguna bebas memakai `init_boot` **stock non-root** (+ Kernel Manager eksternal) **atau** mem-patch `init_boot` milik ROM sendiri secara terpisah dengan **LKM root** (**BakaSU**, **KernelSU LKM**, **Magisk**).
  - **Aturan Kritis:** Jangan pernah melakukan *cross-flash* `init_boot` dari ROM atau versi build yang berbeda.
- **Transparansi Proyek Hobi:** Proyek hobi solo tanpa tim tester khusus dan tanpa SLA. Seluruh prerelease CI (`v*-rc.N`, `v*-afdo.N`) berstatus **compile-verified ≠ boot-tested** (`--prerelease`); uji terlebih dulu via `fastboot boot fla-boot-*.img` (RAM-only) dan selalu backup `boot` + `init_boot`.

---

## Info Kernel Stock Referensi

- **Kernel string stock:** `6.1.138-android14-11-g0c3d559bcd85-ab14529422`
- **Commit prefix ACK:** `0c3d559bcd85`
- **Toolchain stock:** AOSP clang 17.0.2 r487747c + PGO + BOLT + LTO
- **Tipe:** GKI kernel 6.1 (`schedutil` + `sugov`, tanpa WALT)
- **Mengapa tidak bisa memakai stock kernel + Droidspaces:** Stock kernel Xiaomi tidak mengaktifkan namespace Linux yang dibutuhkan Droidspaces (`CONFIG_PID_NS`, `CONFIG_IPC_NS`, `CONFIG_SYSVIPC` + relokasi kABI), sehingga kompilasi kernel GKI tetap wajib dilakukan.

---

## Dekopling Defconfig & Sumber Build Ter-Vendor

Pada `v1`, workflow masih meng-clone `Mohithash/kernel_xiaomi_sm8635` dengan loop fallback branch saat runtime dan mengunduh patch kABI dari GitHub saat build. Pada **v2.0.0**:

1. **Decoupled dari Mohithash runtime clone:** Audit upstream membuktikan `peridot_GKI.config` tidak diperlukan di kernel GKI karena driver hardware board Xiaomi/QTI (`fingerprint`, `haptic`, `thermal`, dll.) berada di `vendor_dlkm` ROM, sedangkan diff `gki_defconfig` Mohithash berisi tweak out-of-tree (`BORE`, `ADIOS`, `BBR`, `CAKE`, `HZ_300`, `UNAME_OVERRIDE`, `BOEFFLA_WL_BLOCKER`). Pada `v2.0.0`, build memakai `arch/arm64/configs/gki_defconfig` bawaan ACK murni + `configs/flavenz-droidspaces.fragment`, sementara `scripts/ci/build-kernel.sh` menambahkan supresi warning Clang 23 ke `scripts/Makefile.extrawarn` (`default-const-init-var-unsafe`, `default-const-init-field-unsafe`, `uninitialized-const-pointer`, `enum-enum-conversion`).
2. **Patch di-vendor lokal:**
   - `patches/001.GKI-below-6.12-fix_sysvipc_kabi_6_7_8.patch` — patch relokasi SYSVIPC (`ANDROID_KABI_RESERVE` slot 6/7/8) agar modul `vendor_dlkm` tetap kompatibel.
   - `patches/0001-kbuild-Add-AutoFDO-support-for-Clang-build-ACK-6.1.patch` — backport plumbing AutoFDO Clang untuk build `-afdo.N`.
3. **Satu Sumber Pin & Skrip Bersama (`scripts/ci/`):**
   - `scripts/ci/pins.env`: menyimpan pin `KERNEL_COMMIT` (`0c3d559bcd85`), versi & SHA-256 **Neutron Clang 23 (`30062026`)**, serta pin commit & checksum **antman** (`0b32c45e3ad83a953b4bc3fd2feb4ad3cc87c1e8`).
   - `scripts/ci/build-kernel.sh`: skrip tunggal untuk CI maupun build lokal agar hasil deterministik dan melewati gerbang kABI yang sama.
   - `scripts/ci/build-boot-image.sh`: repack `Image` ke `fla-boot-*.img` memakai `magiskboot` vendor untuk uji `fastboot boot` RAM-only.
   - `scripts/ci/patch_kernel_mmap.py`: patcher MMAP sintetis untuk konversi `perf.data` AutoFDO.

---

## Matriks Keamanan kABI Droidspaces & Gerbang Keras CI

### 1. Config Aktif (kABI-Safe)

```kconfig
# Wajib Droidspaces + Relokasi kABI SYSVIPC
CONFIG_SYSVIPC=y
CONFIG_PID_NS=y
CONFIG_IPC_NS=y
CONFIG_USER_NS=y
CONFIG_NET_NS=y
CONFIG_UTS_NS=y
CONFIG_POSIX_MQUEUE=y
CONFIG_DEVTMPFS=y
CONFIG_DEVTMPFS_MOUNT=y
CONFIG_TMPFS_POSIX_ACL=y
CONFIG_TMPFS_XATTR=y
CONFIG_NETFILTER_XT_MATCH_ADDRTYPE=y
CONFIG_NETFILTER_XT_MATCH_CONNBYTES=y

# Opsional Droidspaces & Stock GKI yang Aman kABI
CONFIG_MACVLAN=y
CONFIG_IP6_NF_NAT=y
CONFIG_IP6_NF_TARGET_MASQUERADE=y
CONFIG_CGROUP_NET_PRIO=y   # Bawaan stock ACK gki_defconfig (aman kABI)

# Optimasi Build & Simbol
CONFIG_LTO=y
CONFIG_LTO_CLANG=y
CONFIG_LTO_CLANG_THIN=y
CONFIG_KALLSYMS=y
CONFIG_KALLSYMS_ALL=y
```

### 2. Config Terblokir Keras (Bootloop & Policy Hard-Gates)

Build CI **wajib gagal keras (fail-hard)** apabila salah satu simbol berikut aktif (`=y` atau `=m`) di `.config` final:

| Config | Kategori | Alasan Pemblokiran |
|---|---|---|
| `CONFIG_CFS_BANDWIDTH` | **Bootloop kABI** | Mengubah layout struct scheduler (`task_struct`/`cfs_rq`), merusak ABI `vendor_dlkm` → **bootloop** (insiden `2026-10-17`) |
| `CONFIG_CGROUP_PIDS` | **Bootloop kABI** | Mengubah ukuran/offset cgroup kABI → **bootloop** di `peridot` (insiden `2026-10-17`) |
| `CONFIG_CGROUP_DEVICE` | **Bootloop kABI** | Terbukti memicu bootloop pada GKI `peridot` |
| `CONFIG_BRIDGE_NETFILTER` | **Bootloop kABI** | Risiko hook netfilter / bootloop pada vendor `peridot` |
| `CONFIG_NF_TABLES` | **Bootloop kABI** | Risiko ketidakcocokan kABI `vendor_dlkm` → bootloop |
| `CONFIG_KSU`, `CONFIG_KSU_SUSFS` | **Kebijakan `ack-clean`** | Dihapus pada `v2.0.0`; root dikelola secara terpisah di `init_boot` (LKM) |
| `CONFIG_BOEFFLA_WL_BLOCKER` | **Kebijakan Zero-Bloat** | Tidak diizinkan pada varian `ack-clean` |

---

## Konvensi Versi, Tag, & Artefak Rilis (SemVer 2.0.0)

- **Format Tag:** `vMAJOR.MINOR.PATCH[-rc.N|-afdo.N]`
  - `v2.0.0` → **Stable (`Latest`)**, hanya dipromosikan setelah verifikasi boot di perangkat.
  - `v2.0.0-rc.1` → **Release Candidate (`--prerelease`)**, compile-verified only.
  - `v2.0.0-afdo.1` / `v<VER>-afdo.<DATE>` → **AutoFDO (`--prerelease`)**, compile-verified / pengujian AutoFDO.
  - Lini lama `Flavenz-2026*` → **Arsip `v1` (`ack-full`)**.
- **Nama Aset Rilis v2:**
  - `Flavenz-Peridot-v<VER>-ack-clean-gki6.1.138-droidspaces-<DATE>.zip` (build AutoFDO: `Flavenz-Peridot-v<VER>-ack-clean-autofdo-gki6.1.138-droidspaces-<DATE>.zip`)
  - `Flavenz-Peridot-v<VER>-ack-clean-gki6.1.138-Image` (kernel `Image` mentah)
  - `SHA256SUMS.txt`
- **Keamanan Rilis:** Workflow rilis default selalu `--prerelease` (`compile-verified != boot-tested`). Promosi kanal `stable` menolak versi yang mengandung `-` (prerelease suffix).

---

## Arsip Historis `v1` (`ack-full`) & Log Insiden Penting

Bagian ini mempertahankan catatan sejarah teknis dari era `v1` (`ack-full` & `guidix-full`) tanpa dihapus atau diubah faktanya.

### 1. Insiden Historis Utama
- **2026-09-13 — Penghapusan `guidix-full` (Bootloop):** Flavor `guidix-full` (base `GuidixX/kernel_xiaomi_sm8635` branch `16.2`, ACK+CLO) menyebabkan **bootloop on-device** pada ROM NexiunOS V5 (bukti: [`../logs/recovery_20260913.log`](../logs/recovery_20260913.log)). Perangkat dipulihkan dengan restore backup `boot`/`dtbo`/`init_boot`/`vendor_boot` + reflash ROM. Seluruh aset Guidix dihapus dari rilis dan flavor dimatikan permanen.
- **2026-10-17 — Bootloop `CONFIG_CFS_BANDWIDTH` & `CONFIG_CGROUP_PIDS`:** Pengaktifan kedua config opsional Droidspaces ini mengubah struktur kABI GKI 6.1 yang diandalkan modul `vendor_dlkm` Xiaomi sehingga memicu bootloop. Sejak itu keduanya masuk daftar blokir permanen di skrip build dan CI hard-gates.
- **Fix OrangeFox Bootconfig (`a76a91b`):** AK3 base `20231020` gagal mendeteksi slot aktif pada OrangeFox R12 (`Unable to determine active slot. Aborting...`, bukti [`../logs/recovery.log`](../logs/recovery.log)) karena `androidboot.slot_suffix` dikirim melalui `/proc/bootconfig` dan `getprop` tidak ada di PATH installer. Fix: header `block=boot` + `is_slot_device=auto` di `anykernel.sh` serta patch fallback `/system/bin/getprop` + parsing `/proc/bootconfig` di `anykernel/tools/ak3-core.sh`.
- **Fix Duck Detector Build-Time Drift (`7e5880b`):** `KBUILD_BUILD_TIMESTAMP` tidak lagi di-hardcode; workflow menurunkannya secara dinamis dari input `rom_build_date` (epoch `ro.build.date.utc` atau `YYYY-MM-DD`) sehingga `uname -a` selalu cocok dengan tanggal build ROM target.
- **Benchmark Referensi Historis (`v1 ack-full`):** Rilis `Flavenz-20260910` (`v1 ack-full`, KSU-Next + SUSFS + Droidspaces) terverifikasi boot stabil dan mencatat skor **AnTuTu V12.0.1** sebesar **1,644,070** (tanpa cooler, puncak 40,3°C) dan **1,813,737** (dengan cooler aktif, +10,3%, puncak 33,8°C). Detail lengkap: [benchmark/benchmark-ack.md](benchmark/benchmark-ack.md).
- **Arsip `v1` Lainnya (`Flavenz-20261016` & `Flavenz-20261017-afdo`):** Rilis akhir seri `v1 ack-full` dengan KernelSU-Next `66fe35ec` / `f8ab5e81` + SUSFS `v2.3.0`. Kini berstatus arsip setelah migrasi ke `v2.0.0 ack-clean`.
- **Catatan Fork `ZxAlif-ID/Kernel_F6`:** Sudah **DEPRECATED sejak 2026-09-12**; AnyKernel3 di-vendor lokal di `anykernel/` sejak `0af93dc`.

### 2. Log Error-Fix Pipeline Historis (v1 → v2)

| Error / Masalah | Akar Masalah & Fix |
|---|---|
| `ubuntu-22.04` deprecated | Pindah ke `ubuntu-24.04` |
| `inputs.flavor` / `inputs.*` konteks salah | Gunakan `github.event.inputs.*` secara konsisten |
| `Image.gz-dtb` format lama | Gunakan `Image` + `Image.gz` + `dtbs` |
| `ld.lld not found` / `-Wdefault-const-init-*` | Pakai Neutron Clang 23 (`30062026`) + `antman --patch=glibc` + `Makefile.extrawarn` |
| Heredoc `<< 'EOF'` di dalam `run: \|` | Ganti ke `printf '%s\n'` per baris agar YAML parser tidak salah baca EOF |
| `Package AnyKernel3` gagal `exit code 3` | Clone git di runner mati diam-diam → AnyKernel3 di-vendor permanen di `anykernel/` (`0af93dc`) |
| Step packaging sukses tapi 0 artifact | `ZIPPATH` ditulis ke `GITHUB_ENV` lalu dibaca di step yang sama → gunakan variabel shell biasa (`e1d2a62`) |
| Clone ACK `fetch-pack: unexpected disconnect` | Tambah retry 3× dengan backoff eksponensial + `http.lowSpeedLimit`/`http.lowSpeedTime` (`6478ccd`) |
| OrangeFox `Unable to determine active slot` | `block=boot` + `is_slot_device=auto` + fallback `/system/bin/getprop` & `/proc/bootconfig` (`a76a91b`) |
| Zip dalam zip pada aset Releases | Job `release` meng-unwrap berdasarkan konten `anykernel.sh` (bukan `unzip -l \| grep '\.zip$'`, fix `d91e765`) |
| Duck Detector `Build time drift` | `KBUILD_BUILD_TIMESTAMP` diturunkan dari input `rom_build_date` (`7e5880b`) |
| Patch SUSFS `v1` diam-diam gagal (`\|\| echo`) | Di `v1` diperbaiki dengan fail-hard `git apply --check`; di `v2` SUSFS/KSU-Next dihapus total dari `ack-clean` |
| Ketergantungan clone Mohithash & patch kABI eksternal | Di `v2.0.0`, defconfig/fragmen (`configs/`) dan patch kABI (`patches/`) di-vendor lokal + `pins.env` |
| `CONFIG_CFS_BANDWIDTH` / `CONFIG_CGROUP_PIDS` bootloop (`2026-10-17`) | Diblokir permanen oleh gerbang keras `build-kernel.sh` & CI |

---

## Kebijakan Dokumen Dua Bahasa

- **`docs/kernel-context.md`** (file ini, Bahasa Indonesia) adalah sumber kebenaran kanon.
- **`docs/kernel-context.en.md`** adalah terjemahan bahasa Inggris yang wajib tetap sinkron.
- **`README.md`** (EN) ↔ **`README.id.md`** (ID) wajib diperbarui berpasangan.
