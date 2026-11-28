"""Regression coverage for non-blocking advisory and lossless rollover."""
import hashlib
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import handover_checkpoint as h


class HandoverCheckpointTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.active = self.root / h.ACTIVE
        self.active.parent.mkdir(parents=True)
    def test_advisory_boundary_and_oversized_nonmutating(self):
        for size, prefix in [(7999,"OK"),(8000,"ADVISORY"),(12000,"ADVISORY"),(12001,"ADVISORY"),(1000000,"ADVISORY")]:
            with self.subTest(size=size):
                old = b"A" * size
                self.active.write_bytes(old)
                self.assertTrue(h.advisory(self.root).startswith(prefix))
                self.assertEqual(old,self.active.read_bytes())
        self.active.unlink()
        self.assertTrue(h.advisory(self.root).startswith("INFO"))
    def test_rollover_preserves_full_utf8_crlf_history_and_link(self):
        old = ("# Older checkpoint\r\nRage → 30\r\n" * 600).encode("utf-8")
        self.active.write_bytes(old)
        archive,size = h.rollover(self.root,b"# Active\nPending PR #143; preserve rollback.\n")
        self.assertEqual(archive.read_bytes(),old)
        self.assertIn(hashlib.sha256(old).hexdigest(),archive.name)
        self.assertIn(archive.name,self.active.read_text())
        self.assertEqual(size,self.active.stat().st_size)
        self.assertLess(size,h.TARGET)
    def test_reuse_identical_archive_never_overwrites(self):
        old=b"# History\n"
        self.active.write_bytes(old)
        archive,_=h.rollover(self.root,b"# First")
        self.active.write_bytes(old)
        same,_=h.rollover(self.root,b"# Second")
        self.assertEqual(archive,same)
        self.assertEqual(old,archive.read_bytes())
    def test_collision_keeps_original(self):
        old=b"# History\n"
        self.active.write_bytes(old)
        archive=self.active.with_name("CONTINUATION_HANDOVER_ARCHIVE_"+hashlib.sha256(old).hexdigest()+".md")
        archive.write_bytes(b"wrong")
        with self.assertRaisesRegex(ValueError,"collision"):
            h.rollover(self.root,b"# New")
        self.assertEqual(old,self.active.read_bytes())
        self.assertEqual(b"wrong",archive.read_bytes())
    def test_invalid_or_large_replacement_keeps_original(self):
        old=b"# Original\n"
        self.active.write_bytes(old)
        for new in [b"",b"no heading",b"\xff",b"# Large\n"+b"A"*8000]:
            with self.subTest(new=new[:20]):
                with self.assertRaises(ValueError): h.rollover(self.root,new)
                self.assertEqual(old,self.active.read_bytes())
                self.assertEqual([self.active],list(self.active.parent.iterdir()))

if __name__=="__main__":
    unittest.main()
