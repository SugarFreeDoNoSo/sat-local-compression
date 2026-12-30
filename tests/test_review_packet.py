"""Regression checks for review-request integrity, not mathematical truth."""

import copy
from contextlib import redirect_stderr, redirect_stdout
import hashlib
import io
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from scripts import check_review_packet as checker
from scripts.check_review_packet import ROOT, MANIFEST, DOCUMENT, render, validate


@unittest.skipUnless(shutil.which("git"), "history checks require Git")
class GitSourceTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.git("init", "-q", "-b", "test")
        self.source = self.root / "paper" / "main.tex"
        self.source.parent.mkdir()
        self.source.write_bytes(b"original\n")
        self.packet = {
            "source_revision": self.commit(),
            "source_sha256": {"paper/main.tex": hashlib.sha256(b"original\n").hexdigest()},
        }

    def git(self, *args):
        return subprocess.check_output(
            ["git", "-C", str(self.root), "-c", "user.name=Fixture",
             "-c", "user.email=fixture@example.invalid", "-c", "commit.gpgsign=false",
             "-c", "core.autocrlf=false", *args],
        ).decode().strip()

    def commit(self):
        self.git("add", ".")
        self.git("commit", "-q", "-m", "Fixture")
        return self.git("rev-parse", "HEAD")

    def test_accepts_unrelated_files_and_review_only_commit(self):
        (self.root / "notes").write_bytes(b"unscoped")
        self.commit()
        checker.verify_git(self.root, self.packet)

    def test_rejects_wrong_or_missing_revision(self):
        self.packet["source_revision"] = "0" * 40
        with self.assertRaisesRegex(ValueError, "Cannot verify Git"):
            checker.verify_git(self.root, self.packet)
        self.packet["source_revision"] = self.git("rev-parse", "HEAD^{tree}")
        with self.assertRaisesRegex(ValueError, "does not identify a commit"):
            checker.verify_git(self.root, self.packet)

    def test_rejects_matching_blobs_on_an_unrelated_branch(self):
        self.git("switch", "--quiet", "--orphan", "unrelated")
        self.source.parent.mkdir(exist_ok=True)
        self.source.write_bytes(b"original\n")
        (self.root / "other").write_bytes(b"second root")
        self.commit()
        with self.assertRaisesRegex(ValueError, "Cannot verify Git"):
            checker.verify_git(self.root, self.packet)

    def test_rejects_changed_blob_in_source_or_head(self):
        self.source.write_bytes(b"other\n")
        other = self.commit()
        self.source.write_bytes(b"original\n")
        with self.assertRaisesRegex(ValueError, "Source mismatch at HEAD"):
            checker.verify_git(self.root, self.packet)
        self.commit()
        self.packet["source_revision"] = other
        with self.assertRaisesRegex(ValueError, "Source mismatch at " + other):
            checker.verify_git(self.root, self.packet)

    def test_scoped_paths_are_checked_in_both_trees(self):
        extra = self.root / "paper" / "extra.tex"
        extra.write_bytes(b"extra")
        self.packet["source_revision"] = self.commit()
        extra.unlink()
        self.commit()
        with self.assertRaisesRegex(ValueError, "Unpinned technical source"):
            checker.verify_git(self.root, self.packet)
        self.packet["source_revision"] = self.git("rev-parse", "HEAD")
        self.source.unlink()
        self.commit()
        with self.assertRaisesRegex(ValueError, "Missing technical source at HEAD"):
            checker.verify_git(self.root, self.packet)


class ReviewPacketTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.root = Path(self.directory.name)
        self.packet = json.loads((ROOT / MANIFEST).read_text(encoding="utf-8"))
        self.register = json.loads((ROOT / "research/claims.json").read_text(encoding="utf-8"))
        for name in self.packet["source_sha256"]:
            target = self.root / name
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / name, target)

    def check(self):
        validate(self.root, self.packet, self.register)

    def test_current_snapshot_and_generated_document(self):
        self.check()
        self.assertEqual(render(self.packet, self.register),
                         (ROOT / DOCUMENT).read_text(encoding="utf-8"))

    def test_missing_claim_coverage(self):
        self.packet["review_units"][0]["claim_ids"].remove("T01")
        with self.assertRaisesRegex(ValueError, "cover every claim"):
            self.check()

    def test_duplicate_claim_coverage(self):
        self.packet["review_units"][1]["claim_ids"].append("T01")
        with self.assertRaisesRegex(ValueError, "Duplicate review claim"):
            self.check()

    def test_unknown_claim(self):
        self.packet["review_units"][0]["claim_ids"][0] = "UNKNOWN"
        with self.assertRaisesRegex(ValueError, "cover every claim"):
            self.check()

    def test_changed_source(self):
        (self.root / "paper/sections/02-model.tex").write_text("changed", encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "Source changed"):
            self.check()

    def test_missing_source(self):
        (self.root / "formal/AxiomAudit.lean").unlink()
        with self.assertRaisesRegex(ValueError, "Snapshot file set changed"):
            self.check()

    def test_added_source(self):
        (self.root / "paper/sections/new.tex").write_text("new claim", encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "Snapshot file set changed"):
            self.check()

    def test_unpinned_reading_source(self):
        self.packet["review_units"][0]["sources"].append("missing.md")
        with self.assertRaisesRegex(ValueError, "Unpinned reading source"):
            self.check()

    def test_empty_question(self):
        self.packet["review_units"][0]["questions"].append(" ")
        with self.assertRaisesRegex(ValueError, "Empty review question"):
            self.check()

    def test_duplicate_unit(self):
        self.packet["review_units"].append(copy.deepcopy(self.packet["review_units"][0]))
        with self.assertRaisesRegex(ValueError, "Duplicate review-unit"):
            self.check()

    def test_short_revision_and_false_certification(self):
        revision = self.packet["source_revision"]
        self.packet["source_revision"] = revision[:7]
        with self.assertRaisesRegex(ValueError, "full commit SHA"):
            self.check()
        self.packet["source_revision"] = revision
        self.packet["kind"] = "review-complete"
        with self.assertRaisesRegex(ValueError, "remain a review request"):
            self.check()

    def test_symlink_cannot_escape_checkout(self):
        path = self.root / "paper/sections/02-model.tex"
        path.unlink()
        path.symlink_to(ROOT / "paper/sections/02-model.tex")
        with self.assertRaisesRegex(ValueError, "escapes the checkout"):
            self.check()

    def test_integrated_scope_and_nonrecursive_technical_pins(self):
        paths = set(self.packet["source_sha256"])
        for name in (
            "formal/ResidualWidths/Disjointness.lean",
            "experiments/graph_signatures.py", "experiments/matching_certificates.py",
            "tests/test_graph_signatures.py", "tests/test_matching_certificates.py",
            "tests/test_formal_audit.py", "docs/w04-transfer-audit.md",
            "docs/wave-07-graph-signatures.md", "docs/wave-08-matching-certificates.md",
        ):
            self.assertIn(name, paths)
        for name in (MANIFEST, DOCUMENT, "scripts/check_review_packet.py",
                     "tests/test_review_packet.py", "docs/w06-publication-preparation.md"):
            self.assertNotIn(name, paths)
        covered = [claim for unit in self.packet["review_units"] for claim in unit["claim_ids"]]
        self.assertEqual(set(covered), {claim["id"] for claim in self.register["claims"]})
        self.assertEqual(len(covered), len(set(covered)))
        self.assertTrue({"L04", "L05", "E03"}.issubset(covered))

    def test_missing_graph_signature_claim_coverage(self):
        self.packet["review_units"] = [unit for unit in self.packet["review_units"]
                                       if "L04" not in unit["claim_ids"]]
        with self.assertRaisesRegex(ValueError, "cover every claim"):
            self.check()

    def test_formal_evidence_is_labeled_by_claim(self):
        document = render(self.packet, self.register)
        for claim_id in ("L02", "P03", "D01"):
            line = next(line for line in document.splitlines() if line.startswith(f"- **{claim_id}**"))
            self.assertIn(f"separate Lean evidence for {claim_id}", line)
        for claim_id in ("D02", "D03", "S01", "L04", "G01", "G02"):
            line = next(line for line in document.splitlines() if line.startswith(f"- **{claim_id}**"))
            self.assertIn(f"partial Lean evidence for {claim_id}", line)
            self.assertNotIn("separate Lean evidence", line)
        line = next(line for line in document.splitlines() if line.startswith("- **L05**"))
        self.assertNotIn("Lean evidence", line)
        self.assertIn("P04, L03/P05, L05, T01, and Q01 are not thereby formalized", document)

    def test_counting_direction_and_no_inferred_release_identity(self):
        document = render(self.packet, self.register)
        self.assertIn("each time-valid description determining at most one total answer table", document)
        self.assertNotIn("/releases/download/", document)
        self.assertIn("No existing", document)
        self.assertIn("Release or PDF identity is inferred", document)

    def run_cli(self, arguments):
        (self.root / MANIFEST).write_text(json.dumps(self.packet), encoding="utf-8")
        document = self.root / DOCUMENT
        document.parent.mkdir(parents=True, exist_ok=True)
        output = io.StringIO()
        with patch.object(checker, "ROOT", self.root), redirect_stdout(output), redirect_stderr(output):
            result = checker.main(arguments)
        return result, output.getvalue()

    def test_cli_rejects_stale_document(self):
        (self.root / DOCUMENT).write_text("stale", encoding="utf-8")
        result, output = self.run_cli([])
        self.assertEqual(result, 1)
        self.assertIn("Review document is stale", output)

    def test_cli_write_regenerates_document_without_changing_pins(self):
        before = copy.deepcopy(self.packet)
        result, _ = self.run_cli(["--write"])
        self.assertEqual(result, 0)
        self.assertEqual((self.root / DOCUMENT).read_text(encoding="utf-8"),
                         render(self.packet, self.register))
        self.assertEqual(json.loads((self.root / MANIFEST).read_text(encoding="utf-8")), before)

    def test_cli_write_refuses_source_drift(self):
        (self.root / "paper/main.tex").write_text("changed", encoding="utf-8")
        result, output = self.run_cli(["--write"])
        self.assertEqual(result, 1)
        self.assertIn("Source changed", output)
        self.assertFalse((self.root / DOCUMENT).exists())


if __name__ == "__main__":
    unittest.main()
