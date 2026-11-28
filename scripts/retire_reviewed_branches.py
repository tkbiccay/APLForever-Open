#!/usr/bin/env python3
"""Archive explicitly reviewed closed/unmerged heads by exact commit, then retire their branches.

Never infer deletion eligibility from age. Read-only default. Trusted main only for writes.
Keep the merged-branch selector unchanged; this is a separate, deny-by-default exception.
"""
from __future__ import annotations

import argparse
import json
import os
import sys
import urllib.parse
from datetime import datetime, timedelta, timezone
from pathlib import Path

from cleanup_merged_branches import GitHub, SHA, SAFE_BRANCH, _head, check_live_branch

ROOT = Path(__file__).resolve().parents[1]
REPO = "tkbiccay/APLForever-Open"


def validate_records(data: dict) -> list[dict]:
    if data.get("schema") != 1 or not data.get("authorisation"):
        raise ValueError("missing reviewed retirement manifest")
    rows = data.get("retirements")
    if not isinstance(rows, list):
        raise ValueError("missing retirement rows")
    names, tags, prs = set(), set(), set()
    for row in rows:
        name, sha, tag, pr = (row.get(k) for k in ("branch", "sha", "tag", "pr"))
        if (not isinstance(name, str) or not SAFE_BRANCH.fullmatch(name)
                or name in {"main", "HEAD", "."} or ".." in name
                or name.startswith("/") or name.endswith("/")
                or not isinstance(sha, str) or not SHA.fullmatch(sha)
                or type(pr) is not int or pr <= 0
                or tag != f"archive/retired-pr-{pr}-{sha[:12]}"
                or not row.get("reason") or not row.get("evidence") or not row.get("run")
                or name in names or tag in tags or pr in prs):
            raise ValueError(f"invalid or duplicate retirement row: {row!r}")
        names.add(name); tags.add(tag); prs.add(pr)
    return rows


def tag_matches(ref: object, row: dict) -> bool:
    return (isinstance(ref, dict) and ref.get("ref") == "refs/tags/" + row["tag"]
            and (ref.get("object") or {}).get("type") == "commit"
            and (ref.get("object") or {}).get("sha") == row["sha"])


def open_names(client: GitHub) -> set[str]:
    return {h[0] for p in client.all_pages("/pulls?state=open")
            if (h := _head(p, client.repo)) is not None}


def eligible_pr(client: GitHub, row: dict) -> bool:
    p = client.request(f"/pulls/{row['pr']}")
    return (isinstance(p, dict) and p.get("number") == row["pr"]
            and p.get("state") == "closed" and p.get("merged") is False
            and p.get("merged_at") is None
            and _head(p, client.repo) == (row["branch"], row["sha"]))


def retire_one(client: GitHub, row: dict, apply: bool) -> str:
    name, sha, tag = (row[k] for k in ("branch", "sha", "tag"))
    tag_path = "/git/ref/tags/" + urllib.parse.quote(tag, safe="/")
    branch_path = "/git/ref/heads/" + urllib.parse.quote(name, safe="/")
    archive = client.request(tag_path)
    if archive is not None and not tag_matches(archive, row):
        raise RuntimeError(f"archive tag collision: {tag}; never overwrite")
    if not eligible_pr(client, row):
        return "SKIP: closed unmerged PR exact-head check failed"
    current = client.request(branch_path)
    if current is None:
        if tag_matches(archive, row):
            return "ALREADY RETIRED: archive verified"
        raise RuntimeError(f"missing branch without verified archive: {name}")
    ok, reason = check_live_branch(client, row, "main", open_names(client))
    if not ok:
        return "SKIP: " + reason
    if not apply:
        return "DRY RUN: eligible; would verify/create archive then recheck"
    if archive is None:
        # Lightweight tag points at the entire original commit history/tree, not a reconstructed patch.
        client.request("/git/refs", "POST", {"ref": "refs/tags/" + tag, "sha": sha})
    if not tag_matches(client.request(tag_path), row):
        raise RuntimeError(f"archive tag not verified: {tag}")
    # Verify again after archive creation. A moved/reopened/protected ref never qualifies.
    if not eligible_pr(client, row):
        return "SKIP: PR changed after archival"
    ok, reason = check_live_branch(client, row, "main", open_names(client))
    if not ok:
        return "SKIP: " + reason
    # GitHub REST DELETE has no expected-SHA lease. Immediate ref reread minimises,
    # but cannot eliminate, a concurrent writer race. Only reviewed closed branches
    # with no active development are authorised by this manifest.
    if not tag_matches(client.request(tag_path), row):
        raise RuntimeError(f"archive changed before deletion: {tag}")
    raw = client.request(branch_path)
    if not isinstance(raw, dict) or raw.get("ref") != "refs/heads/" + name or (raw.get("object") or {}).get("sha") != sha:
        return "SKIP: ref moved immediately before deletion"
    client.request("/git/refs/heads/" + urllib.parse.quote(name, safe="/"), "DELETE")
    if client.request(branch_path) is not None:
        raise RuntimeError(f"branch still present: {name}")
    if not tag_matches(client.request(tag_path), row):
        raise RuntimeError(f"archive missing after deletion: {tag}")
    return "RETIRED: exact archive verified"


def stale_review(client: GitHub, reviewed: set[str]) -> list[str]:
    """Age only triggers advisory review. Never affects retirement selection."""
    cutoff = datetime.now(timezone.utc) - timedelta(hours=48)
    branches = client.all_pages("/branches")
    pulls = client.all_pages("/pulls?state=open")
    activity = {}
    for p in pulls:
        h = _head(p, client.repo)
        if h and p.get("updated_at"):
            activity[h[0]] = max(activity.get(h[0], ""), p["updated_at"])
    result = []
    for b in branches:
        name, sha = b.get("name"), (b.get("commit") or {}).get("sha")
        if name == "main" or name in reviewed or b.get("protected") is not False:
            continue
        if not isinstance(sha, str) or not SHA.fullmatch(sha):
            result.append(f"{name}: missing commit identity; review")
            continue
        c = client.request("/commits/" + sha)
        date = ((c or {}).get("commit") or {}).get("committer", {}).get("date") if isinstance(c, dict) else None
        stamps = [s for s in (date, activity.get(name)) if s]
        if not stamps:
            result.append(f"{name}: age unknown; review")
            continue
        try:
            last = max(datetime.fromisoformat(s.replace("Z", "+00:00")) for s in stamps)
        except (TypeError, ValueError):
            result.append(f"{name}: invalid age; review")
            continue
        if last < cutoff:
            result.append(f"{name}: inactive >=48h; review, not deletion")
    return sorted(result)


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--apply", action="store_true")
    args = p.parse_args()
    if args.apply and os.getenv("GITHUB_REF") != "refs/heads/main":
        p.error("writes require protected main")
    client = GitHub(os.environ.get("GH_TOKEN", ""), os.environ.get("GITHUB_REPOSITORY", ""))
    if client.repo.casefold() != REPO.casefold():
        raise ValueError("unexpected repository")
    info = client.request("")
    if not isinstance(info, dict) or info.get("default_branch") != "main" or info.get("full_name", "").casefold() != REPO.casefold():
        raise RuntimeError("repository identity/default branch not verified")
    rows = validate_records(json.loads((ROOT / "docs/knowledge/branch-retirements.json").read_text(encoding="utf-8")))
    lines = ["## Reviewed branch retirement — " + ("APPLIED" if args.apply else "DRY RUN")]
    for row in rows:
        lines.append(f"- {row['branch']}: {retire_one(client, row, args.apply)}; archive {row['tag']} @ {row['sha']}")
    lines.append("### 48-hour advisory review (never automatic deletion)")
    lines.extend("- " + s for s in stale_review(client, {r["branch"] for r in rows}))
    summary = "\n".join(lines) + "\n"
    print(summary, flush=True)
    if os.getenv("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as f:
            f.write(summary)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (RuntimeError, ValueError, OSError) as exc:
        print(f"reviewed retirement: FAIL CLOSED: {exc}", file=sys.stderr)
        sys.exit(1)
