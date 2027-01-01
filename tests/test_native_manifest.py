"""Tests for the source-native Hekili manifest builder."""

from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
import build_native_manifest as manifest  # noqa: E402


class NativeManifestTests(unittest.TestCase):
    @staticmethod
    def expected_protected_revision_count() -> int:
        """The number of individually checked catalogue revisions is dynamic.
        
        Integrity of each original revision is independently enforced by
        validate_repository.py against the baseline Git blobs.
        """
        data = json.loads((ROOT / "catalogue" / "roles.json").read_text(encoding="utf-8-sig"))
        return sum(len(role["revisions"]) for role in data["roles"]
                   if role.get("support_status") == "Supported")

    def test_manifest_covers_all_supported_roles_and_prioritizes_p0_revisions(self) -> None:
        entries, verified = manifest.build_manifest(ROOT)
        names = {entry["apl_name"] for entry in entries}
        self.assertEqual(len(names), 23)
        self.assertEqual(verified, self.expected_protected_revision_count())
        self.assertEqual(
            [entry["apl_name"] for entry in entries[:8]],
            [
                "Warrior_Protection", "Druid_Guardian", "Druid_Guardian",
                "Druid_Guardian", "Druid_Guardian", "Druid_Guardian", "Warlock_Demonology", "Warlock_Demonology",
            ],
        )
        self.assertTrue(all(entry["pilot"] for entry in entries[:8]))
        self.assertEqual(entries[0]["revision"], "v1.0")
        self.assertEqual(entries[1]["revision"], "v1.0")
        self.assertEqual(entries[2]["revision"], "v1.1")
        self.assertEqual(entries[3]["revision"], "v1.2")
        self.assertEqual(entries[4]["revision"], "v1.3")
        self.assertEqual(entries[5]["revision"], "v1.4")
        ret = [entry for entry in entries if entry["apl_name"] == "Paladin_Retribution"]
        self.assertEqual(len(ret), 1)
        self.assertEqual(ret[0]["revision"], "v1.2")
        self.assertEqual(ret[0]["sha256"], "d5a05302c341bbbcb7a69157a40d0a4ae2df8504ce40838e03407515e4e4731b")

    def test_new_hunter_pet_actions_only_enter_v085_manifest(self) -> None:
        for version, expected in (
            ("v0.8.2", "v1.0"),
            ("v0.8.3", "v1.0"),
            ("v0.8.5", "v1.1"),
            ("v0.8.6", "v1.1"),
            ("v0.9.0", "v1.1"),
            ("v0.11.0", "v1.4"),
            ("v0.12.1", "v1.4"),
        ):
            entries, verified = manifest.build_manifest(ROOT, source_release=version)
            selected = [entry for entry in entries if entry["apl_name"] == "Hunter_BeastMastery"]
            self.assertEqual(len(selected), 1)
            self.assertEqual(selected[0]["revision"], expected, version)
            self.assertEqual(verified, self.expected_protected_revision_count())
        with self.assertRaises(ValueError):
            manifest.build_manifest(ROOT, source_release="latest")

    def test_feral_dps_v11_candidate_never_silently_replaces_current(self) -> None:
        # v1.1 is historical, but is not approved or the selected
        # import. All source-release manifests must honour the exact historical v1.0 test Draft.
        for version in ("v0.8.2", "v0.8.3", "v0.8.5"):
            entries, verified = manifest.build_manifest(ROOT, source_release=version)
            feral = [entry for entry in entries if entry["apl_name"] == "Druid_Feral"]
            self.assertEqual(len(feral), 1)
            self.assertEqual(feral[0]["revision"], "v1.0", version)
            self.assertEqual(
                feral[0]["apl_file"],
                "roles/Druid/Archive/APL_Druid_Feral_DPS_v1.0_Draft.txt",
            )
            self.assertEqual(verified, self.expected_protected_revision_count())

    def test_owner_druid_v18_designations_preserve_history(self) -> None:
        data = json.loads((ROOT / "catalogue" / "roles.json").read_text(encoding="utf-8"))
        for name, sha, old in (
            ("Druid_Feral", "1b2bbc4ac66458d3ff6b5667dab02d25c2177c49e89c285862521f44876429db", "v1.6"),
            ("Druid_Guardian", "c318d2cdc2e63efd505735ed6cdc22b6fbdc88e6637c55a29c7f87248ee407ad", "v1.0"),
        ):
            role = next(r for r in data["roles"] if r["apl_name"] == name)
            current = next(v for v in role["revisions"] if v["apl_file"] == role["protected_rollback_apl"])
            self.assertEqual("v1.8", current["revision"])
            self.assertEqual("ReportedWorking", current["status"])
            self.assertEqual(sha, current["sha256"])
            self.assertEqual(role["preferred_apl"], role["last_working_apl"])
            self.assertEqual(current["apl_file"], role["last_working_apl"])
            self.assertIsNone(role["last_approved_apl"])
            self.assertEqual("NeedsRetest", role["validation_status"])
            prior = next(v for v in role["revisions"] if v["revision"] == old)
            self.assertIn("/Archive/", prior["apl_file"])
            self.assertEqual(current, manifest.select_revision(role, "v0.12.1"))
            self.assertNotEqual(current, manifest.select_revision(role, "v0.11.0"))

    def test_fury_guarded_candidate_does_not_displace_protected_current(self) -> None:
        # The newest Fury v1.1 is a standalone Draft under Candidates; all
        # supported release manifests still use the exact v1.0 Current.
        for version in ("v0.8.2", "v0.8.3", "v0.8.5", "v0.8.6"):
            entries, verified = manifest.build_manifest(ROOT, source_release=version)
            selected = [row for row in entries if row["apl_name"] == "Warrior_Fury"]
            self.assertEqual(len(selected), 1)
            self.assertEqual(selected[0]["revision"], "v1.0", version)
            self.assertEqual(selected[0]["apl_file"],
                             "roles/Warrior/Current/APL_Warrior_Fury_DPS_v1.0_Draft.txt")
            self.assertEqual(verified, self.expected_protected_revision_count())


    def test_unselected_newer_bm_candidate_does_not_replace_current(self) -> None:
        """Owner-reported v1.4 is selected; later Draft does not auto-promote."""
        import copy
        data = json.loads((ROOT / "catalogue" / "roles.json").read_text(encoding="utf-8-sig"))
        hunter = copy.deepcopy(next(role for role in data["roles"]
                                    if role["apl_name"] == "Hunter_BeastMastery"))
        self.assertEqual(hunter["preferred_apl"], hunter["protected_rollback_apl"])
        self.assertEqual(hunter["last_working_apl"], hunter["protected_rollback_apl"])
        self.assertIsNone(hunter["last_approved_apl"])
        candidate = copy.deepcopy(hunter["revisions"][-1])
        major, minor = hunter["latest_revision"].split(".")
        candidate["revision"] = f"{major}.{int(minor) + 1}"
        candidate["apl_file"] = f"roles/Hunter/Candidates/APL_Hunter_BeastMastery_{candidate['revision']}_Draft.txt"
        candidate["status"] = "Draft"
        hunter["revisions"].append(candidate)
        hunter["latest_revision"] = candidate["revision"]
        for version in ("v0.11.0", "v0.12.1"):
            chosen = manifest.select_revision(hunter, version)
            self.assertEqual("v1.4", chosen["revision"])
            self.assertEqual(hunter["protected_rollback_apl"], chosen["apl_file"])
        self.assertEqual("v1.1", manifest.select_revision(hunter, "v0.9.0")["revision"])
        self.assertEqual("v1.0", manifest.select_revision(hunter, "v0.8.2")["revision"])

    def test_historical_hunter_fallback_and_candidate_only_fail_closed(self) -> None:
        """Retain v0.8.2 archive compatibility; never silently select Candidates."""
        data = json.loads((ROOT / "catalogue" / "roles.json").read_text(encoding="utf-8-sig"))
        hunter = next(role for role in data["roles"]
                      if role["apl_name"] == "Hunter_BeastMastery")
        old = manifest.select_revision(hunter, "v0.8.2")
        self.assertEqual("v1.0", old["revision"])
        self.assertIn("/Archive/", old["apl_file"])

        candidate_only = {
            "apl_name": "Hunter_BeastMastery",
            "preferred_apl": None,
            "revisions": [{
                "revision": "v9.9",
                "apl_file": "roles/Hunter/Candidates/APL_Hunter_BeastMastery_v9.9_Draft.txt",
                "min_source_release": "v0.9.0",
            }],
        }
        with self.assertRaisesRegex(ValueError, "cannot auto-promote"):
            manifest.select_revision(candidate_only, "v0.9.0")

    def test_protected_v082_bundle_selects_original_hunter(self) -> None:
        import build_testing_bundle
        import json
        from zipfile import ZipFile

        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "v082.zip"
            build_testing_bundle.build_bundle(output)
            with ZipFile(output) as archive:
                payload = json.loads(archive.read("manifest.json"))
                bm = next(row for row in payload["supported"]
                          if row["apl_name"] == "Hunter_BeastMastery")
                self.assertEqual(bm["selected"]["revision"], "v1.0")
                self.assertTrue(bm["bundle_path"].endswith("APL_Hunter_BeastMastery_DPS_v1.0_Draft.txt"))
                self.assertFalse(any("BeastMastery_v1.1" in name for name in archive.namelist()))

    def test_weekly_bundle_preserves_explicit_profiles_and_comparators(self) -> None:
        import build_testing_bundle
        import hashlib
        from zipfile import ZipFile
        plan = json.loads((ROOT / "docs/knowledge/state.json").read_text())["weekly_live"]
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "weekly.zip"
            build_testing_bundle.build_weekly_bundle(output)
            with ZipFile(output) as archive:
                payload = json.loads(archive.read("manifest.json"))
                self.assertEqual(len(payload["slots"]), len(plan["slots"]))
                self.assertLessEqual(len(payload["slots"]), 4)
                self.assertEqual(payload["release_pin"], plan["release_pin"])
                for row, source in zip(payload["slots"], plan["slots"]):
                    self.assertEqual(row["apl_file"], source["apl_file"])
                    self.assertEqual(row["result"], source["result"])
                    self.assertLessEqual(row["minutes"], 10)
                    for label, exact in (("testing", source), ("comparators", source["comparator"])):
                        data = archive.read(row[label + "_member"])
                        self.assertEqual(hashlib.sha256(data).hexdigest(), exact["sha256"])
                        self.assertEqual(data, (ROOT / exact["apl_file"]).read_bytes())

    def test_current_only_uses_exact_protected_paths_not_historical_or_candidate(self) -> None:
        pin = json.loads((ROOT / "docs/knowledge/engine/current-release.json").read_text())["release_tag"]
        entries, verified = manifest.build_manifest(ROOT, source_release=pin, current_only=True)
        roles = {r["apl_name"]: r for r in json.loads((ROOT / "catalogue/roles.json").read_text(encoding="utf-8-sig"))["roles"]
                 if r["support_status"] == "Supported"}
        self.assertEqual(len(entries), len(roles))
        self.assertEqual(len(entries), 23)
        self.assertEqual([r["apl_name"] for r in entries[:3]], ["Druid_Guardian", "Hunter_BeastMastery", "Druid_Feral"])
        self.assertEqual(verified, self.expected_protected_revision_count())
        for row in entries:
            role = roles[row["apl_name"]]
            self.assertEqual(row["apl_file"], role["protected_rollback_apl"])
            self.assertIn("/Current/", row["apl_file"])
            self.assertFalse(row["pilot"])
            self.assertEqual(row["sha256"], next(v["sha256"] for v in role["revisions"] if v["apl_file"] == row["apl_file"]))
        ret = next(r for r in entries if r["apl_name"] == "Paladin_Retribution")
        self.assertEqual(ret["revision"], "v1.0")  # known blocked import must not be hidden

    def test_current_only_fails_closed_on_incompatible_current(self) -> None:
        with self.assertRaisesRegex(ValueError, "protected Current requires newer source"):
            manifest.build_manifest(ROOT, source_release="v0.8.2", current_only=True)

    def test_exact_compat_historical_scope_keeps_prior_and_current_requires_latest(self) -> None:
        from build_exact_compat_manifest import select_exact_revisions
        role = {
            "apl_name": "Warrior_Arms",
            "protected_rollback_apl": "roles/Warrior/Current/a.txt",
            "latest_revision": "v1.3",
            "revisions": [
                {"revision": "v1.0", "apl_file": "roles/Warrior/Current/a.txt"},
                {"revision": "v1.2", "apl_file": "roles/Warrior/Candidates/b.txt",
                 "min_source_release": "v0.12.1"},
                {"revision": "v1.3", "apl_file": "roles/Warrior/Candidates/c.txt",
                 "min_source_release": "v1.0.0"},
            ],
        }
        self.assertEqual(["v1.0", "v1.2"], [v["revision"] for v in
                         select_exact_revisions(role, "v0.12.1", "v1.0.0")])
        self.assertEqual(["v1.0", "v1.3"], [v["revision"] for v in
                         select_exact_revisions(role, "v1.0.0", "v1.0.0")])
        with self.assertRaisesRegex(ValueError, "newer release requirement"):
            select_exact_revisions(role, "v0.12.1", "v0.12.1")
        role["revisions"][0]["min_source_release"] = "v1.0.0"
        with self.assertRaisesRegex(ValueError, "newer release requirement"):
            select_exact_revisions(role, "v0.12.1", "v1.0.0")

    def test_manifest_is_valid_lua_and_contains_exact_hashes(self) -> None:
        entries, _ = manifest.build_manifest(ROOT)
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "manifest.lua"
            manifest.write_lua_manifest(entries, output)
            text = output.read_text(encoding="utf-8")
        self.assertTrue(text.startswith("return {\n"))
        self.assertIn(entries[0]["sha256"], text)
        self.assertIn('apl_name = "Warrior_Protection"', text)


if __name__ == "__main__":
    unittest.main()
