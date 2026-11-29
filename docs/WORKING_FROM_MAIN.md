# APLForever — work from main, keep history safe

**Canonical repository:** [tkbiccay/APLForever-Open](https://github.com/tkbiccay/APLForever-Open/tree/main). **Permanent branch:** `main` only. This is the home for our working APL files, source-pinned knowledge, tests, catalogue and honest records. The old private repo is historical read-only. The protected-main PR requirement stays enabled; *short-lived branches* are CI/review transport, not separate source-of-truth copies.

## Find the correct file quickly

| Need | On-main location |
| --- | --- |
| Canonical role statuses, selections and SHA-256 | [catalogue/roles.json](../catalogue/roles.json) |
| Protected development rollback | `roles/<Class>/Current/` — confirm `protected_rollback_apl`, validation status and actual working evidence |
| Brand-new independently importable APL | `roles/<Class>/Candidates/` — always **Draft**, initially **unselected**, new revision and hash |
| Protected fallback | the exact catalogue protected rollback or actual last-working import (which may be archived) — never relocate existing hashes casually |
| History / archived comparators | `roles/<Class>/Archive/` |
| Exact Forever talents, abilities and toggles | [knowledge/](../knowledge/) and [generated source references](reference/) |
| Multiverse lab and Cosmos scenario contract | [MULTIVERSE.md](MULTIVERSE.md) |
| Native headless tests | [tests/native/](../tests/native/) and [CI workflows](../.github/workflows/) |
| Research/Tests/Changelog/Limitations per role | [docs/](./) and [handover](knowledge/CONTINUATION_HANDOVER.md) |
| Original goals, safety and priorities | [AGENTS.md](../AGENTS.md), [PROJECT_PRIORITIES.md](PROJECT_PRIORITIES.md) |

**Lifecycle examples:** BM v1.4 is protected Current (Reported Working / Needs Retest); BM v1.0–v1.3 are Archive and v1.5 is the next Draft only when implemented. Feral DPS v1.8 and Guardian Tank v1.8 are protected Current / Reported Working; superseded Feral v1.0–v1.6 and Guardian v1.0–v1.7 are Archive. Guardian v1.0 remains archived historical Reported Working. Other supported roles use v1.0 unless explicitly changed by the owner. See the [Current index](../Catalogue_All_Roles.md). Exact historical native test selections remain separate.

**Owner designation — 29 November 2026:** Feral DPS v1.8 and Guardian Tank v1.8 reported working and explicitly selected as Current / protected rollback / preferred / last-working (Needs Retest, not Approved). [Owner report #183](https://github.com/tkbiccay/APLForever-Open/issues/183). Feral v1.6 and Guardian v1.0–v1.7 are archived exact historical comparators. New work compares v1.8 and shipped, with previous exact evidence retained. No independently verified client hash, specific live warning disappearance, mitigation or DPS claim.

## One lean change per branch; parallel work allowed

1. **Research once:** check main catalogue, pinned knowledge, shipped/default, existing last-working, tests and previous negative findings. Define one useful hypothesis, acceptance criteria and rollback.
2. **Preserve:** create a unique **complete standalone** new Draft in `roles/<Class>/Candidates/` with a new revision, catalogue SHA-256, source pin, test constraints and unchanged rollback. Never modify historical APL bytes or select the Candidate implicitly.
3. **Validate:** use a tracked short-lived PR branch from current main. Run `python scripts/validate_repository.py`, Python tests and relevant current-release native accepted/refused casts with final/repeated fallback and toggle checks. Do the expensive all-role gate only for actual cross-role/shared-engine changes, release upgrades or promotion-risk regressions. Failed tests stay visible.
4. **Merge into main:** once the applicable tests pass and no working APL is regressed, the sole maintainer merges the changes. **This is publication of a Draft Candidate, NOT its selection for regular gameplay or approval.** The native manifest preserves explicit historical test comparators; new engineering work compares Current and relevant Candidates independently.
5. **Tidy:** delete the merged short-lived GitHub branch; leave its PR, commits and CI accessible as permanent evidence. Update handover only for substantive outcomes and move to the next decision.

**Approval is a separate gate:** verified in-game gameplay evidence, no significant safety/regression failures, a fair default + last-working comparison and explicit maintainer acceptance. When in doubt, keep `Current` unchanged. Never merge known failing critical code just to tidy branches.

## Automated branch housekeeping

[Safely clean merged PR branches](../.github/workflows/safe-merged-branch-cleanup.yml) runs on **every push to protected `main`**, plus weekly and manually from the [Actions page](https://github.com/tkbiccay/APLForever-Open/actions/workflows/safe-merged-branch-cleanup.yml). Its first merged-main push also performs the one-time historical branch reconciliation. **No further manual clicks or personal access token are required** if GitHub honours the workflow's declared token permissions.

Before deletion, it verifies **a merged PR from this same repository**, its **exact matching final head SHA**, **no still-open PR** using the branch, and **no branch protection**. It re-reads the live branch and raw Git ref before deletion. The merged-only selector refuses `main`, forks, unmerged work, changed heads, unusual ref names and API failures. A separate narrow owner-authorised retirement exception is below. It never checks out untrusted PR code or alters `roles/`, catalogue selection, releases, hashes or approval status.

This is a narrowly scoped, in-repository GitHub Actions alternative because the connected GitHub integration cannot enable the platform's native **Automatically delete head branches** setting. You can enable that GitHub setting later if you prefer; the workflow is idempotent. The script has a **read-only default**: `python3 scripts/cleanup_merged_branches.py` previews eligible branches when provided a GitHub token, and only the trusted main workflow invokes `--apply`.

**Current project priorities:** Guardian/Feral Tank and Hunter BM equally first; then Feral DPS. Research once → Preserve → Reuse, and keep full standalone role APLs.

## Reviewed archival exception — 28 November 2026
Owner approved retiring closed, rejected/superseded research branches after exact evidence preservation. [Manifest](knowledge/branch-retirements.json) records #13, #42 and #88, their exact SHA, original PR, negative CI evidence and reason. The existing trusted-main workflow runs the separate [retirement script](../scripts/retire_reviewed_branches.py), default dry-run, only on protected main for writes. Exact lightweight archive tags keep entire original commits and ancestor history reachable, without merging rejected changes. Tag collisions, missing archive, changed or protected ref, fork, reopened/open PR are fail-closed; verify archive before and after removal. Never delete a tag automatically. No unreviewed closed branch qualifies. GitHub's REST delete lacks a compare-and-swap lease, so the script rechecks immediately before DELETE and retirement is restricted to reviewed inactive heads. This is not a guarantee against simultaneous out-of-band ref writes; do not edit a branch marked for retirement. 48h inactivity generates an advisory review on the existing main-push/weekly/manual workflow, not a deletion rule. No extra schedule.

| Closed PR | Exact archive tag (to be verified after workflow) | Decision |
|---|---|---|
| [#13](https://github.com/tkbiccay/APLForever-Open/pull/13) | `archive/retired-pr-13-9b473c06f39c` | Retired v0.10.0 failed compatibility experiment; superseded by published v0.11.0 and v0.12.1; preserve negative evidence. |
| [#42](https://github.com/tkbiccay/APLForever-Open/pull/42) | `archive/retired-pr-42-b401cbb59427` | Rejected moving-Cheetah override: 3/4, fail. Preserve the exact negative experiment, never merge the rejected change. |
| [#88](https://github.com/tkbiccay/APLForever-Open/pull/88) | `archive/retired-pr-88-efbb6009dc83` | Closed duplicate; PR #89 merged corrected combat-indexed comparison. Preserve original failing fixture and evidence. |

## Parallel universes, one canonical timeline — owner decision 28 November
Independent PR branches can coexist without an arbitrary cap when this is efficient, e.g. research while another native CI job runs. Do not force sequential work or duplicate an active hypothesis. Every branch must promptly have an open Draft/PR with exact scope/pin, affected paths, hypothesis/acceptance/rollback, CI evidence and next action/blocker. [Live PRs](https://github.com/tkbiccay/APLForever-Open/pulls) and [branch inventory](https://github.com/tkbiccay/APLForever-Open/branches) are the registry, not a manually duplicated status list. At every manual/scheduled sprint start/end check both, including closed/unlinked branches, and review inactivity >=48h using existing housekeeping advisory. Successful work reconciles to current protected main, reruns required checks, merges and cleans refs. Rejected or superseded work preserves negative evidence with explicit retirement review and verified archive tags. Blocked branches keep a concrete next action and review trigger. Serialise overlapping role/catalogue/shared-file writes and final merge gates, not independent research. Never bypass protections or select gameplay candidates by merging. Aim for a live handover below 8KB and archive prior checkpoints; size is advisory, never an APL merge blocker. No new schedule or numerical branch limit.

## Handover rollover — no documentation-size release blocker
Run `python scripts/handover_checkpoint.py` before extending a checkpoint; it reports an advisory at 8KB and urgent review above the former 12KB threshold, without failing integrity CI. Prepare a reviewed compact Markdown checkpoint preserving current PRs/blockers/next actions and use `python scripts/handover_checkpoint.py --checkpoint <reviewed-compact.md>` to create/verify a SHA-256-named exact-byte archive before replacing the live file with a link to it. API-based sprint work uses the equivalent exact Git blob archival and new live text in one PR. Keep detailed results in the role reports and ledger. No mechanical truncation, no automatic summarisation of active blockers, no auto-commit by CI. Use live branch/PR inventory to reconcile parallel experiments. A rejected optional rollover never prevents independent APL validation; fix housekeeping promptly. All genuine integrity gates remain mandatory.

## Root cause before compensation
For each material failure, reproduce against exact pinned inputs, distinguish symptom from causal layer, test a counterfactual and fix the responsible layer where possible. Review/refine until materially actionable defects are resolved or explicitly evidence-blocked. Re-run affected and adjacent cases, entire reachable APL/fallback as appropriate, then exact-head integration and hash checks. Do not turn an engine/fixture issue into a speculative APL guard, or a documentation problem into a combat release blocker. Preserve negative evidence. If a conservative temporary mitigation is necessary, label it, identify the root blocker and removal criterion; no suppressed test failures. No fixed number of passes, no repeated work without new information. See [AGENTS](../AGENTS.md) for detailed owner policy.
