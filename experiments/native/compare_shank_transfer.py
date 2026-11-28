#!/usr/bin/env python3
"""Compare independent Combat/Subtlety stock and scratch Shank-model probes."""
import sys
from pathlib import Path

SCHEMA = {
    "COMBAT_COSMOS": (
        63, 5, "loss events polls falseUp falseDown driver raw garroteRefused accepted actual actualOff follow garrote shank energy major blade rush snd".split()
    ),
    "SUBTLETY_COSMOS": (
        36, 4, "loss events polls falseUp falseDown driver raw garroteRefused actualOff follow garrote ghostGrants ghostDrops ghostGarrote ghostAmbush energy major".split()
    ),
}

def read(path, prefix):
    count, identity, names = SCHEMA[prefix]
    rows = {}
    for line in Path(path).read_text(encoding="utf-8").splitlines():
        if not line.startswith(prefix + "\t"):
            continue
        parts = line.split("\t")
        if len(parts) != 1 + identity + len(names):
            raise ValueError(f"Unexpected trace schema: {parts}")
        key = tuple(parts[1:1 + identity])
        if key in rows:
            raise ValueError(f"Duplicate world: {key}")
        rows[key] = {n: float(v) if n == "energy" else int(v)
                     for n, v in zip(names, parts[1 + identity:])}
    if len(rows) != count:
        raise ValueError(f"Expected {count} completed worlds; got {len(rows)}")
    return rows

def compare(prefix, baseline, patched):
    a, b = read(baseline, prefix), read(patched, prefix)
    if a.keys() != b.keys():
        raise ValueError("Unmatched world identities")
    recovered = 0
    affected = 0
    ghost = {}
    boss = {}
    failures = []
    for key, old in a.items():
        new = b[key]
        profile, obs, seed, energy = key[:4]
        is_boss = prefix == "COMBAT_COSMOS" and key[4] == "true"
        # Combat outcomes can change after the intervention; do not require
        # equal later event counts. Verify loss observation was actually used.
        if old["events"] > 0 and new["events"] == 0:
            failures.append(f"Natural-loss observation coverage disappeared: {key}")
        if profile == "guarded" and (new["driver"] or new["raw"] or new["follow"] < 3):
            failures.append(f"Guarded safety/progression: {key}")
        if not is_boss and new["major"]:
            failures.append(f"Major OFF violation: {key}")
        if energy == "100":
            if any(old[n] != new[n] for n in ("actualOff", "driver", "raw", "energy", "major")):
                failures.append(f"Full-Energy control changed: {key}")
        if profile == "current" and energy != "100" and obs in ("false", "secret"):
            affected += 1
            if old["garroteRefused"] <= 0:
                failures.append(f"Missing reproduced baseline failure: {key}")
            if new["raw"] == new["driver"] == new["garroteRefused"] == 0 and new["follow"] >= 3:
                recovered += 1
            else:
                failures.append(f"Root correction did not restore safe progression: {key}")
        if prefix == "COMBAT_COSMOS" and is_boss and profile == "guarded":
            boss[key] = (new["blade"], new["rush"])
            if new["blade"] < 1 or new["rush"] < 1:
                failures.append(f"Boss cooldown recovery missing: {key}")
        if prefix == "SUBTLETY_COSMOS" and profile == "guarded":
            arm = "full" if energy == "100" else obs
            ghost[arm] = ghost.get(arm, 0) + new["ghostGarrote"]
        print(prefix + "_TRANSFER", *key,
              "raw", old["raw"], new["raw"], "falseUp", old["falseUp"], new["falseUp"],
              "offence", old["actualOff"], new["actualOff"],
              "ghostGarrote", old.get("ghostGarrote", 0), new.get("ghostGarrote", 0),
              "blade", old.get("blade", 0), new.get("blade", 0),
              "rush", old.get("rush", 0), new.get("rush", 0), sep="\t")
    if affected != (12 if prefix == "COMBAT_COSMOS" else 6):
        failures.append(f"Unexpected affected coverage: {affected}")
    if prefix == "SUBTLETY_COSMOS":
        if set(ghost) != {"full", "false", "true", "secret"} or min(ghost.values(), default=0) <= 0:
            failures.append(f"Missing true Ghostly consumption in a guarded arm: {ghost}")
    elif len(boss) != 9:
        failures.append(f"Unexpected boss coverage: {len(boss)}")
    print(prefix + "_TRANSFER_SUMMARY", len(a), affected, recovered, ghost, boss)
    if failures:
        raise ValueError("\n".join(failures))
    print(prefix + "_TRANSFER_PASS")

if __name__ == "__main__":
    compare(*sys.argv[1:])
