from array import array
import csv
import io
import itertools
from pathlib import Path
import shutil
import subprocess
import random
import sys
import tempfile
import unittest

from grid_delta import CachedGrid, early_exit, run


def oracle(bits, r):
    coordinates = [divmod(i, r) for i, bit in enumerate(bits) if bit]
    return sum(abs(a - c) + abs(b - d) == 1
               for (a, b), (c, d) in itertools.combinations(coordinates, 2))


class GridDeltaTests(unittest.TestCase):
    def test_all_states_and_edits_on_small_grids(self):
        for r in (1, 2, 3):
            for bits in itertools.product((0, 1), repeat=r * r):
                cache = CachedGrid(bits)
                self.assertEqual(cache.bad, oracle(bits, r))
                for i in range(r * r):
                    after = list(bits)
                    after[i] ^= 1
                    expected = oracle(after, r)
                    decision, checks = cache.flip(i)
                    self.assertEqual(cache.bad, expected)
                    self.assertEqual(decision, expected == 0)
                    self.assertEqual(early_exit(after, r)[0], decision)
                    self.assertLessEqual(checks, 4)
                    cache.flip(i)
                    self.assertEqual(cache.bad, oracle(bits, r))

    def test_long_mixed_edit_trace(self):
        rng = random.Random(70)
        bits = bytearray(64)
        cache = CachedGrid(bits)
        for _ in range(1500):
            i = rng.randrange(len(bits))
            bits[i] ^= 1
            cache.flip(i)
            self.assertEqual(cache.bad, oracle(bits, 8))

    def test_conflict_disappears_only_when_last_edge_is_removed(self):
        cache = CachedGrid([1] * 4)
        self.assertEqual(cache.bad, 4)
        self.assertEqual(cache.flip(0), (False, 2))
        self.assertEqual(cache.bad, 2)
        self.assertEqual(cache.flip(3), (True, 2))

    def test_input_ownership_and_invalid_edits(self):
        bits = bytearray([0] * 4)
        cache = CachedGrid(bits)
        cache.flip(0)
        self.assertEqual(bits, bytearray(4))
        for i in (-1, 4, True, 1.0):
            with self.assertRaises(ValueError):
                cache.flip(i)
        self.assertEqual(cache.flip(1), (False, 2))
        for bad in ([], [0, 1], [0, 1, 2, 0], [0.0]):
            with self.assertRaises(ValueError):
                CachedGrid(bad)

    def test_multibyte_buffers_and_single_pass_iterables(self):
        data = array("I", [1, 1, 1, 1])
        for bits in (data, memoryview(data), iter(data)):
            cache = CachedGrid(bits)
            self.assertEqual((cache.r, len(cache._bits), cache.bad), (2, 4, 4))
            self.assertEqual(cache.flip(0), (False, 2))
            self.assertEqual(cache.bad, 2)
            with self.assertRaises(ValueError):
                cache.flip(4)
        for value in (2, 256):
            with self.assertRaises(ValueError):
                CachedGrid(array("I", [value]))

    def test_every_three_by_three_edit_across_storage_formats(self):
        # Compare logical elements with a coordinate-pair oracle, independently
        # of the implementation's neighbor iteration and byte order.
        def variants(bits):
            yield bits
            yield bytearray(bits)
            yield (bit for bit in bits)
            for code in "BHIQ":
                data = array(code, bits)
                yield data
                yield memoryview(data)
            interleaved = array("I", (n for bit in bits for n in (bit, 9)))
            yield memoryview(interleaved)[::2]

        truth = {bits: oracle(bits, 3) for bits in itertools.product((0, 1), repeat=9)}
        degrees = (2, 3, 2, 3, 4, 3, 2, 3, 2)
        checked = 0
        for bits, initial in truth.items():
            for data in variants(bits):
                grid = CachedGrid(data)
                self.assertEqual(grid.bad, initial)
                self.assertEqual(len(grid._bits), 9)
                with self.assertRaises(ValueError):
                    grid.flip(9)
                for i, degree in enumerate(degrees):
                    after = bits[:i] + (1 - bits[i],) + bits[i + 1:]
                    self.assertEqual(grid.flip(i), (truth[after] == 0, degree))
                    self.assertEqual(grid.bad, truth[after])
                    self.assertEqual(grid.flip(i), (initial == 0, degree))
                    self.assertEqual(grid.bad, initial)
                    checked += 1
        self.assertEqual(checked, 55296)

    def test_cli_replay_matches_csv_and_manuscript(self):
        folder = Path(__file__).resolve().parent
        raw = subprocess.check_output([sys.executable, "grid_delta.py"], cwd=folder)
        # csv on Windows may translate stdout line endings.
        raw = raw.replace(b"\r\n", b"\n")
        self.assertEqual(raw, (folder / "results.csv").read_bytes().replace(b"\r\n", b"\n"))
        rows = list(csv.DictReader(io.StringIO(raw.decode("utf-8"))))
        labels = {"independent": "Independent-set edits",
                  "boundary": "Alternating validity",
                  "random": "Uniform selectors and flips"}
        expected = [(r, s, 2000, 20261130) for r in (8, 16, 32, 64) for s in labels]
        self.assertEqual([(int(row["side"]), row["scenario"], int(row["edits"]),
                           int(row["seed"])) for row in rows], expected)
        section = folder.parents[2] / "paper/sections/05c-grid-delta.tex"
        table = section.read_text(encoding="utf-8").split(r"\midrule", 1)[1]
        observed = table.split(r"\bottomrule", 1)[0].strip().splitlines()
        fields = ("accepted", "scan_edges", "early_edges", "cache_total_edges")
        projected = [" & ".join([labels[row["scenario"]]] +
                                [format(int(row[key]), ",") for key in fields]) + r" \\"
                     for row in rows if row["side"] == "64"]
        self.assertEqual(observed, projected)

    def test_write_refuses_modified_traces(self):
        with tempfile.TemporaryDirectory() as tmp:
            script = Path(tmp) / "grid_delta.py"
            target = script.with_name("results.csv")
            shutil.copyfile(Path(__file__).with_name("grid_delta.py"), script)
            target.write_bytes(b"unchanged")
            for option in ("--seed", "--sides", "--edits"):
                with self.subTest(option=option):
                    proc = subprocess.run(
                        [sys.executable, str(script), "--write", option, "1"],
                        text=True, capture_output=True, cwd=tmp,
                    )
                    self.assertEqual(proc.returncode, 2)
                    self.assertIn("--write requires the default workloads", proc.stderr)
                    self.assertEqual(target.read_bytes(), b"unchanged")

    def test_run_arguments_and_degenerate_side(self):
        for r, edits in ((0, 2), (-2, 2), (1, -1), (True, 2)):
            with self.assertRaises(ValueError):
                run(r, edits, 0, "random")
        stats = run(1, 5, 123, "boundary")
        self.assertEqual((stats["accepted"], stats["ties"], stats["cache_total_edges"]),
                         (5, 5, 0))

    def test_workload_accounting(self):
        for name in ("independent", "boundary", "random"):
            stats = run(8, 40, 20261130, name)
            self.assertEqual(stats, run(8, 40, 20261130, name))
            self.assertEqual(stats["scan_edges"], 40 * 112)
            self.assertEqual(stats["cache_total_edges"],
                             112 + stats["cache_update_edges"])
            self.assertEqual(sum(stats[key] for key in
                                 ("cache_wins", "early_wins", "ties")), 40)
            self.assertLessEqual(stats["early_edges"], stats["scan_edges"])
            if name == "independent":
                self.assertEqual(stats["accepted"], 40)
                self.assertEqual(stats["early_edges"], stats["scan_edges"])
            elif name == "boundary":
                self.assertEqual(stats["accepted"], 20)


if __name__ == "__main__":
    unittest.main()
