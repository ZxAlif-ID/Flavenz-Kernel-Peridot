# Flavenz Kernel for Xiaomi POCO F6 (Peridot)

<div align="center">

[![Kernel Version](https://img.shields.io/badge/Kernel-6.1.138--android14--11-blue.svg)](https://kernel.org)
[![Multi-ROM](https://img.shields.io/badge/Multi--ROM-HyperOS%20%C2%B7%20FlymeAIOS%20%C2%B7%20ColorOS%20%C2%B7%20AOSP-green.svg)](https://android.com)
[![Variant](https://img.shields.io/badge/Flavors-clean%20%C2%B7%20opt--in%20root-teal.svg)](#overview)
[![Droidspaces](https://img.shields.io/badge/Droidspaces-v7.5.0%20Ready-purple.svg)](#droidspaces-kabi-safety-matrix)
[![License](https://img.shields.io/badge/License-GPL--2.0-yellow.svg)](LICENSE)
[![Release](https://img.shields.io/github/v/release/ZxAlif-ID/Flavenz-Kernel-Peridot?logo=github)](https://github.com/ZxAlif-ID/Flavenz-Kernel-Peridot/releases/latest)

*Clean, stock-aligned GKI 6.1 kernel for `peridot` — engineered for multi-ROM stability, manager-agnostic root freedom, and Droidspaces container support.*

**🌐 Language / Bahasa: [English](README.md) | [Bahasa Indonesia](README.id.md)**

</div>

---

> [!WARNING]
> **Hobby Project & Safety Notice (Read Before Flashing)**
> - **Solo hobby project — NO dedicated tester team and NO SLA.** Every build is maintained best-effort by a single developer.
> - **CI prereleases (`v*-rc.N`, `v*-afdo.N`) are compile-verified ONLY — NOT boot-tested.** A release is promoted to `Latest` stable (`vMAJOR.MINOR.PATCH`) only after on-device verification.
> - **Test RAM-only first:** Use `fastboot boot` with `fla-boot-*.img` (from the Boot-Test Image workflow) before flashing to partitions; a failed RAM boot recovers cleanly on reboot.
> - **Always back up `boot` and `init_boot`** before flashing anything.

---

## 🌟 Overview

**Flavenz Kernel** is a clean GKI 6.1 custom kernel for the **Xiaomi POCO F6 / Redmi Turbo 3** (`peridot`), powered by the Qualcomm Snapdragon 8s Gen 3 (`SM8635`) chipset.

Starting with **v2.0.0**, Flavenz Kernel centers on a **manager-agnostic `clean` core** with optional in-kernel flavors built around personal use or community requests:

| Flavor | Base | Philosophy |
|---|---|---|
| **`clean`** (Core) | Pure ACK `android14-6.1-lts` @ `0c3d559bcd85` (`6.1.138-android14-11`) + Droidspaces v7.5.0 parity fragment | Stock-aligned `schedutil` + `sugov`, Droidspaces (`kABI-safe`) only, **zero** built-in root/hiding patches, **zero** tweaks — free to pair with any root manager or non-root |
| **Optional in-kernel flavors** (e.g. `bakasu-susfs` in `v2.1.0`) | Same `clean` base + pinned opt-in patchset | Added dynamically based on personal daily use or community request when volunteer beta testers are available |

- **Zero Bloat Policy:** No experimental schedulers (`BORE`, `ADIOS`), no `BBRv3`/`CAKE`/`MGLRU`/`TEO` patches, and no third-party wake-lock blockers (`BOEFFLA_WL_BLOCKER`).
- **No Single Manager Lock-In:** This is a personal hobby project — the core stays neutral and does not require any specific root manager.
- **Requesting a New Flavor / Beta Testing:** If you want an additional root manager or patchset flavor, open a **Feature Request** in Issues with the upstream repo, pinned tag/commit, and your device/ROM details. New flavors are added best-effort if you (or other volunteers) are genuinely willing to help beta-test boot safety — **voluntary & unpaid**, as this is a solo hobby project. Always back up `boot` and `init_boot` before testing.
- **Historical Archive:** Legacy `guidix-full` (removed `2026-09-13` after bootloop, `logs/recovery_20260913.log`) and `v1` date-tagged builds have been retired from GitHub Releases; see [`docs/postmortem-v2.1-bootloop.md`](docs/postmortem-v2.1-bootloop.md) for lessons learned.

---

## 🧩 Multi-ROM & `boot` vs `init_boot` Architecture

Flavenz `v2.0.0` (`ack-clean`) decouples the GKI kernel (`boot`) from ROM-specific ramdisks and root solutions (`init_boot`):

| Partition | What Flavenz `ack-clean` Does | User Choice |
|---|---|---|
| **`boot`** | Replaced by AnyKernel3 (`block=boot`, `is_slot_device=auto`) with clean Flavenz `6.1.138-android14-11` `Image` + Droidspaces namespaces (`schedutil`/`sugov`) | Same clean `boot` image works across **HyperOS**, **FlymeAIOS 12.6**, **ColorOS**, and **AOSP** (Android 14/15/16) |
| **`init_boot`** | **Untouched** by AnyKernel3 (`init_boot`-agnostic) | Keep **stock non-root `init_boot`**, patch your own ROM's `init_boot` with your preferred LKM root manager, or flash an optional in-kernel flavor if available |

> [!CAUTION]
> **NEVER cross-flash `init_boot` from a different ROM or build!**
> Always keep or patch the `init_boot.img` extracted from the **exact ROM** currently installed on your device. Cross-flashing `init_boot` causes bootloops or broken system services regardless of kernel compatibility.

---

## 🛡️ Droidspaces kABI Safety Matrix

GKI 6.1 enforces strict Kernel ABI (kABI) compatibility with Xiaomi's `vendor_dlkm` modules. Flavenz `v2.0.0` enforces both positive enablement and **hard-fail CI blocklists** so kABI-breaking options can never slip into a build:

### Enabled (kABI-Safe)

| Configs | Purpose |
|---|---|
| `CONFIG_SYSVIPC=y` | Mandatory System V IPC + GKI 6.1 kABI relocation patch (`ANDROID_KABI_RESERVE` slots 6/7/8) |
| `CONFIG_PID_NS=y`, `CONFIG_IPC_NS=y`, `CONFIG_USER_NS=y`, `CONFIG_NET_NS=y`, `CONFIG_UTS_NS=y` | Full Linux namespace isolation for Droidspaces / containers |
| `CONFIG_POSIX_MQUEUE=y`, `CONFIG_DEVTMPFS=y`, `CONFIG_DEVTMPFS_MOUNT=y` | Container IPC queues & device node management |
| `CONFIG_TMPFS_POSIX_ACL=y`, `CONFIG_TMPFS_XATTR=y`, `CONFIG_NETFILTER_XT_MATCH_ADDRTYPE=y`, `CONFIG_NETFILTER_XT_MATCH_CONNBYTES=y` | Container filesystem attributes & netfilter match support |
| `CONFIG_MACVLAN=y`, `CONFIG_IP6_NF_NAT=y`, `CONFIG_IP6_NF_TARGET_MASQUERADE=y`, `CONFIG_CGROUP_NET_PRIO=y` | kABI-safe container virtual NIC, IPv6 NAT & stock GKI net_prio cgroup |
| `CONFIG_LTO=y`, `CONFIG_LTO_CLANG=y`, `CONFIG_LTO_CLANG_THIN=y`, `CONFIG_KALLSYMS=y`, `CONFIG_KALLSYMS_ALL=y` | ThinLTO optimization & full kernel symbol table |

### Hard-Blocked (Bootloop / Policy Gate)

| Config | Status | Reason |
|---|---|---|
| `CONFIG_CFS_BANDWIDTH` | **HARD-BLOCKED** | Modifies `task_struct` / `cfs_rq` layout → breaks `vendor_dlkm` kABI → bootloop (`2026-10-17` incident) |
| `CONFIG_CGROUP_PIDS` | **HARD-BLOCKED** | Modifies cgroup kABI layout → bootloop on `peridot` (`2026-10-17` incident) |
| `CONFIG_CGROUP_DEVICE` | **HARD-BLOCKED** | Known bootloop trigger on SM8635 `peridot` GKI |
| `CONFIG_BRIDGE_NETFILTER` | **HARD-BLOCKED** | Bridge netfilter hook kABI / bootloop risk |
| `CONFIG_NF_TABLES` | **HARD-BLOCKED** | Incompatible with `peridot` vendor modules → bootloop risk |
| `CONFIG_KSU*`, `CONFIG_BOEFFLA_WL_BLOCKER` | **HARD-BLOCKED** | Blocked in `ack-clean` to keep `boot` pure and `init_boot`-agnostic |

---

## 🏷️ Versioning & Release Channels (SemVer 2.0.0)

Starting with **v2.0.0**, all tags and release assets follow **SemVer 2.0.0**:

| Channel | Tag Format | GitHub Release Flag | Meaning |
|---|---|---|---|
| **Stable** | `vMAJOR.MINOR.PATCH` (e.g. `v2.0.0`) | `Latest` (`prerelease=false`) | Promoted **only** after on-device boot verification |
| **Release Candidate** | `vMAJOR.MINOR.PATCH-rc.N` (e.g. `v2.0.0-rc.1`) | `Pre-release` (`--prerelease`) | Compile-verified CI build; **NOT boot-tested** |
| **AutoFDO** | `vMAJOR.MINOR.PATCH-afdo.N` (e.g. `v2.0.0-afdo.1`) | `Pre-release` (`--prerelease`) | AutoFDO plumbing/profiled build; **NOT boot-tested** |

### Standard v2.1+ Release Assets (ZIP-only)
- `Flavenz-Peridot-v<VER>-clean-droidspaces.zip` — AnyKernel3 flashable zip (`boot` only, zero built-in root)
- `Flavenz-Peridot-v<VER>-<optional-flavor>-droidspaces.zip` — AnyKernel3 flashable zip for active opt-in flavors (e.g. `bakasu-susfs` in `v2.1.0`)
- `SHA256SUMS.txt` — SHA-256 checksums for all release assets

> **Release Hygiene:** Only boot-verified builds appear in GitHub Releases (`Latest`). Pre-release tags (`v*-rc.N`) are used only for testing when needed. Postmortem notes: [`docs/postmortem-v2.1-bootloop.md`](docs/postmortem-v2.1-bootloop.md) (`logs/` & `build-autofdo.yml` kept as marked historical lessons).

---

## 📁 Repository Structure

```tree
Flavenz-Kernel-Peridot/
├── .github/
│   ├── ISSUE_TEMPLATE/              # Bug report & feature request templates
│   └── workflows/                   # CI build, AutoFDO, boot-test image, patch & verification workflows
├── anykernel/                       # Vendored AnyKernel3 tree (boot=auto, OrangeFox bootconfig fix)
├── configs/
│   └── flavenz-droidspaces.fragment # Audited Droidspaces kABI-safe fragment (stock ACK gki_defconfig base)
├── docs/
│   ├── benchmark/
│   │   └── benchmark-ack.md         # Historical v1 (ack-full) AnTuTu benchmark data (EN + ID)
│   ├── index.html                   # GitHub Pages landing (Historical v1 benchmark report)
│   ├── kernel-context.md            # Technical documentation & error log (Bahasa Indonesia, canonical)
│   ├── kernel-context.en.md         # English translation (synced with canonical ID)
│   └── perf_analysis.md             # Device performance/thermal profiling notes
├── logs/                            # Recovery & zip comparison logs (incl. recovery_20260913.log)
├── media/
│   └── ack-build-kernel/            # Historical v1 benchmark HTML report & screenshots
├── modules/                         # Companion performance tuning module (optional for rooted users)
├── patches/
│   ├── 001.GKI-below-6.12-fix_sysvipc_kabi_6_7_8.patch
│   └── 0001-kbuild-Add-AutoFDO-support-for-Clang-build-ACK-6.1.patch
├── scripts/
│   └── ci/
│       ├── pins.env                 # Pinned ACK commit, Neutron Clang & antman checksums
│       ├── build-kernel.sh          # Shared CI & local ack-clean build script + kABI gates
│       ├── build-boot-image.sh      # Repacks Image into fla-boot-*.img for RAM-only fastboot test
│       └── patch_kernel_mmap.py     # Synthetic MMAP patcher for AutoFDO perf.data conversion
├── template/                        # Reference AK3 template zip
├── flavenz_tools.sh                 # On-device CLI helper (dashboard, AutoFDO prof, dynamic GitHub DL)
├── flavenz_diag.sh                  # On-device diagnostic dump script
├── flavenz_perf.sh                  # Companion userspace perf tuning script
├── CHANGELOG.md / CITATION.cff / CODE_OF_CONDUCT.md / CONTRIBUTING.md
├── LICENSE / README.md / README.id.md / SECURITY.md
```

> Upstream ACK sources (`android14-6.1-lts` @ `0c3d559bcd85`) and Neutron Clang are fetched and checksum-verified at build time; `configs/`, `patches/`, and `anykernel/` are vendored directly in this repo for deterministic builds.

---

## 📦 Downloads & Flashing

### 1. Download & Verify Integrity
1. Open **[GitHub Releases](https://github.com/ZxAlif-ID/Flavenz-Kernel-Peridot/releases)** (or use `flavenz_tools.sh` on-device).
2. Prefer a **Stable (`vMAJOR.MINOR.PATCH`)** release for daily use; prereleases (`-rc.N` / `-afdo.N`) are compile-verified only.
3. Download `Flavenz-Peridot-v<VER>-ack-clean-gki6.1.138-droidspaces-<DATE>.zip` and `SHA256SUMS.txt`.
4. Verify integrity: `sha256sum -c SHA256SUMS.txt`.

### 2. Recommended: RAM-Only Boot Test (`fastboot boot`)
Before flashing permanently—especially for `-rc.N` or `-afdo.N` prereleases—test via `fla-boot-*.img` (generated by the Boot-Test Image workflow using your stock `boot.img` header):
```bash
fastboot boot fla-boot-<DATE>.img
```
This boots from RAM without modifying partitions; a reboot restores your previous kernel.

### 3. Flash via Custom Recovery (`boot` only)
1. Reboot to custom recovery (**OrangeFox**, **TWRP**, or **NEBULA**).
2. **Back up `boot` and `init_boot` partitions** before proceeding.
3. Flash `Flavenz-Peridot-v<VER>-ack-clean-gki6.1.138-droidspaces-<DATE>.zip` (flashes `boot` only; `init_boot` is untouched).
4. Wipe Dalvik/Cache (optional) and reboot to System.
5. *(Optional)* Keep stock non-root `init_boot`, or patch your ROM's own `init_boot` separately with your preferred LKM root (**BakaSU**, **KernelSU LKM**, or **Magisk**).

---

## 📊 Benchmarks — Historical Reference (`v1 ack-full`)

> [!NOTE]
> The AnTuTu V12.0.1 scores below are a **Historical Reference from `v1` (`ack-full`, release `Flavenz-20260910`)**. Dedicated **`v2` (`ack-clean`)** benchmarks will be published once `v2.0.0` is device-verified across target ROMs.

| AnTuTu V12.0.1 (`v1 ack-full`) | No cooler | Active cooler | Δ |
|---|---:|---:|---:|
| **Total** | 1,644,070 | **1,813,737** | **+10.3%** |
| CPU | 471,867 | 545,611 | +15.6% |
| GPU (Adreno 735) | 446,626 | 446,506 | −0.0% |
| Memory | 353,002 | 400,412 | +13.4% |
| UX | 372,575 | 421,208 | +13.1% |

Peak temperature: `40.3°C` → `33.8°C` with an active cooler (`−6.5°C`). Full historical breakdown: **[docs/benchmark/benchmark-ack.md](docs/benchmark/benchmark-ack.md)** · interactive HTML: **[media/ack-build-kernel/Antutu-Ack.html](media/ack-build-kernel/Antutu-Ack.html)** · **[GitHub Pages](https://zxalif-id.github.io/Flavenz-Kernel-Peridot/)**.

---

## ⚙️ Build Pipeline Highlights

- **Single Shared Build Script (`scripts/ci/build-kernel.sh` + `scripts/ci/pins.env`):** CI and local builds share identical pinned ACK commit (`0c3d559bcd85`), Neutron Clang (`30062026`) + `antman` SHA-256 verification, native ACK `gki_defconfig` + `configs/flavenz-droidspaces.fragment` (no external Mohithash clone needed since Xiaomi/QTI board drivers reside in ROM `vendor_dlkm`), Clang 23 `scripts/Makefile.extrawarn` warning suppressions, and kABI gates.
- **ROM-Synced Build Timestamp (`rom_build_date`):** Derives `KBUILD_BUILD_TIMESTAMP` from the target ROM's `ro.build.date` / `ro.build.date.utc` so `uname -a` matches system build metadata (prevents Duck Detector build-time drift).
- **OrangeFox Bootconfig Slot Fix:** Vendored `anykernel/` uses `block=boot` + `is_slot_device=auto` and patches `tools/ak3-core.sh` with `/system/bin/getprop` and `/proc/bootconfig` fallbacks.
- **Prerelease Safety Gate:** Release workflows publish with `--prerelease` by default (`compile-verified != boot-tested`). Stable promotion (`vMAJOR.MINOR.PATCH`) rejects prerelease `-` suffixes and requires explicit confirmation.

See **[docs/kernel-context.md](docs/kernel-context.md)** (canonical ID) or **[docs/kernel-context.en.md](docs/kernel-context.en.md)** (EN) for the complete technical architecture and historical incident log.

---

## 🌐 Documentation

| Document | Language | Content |
|---|---|---|
| [README.id.md](README.id.md) | Bahasa Indonesia | Overview, safety notices, `boot`/`init_boot` guide, downloads |
| [docs/kernel-context.md](docs/kernel-context.md) | Bahasa Indonesia (canonical) | v2.0.0 architecture, kABI matrix, CI gates, historical error log |
| [docs/kernel-context.en.md](docs/kernel-context.en.md) | English | Full English translation of `docs/kernel-context.md` |
| [docs/benchmark/benchmark-ack.md](docs/benchmark/benchmark-ack.md) | EN + ID | Historical `v1 ack-full` AnTuTu V12.0.1 benchmark data |
| [docs/perf_analysis.md](docs/perf_analysis.md) | Bahasa Indonesia | Device performance & thermal profiling notes |
| [CHANGELOG.md](CHANGELOG.md) | English | SemVer 2.0.0 & Keep a Changelog 1.1.0 release history |
| [CONTRIBUTING.md](CONTRIBUTING.md) | EN + ID | Issue reporting & PR guidelines |
| [SECURITY.md](SECURITY.md) | EN + ID | Private vulnerability reporting policy |

---

## ⚠️ Disclaimer

> [!IMPORTANT]
> **This is a solo hobby, non-commercial project.** It is provided **AS-IS**, with **no warranty of any kind**, express or implied, and **no dedicated tester team or SLA**.
>
> - **You are fully responsible for anything you do with these kernels.** Bootloops, soft/hard bricks, data loss, or system instability are **entirely at your own risk**.
> - **Security is not formally audited or guaranteed.** Flash at your own discretion.
> - Always back up both **`boot`** and **`init_boot`** (plus your personal data) before flashing, and test prereleases via `fastboot boot` RAM-only first.

---

## 🤝 Credits & Acknowledgments

- **Google:** Android Common Kernel (`android14-6.1-lts`)
- **Qualcomm:** Snapdragon 8s Gen 3 (`SM8635`) platform baseline
- **Mohithash:** Original `peridot` GKI defconfig reference
- **ravindu644 / Droidspaces:** Container namespace architecture & GKI 6.1 SYSVIPC kABI patch
- **osm0sis:** AnyKernel3 base framework
- **Flavenz / ZxAlif-ID:** Maintenance, CI engineering, kABI gating, and packaging

---

## 📄 License

Distributed under the **GNU General Public License v2.0** — see [LICENSE](LICENSE).
Upstream kernel sources belong to their respective projects (Google ACK, Linux Kernel, Droidspaces, AnyKernel3).
