"""Scratch-only diagnostic: distinguish disproved lower bound from observed upper bound."""
from pathlib import Path
import subprocess

pin = "a4ca044512d7aacfdebca85cef617b1127115962"
assert subprocess.check_output(["git", "rev-parse", "HEAD"], text=True).strip() == pin
p = Path("src/Hekili/Game/State/Families/Resources.lua")
assert subprocess.check_output(["git", "status", "--porcelain", "--", str(p)], text=True) == ""
s = p.read_text()
old = "local v = top < 0 and 0 or top -- the newest bound wins"
new = """local v = top < 0 and 0 or top -- the newest bound wins
            -- SCRATCH ONLY: a hidden Mana short answer refutes the lower bound.
            -- It does not prove that the new lower bound equals the upper bound.
            -- Leave other resource types, plain reads and live bands unchanged.
            if R.type[r] == 0 and R.swing[r] == 0 and not R.bandOn[r] and not R.readable[r] then
                v = 0
            end"""
assert s.count(old) == 1
p.write_text(s.replace(old, new, 1))
subprocess.run(["git", "diff", "--", str(p)], check=True)
