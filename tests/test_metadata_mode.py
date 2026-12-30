"""The metadata checker must not report success after Python removes assertions."""

from pathlib import Path
import subprocess
import sys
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
