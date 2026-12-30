// Exact width decision for square grid cuts by threshold reachability.
// Only the eight symmetries of a square are used to merge equivalent cuts.
// C++17. Independent of the Python optimizer. Supports deliberately bounded sizes 2 through 7.
#include <algorithm>
#include <array>
#include <cassert>
#include <charconv>
#include <cstdint>
#include <cstdlib>
#include <string_view>
#ifdef NDEBUG
#error Enable assertions
#endif
#include <iostream>
#include <unordered_set>
#include <vector>
using Bits = std::uint64_t;
using std::cout;
struct Grid {
    int r, n;
    Bits full;
    std::array<Bits, 49> adj{};
    std::array<std::array<std::array<Bits, 256>, 7>, 8> lut{};
    std::array<Bits, 100> seen{};
    int count = 0;
    int cap = 0;
    explicit Grid(int side) : r(side), n(side * side), full((Bits(1) << n) - 1) {
        for (int i = 0; i < n; i++)
            for (int j = 0; j < n; j++)
                if (std::abs(i / r - j / r) + std::abs(i % r - j % r) == 1)
                    adj[i] |= Bits(1) << j;
        for (int g = 0; g < 8; g++)
            for (int i = 0; i < n; i++) {
                int a = i / r, b = i % r;
                if (g & 4)
                    std::swap(a, b);
                if (g & 2)
                    a = r - 1 - a;
                if (g & 1)
                    b = r - 1 - b;
                for (int z = 0; z < 256; z++)
                    if (z & (1 << (i % 8)))
                        lut[g][i / 8][z] |= Bits(1) << (r * a + b);
            }
    }
    Bits canonical(Bits x) const {
        Bits best = x;
        for (int g = 1; g < 8; g++) {
            Bits z = 0, s = x;
            for (int j = 0; s; j++, s >>= 8)
                z |= lut[g][j][s & 255];
            best = std::min(best, z);
        }
        return best;
    }
    // Every independent subset of the prefix frontier is itself a legal
    // prefix. Vertices not incident to the suffix can be left at zero.
    void enumerate(Bits left, Bits unread, Bits forbidden) {
        // Record now, then branch on the least next selected vertex.
        bool fresh = true;
        for (int j = 0; j < count; j++)
            if (seen[j] == forbidden) {
                fresh = false;
                break;
            }
        if (fresh) {
            assert(count < int(seen.size()));
            seen[count++] = forbidden;
        }
        while (left && count <= cap) {
            int v = __builtin_ctzll(left);
            left &= left - 1;
            Bits joined = forbidden | (adj[v] & unread);
            // If nothing is added, leaving v unselected gives the same
            // signature and at least the same remaining legal choices.
            if (joined != forbidden)
                enumerate(left & ~adj[v], unread, joined);
        }
    }
    int width(Bits s, int limit) {
        bool dead = false;
        Bits frontier = 0;
        for (Bits b = s; b; b &= b - 1) {
            int v = __builtin_ctzll(b);
            if (adj[v] & s)
                dead = true;
            if (adj[v] & ~s)
                frontier |= Bits(1) << v;
        }
        cap = limit - dead;
        count = 0;
        enumerate(frontier, full ^ s, 0);
        return count + dead; // Exact up to limit, otherwise greater than limit.
    }
    void solve() {
        int a = 1, b = 2;
        for (int i = 2; i <= r; i++) {
            int c = a + b;
            a = b;
            b = c;
        }
        int row = 0;
        for (int k = 0; k <= n; k++)
            row = std::max(row, width((Bits(1) << k) - 1, b + 1));
        assert(row == b + 1);
        std::unordered_set<Bits> level{0};
        cout << "side=" << r << " row_major=" << row << " threshold=" << b << " orbits=1";
        for (int k = 1; k <= n; k++) {
            std::unordered_set<Bits> next;
            for (Bits s : level)
                for (Bits v = full ^ s; v; v &= v - 1) {
                    Bits u = s | (v & -v);
                    next.insert(canonical(u));
                }
            level.clear();
            for (Bits x : next)
                if (width(x, b) <= b)
                    level.insert(x);
            cout << "," << level.size() << std::flush;
            if (level.empty()) {
                cout << " blocked_layer=" << k << " optimum=" << row << "\n";
                return;
            }
        }
        cout << " feasible_at_threshold=true upper=" << b << "\n";
    }
};
int side_length(std::string_view s) {
    int result = 0;
    auto status = std::from_chars(s.data(), s.data() + s.size(), result);
    if (status.ec != std::errc{} || status.ptr != s.data() + s.size())
        return 0;
    return result;
}
int main(int argc, char **argv) {
    if (argc > 3)
        return 2;
    int lo = argc > 1 ? side_length(argv[1]) : 2, hi = argc > 2 ? side_length(argv[2]) : 6;
    if (lo < 2 || hi > 7 || lo > hi)
        return 2;
    for (int r = lo; r <= hi; r++)
        Grid(r).solve();
}
