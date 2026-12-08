#!/usr/bin/env python3
"""Exact protected + latest revision compatibility audit; never a selection."""
import argparse
import json
from pathlib import Path
from build_native_manifest import ROOT, build_manifest, write_lua_manifest, _compatible

def select_exact_revisions(role, release, current_release):
    """Audit protected + latest compatible, never change the catalogue selection."""
    revisions = role["revisions"]
    protected = [v for v in revisions if v["apl_file"] == role["protected_rollback_apl"]]
    latest = [v for v in revisions if v["revision"] == role["latest_revision"]]
    assert len(protected) == len(latest) == 1, role["apl_name"]
    assert "Current" in Path(protected[0]["apl_file"]).parts, role["apl_name"]
    if not _compatible(protected[0], release):
        raise ValueError("newer release requirement: " + protected[0]["apl_file"])
    selected = [protected[0]]
    if not _compatible(latest[0], release):
        # Only historical lanes may explicitly exclude future-release revisions.
        # The current pin must audit the exact latest, or fail closed.
        from build_native_manifest import _version
        if _version(release) >= _version(current_release):
            raise ValueError("newer release requirement: " + latest[0]["apl_file"])
        print("EXACT_NOT_RUN_NEWER_RELEASE", role["apl_name"], latest[0]["revision"],
              latest[0]["apl_file"], "requires", latest[0]["min_source_release"])
        eligible = [v for v in revisions if _compatible(v, release)]
        latest = [max(eligible, key=lambda v: tuple(int(n) for n in v["revision"][1:].split(".")))]
    if latest[0]["apl_file"] != protected[0]["apl_file"]:
        selected.append(latest[0])
    return selected


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--source-release", default="v0.12.1", help="exact published source release")
    args = p.parse_args()
    release = args.source_release
    # Reuse the canonical all-hash validation; do not change its historical selection.
    _, verified = build_manifest(source_release=release)
    roles = [r for r in json.loads((ROOT / "catalogue/roles.json").read_text(encoding="utf-8-sig"))["roles"]
             if r["support_status"] == "Supported"]
    assert len(roles) == 23 and len({r["apl_name"] for r in roles}) == 23
    current_release = json.loads((ROOT / "docs/knowledge/engine/current-release.json").read_text())["release_tag"]
    rows = []
    for role in roles:
        selected = select_exact_revisions(role, release, current_release)
        for v in selected:
            row = {k: role[k] for k in ("apl_name", "class", "spec", "role")}
            row.update({k: v[k] for k in ("revision", "status", "apl_file", "sha256")})
            row["pilot"] = False
            rows.append(row)
            print("EXACT_SCOPE", role["apl_name"], v["revision"], v["apl_file"])
    assert len({v["apl_file"] for v in rows}) == len(rows)
    write_lua_manifest(rows, args.output)
    print(f"Exact compatibility audit: 23 roles, {len(rows)} distinct protected/latest-compatible profiles; {verified} catalogue hashes verified.")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
