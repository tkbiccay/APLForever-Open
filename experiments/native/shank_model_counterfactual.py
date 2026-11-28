#!/usr/bin/env python3
"""Test-only Shank ordinary-Stealth now-state counterfactual, never an upstream edit."""
import argparse
import subprocess
from pathlib import Path

PIN = "a4ca044512d7aacfdebca85cef617b1127115962"
SOURCE = "src/Hekili_Rogue/Rogue.lua"
ANCHOR = b"        now = function()\n            gain((knownRank(SHANK) >= 2 and 25 or 15) + 3 * talent.flash_of_steel.rank, \"energy\")"
REPLACEMENT = ANCHOR.replace(b"        now = function()\n", b"        now = function()\n            removeBuff(\"stealth\") -- test-only causal hypothesis\n", 1)


def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args])


def apply(root):
    if git(root, "rev-parse", "HEAD").decode().strip() != PIN:
        raise ValueError("unexpected released upstream pin")
    if git(root, "diff", "--name-only"):
        raise ValueError("tracked upstream source is already modified")
    path = root / SOURCE
    original = path.read_bytes()
    if original != git(root, "show", f"{PIN}:{SOURCE}"):
        raise ValueError("source bytes differ from release")
    start = original.index(b"    shank = {")
    end = original.index(b"    death_mark = {", start)
    block = original[start:end]
    if block.count(ANCHOR) != 1 or ANCHOR in original[:start] or ANCHOR in original[end:]:
        raise ValueError("Shank now anchor not unique; re-inspect source")
    changed = original[:start] + block.replace(ANCHOR, REPLACEMENT, 1) + original[end:]
    if changed.count(REPLACEMENT) != 1 or changed.replace(REPLACEMENT, ANCHOR, 1) != original:
        raise ValueError("unexpected patch scope")
    path.write_bytes(changed)
    if git(root, "diff", "--name-only").decode().splitlines() != [SOURCE]:
        raise ValueError("unexpected tracked changes")
    subprocess.run(["git", "-C", str(root), "diff", "--check"], check=True)
    print(git(root, "diff", "--", SOURCE).decode(), flush=True)


def read_rows(path):
    result = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        if not line.startswith("ROGUE_CAUSE_RESULT\t"):
            continue
        fields = line.split("\t")
        if len(fields) != 21:
            raise ValueError(f"unexpected trace schema: {fields!r}")
        key = tuple(fields[1:5])
        if key in result:
            raise ValueError(f"duplicate trace {key}")
        result[key] = tuple(map(int, fields[5:19])) + (float(fields[19]), int(fields[20]))
    if len(result) != 45:
        raise ValueError(f"expected 45 completed worlds, got {len(result)}")
    return result


def compare(stock, patched):
    a, b = read_rows(stock), read_rows(patched)
    if a.keys() != b.keys():
        raise ValueError("unmatched scenario identity")
    # Row data after the four identity fields:
    # loss/events/polls/falseUp/falseDown/driver/raw/garroteRefused/
    # accepted/actual/actualOff/follow/garrote/shank/endEnergy/major.
    for key, old in a.items():
        new = b[key]
        profile, observation, seed, energy = key
        if old[:3] != new[:3]:
            raise ValueError(f"changed natural loss/event/sample coverage: {key}")
        if profile == "shipped" or energy == "100":
            # Full-energy Garrote and untouched shipped arm are negative controls.
            # Do not assert all internal belief samples identical; compare actual
            # progression, refusals, resources and Major OFF outcomes.
            if old[5:] != new[5:]:
                raise ValueError(f"control regression: {key}, {old} -> {new}")
        if energy == "25" and profile == "current" and observation in ("false", "secret"):
            if not (old[7] > 0 and old[10] == 0 and old[3] > 0):
                raise ValueError(f"baseline stall no longer reproduces: {key}")
            if not (new[3] == 0 and new[5] == new[6] == new[7] == 0 and new[11] >= 3):
                raise ValueError(f"source correction failed: {key}, {new}")
        if profile == "guarded" and (new[5] or new[6] or new[11] < 3):
            raise ValueError(f"guarded progression regressed: {key}")
        if new[-1] != 0:
            raise ValueError(f"Major OFF violation: {key}")
        print("SHANK_MODEL_COMPARE", *key, "falseUp", old[3], new[3],
              "raw", old[6], new[6], "actualOff", old[10], new[10],
              "endEnergy", old[14], new[14], sep="\t")
    print("SHANK_MODEL_RESULT 45 matched pairs; causal hypothesis passed")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--apply", type=Path)
    p.add_argument("--compare", nargs=2, type=Path)
    args = p.parse_args()
    if args.apply is not None and args.compare is None:
        apply(args.apply)
    elif args.compare is not None and args.apply is None:
        compare(*args.compare)
    else:
        p.error("choose one operation")
