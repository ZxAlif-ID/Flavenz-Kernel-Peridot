#!/usr/bin/env bash
# =============================================================================
# scripts/ci/build-boot-image.sh
# Repack Image (ack-clean) -> fla-boot.img for RAM-only boot test (`fastboot boot`).
#
# Replaces only the kernel payload inside a stock boot.img header so testing via
# `fastboot boot` does not touch partitions.
#
# boot.img source priority:
#   1. BOOTIMG_URL   : direct URL to stock boot.img backup
#   2. SELFTEST=true : synthetic v3 header via python3 (CI pipeline selftest only)
#   3. template/boot.img in repo (if present)
#
# Optional env:
#   SOURCE_RUN_ID : workflow run ID providing ack-clean Image (empty = latest
#                   successful run of build-droidspaces.yml on main)
#   LOCAL_IMAGE   : local Image path (skips gh artifact download)
#
# Output: dist/fla-boot-<date>.img + dist/fla-boot-info.txt
# =============================================================================
set -euo pipefail

SCRIPT_PATH="${BASH_SOURCE[0]}"
ROOT=$(cd "$(dirname "$SCRIPT_PATH")/../.." && pwd)
OUTDIR="${BOOT_OUTDIR:-$ROOT/dist}"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$OUTDIR"

REPO="${GITHUB_REPOSITORY:-}"
if [ -z "$REPO" ]; then
  REPO=$(git -C "$ROOT" remote get-url origin | sed -E 's#.*github\.com[:/]##; s#\.git$##')
fi

log()  { echo "[fla-boot] $*"; }
fail() { echo "::error::[fla-boot] $*" >&2; exit 1; }

fetch() {
  local url="$1" out="$2" i
  for i in 1 2 3; do
    if curl -fsSL --connect-timeout 20 --max-time 600 "$url" -o "$out"; then
      return 0
    fi
    log "fetch attempt $i failed: $url"
    rm -f "$out"
    [ "$i" = 3 ] || sleep $((i * 15))
  done
  return 1
}

require() { command -v "$1" >/dev/null 2>&1 || fail "missing binary '$1'"; }
for b in curl unzip sha256sum python3 git stat awk sed; do require "$b"; done

# ------------------------------------------------------------------- mode
if [ -n "${BOOTIMG_URL:-}" ]; then
  MODE=url
elif [ "${SELFTEST:-false}" = "true" ]; then
  MODE=selftest
elif [ -f "$ROOT/template/boot.img" ]; then
  MODE=repo
else
  fail "No boot.img source. Provide BOOTIMG_URL, commit template/boot.img, or set SELFTEST=true."
fi
FLAVOR="${FLAVOR:-ack-clean}"
case "$FLAVOR" in
  ack-clean|bakasu-susfs) ;;
  *) fail "Invalid FLAVOR: '$FLAVOR' (expected ack-clean or bakasu-susfs)" ;;
esac
log "MODE=$MODE flavor=$FLAVOR repo=$REPO"

# ------------------------------------------------------------------- magiskboot
# Vendored magiskboot (no external download at runtime):
#   - aarch64 : anykernel/tools/magiskboot
#   - x86_64  : scripts/ci/bin/magiskboot-x86_64 (Magisk v30.7)
select_magiskboot() {
  case "$(uname -m)" in
    aarch64)
      MAGISKBOOT="$ROOT/anykernel/tools/magiskboot"
      BOOTABI=aarch64
      ;;
    x86_64)
      MAGISKBOOT="$ROOT/scripts/ci/bin/magiskboot-x86_64"
      BOOTABI=x86_64
      ;;
    *) fail "unsupported architecture: $(uname -m)" ;;
  esac
  [ -x "$MAGISKBOOT" ] || fail "vendored magiskboot missing or not executable: $MAGISKBOOT"
  local out
  if ! out=$("$MAGISKBOOT" 2>&1); then
    printf '%s\n' "$out" | head -n 2
  fi
  log "magiskboot ready ($BOOTABI): $MAGISKBOOT"
}

# ------------------------------------------------------------------- source Image
get_image() {
  cd "$WORK"
  if [ -n "${LOCAL_IMAGE:-}" ]; then
    cp "$LOCAL_IMAGE" Image
    log "Image from LOCAL_IMAGE: $LOCAL_IMAGE"
    SOURCE_NOTE="Image from LOCAL_IMAGE"
    return 0
  fi

  local run_id="${SOURCE_RUN_ID:-}"
  if [ -z "$run_id" ]; then
    run_id=$(gh api "repos/$REPO/actions/workflows/build-droidspaces.yml/runs?status=success&branch=main&per_page=1" \
      --jq '.workflow_runs[0].id') || fail "failed to query latest build-droidspaces.yml run"
    [ -n "$run_id" ] && [ "$run_id" != "null" ] || fail "no successful build-droidspaces.yml run found on main"
  fi
  RUN_URL="https://github.com/$REPO/actions/runs/$run_id"
  log "source run: $RUN_URL"

  local art_name
  art_name=$(gh api "repos/$REPO/actions/runs/$run_id/artifacts?per_page=100" \
    --jq "[.artifacts[] | select(.name | startswith(\"Flavenz-Peridot-${FLAVOR}-\"))] | sort_by(.id) | last | .name // \"\"") \
    || fail "failed to query artifacts for run $run_id"

  # Fallback to legacy artifact prefix only when targeting ack-clean on an older run
  if [ -z "$art_name" ] && [ "$FLAVOR" = "ack-clean" ]; then
    art_name=$(gh api "repos/$REPO/actions/runs/$run_id/artifacts?per_page=100" \
      --jq '[.artifacts[] | select(.name | startswith("Peridot-Kernel-ack-"))] | sort_by(.id) | last | .name // ""') \
      || fail "failed to query fallback artifacts for run $run_id"
  fi
  [ -n "$art_name" ] || fail "no Flavenz-Peridot-${FLAVOR}-* artifact found in run $run_id"
  log "artifact: $art_name"

  rm -rf "$WORK/artifact_dl"
  gh run download "$run_id" -R "$REPO" -n "$art_name" -D "$WORK/artifact_dl" \
    || fail "gh run download failed for $art_name"

  local akzip raw_img
  akzip=$(find "$WORK/artifact_dl" -maxdepth 2 -name 'Flavenz-Peridot-*.zip' | head -n1 || true)
  if [ -z "$akzip" ]; then
    akzip=$(find "$WORK/artifact_dl" -maxdepth 2 -name 'Peridot-Kernel-*.zip' | head -n1 || true)
  fi

  if [ -n "$akzip" ]; then
    unzip -o "$akzip" Image -d "$WORK" >/dev/null || fail "Image missing inside zip $akzip"
  else
    raw_img=$(find "$WORK/artifact_dl" -maxdepth 2 -name 'Flavenz-Peridot-*-Image' | head -n1 || true)
    [ -n "$raw_img" ] || fail "no Flavenz-Peridot-*.zip, fallback Peridot-Kernel-*.zip, or raw Image found in $art_name"
    cp "$raw_img" "$WORK/Image"
  fi

  SOURCE_NOTE="Image from artifact ${art_name} (run ${RUN_URL})"
  return 0
}

verify_image() {
  local img="$WORK/Image"
  [ -s "$img" ] || fail "Image is empty or missing"
  local size
  size=$(stat -c%s "$img")
  [ "$size" -gt 8388608 ] || fail "Image too small (${size} bytes)"
  VER=$(tr -c '[:print:]' '\n' < "$img" | grep -m1 '^Linux version' || true)
  [ -n "$VER" ] || fail "Linux version banner not found in Image"
  echo "$VER" | grep -q '^Linux version 6\.1\.138-android14-11' \
    || fail "Image uname does not match GKI 6.1.138-android14-11: '${VER}'"
  log "Image OK (${size} bytes): ${VER}"
}

# ------------------------------------------------------------------- boot.img source
make_synthetic_bootimg() {
  python3 - "$WORK/Image" "$WORK/boot.img" <<'PY'
import struct, sys, gzip

kernel_path, out_path = sys.argv[1], sys.argv[2]
with open(kernel_path, "rb") as f:
    kernel = f.read()
kernel_gz = gzip.compress(kernel, compresslevel=6)

pagesize = 4096
cmdline = b"fla-boot SELFTEST synthetic header - NOT stock"
hdr = bytearray(1580)
hdr[0:8] = b"ANDROID!"
struct.pack_into("<I", hdr,  8, len(kernel_gz))
struct.pack_into("<I", hdr, 16, 0)
struct.pack_into("<I", hdr, 20, 1580)
struct.pack_into("<I", hdr, 40, 3)
hdr[44:44+len(cmdline)] = cmdline

def pad_to_page(data):
    n = (len(data) + pagesize - 1) // pagesize * pagesize
    return data + b"\x00" * (n - len(data))

blob = pad_to_page(bytes(hdr)) + pad_to_page(kernel_gz)
with open(out_path, "wb") as f:
    f.write(blob)
print(f"synthetic v3: hdr={len(hdr)} kernel_gz={len(kernel_gz)} total={len(blob)}")
PY
  [ -s "$WORK/boot.img" ] || fail "failed to create synthetic boot.img"
  log "synthetic boot.img created (selftest only)"
}

get_bootimg() {
  cd "$WORK"
  case "$MODE" in
    selftest)
      make_synthetic_bootimg
      SOURCE_HEADER="SYNTHETIC (v3 selftest header — NOT stock peridot)"
      ;;
    url)
      fetch "$BOOTIMG_URL" "$WORK/boot.img" || fail "failed to download BOOTIMG_URL"
      SOURCE_HEADER="stock boot.img from BOOTIMG_URL"
      ;;
    repo)
      cp "$ROOT/template/boot.img" "$WORK/boot.img"
      SOURCE_HEADER="stock boot.img from template/boot.img"
      ;;
  esac
  [ -s "$WORK/boot.img" ] || fail "source boot.img is empty"
  local size
  size=$(stat -c%s "$WORK/boot.img")
  if [ "$MODE" != "selftest" ]; then
    [ "$size" -gt 8388608 ] || fail "source boot.img too small (${size} bytes)"
  fi
  BOOT_SHA=$(sha256sum "$WORK/boot.img" | cut -d' ' -f1)
  BOOT_SIZE=$size
  log "source boot.img OK (${size} bytes, sha256 ${BOOT_SHA})"
}

# ------------------------------------------------------------------- repack + verify
INFO_LOG="$WORK/info-log.txt"
: > "$INFO_LOG"

do_repack() {
  mkdir -p "$WORK/repack"
  cd "$WORK/repack"
  cp "$WORK/boot.img" .
  log "unpacking source boot.img..."
  "$MAGISKBOOT" unpack boot.img 2>&1 | tee unpack-stock.log | tee -a "$INFO_LOG"
  {
    echo "--- unpacked components ---"
    ls -l | sed -n '/kernel\|ramdisk\|dtb\|second\|recovery_dtbo/p'
  } | tee -a "$INFO_LOG"

  cp "$WORK/Image" ./kernel

  "$MAGISKBOOT" repack boot.img fla-boot.img 2>&1 | tee repack.log | tee -a "$INFO_LOG"
  [ -s fla-boot.img ] || fail "repack did not produce fla-boot.img"
  log "repack OK: $(stat -c%s fla-boot.img) bytes"
}

do_verify() {
  mkdir -p "$WORK/verify"
  cd "$WORK/verify"
  cp "$WORK/repack/fla-boot.img" .
  log "verifying roundtrip unpack..."
  "$MAGISKBOOT" unpack fla-boot.img 2>&1 | tee unpack-new.log | tee -a "$INFO_LOG"
  [ -s kernel ] || fail "roundtrip unpack missing kernel"

  local sha_img sha_k2
  sha_img=$(sha256sum "$WORK/Image" | cut -d' ' -f1)
  sha_k2=$(sha256sum kernel | cut -d' ' -f1)
  if [ "$sha_img" = "$sha_k2" ]; then
    echo "[verify] kernel payload IDENTICAL to source Image (sha256 match)" | tee -a "$INFO_LOG"
  else
    fail "roundtrip mismatch: repacked (${sha_k2}) != source (${sha_img})"
  fi

  local rp="$WORK/repack" f ok=1
  for f in ramdisk.cpio dtb second recovery_dtbo extra; do
    if [ -f "$rp/$f" ]; then
      if [ -f "$f" ] && [ "$(sha256sum "$rp/$f" | cut -d' ' -f1)" = "$(sha256sum "$f" | cut -d' ' -f1)" ]; then
        echo "[verify] $f preserved identically" | tee -a "$INFO_LOG"
      else
        echo "[verify] FAIL: $f changed during repack" | tee -a "$INFO_LOG"
        ok=0
      fi
    fi
  done
  [ "$ok" = 1 ] || fail "non-kernel component modified during repack"

  { echo "--- source header (128 bytes) ---"; od -A x -t x1z -N 128 "$WORK/boot.img"
    echo "--- fla-boot header (128 bytes) ---"; od -A x -t x1z -N 128 "$WORK/repack/fla-boot.img"
  } | tee -a "$INFO_LOG"
}

# ------------------------------------------------------------------- stage
stage_out() {
  local new_size new_sha date_suffix name
  new_size=$(stat -c%s "$WORK/repack/fla-boot.img")
  new_sha=$(sha256sum "$WORK/repack/fla-boot.img" | cut -d' ' -f1)
  date_suffix=$(date -u +%Y%m%d)
  name="fla-boot-${date_suffix}"
  [ "$MODE" = "selftest" ] && name="${name}-selftest"

  cp "$WORK/repack/fla-boot.img" "$OUTDIR/${name}.img"

  {
    echo "=== fla-boot.img build info (${date_suffix} UTC) ==="
    echo "Mode          : $MODE"
    echo "Header source : $SOURCE_HEADER"
    echo "Kernel source : $SOURCE_NOTE"
    echo "Image banner  : ${VER}"
    echo "Source boot   : ${BOOT_SIZE} bytes, sha256 ${BOOT_SHA}"
    echo "fla-boot.img  : ${new_size} bytes, sha256 ${new_sha}"
    echo ""
    if [ "$MODE" = "selftest" ]; then
      echo "!!! SELFTEST MODE: synthetic header, NOT stock peridot. Do NOT boot on device."
      echo ""
    fi
    echo "=== RAM-ONLY TEST ==="
    echo "fastboot boot ${name}.img"
    echo ""
    echo "=== Unpack log ==="
    cat "$INFO_LOG"
  } > "$OUTDIR/fla-boot-info.txt"

  if [ -n "${GITHUB_ENV:-}" ]; then
    {
      echo "BOOT_ARTIFACT_NAME=${name}"
      echo "BOOT_OUTDIR=${OUTDIR}"
    } >> "$GITHUB_ENV"
  fi

  log "staged: ${OUTDIR}/${name}.img + fla-boot-info.txt"
  ls -lh "$OUTDIR"
}

select_magiskboot
get_image
verify_image
get_bootimg
do_repack
do_verify
stage_out
log "DONE — fla-boot.img ready"
