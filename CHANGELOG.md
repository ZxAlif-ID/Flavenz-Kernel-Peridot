# Changelog

All notable changes to this repository.
Starting with **v2.0.0**, releases follow [Semantic Versioning 2.0.0](https://semver.org/) (`vMAJOR.MINOR.PATCH[-rc.N|-afdo.N]`).
Legacy **v1 (`ack-full`)** releases remain archived under `Flavenz-YYYYMMDD` tags — see [Releases](https://github.com/ZxAlif-ID/Flavenz-Kernel-Peridot/releases).
Format based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

## [2.1.0] - 2026-12-27

### Added
- **Live boot-verified dual-flavor release (`clean` + `bakasu-susfs`) with full Droidspaces v7.5.0 parity:**
  - Verified `v2.1.0-rc.2` & `v2.1.0-rc.3 bakasu-susfs` live on `peridot` HyperOS 3 (`OS3.0.310.0.WNPCNXM`, `sys.boot_completed=1`, `lsmod=491`, `qca_cld3_qca6750` loaded, `/sys/class/sound/card0` + 56 nodes, `0` `cnd` Scudo crashes, `0` AGM wait retries, BRImo aman).
  - Verified Droidspaces v7.5.0 requirements check: all `MUST HAVE`, all `RECOMMENDED`, and all `OPTIONAL` `[✓]` including `Macvlan support` and `IPv6 NAT support` (only `CFS_BANDWIDTH` and `CGROUP_PIDS` excluded for kABI safety).
  - Added `configs/flavenz-peridot-abi-parity.fragment` (`CONFIG_MODULE_SIG=n`, `CONFIG_MODULE_SIG_PROTECT` off, `CONFIG_MEMFD_ASHMEM_SHIM=n`, zero tweaks) and matched `KERNEL_KMI="6.1.138-android14-11-ga3b9c44908dd-ab13320413"`.
  - Added `docs/postmortem-v2.1-bootloop.md` documenting the `rc.1 → rc.2` root cause, binary-split proof, and permanent CI parity gates.
  - Preserved `logs/` and `.github/workflows/build-autofdo.yml` intentionally as **marked historical lessons**.
  - Added phase timing telemetry (`run_phase()`) in `scripts/ci/build-kernel.sh` and strict-key Neutron Clang caching (`actions/cache@v4` with `--version` health check + download fallback).

### Changed
- **ZIP-only deliverables & cleaner naming:** `Flavenz-Peridot-v2.1.0-clean-droidspaces.zip` & `Flavenz-Peridot-v2.1.0-bakasu-susfs-droidspaces.zip` + `SHA256SUMS.txt` (raw `-Image` upload removed to avoid double-zipped confusion; `build-boot-image.sh` already extracts `Image` from the AK3 `.zip`).
- **Safe CI target pruning:** `scripts/ci/build-kernel.sh` builds `make Image` directly, skipping unused `Image.gz` and 211 `dtbs`.
- **Boot-verified-only release policy:** `.github/workflows/build-droidspaces.yml` defaults to `artifact-only` and requires `boot_verified_device` attestation for `stable` promotions.
- **GitHub Releases cleanup:** removed broken `v2.1.0-rc.1`, 9 legacy `Flavenz-2026*` releases/tags, and retired prerelease `v2.1.0-rc.2` so only stable `v2.1.0` (`Latest`) is shown (with verified `v2.1.0-rc.3` ZIPs attached as fallback).

### Added (earlier in `v2.1.0-rc.1`)
- **Dual-flavor matrix (`ack-clean` + opt-in `bakasu-susfs`):**
  - Preserves `v2.0.0 ack-clean` untouched as baseline/fallback artifact.
  - Adds pinned **BakaSU `v1.0.0`** (`5a0e8dd6cbfe62690d8060a3c3e98d35fe686eac`) and vendored **SUSFS `v2.4.0`** (`7489a211543e2a2b22f95d3c2f971ba642ecbe31`, SHA-256 verified) in `patches/susfs/` + `configs/flavenz-bakasu-susfs.fragment`.
  - Audited against BakaSU `v1.0.0` `inline_hook_check.mk`, `susfs_compat.mk`, `dispatch.c` (17 cmds / 18 fns), and `throne_tracker.c` (2 fns); zero `include/linux/sched.h` or `ANDROID_KABI` collisions.
  - Inverted binary `Image` gate for `bakasu-susfs` (requires `KernelSU` + `susfs` strings present), AutoFDO strictly disabled for `bakasu-susfs`, and `flavor` selector added to `scripts/ci/build-boot-image.sh` and `.github/workflows/build-image.yml`.
  - Added static contract suite `tests/test_v2_1_static.py`.

## [2.0.0] - 2026-12-14
### Changed
- **Architecture pivot to `ack-clean` + Droidspaces-only**: removed in-kernel
  KernelSU Next and SUSFS (`v2.3.0`) patches from the `boot` kernel image.
  Flavenz v2 now ships a pure, stock-aligned GKI 6.1 (`6.1.138-android14-11` @
  `0c3d559bcd85`) `boot` image (`schedutil`/`sugov`, zero scheduler/TCP bloat)
  that is **`init_boot`-agnostic** and multi-ROM ready (**HyperOS**,
  **FlymeAIOS 12.6**, **ColorOS**, **AOSP**). Users can run stock non-root
  `init_boot` + an external Kernel Manager or patch `init_boot` independently
  with an LKM root solution (BakaSU, KernelSU LKM, Magisk).
- **Unified CI & vendored build inputs**: decoupled runtime builds from
  external Mohithash branch clones by vendoring base defconfigs/fragments in
  `configs/`, vendoring `patches/001.GKI-below-6.12-fix_sysvipc_kabi_6_7_8.patch`,
  and centralizing pins and build logic in `scripts/ci/pins.env` and
  `scripts/ci/build-kernel.sh`.
- **SemVer 2.0.0 & prerelease safety**: migrated release tags from
  `Flavenz-YYYYMMDD` to `vMAJOR.MINOR.PATCH[-rc.N|-afdo.N]` and standardized
  deliverables to `Flavenz-Peridot-v<VER>-ack-clean-gki6.1.138-droidspaces-<DATE>.zip`,
  raw `Flavenz-Peridot-v<VER>-ack-clean-gki6.1.138-Image`, and `SHA256SUMS.txt`.
  Release workflows default to `--prerelease` (`compile-verified != boot-tested`)
  until verified on-device.
- **Documentation & tooling overhaul**: standardized `README.md` / `README.id.md`
  and `docs/kernel-context.md` / `docs/kernel-context.en.md` (with hobby/no-tester
  transparency warnings, `boot` vs `init_boot` safety rules, and full Droidspaces
  kABI matrix), updated `CITATION.cff`, `CONTRIBUTING.md`, `SECURITY.md`, and
  `.github/ISSUE_TEMPLATE/*`, marked `docs/index.html` as a historical `v1`
  (`ack-full`) reference, and updated `flavenz_tools.sh` for v2 SemVer releases
  and Zero-Leak `$HOME` path handling.

### Fixed
- **kABI bootloop prevention (`2026-10-17` lesson)**: added strict CI config
  hard-gates blocking `CONFIG_CFS_BANDWIDTH`, `CONFIG_CGROUP_PIDS`,
  `CONFIG_CGROUP_DEVICE`, `CONFIG_BRIDGE_NETFILTER`, and `CONFIG_NF_TABLES` (as
  well as any in-kernel `CONFIG_KSU*` or `CONFIG_BOEFFLA_WL_BLOCKER`), while
  preserving stock-enabled `CONFIG_CGROUP_NET_PRIO=y` (kABI-safe GKI default)
  and keeping fail-hard application of the SYSVIPC kABI relocation patch
  (`patches/001.GKI-below-6.12-fix_sysvipc_kabi_6_7_8.patch`).

### Removed
- Removed in-kernel `KernelSU-Next` and `patches/susfs/` integration from
  active `v2` builds (archived in `v1` history).

---

## Legacy `v1` (`ack-full`) Archive

## [2026-09-15] — SUSFS actually enabled for the first time
### Fixed
- **SUSFS core was never compiled into any build**: the upstream
  `50_add_susfs_in_gki-android14-6.1.patch` did not apply against ACK
  `0c3d559bcd85` (include-context mismatch in `fs/exec.c`/`fs/proc/base.c`)
  and the workflow swallowed the failure (`|| echo`). `susfs` strings: 0 in
  every shipped Image; the `SUSFS v2.1.0` zip label was a pure mislabel
  (branch HEAD was already v2.3.0 since 2026-08-30).
- KernelSU Next tag `v3.3.0` lacks the SUSFS-integration symbols the patch
  expects (v3.x hook-manager refactor) → the correct pairing is pershoot
  `dev-susfs` HEAD `5dfc3359` (selinux glue pre-integrated).
### Changed
- `patches/susfs/` vendored + pinned: `susfs.c`/`susfs.h`/`susfs_def.h`
  (susfs4ksu `05f2019`, v2.3.0) + the 50_add patch rebased to ACK
  `0c3d559bcd85` (applies clean, verified via `git apply --check`).
- `build-droidspaces.yml` + `build-autofdo.yml`: KernelSU setup pinned to
  commit `5dfc3359`, SUSFS setup vendored + fail-hard (`git apply --check`,
  apply, `fs/Makefile` guard) — no more swallowed patch failures; labels
  truthful (`SUSFS-v2.3.0`, `KSUNext-5dfc3359`).
- First SUSFS-enabled build: prerelease `Flavenz-20260915-afdo`
  (run `34919940613`). Boot-test via `fla-boot.img` required before stable.

## [2026-09-13] — guidix-full flavor removed
### Removed
- **The `guidix-full` flavor (GuidixX 16.2 base) is gone**: the Guidix zip
  BOOTLOOPED on-device (user report, evidence: `logs/recovery_20260913.log`;
  device recovered by restoring boot/dtbo/init_boot/vendor_boot + re-flashing
  the NexiunOS ROM).
- Both `Peridot-Kernel-Guidix-…zip` assets deleted from Releases
  `Flavenz-20260908` and `Flavenz-20260910`.
### Changed
- `build-droidspaces.yml`: single-flavor matrix (`ack-full` only); release
  count guard 2 → 1; release notes updated.
- READMEs + `docs/kernel-context.md`/`.en.md` synced (bilingual policy).

## [2026-09-12] — Repository & docs
### Added
- Community standards files: CONTRIBUTING, CODE_OF_CONDUCT, SECURITY, CITATION.cff,
  CHANGELOG, issue templates (bug / feature), .gitignore.
- Benchmark documentation for the **ack-full** build (`docs/benchmark/`) with a
  live HTML report served via **GitHub Pages**.
- Bilingual docs policy: `docs/kernel-context.md` (ID, canonical) +
  `docs/kernel-context.en.md` (EN translation); `README.md` (EN) +
  `README.id.md` (ID).
### Changed
- `docs/kernel-context.md`: Kernel_F6 marked **deprecated** (AnyKernel3 fully
  vendored since `0af93dc`); flash-test verification recorded.
- README: language switcher, benchmark section, fixed device badge link.

## [Flavenz-20260910] — 2026-09-10 (run 34425680767)
### Fixed
- **Duck Detector "Build time drift"**: `KBUILD_BUILD_TIMESTAMP` is now derived
  from the ROM's `ro.build.date` via the `rom_build_date` workflow input
  (default `2026-07-01`) instead of a hardcoded CI timestamp — `uname -a`
  matches the system build date, integrity checkers no longer flag the kernel
  (commit `7e5880b`).
### Verified
- 3/3 jobs green; both flavors embed `#1 SMP PREEMPT Wed Jul  1 00:00:00 UTC 2026`
  (checked via `strings Image` on the downloaded release zips); `sha256sum -c` OK.

## [Flavenz-20260908] — 2026-09-08 (run 34283279734)
### Fixed
- **OrangeFox flash abort** (`Unable to determine active slot`): generated +
  vendored `anykernel.sh` use the proven `block=boot` + `is_slot_device=auto`
  header; `tools/ak3-core.sh` patched with `/system/bin/getprop` and
  `/proc/bootconfig` fallbacks (`a76a91b`).
- **Release job wrapper detection**: wrapper zips are detected by content
  (`anykernel.sh` presence), not by `unzip -l | grep '\.zip$'` — flashable zips
  are no longer deleted during unwrap (`d91e765`).
### Added
- Automated `release` job publishing raw flashable zips + `SHA256SUMS.txt` to
  GitHub Releases (no zip-in-zip).
- One-shot `compare-kernel-zips.yml` (template vs release vs upstream AK3).

## [2026-09-08] — Build pipeline stabilization
### Fixed
- AnyKernel3 **vendored** into `anykernel/` (`0af93dc`) — runner-side git clones
  died silently with exit 3 during packaging; vendoring removes the failure class.
- Packaging step wrote `ZIPPATH` via `GITHUB_ENV` but read it in the same step →
  empty path, hidden zip file (`e1d2a62`).
- ACK megarepo clone dropped mid-transfer → 3-attempt retry with backoff +
  `http.lowSpeedLimit` / `http.lowSpeedTime` (`6478ccd`).

## [2026-09-07] — Initial public build pipeline
### Added
- `build-droidspaces.yml`: 2-job matrix (`guidix-full`, `ack-full`), Neutron
  Clang 30062026 + antman, KernelSU Next v3.3.0 (pershoot/dev-susfs), SUSFS
  v2.1.0, Droidspaces container configs + SYSVIPC kABI relocation patch.
