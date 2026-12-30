"""State format, validation and replay without a hidden side channel."""

import unittest
from array import array

import packed_grid as P


class PackedStateTests(unittest.TestCase):
    def test_initialization_domain(self):
        for side in (True, 0, -1, 2.0):
            with self.assertRaises(ValueError):
                P.zeros(side)
        for bits in ((0, 0, 0), (0, 0, 0, 0, 1), (1, 0, 2, 0), (0, 0, 0.0, 0), (0, "0", 0, 0)):
            with self.assertRaises(ValueError):
                P.initialize(2, bits)

    def test_invalid_storage_and_addresses_leave_state_alone(self):
        # A multibyte view can have exactly the expected element count
        # while occupying a different number of bytes.
        for side in (3, 306):
            data = P.zeros(side)
            before = bytes(data)
            for index in (-1, side * side, True, 0.0):
                with self.assertRaises(ValueError):
                    P.flip(side, data, index)
                self.assertEqual(bytes(data), before)
            wide = array("I", list(data))
            self.assertEqual(len(wide), len(data))
            self.assertGreater(wide.itemsize, 1)
            for raw in (wide, memoryview(wide), list(data)):
                with self.assertRaises(TypeError):
                    P.flip(side, raw, 0)
                with self.assertRaises(TypeError):
                    P.witness(side, raw)
            with self.assertRaises(TypeError):
                P.flip(side, before, 0)
            for other in (data[:-1], data + b"\x00"):
                with self.assertRaises(ValueError):
                    P.flip(side, other, 0)
                with self.assertRaises(ValueError):
                    P.witness(side, other)

    def test_every_padding_pattern_survives_restarts(self):
        for side in (2, 3, 306, 307, 684, 685):
            m = side * side
            pad = (-m - 1) % 8
            for bits in range(1 << pad):
                data = P.zeros(side)
                data[-1] |= bits << (8 - pad)
                for index, ok in ((0, True), (1, False), (0, True), (1, True)):
                    data = bytearray(bytes(data))
                    self.assertEqual(P.flip(side, data, index), ok)
                    self.assertEqual(P.witness(side, bytes(data)), None if ok else (0, 1))
                    self.assertEqual(data[-1] >> (8 - pad), bits)

    def test_raw_and_recoded_boundary(self):
        self.assertEqual(P.Layout(305).d, 0)
        self.assertEqual(P.Layout(306).d, 1)
        for side in (305, 306):
            last = side * side - 1
            data = P.initialize(side, (i >= last - 1 for i in range(last + 1)))
            self.assertEqual(P.witness(side, data), (last - 1, last))
            self.assertTrue(P.flip(side, data, last))
            self.assertIsNone(P.witness(side, data))
