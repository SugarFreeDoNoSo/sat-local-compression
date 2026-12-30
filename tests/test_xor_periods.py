"""Exercise explicit post-flip witnesses independently of the period test."""

from itertools import combinations
import unittest

from experiments.xor_periods import graphs, separator


class PeriodTests(unittest.TestCase):
    def test_all_initial_pairs_through_four_vertices(self):
        for m in range(5):
            for edges in graphs(m):
                endpoints = [tuple(i for i in range(m) if edge >> i & 1) for edge in edges]
                active = {v for pair in endpoints for v in pair}

                def answer(mask):
                    values = [(mask >> v) & 1 for v in range(m)]
                    return all(not (values[u] and values[v]) for u, v in endpoints)

                for x, y in combinations(range(1 << m), 2):
                    edits = separator(edges, x, y)
                    if not any(((x ^ y) >> v) & 1 for v in active):
                        self.assertIsNone(edits)
                        continue
                    self.assertTrue(edits)
                    self.assertLessEqual(len(edits), max(2, m))
                    a, b = x, y
                    for v in edits:
                        self.assertIn(v, range(m))
                        a ^= 1 << v
                        b ^= 1 << v
                    self.assertNotEqual(answer(a), answer(b))

    def test_double_flip_and_isolates(self):
        self.assertEqual(separator((3,), 0, 3), [0, 0])
        self.assertIsNone(separator((3,), 0, 4))
        self.assertIsNone(separator((), 0, 0))

    def test_relevance_alone_fails_for_parity(self):
        # Each coordinate matters but flipping both preserves every answer.
        parity = [x.bit_count() % 2 for x in range(4)]
        self.assertNotEqual(parity[0], parity[1])
        self.assertNotEqual(parity[0], parity[2])
        self.assertTrue(all(parity[x] == parity[x ^ 3] for x in range(4)))
