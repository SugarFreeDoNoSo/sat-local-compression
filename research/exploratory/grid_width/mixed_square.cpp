// All cuts in the square through 5x5. Independent of the paired-obstruction
// construction: search for a core by pattern matching and enumerate distinct
// live neighborhoods directly, stopping at the target. Compile with assertions.
#include <array>
#include <cassert>
#include <cstdint>
#include <iostream>
#ifdef NDEBUG
#error Do not disable assertions
#endif
using U = std::uint32_t;
static int fib(int n) {
    int a = 0, b = 1;
    while (n--) {
        int t = a + b;
        a = b;
        b = t;
    }
    return a;
}
template <int n> struct Audit {
    const int threshold = fib(n + 2);
    const U rowmask = (1u << n) - 1;
    std::array<U, n * n> adj{};
    std::array<U, n> row{}, col{};
    std::array<U, 32> seen{};
    int amount = 0;
    std::uint64_t mixed = 0, impossible = 0, tested = 0, smaller = 0, deadless = 0;
    std::array<std::uint64_t, n + 1> core_counts{};
    Audit() {
        for (int i = 0; i < n; i++)
            for (int j = 0; j < n; j++) {
                int a = i * n + j;
                if (i)
                    adj[a] |= 1u << (a - n);
                if (i + 1 < n)
                    adj[a] |= 1u << (a + n);
                if (j)
                    adj[a] |= 1u << (a - 1);
                if (j + 1 < n)
                    adj[a] |= 1u << (a + 1);
            }
    }
    static bool possible(const std::array<U, n> &a) {
        // A chosen crossing rules out at most one crossing on the next line.
        U prev = 0;
        for (int i = 0; i < n; i++) {
            U xs = (a[i] ^ (a[i] >> 1)) & ((1u << (n - 1)) - 1);
            assert(xs);
            if (i && (prev & (prev - 1)) == 0)
                xs &= ~(prev & (a[i] ^ a[i - 1]));
            if (!xs)
                return false;
            prev = xs;
        }
        return true;
    }
    int brute_template() const {
        // Enumerate both orientations and colors of all extended diagonals.
        // Corner rectangles outside the two central strips are arbitrary.
        for (int k = 2; k <= n; k++)
            for (int i = 0; i <= n - k; i++)
                for (int j = 0; j <= n - k; j++)
                    for (int flip = 0; flip < 2; flip++)
                        for (int color = 0; color < 2; color++) {
                            bool ok = true;
                            for (int s = 0; s < n && ok; s++)
                                for (int t = 0; t < n; t++) {
                                    int a = s - i, b = t - j;
                                    if ((a < 0 || a >= k) && (b < 0 || b >= k))
                                        continue;
                                    a = a < 0 ? 0 : (a < k ? a : k - 1);
                                    b = b < 0 ? 0 : (b < k ? b : k - 1);
                                    if (flip)
                                        b = k - 1 - b;
                                    if (int((row[s] >> t) & 1u) != ((a == b) ^ color)) {
                                        ok = false;
                                        break;
                                    }
                                }
                            if (ok)
                                return k;
                        }
        return 0;
    }
    void dfs(U avail, U cover, U unread) {
        for (int i = 0;; i++) {
            if (i == amount) {
                seen[amount++] = cover;
                break;
            }
            if (seen[i] == cover)
                break;
        }
        while (avail && amount < threshold) {
            int z = __builtin_ctz(avail);
            avail &= avail - 1;
            dfs(avail & ~adj[z], cover | (adj[z] & unread), unread);
        }
    }
    void audit(U read) {
        ++mixed;
        int k = 0;
        if (!possible(row)) {
            for (int c = 0; c < n; c++) {
                col[c] = 0;
                for (int i = 0; i < n; i++)
                    col[c] |= ((row[i] >> c) & 1u) << i;
            }
            if (!possible(col)) {
                k = brute_template();
                assert(k >= 2);
                ++impossible;
            }
        }
        ++core_counts[k];
        U fringe = 0;
        bool dead = false;
        for (U m = read; m; m &= m - 1) {
            int v = __builtin_ctz(m);
            if (adj[v] & ~read)
                fringe |= 1u << v;
            if (adj[v] & read)
                dead = true;
        }
        if (!dead)
            ++deadless;
        amount = 0;
        dfs(fringe, 0, ~read);
        ++tested;
        if (amount < threshold) {
            assert(k == n);
            ++smaller;
        }
        if (k == n)
            assert(amount == threshold - 1);
    }
    void generate(int i = 0, U read = 0, U any = 0, U all = (1u << n) - 1) {
        if (i == n) {
            if (any == rowmask && all == 0)
                audit(read);
            return;
        }
        for (U r = 1; r < rowmask; r++) {
            row[i] = r;
            generate(i + 1, read | (r << (n * i)), any | r, all & r);
        }
    }
    void run() {
        generate();
        assert(smaller == (n == 2 ? 2 : 4));
        std::cout << "side=" << n << " all_cuts=" << (1ull << (n * n)) << " mixed=" << mixed
                  << " dfs_checked=" << tested << " both_obstructed=" << impossible
                  << " no_dead=" << deadless << " live_below_" << threshold << "=" << smaller;
        for (int i = 2; i <= n; i++)
            std::cout << " core_" << i << "=" << core_counts[i];
        std::cout << std::endl;
    }
};
int main() {
    Audit<2>().run();
    Audit<3>().run();
    Audit<4>().run();
    Audit<5>().run();
}
