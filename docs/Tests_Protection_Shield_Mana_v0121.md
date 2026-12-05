# Protection Paladin — Shield Specialization Mana sensitivity (#28)
5 December 2026. Base 439a718394f2406367209ef505a8c8fb206bca7e; Hekili v0.12.1 a4ca044512d7aacfdebca85cef617b1127115962; WoWSims ab0f00e4fc83. Current v1.0 SHA256 8f1ba35a46634b615ce42d3983a6ace740da499bd96cb91b5470a850159a9690; only active Candidate v1.1 SHA256 4d6e30ad15f9c2a51b0722988f893ae7d1e3724035526348b5765c56b27a873d; shipped same released source. No APL change or approval.

#132 previously recorded 36 worlds 13/13, v1.1 30 shield applications,75 charge spends,11 depletions,19 expiries, lower final Mana all12 candidate worlds. Released paladin_world.lua L211–229 has no Shield Specialization talent (20150 rank2); character L328–335 gives no actual gear slot metadata. Its stock took hook L369–390 consumes Holy Shield charge but no Mana return, Holy Strike L153 is simple strike. Hekili Paladin.lua L315/L324 and L617–642 confirm rank2 and Shieldsworn shield-equipped landed Holy Strike 4% max Mana; no corresponding block reaction in released class. Pinned [WoWSims talents_protection.go L137–175](https://github.com/wowsims/forever/blob/ab0f00e4fc83/sim/paladin/talents_protection.go#L137-L175) states blocks restore 4% max Mana at rank2 (100% chance, 3s ICD), landed Shieldsworn Holy Strike same return independent of ICD. L307–347 shield trigger requires actual block capability. These are source-grounded model rules, not measured live gains. Rank1 stochastic case intentionally not claimed.

Hypothesis: determine whether earlier v1.1 Mana disadvantage persists in a source-backed rank2 shield build with missing return mechanics added only to test truth. Not a claim that #132 was wrong: that was a different build. Reuse #44 charge/depletion instrumentation unchanged except separate spec; 3 seeds x one/three attackers x full/quarter Mana x 3 profiles x stock-return-free/adapted =72 planned worlds. Both arms use identical explicit rank2 talent and synthetic offhand shield metadata (fixture item identity only, no invented game spell ID or real gear stats), assert shield and talent observations on driver and oracle. All prior OFF toggles and synthetic group/aggro unchanged. Adapter only observes actual source-generated BLOCK, with 3s interval and cap, and actual landed Holy Strike without ICD; no forced hit/RNG, no secret bypass, ordinary W.gain event. No generic aura or manual Mana injection into recommendations. Record gain counts/actual capped amounts, actual cast truth, charges, end/min sampled Mana, accepted follow-ons, raw refusals, true short, belief mismatch. Positive actual return required for candidate each case; zero raw/short for custom, Major OFF, same source charge conservation and initial Mana. Unmodelled partial blocks, real damage reduction/threat, baseline block rate, gear, complete Shieldsworn mitigation, live hidden Mana observation and low-level builds prevent performance conclusion. Adapter may expose missing resource-observation mechanism: retain raw outcomes and classify, never patch upstream or waive. If returns fail to change trade-off or observation is unreliable, retain v1.0 protected and v1.1 unselected; no forced v1.2. Even improved resource results do not prove real tank survival or TPS. Separate actual decision from CI. No new infrastructure; reuse existing workflow. Native tests NOT RUN at authoring.

## First executed outcome — FAIL (5 December 2026)

Exact head `008409bbfd8286a66432ccb20f5a32574c44b0eb`; [native 47530928258](https://github.com/tkbiccay/APLForever-Open/actions/runs/47530928258), job145707710229, historical 13/13, new **0/12**; [validator 47530928380](https://github.com/tkbiccay/APLForever-Open/actions/runs/47530928380) PASS. Only 36 of 72 planned worlds completed: 12 each shipped missing returns, shipped matched returns, Current missing returns. The first Current missing-return assertion L190 stopped each six-world comparison, so no Candidate or adapted Current result exists. Raw=true-short shipped missing returns165, Current missing returns301; all observed as cost refusals. Shipped with actual return adapter 0 raw/short, accepted postpull 264→404, 57 block returns,95 landed Holy Strike returns across12 worlds. All executed gear/rank/charge/outcome sentinels passed before the first fault-arm assertion. Initial experiment failed; no waiver or APL performance conclusion.

## Root-cause hypothesis and discriminating correction (pre-run)

The released rank2 + shield + Shieldsworn engine has a real landed Holy Strike Mana gain handler (Paladin.lua L617–642). The deliberately missing-return world with those same observed talents and gear omits the gain in truth, unlike the original #132 rank-zero build. This is an intentionally inconsistent world, not a valid production comparator. Initial strict zero-refusal assertion incorrectly treated this arm as an ordinary product validation and aborted all 12 cases. Likely cause of repeated cost refusals is resource expectation mismatch; verify matched-return arm, not assume. Preserve exact failed run and all fault-arm raw/refusal/short counts. Separate fault-injection interpretation explicitly; assert missing-return Current reproduces actual shortages, then require zero raw/short for ALL THREE mechanically matched profiles, plus progression/positive return, after all six worlds have emitted results. No threshold, profile, mechanic or production APL changes. Retain charge/outcome/major gates and log truth Mana/cost/observed band on shortages. Not a waiver: missing-return control remains a failed/inconsistent build diagnostic, excluded from product pass. The matched comparison was NOT RUN for Current/Candidate before this correction. If matched-return arms still fail, isolate observation rather than weaken strict gates. No more broad retries without discriminating evidence.

## Corrected executed outcome — PASS, retain existing v1.1 (5 December 2026)

Exact head `c3d860d8d0804ee997ec7f5a761356237a800691`; [native run 47533382587](https://github.com/tkbiccay/APLForever-Open/actions/runs/47533382587), job145715348873, historical 13/13 and new 12/12, all72 result rows; [validator 47533382589](https://github.com/tkbiccay/APLForever-Open/actions/runs/47533382589) PASS. Original failed head retained in commit history. Missing-return diagnostic raw=true-short shipped165/current301/candidate140; all three matched-return arms zero raw/true-short in all36 worlds. Actual observed lower/upper Mana band example missing-return shipped t44.6 Judgement: truth50.2, cost91, band109.99; refused. Source gain expectation versus missing truth supported by restoration; no upstream defect or live gain claim.

| Matched return profile (12 worlds each) | Accepted postpull | Holy Shield | Non-shield accepted | Holy Strike casts | Holy Shock casts | Consecration casts | Block return count / actual Mana | Landed Strike return count / actual Mana | Final Mana sum |
|---|---:|---:|---:|---:|---:|---:|---|---|---:|
| Shipped | 404 | 38 | 366 | 115 | 52 | 46 | 57 / 13680 | 95 / 22800 | 1808.1 |
| Current v1.0 | 335 | 0 | 335 | 127 | 56 | 39 | 0 / 0 | 104 / 24960 | 1930.9 |
| Candidate v1.1 | 423 | 66 | 357 | 126 | 55 | 41 | 92 / 22080 | 106 / 25440 | 2177.9 |

Candidate accepted more total actions in12/12 matched pairs vs Current; total includes routine Shield and is not damage/threat/survival. Non-Shield accepted357 vs335 vs366. End Mana better7/12 versus Current, worse5/12 (mixed, aggregate descriptive). Candidate66 applications,171 spends,31 early depletions,32 expiries; three applications not removed at horizon, not forced removal. Actual truth-up/Belief-down sampled counts383 candidate,236 shipped,0 current; no opposite mismatch; phase diagnostic only. No new claim of accurate live aura state. Source-derived actual returns improved the original resource trade-off in this synthetic build; v1.0 still protected, v1.1 still sole unselected Draft.

| Seed | Attackers | Initial Mana fraction | Current / Candidate / Shipped accepted | Current / Candidate / Shipped final Mana |
|---|---:|---:|---|---|
| 30417 | 1 | 1 | 35 / 40 / 41 | 130.5 / 153.8 / 234 |
| 30417 | 1 | .25 | 26 / 30 / 27 | 65.2 / 2.3 / 152.4 |
| 30417 | 3 | 1 | 29 / 44 / 42 | 375 / 99 / 69 |
| 30417 | 3 | .25 | 22 / 28 / 24 | 7.8 / 126.3 / 4.7 |
| 30437 | 1 | 1 | 35 / 38 / 41 | 130.5 / 307.1 / 320.5 |
| 30437 | 1 | .25 | 22 / 26 / 29 | 3.4 / 17.7 / 27.8 |
| 30437 | 3 | 1 | 32 / 43 / 43 | 70 / 184 / 149 |
| 30437 | 3 | .25 | 21 / 33 / 19 | 325.6 / 160.6 / 494.5 |
| 30461 | 1 | 1 | 34 / 40 / 39 | 179 / 452.2 / 44.8 |
| 30461 | 1 | .25 | 26 / 29 / 28 | 136.8 / 445.5 / 135.9 |
| 30461 | 3 | 1 | 32 / 43 / 42 | 405 / 184 / 69 |
| 30461 | 3 | .25 | 21 / 29 / 29 | 102.1 / 45.4 / 106.5 |

Correction to comparison: total accepted candidate versus shipped is higher in7/12, equal in2/12, lower in3/12 (use per-seed table; do not infer consistent shipped win). No preferred selection.

## Bounded baseline-block sensitivity (pre-run)

The initial matched model still biases block returns toward Holy Shield. Released entities.lua L35 defaults block=0, scenarios.lua L138–152 does not pass a player avoid table, behaviours.lua L444–452 uses victim avoid.block plus the stock taking hook, paladin_world.lua L369–373 adds0.3 only when Holy Shield is present. Thus Current's zero block and zero block Mana are a known synthetic default, NOT evidence that actual shield-equipped tanks without Holy Shield cannot block. Equipment metadata enables the engine's shield condition, not baseline world avoidance. The pinned WoWSims character.go L187–190 permits blocking with a shield. No calibrated player block chance available. One deliberately synthetic 0.05 baseline-block perturbation (not a claim of live exact 5%, not a fitted threshold), identical for all arms, plus stock aura increment. 3 independent seeds40111/40123/40127 × one/three attackers × full/quarter Mana × 3 matched return profiles =36 additional worlds. Keep original 72 worlds, all original matched/fault-control gates. Four holdout cases each require actual Current unshielded gain across seeds, strict raw/short zero in all arms, postpull progression, classify every block as shielded or unshielded, retain all trade-offs. Report non-shield accepted actions and Holy Strike rather than only total action count. If advantage does not persist, retain on mixed evidence; even positive results cannot establish tank advantage or justify automatic promotion. No new APL or thresholds. Stop this model sensitivity after holdout; next meaningful evidence is live/comparative play or a separately demonstrated castability defect. No tests yet executed for holdout.

## Independent baseline-block holdout — PASS, scope bounded (5 December 2026)

Exact executed head `b405b5a807fdcd948edce62b81cf0964825ed46b`; [native run 47548119797](https://github.com/tkbiccay/APLForever-Open/actions/runs/47548119797), job145761325649, historical13/13, resource suite16/16, all108 planned worlds (72 original +36 independent holdout); [validator 47548119826](https://github.com/tkbiccay/APLForever-Open/actions/runs/47548119826) PASS. 72 mechanically matched worlds had zero raw/true-short; separate 36 missing-return fault worlds deliberately retain raw/short findings, not product passes. Stock default base block0 and synthetic0.05 holdout are sensitivity inputs, not calibrated live character data. All four holdout lanes exercised actual unshielded Current gains across independent seeds; no forced block, fixed proc, or user toggle override.

| Holdout profile (12 worlds each) | Accepted postpull | Holy Shield | Non-Shield accepted | Holy Strike | Holy Shock | Consecration | Unshielded blocks / gains | All block gains | Final Mana sum |
|---|---:|---:|---:|---:|---:|---:|---|---:|---:|
| Shipped | 443 | 53 | 390 | 117 | 58 | 49 | 18 / 15 | 91 | 1313.2 |
| Current v1.0 | 341 | 0 | 341 | 123 | 53 | 44 | 42 / 35 | 35 | 3520.6 |
| Candidate v1.1 | 434 | 70 | 364 | 125 | 64 | 42 | 11 / 7 | 115 | 1945.2 |

| Seed | Attackers | Initial Mana fraction | Current / Candidate / Shipped accepted | Current / Candidate / Shipped non-Shield accepted | Current / Candidate / Shipped final Mana |
|---|---:|---:|---|---|---|
|40111|1|1|35 / 40 / 41|35 / 34 / 37|110.5 / 212.2 / 70|
|40123|1|1|35 / 42 / 41|35 / 35 / 36|130.5 / 29 / 154|
|40127|1|1|34 / 44 / 40|34 / 37 / 35|8.2 / 99 / 5.6|
|40111|1|.25|23 / 29 / 30|23 / 23 / 27|112.6 / 89.8 / 109.8|
|40123|1|.25|26 / 30 / 29|26 / 25 / 26|185.9 / 65 / 11.5|
|40127|1|.25|28 / 31 / 31|28 / 26 / 28|446.8 / 308.5 / 183.4|
|40111|3|1|34 / 43 / 44|34 / 36 / 38|114 / 184 / 204|
|40123|3|1|30 / 44 / 44|30 / 37 / 38|1970 / 339 / 44|
|40127|3|1|31 / 44 / 43|31 / 37 / 37|185 / 99 / 69|
|40111|3|.25|21 / 29 / 35|21 / 24 / 31|56.3 / 123 / 332.3|
|40123|3|.25|23 / 31 / 33|23 / 26 / 28|67.9 / 352.1 / 64.8|
|40127|3|.25|21 / 27 / 32|21 / 24 / 29|132.9 / 44.6 / 64.8|

v1.1 total accepted higher12/12 versus v1.0 (routine Shield counted), non-Shield higher7/12, equal2/12, lower3/12; final Mana better5/12, worse7/12. Versus shipped total higher4/12, equal2/12, lower6/12. Combined mechanically matched comparisons: v1.1 total857, Holy Shield136, non-Shield721; v1.0 676/0/676; shipped847/91/756. These are counts, not calibrated damage/mitigation/TPS. Non-Shield includes non-offensive actions. Actual block gain is not guaranteed live observation. Synthetic group/aggro is not evidence of real threat; one/three incoming attackers is not a verified client active_enemies count. v1.0 no routine Shield with Defensives OFF is historical intentional comparator, not a verdict on its ON performance. Rank0/1, full level 1–60, Defensives ON, Require Toggle, actual live damage/block/health, gear, enemy swing cadence and Shieldsworn mitigation remain untested here.

**Decision:** retain exact protected v1.0 and sole unselected v1.1 Draft. The former systematic end-Mana deficit depends on build/resource modelling, not proof of an inherently flawed Holy Shield priority. Holdout does not establish a consistent shipped advantage or justify v1.2, guard tuning or promotion. Stop repeating this model; next discrimination is safe live solo/elite/group tank checks with actual rank/gear, Defensives OFF/ON and native Require Toggle recorded, actual block/Mana observation if available, three accepted post-Shield actions and final low-Mana fallback, fair shipped and v1.0 comparison. No unsafe intentional death, no target dummy, no real-time resource claim where client hides data. If an observed refusal or repeated starvation occurs, capture /hek snap with exact import SHA, source/game build and setup; restore last actual working import if different from development rollback. No new APL, upstream edits or formal approval.

Cross-role applicability in [CROSS_APL_TRANSFER](knowledge/lessons/CROSS_APL_TRANSFER.md): exact Shield Specialization/Shield-equipped Shieldsworn mechanism specific to eligible Paladin builds, general resource-model consistency lesson applicable to other spending roles only after separate mechanics/observation proof. Do not transfer blanket block Mana or change other tank priority.
