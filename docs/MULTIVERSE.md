# APLForever Omniverse — Multiverse laboratory and Cosmos contract

Owner naming and design direction, 28 November 2026. **Multiverse** is our existing source-pinned headless research, simulation, counterfactual and regression laboratory; **Cosmos** is its versioned, reproducible world/scenario specification: fixed laws, initial conditions, explicitly varied parameters and observation model. APLForever remains the project; Hekili Forever remains the independent upstream engine. No new runtime dependency, AI model, game emulator or GPU requirement.

## Omniverse engineering ecosystem

**Omniverse** is our umbrella name for the integrated engineering workflow, not another simulation engine. APLForever is the project and its standalone APLs are the product. Our objective is Quadruple-A quality: highly optimised, accurate, responsive, adaptive, robust PvE rotations that perform well within real Forever mechanics and observable state. This is an engineering aspiration, not a new certification or a promise of theoretical maximum DPS.

| Ecosystem component | Existing implementation / responsibility |
| --- | --- |
| Research and knowledge | Source-pinned mechanics, multiple independent Forever guides, shipped reference and prior evidence; catalogue and transfer index |
| Cosmos | Reusable scenario specification: Laws, Constants, Variables, Constraints, Unknowns; exact released source, fixture and observation assumptions |
| Multiverse | Existing source-native test orchestration, controlled comparisons, counterfactuals, regression and evaluation |
| Universe / World | Independent instantiated combat environment with specified conditions |
| Agent | One full standalone APL policy (default, protected/working, candidate or in-memory hypothesis) |
| Episode | One executed test attempt in a world; count completed executions, not planned or simultaneous runs |
| Event timeline | Timestamped truth/observation/recommendation/action trace; actual cast is distinct from accepted request |
| Experimental timelines | Tracked Git branches and PRs, parallel where efficient; never abandon; main is the canonical development timeline |
| Evaluation and refinement | Safety/castability, progression, stability, efficiency and role-appropriate measured performance; causal isolation, risk-scoped repeated review, cross-role transfer with proof |
| Consolidation and live validation | Protected-main publication of justified work, exact rollbacks; real Azeroth testing and explicit owner approval separate |

The six-pass workflow remains authoritative; Omniverse connects rather than replaces it. No arbitrary pass, episode or branch quota. Use existing code, tests, data and records; do not rename every path, build a duplicate harness, add mandatory runtime settings, introduce a GPU dependency or divert APL development into architecture churn. A scope change or new external engine remains an owner decision.

## Inspiration and limits

Inspired by NVIDIA Omniverse and Cosmos simulation-first engineering concepts; not affiliated with NVIDIA and not using its models. We refine human-readable deterministic APLs using controlled source-native experiments and feedback, not neural-network training. Existing Hekili native fixtures are deliberately partial approximations of Azeroth. Never call this a full digital twin, calibrated damage simulator or replacement for gameplay. A combat world is one execution with a specific configuration; matched worlds are not necessarily simultaneous or independently sampled. Count actual completed executions, not merely planned configurations.

## Vocabulary

| Term | Meaning |
| --- | --- |
| Multiverse | Laboratory: existing native engine, fixtures, tests, counterfactuals, evidence and learning |
| Cosmos | Reusable, pinned world/scenario specification and declared variation axes |
| World | One instantiated scenario × policy × seed × observation/fixture arm |
| World laws | Source-pinned combat mechanics and restrictions; unmodelled laws explicitly unknown |
| World truth | Harness's internal simulated state/events; never automatically available to the APL |
| Perception | Released Hekili observations and Belief, including secret/unavailable values |
| Timeline | Canonical protected main; Git branches are development alternatives, not combat-world executions |
| Reality | Live Forever/Azeroth; player observations, snaps and gameplay validation |

## Azeroth's laws and variation

The real-world analogy (gravity, physics, time and environment) translates into combat-specific laws rather than invented literal gravity.

| Layer | Fixed or varied only deliberately | Evidence / fidelity |
| --- | --- | --- |
| Mechanics | spell ranks, talents, prerequisites, costs, GCD/casts, swing/queue, resource tick rules, aura/proc/charge lifecycle | verify released source and Forever mechanics; fixture effects may be approximate |
| World environment | level, target kit/health, boss flag, encounter length, enemy count, distance, facing, movement | vary only supported fixture knobs; no claim all these already modelled |
| Character | known spells, gear/weapon speeds, talents, starting resources, pet/form/stance | pin exact fixture and values; distinguish initial condition from injected state |
| Perception | source events, secret/plain observations, latency and stale/estimated state | model explicit known restrictions, never give APL world truth |
| Stochastic outcomes | seed, proc and hit/avoid outcomes, event ordering | matched seeds across policies; independently vary and report sample limits |
| Policy under test | shipped default, exact protected and last working, full candidate, test-only variants | identical matched Cosmos, change one hypothesis when isolating cause |
| Evaluation | actual casts vs requests, refusal reasons, fallback progression, uptime, waste, resource safety, survival/output where calibrated | safety first, no calibrated damage/mitigation claim without evidence |

## Cosmos contract for new substantive experiments

Record in the existing role report/spec (avoid a second duplicated registry or simulator):
- Unique Cosmos identifier and revision; source tag/SHA, repository/test revision, exact APL paths/hashes, full comparator identities, fixture and dependencies.
- Fixed mechanics and fixture assumptions, initial conditions, variable axes with explicit values and seeds, observation arm, any test-only adapter and reason; unknown/unmodelled state separately.
- Hypothesis, expected positive and negative outcomes, safety and complete final/repeated fallback acceptance criteria, rollback, planned world count and actual executed count.
- Keep matched environments equal across policies; use natural state when possible. Deliberate stress/counterfactuals clearly labelled, never convert them to a claim of live observability.
- Record actual results and evidence links, refused requests vs completed casts, noise and scope, cause/evidence grade, meaningful decision, remaining sim-to-live gap and next independent receiving-role test. Reuse earlier Cosmos and negative findings instead of rebuilding.
- Version a scenario only when laws/initial conditions/observations or acceptance materially change; new seeds alone are new runs. Keep test-only changes separate from production APLs. No numerical world target for its own sake, no automatic promotion.

## First named Cosmos: COSMOS-ROGUE-STEALTH-LOSS-v1

Retrospective specification of the existing [Assassination #147 initial experiment](https://github.com/tkbiccay/APLForever-Open/pull/147), exact head 3451985271803da68314ade611fb3f51b260648d; [native run 46178428883](https://github.com/tkbiccay/APLForever-Open/actions/runs/46178428883). 7/7 tests, 36 completed combat worlds, published Hekili Forever v0.12.1 a4ca044512d7aacfdebca85cef617b1127115962. The source fixture is tests/Forever/helpers/rogue_world.lua (Assassination), level 60, 100 Energy cap, 10/sec fixture regen, mob health 1,000,000,000, source-defined talents/known ranks/weapons. Major/Minor/Defensives/Interrupts/Movement OFF; full profiles shipped, exact v1.0 f817fe4ab906e82c3244a886457216822824c2598cd53cbf619610b4709ee4e0 and v1.1 380dbbd82db40e6f8a9dca67e7e6b89bbcde24becfc847cd39d59665ebf87ad9. Axes: 3 seeds (30417,30437,30461), starting Energy 100/25 (75/100s duration respectively), 3 policies, stock vs natural-loss plain-false UPDATE_STEALTH observation, total 36 matched executions. No arbitrary injected resource, positive aura or forced cast. First full native result: low-Energy protected stock 501 Garrote refusals per seed, 1503 total; plain loss observation zero across same three seeds; 148 actual post-pull offensive casts in observed arm. Guarded v1.1 avoids refusal but still stale in stock. Source-only cause established within this controlled model; actual client cause, secret loss, real Vanish/Ghostly behaviour and DPS not established. Secret boundary expansion belongs to a subsequent revision, not included in these 36. Full details and corrections remain in the originating PR and final role report. No change to selected APLs.

## Workflow

Research sources → define Cosmos → instantiate matched worlds in existing harness → compare → isolate root cause → refine → regression sweep → targeted live Azeroth verification → preserve result, update candidate only if justified. Live /hek snap observations guide improved Cosmos fidelity and the next discriminating tests; never use test-only truth to make a player-facing APL recommendation. Independent experiments may run concurrently; final PR reconciliation remains serial and exact-head CI required. All existing protections, standalone APLs and in-game approval gates remain intact.
