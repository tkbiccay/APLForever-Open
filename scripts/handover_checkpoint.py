#!/usr/bin/env python3
"""Non-blocking handover size report; lossless checkpoint rollover on request.

Never write during CI's advisory report. Rollover requires an explicitly
reviewed replacement checkpoint: arbitrary text cannot be safely summarised
by a deterministic truncation routine. Archive old bytes before replacement.
"""
from __future__ import annotations

import argparse
import hashlib
import os
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ACTIVE = Path("docs/knowledge/CONTINUATION_HANDOVER.md")
TARGET = 8000
FORMER_LIMIT = 12000


def advisory(root: Path) -> str:
    path = root / ACTIVE
    if not path.is_file():
        return "INFO: live handover absent; review if this is not an isolated fixture."
    size = path.stat().st_size
    if size > FORMER_LIMIT:
        return f"ADVISORY: handover {size} bytes; roll over promptly. Size does not block APL validation."
    if size >= TARGET:
        return f"ADVISORY: handover {size} bytes; prepare a compact replacement before next update."
    return f"OK: handover {size} bytes; target below {TARGET} bytes."


def rollover(root: Path, checkpoint: bytes) -> tuple[Path, int]:
    active = root / ACTIVE
    original = active.read_bytes()
    # Validate reviewed replacement before writing anything. Never infer that
    # the newest paragraph contains all live decisions or unresolved blockers.
    replacement = checkpoint.decode("utf-8").strip()
    if not replacement or not replacement.startswith("# "):
        raise ValueError("reviewed checkpoint must be nonempty Markdown with a heading")
    if "CONTINUATION_HANDOVER_ARCHIVE_" in replacement and "Previous full checkpoint (exact bytes):" in replacement:
        raise ValueError("provide a fresh reviewed checkpoint without the generated archive footer")
    digest = hashlib.sha256(original).hexdigest()
    archive = active.with_name(f"CONTINUATION_HANDOVER_ARCHIVE_{digest}.md")
    footer = f"\n\nPrevious full checkpoint (exact bytes): [{archive.name}]({archive.name}).\n"
    output = (replacement + footer).encode("utf-8")
    # A soft editorial target, not a release gate. Refuse this optional
    # replacement operation if it would not achieve useful compaction.
    if len(output) >= TARGET:
        raise ValueError(f"replacement including archive link must be below {TARGET} bytes; original unchanged")
    if archive.is_symlink():
        raise ValueError("archive symlink refused")
    try:
        with archive.open("xb") as f:
            f.write(original)
            f.flush()
            os.fsync(f.fileno())
    except FileExistsError:
        if archive.read_bytes() != original:
            raise ValueError("archive collision; original unchanged")
    if archive.read_bytes() != original:
        raise IOError("archive verification failed; original unchanged")
    # Preserve previous checkpoint first; atomically replace the live file.
    # This utility is for a single local working tree, not concurrent writers.
    tmp = None
    try:
        with tempfile.NamedTemporaryFile(dir=active.parent, prefix=".handover-", delete=False) as f:
            tmp = Path(f.name)
            f.write(output)
            f.flush()
            os.fsync(f.fileno())
        if active.read_bytes() != original:
            raise RuntimeError("live checkpoint changed during rollover; reconcile instead")
        os.replace(tmp, active)
        tmp = None
    finally:
        if tmp is not None:
            tmp.unlink(missing_ok=True)
    return archive, len(output)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--checkpoint", type=Path, help="reviewed compact Markdown replacement; archives and replaces active file")
    args = parser.parse_args()
    if args.checkpoint is None:
        # Read-only reporting. Even an unreadable advisory must not hold
        # up unrelated integrity or source-native testing.
        try:
            print(advisory(args.root))
        except OSError as exc:
            print(f"ADVISORY: handover review unavailable: {exc}")
        return 0
    try:
        archive, size = rollover(args.root, args.checkpoint.read_bytes())
        print(f"Archived exact previous checkpoint: {archive}; new live size {size} bytes.")
        return 0
    except (OSError, ValueError, RuntimeError) as exc:
        print(f"Rollover refused: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
