"""Fast exact-byte observability regression and reachability tests."""
from __future__ import annotations

import copy
import json
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
import audit_apl_observability as audit


class ObservabilityTests(unittest.TestCase):
    def test_catalogue_growth_and_historical_debt(self):
        # The repository verifies every APL path and exact SHA independently.
        # Dynamic new-Draft counts must not make this audit spuriously RED;
        # the floor protects all previously checked historical revisions.
        catalogue = json.loads((ROOT / "catalogue/roles.json").read_text())["roles"]
        expected = sum(len(role["revisions"]) for role in catalogue)
        self.assertGreaterEqual(expected, 41, "historical 41-revision floor regressed")
        all_rows, flagged = audit.analyse(ROOT)
        self.assertEqual(expected, len(all_rows))
        self.assertEqual(6, len(flagged))
        self.assertEqual(20, sum(len(x["findings"]) for x in flagged))
        self.assertEqual(
            {"Druid_Feral", "Warrior_Arms", "Warlock_Demonology"},
            {x["role"] for x in flagged}
        )
        baseline = json.loads((ROOT / audit.BASELINE).read_text())
        self.assertEqual([], audit.compare_baseline(flagged, baseline))
        p0 = [x for x in all_rows if x["role"] in
              {"Druid_Guardian", "Hunter_BeastMastery"}]
        expected_p0 = sum(len(role["revisions"]) for role in catalogue
                          if role["apl_name"] in
                          {"Druid_Guardian", "Hunter_BeastMastery"})
        self.assertGreaterEqual(expected_p0, 10,
                                "previously verified P0 candidate coverage shrank")
        self.assertEqual(expected_p0, len(p0))
        self.assertTrue(all(not x["findings"] for x in p0))

    def test_combat_hidden_health_through_nested_action_calls(self):
        source = (
            "actions.precombat=bloodrage,if=health.pct>=95\n"
            "actions=call_action_list,name=cat\n"
            "actions.cat+=/call_action_list,name=defensives\n"
            "actions.defensives=barkskin,if=health.pct<50\n"
        )
        found = audit.scan_apl(source)
        self.assertEqual(2, len(found))
        self.assertEqual(
            [("player_health", "precombat"), ("player_health", "combat")],
            [(x["rule"], x["phase"]) for x in found]
        )

    def test_precombat_list_reused_by_combat_is_not_safe(self):
        source = (
            "actions.precombat=call_action_list,name=shared\n"
            "actions=call_action_list,name=shared\n"
            "actions.shared=bloodrage,if=health.pct>=95\n"
        )
        found = audit.scan_apl(source)
        self.assertEqual("combat", found[0]["phase"])

    def test_exact_feral_health_branch_no_broad_waiver(self):
        line = "actions=" + audit.FERAL_BARKSKIN_HEALTH + "\n"
        self.assertEqual([], audit.scan_apl(line, "v0.12.1"))
        self.assertEqual([], audit.scan_apl("actions=wrath\nactions+=/" + audit.FERAL_BARKSKIN_HEALTH + "\n", "v0.12.1"))
        self.assertEqual(1, len(audit.scan_apl(line, "v0.11.0")))
        for unsafe in (
            "actions=barkskin,if=toggle.defensives&action.barkskin.known&action.barkskin.ready&combat>0&aggro&target.within5&((group|active_enemies>=2)|(health.known&health.pct<=65))&!buff.barkskin.up&gcd.remains<=0\n",
            line.replace("health.known&", ""),
            line.replace("health.known&", "!health.known&"),
            line.replace("health.known&", "health.known|"),
            line.replace("health.pct<=65", "health.pct<=95"),
            line.replace("barkskin,", "bloodrage,", 1),
            line.replace("&aggro", ""),
            line.replace("&gcd.remains<=0", ""),
            line.replace("actions=", "actions.precombat="),
            line.rstrip() + "|1\n",
        ):
            self.assertEqual(1, len(audit.scan_apl(unsafe, "v0.12.1")), unsafe)

    def test_exact_ret_emergency_no_broad_waiver(self):
        line = "actions=" + audit.RET_EMERGENCY_HEALTH + "\n"
        self.assertEqual([], audit.scan_apl(line, "v0.12.1"))
        self.assertEqual(1, len(audit.scan_apl(line, "v0.12.0")))
        for unsafe in (
            line.replace("health.known&", ""),
            line.replace("health.known&", "!health.known&"),
            line.replace("health.known&", "health.known|"),
            line.replace("health.pct<=20", "health.pct<=95"),
            line.replace("&!group", ""),
            line.replace("&aggro", ""),
            line.replace("&!buff.forbearance.up", ""),
            line.replace("&toggle.defensives", ""),
            line.replace("&gcd.remains<=0", ""),
            line.replace("divine_shield,", "bloodrage,", 1),
            line.replace("actions=", "actions.precombat="),
            line.rstrip() + "|1\n",
        ):
            self.assertEqual(1, len(audit.scan_apl(unsafe, "v0.12.1")), unsafe)

    def test_release_guard_is_narrow_and_fail_closed(self):
        src = "actions.precombat=bloodrage,if=health.known&health.pct>=95&rage.lo<=10\n"
        self.assertEqual([], audit.scan_apl(src, "v0.12.1"))
        for version in ("", "v0.11.0", "v0.12.0", "garbage"):
            self.assertEqual(1, len(audit.scan_apl(src, version)))
        for unsafe in (
            src.replace("health.known&", ""),
            src.replace("health.known&", "!health.known&"),
            src.replace("health.known&", "health.known|"),
            src.replace("&rage.lo<=10", "|rage.lo<=10"),
            src.replace("&rage.lo<=10", "^rage.lo<=10"),
            src.replace("&rage.lo<=10", "&(rage.lo<=10)"),
            src.rstrip() + ",value=1\n",
            src.replace("actions.precombat", "actions"),
            src.replace("bloodrage,", "divine_shield,", 1),
            src.replace("health.pct", "health.current"),
            src + "actions=call_action_list,name=precombat\n",
        ):
            self.assertEqual(1, len(audit.scan_apl(unsafe, "v0.12.1")), unsafe)
        self.assertEqual(["pet_health"], [x["rule"] for x in audit.scan_apl(
            src.replace("&rage.lo<=10", "&pet.health.pct>50"), "v0.12.1")])

    def test_pet_health_is_observability_debt_not_ignored(self):
        source = (
            "actions=wrath,if=pet.health.pct<20&health.max>0&healthstone.known&"
            "target.health.max>1&rage.lo>12\n"
        )
        self.assertEqual([("pet_health", "combat")],
                         [(x["rule"], x["phase"]) for x in audit.scan_apl(source)])
        source = (
            "actions=wrath,if=health<50&target.health.pct<=20&"
            "incoming_magic_damage_5s>200&at_risk>0&fight_remains<8&"
            "target.time_to_pct_20<10\n"
        )
        found = audit.scan_apl(source)
        self.assertEqual(
            {"player_health", "target_health", "hidden_incoming",
             "group_health", "fixed_fight_time"}, {x["rule"] for x in found}
        )
        self.assertEqual(6, len(found))

    def test_pet_health_unobservable_even_before_combat(self):
        source = (
            "actions.precombat=mend_pet,if=pet.health.current<50\n"
            "actions=call_action_list,name=pet_care\n"
            "actions.pet_care=mend_pet,if=pet.health.pct<60\n"
        )
        found = audit.scan_apl(source)
        self.assertEqual(
            [("pet_health", "precombat"), ("pet_health", "combat")],
            [(x["rule"], x["phase"]) for x in found])
        self.assertEqual(
            {"pet_health:combat": 1, "pet_health:precombat": 1},
            audit.signatures(found))

    def test_unreachable_lists_not_mistaken_for_castability_proof(self):
        rows = audit.action_lines(
            "actions=wrath\n"
            "actions.never=wrath,if=health.pct<50\n"
        )
        self.assertEqual("unreachable/unproven", audit.phases(rows)["never"])

    def test_new_hidden_state_and_baseline_mutation_fail_closed(self):
        _, flagged = audit.analyse(ROOT)
        baseline = json.loads((ROOT / audit.BASELINE).read_text())
        fake = copy.deepcopy(flagged)
        fake.append({
            "role": "Hunter_BeastMastery", "revision": "v9.9",
            "path": "roles/Hunter/Candidates/new.txt", "sha256": "a" * 64,
            "signatures": {"player_health:combat": 1},
            "findings": [{"token": "health.pct"}]
        })
        self.assertTrue(any("NEW source-state exposure" in msg for msg in
                            audit.compare_baseline(fake, baseline)))
        # Existing baseline cannot silently exempt a new dead pet-health guard.
        fake[-1]["signatures"] = {"pet_health:combat": 1}
        self.assertTrue(any("NEW source-state exposure" in msg for msg in
                            audit.compare_baseline(fake, baseline)))
        broken = copy.deepcopy(flagged)
        broken[0]["signatures"] = {"player_health:combat": 2}
        self.assertTrue(any("baseline mismatch" in msg for msg in
                            audit.compare_baseline(broken, baseline)))

    def test_matrix_never_turns_unrun_source_into_approval(self):
        rows, flagged = audit.analyse(ROOT)
        evidence = json.loads((ROOT / audit.EVIDENCE).read_text())
        pin = json.loads((ROOT / "docs/knowledge/engine/current-release.json").read_text())
        audit.validate_evidence(rows, evidence, pin)
        with self.assertRaises(ValueError):
            audit.validate_evidence(rows, {**evidence, "source_release": "v0.11.0"}, pin)
        bad = copy.deepcopy(evidence)
        bad["role_scopes"]["Druid_Guardian"]["apl_sha256"] = "0" * 64
        with self.assertRaises(ValueError):
            audit.validate_evidence(rows, bad, pin)
        result = audit.report(rows, flagged, evidence, [], pin)
        self.assertIn("Druid_Guardian", result)
        self.assertIn("Hunter_BeastMastery", result)
        self.assertIn("Warlock_Demonology", result)
        self.assertIn("Not individually established on " + pin["release_tag"], result)
        if pin["release_tag"] != evidence["source_release"]:
            self.assertIn("Historical " + evidence["source_release"] +
                          " Scoped native PASS only", result)
            self.assertIn("full all-role release compatibility: Not established", result)
            self.assertNotIn("full all-role release compatibility: Scoped native PASS", result)
        bad_pin = copy.deepcopy(pin)
        bad_pin["historical_evidence_pins"] = []
        if pin["release_tag"] != evidence["source_release"]:
            with self.assertRaises(ValueError):
                audit.validate_evidence(rows, evidence, bad_pin)
        forged = copy.deepcopy(evidence)
        forged["upstream_sha"] = "0" * 40
        with self.assertRaises(ValueError):
            audit.validate_evidence(rows, forged, pin)
        self.assertIn("Partial / Blocked", result)
        self.assertIn("not proven", result.lower())


if __name__ == "__main__":
    unittest.main()
