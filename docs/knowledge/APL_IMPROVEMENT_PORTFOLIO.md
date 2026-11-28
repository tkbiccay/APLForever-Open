# All-role APL improvement portfolio

28 November 2026. Owner objective: continue after 50/50 breadth milestone until each Supported role has measured improvement against exact Current/working and released shipped comparator, or a justified retain decision after testing worthwhile alternatives. Existing finite 1000-hourly-slot automation. No forced edits or approval from CI. Record changed behaviour and shortcomings; first icons are not casts; compiler and migration replay do not count. Initial triage, not exhaustive historical evidence audit.

| Role | Baseline revision / SHA prefix | Latest revision | Improvement review |
|---|---|---|---|
| Druid_Balance | v1.0 1cf83328f343 | v1.0 | Retain v1.0 after #33: 60 worlds, late Insect eliminated but one medium fight regressed; no consistent gain; revisit estimate confidence and AoE |
| Druid_Feral | v1.6 701838368217 (owner-selected engineering baseline; v1.0 historical Archive) | v1.6 Draft | v1.5 measured Barkskin merged #116; owner-requested v1.6 merged #122, icons10/10 + combat10/10 (40 worlds), 9–14 follow-ons, raw0; live gate pending #159 60 worlds retain four-CP Rip (73/61 landed, uptime813.8/664.4); #161 48 worlds retain paid Bite70 (one experimental Bite, Rip−10.2s). No v1.7, live pending. |
| Druid_Guardian | v1.0 f386e158a5e2 | v1.7 Draft | #140 stealth/defence; #153/#154 observation/provider fallback safe; #156 18/18,72 worlds earlier combat Maul rejected: queues3→11, strikes3→4, cancels0→7, core392→390, carry-in12 unchanged; retain v1.0/v1.7 #158 72 worlds confirmed seven early cancels due two core spends, not increased Maul cost; retain. |
| Hunter_BeastMastery | v1.4 718182dca05b (owner-reported working) | v1.5 Draft | #139 earliest-expiry ambiguity, mixed performance; #152 18/18,54 worlds L24/25 reserve bypass verified, L25 quarter Hawk28→30, offence71→71, end Mana mixed; raw0 both. Retain v1.4, v1.5 unselected #157 144 F1, #160 36 F3 all raw0 and zero pre-press short, mixed reserve performance; no promotion. |
| Hunter_Marksmanship | v1.0 43c78f4517f2 | v1.1 | Audit existing candidate measured benefit; improve or retain |
| Hunter_Survival | v1.0 e58fe21c311c | v1.1 | Audit existing candidate measured benefit; improve or retain |
| Mage_Arcane | v1.0 d89600259308 | v1.1 Draft | Measured explicit Fire Blast range guard: 1488→0 strict test-oracle refuses, 0→64 offensive, near parity; stored 13/13 and merged #119 |
| Mage_Fire | v1.0 500a40752f3f | v1.1 |  #162 18/18,72 current-release worlds: v1.0 and exact-cost both reproduce true Scorch short at t89 (134.1665/150, lo151.4465); v1.1 +20 raw0, actual offence485→480. Retain measured mitigation; root cause trace pending, no promotion |
| Mage_Frost | v1.0 f05a17a34b9d | v1.0 | Retain v1.0 after #34: 45 worlds, low-Mana Cone eliminated but costs/progression mixed; merged #118, seek independent improvement |
| Paladin_Protection | v1.0 8f1ba35a4663 | v1.1 | #132 merged 36 worlds; 75 actual charge spends, 11 depletions, 19 expiries; candidate lower final Mana; retain v1.0 |
| Paladin_Retribution | v1.0 dcbfa7e6c9ba (protected, confirmed not importable) | v1.3 Draft | #138 exact compiler failure, v1.2/v1.3 clean combat 54 worlds; no current valid cast comparison. Urgent compatibility path: keep v1.0 hash, assess existing v1.2 vs shipped and full v1.3, never silently promote |
| Priest_Shadow | v1.0 66ee308453ae | v1.0 | #121 merged 19/19 native, 54 worlds, all matched outcomes identical; effective toggle auto-enable verified; retain Current |
| Rogue_Assassination | v1.0 f817fe4ab906 | v1.1 | #147 10/10,45 worlds: plain loss observation 1503 Garrote refusals→0; secret-only loss 1500 refusals across3, v1.1 raw0 despite stale belief; verified fixture cause, mitigation retained, live gap; no promotion; #150 scratch model restores6/6 protected stalled worlds, source-only; retain shipped-release mitigation |
| Rogue_Combat | v1.0 ff69f6d4baa3 | v1.1 | #149 10/10,63 worlds: v1.1 raw0; stale boss suppresses BF/AR (0/0→3/3 with plain loss); secret remains stale. Independent causal evidence; no DPS proof, no promotion; next Shank source-model correction test; #155 independent scratch model restores12/12 affected protected worlds, all9 guarded boss BF/AR positive; retain shipped-release mitigation |
| Rogue_Subtlety | v1.0 3d5fa90ecfd4 | v1.1 | #151 7/7,36 worlds: stock1728/secret1725 refused→plain0; v1.1 all12 raw0, natural Ghostly Garrote full3/stock5/plain7/secret5. #150 model fix not yet independently transferred; retain immutable versions; #155 scratch restores6/6 affected protected worlds, legitimate Ghostly Garrote retained in all arms; retain shipped-release mitigation |
| Shaman_Elemental | v1.0 fd19fe1d83d9 | v1.0 | #123 measured 36 worlds: free low-Mana CL 1→21, all costs unchanged, three pairs fewer completions; retain, merged #123 (28/28 CI, 13/13 native) |
| Shaman_Enhancement | v1.0 76c3ed75a4b0 | v1.1 | #134 merged 36 worlds: charge adapter, 18 matched offence/end-Mana pairs identical; retain both, no measured rotation gain |
| Warlock_Affliction | v1.0 65c664533b69 | v1.1 Draft | #125 partial Wrack mixed; #137 actual proc spend22 across custom, quarter Mana zero; retain v1.0, no unaffordable Bolt or Tap |
| Warlock_Demonology | v1.0 067ae757344a (DEMO-006) | v1.0 | #130 merged Brand observability experiment, 16/16,24 worlds; retain exact reported working rollback; no speculative refresh |
| Warlock_Destruction | v1.0 560235675b98 | v1.0 | #128 merged rank-aware Conflagrate,35 native tests/54 worlds; mixed, retain |
| Warrior_Arms | v1.0 3bb923e9b071 | v1.2 | Measured v1.2 health safety, 17/17 native, merged #115; boss HP cost/live unproved |
| Warrior_Fury | v1.0 bff9e4ecfac2 | v1.3 | #143 measured v0.12.1 13/13,72 worlds: v1.0 Movement OFF flaw persists; v1.3 and +1/+2 alternatives raw0, mixed counts; retain v1.3 engineering option and immutable v1.0; no v1.4, live proof pending |
| Warrior_Protection | v1.0 e97acd14bdeb | v1.1 | #136 merged 20/20,108 worlds; controlled charge lifecycle, stock zero block negative, no raw refusals; retain v1.0, no mitigation or throughput proof |

Exact hashes and paths in [catalogue](../../catalogue/roles.json). 23 Supported; five healers blocked pending verified group-triage. Use the current catalogue rather than historical candidate counts; 24 Candidate files across supported roles at the 45/50 checkpoint. A candidate's existence is not an improvement. Rotate by risk; preserve DEMO rollback, keep co-P0 Guardian/BM and P1 Feral. No 23/23 improvement count inferred from candidate existence. Reconcile historical proof as part of substantive changes.


**28 November owner decision:** Feral v1.6 is the explicit engineering comparison baseline for subsequent development; v1.5 SHA 79385bc5f160890b546559f062c5d76c60275112c592ed20d0ab02d429b8a7d7 is an archived historical comparator. v1.6 is protected Current; the historical v1.0 preferred test pointer remains unchanged in identity, not a new gameplay recommendation. No new revision, working status or approval. All 59 existing APL blobs preserved in the prepared migration. [Cross-spec applicability](lessons/CROSS_APL_TRANSFER.md) required for material findings.


**45/50 checkpoint:** #46 and #47 measured but pending final publication; do not count as role improvements. All 61 APL hashes remain protected, no gameplay status change.


## Post-breadth execution gate (49/50 checkpoint)
- Close #50 only after exact-head and postmerge evidence. No artificial improvement counter; classify each role independently: measured candidate improvement, justified retain, compatibility-blocked, or awaiting stronger evidence. Distinguish static/import, controlled native, real combat and live. No automatic promotion.
- Priority exception: Ret exact protected v1.0 has a current-release compiler failure (PR #138); preserve bytes, test already-importable v1.2/v1.3 as engineering alternatives with source-native comparisons and document usable Draft explicitly. No replacement of protected selection without owner/live gate.
- Joint P0 BM and Guardian: do not repeat Hawk reserve/earliest expiry or isolated Barkskin; retain v1.4/v1.0. Next examine live feedback or independently test actual cast timing/queue with valid source support; Feral P1 follows. Under-served roles remain approximately 3/4 of evidence work until all latest-release combat/fallback coverage is meaningful.
- For each of 23 supported roles, compare exact protected/current (or explicit invalid-input failure), shipped and latest full candidate; reuse previous proof, classify missing latest-release evidence, measure meaningful gain or retain; no manufactured edits. Five healer roles remain blocked on verified group triage. All 61 bytes protected. [ROLE_COVERAGE](ROLE_COVERAGE.md) guides evidence gaps.


**50/50 closure:** #140 final 25/25 CI, merged 28f849bc0a932916c4116be933ecc63088d58dba, postmerge integrity verified. Independent exact compatibility audit #141 measured 38/39 clean, 1 known Ret v1.0 blocked, no unexpected errors; 39 distinct protected/latest profiles, 61 hashes. Feral nested health guard flagged conservatively, Arms v1.0 known unguarded Bloodrage. No automatic APL selection. Next under-served role Fury v1.3 independent current-release cast/rage/Movement-OFF comparison versus exact v1.0 and shipped, reuse v0.11 evidence rather than claim it transfers.
