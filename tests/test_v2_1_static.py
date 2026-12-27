import hashlib
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def sha256_file(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def parse_pins(path: Path) -> dict[str, str]:
    pins: dict[str, str] = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        k, v = line.split("=", 1)
        pins[k.strip()] = v.strip().strip('"').strip("'")
    return pins


class TestFlavenzV21Contracts(unittest.TestCase):
    def test_pins_env_has_immutable_bakasu_and_susfs_digests(self) -> None:
        pins = parse_pins(ROOT / "scripts/ci/pins.env")
        self.assertEqual(pins.get("BAKASU_TAG"), "v1.0.0")
        self.assertEqual(
            pins.get("BAKASU_COMMIT"),
            "5a0e8dd6cbfe62690d8060a3c3e98d35fe686eac",
        )
        self.assertEqual(
            pins.get("SUSFS_COMMIT"),
            "7489a211543e2a2b22f95d3c2f971ba642ecbe31",
        )
        mapping = {
            "SUSFS_PATCH_SHA256": ROOT / "patches/susfs/50_add_susfs_in_gki-android14-6.1.patch",
            "SUSFS_C_SHA256": ROOT / "patches/susfs/fs/susfs.c",
            "SUSFS_H_SHA256": ROOT / "patches/susfs/include/linux/susfs.h",
            "SUSFS_DEF_H_SHA256": ROOT / "patches/susfs/include/linux/susfs_def.h",
        }
        for key, fpath in mapping.items():
            self.assertTrue(fpath.is_file(), f"Missing vendored file: {fpath}")
            self.assertEqual(pins.get(key), sha256_file(fpath), f"Digest mismatch for {key}")

    def test_bakasu_susfs_fragment_contract(self) -> None:
        frag_path = ROOT / "configs/flavenz-bakasu-susfs.fragment"
        self.assertTrue(frag_path.is_file(), "Missing configs/flavenz-bakasu-susfs.fragment")
        text = frag_path.read_text(encoding="utf-8")
        for line in [
            "CONFIG_KSU=y",
            "CONFIG_KSU_SUSFS=y",
            "# CONFIG_KSU_TRACEPOINT_HOOK is not set",
            "# CONFIG_KSU_MANUAL_HOOK is not set",
            "CONFIG_KSU_MULTI_MANAGER_SUPPORT=y",
            "CONFIG_KSU_SUSFS_SUS_PATH=y",
            "CONFIG_KSU_SUSFS_SUS_MOUNT=y",
            "CONFIG_KSU_SUSFS_SUS_KSTAT=y",
            "CONFIG_KSU_SUSFS_SPOOF_UNAME=y",
            "CONFIG_KSU_SUSFS_SPOOF_CMDLINE_OR_BOOTCONFIG=y",
            "CONFIG_KSU_SUSFS_OPEN_REDIRECT=y",
            "CONFIG_KSU_SUSFS_SUS_MAP=y",
            "CONFIG_KSU_SUSFS_PRIORITY_UID_FILTER=y",
        ]:
            self.assertIn(line, text)
        for forbidden in [
            "CONFIG_CFS_BANDWIDTH=y",
            "CONFIG_CGROUP_PIDS=y",
            "CONFIG_CGROUP_DEVICE=y",
            "CONFIG_BRIDGE_NETFILTER=y",
            "CONFIG_NF_TABLES=y",
            "CONFIG_BOEFFLA_WL_BLOCKER=y",
        ]:
            self.assertNotIn(forbidden, text)

    def test_clean_droidspaces_fragment_unchanged_no_ksu(self) -> None:
        clean = (ROOT / "configs/flavenz-droidspaces.fragment").read_text(encoding="utf-8")
        self.assertNotIn("CONFIG_KSU=y", clean)
        self.assertNotIn("CONFIG_KSU_SUSFS=y", clean)
        self.assertIn("CONFIG_SYSVIPC=y", clean)

    def test_susfs_patch_zero_kabi_collision_and_valid_hooks(self) -> None:
        patch = (ROOT / "patches/susfs/50_add_susfs_in_gki-android14-6.1.patch").read_text(
            encoding="utf-8"
        )
        self.assertNotIn("include/linux/sched.h", patch)
        self.assertNotIn("ANDROID_KABI", patch)

        sections: dict[str, list[str]] = {}
        cur = None
        for line in patch.splitlines():
            m = re.match(r"^diff --git a/(\S+) b/", line)
            if m:
                cur = m.group(1)
                sections[cur] = []
            elif cur is not None:
                sections[cur].append(line)

        def added(rel: str) -> str:
            return "\n".join(
                l[1:]
                for l in sections.get(rel, [])
                if l.startswith("+") and not l.startswith("+++")
            )

        for rel, sym in [
            ("kernel/sys.c", "ksu_handle_setresuid"),
            ("fs/exec.c", "ksu_handle_execveat"),
            ("fs/open.c", "ksu_handle_faccessat"),
            ("fs/read_write.c", "ksu_handle_sys_read"),
            ("fs/stat.c", "ksu_handle_stat"),
            ("fs/stat.c", "ksu_handle_vfs_fstat"),
            ("kernel/reboot.c", "ksu_handle_sys_reboot"),
            ("drivers/input/input.c", "ksu_handle_input_handle_event"),
            ("security/selinux/hooks.c", "ksu_selinux_hide_running"),
        ]:
            self.assertIn(sym, added(rel), f"Missing hook {sym} in {rel}")

        for rel, sym in [
            ("fs/read_write.c", "ksu_vfs_read_hook"),
            ("drivers/input/input.c", "ksu_input_hook"),
            ("fs/exec.c", "ksu_execveat_hook"),
            ("fs/read_write.c", "ksu_init_rc_hook"),
            ("fs/stat.c", "ksu_init_rc_hook"),
        ]:
            self.assertIsNone(
                re.search(r"\b" + re.escape(sym) + r"\b", added(rel)),
                f"Incompatible legacy hook {sym} found in {rel}",
            )

    def test_build_kernel_supports_dual_flavor_and_strict_gates(self) -> None:
        script = (ROOT / "scripts/ci/build-kernel.sh").read_text(encoding="utf-8")
        self.assertIn('FLAVENZ_FLAVOR="${FLAVENZ_FLAVOR:-', script)
        self.assertIn("ack-clean|bakasu-susfs", script)
        self.assertIn("BAKASU_COMMIT", script)
        self.assertIn("SUSFS_PATCH_SHA256", script)
        self.assertIn("flavenz-bakasu-susfs.fragment", script)
        self.assertIn("susfs.o", script)
        self.assertIn("ksu_selinux_hide_running", script)
        # Never swallow patch failure with || echo
        self.assertIsNone(re.search(r"git\s+.*apply.*\|\|\s*echo", script))
        # Ensure AutoFDO cannot be accidentally enabled on bakasu-susfs
        self.assertIn("AutoFDO is disabled for bakasu-susfs", script)

    def test_pins_env_does_not_override_caller_flavenz_flavor(self) -> None:
        pins_text = (ROOT / "scripts/ci/pins.env").read_text(encoding="utf-8")
        self.assertNotRegex(pins_text, r'(?m)^FLAVENZ_FLAVOR="ack-clean"$')
        self.assertIn('FLAVENZ_FLAVOR="${FLAVENZ_FLAVOR:-ack-clean}"', pins_text)

    def test_build_kernel_sets_kmi_localversion_and_prevents_dirty_banner(self) -> None:
        script = (ROOT / "scripts/ci/build-kernel.sh").read_text(encoding="utf-8")
        self.assertIn("CONFIG_LOCALVERSION_AUTO is not set", script)
        self.assertIn('CONFIG_LOCALVERSION="%s"', script)
        # Never set both CONFIG_LOCALVERSION and make LOCALVERSION= (doubles KMI suffix)
        self.assertNotIn('"LOCALVERSION=${kmi_localversion}"', script)
        self.assertIn("kernelrelease", script)

    def test_build_boot_image_supports_flavor(self) -> None:
        script = (ROOT / "scripts/ci/build-boot-image.sh").read_text(encoding="utf-8")
        self.assertIn("FLAVOR=", script)
        self.assertIn("Flavenz-Peridot-${FLAVOR}-", script)

    def test_workflows_support_dual_flavor_and_prerelease(self) -> None:
        ds = (ROOT / ".github/workflows/build-droidspaces.yml").read_text(encoding="utf-8")
        self.assertIn("bakasu-susfs", ds)
        self.assertIn("ack-clean", ds)
        self.assertIn("--prerelease", ds)

        bi = (ROOT / ".github/workflows/build-image.yml").read_text(encoding="utf-8")
        self.assertIn("flavor", bi)
        self.assertIn("bakasu-susfs", bi)

    def test_v2_1_abi_parity_fragment_contract(self) -> None:
        frag_path = ROOT / "configs/flavenz-peridot-abi-parity.fragment"
        self.assertTrue(frag_path.is_file(), "Missing configs/flavenz-peridot-abi-parity.fragment")
        text = frag_path.read_text(encoding="utf-8")
        for line in [
            "# CONFIG_MODULE_SIG is not set",
            "# CONFIG_MODULE_SIG_PROTECT is not set",
            "# CONFIG_MEMFD_ASHMEM_SHIM is not set",
        ]:
            self.assertIn(line, text)
        for must_not_block in [
            "# CONFIG_MACVLAN is not set",
            "# CONFIG_IP6_NF_NAT is not set",
            "# CONFIG_IP6_NF_TARGET_MASQUERADE is not set",
        ]:
            self.assertNotIn(must_not_block, text)
        for forbidden_tweak in [
            "CONFIG_AUTOFDO_CLANG=y",
            "CONFIG_HZ_300=y",
            "CONFIG_TCP_CONG_BBR=y",
            "CONFIG_DEFAULT_BBR=y",
            "CONFIG_BOEFFLA_WL_BLOCKER=y",
            "CONFIG_NET_SCH_CAKE=y",
        ]:
            self.assertNotIn(forbidden_tweak, text)

    def test_droidspaces_fragment_has_full_v7_5_parity(self) -> None:
        clean = (ROOT / "configs/flavenz-droidspaces.fragment").read_text(encoding="utf-8")
        for required in [
            "CONFIG_SYSVIPC=y",
            "CONFIG_PID_NS=y",
            "CONFIG_DEVTMPFS_MOUNT=y",
            "CONFIG_NETFILTER_XT_MATCH_ADDRTYPE=y",
            "CONFIG_MACVLAN=y",
            "CONFIG_IP6_NF_NAT=y",
            "CONFIG_IP6_NF_TARGET_MASQUERADE=y",
        ]:
            self.assertIn(required, clean)

    def test_build_kernel_applies_abi_parity_gates_and_clean_naming(self) -> None:
        script = (ROOT / "scripts/ci/build-kernel.sh").read_text(encoding="utf-8")
        self.assertIn("flavenz-peridot-abi-parity.fragment", script)
        pos_match = re.search(r"req_pos=\((.*?)\)", script, re.S)
        neg_match = re.search(r"req_neg=\((.*?)\)", script, re.S)
        self.assertIsNotNone(pos_match)
        self.assertIsNotNone(neg_match)
        pos_block = pos_match.group(1)
        neg_block = neg_match.group(1)
        for sym in [
            "CONFIG_MACVLAN",
            "CONFIG_IP6_NF_NAT",
            "CONFIG_IP6_NF_TARGET_MASQUERADE",
        ]:
            self.assertIn(sym, pos_block, f"{sym} must be in req_pos")
            self.assertNotIn(sym, neg_block, f"{sym} must not be in req_neg")
        for sym in [
            "CONFIG_MODULE_SIG",
            "CONFIG_MODULE_SIG_PROTECT",
            "CONFIG_MEMFD_ASHMEM_SHIM",
        ]:
            self.assertNotIn(sym, pos_block, f"{sym} must not be in req_pos")
            self.assertIn(sym, neg_block, f"{sym} must be in req_neg")
        self.assertIn("Pre-build ABI parity check failed", script)
        self.assertIn(
            'Flavenz-Peridot-v${RELEASE_VERSION}-${flavor_slug}${ZIP_VARIANT}-droidspaces.zip',
            script,
        )
        self.assertNotIn(
            'Flavenz-Peridot-v${RELEASE_VERSION}-${flavor_slug}${ZIP_VARIANT}-droidspaces-Image',
            script,
        )

    def test_workflow_defaults_to_artifact_only_and_guards_stable(self) -> None:
        ds = (ROOT / ".github/workflows/build-droidspaces.yml").read_text(encoding="utf-8")
        self.assertIn('default: "artifact-only"', ds)
        self.assertIn("boot_verified_device", ds)
        self.assertIn("Flavenz Kernel ${REL_TAG} — Peridot", ds)

    def test_pins_env_v2_1_stable_version_and_kmi(self) -> None:
        pins = parse_pins(ROOT / "scripts/ci/pins.env")
        self.assertEqual(pins.get("FLAVENZ_VERSION_DEFAULT"), "2.1.0")
        self.assertEqual(
            pins.get("KERNEL_KMI"),
            "6.1.138-android14-11-ga3b9c44908dd-ab13320413",
        )

    def test_build_kernel_zip_only_skips_unused_targets_and_checks_cached_clang(self) -> None:
        script = (ROOT / "scripts/ci/build-kernel.sh").read_text(encoding="utf-8")
        # Skip Image.gz and 211 unused dtbs
        self.assertIn('make "${make_flags[@]}" Image 2>&1', script)
        self.assertNotIn("Image Image.gz dtbs", script)
        # ZIP-only deliverable & SHA256SUMS
        self.assertIn('sha256sum "${zip_name}" > SHA256SUMS.txt', script)
        self.assertNotIn('sha256sum "${zip_name}" "${raw_img_name}"', script)
        self.assertNotIn('cp "${img}" "${raw_img_path}"', script)
        # Defensive cached Clang health check with fallback download
        self.assertIn('"${CLANG_DIR}/bin/clang" --version >/dev/null 2>&1', script)
        # Phase timing telemetry helper
        self.assertIn("run_phase()", script)

    def test_workflow_zip_only_and_strict_clang_cache(self) -> None:
        ds = (ROOT / ".github/workflows/build-droidspaces.yml").read_text(encoding="utf-8")
        self.assertIn('default: "artifact-only"', ds)
        self.assertIn("boot_verified_device", ds)
        self.assertIn("actions/cache@v4", ds)
        self.assertIn("neutron-clang-30062026-b473a420d693-antman-0b32c45e3ad8", ds)
        self.assertIn("SKIP_TOOLCHAIN_SETUP:", ds)
        # No raw -Image upload in build or release jobs
        self.assertNotIn("dist/Flavenz-Peridot-*-Image", ds)
        self.assertNotIn('cp "${dir}"/Flavenz-Peridot-*-Image', ds)
        self.assertNotIn("Flavenz-Peridot-*.zip Flavenz-Peridot-*-Image SHA256SUMS.txt", ds)


if __name__ == "__main__":
    unittest.main()
