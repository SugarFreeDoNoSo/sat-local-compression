#!/usr/bin/env python3
"""An m+1 logical-bit post-flip evaluator for an externally sized square grid.

The persistent argument is a packed bytearray only. All layout data are
functions of the fixed side. The Python program simulates operations on
O(log m)-bit words and does not make a CPython latency claim. The final
byte may have up to seven ignored padding bits. No hidden index or counter.
"""

if not __debug__:
    raise SystemExit("Enable assertions")

# The following circuit is constant. Each lane contains three adjacent pairs.
# There are exactly 27 patterns in which none of these pairs is 11.
PATTERNS = tuple(x for x in range(64) if not x & (x >> 1) & 0b010101)
assert len(PATTERNS) == 27


def mask(n):
    return (1 << n) - 1


def get(raw, pos, n):
    a, off = divmod(pos, 8)
    return (int.from_bytes(raw[a : (pos + n + 7) // 8], "little") >> off) & mask(n)


def put(raw, pos, n, x):
    assert 0 <= x < (1 << n)
    a, off = divmod(pos, 8)
    b = (pos + n + 7) // 8
    old = int.from_bytes(raw[a:b], "little")
    value = (old & ~(mask(n) << off)) | (x << off)
    raw[a:b] = value.to_bytes(b - a, "little")


def transcode(raw, b, pack):
    # Six input planes of width 3b become five planes of the same width.
    # In the compact format the low 3b bits are available as metadata.
    q = 3 * b
    M = mask(q)
    lanes = [(raw >> (q * i)) & M for i in range(0 if pack else 1, 6)]
    out = raw & ~mask(6 * q)
    covered = 0
    for idx, x in enumerate(PATTERNS):
        match = x if pack else idx
        live = M
        for j, group in enumerate(lanes):
            live &= group if (match >> j) & 1 else ~group
        if not live:
            continue
        covered |= live
        value = idx if pack else x
        for j in range(5 if pack else 6):
            if (value >> j) & 1:
                out |= live << ((j + int(pack)) * q)
    assert covered == M
    return out


class Layout:
    """Constant-size temporary information computed anew from r at every call."""

    __slots__ = ("r", "b", "q", "B", "d", "N")

    def __init__(self, r):
        if type(r) is not int or r < 1:
            raise ValueError("invalid side")
        self.r = r
        self.b = (r * r).bit_length()
        self.q = 3 * self.b
        self.B = 6 * self.q
        self.d = r // self.B
        self.N = r * self.d
        assert self.N < 1 << self.b

    def loc(self, i):
        assert 1 <= i <= self.N
        row, col = divmod(i - 1, self.d)
        return 1 + row * self.r + col * self.B, (
            self.B if col + 1 < self.d else self.r - col * self.B
        )

    def coordinate(self, v):
        row, col = divmod(v, self.r)
        c = min(col // self.B, self.d - 1)
        a = col - c * self.B
        if a < self.B:
            lane, plane = divmod(a, 6)
            a = plane * self.q + lane
        return 1 + row * self.d + c, a

    def barrier(self, data):
        if get(data, 0, 1):
            return 0
        k = get(data, 1 + self.b, self.b)
        assert 1 <= k <= self.N
        return k

    def header(self, data, i):
        return get(data, self.loc(i)[0], self.b)

    def mate(self, data, i, k):
        p = self.header(data, i)
        if i <= k:
            assert p == 0 or (k < p <= self.N and self.header(data, p) == i)
            return p
        if 1 <= p <= k and self.header(data, p) == i:
            return p
        return 0

    def read(self, data, i, k):
        raw = get(data, *self.loc(i))
        j = self.mate(data, i, k)
        if (i <= k) == (j == 0):
            return transcode(raw, self.b, False), True
        if not j:
            return raw, False
        displaced = get(data, self.loc(j)[0] + self.b, 2 * self.b)
        return (raw & ~mask(2 * self.b)) | displaced, False

    def valid(self, i, value, right, below):
        if value & below:
            return False
        if right & 1 and (value >> (self.loc(i)[1] - 1)) & 1:
            return False
        # Within-lane edges, then lane boundaries, then the raw tail.
        q = self.q
        if value & (value >> q) & mask(5 * q):
            return False
        if (value >> (5 * q)) & (value >> 1) & mask(q - 1):
            return False
        tail = value >> (self.B - 1)
        return not (tail & (tail >> 1))

    def rewrite(self, data, k, old, diff, stats):
        # 'old' and 'diff' record (logical bit planes, good status).
        # 'diff' includes all changed values or statuses, at most 3 cells.
        K = k + sum(int(g) - int(old(i)[1]) for i, (_, g) in diff.items())
        assert 0 <= K <= self.N
        crossed = set(range(min(k, K) + 1, max(k, K) + 1))
        base = set(diff) | crossed | {1}
        T = base | {j for i in base if (j := self.mate(data, i, k))}
        assert len(diff) <= 3 and len(T) <= 14
        # Materialize only the constant-size set T before changing a bit.
        new = {i: (diff[i] if i in diff else old(i)) for i in T}
        lhs = sorted(i for i in T if i <= K and not new[i][1])
        rhs = sorted(i for i in T if i > K and new[i][1])
        assert len(lhs) == len(rhs)
        mate = dict(zip(lhs, rhs))
        mate.update(zip(rhs, lhs))
        for i in T:
            v, good = new[i]
            z = transcode(v, self.b, True) if good else v
            if i <= K:
                z = (z & ~mask(2 * self.b)) | mate.get(i, 0)
                if i == 1:
                    z |= K << self.b
            elif good:
                j = mate[i]
                z |= j | ((new[j][0] & mask(2 * self.b)) << self.b)
            put(data, *self.loc(i), z)
        put(data, 0, 1, int(K == 0))
        assert self.barrier(data) == K
        if stats is not None:
            stats["max_cells_rewritten"] = max(stats["max_cells_rewritten"], len(T))
            stats["barrier_moves"][K - k + 3] += 1
            stats["entered_zero"] += int(K == 0 < k)
            stats["left_zero"] += int(k == 0 < K)
            stats["matched_updates"] += int(bool(lhs))
        return K == self.N


def zeros(r):
    L = Layout(r)
    data = bytearray((1 + r * r + 7) // 8)
    # The ternary-pair code of the all-zero lane is 0.
    if L.d:
        put(data, 1 + L.b, L.b, L.N)
    return data


def initialize(r, bits):
    data = zeros(r)
    small = not Layout(r).d
    n = 0
    for n, x in enumerate(bits, 1):
        if n > r * r or type(x) not in (int, bool) or x not in (0, 1):
            raise ValueError("invalid input")
        if x:
            if small:
                put(data, n, 1, 1)
            else:
                flip(r, data, n - 1)
    if n != r * r:
        raise ValueError("invalid length")
    return data


def flip(r, data, v, stats=None):
    """Update a valid state from zeros/initialize in place. Optional test statistics never determine an answer or state transition."""
    L = Layout(r)
    if type(data) is not bytearray:
        raise TypeError("expected the packed bytearray returned by initialize or zeros")
    if len(data) != (r * r + 8) // 8 or type(v) is not int or not 0 <= v < r * r:
        raise ValueError("invalid state length or flip index")
    if not L.d:
        # Only finitely many small sides satisfy r < 18 bitlength(r^2).
        put(data, 1 + v, 1, 1 - get(data, 1 + v, 1))
        for j in range(r * r):
            if get(data, 1 + j, 1) and (
                (j % r + 1 < r and get(data, 2 + j, 1))
                or (j + r < r * r and get(data, 1 + j + r, 1))
            ):
                return False
        return True
    k = L.barrier(data)
    i, bit = L.coordinate(v)
    cache = {}

    def old(j):
        if j not in cache:
            cache[j] = L.read(data, j, k)
        return cache[j]

    def val(j):
        return old(j)[0] ^ ((1 << bit) if j == i else 0)

    affected = {i}
    if i > L.d:
        affected.add(i - L.d)
    if (i - 1) % L.d:
        affected.add(i - 1)
    diff = {}
    for j in affected:
        right = val(j + 1) if j % L.d else 0
        below = val(j + L.d) if j + L.d <= L.N else 0
        value = val(j)
        diff[j] = (value, L.valid(j, value, right, below))
    return L.rewrite(data, k, old, diff, stats)


def witness(r, data):
    """Return an occupied edge or None, reconstructed solely from the live bytes."""
    L = Layout(r)
    if type(data) not in (bytes, bytearray):
        raise TypeError("expected byte storage")
    if len(data) != (r * r + 8) // 8:
        raise ValueError("invalid state length")
    if not L.d:
        for j in range(r * r):
            if get(data, 1 + j, 1):
                if j % r + 1 < r and get(data, 2 + j, 1):
                    return j, j + 1
                if j + r < r * r and get(data, 1 + j + r, 1):
                    return j, j + r
        return None
    k = L.barrier(data)
    if k == L.N:
        return None
    i = L.mate(data, k + 1, k) or k + 1
    v, good = L.read(data, i, k)
    assert not good
    start, width = L.loc(i)
    base = start - 1

    def first(z):
        return (z & -z).bit_length() - 1

    def original(z):
        pos = first(z)
        if pos >= L.B:
            return pos
        plane, lane = divmod(pos, L.q)
        return 6 * lane + plane

    if i + L.d <= L.N:
        below = L.read(data, i + L.d, k)[0]
        if v & below:
            x = base + original(v & below)
            return x, x + r
    if i % L.d and v >> (width - 1) & 1 and L.read(data, i + 1, k)[0] & 1:
        return base + width - 1, base + width
    vertical_plane = v & (v >> L.q) & mask(5 * L.q)
    if vertical_plane:
        x = base + original(vertical_plane)
        return x, x + 1
    crossing = (v >> (5 * L.q)) & (v >> 1) & mask(L.q - 1)
    if crossing:
        x = base + 6 * first(crossing) + 5
        return x, x + 1
    tail = v >> (L.B - 1)
    assert tail & (tail >> 1)
    x = base + L.B - 1 + first(tail & (tail >> 1))
    return x, x + 1
