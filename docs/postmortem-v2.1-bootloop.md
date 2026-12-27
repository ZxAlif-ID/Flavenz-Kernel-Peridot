# Postmortem — `v2.1.0-rc.1` Boot Hang & `v2.1.0-rc.2` Verified Fix

> **Status:** Resolved & Boot-Verified on-device (`peridot`, HyperOS 3 `OS3.0.310.0.WNPCNXM`) in `v2.1.0-rc.2` (`bakasu-susfs`).

## 1. Incident Summary
- `v2.1.0-rc.1` passed all static tests and compiled cleanly (both `ack-clean` and `bakasu-susfs`, 4/4 CI jobs green), yet **hung indefinitely on the ROM logo** when flashed on `peridot`.
- A binary-split test booting `v2.1.0-rc.1 ack-clean` (zero KernelSU, zero SUSFS) reproduced the **exact same hang**, definitively eliminating `BakaSU v1.0.0` + `SUSFS v2.4.0` as the cause.

## 2. Live Evidence Comparison (`peridot`, HyperOS 3)

| Metric | Broken `rc.1 bakasu-susfs` | Broken `rc.1 ack-clean` | Verified `rc.2 bakasu-susfs` |
| :--- | ---: | ---: | ---: |
| `sys.boot_completed` | *(empty)* | *(empty at 101s)* | **`1`** |
| `uname -r` | `6.1.138-android14-11` | `6.1.138-android14-11` | **`6.1.138-android14-11-ga3b9c44908dd-ab13320413`** |
| `lsmod` count | `434` (`-57`) | `433` (`-58`) | **`491`** |
| `qca_cld3_qca6750` (Wi-Fi) | missing | missing | **loaded (`11 MB`)** |
| `/sys/class/sound/` | `timer` only | `timer` only | **`card0` + `56` nodes** |
| `cnd` Scudo `SIGABRT` hits | `129` | `54` | **`0`** |
| `AGM wait_for_snd_card_to_online` | retry 99× → Watchdog | retry 99× → `HALF_WATCHDOG` | **`0`** |
| `ksud` UAPI mismatch | `2` | `0` | **`0`** |

## 3. Root Cause & False Positives Eliminated
- **Root cause:** Pure ACK `gki_defconfig` enabled ephemeral build-time module signing (`CONFIG_MODULE_SIG=y`, `CONFIG_MODULE_SIG_PROTECT=y`), `CONFIG_MEMFD_ASHMEM_SHIM=y`, and omitted the baseline KMI suffix (`-ga3b9c44908dd-ab13320413`). Together these prevented **58 `system_dlkm`/wireless/BT/CAN/USB-net modules** (including `cfg80211` and `qca_cld3_qca6750`) from loading, stalling `cnd` and `audioserver` until `MIUIScout Watchdog` killed `system_server`.
- **4 false positives eliminated by comparing against a live working `/proc/config.gz` + `logcat`:**
  1. `kernel -> vendor_firmware_file` SELinux AVCs (`282–284` broken vs `290` working).
  2. `kdevtmpfs` SELinux AVCs (`72–162` broken vs `140` working).
  3. Early `audioadsprpcd: open_device_node failed` race.
  4. `CONFIG_SYSVIPC=y` + `001.GKI-below-6.12-fix_sysvipc_kabi_6_7_8.patch`.

## 4. Fix & Permanent Anti-Regression Gates
1. Added `configs/flavenz-peridot-abi-parity.fragment` (layered for **both** flavors, zero tweaks):
   - `# CONFIG_MODULE_SIG is not set`
   - `# CONFIG_MODULE_SIG_PROTECT is not set`
   - `# CONFIG_MEMFD_ASHMEM_SHIM is not set`
2. Aligned `KERNEL_KMI="6.1.138-android14-11-ga3b9c44908dd-ab13320413"` in `scripts/ci/pins.env`.
3. Enforced fail-fast pre-build check and post-build `req_neg` gates in `scripts/ci/build-kernel.sh` + static TDD contracts in `tests/test_v2_1_static.py`.
4. Changed `.github/workflows/build-droidspaces.yml` default `release_channel` to **`artifact-only`** and required non-empty `boot_verified_device` attestation for `stable` releases — preventing unverified builds from appearing on GitHub Releases.

## 5. Archived Historical Lessons (Kept Intentionally)
- `logs/recovery.log`, `logs/recovery_20260913.log`, `logs/zip-comparison-20260908-232118.md`, and `.github/workflows/build-autofdo.yml` are preserved **as historical references** documenting prior `guidix-full`, `kABI`, and `AutoFDO` lessons. Do not mistake them for active `v2.1.0` build paths.
