"""Package exact, independently importable v0.8.2 testing profiles."""

import argparse
import hashlib
import json
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

from build_native_manifest import ROOT, build_manifest, select_revision

PIN = "cce44f491020662045943f638af2b88673d1c60b"


def build_bundle(output: Path) -> None:
    native, checked = build_manifest(ROOT, source_release="v0.8.2")
    tested = {row["apl_file"] for row in native}
    catalogue = json.loads((ROOT / "catalogue/roles.json").read_text(encoding="utf-8-sig"))
    files = {"TESTING_BASELINES.md": (ROOT / "docs/TESTING_BASELINES.md").read_bytes()}
    manifest = {
        "hekili_version": "v0.8.2",
        "hekili_commit": PIN,
        "catalogue_hashes_checked": checked,
        "supported": [],
        "blocked": [],
    }
    for role in catalogue["roles"]:
        name = role["apl_name"]
        if role["support_status"] == "Blocked":
            manifest["blocked"].append(role)
            continue
        if role["support_status"] != "Supported":
            continue
        revisions = role["revisions"]
        by_path = {row["apl_file"]: row for row in revisions}
        selected = select_revision(role, "v0.8.2")
        source = selected["apl_file"]
        if source not in tested:
            raise ValueError(f"Selected file absent from native suite: {source}")
        member = f"testing/{Path(source).name}"
        files[member] = (ROOT / source).read_bytes()
        rollback = role["last_working_apl"]
        rollback_member = None
        if rollback in by_path:
            rollback_member = f"rollbacks/{Path(rollback).name}"
            files[rollback_member] = (ROOT / rollback).read_bytes()
        configuration = {
            "Warlock_Demonology": "Check the assigned_curse specialization setting.",
            "Paladin_Retribution": "Apply the desired Blessing manually.",
        }.get(name)
        manifest["supported"].append({
            **role,
            "import_name": name,
            "selected": selected,
            "bundle_path": member,
            "rollback_bundle_path": rollback_member,
            "rollback_instructions": "Restore your prior profile if no working copy is recorded.",
            "configuration": configuration,
            "readiness": "Cautious testing only",
        })
    if len(manifest["supported"]) != 23 or len(manifest["blocked"]) != 5:
        raise ValueError("Unexpected supported or blocked coverage")
    files["manifest.json"] = (json.dumps(manifest, indent=2, ensure_ascii=False) + "\n").encode()
    output.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(output, "w") as archive:
        for name, data in sorted(files.items()):
            archive.writestr(ZipInfo(name), data, compress_type=ZIP_DEFLATED)
    with ZipFile(output) as archive:
        for row in manifest["supported"]:
            if archive.read(row["bundle_path"]) != (ROOT / row["selected"]["apl_file"]).read_bytes():
                raise ValueError(f"Bundle bytes changed for {row['import_name']}")


def build_weekly_bundle(output: Path, *, root: Path = ROOT) -> None:
    """Package the explicitly recorded weekly test slots, never select a profile."""
    state = json.loads((root / "docs/knowledge/state.json").read_text(encoding="utf-8"))
    plan = state["weekly_live"]
    pin = json.loads((root / "docs/knowledge/engine/current-release.json").read_text(encoding="utf-8"))
    if plan["release_pin"] != {"tag": pin["release_tag"], "sha": pin["release_commit"]}:
        raise ValueError("Weekly plan release pin is stale")
    slots = plan["slots"]
    if not 1 <= len(slots) <= 4 or len({s["role"] for s in slots}) != len(slots):
        raise ValueError("Weekly plan must contain one to four distinct roles")
    catalogue = json.loads((root / "catalogue/roles.json").read_text(encoding="utf-8-sig"))
    roles = {r["apl_name"]: r for r in catalogue["roles"] if r["support_status"] == "Supported"}
    files = {"LIVE_CHECKLIST.md": (root / "docs/Tests_P0_LIVE_ACCEPTANCE_CURRENT.md").read_bytes()}
    packaged = []
    for slot in slots:
        role = roles[slot["role"]]
        by_path = {v["apl_file"]: v for v in role["revisions"]}
        path = slot["apl_file"]
        version = by_path[path]
        if version["sha256"] != slot["sha256"] or version["revision"] != slot["revision"]:
            raise ValueError(f"Weekly profile identity mismatch: {path}")
        if not 0 < slot["minutes"] <= 10:
            raise ValueError("Weekly play budget exceeded")
        if slot["kind"] == "draft":
            if "/Candidates/" not in path or version["status"] != "Draft":
                raise ValueError(f"Not a Draft candidate: {path}")
        elif slot["kind"] != "current_retest" or path != role["protected_rollback_apl"]:
            raise ValueError(f"Not an exact protected retest: {path}")
        entry = dict(slot)
        for label, exact in (("testing", slot), ("comparators", slot["comparator"])):
            source = exact["apl_file"]
            if label == "comparators" and source != role["protected_rollback_apl"]:
                raise ValueError(f"Comparator changed: {source}")
            if by_path[source]["sha256"] != exact["sha256"]:
                raise ValueError(f"Catalogue digest mismatch: {source}")
            data = (root / source).read_bytes()
            if hashlib.sha256(data).hexdigest() != exact["sha256"]:
                raise ValueError(f"File digest mismatch: {source}")
            member = f"{label}/{slot['role']}/{Path(source).name}"
            files[member] = data
            entry[label + "_member"] = member
        packaged.append(entry)
    payload = {**plan, "slots": packaged, "readiness": "Manual scoped testing only; no selection or approval"}
    files["manifest.json"] = (json.dumps(payload, indent=2, ensure_ascii=False) + "\n").encode()
    output.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(output, "w") as archive:
        for name, data in sorted(files.items()):
            archive.writestr(ZipInfo(name), data, compress_type=ZIP_DEFLATED)
    with ZipFile(output) as archive:
        for row in packaged:
            for label, exact in (("testing", row), ("comparators", row["comparator"])):
                if hashlib.sha256(archive.read(row[label + "_member"])).hexdigest() != exact["sha256"]:
                    raise ValueError("Weekly bundle bytes changed")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--weekly", action="store_true", help="package state.json weekly test slots")
    args = parser.parse_args()
    if args.weekly:
        build_weekly_bundle(args.output)
    else:
        build_bundle(args.output)
