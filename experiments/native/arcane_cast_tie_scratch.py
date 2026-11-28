"""Scratch-only model correction for settled cast boundaries, never patch the addon."""
from pathlib import Path
import subprocess
assert subprocess.check_output(["git","rev-parse","HEAD"],text=True).strip()=="a4ca044512d7aacfdebca85cef617b1127115962"
p=Path("tests/Game/harness/world.lua")
assert not subprocess.check_output(["git","status","--porcelain","--",str(p)],text=True).strip()
s=p.read_text()
old="if not p.onNextSwing and not clip and t < (e.castUntil or 0) then"
new="""-- Poll owns events through t + loop.TIE (1e-9), then resets W.t to t.
        -- Only an already settled cast may leave a positive floating-point remainder.
        if not p.onNextSwing and not clip and t < (e.castUntil or 0)
            and (e.hardSpell or e.channel or (e.castUntil or 0) - t > 1e-9) then"""
assert s.count(old)==1
p.write_text(s.replace(old,new,1))
subprocess.run(["git","diff","--",str(p)],check=True)
