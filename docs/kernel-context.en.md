# Kernel Build Context & Architecture — Peridot (POCO F6)

> **English Translation** of [kernel-context.md](kernel-context.md) (Bahasa Indonesia, canonical).
> Keep both files synchronized on every change.

---

## v2.0.0 Architecture Summary (`ack-clean`)

Starting with **v2.0.0**, Flavenz Kernel transitions from the `v1 ack-full` model (in-kernel KSU-Next + SUSFS) to a pure **`ack-clean` + Droidspaces-only** architecture:

- **Device:** Xiaomi POCO F6 / Redmi Turbo 3 (`peridot`), Qualcomm Snapdragon 8s Gen 3 (`SM8635`)
- **Kernel Base:** Pure ACK `android14-6.1-lts` @ `0c3d559bcd85` (`6.1.138-android14-11`)
- **Scheduler & Tuning:** Stock GKI `schedutil` + `sugov` (**zero** `BORE`, `ADIOS`, `BBRv3`, `CAKE`, `MGLRU`, `TEO`, or `BOEFFLA_WL_BLOCKER`)
- **Multi-ROM Readiness:** **HyperOS**, **FlymeAIOS 12.6**, **ColorOS**, and **AOSP** (Android 14/15/16)
- **Root Separation (`init_boot`-agnostic):**
  - The **`boot`** partition is flashed with the clean Flavenz `ack-clean` `Image` + Droidspaces via AnyKernel3 (`block=boot`, `is_slot_device=auto`).
  - The **`init_boot`** partition is **untouched** by the installer. Users may keep their ROM's **stock non-root `init_boot`** (+ external Kernel Manager) **or** separately patch their own ROM's `init_boot` with an **LKM root** (**BakaSU**, **KernelSU LKM**, **Magisk**).
  - **Critical Rule:** Never cross-flash `init_boot` from a different ROM or build.
- **Hobby Project Transparency:** Solo hobby project with no dedicated tester team and no SLA. All CI prereleases (`v*-rc.N`, `v*-afdo.N`) are **compile-verified ≠ boot-tested** (`--prerelease`); test first via `fastboot boot fla-boot-*.img` (RAM-only) and always back up `boot` + `init_boot`.

---

## Stock Kernel Reference Info

- **Stock kernel string:** `6.1.138-android14-11-g0c3d559bcd85-ab14529422`
- **ACK commit prefix:** `0c3d559bcd85`
- **Stock toolchain:** AOSP clang 17.0.2 r487747c + PGO + BOLT + LTO
- **Type:** GKI kernel 6.1 (`schedutil` + `sugov`, no WALT)
- **Why stock kernel + Droidspaces is not possible:** Stock Xiaomi kernels lack the Linux namespaces required by Droidspaces (`CONFIG_PID_NS`, `CONFIG_IPC_NS`, `CONFIG_SYSVIPC` + kABI relocation), making a custom GKI kernel build mandatory.

---

## Defconfig Decoupling & Vendored Build Inputs

In `v1`, workflows cloned `Mohithash/kernel_xiaomi_sm8635` with a dynamic branch-fallback loop at runtime and downloaded the kABI patch during CI runs. In **v2.0.0**:

1. **Decoupled from Mohithash runtime clones:** Upstream diff audit confirmed `peridot_GKI.config` is unnecessary for the GKI image because Xiaomi/QTI board hardware drivers (`fingerprint`, `haptic`, `thermal`, etc.) live in ROM `vendor_dlkm`, while Mohithash's `gki_defconfig` additions are out-of-tree tweaks (`BORE`, `ADIOS`, `BBR`, `CAKE`, `HZ_300`, `UNAME_OVERRIDE`, `BOEFFLA_WL_BLOCKER`). In `v2.0.0`, builds use pure ACK's native `arch/arm64/configs/gki_defconfig` + `configs/flavenz-droidspaces.fragment`, while `scripts/ci/build-kernel.sh` appends Clang 23 warning suppressions to `scripts/Makefile.extrawarn` (`default-const-init-var-unsafe`, `default-const-init-field-unsafe`, `uninitialized-const-pointer`, `enum-enum-conversion`).
2. **Locally vendored patches:**
   - `patches/001.GKI-below-6.12-fix_sysvipc_kabi_6_7_8.patch` — SYSVIPC kABI relocation patch (`ANDROID_KABI_RESERVE` slots 6/7/8) to keep `vendor_dlkm` modules compatible.
   - `patches/0001-kbuild-Add-AutoFDO-support-for-Clang-build-ACK-6.1.patch` — Clang AutoFDO plumbing backport for `-afdo.N` builds.
3. **Single Pin Source & Shared Scripts (`scripts/ci/`):**
   - `scripts/ci/pins.env`: centralizes `KERNEL_COMMIT` (`0c3d559bcd85`), **Neutron Clang 23 (`30062026`)** version & SHA-256, and **antman** commit & checksum (`0b32c45e3ad83a953b4bc3fd2feb4ad3cc87c1e8`).
   - `scripts/ci/build-kernel.sh`: single shared script for both CI and local builds so results are deterministic and pass identical kABI gates.
   - `scripts/ci/build-boot-image.sh`: repacks `Image` into `fla-boot-*.img` using vendored `magiskboot` for RAM-only `fastboot boot` testing.
   - `scripts/ci/patch_kernel_mmap.py`: synthetic MMAP patcher for AutoFDO `perf.data` conversion.

---

## Droidspaces kABI Safety Matrix & CI Hard-Gates

### 1. Enabled Configs (kABI-Safe)

```kconfig
# Mandatory Droidspaces + SYSVIPC kABI Relocation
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

# kABI-Safe Optional Droidspaces & Stock GKI Configs
CONFIG_MACVLAN=y
CONFIG_IP6_NF_NAT=y
CONFIG_IP6_NF_TARGET_MASQUERADE=y
CONFIG_CGROUP_NET_PRIO=y   # Stock ACK gki_defconfig default (kABI-safe)

# Build Optimization & Symbols
CONFIG_LTO=y
CONFIG_LTO_CLANG=y
CONFIG_LTO_CLANG_THIN=y
CONFIG_KALLSYMS=y
CONFIG_KALLSYMS_ALL=y
```

### 2. Hard-Blocked Configs (Bootloop & Policy Hard-Gates)

CI builds **must fail hard** if any of the following symbols are enabled (`=y` or `=m`) in the final `.config`:

| Config | Category | Reason Blocked |
|---|---|---|
| `CONFIG_CFS_BANDWIDTH` | **kABI Bootloop** | Alters scheduler struct layout (`task_struct`/`cfs_rq`), breaking `vendor_dlkm` ABI → **bootloop** (`2026-10-17` incident) |
| `CONFIG_CGROUP_PIDS` | **kABI Bootloop** | Alters cgroup kABI layout/offsets → **bootloop** on `peridot` (`2026-10-17` incident) |
| `CONFIG_CGROUP_DEVICE` | **kABI Bootloop** | Proven bootloop risk on `peridot` GKI |
| `CONFIG_BRIDGE_NETFILTER` | **kABI Bootloop** | Netfilter hook / bootloop risk on `peridot` vendor |
| `CONFIG_NF_TABLES` | **kABI Bootloop** | `vendor_dlkm` kABI incompatibility → bootloop risk |
| `CONFIG_KSU`, `CONFIG_KSU_SUSFS` | **`ack-clean` Policy** | Removed in `v2.0.0`; root lives independently in `init_boot` (LKM) |
| `CONFIG_BOEFFLA_WL_BLOCKER` | **Zero-Bloat Policy** | Disallowed in `ack-clean` |

---

## Versioning, Tagging & Release Asset Conventions (SemVer 2.0.0)

- **Tag Format:** `vMAJOR.MINOR.PATCH[-rc.N|-afdo.N]`
  - `v2.0.0` → **Stable (`Latest`)**, promoted only after on-device boot verification.
  - `v2.0.0-rc.1` → **Release Candidate (`--prerelease`)**, compile-verified only.
  - `v2.0.0-afdo.1` / `v<VER>-afdo.<DATE>` → **AutoFDO (`--prerelease`)**, compile-verified / AutoFDO testing.
  - Legacy `Flavenz-2026*` line → **Archived `v1` (`ack-full`)**.
- **Standard v2 Release Assets:**
  - `Flavenz-Peridot-v<VER>-ack-clean-gki6.1.138-droidspaces-<DATE>.zip` (AutoFDO builds: `Flavenz-Peridot-v<VER>-ack-clean-autofdo-gki6.1.138-droidspaces-<DATE>.zip`)
  - `Flavenz-Peridot-v<VER>-ack-clean-gki6.1.138-Image` (raw kernel `Image`)
  - `SHA256SUMS.txt`
- **Release Safety:** Release workflows default to `--prerelease` (`compile-verified != boot-tested`). Stable channel promotion rejects any `-` prerelease suffix.

---

## Historical `v1` (`ack-full`) Archive & Incident Log

This section preserves the technical history from the `v1` (`ack-full` & `guidix-full`) era intact without erasing or falsifying past findings.

### 1. Key Historical Incidents
- **2026-09-13 — `guidix-full` Removal (Bootloop):** The `guidix-full` flavor (`GuidixX/kernel_xiaomi_sm8635` branch `16.2`, ACK+CLO) caused an **on-device bootloop** on the NexiunOS V5 ROM (evidence: [`../logs/recovery_20260913.log`](../logs/recovery_20260913.log)). The device was recovered by restoring `boot`/`dtbo`/`init_boot`/`vendor_boot` backups and re-flashing the ROM. All Guidix assets were removed and the flavor was permanently retired.
- **2026-10-17 — `CONFIG_CFS_BANDWIDTH` & `CONFIG_CGROUP_PIDS` Bootloop:** Enabling these optional Droidspaces configs broke GKI 6.1 kABI compatibility with Xiaomi's `vendor_dlkm` modules and caused a bootloop. Both are permanently blocked by build scripts and CI hard-gates.
- **OrangeFox Bootconfig Fix (`a76a91b`):** Base AK3 `20231020` failed active-slot detection on OrangeFox R12 (`Unable to determine active slot. Aborting...`, evidence: [`../logs/recovery.log`](../logs/recovery.log)) because `androidboot.slot_suffix` arrives via `/proc/bootconfig` and `getprop` is absent from the installer PATH. Fix: `block=boot` + `is_slot_device=auto` in `anykernel.sh`, plus `/system/bin/getprop` and `/proc/bootconfig` fallbacks in `anykernel/tools/ak3-core.sh`.
- **Duck Detector Build-Time Drift Fix (`7e5880b`):** Stopped hardcoding `KBUILD_BUILD_TIMESTAMP`; workflows derive it dynamically from `rom_build_date` (`ro.build.date.utc` epoch or `YYYY-MM-DD`) so `uname -a` matches the installed ROM's build date.
- **Historical Reference Benchmark (`v1 ack-full`):** Release `Flavenz-20260910` (`v1 ack-full`, KSU-Next + SUSFS + Droidspaces) was boot-verified and recorded **AnTuTu V12.0.1** scores of **1,644,070** (no cooler, 40.3°C peak) and **1,813,737** (active cooler, +10.3%, 33.8°C peak). Full details: [benchmark/benchmark-ack.md](benchmark/benchmark-ack.md).
- **Other Archived `v1` Releases (`Flavenz-20261016` & `Flavenz-20261017-afdo`):** Final `v1 ack-full` releases with KernelSU-Next `66fe35ec` / `f8ab5e81` + SUSFS `v2.3.0`. Now archived following the migration to `v2.0.0 ack-clean`.
- **Fork Note (`ZxAlif-ID/Kernel_F6`):** **DEPRECATED since 2026-09-12**; AnyKernel3 has been vendored locally under `anykernel/` since `0af93dc`.

### 2. Historical Pipeline Error-Fix Log (`v1` → `v2`)

| Error / Issue | Root Cause & Fix |
|---|---|
| `ubuntu-22.04` deprecated | Switched to `ubuntu-24.04` |
| `inputs.flavor` / `inputs.*` wrong context | Use `github.event.inputs.*` consistently |
| Legacy `Image.gz-dtb` format | Build `Image` + `Image.gz` + `dtbs` |
| `ld.lld not found` / `-Wdefault-const-init-*` | Use Neutron Clang 23 (`30062026`) + `antman --patch=glibc` + `Makefile.extrawarn` |
| Heredoc `<< 'EOF'` inside `run: \|` | Replaced with per-line `printf '%s\n'` so YAML parsers never misread EOF |
| `Package AnyKernel3` failed with `exit code 3` | Git clones died silently on the runner → permanently vendored `anykernel/` (`0af93dc`) |
| Packaging step succeeded with 0 artifacts | `ZIPPATH` written to `GITHUB_ENV` then read in the same step → use plain shell vars (`e1d2a62`) |
| ACK clone `fetch-pack: unexpected disconnect` | Added 3× retry with exponential backoff + `http.lowSpeedLimit`/`http.lowSpeedTime` (`6478ccd`) |
| OrangeFox `Unable to determine active slot` | `block=boot` + `is_slot_device=auto` + `/system/bin/getprop` & `/proc/bootconfig` fallbacks (`a76a91b`) |
| Zip-in-zip in Releases assets | `release` job unwraps based on `anykernel.sh` presence (never `unzip -l \| grep '\.zip$'`, fix `d91e765`) |
| Duck Detector `Build time drift` | Derive `KBUILD_BUILD_TIMESTAMP` dynamically from `rom_build_date` (`7e5880b`) |
| `v1` SUSFS patch silently failing (`\|\| echo`) | Fixed in `v1` with fail-hard `git apply --check`; in `v2`, SUSFS/KSU-Next removed entirely from `ack-clean` |
| External Mohithash clone & kABI patch fragility | In `v2.0.0`, defconfigs/fragments (`configs/`) and kABI patch (`patches/`) are vendored locally + `pins.env` |
| `CONFIG_CFS_BANDWIDTH` / `CONFIG_CGROUP_PIDS` bootloop (`2026-10-17`) | Permanently blocked by `build-kernel.sh` and CI hard-gates |

---

## Bilingual Document Policy

- **`docs/kernel-context.md`** (Bahasa Indonesia) is the canonical source of truth.
- **`docs/kernel-context.en.md`** (this file) is the English translation and must stay in sync.
- **`README.md`** (EN) ↔ **`README.id.md`** (ID) must always be updated together.
