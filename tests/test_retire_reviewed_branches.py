"""Network-free retirement safety tests: exact archive before deletion, no age-based writes."""
import sys
import unittest
from pathlib import Path
from unittest.mock import Mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import retire_reviewed_branches as retire

SHA = "a" * 40
ROW = {"branch":"experiment/old", "sha":SHA, "tag":"archive/retired-pr-7-" + SHA[:12],
       "pr":7, "reason":"rejected", "evidence":"PR #7", "run":"negative native run"}
REF = {"ref":"refs/heads/" + ROW["branch"], "object":{"sha":SHA,"type":"commit"}}
TAG = {"ref":"refs/tags/" + ROW["tag"], "object":{"sha":SHA,"type":"commit"}}
PR = {"number":7,"state":"closed","merged":False,"merged_at":None,
      "head":{"repo":{"full_name":retire.REPO},"ref":ROW["branch"],"sha":SHA}}
BRANCH = {"name":ROW["branch"],"protected":False,"commit":{"sha":SHA}}


class FakeGitHub:
    repo = retire.REPO
    def __init__(self):
        self.tag = None
        self.ref = REF.copy()
        self.pr = PR.copy()
        self.branch = BRANCH.copy()
        self.open = []
        self.calls = []
        self.after_archive = None
    def all_pages(self, path):
        return self.open
    def request(self, path, method="GET", payload=None):
        self.calls.append((path,method,payload))
        if method == "POST":
            assert path == "/git/refs" and payload == {"ref":TAG["ref"],"sha":SHA}
            self.tag = TAG.copy()
            if self.after_archive: self.after_archive(self)
            return self.tag
        if method == "DELETE":
            assert self.tag == TAG, "delete without archive"
            self.ref = None
            return None
        if path == "/pulls/7": return self.pr
        if path.startswith("/git/ref/tags/"): return self.tag
        if path.startswith("/git/ref/heads/"): return self.ref
        if path.startswith("/branches/"): return self.branch
        raise AssertionError(path)

class RetirementTests(unittest.TestCase):
    def test_dry_run_no_writes(self):
        g = FakeGitHub()
        self.assertIn("DRY RUN",retire.retire_one(g,ROW,False))
        self.assertTrue(all(m=="GET" for _,m,_ in g.calls))
    def test_archive_before_delete_and_idempotent(self):
        g=FakeGitHub()
        self.assertIn("RETIRED",retire.retire_one(g,ROW,True))
        writes=[m for _,m,_ in g.calls if m!="GET"]
        self.assertEqual(["POST","DELETE"],writes)
        self.assertIn("ALREADY RETIRED",retire.retire_one(g,ROW,True))
    def test_wrong_archive_fails_closed(self):
        g=FakeGitHub();g.tag={**TAG,"object":{"type":"commit","sha":"b"*40}}
        with self.assertRaisesRegex(RuntimeError,"collision"): retire.retire_one(g,ROW,True)
        self.assertNotIn("DELETE",[m for _,m,_ in g.calls])
    def test_missing_branch_no_archive_fails_closed(self):
        g=FakeGitHub();g.ref=None
        with self.assertRaisesRegex(RuntimeError,"missing branch"): retire.retire_one(g,ROW,True)
    def test_reopened_or_moved_or_protected_or_fork_skips(self):
        changes=[
            lambda g:g.pr.update(state="open"),
            lambda g:g.pr.update(merged=True),
            lambda g:g.pr.update(head={**PR["head"],"repo":{"full_name":"other/fork"}}),
            lambda g:g.branch.update(protected=True),
            lambda g:g.branch.update(commit={"sha":"b"*40}),
            lambda g:g.open.append({**PR,"state":"open"}),
        ]
        for change in changes:
            g=FakeGitHub();change(g)
            self.assertIn("SKIP",retire.retire_one(g,ROW,True))
            self.assertTrue(all(m=="GET" for _,m,_ in g.calls))
    def test_race_after_archive_keeps_branch(self):
        for change in [
            lambda g:g.pr.update(state="open"),
            lambda g:g.branch.update(commit={"sha":"b"*40}),
            lambda g:g.open.append({**PR,"state":"open"}),
        ]:
            g=FakeGitHub();g.after_archive=change
            self.assertIn("SKIP",retire.retire_one(g,ROW,True))
            self.assertEqual(TAG,g.tag)
            self.assertIsNotNone(g.ref)
            self.assertNotIn("DELETE",[m for _,m,_ in g.calls])
    def test_manifest_rejects_main_duplicates_wrong_tag(self):
        def check(rows): return retire.validate_records({"schema":1,"authorisation":"reviewed","retirements":rows})
        self.assertEqual([ROW],check([ROW]))
        for rows in [[ROW,ROW],[{**ROW,"branch":"main"}],[{**ROW,"tag":"archive/wrong"}],[{**ROW,"reason":""}]]:
            with self.assertRaises(ValueError): check(rows)

if __name__=="__main__":
    unittest.main()
