# Measurement decision — Beast Mastery (owner review only)

6 December 2026 | Hekili Forever v1.0.0 `0f2919b093bbc0ce505cdaaf43ee620ecb92ff1d` | WoWSims `a4bb3482dff9ebdab523139459092800934b7d00`. Step 6 proposes measurement, not new implementation. Goal: player-facing improvement, not a test/world count. Do not change the upstream engines, protected APLs, selections or schedule.

## Define better

Compare exact protected/last-working BM v1.4 `718182dca05bbb926652a8b824127a212651bcbdf930d820c5afd726b613aae5`, unselected range-guard v1.6 `d4947a366840f8ab9b4157438e0cf1e0606879606eed40af0fd12885c88de003` and the pinned shipped BM Turret pack. Actual game build, character level/talents/gear and client latency must be recorded, not inferred. Primary outcomes, in this order:

1. **Castability (hard gate):** fewer repeated unusable/offensive recommendations or actual refused attempts in a naturally observed range transition; zero new reproducible illegal recommendations or refusals on legal baseline branches. Record recommendation, attempted press and accepted cast separately; no forced API loss, deliberately invalid presses or unsafe pet/health states.
2. **Recovery/responsiveness:** time from return to a valid ranged opportunity to the next accepted offensive cast, plus next three legal actions. Compare paired medians and worst observed cases; distinguish legitimate GCD, cooldown, resource pooling and no eligible action from avoidable delay.
3. **Real pull efficiency:** actual elapsed time to kill comparable safe solo targets when the same setup and target permit, with starting/ending Mana, health and pet state as context. Do not count simulated Hawk/Arcane hit values as DPS. Never trade safety for speed; unmatched or incomplete pulls are Not Comparable.

## Options

| Route | Fidelity | Effort | Limit |
| --- | --- | --- | --- |
| Released Hekili native F1/F3 metrics (existing regression) | Good for observable eligibility, cast order, refusal, modeled resource progression | Low | Synthetic world lacks independent Hawk lifecycle/damage; no live DPS, latency or recovery proof. Reuse #208 evidence; don't repeat HHA. |
| Released WoWSims equivalent shipped vs ours | Potentially useful damage outcome if exact Forever mechanics, policy/action execution and settings equivalence can be demonstrated | Medium/high | Equivalence not demonstrated for our APL/sequence; no engine patches or new simulator. Treat outcomes Not Comparable until proven, especially movement/range/levelling. |
| Structured Saturday live comparison | Highest fidelity for actual observed range transition and kill time in tested scope | Low tooling, bounded player time | Manual timing/snap evidence, natural variation and unobserved branches; no blanket DPS/level claims. |
| Existing read-only logs/snapshots if available | Useful corroboration of cast/order and eligibility | Low | Snapshot alone is not a timed outcome or accepted cast; no new recording framework or assumption of combat-log access. |

#208 final `724586f` all three workflows successful, 9/9 native tests and 36 worlds. HHA insertion reduced short-full offensive events 28→26, long-empty 39→39, long-full 84→85 with mixed Mana and more Hawks/fewer Arcane casts. Retain v1.4 and v1.6; this is not evidence to reopen HHA. Guardian #206 similarly retained v1.8 after additional cancellation was removed but early Roar coverage regressed 2.2→1.2s. Safety before volume.

## Recommendation and first decision

Use the existing Step5 BM range-guard live slot, not new infrastructure. Once owner approves this memo, run a scoped matched comparison at actual level with healthy pet and known Wing Clip/Hawk, Major OFF, unchanged gear/settings and safe comparable targets. Alternate v1.4/v1.6, use pinned shipped comparison when safe and equivalent. In each ten-minute slot record as many complete matched transitions/pulls as time allows (aim at two paired transitions, not a quota); retain actual start/end times, actual actions and /hek snap if stuck or representative. Reuse the existing weekly result record. Keep normal protection, no forced refusal, no target dummy, no unlearned branch inference. Note unmatched observations and tested/untested contexts.

Pre-register practical screen: any reproduced new illegal repeat or castability regression fails; at least one reproducible avoided unusable recommendation with intact legal follow-ons supports scoped guard benefit, or a recovery improvement of at least one observed GCD-equivalent without new safety issue supports further review. These are proposed thresholds, not measured results. Kill time is exploratory; only compare genuinely matched pulls, no superiority claim on small/noisy sample. A clean run without the contradictory observation is Unclear for the defect, not proof of removal. Require a second independent applicable session and shipped/working comparison before any live-validation/designation discussion.

**done_when:** owner approves measurement contract; existing BM slot produces exact identities/settings, paired observed evidence for the three outcomes or explicit Not Comparable/Unclear, with a retain/reject/needs evidence decision and next trigger. Initial screen not promotion. Stop if matched setup or natural relevant event cannot be observed; record limitation rather than generate more experiments. No measurement implementation before owner approval.

## Other roles

Guardian: actual early Roar coverage, completed paid Maul/mitigation follow-ons, safety/refusals; survival only under comparable safe real context, no synthetic TPS. Feral: actual legal finisher progression, observed target-specific lifetime and real matched pull efficiency; no damage inference from missing Rip ticks/fixed Bite. Other DPS/tanks: establish actual kit and role-specific observability independently; healer measurement blocked until verified triage. Reuse method, not thresholds/guards. Owner decides whether next evidence warrants implementation. No new schedule or automated metric collection.
