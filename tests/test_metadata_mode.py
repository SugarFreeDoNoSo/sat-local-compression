"""The metadata checker must not report success after Python removes assertions."""

import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest


class MetadataModeTests(unittest.TestCase):
    def test_optimized_mode_is_rejected(self):
        root = Path(__file__).resolve().parents[1]
        result = subprocess.run(
            [sys.executable, "-O", "scripts/check_research.py"],
            cwd=root, capture_output=True, text=True,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("assertions", result.stderr)
        self.assertNotIn("metadata verified", result.stdout)

    def test_unreviewed_proof_cannot_be_promoted_by_metadata_alone(self):
        root = Path(__file__).resolve().parents[1]
        with tempfile.TemporaryDirectory() as temp:
            copy = Path(temp)
            (copy / "scripts").mkdir()
            (copy / "research").mkdir()
            shutil.copyfile(root / "scripts/check_research.py", copy / "scripts/check_research.py")
            shutil.copytree(root / "paper", copy / "paper")
            register = json.loads((root / "research/claims.json").read_text(encoding="utf-8"))
            proposal = next(c for c in register["claims"] if c["id"] == "D01")
            self.assertEqual(proposal["status"], "proof-in-review")
            proposal["status"] = "expository-proved"
            (copy / "research/claims.json").write_text(json.dumps(register), encoding="utf-8")
            result = subprocess.run(
                [sys.executable, "scripts/check_research.py"],
                cwd=copy, capture_output=True, text=True,
            )
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("Proposal status mismatch: D01", result.stderr)
