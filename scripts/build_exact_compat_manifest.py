#!/usr/bin/env python3
"""Exact protected + latest revision compatibility audit; never a selection."""
import argparse
import json
from pathlib import Path
from build_native_manifest import ROOT, build_manifest, write_lua_manifest, _compatible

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
    rows = []
    for role in roles:
        revisions = role["revisions"]
        protected = [v for v in revisions if v["apl_file"] == role["protected_rollback_apl"]]
        latest = [v for v in revisions if v["revision"] == role["latest_revision"]]
        assert len(protected) == len(latest) == 1, role["apl_name"]
        assert "Current" in Path(protected[0]["apl_file"]).parts, role["apl_name"]
        selected = [protected[0]]
        if latest[0]["apl_file"] != protected[0]["apl_file"]:
            selected.append(latest[0])
        for v in selected:
            if not _compatible(v, release):
                raise ValueError("newer release requirement: " + v["apl_file"])
            row = {k: role[k] for k in ("apl_name", "class", "spec", "role")}
            row.update({k: v[k] for k in ("revision", "status", "apl_file", "sha256")})
            row["pilot"] = False
            rows.append(row)
            print("EXACT_SCOPE", role["apl_name"], v["revision"], v["apl_file"])
    assert len({v["apl_file"] for v in rows}) == len(rows)
    write_lua_manifest(rows, args.output)
    print(f"Exact compatibility audit: 23 roles, {len(rows)} distinct protected/latest profiles; {verified} catalogue hashes verified.")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
