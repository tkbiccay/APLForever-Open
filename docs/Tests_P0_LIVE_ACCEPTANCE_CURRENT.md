# Weekly live testing — Saturday 26 December 2026 (release-change Current retests)

Target v1.3.0 `e53b077a6a4b5f095c00c16618ab9b115d7f947f`; use after PR232 passes and merges, defer on installed release mismatch. Source-native protected checks BM200/200, Guardian16/16, Feral10/10; no live proof. Latest Drafts NOT RUN on this release. Old 12 Dec plan retained below and in state history; no session inferred.

**Maximum 30 minutes**: three independent 10-minute Current retests. Verify exact Raw file SHA-256, installed addon/build, actual level/talents/gear/toggles/Require Toggle and import warnings; preserve prior playable profile. Safe natural pulls only, no forced low health/pet death/dummies. Use checked weekly bundle and structured records in [state.json](knowledge/state.json); missing context/ability => Unclear/defer.

## 1. Guardian v1.8 — release-change Current retest

Import: [roles/Druid/Current/APL_Druid_Guardian_v1.8_ReportedWorking.txt](../roles/Druid/Current/APL_Druid_Guardian_v1.8_ReportedWorking.txt)
SHA-256: `c318d2cdc2e63efd505735ed6cdc22b6fbdc88e6637c55a29c7f87248ee407ad`

Settings: Bear Form if trained; normal recorded Major/Minor/Defensives/AoE/Require Toggle. Keep needed protection ON.

Context: Safe solo mobs; natural grouped pack only if safe and trained. No forced low Rage, aggro or health.

- 2 min: verify exact v1.8 file, installed v1.3.0, Bear and settings.
- 4 min: ordinary safe Bear pulls; observe spenders and actual paid Maul.
- 4 min: naturally eligible Roar/Swipe and follow-ons; otherwise defer.

Watch:
- Legal form and spenders; no repeatedly unusable icon.
- Roar with real eligibility and reserve; actual debuff and legal follow-ons.
- Intentional Rage pooling is not failure; no inferred TPS/mitigation.

Snapshot: /hek snap at stuck spender, repeat Roar/form or representative legal progression.

Comparison: Current retest after release; compare earlier same-file observations or comparable shipped if safe. No new interrupt/emergency implementation.

## 2. BM v1.4 — release-change Current retest

Import: [roles/Hunter/Current/APL_Hunter_BeastMastery_v1.4_ReportedWorking.txt](../roles/Hunter/Current/APL_Hunter_BeastMastery_v1.4_ReportedWorking.txt)
SHA-256: `718182dca05bbb926652a8b824127a212651bcbdf930d820c5afd726b613aae5`

Settings: Healthy permanent pet; usual settings, Major OFF for safe range check, learned Hawk if available. No v1.7 optional setting check.

Context: Safe solo ranged pulls >=12yd; 6–8yd then <=5yd only if safe. Never manufacture pet death or low Mana.

- 2 min: verify exact v1.4 file, v1.3.0, pet, talents/settings.
- 4 min: ordinary ranged progression and naturally low Mana; actual casts/Hawk where learned.
- 4 min: safe range transition and follow-ons; record distances/pet, defer unlearned.

Watch:
- Legal ranged attacks; no repeated uncastable/short-Mana icon.
- At 6–8yd affordable trained in-range Hawk below cap when eligible; justified wait if none.
- Natural pet recovery only if applicable; no early Hawk replacement where observable. No damage inference.

Snapshot: /hek snap during repeated range/short-Mana/pet failure or representative transition; record actual actions.

Comparison: Current retest; prior exact v1.4 or matched safe shipped. v1.7 off-switch testing deferred.

## 3. Feral v1.8 — release-change Current retest

Import: [roles/Druid/Current/APL_Druid_Feral_v1.8_ReportedWorking.txt](../roles/Druid/Current/APL_Druid_Feral_v1.8_ReportedWorking.txt)
SHA-256: `1b2bbc4ac66458d3ff6b5667dab02d25c2177c49e89c285862521f44876429db`

Settings: Cat Form if trained, ordinary levelling talents; Defensives ON, normal Major/Minor/AoE and Require Toggle settings; bleed_immune OFF.

Context: Actual level; safe same-level solo mobs in Cat, natural Prowl if trained. No forced low HP or hard-to-reach rear position.

- 2 min: verify exact import and Cat/Prowl availability.
- 4 min: ordinary stealth/open-world pulls; confirm opener and legal builders/follow-ons.
- 4 min: longer safe target if available; observe Rip at >=4 CP and Bite conditions only when actually met.

Watch:
- Learned/in-range opener, no stuck rear-only action or repeated form change.
- Legal builders and finishers; energy pooling is not failure.
- Safe Barkskin when trained and eligible; defer low-health or group branch if not naturally observed.

Snapshot: /hek snap when opener, energy, CP or finisher is repeatedly unusable; otherwise capture representative pull and actual actions.

Comparison: Current retest; v1.9 Draft exists but exact v1.3.0 latest-Draft native compatibility NOT RUN. No TTD hypothesis implemented.

Record Pass/Fail/Unclear with actual setup/actions, tested/untested, comparison and /hek snap. No promotion. Full AAAA gates unchanged.

---

## Historical 12 December plan (retained verbatim)

# Weekly live testing — Saturday 12 December 2026

Release v1.0.0 `0f2919b093bbc0ce505cdaaf43ee620ecb92ff1d`; WoWSims `a4bb3482dff9ebdab523139459092800934b7d00`. Step5 owner directive. Guardian v1.9 native-tested charge-only Draft; Feral optional Current retest. BM v1.7 replaces the unplayed v1.6 slot; v1.6 is an exact archived comparator. BM final CI passed and merged #219. Paladin Protection v1.1 (20 Nov 20:04:49 UTC public path introduction) oldest remaining current-release measured latest Draft. Ret v1.2 earlier historical 14 Nov but v1.0.0 unmeasured and R1 owner gate; Fury v1.2 18 Nov not latest exact-release audited, distinct v1.3 exists; don't create or promote replacements. Oldest criterion on eligible latest Draft by public path history, not fabricated author dates. Multiple pre-existing alternatives retained, no path changes.

**Maximum 40 minutes play**, four independent <=10-minute scripts. Common setup: download exact Raw files or build the checked weekly ZIP with `python scripts/build_testing_bundle.py --weekly --output testing-weekly.zip`. Keep existing playable profile and import each under a separate name. PowerShell `Get-FileHash -Algorithm SHA256`; verify actual game build, addon, level/talents/gear, toggles/AoE/Require Toggle, warnings. If mismatch or missing ability, defer/Unclear. Never force low health, pet death, unsafe tanking or dummies. The native compatibility audit is not gameplay approval. No required tick box. Prior profile restored if issue; protected file not necessarily proven working.

## 1. Guardian v1.9 — Bear interrupt and ordinary rotation

Import: [roles/Druid/Candidates/APL_Druid_Guardian_v1.9_Draft.txt](../roles/Druid/Candidates/APL_Druid_Guardian_v1.9_Draft.txt)
SHA-256: `680d11e32f464392e0904810a9c36a41c8099985e1dde7596fac276f4832495b`
Comparator: [roles/Druid/Current/APL_Druid_Guardian_v1.8_ReportedWorking.txt](../roles/Druid/Current/APL_Druid_Guardian_v1.8_ReportedWorking.txt), `c318d2cdc2e63efd505735ed6cdc22b6fbdc88e6637c55a29c7f87248ee407ad`.

Settings: Bear Form trained; native Interrupts ON, Defensives ON, normal AoE and usual Major/Minor/Require Toggle. Feral Charge if learned; no required extra setting.

Where: Actual level; safe solo mobs and naturally eligible caster, group only if safe. No forced threat, low health or unsafe pull.

- 2 min: save v1.8, import v1.9 separately and confirm SHA/settings.
- 4 min: compare ordinary safe Bear pulls, Rage spend/paid Maul and Roar continuation if naturally eligible.
- 4 min: if a safe interruptible caster and legal 8–25 yd range arise, observe charge recommendation, actual interrupt and next actions; test Interrupts OFF only if safe; otherwise Unclear.

Watch:
- No repeated unusable spender or form loop; actual next-swing Maul, not just queued icon.
- Early Roar only with observed eligibility and reserve; actual debuff and legal continuation.
- Charge only when learned, interruptible cast, valid range and enough Rage; no repeat without eligibility.
- Emergency arm excluded; no deliberate low-health tests. Keep needed protection ON.

Snapshot: /hek snap at missing eligible charge, refused/stuck spender, unexpected repeat or representative successful pull.

Comparison: Exact protected v1.8; optional comparable shipped pull only if safe. No superiority claim.

Result (one update to this role's `weekly_live.slots[].result`): Pass / Fail / Unclear; date, setup, notes, actual actions, comparison, tested/untested, snap text. Do not infer pass from recommendation only.

## 2. BM v1.7 — range guard and optional off-switches

Import: [roles/Hunter/Candidates/APL_Hunter_BeastMastery_v1.7_Draft.txt](../roles/Hunter/Candidates/APL_Hunter_BeastMastery_v1.7_Draft.txt)
SHA-256: `29c74d9ec039bd49b83aaa6ea9a63532c33f0a2fde7e4c916d876a29e3478c40`
Comparator: [roles/Hunter/Current/APL_Hunter_BeastMastery_v1.4_ReportedWorking.txt](../roles/Hunter/Current/APL_Hunter_BeastMastery_v1.4_ReportedWorking.txt), `718182dca05bbb926652a8b824127a212651bcbdf930d820c5afd726b613aae5`.

Settings: Healthy permanent pet, trained Wing Clip and Summon Hawk where available; Major OFF for safe range test, Defensives normal, usual AoE/Require Toggle. Hawk/Aimed/Arcane default ON; no manual activation needed.

Where: Actual level; safe solo mobs, >=12 yards then 6–8 and <=5 yards if safe, no deliberately dead pet; skip any unlearned branch.

- 2 min: save v1.4 profile, import v1.7 separately, verify SHA/pack.
- 4 min: compare v1.4 and v1.7 on matched safe ranged pulls and the 6–8-yard transition.
- 4 min: at range, disable each learned optional shot, observe remaining actions/Auto Shot and restore settings. Record unexercised abilities Unclear.

Watch:
- At >=12yd continue real ranged attacks; do not enter melee when learned Wing Clip reports out of range.
- At 6–8yd legal affordable Hawk when learned, in range and below cap; justified no action if no eligible spell. No repeated refused melee.
- At <=5yd retain learned melee progression if safe; no unwanted pet-recovery repeat.
- Disabled Hawk/Aimed/Arcane must stop appearing; remaining legal shots and Auto Shot continue. Pooling/auto-only windows can be legitimate.

Snapshot: Capture /hek snap while contradictory range/stuck melee icon is visible, or one representative range transition; record actual casts, pet state and distance.

Comparison: Compare exact v1.4 if safe, shipped only if time allows; untested partial API-loss condition is Unclear, not a manufactured fault.

Result (one update to this role's `weekly_live.slots[].result`): Pass / Fail / Unclear; date, setup, notes, actual actions, comparison, tested/untested, snap text. Do not infer pass from recommendation only.

## 3. Feral v1.8 — Current retest (no active Draft)

Import: [roles/Druid/Current/APL_Druid_Feral_v1.8_ReportedWorking.txt](../roles/Druid/Current/APL_Druid_Feral_v1.8_ReportedWorking.txt)
SHA-256: `1b2bbc4ac66458d3ff6b5667dab02d25c2177c49e89c285862521f44876429db`
Comparator: [roles/Druid/Current/APL_Druid_Feral_v1.8_ReportedWorking.txt](../roles/Druid/Current/APL_Druid_Feral_v1.8_ReportedWorking.txt), `1b2bbc4ac66458d3ff6b5667dab02d25c2177c49e89c285862521f44876429db`.

Settings: Cat Form if trained, ordinary levelling talents; Defensives ON, normal Major/Minor/AoE and Require Toggle settings; bleed_immune OFF.

Where: Actual level; safe same-level solo mobs in Cat, natural Prowl if trained. No forced low HP or hard-to-reach rear position.

- 2 min: verify exact import and Cat/Prowl availability.
- 4 min: ordinary stealth/open-world pulls; confirm opener and legal builders/follow-ons.
- 4 min: longer safe target if available; observe Rip at >=4 CP and Bite conditions only when actually met.

Watch:
- Learned/in-range opener, no stuck rear-only action or repeated form change.
- Legal builders and finishers; energy pooling is not failure.
- Safe Barkskin when trained and eligible; defer low-health or group branch if not naturally observed.

Snapshot: /hek snap when opener, energy, CP or finisher is repeatedly unusable; otherwise capture representative pull and actual actions.

Comparison: Current retest; no new Candidate, no short-target TTD hypothesis presented as implemented.

Result (one update to this role's `weekly_live.slots[].result`): Pass / Fail / Unclear; date, setup, notes, actual actions, comparison, tested/untested, snap text. Do not infer pass from recommendation only.

## 4. Protection Paladin v1.1 — Holy Shield upkeep Draft

Import: [roles/Paladin/Candidates/APL_Paladin_Protection_v1.1_Draft.txt](../roles/Paladin/Candidates/APL_Paladin_Protection_v1.1_Draft.txt)
SHA-256: `4d6e30ad15f9c2a51b0722988f893ae7d1e3724035526348b5765c56b27a873d`
Comparator: [roles/Paladin/Current/APL_Paladin_Protection_Tank_v1.0_Draft.txt](../roles/Paladin/Current/APL_Paladin_Protection_Tank_v1.0_Draft.txt), `8f1ba35a46634b615ce42d3983a6ace740da499bd96cb91b5470a850159a9690`.

Settings: Trained Holy Shield, shield equipped; usual seals, talents, native toggles and Require Toggle. Only on safe ordinary mobs, optionally compare Defensives OFF; keep needed protection ON for difficult fights.

Where: Actual level with Holy Shield learned; safe solo long pull (>=10s) or naturally grouped/2+ mobs if safe. Do not force a dangerous encounter.

- 2 min: save prior playable profile, import Draft and verify shield/talents/settings.
- 4 min: matched safe pulls with prior profile or exact Current if safe; observe Holy Shield eligibility and actual aura.
- 4 min: repeat on Draft with normal toggles; safe optional Defensives OFF comparison only if needed; record follow-ons and Mana.

Watch:
- Routine Holy Shield on eligible threat/aggro, missing aura, affordable cost and group/2+/boss/10s guard; no duplicate while active.
- Legal Holy Strike/Judgement/filler progression and no repeated unaffordable Holy Shield.
- If Shield Specialisation rank2 and actual blocks observed, record Mana trend without asserting damage, TPS or survival gain.

Snapshot: /hek snap when Holy Shield is eligible but missing, repeats while active, or obstructs affordable follow-ons; capture actual block/aura if visible.

Comparison: Exact Current v1.0 is development reference, not proven rollback. Prior playable profile/shipped safer if uncertain; compare only matched safe pulls.

Result (one update to this role's `weekly_live.slots[].result`): Pass / Fail / Unclear; date, setup, notes, actual actions, comparison, tested/untested, snap text. Do not infer pass from recommendation only.

## Record and next week

Owner may submit one slot.result object at a time with exact role/path/hash/session. Pass flags Draft for owner designation review only (not Approved); Fail parks failed Draft with snap and exact repro next task, retain all bytes; Unclear/deferred remains waiting; Current retests never imply new selection. Missing setup/evidence => Unclear. Maintain separate independent session records if repeated; no overwrite/delete historical evidence.

Before each Saturday UK, review actual owner results and current pin/catalogue on demand; choose Guardian/BM then Feral if Draft exists, else optional Current retest; oldest eligible untested other-role Draft (verify exact history and native compatibility). Max4, each <=10min; never create a Draft just for testing; one waiting per role except defect. Archive previous weekly record in state history without removing evidence. If actual toon/level/ability unavailable, defer. No new schedule.

All prior acceptance criteria remain: two independent applicable sessions and fair shipped AND working comparison for future full validation/approval; only owner designates. A 10-minute screen is not approval; defer untested contexts. See [state.json](knowledge/state.json) for structured fill-in records and [validation policy](VALIDATION_POLICY.md).

---

## Historical detailed checklist (5 December, v0.12.1; retained verbatim)

# P0 live acceptance — Guardian v1.8 / Beast Mastery v1.4

5 December 2026 | protected main dc1c798b9c3e708a83b722fa5d2c7201beeb574f | released Hekili Forever v0.12.1, a4ca044512d7aacfdebca85cef617b1127115962. Independent review: clarify operational live evidence without weakening [validation policy](VALIDATION_POLICY.md). This is the active P0 checklist; [v0.11 guide](Tests_P0_LIVE_ACCEPTANCE_V011.md) is historical. Max three role test packs per Saturday; equal P0s first, optional Feral as third only if time. About 60–90 minutes per session, not an obligation to manufacture every encounter.

## Setup (10 minutes)
| Role/import name | Exact Current file | SHA-256 |
| --- | --- | --- |
| Druid_Guardian | [v1.8](../roles/Druid/Current/APL_Druid_Guardian_v1.8_ReportedWorking.txt) | `c318d2cdc2e63efd505735ed6cdc22b6fbdc88e6637c55a29c7f87248ee407ad` |
| Hunter_BeastMastery | [v1.4](../roles/Hunter/Current/APL_Hunter_BeastMastery_v1.4_ReportedWorking.txt) | `718182dca05bbb926652a8b824127a212651bcbdf930d820c5afd726b613aae5` |

Record actual game build, installed addon version, exact downloaded source SHA-256 (download the GitHub Raw file; do not copy-paste or re-save before hashing; PowerShell Get-FileHash -Algorithm SHA256), named imported pack, level, talents, trained spells, gear, effective toggles, AoE mode/threshold and any ability Require Toggle. Preserve the existing profile. Verify import warnings; snapshot/export selected pack if there is uncertainty about what was imported; do not claim the live client computes a byte-identical SHA. State what level band and content actually tested, not a broader one. Safe natural mobs only; no target dummies, forced near-death, forced bad gear or deliberate pet death. Actual cast and next three real actions (or justified wait), not merely three repeated icons.

## Pack 1 — Guardian (25–35 minutes)
- Three safe solo Bear pulls, including natural low Rage: correct form, legal spenders, no repeated unaffordable icon or Maul starvation; intentional pooling allowed.
- Naturally grouped pack of 3+ if safe and trained Roar/Swipe: record actual aggro, observed/selected enemy count and Rage reserve. For early Roar, group, target within5, debuff absent, >=3 active enemies and both Roar+Swipe affordable plus reserve. Verify first actual debuff and no inappropriate repeats. At defaults (threshold2) test actual observed eligibility; if early condition isn't met, not evidence of failure or early-Roar benefit. Explicit manual AoE3 comparison only if intentionally selected; do not force a setting to make normal rotation work. If early Roar is not observed, explicitly record "v1.8 early-Roar path unverified live"; do not claim it validated. A 5-man tank run is required before claiming dungeon tank coverage.
- Barkskin trained: ON safe eligible encounter, actual cast/buff and follow-ons, no repeated GCD refusal. OFF check only where safe; no unwanted Barkskin. Don't disable needed protection on dangerous pulls.
- /hek snap while a problematic icon is visible; if early Roar eligibility cannot be determined, capture a useful snapshot instead of inferring aggro or count. Record accepted actions, contextual threat and survival; no inferred numerical mitigation/TPS.

## Pack 2 — BM (25–35 minutes)
- Three safe ranged pulls >=12yd; eligible learned shots/Sting progress, no stuck icon; Bestial Wrath only when eligible with Major ON and permanent pet out. OFF check on safe pulls.
- Naturally absent healthy pet (or safe out-of-combat dismissal of a healthy pet if desired): Call Pet, actual permanent-pet arrival, then follow-on rotation. Revive only if naturally needed; defer otherwise and record "Revive Pet unverified live". Lone Wolf only if actually talented; no Call/Revive then. If not tested, record "v1.4 Lone Wolf/Revive guard unverified live". Hawk is not a permanent pet.
- Transition from ranged to 6–8yd and <=5yd safely, observing actual range. Expected v1.4 at 6–8yd: Hawk when learned, in range, affordable and below two active Hawks; otherwise no combat icon when no other action is eligible. Record this known range limitation, not a failure or proof of good uptime. FAIL for repeated refused/unaffordable icons or a recommended action that cannot be used; investigate a missing genuinely eligible Hawk. Melee abilities only when learned/usable. Natural low Mana: no repeated unaffordable Hawk or shots. Verify actual Hawk spawn, avoid premature replacement where observable.
- /hek snap at range/pet/resource failure while visible; if no issue, note actual progression and setup. No player damage inference from native action counts.

## Second independent session and decision
Repeat applicable mandatory cases with same exact profile/release and a different day or natural encounter; prioritise core solo/group/ranged progression and real pet recovery. Record deferred/Not Applicable conditions explicitly. For scoped In-Game Validated of these already-protected Current files, require (1) applicable mandatory cases passed in two independent sessions, with actual source file and client setup, no unexplained refused/stuck/unsafe recommendations and known regressions addressed within the tested scope; (2) the existing exact-revision native shipped comparisons cited below, limited to their actual modelled coverage; (3) an explicit list of tested and untested contexts, including each deferred distinguishing revision path above. Live shipped A/B and practical-advantage measurements are optional for this bounded Current validation; do not require risking a worse profile or repeating a comparison to itself. This does not establish live superiority or satisfy a future Candidate's adoption or AAAA Approved comparison gate. If observation prevents evidence, exclude that path from the validated scope; not a fabricated pass. Full Approved retains the existing policy, all applicable intended-role coverage, no unresolved critical regressions, fair comparisons and explicit owner acceptance. No scoped AAAA approval or status-schema change authorised here. Failed case: open issue, capture snap, protect Current, restore known working if required, fix only in a separate Candidate. Reported Working remains until evidence warrants a transition; no CI approval.

## Reused evidence (no new headless run required solely for this checklist)
- Guardian exact v1.8 [16/16](https://github.com/tkbiccay/APLForever-Open/actions/runs/46288498390); manual AoE3 scoped early Roar, no actual mitigation/TPS or live proof.
- BM exact v1.4 v0.12.1 [#114 final 27/27 aggregate, BM14/14](https://github.com/tkbiccay/APLForever-Open/actions/runs/46119049582), [full report](Tests_P0_Combat_Compatibility_v0121.md). Initial run 46037228218 was aggregate RED for separate Guardian issue, not final passing workflow. BM's three jobs passed and final rerun retained PASS. Actual main-pet arrival and damage unverified.
- Role-purity source review: Guardian Bear tank routine with source-supported solo Cat stealth opener and pre-Bear levelling fallback (no unsupported role switch); BM DPS with source-supported in-range melee weave (not a tank switch). Record exact review in revision metadata after serial reconciliation of active catalogue changes. Do not copy synthetic setup into live fields.
