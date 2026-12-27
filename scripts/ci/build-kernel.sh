#!/usr/bin/env bash
# =============================================================================
# scripts/ci/build-kernel.sh
# Unified local + CI builder for Flavenz Kernel Peridot (v2.0.0 ack-clean).
# Pure ACK GKI 6.1.138-android14-11 @ 0c3d559bcd85 + Droidspaces kABI-safe
# support. Zero KernelSU-Next, zero SUSFS, zero Mohithash dependency, zero tweaks.
# =============================================================================
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
ROOT=$(cd "${SCRIPT_DIR}/../.." && pwd)

# Load pinned commits, toolchain URLs, and SHA-256 digests without clobbering caller flavor
_CALLER_FLAVOR="${FLAVENZ_FLAVOR:-}"
# shellcheck source=scripts/ci/pins.env
source "${SCRIPT_DIR}/pins.env"
if [ -n "${_CALLER_FLAVOR}" ]; then
  FLAVENZ_FLAVOR="${_CALLER_FLAVOR}"
fi

log()  { printf '[flavenz-build] %s\n' "$*"; }
fail() { printf '::error::[flavenz-build] %s\n' "$*" >&2; exit 1; }

# ---------------------------------------------------------------- inputs & env
RELEASE_VERSION="${RELEASE_VERSION:-${FLAVENZ_VERSION_DEFAULT}}"
RELEASE_VERSION=$(printf '%s' "${RELEASE_VERSION}" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')
if ! printf '%s' "${RELEASE_VERSION}" | grep -qE '^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$'; then
  fail "Invalid SemVer RELEASE_VERSION: '${RELEASE_VERSION}'"
fi

ROM_BUILD_DATE="${ROM_BUILD_DATE:-${ROM_BUILD_DATE_DEFAULT}}"
ROM_BUILD_DATE=$(printf '%s' "${ROM_BUILD_DATE}" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')
[ -n "${ROM_BUILD_DATE}" ] || fail "ROM_BUILD_DATE is empty"

if printf '%s' "${ROM_BUILD_DATE}" | grep -qE '^[0-9]{9,11}$'; then
  KBUILD_BUILD_TIMESTAMP=$(date -u -d "@${ROM_BUILD_DATE}" '+%a %b %e %H:%M:%S UTC %Y')
  SYNC_DATE_TOKEN=$(date -u -d "@${ROM_BUILD_DATE}" '+%b %e')
  SYNC_YEAR_TOKEN=$(date -u -d "@${ROM_BUILD_DATE}" '+%Y')
elif KBUILD_BUILD_TIMESTAMP=$(date -u -d "${ROM_BUILD_DATE}" '+%a %b %e %H:%M:%S UTC %Y' 2>/dev/null); then
  SYNC_DATE_TOKEN=$(date -u -d "${ROM_BUILD_DATE}" '+%b %e')
  SYNC_YEAR_TOKEN=$(date -u -d "${ROM_BUILD_DATE}" '+%Y')
else
  fail "Cannot parse ROM_BUILD_DATE: '${ROM_BUILD_DATE}' (expected epoch, YYYY-MM-DD, or ro.build.date string)"
fi

FLAVENZ_FLAVOR="${FLAVENZ_FLAVOR:-ack-clean}"
case "${FLAVENZ_FLAVOR}" in
  ack-clean|bakasu-susfs) ;;
  *) fail "Invalid FLAVENZ_FLAVOR: '${FLAVENZ_FLAVOR}' (expected ack-clean or bakasu-susfs)" ;;
esac

AUTOFDO_MODE="${AUTOFDO_MODE:-false}"
AUTOFDO_PROFILE="${AUTOFDO_PROFILE:-}"
if [ "${FLAVENZ_FLAVOR}" = "bakasu-susfs" ] && [ "${AUTOFDO_MODE}" = "true" ]; then
  fail "AutoFDO is disabled for bakasu-susfs flavor"
fi
ZIP_VARIANT="${ZIP_VARIANT:-}"
SKIP_TOOLCHAIN_SETUP="${SKIP_TOOLCHAIN_SETUP:-false}"
SKIP_CLONE="${SKIP_CLONE:-false}"

KERNEL_DIR="${KERNEL_DIR:-${ROOT}/kernel}"
CLANG_DIR="${CLANG_DIR:-${HOME}/clang}"
OUT_DIST="${OUT_DIST:-${ROOT}/dist}"
mkdir -p "${OUT_DIST}"

export ARCH=arm64
export KBUILD_BUILD_USER
export KBUILD_BUILD_HOST
export KBUILD_BUILD_TIMESTAMP

log "Version   : v${RELEASE_VERSION} (${FLAVENZ_FLAVOR})"
log "ACK base  : ${KERNEL_KMI} @ ${KERNEL_COMMIT}"
log "Timestamp : ${KBUILD_BUILD_TIMESTAMP}"
log "AutoFDO   : mode=${AUTOFDO_MODE} profile=${AUTOFDO_PROFILE:-none}"

# ------------------------------------------------------------------- toolchain
setup_toolchain() {
  if [ "${SKIP_TOOLCHAIN_SETUP}" = "true" ] && [ -x "${CLANG_DIR}/bin/clang" ]; then
    log "Reusing existing Clang at ${CLANG_DIR} (SKIP_TOOLCHAIN_SETUP=true)"
    export PATH="${CLANG_DIR}/bin:${PATH}"
    return 0
  fi

  rm -rf "${CLANG_DIR}"
  mkdir -p "${CLANG_DIR}"
  pushd "${CLANG_DIR}" >/dev/null

  local archive="neutron-clang-${NEUTRON_TAG}.tar.zst"
  log "Downloading Neutron Clang ${NEUTRON_TAG}..."
  curl -fsSL --retry 3 -o "${archive}" "${NEUTRON_URL}"
  printf '%s  %s\n' "${NEUTRON_SHA256}" "${archive}" | sha256sum -c -
  tar -I zstd -xf "${archive}"
  rm -f "${archive}"

  log "Downloading & verifying pinned antman (${ANTMAN_COMMIT})..."
  curl -fsSL --retry 3 -o antman "${ANTMAN_URL}"
  printf '%s  %s\n' "${ANTMAN_SHA256}" "antman" | sha256sum -c -
  chmod +x antman

  local i
  for i in 1 2 3 4; do
    if ./antman --patch=glibc; then
      break
    fi
    [ "$i" = 4 ] && fail "antman --patch=glibc failed after 4 attempts"
    log "antman attempt $i failed; retrying in $((i * 20))s"
    sleep $((i * 20))
  done

  popd >/dev/null
  export PATH="${CLANG_DIR}/bin:${PATH}"
  "${CLANG_DIR}/bin/clang" --version | head -n 2
}

# ------------------------------------------------------------------ ACK source
setup_ack_source() {
  if [ "${SKIP_CLONE}" = "true" ] && [ -d "${KERNEL_DIR}/.git" ]; then
    log "Reusing existing ACK tree at ${KERNEL_DIR} (SKIP_CLONE=true)"
    git -C "${KERNEL_DIR}" reset --hard "${KERNEL_COMMIT}"
    git -C "${KERNEL_DIR}" clean -fdx
    return 0
  fi

  rm -rf "${KERNEL_DIR}"
  git config --global http.lowSpeedLimit 1000
  git config --global http.lowSpeedTime 300

  local ack_ok=false co_ok=false i
  for i in 1 2 3; do
    log "ACK clone attempt $i/3..."
    if git clone --filter=blob:none --no-checkout "${ACK_REPO_URL}" "${KERNEL_DIR}"; then
      ack_ok=true
      break
    fi
    rm -rf "${KERNEL_DIR}"
    [ "$i" = 3 ] || sleep $((i * 30))
  done
  [ "${ack_ok}" = true ] || fail "ACK clone failed after 3 attempts"

  pushd "${KERNEL_DIR}" >/dev/null
  for i in 1 2 3; do
    log "ACK checkout ${KERNEL_COMMIT} attempt $i/3..."
    if git checkout "${KERNEL_COMMIT}"; then
      co_ok=true
      break
    fi
    sleep $((i * 15))
  done
  [ "${co_ok}" = true ] || fail "ACK checkout ${KERNEL_COMMIT} failed after 3 attempts"
  popd >/dev/null
}

# -------------------------------------------------------- config & kernel patch
prepare_sources() {
  local fragment="${ROOT}/configs/flavenz-droidspaces.fragment"
  local parity_fragment="${ROOT}/configs/flavenz-peridot-abi-parity.fragment"
  local sysvipc_patch="${ROOT}/patches/001.GKI-below-6.12-fix_sysvipc_kabi_6_7_8.patch"
  local autofdo_patch="${ROOT}/patches/0001-kbuild-Add-AutoFDO-support-for-Clang-build-ACK-6.1.patch"
  local defconfig="${KERNEL_DIR}/arch/arm64/configs/gki_defconfig"
  local extrawarn="${KERNEL_DIR}/scripts/Makefile.extrawarn"

  [ -f "${fragment}" ] || fail "Missing config fragment: ${fragment}"
  [ -f "${parity_fragment}" ] || fail "Missing ABI parity fragment: ${parity_fragment}"
  [ -f "${sysvipc_patch}" ] || fail "Missing SYSVIPC patch: ${sysvipc_patch}"
  [ -f "${defconfig}" ] || fail "Missing ACK gki_defconfig: ${defconfig}"
  [ -f "${extrawarn}" ] || fail "Missing ACK Makefile.extrawarn: ${extrawarn}"

  # Verify vendored SYSVIPC kABI patch integrity before applying
  (cd "${ROOT}/patches" && printf '%s  %s\n' "${SYSVIPC_PATCH_SHA256}" "001.GKI-below-6.12-fix_sysvipc_kabi_6_7_8.patch" | sha256sum -c -)

  # 1) Append audited Droidspaces + ThinLTO + KALLSYMS fragment onto native ACK gki_defconfig
  log "Appending configs/flavenz-droidspaces.fragment to ACK gki_defconfig..."
  printf '\n' >> "${defconfig}"
  cat "${fragment}" >> "${defconfig}"

  # 1a) Append minimal module/ABI parity fragment (zero tweaks)
  log "Appending configs/flavenz-peridot-abi-parity.fragment to ACK gki_defconfig..."
  printf '\n' >> "${defconfig}"
  cat "${parity_fragment}" >> "${defconfig}"

  # 1b) Enforce exact GKI KMI localversion (prevents '6.1.138-dirty' banner failure)
  local kmi_localversion="-${KERNEL_KMI#*-}"
  printf '\n# CONFIG_LOCALVERSION_AUTO is not set\nCONFIG_LOCALVERSION="%s"\n' "${kmi_localversion}" >> "${defconfig}"
  : > "${KERNEL_DIR}/.scmversion"

  # 2) Apply Clang 23 warning suppressions cleanly to scripts/Makefile.extrawarn
  log "Applying Clang 23 warning suppressions to scripts/Makefile.extrawarn..."
  if ! grep -q 'default-const-init-var-unsafe' "${extrawarn}"; then
    printf '%s\n' \
      '' \
      'ifdef CONFIG_CC_IS_CLANG' \
      'KBUILD_CFLAGS += $(call cc-disable-warning, default-const-init-var-unsafe)' \
      'KBUILD_CFLAGS += $(call cc-disable-warning, default-const-init-field-unsafe)' \
      'KBUILD_CFLAGS += $(call cc-disable-warning, uninitialized-const-pointer)' \
      'KBUILD_CFLAGS += $(call cc-disable-warning, enum-enum-conversion)' \
      'endif' \
      >> "${extrawarn}"
  fi
  for w in default-const-init-var-unsafe default-const-init-field-unsafe uninitialized-const-pointer enum-enum-conversion; do
    grep -q "${w}" "${extrawarn}" || fail "Missing Clang suppression '${w}' in Makefile.extrawarn"
  done

  # 3) Apply SYSVIPC kABI patch fail-hard
  log "Applying SYSVIPC kABI patch (fail-hard)..."
  git -C "${KERNEL_DIR}" apply --check "${sysvipc_patch}"
  git -C "${KERNEL_DIR}" apply "${sysvipc_patch}"

  # 3b) Opt-in BakaSU v1.0.0 + SUSFS v2.4.0 integration (bakasu-susfs flavor ONLY)
  if [ "${FLAVENZ_FLAVOR}" = "bakasu-susfs" ]; then
    local susfs_dir="${ROOT}/patches/susfs"
    local susfs_patch="${susfs_dir}/50_add_susfs_in_gki-android14-6.1.patch"
    local bakasu_frag="${ROOT}/configs/flavenz-bakasu-susfs.fragment"
    [ -f "${susfs_patch}" ] || fail "Missing SUSFS patch: ${susfs_patch}"
    [ -f "${bakasu_frag}" ] || fail "Missing BakaSU+SUSFS fragment: ${bakasu_frag}"

    log "Verifying vendored SUSFS ${SUSFS_VERSION} (${SUSFS_COMMIT}) digests..."
    (cd "${susfs_dir}" && printf '%s  %s\n' \
      "${SUSFS_PATCH_SHA256}" "50_add_susfs_in_gki-android14-6.1.patch" \
      "${SUSFS_C_SHA256}" "fs/susfs.c" \
      "${SUSFS_H_SHA256}" "include/linux/susfs.h" \
      "${SUSFS_DEF_H_SHA256}" "include/linux/susfs_def.h" | sha256sum -c -)

    log "Installing SUSFS ${SUSFS_VERSION} sources & applying patch (fail-hard)..."
    cp "${susfs_dir}/fs/susfs.c" "${KERNEL_DIR}/fs/susfs.c"
    cp "${susfs_dir}/include/linux/susfs.h" "${KERNEL_DIR}/include/linux/susfs.h"
    cp "${susfs_dir}/include/linux/susfs_def.h" "${KERNEL_DIR}/include/linux/susfs_def.h"
    git -C "${KERNEL_DIR}" apply --check "${susfs_patch}"
    git -C "${KERNEL_DIR}" apply "${susfs_patch}"

    grep -q 'susfs\.o' "${KERNEL_DIR}/fs/Makefile" || fail "susfs.o missing from fs/Makefile after patch"
    grep -q 'ksu_selinux_hide_running' "${KERNEL_DIR}/security/selinux/hooks.c" || fail "ksu_selinux_hide_running missing from security/selinux/hooks.c"

    log "Fetching pinned BakaSU ${BAKASU_TAG} (${BAKASU_COMMIT})..."
    rm -rf "${KERNEL_DIR}/KernelSU" "${KERNEL_DIR}/drivers/kernelsu"
    git clone --no-checkout "${BAKASU_REPO_URL}" "${KERNEL_DIR}/KernelSU"
    git -C "${KERNEL_DIR}/KernelSU" checkout --detach "${BAKASU_COMMIT}"
    local actual_bakasu_sha
    actual_bakasu_sha=$(git -C "${KERNEL_DIR}/KernelSU" rev-parse HEAD)
    [ "${actual_bakasu_sha}" = "${BAKASU_COMMIT}" ] || fail "BakaSU SHA mismatch: ${actual_bakasu_sha} != ${BAKASU_COMMIT}"

    ln -s ../KernelSU/kernel "${KERNEL_DIR}/drivers/kernelsu"
    if ! grep -q 'drivers/kernelsu/Kconfig' "${KERNEL_DIR}/drivers/Kconfig"; then
      sed -i '/^endmenu$/i source "drivers/kernelsu/Kconfig"' "${KERNEL_DIR}/drivers/Kconfig"
    fi
    if ! grep -q 'CONFIG_KSU' "${KERNEL_DIR}/drivers/Makefile"; then
      printf '\nobj-$(CONFIG_KSU) += kernelsu/\n' >> "${KERNEL_DIR}/drivers/Makefile"
    fi

    log "Appending configs/flavenz-bakasu-susfs.fragment to gki_defconfig..."
    printf '\n' >> "${defconfig}"
    cat "${bakasu_frag}" >> "${defconfig}"
  fi

  # 4) Optional AutoFDO mode
  if [ "${AUTOFDO_MODE}" = "true" ]; then
    [ -f "${autofdo_patch}" ] || fail "Missing AutoFDO backport patch: ${autofdo_patch}"
    log "Applying AutoFDO backport patch (fail-hard)..."
    git -C "${KERNEL_DIR}" apply --check "${autofdo_patch}"
    git -C "${KERNEL_DIR}" apply "${autofdo_patch}"
    grep -q '^CONFIG_AUTOFDO_CLANG=y' "${defconfig}" || printf '%s\n' 'CONFIG_AUTOFDO_CLANG=y' >> "${defconfig}"
    if [ -n "${AUTOFDO_PROFILE}" ]; then
      [ -s "${AUTOFDO_PROFILE}" ] || fail "AUTOFDO_PROFILE specified but missing/empty: ${AUTOFDO_PROFILE}"
    fi
  fi
}

# ----------------------------------------------------------------------- build
build_kernel() {
  local clang_bin="${CLANG_DIR}/bin"
  local -a make_flags=(
    "-j$(nproc)"
    "O=out"
    "ARCH=arm64"
    "CC=clang"
    "CLANG_TRIPLE=aarch64-linux-gnu-"
    "CROSS_COMPILE=aarch64-linux-gnu-"
    "LD=${clang_bin}/ld.lld"
    "AR=${clang_bin}/llvm-ar"
    "NM=${clang_bin}/llvm-nm"
    "OBJCOPY=${clang_bin}/llvm-objcopy"
    "OBJDUMP=${clang_bin}/llvm-objdump"
    "STRIP=${clang_bin}/llvm-strip"
    "KCFLAGS=-Wno-default-const-init-var-unsafe -march=armv9.2-a+crypto+dotprod"
  )

  if [ "${AUTOFDO_MODE}" = "true" ] && [ -n "${AUTOFDO_PROFILE}" ]; then
    make_flags+=("CLANG_AUTOFDO_PROFILE=${AUTOFDO_PROFILE}")
    log "Building with CLANG_AUTOFDO_PROFILE=${AUTOFDO_PROFILE}"
  fi

  pushd "${KERNEL_DIR}" >/dev/null
  log "Running make gki_defconfig..."
  make "${make_flags[@]}" gki_defconfig 2>&1 | tee "${OUT_DIST}/build.log"
  local actual_krel
  actual_krel=$(make -s "${make_flags[@]}" kernelrelease)
  log "Resolved kernelrelease: ${actual_krel}"
  if [ "${actual_krel}" != "${KERNEL_KMI}" ]; then
    fail "kernelrelease mismatch before compile: '${actual_krel}' != '${KERNEL_KMI}'"
  fi
  local p_sym
  for p_sym in CONFIG_MODULE_SIG CONFIG_MODULE_SIG_PROTECT CONFIG_MEMFD_ASHMEM_SHIM; do
    if grep -qE "^${p_sym}=[ym]" "out/.config"; then
      fail "Pre-build ABI parity check failed: ${p_sym} must NOT be enabled in out/.config"
    fi
  done
  log "Running make Image Image.gz dtbs..."
  make "${make_flags[@]}" Image Image.gz dtbs 2>&1 | tee -a "${OUT_DIST}/build.log"
  popd >/dev/null
}

# ----------------------------------------------------------------------- gates
verify_gates() {
  local out_dir="${KERNEL_DIR}/out"
  local cfg="${out_dir}/.config"
  local img="${out_dir}/arch/arm64/boot/Image"
  local gate_log="${OUT_DIST}/kabi-gate.log"

  [ -f "${cfg}" ] || fail "Missing generated config: ${cfg}"
  [ -s "${img}" ] || fail "Missing or empty kernel Image: ${img}"

  : > "${gate_log}"
  gate_log() { printf '%s\n' "$*" | tee -a "${gate_log}"; }

  gate_log "=== Flavenz Kernel v${RELEASE_VERSION} (${FLAVENZ_FLAVOR}) Verification Gates ==="
  gate_log "Timestamp: $(date -u '+%Y-%m-%d %H:%M:%S UTC')"
  gate_log "Expected KMI: ${KERNEL_KMI}"
  gate_log "Expected KBUILD_BUILD_TIMESTAMP: ${KBUILD_BUILD_TIMESTAMP}"
  gate_log ""

  # (a) Positive out/.config gate
  local -a req_pos=(
    CONFIG_SYSVIPC
    CONFIG_PID_NS
    CONFIG_IPC_NS
    CONFIG_USER_NS
    CONFIG_NET_NS
    CONFIG_UTS_NS
    CONFIG_POSIX_MQUEUE
    CONFIG_DEVTMPFS
    CONFIG_DEVTMPFS_MOUNT
    CONFIG_TMPFS_POSIX_ACL
    CONFIG_TMPFS_XATTR
    CONFIG_NETFILTER_XT_MATCH_ADDRTYPE
    CONFIG_MACVLAN
    CONFIG_IP6_NF_NAT
    CONFIG_IP6_NF_TARGET_MASQUERADE
    CONFIG_MEMCG
    CONFIG_CGROUP_FREEZER
    CONFIG_CGROUP_NET_PRIO
    CONFIG_VETH
    CONFIG_BRIDGE
    CONFIG_OVERLAY_FS
    CONFIG_MODULES
    CONFIG_MODVERSIONS
    CONFIG_KALLSYMS
    CONFIG_KALLSYMS_ALL
    CONFIG_KPROBES
    CONFIG_TRACEPOINTS
    CONFIG_LTO_CLANG_THIN
  )
  if [ "${AUTOFDO_MODE}" = "true" ]; then
    req_pos+=(CONFIG_AUTOFDO_CLANG)
  fi
  if [ "${FLAVENZ_FLAVOR}" = "bakasu-susfs" ]; then
    req_pos+=(
      CONFIG_KSU
      CONFIG_KSU_SUSFS
      CONFIG_KSU_MULTI_MANAGER_SUPPORT
      CONFIG_KSU_SUSFS_SUS_PATH
      CONFIG_KSU_SUSFS_SUS_MOUNT
      CONFIG_KSU_SUSFS_SUS_KSTAT
      CONFIG_KSU_SUSFS_SPOOF_UNAME
      CONFIG_KSU_SUSFS_SPOOF_CMDLINE_OR_BOOTCONFIG
      CONFIG_KSU_SUSFS_OPEN_REDIRECT
      CONFIG_KSU_SUSFS_SUS_MAP
      CONFIG_KSU_SUSFS_PRIORITY_UID_FILTER
    )
  fi

  local sym
  gate_log "--- (a) Positive out/.config gate ---"
  for sym in "${req_pos[@]}"; do
    if grep -q "^${sym}=y" "${cfg}"; then
      gate_log "[PASS] ${sym}=y"
    else
      gate_log "[FAIL] ${sym}=y MISSING in out/.config"
      fail "Positive config gate failed: ${sym}=y missing"
    fi
  done

  # (b) Negative kABI anti-bootloop & flavor-specific gate
  local -a req_neg=(
    CONFIG_CFS_BANDWIDTH
    CONFIG_CGROUP_PIDS
    CONFIG_CGROUP_DEVICE
    CONFIG_BRIDGE_NETFILTER
    CONFIG_NF_TABLES
    CONFIG_BOEFFLA_WL_BLOCKER
    CONFIG_MODULE_SIG
    CONFIG_MODULE_SIG_PROTECT
    CONFIG_MEMFD_ASHMEM_SHIM
  )
  if [ "${FLAVENZ_FLAVOR}" = "ack-clean" ]; then
    req_neg+=(CONFIG_KSU CONFIG_KSU_SUSFS)
  else
    req_neg+=(CONFIG_KSU_TRACEPOINT_HOOK CONFIG_KSU_MANUAL_HOOK)
  fi

  gate_log ""
  gate_log "--- (b) Negative kABI & clean-kernel gate ---"
  for sym in "${req_neg[@]}"; do
    if grep -qE "^${sym}=[ym]" "${cfg}"; then
      gate_log "[FAIL] Forbidden option active: $(grep -E "^${sym}=[ym]" "${cfg}")"
      fail "Negative config gate failed: ${sym} must NOT be enabled"
    else
      gate_log "[PASS] ${sym} disabled/absent"
    fi
  done

  # (c) Binary Image gate
  gate_log ""
  gate_log "--- (c) Binary Image gate ---"
  local banner_dump
  if command -v strings >/dev/null 2>&1; then
    banner_dump=$(strings "${img}" | grep '^Linux version' | head -n 5 || true)
  else
    banner_dump=$(tr -c '[:print:]' '\n' < "${img}" | grep '^Linux version' | head -n 5 || true)
  fi
  gate_log "Banner: ${banner_dump:-<none>}"

  printf '%s\n' "${banner_dump}" | grep -Fq "${KERNEL_KMI}" \
    || { gate_log "[FAIL] Image banner missing KMI '${KERNEL_KMI}'"; fail "Image missing KMI ${KERNEL_KMI}"; }
  gate_log "[PASS] Image contains KMI ${KERNEL_KMI}"

  if printf '%s\n' "${banner_dump}" | grep -Fq "${KBUILD_BUILD_TIMESTAMP}" || \
     (printf '%s\n' "${banner_dump}" | grep -Fq "${SYNC_DATE_TOKEN}" && printf '%s\n' "${banner_dump}" | grep -Fq "${SYNC_YEAR_TOKEN}"); then
    gate_log "[PASS] Image contains synced build timestamp (${KBUILD_BUILD_TIMESTAMP})"
  else
    gate_log "[FAIL] Image banner missing synced date tokens (${SYNC_DATE_TOKEN} / ${SYNC_YEAR_TOKEN})"
    fail "Image missing synced KBUILD_BUILD_TIMESTAMP"
  fi

  local ksu_hits susfs_hits
  if command -v strings >/dev/null 2>&1; then
    ksu_hits=$(strings "${img}" | grep -iE 'KernelSU' | head -n 5 || true)
    susfs_hits=$(strings "${img}" | grep -iE 'susfs' | head -n 5 || true)
  else
    ksu_hits=$(tr -c '[:print:]' '\n' < "${img}" | grep -iE 'KernelSU' | head -n 5 || true)
    susfs_hits=$(tr -c '[:print:]' '\n' < "${img}" | grep -iE 'susfs' | head -n 5 || true)
  fi
  if [ "${FLAVENZ_FLAVOR}" = "ack-clean" ]; then
    if [ -n "${ksu_hits}" ] || [ -n "${susfs_hits}" ]; then
      gate_log "[FAIL] Forbidden strings found in ack-clean Image: ${ksu_hits} ${susfs_hits}"
      fail "Image contains forbidden KernelSU/susfs strings"
    fi
    gate_log "[PASS] Zero KernelSU/susfs strings in ack-clean Image"
  else
    [ -n "${ksu_hits}" ] || { gate_log "[FAIL] Expected KernelSU/BakaSU strings missing in bakasu-susfs Image"; fail "Image missing KernelSU strings"; }
    [ -n "${susfs_hits}" ] || { gate_log "[FAIL] Expected susfs strings missing in bakasu-susfs Image"; fail "Image missing susfs strings"; }
    gate_log "[PASS] Verified KernelSU and susfs strings present in bakasu-susfs Image"
  fi

  cp "${gate_log}" "${out_dir}/kabi-gate.log"
  cp "${cfg}" "${OUT_DIST}/config.txt"
  if [ -f "${out_dir}/Module.symvers" ]; then
    cp "${out_dir}/Module.symvers" "${OUT_DIST}/Module.symvers"
  fi
}

# ------------------------------------------------------------- package & check
package_deliverables() {
  local img="${KERNEL_DIR}/out/arch/arm64/boot/Image"
  local date_str
  date_str=$(date -u +%Y%m%d)

  local flavor_slug="clean"
  if [ "${FLAVENZ_FLAVOR}" = "bakasu-susfs" ]; then
    flavor_slug="bakasu-susfs"
  fi
  local zip_name="Flavenz-Peridot-v${RELEASE_VERSION}-${flavor_slug}${ZIP_VARIANT}-droidspaces.zip"
  local raw_img_name="Flavenz-Peridot-v${RELEASE_VERSION}-${flavor_slug}${ZIP_VARIANT}-droidspaces-Image"
  local zip_path="${OUT_DIST}/${zip_name}"
  local raw_img_path="${OUT_DIST}/${raw_img_name}"

  local root_label="No built-in root"
  if [ "${FLAVENZ_FLAVOR}" = "bakasu-susfs" ]; then
    root_label="BakaSU ${BAKASU_TAG} + SUSFS ${SUSFS_VERSION}"
  fi

  pushd "${ROOT}/anykernel" >/dev/null
  printf '%s\n' \
    '# AnyKernel3 Ramdisk Mod Script' \
    '# osm0sis @ xda-developers' \
    '' \
    '## AnyKernel setup' \
    '# begin properties' \
    "properties() { '" \
    "kernel.string=Flavenz Kernel (v${RELEASE_VERSION} ${FLAVENZ_FLAVOR}${ZIP_VARIANT}) by ZxAlif-ID" \
    'do.devicecheck=1' \
    'do.modules=0' \
    'do.systemless=1' \
    'do.cleanup=1' \
    'do.cleanuponabort=0' \
    'device.name1=peridot' \
    'device.name2=peridot_global' \
    "'; } # end properties" \
    '' \
    '## AnyKernel install' \
    'block=boot;' \
    'is_slot_device=auto;' \
    'ramdisk_compression=auto;' \
    'patch_vbmeta_flag=auto;' \
    'no_magisk_check=1;' \
    '' \
    '. tools/ak3-core.sh;' \
    '' \
    'ui_print " ";' \
    'ui_print "+================================================+";' \
    'ui_print "|                                                |";' \
    'ui_print "|   FLAVENZ KERNEL  //  POCO F6  //  Peridot    |";' \
    'ui_print "|   by ZxAlif-ID   //  ACK 6.1  //  SM8635     |";' \
    'ui_print "|                                                |";' \
    'ui_print "+================================================+";' \
    "ui_print \"|   Flavor : ${FLAVENZ_FLAVOR}${ZIP_VARIANT}  |  Droidspaces GKI 6.1   |\";" \
    "ui_print \"|   Version: ${RELEASE_VERSION} |  ${root_label} |\";" \
    'ui_print "+================================================+";' \
    'ui_print " ";' \
    'split_boot;' \
    "ui_print \">> Flashing Flavenz Kernel (${FLAVENZ_FLAVOR})...\";" \
    'flash_boot;' \
    'ui_print " ";' \
    'ui_print "[DONE] Flash selesai. Wipe Dalvik/Cache lalu reboot.";' \
    'ui_print " ";' \
    > anykernel.sh

  bash -n anykernel.sh || fail "anykernel.sh failed bash -n syntax check"

  cp "${img}" ./Image
  rm -f "${zip_path}"
  zip -r9 "${zip_path}" . -x "*.git*" "LICENSE.txt" >/dev/null
  rm -f ./Image
  popd >/dev/null

  [ -s "${zip_path}" ] || fail "AK3 zip missing/empty: ${zip_path}"
  unzip -t "${zip_path}" >/dev/null || fail "unzip -t integrity check failed on ${zip_path}"
  unzip -l "${zip_path}" | grep -qE '[[:space:]]anykernel\.sh$' || fail "anykernel.sh missing inside ${zip_name}"
  unzip -l "${zip_path}" | grep -qE '[[:space:]]Image$' || fail "Image missing inside ${zip_name}"

  cp "${img}" "${raw_img_path}"
  [ -s "${raw_img_path}" ] || fail "Raw Image copy missing/empty: ${raw_img_path}"

  pushd "${OUT_DIST}" >/dev/null
  sha256sum "${zip_name}" "${raw_img_name}" > SHA256SUMS.txt
  sha256sum -c SHA256SUMS.txt | tee -a "${OUT_DIST}/kabi-gate.log"
  popd >/dev/null

  local img_sha zip_sha img_size zip_size
  img_sha=$(sha256sum "${raw_img_path}" | awk '{print $1}')
  zip_sha=$(sha256sum "${zip_path}" | awk '{print $1}')
  img_size=$(stat -c%s "${raw_img_path}")
  zip_size=$(stat -c%s "${zip_path}")

  {
    printf '%s\n' "=== Flavenz Kernel Build Summary ==="
    printf '%s\n' "Version            : v${RELEASE_VERSION}"
    printf '%s\n' "Flavor             : ${FLAVENZ_FLAVOR}${ZIP_VARIANT}"
    printf '%s\n' "ACK Commit         : ${KERNEL_COMMIT}"
    printf '%s\n' "Expected KMI       : ${KERNEL_KMI}"
    printf '%s\n' "Neutron Clang      : ${NEUTRON_TAG}"
    printf '%s\n' "Build Timestamp    : ${KBUILD_BUILD_TIMESTAMP}"
    printf '%s\n' "AutoFDO Mode       : ${AUTOFDO_MODE}"
    printf '%s\n' "AutoFDO Profile    : ${AUTOFDO_PROFILE:-none}"
    printf '%s\n' "AK3 Zip            : ${zip_name} (${zip_size} bytes, sha256=${zip_sha})"
    printf '%s\n' "Raw Image          : ${raw_img_name} (${img_size} bytes, sha256=${img_sha})"
  } > "${OUT_DIST}/build-summary.txt"

  cat "${OUT_DIST}/build-summary.txt"

  if [ -n "${GITHUB_ENV:-}" ]; then
    {
      printf 'RELEASE_VERSION=%s\n' "${RELEASE_VERSION}"
      printf 'RELEASEDATE=%s\n' "${date_str}"
      printf 'ZIPNAME=%s\n' "${zip_name}"
      printf 'ZIPPATH=%s\n' "${zip_path}"
      printf 'RAW_IMAGE_NAME=%s\n' "${raw_img_name}"
      printf 'RAW_IMAGE_PATH=%s\n' "${raw_img_path}"
      printf 'KBUILD_BUILD_TIMESTAMP=%s\n' "${KBUILD_BUILD_TIMESTAMP}"
    } >> "${GITHUB_ENV}"
  fi
}

setup_toolchain
setup_ack_source
prepare_sources
build_kernel
verify_gates
package_deliverables
log "SUCCESS — deliverables staged in ${OUT_DIST}"
