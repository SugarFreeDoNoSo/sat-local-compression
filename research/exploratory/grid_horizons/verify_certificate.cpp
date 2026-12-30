// Checker independent of the forward computation in sandwich.cpp.
// Inputs are text lists of normalized boundary values and integer potentials.
// A certificate need not contain only reachable states. The checker verifies
// closure from the zero state and every one-step potential inequality.
#include <algorithm>
#include <array>
#include <cassert>
#include <cstdint>
#include <fstream>
#include <iostream>
#include <string>
#include <unordered_map>
#include <vector>
#ifdef NDEBUG
#error Enable assertions.
#endif
using Int = std::int64_t;
using Six = std::array<Int, 6>;
constexpr Int unit = Int(1) << 32;
struct Result {
    int width;
    Six bounds;
};
Result check(const char *filename) {
    std::ifstream in(filename);
    assert(in);
    int w, n, k;
    Int q;
    in >> w >> n >> k >> q;
    assert(in && w >= 2 && w <= 11 && 0 < n && n <= 100000 && q == unit);
    Six claim{};
    for (auto &z : claim) {
        in >> z;
        assert(in && z >= 0 && z <= 2 * w * unit);
    }
    const int R = 1 << w;
    // All legal last-row choices compatible with the given available mask.
    std::vector<int> sparse, number(R, -1), pop;
    for (int p = 0; p < R; p++) {
        bool ok = true;
        int size = 0;
        for (int j = 0; j < w; j++)
            if ((p >> j) & 1) {
                ++size;
                if ((p >> (j + 1)) & 1)
                    ok = false;
            }
        if (ok) {
            number[p] = int(sparse.size());
            sparse.push_back(p);
            pop.push_back(size);
        }
    }
    assert(int(sparse.size()) == k);
    std::vector<std::vector<int>> choices(R);
    for (int b = 0; b < R; b++)
        for (int a = b;; a = (a - 1) & b) {
            if (number[a] != -1)
                choices[b].push_back(number[a]);
            if (a == 0)
                break;
        }
    std::unordered_map<std::string, int> by_key;
    std::vector<std::string> key(n);
    std::vector<Six> potential(n);
    for (int i = 0; i < n; i++) {
        in >> key[i];
        assert(in && int(key[i].size()) == k);
        for (int j = 0; j < k; j++)
            assert(key[i][j] >= '0' && key[i][j] - '0' <= pop[j]);
        bool fresh = by_key.emplace(key[i], i).second;
        assert(fresh);
        for (auto &z : potential[i]) {
            in >> z;
            assert(in && z >= 0 && z < (Int(1) << 45));
        }
    }
    std::string end;
    assert(!(in >> end) && in.eof() && !in.bad());
    assert(by_key.count(std::string(k, '0')) == 1);
    // Use two explicit ghost bits per row, including dummy bits at absent sides.
    // The augmented row has 4R equiprobable outcomes regardless of the phase.
    std::vector<Six> multiplicity(R);
    const Int D = 4 * R;
    for (int r = -1; r <= 1; r++)
        for (int phase = 0; phase < 2; phase++) {
            int t = 2 * (r + 1) + phase;
            for (int raw = 0; raw < 4 * R; raw++) {
                int available = (raw >> 1) & (R - 1);
                if (phase == 1 && (raw & 1))
                    available &= ~1;
                if (r == ((w + phase) % 2) && (raw & (2 * R)))
                    available &= ~(R / 2);
                multiplicity[available][t]++;
            }
            Int checks = 0;
            for (const auto &m : multiplicity)
                checks += m[t];
            assert(checks == D);
        }
    std::vector<int> gain(R);
    for (int i = 0; i < n; i++) {
        // Absolute residual sums are below 8192 * (2^45 + 11 * 2^32).
        // Each multiplicity is nonnegative and their sum in each slot is D.
        Six residual{};
        std::string out(k, '0');
        for (int b = 0; b < R; b++) {
            int inc = 0;
            for (int z : choices[b])
                inc = std::max(inc, pop[z] - (key[i][z] - '0'));
            gain[b] = inc;
            // b with selected coordinates forbidden is a submask already processed.
            for (int z = 0; z < k; z++)
                out[z] = char('0' + inc - gain[b & ~sparse[z]]);
            auto it = by_key.find(out);
            assert(it != by_key.end());
            const Six &next = potential[it->second];
            for (int t = 0; t < 6; t++)
                residual[t] += multiplicity[b][t] * (q * inc + next[t ^ 1] - potential[i][t]);
        }
        // Summing these bounds over consecutive phases gives the claimed interval.
        for (int t = 0; t < 6; t += 2) {
            assert(0 <= residual[t + 1] && residual[t + 1] < D);
            assert((w * q - claim[t + 1]) * D <= residual[t]);
            assert(residual[t] <= (w * q - claim[t] - 1) * D);
        }
    }
    std::cout << "width=" << w << " states=" << n << " masks=" << R
              << " transitions=" << Int(n) * R << " one_step_checks=" << 6 * n << " verified=true"
              << std::endl;
    return {w, claim};
}
int main(int argc, char **argv) {
    assert(argc == 2 || argc == 3);
    auto a = check(argv[1]);
    if (argc == 3) {
        auto b = check(argv[2]);
        assert(a.width + 1 == b.width);
        auto &u = a.bounds;
        auto &v = b.bounds;
        Int lo = v[0] - u[1] + u[2] - u[5];
        Int hi = v[1] - u[0] + u[5] - u[2];
        assert(0 < lo && lo <= hi && hi < 2 * unit);
        std::cout << "two_group_lower=" << lo << " upper=" << hi << " denominator=" << 2 * unit
                  << std::endl;
        // P (same halos) occupies slots 2,3. Q (opposite) occupies 4,5.
        // Expose all vertices of one color at once. The change in Q gives
        // the lower endpoint and the change in P gives the upper endpoint.
        Int sharperLo = v[4] - u[5], sharperHi = v[3] - u[2];
        assert(lo <= sharperLo && sharperLo <= sharperHi && sharperHi <= hi);
        std::cout << "cover_density_lower=" << sharperLo << " upper=" << sharperHi
                  << " denominator=" << 2 * unit << std::endl;
    }
}
