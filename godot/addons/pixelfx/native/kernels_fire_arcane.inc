// Slice 3 native kernels: fire/*, arcane/*, spawn/*

static constexpr double KFA_PI = 3.14159265358979323846;
static constexpr double KFA_TAU = 6.28318530717958647692;
static constexpr int32_t KFA_WHITE = (int32_t)0xFFFFFFFFu;

static inline double kfa_clamp(double x, double a = 0.0, double b = 1.0) {
    return x < a ? a : (x > b ? b : x);
}

static inline double kfa_smooth(double e0, double e1, double x) {
    double t = kfa_clamp((x - e0) / (e1 - e0));
    return t * t * (3.0 - 2.0 * t);
}

static inline double kfa_fract(double x) {
    return x - std::floor(x);
}

static inline double kfa_fposmod(double x, double m) {
    double r = std::fmod(x, m);
    if (r < 0.0) r += m;
    if (r == m) r = 0.0;
    return r;
}

static inline double kfa_ease_out_cubic(double t) {
    double oc = 1.0 - t;
    return 1.0 - oc * oc * oc;
}

static inline double kfa_ease_out_quad(double t) {
    double q = 1.0 - t;
    return 1.0 - q * q;
}

static inline double kfa_bayer_at(double x, double y) {
    return BAYER[(((int)std::floor(y) & 3) << 2) | ((int)std::floor(x) & 3)];
}

static inline int64_t kfa_pack_ly(int ly_min, int ly_max) {
    return ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1;
}

static inline uint32_t kfa_hash2_u32(int64_t a, int64_t b) {
    uint32_t h = 0x9e3779b9u;
    h = hash_step(h, a);
    h = hash_step(h, b);
    return h;
}

static inline uint32_t kfa_hash3_u32(int64_t a, int64_t b, int64_t c) {
    uint32_t h = 0x9e3779b9u;
    h = hash_step(h, a);
    h = hash_step(h, b);
    h = hash_step(h, c);
    return h;
}

struct KfaRng {
    uint32_t s;
    explicit KfaRng(uint32_t seed = 1u) : s(seed ? seed : 1u) {}
    inline double next() {
        s = s + 0x6d2b79f5u;
        uint32_t t = (s ^ (s >> 15)) * (s | 1u);
        t ^= t + ((t ^ (t >> 7)) * (t | 61u));
        return (double)(t ^ (t >> 14)) / 4294967296.0;
    }
    inline double range(double a, double b) { return a + (b - a) * next(); }
    inline int int_r(double a, double b) { return (int)std::floor(a + (b + 1.0 - a) * next()); }
    inline bool chance(double p) { return next() < p; }
    inline int sign_r() { return next() < 0.5 ? -1 : 1; }
    inline int pick_idx(int n) { return (int)std::floor(next() * (double)n); }
};

static inline double kfa_pnoise(double x, double period, int64_t seed) {
    double i = std::floor(x);
    double f = x - i;
    double u = f * f * (3.0 - 2.0 * f);
    double m0 = kfa_fposmod(i, period);
    double m1 = kfa_fposmod(i + 1.0, period);
    double a = h2((int64_t)m0, seed);
    double b = h2((int64_t)m1, seed);
    return (a + (b - a) * u) * 2.0 - 1.0;
}

static inline double kfa_eval_N(double t, double D, double rate, int64_t seed, double off = 0.0) {
    if (D == 0.0) return noise1(t * rate + off, seed);
    double P = std::max(1.0, jround(rate * D));
    return kfa_pnoise((t / D) * P + off, P, seed);
}

static inline void kfa_add_light_at(int32_t *L, int32_t *lx0, int32_t *lx1, int pw, int ph, int pox, int poy, int sx, int sy, uint32_t col, double kk, int &ly_min, int &ly_max) {
    if (!(kk > 0.004)) return;
    int rx = sx - pox, ry = sy - poy;
    if (rx < 0 || ry < 0 || rx >= pw || ry >= ph) return;
    double cr = (double)(col & 255u), cg = (double)((col >> 8) & 255u), cb = (double)((col >> 16) & 255u);
    add_light_px(L, ry * pw + rx, cr, cg, cb, kk, kk <= 1.0);
    if (rx < lx0[ry]) lx0[ry] = rx;
    if (rx > lx1[ry]) lx1[ry] = rx;
    if (ry < ly_min) ly_min = ry;
    if (ry > ly_max) ly_max = ry;
}

static inline void kfa_glow_line_unrot(int32_t *L, int32_t *lx0, int32_t *lx1, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double lk, double x0, double y0, double x1, double y1, double r, uint32_t col, double k, int &ly_min, int &ly_max) {
    double kfk = k * lk;
    if (r < 1.0 || !(k > 0.004) || !(kfk > 0.004)) return;
    double ax = ptx + x0 * pfx, ay = pty + y0;
    double bx = ptx + x1 * pfx, by = pty + y1;
    double dx = bx - ax, dy = by - ay;
    double L2 = dx * dx + dy * dy;
    if (L2 == 0.0) L2 = 1e-9;
    double inv_L2 = 1.0 / L2;
    double inv_r = 1.0 / r;
    double r_lim = r * std::min(1.0, 1.0 - std::sqrt(0.004 / kfk) + 1e-5);
    int X0 = std::max((int)std::floor(std::min(ax, bx) - r_lim), pox);
    int X1 = std::min((int)std::ceil(std::max(ax, bx) + r_lim), pox + pw - 1);
    int Y0 = std::max((int)std::floor(std::min(ay, by) - r_lim), poy);
    int Y1 = std::min((int)std::ceil(std::max(ay, by) + r_lim), poy + ph - 1);
    if (X0 > X1 || Y0 > Y1) return;
    double cr = (double)(col & 255u), cg = (double)((col >> 8) & 255u), cb = (double)((col >> 16) & 255u);
    double rr = r_lim * r_lim;
    bool unit_k = kfk <= 1.0;
    bool has_dy = std::fabs(dy) > 1e-6;
    double inv_dy = has_dy ? (1.0 / dy) : 0.0;
    for (int sy = Y0; sy <= Y1; ++sy) {
        double py = (double)sy + 0.5;
        int ex0 = X0, ex1 = X1;
        if (has_dy) {
            double u0 = std::clamp((py - r_lim - ay) * inv_dy, 0.0, 1.0);
            double u1 = std::clamp((py + r_lim - ay) * inv_dy, 0.0, 1.0);
            double xa = ax + dx * u0, xb = ax + dx * u1;
            ex0 = std::max(X0, (int)std::floor(std::min(xa, xb) - r_lim - 1.0));
            ex1 = std::min(X1, (int)std::ceil(std::max(xa, xb) + r_lim + 1.0));
            if (ex0 > ex1) continue;
        }
        int ry = sy - poy, row = ry * pw - pox;
        double py_ay_dy = (py - ay) * dy;
        int rmin = pw, rmax = -1;
        for (int sx = ex0; sx <= ex1; ++sx) {
            double px = (double)sx + 0.5;
            double u = ((px - ax) * dx + py_ay_dy) * inv_L2;
            if (u < 0.0) u = 0.0;
            else if (u > 1.0) u = 1.0;
            double ex = ax + dx * u - px, ey = ay + dy * u - py;
            double d2 = ex * ex + ey * ey;
            if (d2 >= rr) continue;
            double f = 1.0 - std::sqrt(d2) * inv_r;
            double kk = f * f * k * lk;
            if (!(kk > 0.004)) continue;
            add_light_px(L, row + sx, cr, cg, cb, kk, unit_k);
            int rx = sx - pox;
            if (rx < rmin) rmin = rx;
            if (rx > rmax) rmax = rx;
        }
        if (rmin <= rmax) {
            if (rmin < lx0[ry]) lx0[ry] = rmin;
            if (rmax > lx1[ry]) lx1[ry] = rmax;
            if (ry < ly_min) ly_min = ry;
            if (ry > ly_max) ly_max = ry;
        }
    }
}

static inline void kfa_floor_light_unrot(int32_t *L, int32_t *lx0, int32_t *lx1, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double lk, double cx, double cy, double rx_r, double ry_r, uint32_t col, double k, int &ly_min, int &ly_max) {
    if (k <= 0.004 || rx_r < 1.0 || ry_r < 0.5 || !(k * lk > 0.004)) return;
    double ax = ptx + (cx - rx_r) * pfx, bx = ptx + (cx + rx_r) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + cy - ry_r), poy);
    int sy1 = std::min((int)std::ceil(pty + cy + ry_r), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) return;
    double cr = (double)(col & 255u), cg = (double)((col >> 8) & 255u), cb = (double)((col >> 16) & 255u);
    double inv_rx = 1.0 / rx_r, inv_ry = 1.0 / ry_r;
    bool unit_k = (k * lk) <= 1.0;
    for (int sy = sy0; sy <= sy1; ++sy) {
        double dy = ((double)sy + 0.5 - pty - cy) * inv_ry;
        double dy2 = dy * dy;
        if (dy2 >= 1.0) continue;
        int ry = sy - poy, row = ry * pw - pox;
        int rmin = pw, rmax = -1;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double dx = (((double)sx + 0.5 - ptx) * pfx - cx) * inv_rx;
            double d = dx * dx + dy2;
            if (d >= 1.0) continue;
            double f = 1.0 - std::sqrt(d);
            double kk = (f * f * k) * lk;
            if (!(kk > 0.004)) continue;
            add_light_px(L, row + sx, cr, cg, cb, kk, unit_k);
            int rx = sx - pox;
            if (rx < rmin) rmin = rx;
            if (rx > rmax) rmax = rx;
        }
        if (rmin <= rmax) {
            if (rmin < lx0[ry]) lx0[ry] = rmin;
            if (rmax > lx1[ry]) lx1[ry] = rmax;
            if (ry < ly_min) ly_min = ry;
            if (ry > ly_max) ly_max = ry;
        }
    }
}

static inline void kfa_sparkle_unrot(int32_t *C, int32_t *L, int32_t *lx0, int32_t *lx1, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double fd, double lk, double x, double y, double arm, int32_t c, int32_t tip, double k, int &ly_min, int &ly_max) {
    int n = (int)jround(arm);
    if (n < 1) return;
    double X = std::floor(x), Y = std::floor(y);
    for (int d = 1; d <= n; ++d) {
        int32_t cc = ((double)d > (double)n * 0.6) ? tip : c;
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X + d, Y, cc, 1.0);
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X - d, Y, cc, 1.0);
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X, Y + d, cc, 1.0);
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X, Y - d, cc, 1.0);
    }
    if (n >= 3) {
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X + 1, Y + 1, c, 1.0);
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X + 1, Y - 1, c, 1.0);
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X - 1, Y + 1, c, 1.0);
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X - 1, Y - 1, c, 1.0);
    }
    if (n >= 6) {
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X + 2, Y + 2, tip, 1.0);
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X + 2, Y - 2, tip, 1.0);
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X - 2, Y + 2, tip, 1.0);
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X - 2, Y - 2, tip, 1.0);
    }
    put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X, Y, KFA_WHITE, 1.0);
    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 4.0 + (double)n * 2.0, c, k, ly_min, ly_max);
}

static inline void kfa_ring_const_unrot(int32_t *C, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double fd, double cx, double cy, double r, double rw, int32_t col, double a) {
    if (col == 0 || pw <= 0 || ph <= 0) return;
    double al = a * fd;
    double r0 = std::max(0.0, r - rw);
    double rr = r * r;
    double r02 = r0 * r0;
    double scx = ptx + cx * pfx;
    double ax = ptx + (cx - r) * pfx, bx = ptx + (cx + r) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + cy - r), poy);
    int sy1 = std::min((int)std::ceil(pty + cy + r), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) return;
    bool opaque = !(al < 1.0);
    for (int sy = sy0; sy <= sy1; ++sy) {
        double dy = (double)sy + 0.5 - pty - cy;
        double dy2 = dy * dy;
        if (dy2 > rr) continue;
        double hw = std::sqrt(rr - dy2);
        int ex0 = std::max(sx0, (int)std::floor(scx - hw - 1.0));
        int ex1 = std::min(sx1, (int)std::ceil(scx + hw + 1.0));
        int row = (sy - poy) * pw - pox;
        int by = (sy & 3) << 2;
        for (int sx = ex0; sx <= ex1; ++sx) {
            double dx = ((double)sx + 0.5 - ptx) * pfx - cx;
            double d2 = dx * dx + dy2;
            if (d2 > rr || d2 < r02) continue;
            if (opaque || al > BAYER[by | (sx & 3)]) C[row + sx] = col;
        }
    }
}

static inline void kfa_disc_falloff_unrot(int32_t *C, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double fd, double cx, double cy, double r, uint32_t col, double a, int mode) {
    if (col == 0u) return;
    if (r < 0.5) {
        sp_blend_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, cx, cy, (int32_t)col, a);
        return;
    }
    double afd = a * fd;
    if (!(afd > 0.004)) return;
    double rr = r * r, inv_r = 1.0 / r;
    double scx = ptx + cx * pfx;
    double ax = ptx + (cx - r) * pfx, bx = ptx + (cx + r) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + cy - r), poy);
    int sy1 = std::min((int)std::ceil(pty + cy + r), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) return;
    double sr = (double)((col >> 16) & 255u), sg = (double)((col >> 8) & 255u), sb = (double)(col & 255u);
    for (int sy = sy0; sy <= sy1; ++sy) {
        double dy = (double)sy + 0.5 - pty - cy;
        double dy2 = dy * dy;
        if (dy2 > rr) continue;
        double hw = std::sqrt(rr - dy2);
        int ex0 = std::max(sx0, (int)std::floor(scx - hw - 1.0));
        int ex1 = std::min(sx1, (int)std::ceil(scx + hw + 1.0));
        int row = (sy - poy) * pw - pox;
        for (int sx = ex0; sx <= ex1; ++sx) {
            double dx = ((double)sx + 0.5 - ptx) * pfx - cx;
            double d2 = dx * dx + dy2;
            if (d2 > rr) continue;
            double aa;
            if (mode == 2) {
                double dn2 = d2 * inv_r * inv_r;
                aa = afd * (1.0 - dn2);
            } else {
                double d = std::sqrt(d2) * inv_r;
                aa = (mode == 0) ? (afd * (1.0 - d * d) * (1.0 - d * 0.5)) : (afd * (1.0 - d) * (1.0 - d));
            }
            if (!(aa > 0.004)) continue;
            int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (col & 0xFFFFFFu));
            blend_px_inline(C, row + sx, col, sr, sg, sb, aa, 1.0 - aa, emp);
        }
    }
}

template <typename ColFn, typename AlpFn>
static inline void kfa_line_fn_unrot(int32_t *C, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double fd, double x0, double y0, double x1, double y1, ColFn &&cfn, AlpFn &&afn) {
    int sx = (int)std::floor(ptx + (std::floor(x0) + 0.5) * pfx);
    int sy = (int)std::floor(pty + std::floor(y0) + 0.5);
    int ex = (int)std::floor(ptx + (std::floor(x1) + 0.5) * pfx);
    int ey = (int)std::floor(pty + std::floor(y1) + 0.5);
    int dx = std::abs(ex - sx);
    int dy = -std::abs(ey - sy);
    int stepx = sx < ex ? 1 : -1;
    int stepy = sy < ey ? 1 : -1;
    int n = std::max(dx, -dy);
    if (n == 0) n = 1;
    double inv_n = 1.0 / (double)n;
    int err = dx + dy;
    int i = 0;
    for (;;) {
        double u = (double)i * inv_n;
        ++i;
        int32_t cc = cfn(u);
        double aa = afn(u);
        if (cc != 0) {
            double al = aa * fd;
            if (!(al < 1.0) || al > BAYER[((sy & 3) << 2) | (sx & 3)]) {
                int px0 = sx - pox, py0 = sy - poy;
                if (px0 >= 0 && py0 >= 0 && px0 < pw && py0 < ph) C[py0 * pw + px0] = cc;
            }
        }
        if (sx == ex && sy == ey) break;
        int e2 = 2 * err;
        if (e2 >= dy) { err += dy; sx += stepx; }
        if (e2 <= dx) { err += dx; sy += stepy; }
    }
}

// =========================================================================
// Fire inline helpers matching fire/_lib.gd 1:1
// =========================================================================
static inline void kfa_fire_solid_unrot(int32_t *C, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double fd, double x, double y, double r, int32_t col) {
    if (col == 0) return;
    if (r < 0.6) {
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, col, 1.0);
        return;
    }
    double cx = ptx + x * pfx;
    double cy = pty + y;
    double r2 = r * r;
    int sy0 = std::max(poy, (int)std::floor(cy - r));
    int sy1 = std::min(poy + ph - 1, (int)std::ceil(cy + r));
    bool opaque = !(fd < 1.0);
    for (int sy = sy0; sy <= sy1; ++sy) {
        double dy = (double)sy + 0.5 - cy;
        double s2 = r2 - dy * dy;
        if (s2 < 0.0) continue;
        double s = std::sqrt(s2);
        int sx0 = std::max(pox, (int)std::ceil(cx - s - 0.5));
        int sx1 = std::min(pox + pw - 1, (int)std::floor(cx + s - 0.5));
        if (sx0 > sx1) continue;
        int row = (sy - poy) * pw - pox;
        if (opaque) {
            for (int sx = sx0; sx <= sx1; ++sx) C[row + sx] = col;
        } else {
            int by = (sy & 3) << 2;
            for (int sx = sx0; sx <= sx1; ++sx) {
                if (fd > BAYER[by | (sx & 3)]) C[row + sx] = col;
            }
        }
    }
}

static inline void kfa_fire_soft_unrot(int32_t *C, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double fd, double x, double y, double r, uint32_t col, double a) {
    if (col == 0u || !(a > 0.004)) return;
    if (r < 0.5) {
        sp_blend_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, (int32_t)col, a);
        return;
    }
    double aa = a * fd;
    if (!(aa > 0.004)) return;
    double cx = ptx + x * pfx;
    double cy = pty + y;
    double r2 = r * r;
    int sy0 = std::max(poy, (int)std::floor(cy - r));
    int sy1 = std::min(poy + ph - 1, (int)std::ceil(cy + r));
    double sr = (double)((col >> 16) & 255u), sg = (double)((col >> 8) & 255u), sb = (double)(col & 255u);
    double oma = 1.0 - aa;
    int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (col & 0xFFFFFFu));
    for (int sy = sy0; sy <= sy1; ++sy) {
        double dy = (double)sy + 0.5 - cy;
        double s2 = r2 - dy * dy;
        if (s2 < 0.0) continue;
        double s = std::sqrt(s2);
        int sx0 = std::max(pox, (int)std::ceil(cx - s - 0.5));
        int sx1 = std::min(pox + pw - 1, (int)std::floor(cx + s - 0.5));
        if (sx0 > sx1) continue;
        int row = (sy - poy) * pw - pox;
        for (int sx = sx0; sx <= sx1; ++sx) {
            blend_px_inline(C, row + sx, col, sr, sg, sb, aa, oma, emp);
        }
    }
}

static inline void kfa_fire_puff_unrot(int32_t *C, int32_t *L, int32_t *lx0, int32_t *lx1, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double fd, double lk, double x, double y, double k, double size, double frac, const int32_t *H, int nH, double glowK, double tx, double ty, int &ly_min, int &ly_max) {
    double age = 1.0 - k;
    double heat = std::min(0.999, std::pow(age, 0.62) + frac * 0.1);
    int idx = std::min(nH - 2, (int)std::floor(heat * (double)(nH - 1)));
    double r = size * (0.55 + 0.45 * std::min(1.0, age * 7.0)) * (1.0 - age * 0.55);
    int32_t c = H[idx];
    if (idx >= nH - 2) {
        kfa_fire_soft_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, r, (uint32_t)c, std::min(1.0, k * 3.0) * 0.85);
        return;
    }
    kfa_fire_solid_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, r, H[std::min(nH - 1, idx + 2)]);
    if (r > 1.6 && ty > -0.99) {
        kfa_fire_solid_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x + tx * r * 1.5, y + ty * r * 1.5, r * 0.3, H[std::min(nH - 1, idx + 1)]);
    }
    kfa_fire_solid_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x - r * 0.16, y - r * 0.22, r * 0.78, c);
    if (r > 1.6) {
        kfa_fire_solid_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x + tx * r * 0.9, y + ty * r * 0.9, r * 0.42, c);
    }
    if (idx <= 3 && r > 1.8) {
        kfa_fire_solid_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x - r * 0.28, y - r * 0.34, r * 0.36, H[std::max(0, idx - 1)]);
    }
    if (idx < 6) {
        sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, r * 2.4 + 2.0, c, glowK * k, ly_min, ly_max);
    }
}

static inline void kfa_fire_smoke_puff_unrot(int32_t *C, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double fd, double x, double y, double k, double size, uint32_t col, bool big, double aMul, const int32_t *smoke_ramp, int n_sr) {
    double age = 1.0 - k;
    double r = size * (0.65 + std::min(1.0, age * 2.5) * 0.45 + age * (big ? 0.5 : 0.4));
    double a = std::min(1.0, age * 12.0) * std::min(1.0, k * 2.4) * (big ? 0.7 : 0.58) * aMul;
    uint32_t c = (col != 0u) ? (uint32_t)color_mix(col, (uint32_t)sp_ramp_at(smoke_ramp, n_sr, age), age)
                             : (uint32_t)sp_ramp_at(smoke_ramp, n_sr, age * 1.05);
    kfa_fire_soft_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, r, c, a * 0.45);
    kfa_fire_soft_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x + r * 0.05, y + r * 0.06, r * 0.74, c, a * 0.62);
    if (age < 0.5) {
        uint32_t hi = (uint32_t)color_mix(c, 0xFFFFFFFFu, 0.12);
        kfa_fire_soft_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x - r * 0.22, y - r * 0.3, r * 0.5, hi, a * 0.4 * (1.0 - age * 2.0));
    }
}

static inline void kfa_fire_lick_unrot(int32_t *C, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double fd, double x, double y, double k, double s, const int32_t *H) {
    double r = s * (0.4 + 0.6 * k);
    kfa_fire_solid_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, r + 0.6, k > 0.5 ? H[5] : H[6]);
    if (k > 0.35) {
        kfa_fire_solid_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y - 0.3, r * 0.6, k > 0.7 ? H[2] : H[4]);
    }
}

static inline void kfa_fire_ember_unrot(int32_t *C, int32_t *L, int32_t *lx0, int32_t *lx1, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double fd, double lk, double x, double y, double k, double size, const int32_t *cols, double ph_v, int &ly_min, int &ly_max) {
    if (k < 0.25 && std::sin(ph_v) < 0.0) return;
    int32_t c = k > 0.6 ? cols[0] : (k > 0.3 ? cols[1] : cols[2]);
    if (size >= 2.0) {
        int32_t rim = k > 0.45 ? cols[2] : cols[3];
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x - 1.0, y, rim, 1.0);
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x + 1.0, y, rim, 1.0);
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y - 1.0, rim, 1.0);
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y + 1.0, rim, 1.0);
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, c, 1.0);
        sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 8.0, c, 0.4 * k, ly_min, ly_max);
        return;
    }
    put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, c, 1.0);
    if (size > 1.4) put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y + 1.0, cols[3], 1.0);
    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 3.0 + size, c, 0.35 * k, ly_min, ly_max);
}

static inline void kfa_fire_spark_unrot(int32_t *C, int32_t *L, int32_t *lx0, int32_t *lx1, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double fd, double lk, double x, double y, double vx, double vy, double k, const int32_t *cols, int &ly_min, int &ly_max) {
    double sp = std::sqrt(vx * vx + vy * vy);
    if (sp == 0.0) sp = 1.0;
    double ux = vx / sp, uy = vy / sp;
    double len = std::min(9.0, 1.0 + sp * 0.022);
    int32_t head = k > 0.6 ? cols[0] : (k > 0.3 ? cols[1] : cols[2]);
    sp_line_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x - ux * len, y - uy * len, x - ux * len * 0.4, y - uy * len * 0.4, k > 0.5 ? head : cols[3], 1.0);
    sp_line_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x - ux * len * 0.45, y - uy * len * 0.45, x, y, head, 1.0);
    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 3.0, head, 0.45 * k, ly_min, ly_max);
}

struct KfaDrift {
    double x, y, vx, vy;
};

static inline void kfa_along(double x, double v, double a, double k, double t, double &ox, double &ov) {
    if (k <= 0.0) {
        ox = x + v * t + 0.5 * a * t * t;
        ov = v + a * t;
        return;
    }
    double e = std::exp(-k * t);
    double vt = a / k;
    ox = x + vt * t + ((v - vt) * (1.0 - e)) / k;
    ov = vt + (v - vt) * e;
}

static inline KfaDrift kfa_drift(double x, double y, double vx, double vy, double t, double ax, double ay, double kx, double ky) {
    KfaDrift r;
    kfa_along(x, vx, ax, kx, t, r.x, r.vx);
    kfa_along(y, vy, ay, ky, t, r.y, r.vy);
    return r;
}

static inline KfaDrift kfa_spark_at(double x, double y, double vx, double vy, double t, double floor_y = 0.0, double g = 427.0, double k = 2.2) {
    KfaDrift s{x, y, vx, vy};
    double left = t;
    for (int b = 0; b < 3; ++b) {
        KfaDrift e = kfa_drift(s.x, s.y, s.vx, s.vy, left, 0.0, g, k, k);
        if (e.y < floor_y || s.y >= floor_y) return e;
        double lo = 0.0, hi = left;
        for (int i = 0; i < 16; ++i) {
            double m = (lo + hi) * 0.5;
            if (kfa_drift(s.x, s.y, s.vx, s.vy, m, 0.0, g, k, k).y < floor_y) lo = m;
            else hi = m;
        }
        KfaDrift c = kfa_drift(s.x, s.y, s.vx, s.vy, hi, 0.0, g, k, k);
        s = {c.x, floor_y - 0.25, c.vx * 0.7, -std::fabs(c.vy) * 0.45};
        left -= hi;
    }
    KfaDrift e = kfa_drift(s.x, s.y, s.vx, s.vy, left, 0.0, g, k, k);
    if (e.y >= floor_y) return e;
    return {e.x, floor_y - 0.25, e.vx, 0.0};
}

struct KfaLayer { double lw, lh; int ri; };
static constexpr KfaLayer KFA_LAYERS[4] = {{1.0, 1.0, 6}, {0.76, 0.86, 4}, {0.54, 0.68, 2}, {0.3, 0.42, 0}};
static constexpr KfaLayer KFA_BIG_LAYERS[6] = {{1.0, 1.0, 6}, {0.8, 0.9, 5}, {0.62, 0.78, 4}, {0.44, 0.6, 3}, {0.26, 0.4, 1}, {0.12, 0.22, 0}};
static constexpr KfaLayer KFA_BACK_LAYERS[4] = {{1.0, 1.0, 7}, {0.76, 0.86, 5}, {0.54, 0.68, 3}, {0.3, 0.42, 2}};
static constexpr KfaLayer KFA_COOL_LAYERS[3] = {{1.0, 1.0, 7}, {0.72, 0.82, 6}, {0.44, 0.58, 5}};

static inline void kfa_flame_tongue_unrot(int32_t *C, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double fd, double x, double y, double h_f, double w_f, double sx_f, double t, double D, int64_t n_seed, const int32_t *H, const KfaLayer *layers, int nL, double jit = 0.5, double wob = 1.1) {
    if (h_f < 1.0) return;
    bool opaque = !(fd < 1.0);
    for (int li = 0; li < nL; ++li) {
        double lw = layers[li].lw, lh = layers[li].lh;
        double L = h_f * lh;
        double inv_L = 1.0 / std::max(1.0, L);
        int32_t col = H[layers[li].ri];
        if (col == 0) continue;
        for (double r = 0.0; r <= L; r += 1.0) {
            double u = r * inv_L;
            double half = w_f * lw * std::pow(1.0 - u, 0.85) * std::min(1.0, (r + 1.5) / 3.5) + kfa_eval_N(t, D, 9.0, n_seed, r * 0.45) * jit;
            if (half < 0.3) continue;
            double cx = x + sx_f * u * u * lh + kfa_eval_N(t, D, 4.0, n_seed + 7, r * 0.2) * u * wob;
            int Y = (int)jround(y - r);
            int sy = (int)std::floor(pty + (double)Y + 0.5);
            int ry = sy - poy;
            if (ry < 0 || ry >= ph) continue;
            int row = ry * pw;
            int by = (sy & 3) << 2;
            int px0 = (int)jround(cx - half);
            int px1 = (int)jround(cx + half);
            for (int px = px0; px <= px1; ++px) {
                int sx = (int)std::floor(ptx + ((double)px + 0.5) * pfx);
                int rx = sx - pox;
                if (rx < 0 || rx >= pw) continue;
                if (opaque || fd > BAYER[by | (sx & 3)]) C[row + rx] = col;
            }
        }
    }
}

static inline void kfa_flame_blade_unrot(int32_t *C, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double fd, double x, double y, double ux, double uy, double len_f, double w_f, double bend, double t, double D, int64_t n_seed, const int32_t *H, const KfaLayer *layers, int nL, double jit = 0.5, double wob = 1.1) {
    if (len_f < 1.0) return;
    double nx = -uy, ny = ux;
    for (int li = 0; li < nL; ++li) {
        double lw = layers[li].lw, lh = layers[li].lh;
        double L = len_f * lh;
        double inv_L = 1.0 / std::max(1.0, L);
        int32_t col = H[layers[li].ri];
        if (col == 0) continue;
        for (double r = 0.0; r <= L; r += 0.5) {
            double u = r * inv_L;
            double half = w_f * lw * std::pow(1.0 - u, 0.85) * std::min(1.0, (r + 1.5) / 3.5) + kfa_eval_N(t, D, 9.0, n_seed, r * 0.45) * jit;
            if (half < 0.3) continue;
            double off = bend * u * u * lh + kfa_eval_N(t, D, 4.0, n_seed + 7, r * 0.2) * u * wob;
            double cx = x + ux * r + nx * off;
            double cy = y + uy * r + ny * off;
            for (double q = -half; q <= half; q += 0.5) {
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, cx + nx * q, cy + ny * q, col, 1.0);
            }
        }
    }
}

static inline void kfa_arcane_mote_unrot(int32_t *C, int32_t *L, int32_t *lx0, int32_t *lx1, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double fd, double lk, double x, double y, double vx, double vy, int32_t c, double size, double k, double glow, int &ly_min, int &ly_max) {
    double sp = std::sqrt(vx * vx + vy * vy);
    if (sp == 0.0) sp = 1.0;
    double ux = vx / sp, uy = vy / sp;
    double ln = std::min(16.0, 0.5 + sp * 0.026) * size;
    double a = k < 0.35 ? (k / 0.35) : 1.0;
    if (ln > 1.2) {
        sp_line_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x - ux * ln, y - uy * ln, x - ux * ln * 0.35, y - uy * ln * 0.35, sp_color_scale((uint32_t)c, 0.55), a);
    }
    sp_line_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x - ux * ln * 0.4, y - uy * ln * 0.4, x, y, c, a);
    if (glow > 0.0) {
        sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 2.5 + size, c, glow * k, ly_min, ly_max);
    }
}

// =========================================================================
// SPAWN KERNELS
// =========================================================================

// 1. kfa_respawn_beam_column(C, pi, pf, s_o, s_f, s_w)
// pi: [pw, ph, pox, poy, F4, F5, F6, n_strands]
// pf: [ptx, pty, pfx, fd, t, w, y_end, writing, fill, core, TOPY]
static void fn_kfa_respawn_beam_column(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 6) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    const int32_t *pi = arg_pi32_const(args[1]);
    const double *pf = arg_pf64_const(args[2]);
    const double *s_o = arg_pf64_const(args[3]);
    const double *s_f = arg_pf64_const(args[4]);
    const double *s_w = arg_pf64_const(args[5]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int32_t F4 = pi[4], F5 = pi[5], F6 = pi[6];
    int ns = pi[7];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double t = pf[4], w = pf[5], y_end = pf[6], writing = pf[7], fill = pf[8], core = pf[9], TOPY = pf[10];
    if (pw <= 0 || ph <= 0 || w <= 0.0) return;
    double inv_w = 1.0 / w;
    int64_t t30 = (int64_t)(t * 30.0);
    int x0 = (int)std::floor(-w);
    int x1 = (int)std::ceil(w);
    double st_shift[16], st_rad[16];
    int nsc = std::min(ns, 16);
    for (int s = 0; s < nsc; ++s) {
        st_shift[s] = s_o[s] + 0.06 * std::sin(t * s_f[s] + s_o[s] * 7.0);
        st_rad[s] = 0.045 + 0.03 * s_w[s];
    }
    for (double y = TOPY; y <= y_end; y += 1.0) {
        int64_t yi = (int64_t)y;
        double core_shift[16];
        for (int s = 0; s < nsc; ++s) {
            core_shift[s] = s_o[s] * 0.6 + 0.05 * std::sin(t * s_f[s] * 3.0 + y * 0.05);
        }
        for (int x = x0; x <= x1; ++x) {
            double u = ((double)x + 0.5) * inv_w;
            double q = std::fabs(u);
            if (q > 1.0) continue;
            if (q > 0.86) {
                int32_t col = (q > 0.94 && h3(x, yi, t30) < 0.7) ? KFA_WHITE : F5;
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, y, col, 1.0);
                continue;
            }
            if (q < 0.7 * core) {
                bool hot = q < 0.35 * core;
                for (int s = 0; s < nsc; ++s) {
                    if (std::fabs(u - core_shift[s]) < 0.04) hot = false;
                }
                int32_t col = hot ? KFA_WHITE : (q < 0.5 * core ? F6 : F5);
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, y, col, 1.0);
                continue;
            }
            double a = fill * (1.2 - q);
            int32_t col = F4;
            for (int s = 0; s < nsc; ++s) {
                if (std::fabs(u - st_shift[s]) < st_rad[s]) {
                    a = 0.55 - 0.25 * writing;
                    col = F5;
                }
            }
            sp_blend_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, y, col, a);
        }
    }
}

// 2. kfa_respawn_beam_body(C, pi, pf, bx, by, bmy, bc, bedge)
// pi: [pw, ph, pox, poy, n, H, F5, F6]
// pf: [ptx, pty, pfx, fd, t, WRITE0, WRITE]
static void fn_kfa_respawn_beam_body(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 8) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    const int32_t *pi = arg_pi32_const(args[1]);
    const double *pf = arg_pf64_const(args[2]);
    const int32_t *bx = arg_pi32_const(args[3]);
    const int32_t *by = arg_pi32_const(args[4]);
    const int32_t *bmy = arg_pi32_const(args[5]);
    const int32_t *bc = arg_pi32_const(args[6]);
    const int32_t *bedge = arg_pi32_const(args[7]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], n = pi[4], H = pi[5];
    int32_t F5 = pi[6], F6 = pi[7];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double t = pf[4], WRITE0 = pf[5], WRITE = pf[6];
    int64_t fr = (int64_t)std::floor(t * 30.0);
    double inv_hp2 = 1.0 / (double)(H + 2);
    for (int i = 0; i < n; ++i) {
        int my = bmy[i];
        double t0 = WRITE0 + (WRITE * std::acos(1.0 - 2.0 * kfa_clamp((double)(H - my) * inv_hp2))) / KFA_PI;
        double age = t - t0;
        if (age < 0.0) continue;
        int glitch = 0;
        if (age < 0.12 && h3(my, fr, 9) < 0.3) {
            glitch = h3(my, fr, 4) < 0.5 ? -2 : 2;
        }
        int32_t col;
        if (age < 0.05) col = KFA_WHITE;
        else if (age < 0.14) col = F5;
        else if (age < 0.3) col = color_mix((uint32_t)bc[i], (uint32_t)F5, 0.5 * (1.0 - (age - 0.14) / 0.16));
        else col = bc[i];
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(bx[i] + glitch), (double)by[i], (bedge[i] != 0 && age < 0.3) ? F6 : col, 1.0);
    }
}

static inline double kfa_portal_lip_at(double th, double spin) {
    return 1.0 + 0.05 * noise1(th * 3.0 + spin * 0.6, 5) + 0.035 * noise1(th * 8.0 - spin * 1.3, 9);
}

// 3. kfa_spawn_portal_hole(C, L, lx0, lx1, pal, pi, pf) -> span
// pi: [pw, ph, pox, poy, void_c]
// pf: [ptx, pty, pfx, fd, lk, rx, ry, spin, heat, wind]
static void fn_kfa_spawn_portal_hole(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *pal = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int32_t void_c = pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double rx = pf[5], ry = pf[6], spin = pf[7], heat = pf[8], wind = pf[9];
    if (rx < 1.0 || pw <= 0 || ph <= 0) { ret_int(r_ret, -1); return; }

    double ax = ptx + (-rx - 2.0) * pfx, bx = ptx + (rx + 2.0) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty - ry - 2.0), poy);
    int sy1 = std::min((int)std::ceil(pty + ry + 2.0), poy + ph - 1);
    double inv_rx = 1.0 / rx, inv_ry = 1.0 / ry;
    bool opaque = !(fd < 1.0);
    for (int sy = sy0; sy <= sy1; ++sy) {
        double ly = (double)sy + 0.5 - pty;
        double v = ly * inv_ry;
        int row = (sy - poy) * pw - pox;
        int by = (sy & 3) << 2;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double lx = ((double)sx + 0.5 - ptx) * pfx;
            double u = lx * inv_rx;
            double q = std::sqrt(u * u + v * v);
            double th = std::atan2(v, u);
            double lp = kfa_portal_lip_at(th, spin);
            if (q > lp) continue;
            double w = q / lp;
            int32_t col = (v < 0.0 && w > 0.72) ? (w > 0.86 ? pal[2] : pal[1]) : (w > 0.55 ? pal[0] : void_c);
            if (opaque || fd > BAYER[by | (sx & 3)]) C[row + sx] = col;
        }
    }
    int n = std::max(40, (int)jround(rx * 5.0));
    double inv_n = 1.0 / (double)n;
    for (int i = 0; i < 3; ++i) {
        double arm_off = ((double)i * KFA_TAU) / 3.0;
        for (int j = 0; j <= n; ++j) {
            double q = 0.14 + 0.82 * ((double)j * inv_n);
            double th = spin + arm_off - wind * std::log(q);
            double lp = kfa_portal_lip_at(th, spin);
            double x = std::cos(th) * q * lp * rx;
            double y = std::sin(th) * q * lp * ry;
            int32_t col = q > 0.8 ? (heat > 1.1 ? KFA_WHITE : pal[6]) : (q > 0.55 ? pal[5] : (q > 0.32 ? pal[4] : pal[3]));
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, col, q > 0.3 ? 1.0 : q / 0.3);
            if (q > 0.4 && (j % 2) == 0) {
                double t2 = th - 0.32;
                double x2 = std::cos(t2) * q * 0.94 * lp * rx;
                double y2 = std::sin(t2) * q * 0.94 * lp * ry;
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x2, y2, q > 0.7 ? pal[4] : pal[3], 0.85);
            }
        }
    }
    int ly_min = ph, ly_max = -1;
    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, 0.0, 0.0, rx * 0.45, pal[3], 0.35 * heat, ly_min, ly_max);
    ret_int(r_ret, kfa_pack_ly(ly_min, ly_max));
}

// 4. kfa_spawn_portal_lip(C, L, lx0, lx1, pal, pi, pf) -> span
// pi: [pw, ph, pox, poy, near_flag]
// pf: [ptx, pty, pfx, fd, lk, rx, ry, spin, heat]
static void fn_kfa_spawn_portal_lip(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *pal = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    bool near = pi[4] != 0;
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double rx = pf[5], ry = pf[6], spin = pf[7], heat = pf[8];
    if (rx < 1.0 || pw <= 0 || ph <= 0) { ret_int(r_ret, -1); return; }
    int n = (int)std::ceil(rx * 7.0);
    double inv_n = 1.0 / (double)n;
    double glow_k = (near ? 0.3 : 0.2) * std::min(1.4, heat);
    int ly_min = ph, ly_max = -1;
    for (int j = 0; j < n; ++j) {
        double th = ((double)j * inv_n) * KFA_TAU;
        double s = std::sin(th);
        if ((s >= 0.0) != near) continue;
        double l = kfa_portal_lip_at(th, spin);
        double cs = std::cos(th);
        double x = cs * rx * l;
        double y = s * ry * l;
        double f = noise1(th * 9.0 + spin * 3.0, 13);
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, cs * (rx * l + 1.2), s * (ry * l + 1.0), pal[1], 1.0);
        int32_t col = near ? ((f > -0.3 || heat > 1.1) ? KFA_WHITE : pal[6]) : (f > 0.2 ? pal[6] : pal[5]);
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, col, 1.0);
        if ((j % 6) == 0) {
            sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 7.0, pal[5], glow_k, ly_min, ly_max);
        }
    }
    ret_int(r_ret, kfa_pack_ly(ly_min, ly_max));
}

// 5. kfa_spawn_portal_burst(C, pal, pi, pf)
// pi: [pw, ph, pox, poy]
// pf: [ptx, pty, pfx, fd, w0, top, bot, t]
static void fn_kfa_spawn_portal_burst(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    const int32_t *pal = arg_pi32_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double w0 = pf[4], top = pf[5], bot = pf[6], t = pf[7];
    double ax = ptx + (-w0 - 1.0) * pfx, bx = ptx + (w0 + 1.0) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + top), poy);
    int sy1 = std::min((int)std::ceil(pty + bot), poy + ph - 1);
    bool opaque = !(fd < 1.0);
    double inv_span = 1.0 / (top - bot);
    for (int sy = sy0; sy <= sy1; ++sy) {
        double y = (double)sy + 0.5 - pty;
        double u = (y - bot) * inv_span;
        double half = w0 * std::pow(1.0 - u, 0.8) * (0.85 + 0.15 * std::sin(y * 0.7 + t * 40.0));
        double denom = std::isnan(half) ? half : std::max(0.5, half);
        int row = (sy - poy) * pw - pox;
        int by = (sy & 3) << 2;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double x = ((double)sx + 0.5 - ptx) * pfx;
            double d = std::fabs(x) / denom;
            if (d > 1.0) continue;
            int32_t col = d < 0.35 ? KFA_WHITE : (d < 0.7 ? pal[6] : pal[5]);
            if (opaque || fd > BAYER[by | (sx & 3)]) C[row + sx] = col;
        }
    }
}

// 6. kfa_disintegrate_update(mx, my, mvx, mvy, mlife, mmax, mc, mkind, mlift, mcool, mown, mrest, mseed, pi, pf) -> new_n
static void fn_kfa_disintegrate_update(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 15) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *pi = arg_pi32_const(args[13]);
    int n = pi[0];
    if (n <= 0) { ret_int(r_ret, 0); return; }
    double *mx = arg_pf64(args[0]);
    double *my = arg_pf64(args[1]);
    double *mvx = arg_pf64(args[2]);
    double *mvy = arg_pf64(args[3]);
    double *mlife = arg_pf64(args[4]);
    double *mmax = arg_pf64(args[5]);
    int32_t *mc = arg_pi32(args[6]);
    int32_t *mkind = arg_pi32(args[7]);
    double *mlift = arg_pf64(args[8]);
    int32_t *mcool = arg_pi32(args[9]);
    int32_t *mown = arg_pi32(args[10]);
    int32_t *mrest = arg_pi32(args[11]);
    double *mseed = arg_pf64(args[12]);
    const double *pf = arg_pf64_const(args[14]);
    double dt = pf[0], t = pf[1], W = pf[2], g = pf[3];

    bool any_dead = false;
    for (int i = n - 1; i >= 0; --i) {
        double lf = mlife[i] - dt;
        mlife[i] = lf;
        if (lf <= 0.0) {
            mkind[i] = -1;
            any_dead = true;
            continue;
        }
        int32_t kind = mkind[i];
        if (kind == 2) {
            if (mrest[i] != 0) continue;
            double vx = mvx[i], vy = mvy[i], x = mx[i], y = my[i];
            vx += (W * 30.0 * g - vx * 1.2) * dt;
            vy += 260.0 * dt - vy * 1.2 * dt;
            x += vx * dt;
            double ny = y + vy * dt;
            if (vy > 0.0 && ny >= -0.5) {
                if (vy > 50.0) {
                    vy *= -0.35;
                    vx *= 0.6;
                    y = -0.6;
                } else {
                    mrest[i] = 1;
                    y = -0.5;
                }
            } else {
                y = ny;
            }
            mvx[i] = vx; mvy[i] = vy; mx[i] = x; my[i] = y;
            continue;
        }
        double age = mmax[i] - lf;
        double k = std::min(1.0, age / 0.15);
        double x = mx[i], y = my[i], vx = mvx[i], vy = mvy[i];
        double fx = W * (100.0 * g + 30.0 * noise2(x * 0.07, y * 0.07 - t * 0.8, 3)) * k;
        double fy = (-30.0 * mlift[i] + 42.0 * noise2(x * 0.06 + 40.0, y * 0.06 - t * 1.1, 5)) * k;
        double drag = (kind == 1) ? 3.0 : 1.5;
        vx += (fx - vx * drag) * dt;
        vy += (fy - vy * drag) * dt;
        x += vx * dt;
        y += vy * dt;
        mvx[i] = vx; mvy[i] = vy; mx[i] = x; my[i] = y;
    }
    int out_n = n;
    if (any_dead) {
        int dst = 0;
        for (int i = 0; i < n; ++i) {
            if (mkind[i] < 0) continue;
            if (dst != i) {
                mx[dst] = mx[i]; my[dst] = my[i]; mvx[dst] = mvx[i]; mvy[dst] = mvy[i];
                mlife[dst] = mlife[i]; mmax[dst] = mmax[i]; mc[dst] = mc[i];
                mkind[dst] = mkind[i]; mlift[dst] = mlift[i]; mcool[dst] = mcool[i];
                mown[dst] = mown[i]; mrest[dst] = mrest[i]; mseed[dst] = mseed[i];
            }
            ++dst;
        }
        out_n = dst;
    }
    ret_int(r_ret, out_n);
}

// 7. kfa_disintegrate_draw_motes(C, L, lx0, lx1, mx, my, mvx, mvy, mlife, mmax, mc, mkind, mcool, mown, mseed, cool_flat, pi, pf) -> span
static void fn_kfa_disintegrate_draw_motes(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 18) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *pi = arg_pi32_const(args[16]);
    int n = pi[0], pw = pi[1], ph = pi[2], pox = pi[3], poy = pi[4];
    int32_t F5 = pi[5];
    if (n <= 0 || pw <= 0 || ph <= 0) { ret_int(r_ret, -1); return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *mx = arg_pf64_const(args[4]);
    const double *my = arg_pf64_const(args[5]);
    const double *mvx = arg_pf64_const(args[6]);
    const double *mvy = arg_pf64_const(args[7]);
    const double *mlife = arg_pf64_const(args[8]);
    const double *mmax = arg_pf64_const(args[9]);
    const int32_t *mc = arg_pi32_const(args[10]);
    const int32_t *mkind = arg_pi32_const(args[11]);
    const int32_t *mcool = arg_pi32_const(args[12]);
    const int32_t *mown = arg_pi32_const(args[13]);
    const double *mseed = arg_pf64_const(args[14]);
    const int32_t *cool_flat = arg_pi32_const(args[15]);
    const double *pf = arg_pf64_const(args[17]);
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4], t = pf[5];
    int ly_min = ph, ly_max = -1;
    for (int i = 0; i < n; ++i) {
        double lf = mlife[i], mx_l = mmax[i];
        double age = mx_l - lf;
        double k2 = lf / mx_l;
        double a = k2 < 0.35 ? (k2 / 0.35) : 1.0;
        const int32_t *cool = cool_flat + (mcool[i] * 4);
        int32_t kind = mkind[i];
        int32_t col;
        if (age < 0.034) col = color_mix((uint32_t)mc[i], 0xFFFFFFFFu, 0.55);
        else if (age < 0.06) col = KFA_WHITE;
        else if (age < 0.15) col = cool[0];
        else {
            double u = (age - 0.15) / std::max(0.05, mx_l - 0.15);
            int32_t cc = cool[1 + std::min(2, (int)std::floor(u * 3.0))];
            col = (mown[i] != 0 && u < 0.5) ? color_mix((uint32_t)mc[i], (uint32_t)cc, 0.55) : cc;
            if (kind == 0 && std::sin(t * 21.0 + mseed[i]) > 0.8) col = cool[0];
        }
        double x = mx[i], y = my[i];
        if (kind == 2) {
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, col, a);
            sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 3.0, F5, 0.3 * k2, ly_min, ly_max);
            continue;
        }
        double vx = mvx[i], vy = mvy[i];
        double sp = std::sqrt(vx * vx + vy * vy);
        double inv_sp = sp != 0.0 ? (1.0 / sp) : 1.0;
        double ux = vx * inv_sp, uy = vy * inv_sp;
        if (sp > 30.0 && kind == 0) {
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x - ux * 1.2, y - uy * 1.2, sp_color_scale((uint32_t)col, 0.6), a * 0.85);
        }
        if (sp > 85.0 && kind == 0) {
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x - ux * 2.4, y - uy * 2.4, sp_color_scale((uint32_t)col, 0.4), a * 0.6);
        }
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, col, a);
        if (k2 > 0.15) {
            sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 2.5, col, (kind == 1 ? 0.16 : 0.11) * k2, ly_min, ly_max);
        }
    }
    ret_int(r_ret, kfa_pack_ly(ly_min, ly_max));
}

// 8. kfa_disintegrate_draw_body(C, bx, by, bmx, bmy, bc, bedge, bkey, bgone, cell_idx, pal, pi, pf)
static void fn_kfa_disintegrate_draw_body(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 13) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *pi = arg_pi32_const(args[11]);
    int nb = pi[0], bw = pi[1], bh = pi[2], pw = pi[3], ph = pi[4], pox = pi[5], poy = pi[6];
    int mode = pi[7]; // 0 = t<FLASH, 1 = white, 2 = peeling
    if (nb <= 0 || pw <= 0 || ph <= 0) return;
    int32_t *C = arg_pi32(args[0]);
    const int32_t *bx = arg_pi32_const(args[1]);
    const int32_t *by = arg_pi32_const(args[2]);
    const int32_t *bmx = arg_pi32_const(args[3]);
    const int32_t *bmy = arg_pi32_const(args[4]);
    const int32_t *bc = arg_pi32_const(args[5]);
    const int32_t *bedge = arg_pi32_const(args[6]);
    const double *bkey = arg_pf64_const(args[7]);
    const int32_t *bgone = arg_pi32_const(args[8]);
    const int32_t *cell_idx = arg_pi32_const(args[9]);
    const int32_t *pal = arg_pi32_const(args[10]);
    const double *pf = arg_pf64_const(args[12]);
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], shake = pf[4], f = pf[5];
    int32_t F4 = pal[4], F5 = pal[5], F6 = pal[6];
    for (int i = 0; i < nb; ++i) {
        if (bgone[i] != 0) continue;
        int32_t col;
        if (mode == 1) {
            col = bedge[i] != 0 ? F6 : KFA_WHITE;
        } else if (mode == 0) {
            col = bedge[i] != 0 ? color_mix((uint32_t)bc[i], (uint32_t)F6, 0.7) : color_mix((uint32_t)bc[i], (uint32_t)F5, 0.25);
        } else {
            double d = bkey[i] - f;
            int my = bmy[i] - 1, mx = bmx[i];
            bool above = (my < 0 || my >= bh || mx < 0 || mx >= bw);
            if (!above) {
                int ci = cell_idx[my * bw + mx];
                above = (ci < 0 || bgone[ci] != 0);
            }
            if (above && d < 0.06) col = KFA_WHITE;
            else if (d < 0.03) col = color_mix((uint32_t)bc[i], (uint32_t)F6, 0.7);
            else if (d < 0.1) col = color_mix((uint32_t)bc[i], (uint32_t)F5, 0.4);
            else if (bedge[i] != 0) col = color_mix((uint32_t)bc[i], (uint32_t)F5, 0.5);
            else col = color_mix((uint32_t)bc[i], (uint32_t)F4, 0.16);
        }
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)bx[i] + shake, (double)by[i], col, 1.0);
    }
}

// 9. kfa_egg_hatch_draw(C, L, lx0, lx1, egg_c, egg_lit, egg_crack, egg_near, zig, pal, glow_c, pi, pf) -> span
// pi: [pw, ph, pox, poy, st, popped, SPK]
// pf: [ptx, pty, pfx, fd, lk, ca, sa, g, t, w0, w1, w2]
static void fn_kfa_egg_hatch_draw(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 13) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *egg_c = arg_pi32_const(args[4]);
    const double *egg_lit = arg_pf64_const(args[5]);
    const int32_t *egg_crack = arg_pi32_const(args[6]);
    const double *egg_near = arg_pf64_const(args[7]);
    const int32_t *zig = arg_pi32_const(args[8]);
    const int32_t *F = arg_pi32_const(args[9]);
    const int32_t *Gcol = arg_pi32_const(args[10]);
    const int32_t *pi = arg_pi32_const(args[11]);
    const double *pf = arg_pf64_const(args[12]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int st = pi[4];
    bool popped = pi[5] != 0;
    int32_t SPK = pi[6];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double ca = pf[5], sa = pf[6], g = pf[7], t = pf[8];
    double wobs[3] = {pf[9], pf[10], pf[11]};
    constexpr int EW = 16, EH = 20;

    auto zig_at = [&](int x) -> int {
        int idx = std::min(EW - 1, std::max(0, x + EW / 2));
        return zig[idx];
    };
    auto cell_at = [&](int x, int y) -> int {
        int gx = x + EW / 2;
        if (gx < 0 || gx >= EW || y < 0 || y >= EH) return -1;
        int idx = y * EW + gx;
        return egg_c[idx] != 0 ? idx : -1;
    };
    auto crack_at = [&](int x, int y) -> int {
        int gx = x + EW / 2;
        if (gx < 0 || gx >= EW || y < 0 || y >= EH) return -1;
        return egg_crack[y * EW + gx];
    };

    double ax = ptx + (-12.0) * pfx, bx = ptx + 12.0 * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty - (double)EH - 4.0), poy);
    int sy1 = std::min((int)std::ceil(pty + 1.0), poy + ph - 1);
    int64_t t20 = (int64_t)(t * 20.0);
    bool opaque = !(fd < 1.0);
    int ly_min = ph, ly_max = -1;
    static constexpr int DD[4][2] = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}};

    for (int sy = sy0; sy <= sy1; ++sy) {
        double y = (double)sy + 0.5 - pty;
        int row = (sy - poy) * pw - pox;
        int by = (sy & 3) << 2;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double x = ((double)sx + 0.5 - ptx) * pfx;
            int ux = (int)std::floor(x * ca + y * sa);
            int uy = (int)std::floor(x * sa - y * ca);
            int ei = cell_at(ux, uy);
            bool inside = (ei >= 0) && !(popped && uy >= zig_at(ux));
            int32_t out_c = 0, out_l = 0;
            double out_k = 0.0;
            if (!inside) {
                bool nb = false;
                for (int d = 0; d < 4; ++d) {
                    int nx = ux + DD[d][0], ny = uy + DD[d][1];
                    if (cell_at(nx, ny) >= 0 && !(popped && ny >= zig_at(nx))) {
                        nb = true;
                        break;
                    }
                }
                if (nb && !(popped && uy >= zig_at(ux) && uy <= zig_at(ux) + 1)) {
                    out_c = F[0];
                }
            } else {
                int cs = crack_at(ux, uy);
                if (popped) {
                    if (uy >= zig_at(ux) - 1) {
                        out_c = g > 0.9 ? KFA_WHITE : (g > 0.4 ? Gcol[2] : (g > 0.12 ? Gcol[1] : F[4]));
                        out_k = 0.25 * g;
                        out_l = Gcol[1];
                    } else {
                        out_c = egg_c[ei];
                    }
                } else if (cs >= 0 && cs < st) {
                    bool fresh = (t - wobs[cs]) < 0.17;
                    out_c = fresh ? KFA_WHITE : (h3(ux, uy, t20) < 0.25 + 0.1 * (double)st ? Gcol[1] : Gcol[0]);
                    out_k = 0.14 + 0.06 * (double)st;
                    out_l = Gcol[1];
                } else {
                    int c_up = crack_at(ux, uy + 1);
                    int c_rt = crack_at(ux + 1, uy);
                    if ((c_up >= 0 && c_up < st) || (c_rt >= 0 && c_rt < st)) {
                        out_c = egg_lit[ei] > 0.3 ? F[2] : F[1];
                    } else {
                        double dn = st > 0 ? egg_near[(st - 1) * (EW * EH) + ei] : 9.0;
                        double k = std::min(1.0, g * 1.5);
                        int32_t ec = egg_c[ei];
                        int32_t base = (st > 0 && ec != SPK) ? color_mix((uint32_t)ec, (uint32_t)Gcol[0], 0.05 * (double)st * k) : ec;
                        if (dn < 1.6) out_c = color_mix((uint32_t)base, (uint32_t)Gcol[1], (st >= 2 ? 0.32 : 0.2) * k);
                        else if (dn < 2.7 && st >= 2) out_c = color_mix((uint32_t)base, (uint32_t)Gcol[1], 0.14 * k);
                        else out_c = base;
                    }
                }
            }
            if (out_c != 0 && (opaque || fd > BAYER[by | (sx & 3)])) C[row + sx] = out_c;
            if (out_k > 0.0) {
                uint32_t lc = out_l != 0 ? (uint32_t)out_l : (uint32_t)out_c;
                kfa_add_light_at(L, lx0, lx1, pw, ph, pox, poy, sx, sy, lc, out_k * lk, ly_min, ly_max);
            }
        }
    }
    ret_int(r_ret, kfa_pack_ly(ly_min, ly_max));
}

// =========================================================================
// FIRE KERNELS
// =========================================================================

// 10. kfa_fire_flame_blade(C, H, lw, lh, ri, pi, pf)
// pi: [nL, pw, ph, pox, poy, n_seed]
// pf: [ptx, pty, pfx, fd, x, y, ux, uy, len_f, w_f, bend, t, D, jit, wob]
static void fn_kfa_fire_flame_blade(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    const int32_t *H = arg_pi32_const(args[1]);
    const double *lw_a = arg_pf64_const(args[2]);
    const double *lh_a = arg_pf64_const(args[3]);
    const int32_t *ri_a = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);
    int nL = pi[0], pw = pi[1], ph = pi[2], pox = pi[3], poy = pi[4];
    int64_t n_seed = pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double x = pf[4], y = pf[5], ux = pf[6], uy = pf[7], len_f = pf[8], w_f = pf[9];
    double bend = pf[10], t = pf[11], D = pf[12], jit = pf[13], wob = pf[14];
    if (len_f < 1.0 || nL <= 0 || pw <= 0 || ph <= 0) return;
    KfaLayer layers[12];
    int cnt = std::min(nL, 12);
    for (int i = 0; i < cnt; ++i) layers[i] = {lw_a[i], lh_a[i], ri_a[i]};
    kfa_flame_blade_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, ux, uy, len_f, w_f, bend, t, D, n_seed, H, layers, cnt, jit, wob);
}

// 11. kfa_fire_sim_puffs(C, L, lx0, lx1, H, fk, fx, fy, flife, fmax, fsz, fsd, fdly, fflg, pi, pf) -> span
// pi: [n, pw, ph, pox, poy, want_back, nH]
// pf: [ptx, pty, pfx, fd, lk]
static void fn_kfa_fire_sim_puffs(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 16) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *pi = arg_pi32_const(args[14]);
    int n = pi[0], pw = pi[1], ph = pi[2], pox = pi[3], poy = pi[4];
    bool want_back = pi[5] != 0;
    int nH = pi[6];
    if (n <= 0 || pw <= 0 || ph <= 0) { ret_int(r_ret, -1); return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *H = arg_pi32_const(args[4]);
    const int32_t *fk = arg_pi32_const(args[5]);
    const double *fx = arg_pf64_const(args[6]);
    const double *fy = arg_pf64_const(args[7]);
    const double *flife = arg_pf64_const(args[8]);
    const double *fmax = arg_pf64_const(args[9]);
    const double *fsz = arg_pf64_const(args[10]);
    const double *fsd = arg_pf64_const(args[11]);
    const double *fdly = arg_pf64_const(args[12]);
    const int32_t *fflg = arg_pi32_const(args[13]);
    const double *pf = arg_pf64_const(args[15]);
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    int ly_min = ph, ly_max = -1;
    for (int i = 0; i < n; ++i) {
        if (fk[i] != 9 || fdly[i] > 0.0) continue;
        bool is_back = (fflg[i] & 4) != 0;
        if (is_back != want_back) continue;
        kfa_fire_puff_unrot(C, L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk,
            fx[i], fy[i], flife[i] / fmax[i], fsz[i], std::fmod(fsd[i], 1.0), H, nH, 0.18, 0.0, -1.0, ly_min, ly_max);
    }
    ret_int(r_ret, kfa_pack_ly(ly_min, ly_max));
}

// 12a & 12b. kfa_fire_burn_phase1 & phase2 (for fire/_lib.gd LIB.burn)
// phase1(C, H, smoke_ramp, tt_dx, tt_y, tt_h, tt_w, tt_env, tt_back, tt_n, puff_buf, pi, pf) -> puff_count
// pi: [pw, ph, pox, poy, nT, S, n_smoke, n_puffs, puff_cap, SMOKE_col]
// pf: [ptx, pty, pfx, fd, t, D, HC, X, Y, W, lean_k, smoke_l0, smoke_l1, smoke_size, wind]
static void fn_kfa_fire_burn_phase1(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 13) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    const int32_t *H = arg_pi32_const(args[1]);
    const int32_t *sr = arg_pi32_const(args[2]);
    const double *tt_dx = arg_pf64_const(args[3]);
    const double *tt_y = arg_pf64_const(args[4]);
    const double *tt_h = arg_pf64_const(args[5]);
    const double *tt_w = arg_pf64_const(args[6]);
    const double *tt_env = arg_pf64_const(args[7]);
    const int32_t *tt_back = arg_pi32_const(args[8]);
    const int32_t *tt_n = arg_pi32_const(args[9]);
    double *puff_buf = arg_pf64(args[10]);
    const int32_t *pi = arg_pi32_const(args[11]);
    const double *pf = arg_pf64_const(args[12]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int nT = pi[4];
    int64_t S = pi[5];
    int n_smoke = pi[6], n_puffs = pi[7], puff_cap = pi[8];
    uint32_t SMOKE_col = (uint32_t)pi[9];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double t = pf[4], D = pf[5], HC = pf[6], X = pf[7], Y = pf[8], W = pf[9];
    double lean_k = pf[10], sl0 = pf[11], sl1 = pf[12], smoke_size = pf[13], wind = pf[14];

    auto fla_at = [&](double tt) {
        return 0.74 + 0.16 * kfa_eval_N(tt, D, 7.3, S + 1) + 0.1 * kfa_eval_N(tt, D, 19.0, S + 2);
    };
    auto lean_at = [&](double tt) {
        return kfa_eval_N(tt, D, 0.67, S + 90) * lean_k;
    };
    auto height_at = [&](int i, double tt) {
        double h = tt_h[i];
        int64_t n = tt_n[i];
        double leap = std::max(0.0, kfa_eval_N(tt, D, 2.6, n + 70) - 0.55) * 1.4;
        return (h + 0.25 * h * kfa_eval_N(tt, D, 3.3, n) + h * leap) * (0.9 + 0.1 * fla_at(tt));
    };
    auto sweep_at = [&](int i, double tt, double h) {
        return kfa_eval_N(tt, D, 2.2, tt_n[i] + 40) * (1.0 + h * 0.08) + lean_at(tt) * h * 0.9 - std::clamp(tt_dx[i] * 0.3, -2.5, 2.5);
    };

    // Smoke loop
    for (int i = 0; i < n_smoke; ++i) {
        KfaRng r(kfa_hash2_u32(S + 300, i));
        double born = r.next() * D;
        double x0 = r.range(-W, W) * 0.7;
        double y0 = -HC * 0.8 - r.range(0.0, 6.0);
        double vx0 = r.range(-2.0, 2.0);
        double vy0 = -r.range(10.0, 17.0);
        double life0 = r.range(sl0, sl1);
        double s0 = r.range(0.7, 1.1) * smoke_size;
        for (double age = kfa_fposmod(t - born, D); age < life0; age += D) {
            KfaDrift xy = kfa_drift(x0, y0, vx0, vy0, age, wind, -20.0, 1.6, 1.0);
            double px = X + xy.x + kfa_eval_N(t - age, D, 0.8, S + 60) * (1.5 + 2.5 * age);
            kfa_fire_smoke_puff_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, px, Y + xy.y, 1.0 - age / life0, s0, SMOKE_col, false, 1.0, sr, 5);
        }
    }

    // Puffs loop
    int pcnt = 0;
    for (int j = 0; j < n_puffs; ++j) {
        KfaRng r(kfa_hash2_u32(S + 200, j));
        double born = r.next() * D;
        int idx = j % nT;
        double fire0 = r.range(0.14, 0.3);
        bool smokes = r.chance(0.45);
        double sl = r.range(0.8, 1.4);
        double ox0 = r.range(-1.0, 1.0);
        double oy0 = r.range(0.0, 4.0);
        double vx0 = r.range(-4.0, 4.0);
        double vy0 = -r.range(15.0, 30.0);
        double s0 = r.range(0.8, 1.6) * (0.8 + 0.6 * tt_env[idx]);
        double f0 = r.next();
        double life = fire0 + (smokes ? 1.4 : 0.0);
        for (double age = kfa_fposmod(t - born, D); age < life; age += D) {
            double tb = t - age;
            double hh = height_at(idx, tb);
            double tpx = X + tt_dx[idx] + sweep_at(idx, tb, hh) * 0.85;
            double tpy = Y + tt_y[idx] - hh * 0.88 + 3.0;
            KfaDrift xy = kfa_drift(tpx + ox0, tpy + oy0, vx0, vy0, std::min(age, fire0), 0.0, -95.0, 5.0, 3.2);
            if (age < fire0) {
                if (pcnt < puff_cap) {
                    int o = pcnt * 5;
                    puff_buf[o] = xy.x;
                    puff_buf[o + 1] = xy.y;
                    puff_buf[o + 2] = 1.0 - age / fire0;
                    puff_buf[o + 3] = s0;
                    puff_buf[o + 4] = f0;
                    ++pcnt;
                }
                continue;
            }
            if (age - fire0 > sl) continue;
            KfaDrift sy = kfa_drift(xy.x, xy.y, xy.vx * 0.6, xy.vy * 0.6 - 6.0, age - fire0, wind, -16.0, 1.6, 1.2);
            kfa_fire_smoke_puff_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, sy.x, sy.y, 1.0 - (age - fire0) / sl, s0 * 0.7, 0u, false, 1.0, sr, 5);
        }
    }

    // Back tongues then front tongues
    for (int pass = 0; pass < 2; ++pass) {
        for (int i = 0; i < nT; ++i) {
            bool is_back = tt_back[i] != 0;
            if ((pass == 0) != is_back) continue;
            double h = height_at(i, t);
            const KfaLayer *ly = is_back ? KFA_BACK_LAYERS : (tt_w[i] > 2.2 ? KFA_BIG_LAYERS : KFA_LAYERS);
            int nL = is_back ? 4 : (tt_w[i] > 2.2 ? 6 : 4);
            kfa_flame_tongue_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X + tt_dx[i], Y + tt_y[i], h, tt_w[i], sweep_at(i, t, h), t, D, tt_n[i], H, ly, nL, 0.5, 1.1 + h * 0.04);
        }
    }
    ret_int(r_ret, pcnt);
}

// phase2(C, L, lx0, lx1, H, tt_dx, tt_y, tt_h, tt_env, tt_n, puff_buf, pi, pf) -> span
// pi: [pw, ph, pox, poy, nT, S, n_licks, n_puffs_collected, n_embers, GLOW_col]
// pf: [ptx, pty, pfx, fd, lk, t, D, HC, X, Y, W, lean_k, G, glowR, fl]
static void fn_kfa_fire_burn_phase2(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 13) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *H = arg_pi32_const(args[4]);
    const double *tt_dx = arg_pf64_const(args[5]);
    const double *tt_y = arg_pf64_const(args[6]);
    const double *tt_h = arg_pf64_const(args[7]);
    const double *tt_env = arg_pf64_const(args[8]);
    const int32_t *tt_n = arg_pi32_const(args[9]);
    const double *puff_buf = arg_pf64_const(args[10]);
    const int32_t *pi = arg_pi32_const(args[11]);
    const double *pf = arg_pf64_const(args[12]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int nT = pi[4];
    int64_t S = pi[5];
    int n_licks = pi[6], pcnt = pi[7], n_embers = pi[8];
    int32_t GLOW_col = pi[9];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], D = pf[6], HC = pf[7], X = pf[8], Y = pf[9], W = pf[10];
    double lean_k = pf[11], G_val = pf[12], glowR = pf[13], fl = pf[14];
    int ly_min = ph, ly_max = -1;

    auto fla_at = [&](double tt) {
        return 0.74 + 0.16 * kfa_eval_N(tt, D, 7.3, S + 1) + 0.1 * kfa_eval_N(tt, D, 19.0, S + 2);
    };
    auto lean_at = [&](double tt) {
        return kfa_eval_N(tt, D, 0.67, S + 90) * lean_k;
    };
    auto height_at = [&](int i, double tt) {
        double h = tt_h[i];
        int64_t n = tt_n[i];
        double leap = std::max(0.0, kfa_eval_N(tt, D, 2.6, n + 70) - 0.55) * 1.4;
        return (h + 0.25 * h * kfa_eval_N(tt, D, 3.3, n) + h * leap) * (0.9 + 0.1 * fla_at(tt));
    };
    auto sweep_at = [&](int i, double tt, double h) {
        return kfa_eval_N(tt, D, 2.2, tt_n[i] + 40) * (1.0 + h * 0.08) + lean_at(tt) * h * 0.9 - std::clamp(tt_dx[i] * 0.3, -2.5, 2.5);
    };

    // Licks
    for (int j = 0; j < n_licks; ++j) {
        KfaRng r(kfa_hash2_u32(S + 220, j));
        double born = r.next() * D;
        int idx = j % nT;
        double vx0 = r.range(-3.0, 3.0);
        double vy0 = -r.range(12.0, 22.0);
        double s0 = r.range(0.9, 1.6) * (0.8 + 0.5 * tt_env[idx]);
        for (double age = kfa_fposmod(t - born, D); age < 0.26; age += D) {
            double tb = t - age;
            double hh = height_at(idx, tb);
            double tpx = X + tt_dx[idx] + sweep_at(idx, tb, hh) * 0.85;
            double tpy = Y + tt_y[idx] - hh * 0.88 + 3.0;
            kfa_fire_lick_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, tpx + vx0 * age, tpy - 2.0 + vy0 * age, 1.0 - age / 0.26, s0, H);
        }
    }

    // Fire puffs
    for (int i = 0; i < pcnt; ++i) {
        int o = i * 5;
        kfa_fire_puff_unrot(C, L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk,
            puff_buf[o], puff_buf[o + 1], puff_buf[o + 2], puff_buf[o + 3], puff_buf[o + 4], H, 9, 0.18, 0.0, -1.0, ly_min, ly_max);
    }

    // Embers
    int32_t EMB[4] = {H[1], H[2], H[4], H[6]};
    for (int j = 0; j < n_embers; ++j) {
        KfaRng r(kfa_hash2_u32(S + 500, j));
        double born = r.next() * D;
        double x0 = r.range(-W, W);
        double y0 = -r.range(HC * 0.3, HC * 0.8);
        double vx0 = r.range(-15.0, 15.0);
        double vy0 = -r.range(25.0, 60.0);
        double life0 = r.range(1.1, 2.4);
        double s0 = r.chance(0.15) ? 2.0 : r.range(1.0, 1.6);
        double a0 = r.range(0.0, 6.3);
        double b0 = r.range(0.0, 6.3);
        for (double age = kfa_fposmod(t - born, D); age < life0; age += D) {
            KfaDrift xy = kfa_drift(x0, y0, vx0, vy0, age, 0.0, -30.0, 1.6, 1.6);
            double ex = X + xy.x + 7.0 * (std::sin(age * 2.3 + a0) - std::sin(a0));
            double ey = Y + xy.y + 2.0 * (std::sin(age * 3.0 + b0) - std::sin(b0));
            kfa_fire_ember_unrot(C, L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, ex, ey, 1.0 - age / life0, s0, EMB, age * 40.0 + a0, ly_min, ly_max);
        }
    }

    if (G_val > 0.0) {
        double lx = X + lean_at(t) * 12.0;
        sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, lx, Y - HC * 0.35, glowR * 1.5, GLOW_col, 0.22 * fl * G_val, ly_min, ly_max);
        sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, lx, Y - HC * 0.75, glowR, GLOW_col, 0.34 * fl * G_val, ly_min, ly_max);
        sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, X, Y - HC * 0.2, glowR * 0.32, H[2], 0.2 * fl * G_val, ly_min, ly_max);
        sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, X, Y - 2.0, 8.0, H[0], 0.14 * fl * G_val, ly_min, ly_max);
    }
    ret_int(r_ret, kfa_pack_ly(ly_min, ly_max));
}

// 13. kfa_fire_tornado_draw(C, L, lx0, lx1, H, sr, pi, pf) -> span
// pi: [pw, ph, pox, poy, S, GLOW, SMOKE]
// pf: [ptx, pty, pfx, fd, lk, t, HT]
static void fn_kfa_fire_tornado_draw(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 8) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *H = arg_pi32_const(args[4]);
    const int32_t *sr = arg_pi32_const(args[5]);
    const int32_t *pi = arg_pi32_const(args[6]);
    const double *pf = arg_pf64_const(args[7]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int64_t S = pi[4];
    int32_t GLOW = pi[5];
    uint32_t SMOKE = (uint32_t)pi[6];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], HT = pf[6];
    constexpr double D = 2.0, SPIN = 3.0;
    double ph_v = t / D;
    int32_t EMB[4] = {H[1], H[2], H[4], H[6]};
    int ly_min = ph, ly_max = -1;

    auto cx_at = [&](double v, double tt) {
        return 3.2 * std::sin(v * 4.2 - (tt / D) * KFA_TAU * 2.0) * v + 2.0 * std::sin((tt / D) * KFA_TAU) * v;
    };
    auto rad_at = [&](double v) {
        return 3.5 + 15.0 * std::pow(v, 1.35);
    };
    auto spin_at = [&](double v, double tt) {
        return (tt / D) * KFA_TAU * SPIN + v * 5.5;
    };

    struct Orbit { double x, y, z, k, vx, vy; bool big; };
    std::vector<Orbit> orbit;
    orbit.reserve(64);
    for (int i = 0; i < 30; ++i) {
        KfaRng r(kfa_hash2_u32(S + 500, i));
        double born = r.next() * D;
        double v0 = r.range(0.02, 0.7), rise = r.range(0.12, 0.3);
        double a0 = r.range(0.0, KFA_TAU), w = r.range(4.0, 7.0);
        double out = r.range(4.0, 12.0), life = r.range(1.2, 2.4);
        bool big = r.chance(0.2);
        for (double age = kfa_fposmod(t - born, D); age < life; age += D) {
            double v = v0 + rise * age;
            double ov = std::min(1.0, v);
            double R = rad_at(ov) + out + age * 4.0;
            double a = a0 + w * age;
            double k = 1.0 - age / life;
            double sa = std::sin(a), ca = std::cos(a);
            orbit.push_back({cx_at(ov, t) + ca * R, -v * HT + sa * R * 0.28, sa, k, -sa * R * w, ca * R * w * 0.28, big});
        }
    }

    auto draw_embers = [&](bool front) {
        for (const auto &e : orbit) {
            if ((e.z >= 0.0) != front || e.k <= 0.0) continue;
            double sp = std::sqrt(e.vx * e.vx + e.vy * e.vy);
            if (sp == 0.0) sp = 1.0;
            double Llen = std::min(5.0, 1.0 + sp * 0.025);
            int32_t c = e.k > 0.6 ? EMB[0] : (e.k > 0.3 ? EMB[1] : EMB[2]);
            int32_t tail = front ? EMB[3] : H[7];
            kfa_line_fn_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd,
                e.x - (e.vx / sp) * Llen, e.y - (e.vy / sp) * Llen, e.x, e.y,
                [&](double u) { return u > 0.6 ? c : tail; },
                [](double) { return 1.0; });
            if (front) sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, e.x, e.y, 4.0, c, 0.4 * e.k, ly_min, ly_max);
            else sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, e.x, e.y, 3.0, c, 0.15 * e.k, ly_min, ly_max);
        }
    };

    auto draw_ring = [&](bool front) {
        for (int i = 0; i < 12; ++i) {
            double a = ((double)i / 12.0) * KFA_TAU + ph_v * KFA_TAU * 2.0;
            double z = std::sin(a);
            if ((z >= 0.0) != front) continue;
            int64_t n = (S * 3 + i) * 19;
            double R = 12.0 + 2.0 * kfa_eval_N(t, D, 2.0, n);
            double x = std::cos(a) * R;
            double y = z * R * 0.25;
            double h = (5.0 + 5.0 * (0.5 + 0.5 * kfa_eval_N(t, D, 5.0, n + 1))) * (front ? 1.0 : 0.8);
            kfa_flame_tongue_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, h, 1.6, -std::cos(a + KFA_PI * 0.5) * 3.0, t, D, n, H, front ? KFA_LAYERS : KFA_BACK_LAYERS, 4);
        }
    };

    // Smoke
    for (int i = 0; i < 20; ++i) {
        KfaRng r(kfa_hash2_u32(S + 300, i));
        double born = r.next() * D;
        double a0 = r.range(0.0, KFA_TAU), life = r.range(1.2, 2.0), s0 = r.range(2.5, 4.0), vy = -r.range(12.0, 22.0);
        for (double age = kfa_fposmod(t - born, D); age < life; age += D) {
            double R = rad_at(1.0) * (0.8 + age * 0.5);
            double a = a0 + age * 3.0;
            double x = cx_at(1.0, t - age) + std::cos(a) * R;
            double y = -HT - 2.0 + vy * age + std::sin(a) * R * 0.25;
            kfa_fire_smoke_puff_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, 1.0 - age / life, s0, SMOKE, false, 1.0, sr, 5);
        }
    }

    kfa_floor_light_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, 0.0, 0.5, 40.0, 8.0, (uint32_t)GLOW, 0.4, ly_min, ly_max);
    draw_embers(false);
    draw_ring(false);

    double fl = 0.85 + 0.15 * kfa_eval_N(t, D, 7.0, S + 1);
    int y_lim = (int)std::floor(-HT * 1.2);
    for (int y = 0; (double)y >= -HT * 1.2; --y) {
        double v = (double)(-y) / HT;
        double vv = std::min(1.0, v);
        double c = cx_at(vv, t);
        double r = rad_at(vv) * (1.0 + 0.08 * kfa_eval_N(t, D, 3.0, S + 2, (double)y * 0.1));
        double sp = spin_at(v, t);
        double cut = kfa_clamp((v - 0.72) / 0.42);
        double lickL = 0.3 * std::max(0.0, kfa_pnoise((double)(-y) * 0.22 + ph_v * 18.0, 18.0, S + 3));
        double lickR = 0.3 * std::max(0.0, kfa_pnoise((double)(-y) * 0.22 + ph_v * 18.0 + 9.0, 18.0, S + 4));
        int x0 = (int)std::floor(c - r * 1.35);
        int x1 = (int)std::ceil(c + r * 1.35);
        double inv_r = 1.0 / r;
        for (int x = x0; x <= x1; ++x) {
            double dx = ((double)x + 0.5 - c) * inv_r;
            double edge = 1.0 + (dx < 0.0 ? lickL : lickR);
            double adx = std::fabs(dx);
            if (adx > edge) continue;
            double th = std::asin(kfa_clamp(dx, -1.0, 1.0));
            double depth = std::cos(th);
            double tear = 0.18 * kfa_pnoise((double)y * 0.45 + dx * 2.0 - ph_v * 30.0, 30.0, S + 6);
            double band = 0.5 + 0.5 * std::sin((th + sp + tear) * 3.0);
            double streak = band * band * band;
            if (cut > 0.0 && band < 0.35 + cut * 0.6 + 0.1 * kfa_pnoise((double)x * 0.7 + ph_v * 20.0, 20.0, S + 5)) continue;
            double heat = adx > 1.0 ? (0.3 - (adx - 1.0) * 1.5) : (0.22 + 0.36 * depth + 0.5 * streak - 0.22 * vv + 0.1 * (1.0 - vv) - 0.25 * cut);
            heat *= fl;
            int32_t col;
            if (heat > 0.95) col = H[0];
            else if (heat > 0.82) col = H[1];
            else if (heat > 0.7) col = H[2];
            else if (heat > 0.58) col = H[3];
            else if (heat > 0.46) col = H[4];
            else if (heat > 0.34) col = H[5];
            else if (heat > 0.2) col = H[6];
            else col = H[7];
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, col, 1.0);
        }
        if ((y % 10) == 0 && v <= 1.0) {
            sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, c, (double)y, r * 2.0 + 8.0, GLOW, 0.22 * fl, ly_min, ly_max);
        }
    }
    (void)y_lim;

    // 70 fire puffs
    for (int i = 0; i < 70; ++i) {
        KfaRng r(kfa_hash2_u32(S + 200, i));
        double born = r.next() * D;
        double v = r.range(0.05, 0.95);
        int side = r.sign_r();
        double sp = r.range(20.0, 50.0), life = r.range(0.25, 0.5), s0 = r.range(1.4, 2.8), f0 = r.next();
        for (double age = kfa_fposmod(t - born, D); age < life; age += D) {
            double tb = t - age;
            double x0 = cx_at(v, tb) + (double)side * rad_at(v);
            double y0 = -v * HT;
            KfaDrift xy = kfa_drift(x0, y0, (double)side * sp, -sp * 0.6, age, 0.0, -60.0, 3.0, 3.0);
            kfa_fire_puff_unrot(C, L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk,
                xy.x, xy.y, 1.0 - age / life, s0, f0, H, 9, 0.1, -(double)side * 0.6, -0.8, ly_min, ly_max);
        }
    }

    draw_ring(true);
    draw_embers(true);
    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, 0.0, -HT * 0.5, 80.0, GLOW, 0.28 * fl, ly_min, ly_max);
    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, 0.0, -6.0, 18.0, H[2], 0.3 * fl, ly_min, ly_max);
    ret_int(r_ret, kfa_pack_ly(ly_min, ly_max));
}

// 14. kfa_fire_breath_draw(C, L, lx0, lx1, H, sr, pi, pf) -> span
// pi: [pw, ph, pox, poy, S, GLOW, SMOKE]
// pf: [ptx, pty, pfx, fd, lk, t, A, V]
static void fn_kfa_fire_breath_draw(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 8) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *H = arg_pi32_const(args[4]);
    const int32_t *sr = arg_pi32_const(args[5]);
    const int32_t *pi = arg_pi32_const(args[6]);
    const double *pf = arg_pf64_const(args[7]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int64_t S = pi[4];
    int32_t GLOW = pi[5];
    uint32_t SMOKE = (uint32_t)pi[6];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], A = pf[6], V = pf[7];
    constexpr double D = 1.5;
    int32_t SPARKS[4] = {H[1], H[2], H[4], H[5]};
    int32_t EMB[4] = {H[1], H[2], H[4], H[6]};
    int ly_min = ph, ly_max = -1;

    auto roar_at = [&](double tt) { return 0.85 + 0.15 * kfa_eval_N(tt, D, 3.0, S + 1); };
    auto sway_at = [&](double tt) { return kfa_eval_N(tt, D, 1.3, S + 2) * 0.05; };

    struct FireItem { double age, x, y, e, fl, s, f; };
    struct SmokeItem { double sa, x, y, sl, s; };
    std::vector<FireItem> fire;
    std::vector<SmokeItem> smoke;
    fire.reserve(256);
    smoke.reserve(128);

    for (int i = 0; i < 260; ++i) {
        KfaRng r(kfa_hash2_u32(S + 100, i));
        double born = r.next() * D;
        double e = r.range(-1.0, 1.0);
        double fl = r.range(0.42, 0.8) * (1.0 - 0.3 * std::fabs(e));
        bool sm = r.chance(0.2 + 0.4 * std::fabs(e));
        double sp = r.range(0.75, 1.1);
        double sl = r.range(0.5, 0.85);
        double s = r.range(3.0, 5.2);
        double f = r.next();
        double ox = r.range(4.0, 10.0);
        double life = fl + (sm ? 0.85 : 0.0);
        for (double age = kfa_fposmod(t - born, D); age < life; age += D) {
            double tb = t - age;
            double a = e * A + sway_at(tb) - 0.04;
            double v = V * sp * roar_at(tb);
            double ta = std::min(age, fl);
            KfaDrift xy = kfa_drift(ox, e * 1.5, std::cos(a) * v, std::sin(a) * v, ta, 0.0, -100.0, 2.0, 2.4);
            if (age < fl) {
                fire.push_back({age, xy.x, xy.y, e, fl, s, f});
                continue;
            }
            if (!sm || age - fl > sl) continue;
            double sa = age - fl;
            KfaDrift sd = kfa_drift(xy.x, xy.y, xy.vx * 0.5, xy.vy * 0.6 - 8.0, sa, 0.0, -26.0, 1.8, 1.2);
            smoke.push_back({sa, sd.x, sd.y, sl, s});
        }
    }

    for (const auto &e : smoke) {
        kfa_fire_smoke_puff_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, e.x, e.y, 1.0 - e.sa / e.sl, e.s * 1.1, SMOKE, true, 0.7, sr, 5);
    }
    std::stable_sort(fire.begin(), fire.end(), [](const FireItem &a, const FireItem &b) { return a.age > b.age; });
    for (const auto &e : fire) {
        double u = e.age / e.fl;
        double edge = std::fabs(e.e);
        double size = e.s * (0.75 + 1.6 * u);
        double heat = std::min(0.999, std::pow(u, 1.5) * (0.85 + 0.2 * edge) + 0.3 * edge * edge);
        double tear = kfa_clamp((u - 0.32) / 0.2);
        kfa_fire_puff_unrot(C, L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk,
            e.x, e.y, 1.0 - heat, size * (1.0 - 0.55 * tear), e.f, H, 9, 0.1, -0.5, -0.86, ly_min, ly_max);
        if (tear > 0.0) {
            int64_t n = (int64_t)std::floor(e.f * 1e5);
            double h = size * (1.5 + 0.5 * kfa_eval_N(t, D, 4.0, n)) * (1.2 - heat * 0.6) * tear;
            const KfaLayer *ly = heat < 0.45 ? KFA_LAYERS : (heat < 0.72 ? KFA_BACK_LAYERS : KFA_COOL_LAYERS);
            int nL = heat < 0.45 ? 4 : (heat < 0.72 ? 4 : 3);
            kfa_flame_tongue_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd,
                e.x, e.y + size * 0.3, h, size * 0.5 * (1.1 - heat * 0.5), -h * 0.4 + kfa_eval_N(t, D, 2.5, n + 1) * 2.0, t, D, n, H, ly, nL, 0.5, 1.1);
        }
    }

    for (int i = 0; i < 6; ++i) {
        int64_t n = (S * 3 + i) * 19;
        int side = (i % 2 != 0) ? 1 : -1;
        double d = 18.0 + (double)(i >> 1) * 16.0 + kfa_eval_N(t, D, 2.0, n) * 4.0;
        double Llen = (9.0 + 5.0 * (0.5 + 0.5 * kfa_eval_N(t, D, 5.0, n + 1))) * (1.0 - d / 120.0);
        double ex = d, ey = (double)side * d * A * 0.85 - d * 0.06;
        kfa_flame_blade_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, ex, ey, 0.75, (double)side * 0.45 - 0.48, Llen, 1.6 + Llen * 0.08, -(double)side * 3.0, t, D, n, H, KFA_LAYERS, 4);
    }

    for (int i = 0; i < 70; ++i) {
        KfaRng r(kfa_hash2_u32(S + 250, i));
        double born = r.next() * D;
        double e = r.range(-0.6, 0.6), v = r.range(330.0, 470.0), life = r.range(0.12, 0.26), l = r.range(4.0, 9.0);
        for (double age = kfa_fposmod(t - born, D); age < life; age += D) {
            double a = e * A - 0.03;
            KfaDrift xy = kfa_drift(6.0, e * 2.0, std::cos(a) * v, std::sin(a) * v, age, 0.0, -60.0, 2.0, 2.0);
            double sp = std::sqrt(xy.vx * xy.vx + xy.vy * xy.vy);
            double k = 1.0 - age / life;
            double Llen = l * (sp / 400.0);
            int32_t c_hi = k > 0.5 ? H[0] : H[1];
            int32_t c_lo = k > 0.5 ? H[2] : H[3];
            kfa_line_fn_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd,
                xy.x - (xy.vx / sp) * Llen, xy.y - (xy.vy / sp) * Llen, xy.x, xy.y,
                [&](double u) { return u > 0.6 ? c_hi : c_lo; },
                [](double) { return 1.0; });
        }
    }

    static constexpr double JET[4][3] = {{42.0, 4.2, 0.0}, {32.0, 3.8, -0.08}, {30.0, 3.8, 0.08}, {20.0, 4.6, 0.0}};
    double rt = roar_at(t), sw = sway_at(t);
    for (int i = 0; i < 4; ++i) {
        int64_t n = (S * 5 + i) * 17;
        double Llen = JET[i][0] * rt * (0.85 + 0.2 * kfa_eval_N(t, D, 5.0, n));
        double aa = JET[i][2] + sw;
        kfa_flame_blade_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, 0.0, 0.0, std::cos(aa), std::sin(aa), Llen, JET[i][1], kfa_eval_N(t, D, 3.0, n + 3) * 3.0, t, D, n, H, KFA_LAYERS, 4, 0.5, 1.5);
    }

    for (int i = 0; i < 40; ++i) {
        KfaRng r(kfa_hash2_u32(S + 300, i));
        double born = r.next() * D;
        double d = r.range(4.0, 60.0), e = r.range(-1.0, 1.0), v = r.range(140.0, 280.0), life = r.range(0.25, 0.55);
        for (double age = kfa_fposmod(t - born, D); age < life; age += D) {
            double a = e * A * 1.8 - 0.12;
            KfaDrift xy = kfa_drift(d, e * d * A, std::cos(a) * v, std::sin(a) * v - 30.0, age, 0.0, 190.0, 2.0, 2.0);
            kfa_fire_spark_unrot(C, L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, xy.x, xy.y, xy.vx, xy.vy, 1.0 - age / life, SPARKS, ly_min, ly_max);
        }
    }

    for (int i = 0; i < 18; ++i) {
        KfaRng r(kfa_hash2_u32(S + 400, i));
        double born = r.next() * D;
        double x = r.range(50.0, 100.0), y = r.range(-14.0, 6.0), vx = r.range(10.0, 40.0), vy = -r.range(20.0, 50.0);
        double life = r.range(0.8, 1.4), s = r.chance(0.2) ? 2.0 : 1.0, ph0 = r.range(0.0, 6.3);
        for (double age = kfa_fposmod(t - born, D); age < life; age += D) {
            KfaDrift xy = kfa_drift(x, y, vx, vy, age, 0.0, -30.0, 1.6, 1.6);
            kfa_fire_ember_unrot(C, L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk,
                xy.x + 5.0 * (std::sin(age * 2.3 + ph0) - std::sin(ph0)), xy.y, 1.0 - age / life, s, EMB, age * 40.0 + ph0, ly_min, ly_max);
        }
    }

    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, 3.0, 0.0, 34.0 * rt, GLOW, 0.75 * rt, ly_min, ly_max);
    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, 3.0, 0.0, 10.0, H[0], 0.55, ly_min, ly_max);
    for (double d = 10.0; d < 126.0; d += 8.0) {
        sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, d, -d * 0.1, 10.0 + d * 0.2, GLOW, 0.32 * rt * (1.0 - d / 150.0), ly_min, ly_max);
    }
    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, 64.0, -12.0, 96.0, GLOW, 0.16 * rt, ly_min, ly_max);
    ret_int(r_ret, kfa_pack_ly(ly_min, ly_max));
}

// 15. kfa_campfire_draw(C, L, lx0, lx1, H, W, sr, ash, pi, pf) -> span
// pi: [pw, ph, pox, poy, S, GLOW, SMOKE]
// pf: [ptx, pty, pfx, fd, lk, t, HC]
static void fn_kfa_campfire_draw(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 10) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *H = arg_pi32_const(args[4]);
    const int32_t *W = arg_pi32_const(args[5]);
    const int32_t *sr = arg_pi32_const(args[6]);
    const int32_t *ASH = arg_pi32_const(args[7]);
    const int32_t *pi = arg_pi32_const(args[8]);
    const double *pf = arg_pf64_const(args[9]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int64_t S = pi[4];
    int32_t GLOW = pi[5];
    uint32_t SMOKE = (uint32_t)pi[6];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], HC = pf[6];
    constexpr double D = 3.0, CROSS = 0.56;
    int32_t SPARKS[4] = {H[1], H[2], H[4], H[5]};
    int32_t EMB[4] = {H[1], H[2], H[4], H[6]};
    int ly_min = ph, ly_max = -1;
    bool opaque = !(fd < 1.0);

    static constexpr double TONGUES[11][5] = {
        {-7.5, -7, 0.42, 1.8, 1}, {7.5, -7, 0.46, 1.8, 1}, {-3, -9, 0.78, 2.0, 1}, {3.2, -9, 0.82, 2.0, 1},
        {-12, -3, 0.14, 1.3, 0}, {12.5, -3, 0.16, 1.3, 0}, {-9.5, -4.5, 0.3, 1.9, 0}, {9.5, -4.5, 0.34, 1.9, 0},
        {-5, -6, 0.6, 2.6, 0}, {5.2, -6, 0.66, 2.6, 0}, {0, -7, 1, 3.4, 0},
    };
    struct Tng { double dx, y, h, w, env; int back; int64_t n; };
    Tng T[11];
    KfaRng R((uint32_t)S);
    for (int i = 0; i < 11; ++i) {
        double dx = TONGUES[i][0] + R.range(-0.4, 0.4);
        double hh = 3.0 + HC * TONGUES[i][2] * R.range(0.92, 1.08);
        double ww = TONGUES[i][3] * R.range(0.9, 1.1);
        T[i] = {dx, TONGUES[i][1], hh, ww, TONGUES[i][2], (int)TONGUES[i][4], (S * 7 + i) * 13};
    }

    auto fla_at = [&](double tt) { return 0.74 + 0.16 * kfa_eval_N(tt, D, 7.3, S + 1) + 0.1 * kfa_eval_N(tt, D, 19.0, S + 2); };
    auto lean_at = [&](double tt) { return kfa_eval_N(tt, D, 0.67, S + 90) * 0.12; };
    auto height_at = [&](int i, double tt) {
        double h = T[i].h;
        int64_t n = T[i].n;
        double leap = std::max(0.0, kfa_eval_N(tt, D, 2.6, n + 70) - 0.55) * 1.4;
        return (h + 0.25 * h * kfa_eval_N(tt, D, 3.3, n) + h * leap) * (0.9 + 0.1 * fla_at(tt));
    };
    auto sweep_at = [&](int i, double tt, double h) {
        return kfa_eval_N(tt, D, 2.2, T[i].n + 40) * (1.0 + h * 0.08) + lean_at(tt) * h * 0.9 - std::clamp(T[i].dx * 0.3, -2.5, 2.5);
    };
    auto draw_tongue = [&](int i) {
        double h = height_at(i, t);
        const KfaLayer *ly = T[i].back != 0 ? KFA_BACK_LAYERS : (T[i].w > 2.2 ? KFA_BIG_LAYERS : KFA_LAYERS);
        int nL = T[i].back != 0 ? 4 : (T[i].w > 2.2 ? 6 : 4);
        kfa_flame_tongue_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, T[i].dx, T[i].y, h, T[i].w, sweep_at(i, t, h), t, D, T[i].n, H, ly, nL, 0.5, 1.1 + h * 0.04);
    };

    auto draw_log = [&](double x0, double y0, double x1, double y1, double r, double u0, double u1, int64_t ls) {
        double dx = x1 - x0, dy = y1 - y0, len = std::sqrt(dx * dx + dy * dy);
        double ax = dx / len, ay = dy / len, nx = -ay, ny = ax;
        if (ny < 0.0) { nx = -nx; ny = -ny; }
        double rim = 1.0 - 1.05 / r;
        double bx0 = std::min(x0, x1) - r - 1.0, bx1 = std::max(x0, x1) + r + 1.0;
        double by0 = std::min(y0, y1) - r - 1.0, by1 = std::max(y0, y1) + r + 1.0;
        double sx_a = ptx + bx0 * pfx, sx_b = ptx + bx1 * pfx;
        int sx0 = std::max((int)std::floor(std::min(sx_a, sx_b)), pox);
        int sx1 = std::min((int)std::ceil(std::max(sx_a, sx_b)), pox + pw - 1);
        int sy0 = std::max((int)std::floor(pty + by0), poy);
        int sy1 = std::min((int)std::ceil(pty + by1), poy + ph - 1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double y = (double)sy + 0.5 - pty;
            int row = (sy - poy) * pw - pox;
            int by_m = (sy & 3) << 2;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                double along = (x - x0) * ax + (y - y0) * ay;
                double u = along / len;
                double s = ((x - x0) * nx + (y - y0) * ny) / r;
                if (u < u0 || u > u1 || std::fabs(s) > 1.0) continue;
                double burn = kfa_clamp(1.2 - std::fabs(x) / 8.0);
                int lane = (int)jround(s * r * 0.85);
                double run = h3((int64_t)std::floor(along / 3.0), lane, ls);
                int32_t oc = 0;
                double ok = 0.0;
                if (std::fabs(s) > rim || along > len - 1.0) {
                    oc = (s < 0.0 && burn > 0.4) ? H[7] : W[0];
                } else if (burn > 0.35 && lane < 2) {
                    if (run < 0.55 && lane > -2) {
                        double g = 0.5 + 0.5 * std::sin((t / D) * KFA_PI * 6.0 + h3((int64_t)std::floor(along / 2.0), lane, ls + 1) * 6.3);
                        ok = 0.3 * burn * g;
                        oc = g > 0.72 ? H[3] : (g > 0.4 ? H[4] : H[5]);
                    } else {
                        oc = lane < -1 ? W[1] : W[0];
                    }
                } else if (lane <= -2) {
                    oc = run < 0.25 ? W[2] : color_mix((uint32_t)W[3], (uint32_t)H[4], 0.45 * burn);
                } else if (lane == -1) {
                    oc = run < 0.45 ? W[1] : W[2];
                } else if (lane == 0) {
                    oc = run < 0.2 ? W[1] : W[2];
                } else {
                    oc = run < 0.4 ? W[0] : W[1];
                }
                if (oc != 0 && (opaque || fd > BAYER[by_m | (sx & 3)])) C[row + sx] = oc;
                if (ok > 0.0) kfa_add_light_at(L, lx0, lx1, pw, ph, pox, poy, sx, sy, (uint32_t)oc, ok * lk, ly_min, ly_max);
            }
        }
        if (u0 <= 0.0) {
            double rx = r * 0.62, ry = r + 0.2;
            double ex_a = ptx + (x0 - rx) * pfx, ex_b = ptx + (x0 + rx) * pfx;
            int esx0 = std::max((int)std::floor(std::min(ex_a, ex_b)), pox);
            int esx1 = std::min((int)std::ceil(std::max(ex_a, ex_b)), pox + pw - 1);
            int esy0 = std::max((int)std::floor(pty + y0 - ry), poy);
            int esy1 = std::min((int)std::ceil(pty + y0 + ry), poy + ph - 1);
            for (int sy = esy0; sy <= esy1; ++sy) {
                double dy_e = ((double)sy + 0.5 - pty - y0) / ry;
                double dy2 = dy_e * dy_e;
                if (dy2 > 1.0) continue;
                int row = (sy - poy) * pw - pox;
                int by_m = (sy & 3) << 2;
                for (int sx = esx0; sx <= esx1; ++sx) {
                    double dx_e = (((double)sx + 0.5 - ptx) * pfx - x0) / rx;
                    double d2 = dx_e * dx_e + dy2;
                    if (d2 > 1.0) continue;
                    double d = std::sqrt(d2);
                    int32_t ec = d > 0.78 ? W[0] : (d > 0.56 ? W[5] : (d > 0.32 ? W[4] : W[3]));
                    if (opaque || fd > BAYER[by_m | (sx & 3)]) C[row + sx] = ec;
                }
            }
        }
    };

    // Smoke (48)
    for (int i = 0; i < 48; ++i) {
        KfaRng r(kfa_hash2_u32(S + 300, i));
        double born = r.next() * D;
        double x0 = r.range(-5.0, 5.0), y0 = -HC * 0.8 - r.range(0.0, 8.0);
        double vx0 = r.range(-2.0, 2.0), vy0 = -r.range(10.0, 17.0);
        double life0 = r.range(2.0, 2.9), s0 = r.range(2.4, 3.8);
        for (double age = kfa_fposmod(t - born, D); age < life0; age += D) {
            KfaDrift xy = kfa_drift(x0, y0, vx0, vy0, age, 4.0, -20.0, 1.6, 1.0);
            kfa_fire_smoke_puff_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, xy.x + kfa_eval_N(t - age, D, 0.8, S + 60) * (2.0 + 3.0 * age), xy.y, 1.0 - age / life0, s0, SMOKE, false, 1.0, sr, 5);
        }
    }

    // Puffs (11*24 = 264)
    struct Puff { double x, y, k, s, f; };
    std::vector<Puff> puffs;
    puffs.reserve(96);
    for (int j = 0; j < 11 * 24; ++j) {
        KfaRng r(kfa_hash2_u32(S + 200, j));
        double born = r.next() * D;
        int idx = j % 11;
        double fire0 = r.range(0.14, 0.3);
        bool smokes = r.chance(0.45);
        double sl0 = r.range(0.8, 1.4);
        double ox0 = r.range(-1.0, 1.0), oy0 = r.range(0.0, 4.0);
        double vx0 = r.range(-4.0, 4.0), vy0 = -r.range(15.0, 30.0);
        double s0 = r.range(0.8, 1.6) * (0.8 + 0.6 * T[idx].env);
        double f0 = r.next();
        double life = fire0 + (smokes ? 1.4 : 0.0);
        for (double age = kfa_fposmod(t - born, D); age < life; age += D) {
            double tb = t - age;
            double hh = height_at(idx, tb);
            double tpx = T[idx].dx + sweep_at(idx, tb, hh) * 0.85;
            double tpy = T[idx].y - hh * 0.88 + 3.0;
            KfaDrift xy = kfa_drift(tpx + ox0, tpy + oy0, vx0, vy0, std::min(age, fire0), 0.0, -95.0, 5.0, 3.2);
            if (age < fire0) {
                puffs.push_back({xy.x, xy.y, 1.0 - age / fire0, s0, f0});
                continue;
            }
            if (age - fire0 > sl0) continue;
            KfaDrift sy = kfa_drift(xy.x, xy.y, xy.vx * 0.6, xy.vy * 0.6 - 6.0, age - fire0, 2.0, -16.0, 1.6, 1.2);
            kfa_fire_smoke_puff_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, sy.x, sy.y, 1.0 - (age - fire0) / sl0, s0 * 0.7, 0u, false, 1.0, sr, 5);
        }
    }

    // Coals
    {
        double ax = ptx - 15.0 * pfx, bx = ptx + 15.0 * pfx;
        int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
        int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
        int sy0 = std::max((int)std::floor(pty - 3.0), poy);
        int sy1 = std::min((int)std::ceil(pty + 2.0), poy + ph - 1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double y = (double)sy + 0.5 - pty;
            double dy = (y + 0.3) / 2.2;
            int row = (sy - poy) * pw - pox;
            int by_m = (sy & 3) << 2;
            int64_t fy = (int64_t)std::floor(y);
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                double dx = x / 14.0;
                double d = dx * dx + dy * dy;
                if (d > 1.0) continue;
                double h = h3((int64_t)std::floor(x / 2.0), fy, S + 20);
                int32_t oc;
                double ok = 0.0;
                if (d > 0.55 && h < 0.55) oc = h < 0.15 ? ASH[2] : (h < 0.32 ? ASH[1] : ASH[0]);
                else if (h > 0.5) {
                    double g = (0.5 + 0.5 * std::sin((t / D) * KFA_PI * 4.0 + h * 40.0)) * (1.1 - d);
                    ok = 0.35 * g;
                    oc = g > 0.7 ? H[2] : (g > 0.5 ? H[3] : (g > 0.3 ? H[4] : H[5]));
                } else oc = h > 0.3 ? W[1] : W[0];
                if (opaque || fd > BAYER[by_m | (sx & 3)]) C[row + sx] = oc;
                if (ok > 0.0) kfa_add_light_at(L, lx0, lx1, pw, ph, pox, poy, sx, sy, (uint32_t)oc, ok * lk, ly_min, ly_max);
            }
        }
    }

    draw_log(-19.0, 2.0, 15.0, -12.0, 3.4, CROSS, 1.0, S + 11);
    draw_log(19.0, 2.0, -15.0, -12.0, 3.4, CROSS, 1.0, S + 11);
    for (int i = 0; i < 11; ++i) if (T[i].back != 0) draw_tongue(i);

    // Wood fire puffs (90)
    for (int i = 0; i < 90; ++i) {
        KfaRng r(kfa_hash2_u32(S + 210, i));
        double born = r.next() * D;
        double x0 = r.range(-10.0, 10.0), y0 = -r.range(3.0, 8.0);
        double vx0 = r.range(-5.0, 5.0), vy0 = -r.range(20.0, 40.0);
        double life0 = r.range(0.16, 0.3), s0 = r.range(1.0, 1.8), f0 = r.next();
        for (double age = kfa_fposmod(t - born, D); age < life0; age += D) {
            KfaDrift xy = kfa_drift(x0, y0, vx0, vy0, age, 0.0, -95.0, 5.0, 3.2);
            kfa_fire_puff_unrot(C, L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, xy.x, xy.y, 1.0 - age / life0, s0, f0, H, 9, 0.18, 0.0, -1.0, ly_min, ly_max);
        }
    }

    for (int i = 0; i < 11; ++i) if (T[i].back == 0) draw_tongue(i);

    // Licks (11*12 = 132)
    for (int j = 0; j < 11 * 12; ++j) {
        KfaRng r(kfa_hash2_u32(S + 220, j));
        double born = r.next() * D;
        int idx = j % 11;
        double vx0 = r.range(-3.0, 3.0), vy0 = -r.range(12.0, 22.0);
        double s0 = r.range(0.9, 1.6) * (0.8 + 0.5 * T[idx].env);
        for (double age = kfa_fposmod(t - born, D); age < 0.26; age += D) {
            double tb = t - age;
            double hh = height_at(idx, tb);
            double tpx = T[idx].dx + sweep_at(idx, tb, hh) * 0.85;
            double tpy = T[idx].y - hh * 0.88 + 3.0;
            kfa_fire_lick_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, tpx + vx0 * age, tpy - 2.0 + vy0 * age, 1.0 - age / 0.26, s0, H);
        }
    }

    for (const auto &q : puffs) {
        kfa_fire_puff_unrot(C, L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, q.x, q.y, q.k, q.s, q.f, H, 9, 0.18, 0.0, -1.0, ly_min, ly_max);
    }

    draw_log(-19.0, 2.0, 15.0, -12.0, 3.4, 0.0, CROSS, S + 11);
    draw_log(19.0, 2.0, -15.0, -12.0, 3.4, 0.0, CROSS, S + 11);

    // Pops (4)
    for (int i = 0; i < 4; ++i) {
        KfaRng r(kfa_hash2_u32(S + 400, i));
        double born = r.next() * D;
        double x0 = r.range(-9.0, 9.0), y0 = -r.range(4.0, 9.0);
        int n0 = r.int_r(3.0, 5.0), seed0 = r.int_r(0.0, 1e6);
        for (double age = kfa_fposmod(t - born, D); age < 0.7; age += D) {
            if (age < 0.08) {
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x0, y0, KFA_WHITE, 1.0);
                sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x0, y0, 12.0, H[1], 0.7 * (1.0 - age / 0.08), ly_min, ly_max);
            }
            KfaRng r2((uint32_t)seed0);
            for (int j = 0; j < n0; ++j) {
                double a = -KFA_PI * 0.5 + r2.range(-0.8, 0.8);
                double sp = r2.range(110.0, 220.0);
                double life = r2.range(0.25, 0.6);
                if (age >= life) continue;
                KfaDrift xy = kfa_spark_at(x0, y0, std::cos(a) * sp, std::sin(a) * sp, age, 0.0);
                kfa_fire_spark_unrot(C, L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, xy.x, xy.y, xy.vx, xy.vy, 1.0 - age / life, SPARKS, ly_min, ly_max);
            }
        }
    }

    // Embers (36)
    for (int i = 0; i < 36; ++i) {
        KfaRng r(kfa_hash2_u32(S + 500, i));
        double born = r.next() * D;
        double x0 = r.range(-7.0, 7.0), y0 = -r.range(8.0, 18.0);
        double vx0 = r.range(-15.0, 15.0), vy0 = -r.range(25.0, 60.0);
        double life0 = r.range(1.1, 2.5);
        double s0 = r.chance(0.15) ? 2.0 : r.range(1.0, 1.6);
        double a0 = r.range(0.0, 6.3), b0 = r.range(0.0, 6.3);
        for (double age = kfa_fposmod(t - born, D); age < life0; age += D) {
            KfaDrift xy = kfa_drift(x0, y0, vx0, vy0, age, 0.0, -30.0, 1.6, 1.6);
            kfa_fire_ember_unrot(C, L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk,
                xy.x + 7.0 * (std::sin(age * 2.3 + a0) - std::sin(a0)), xy.y + 2.0 * (std::sin(age * 3.0 + b0) - std::sin(b0)),
                1.0 - age / life0, s0, EMB, age * 40.0 + a0, ly_min, ly_max);
        }
    }

    double fl = fla_at(t);
    double br = 0.92 + 0.08 * kfa_eval_N(t, D, 0.67, S + 3);
    double lx = lean_at(t) * 12.0;
    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, lx, -8.0, 74.0 * br * (0.9 + 0.1 * fl), GLOW, 0.3 * fl, ly_min, ly_max);
    static constexpr double GL[3][3] = {{-6.0, -17.0, 0.85}, {0.0, -21.0, 1.0}, {6.0, -17.0, 0.85}};
    for (int i = 0; i < 3; ++i) {
        sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, GL[i][0] + lx, GL[i][1], 46.0 * br, GLOW, 0.3 * GL[i][2] * fl, ly_min, ly_max);
        sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, GL[i][0] * 0.6, GL[i][1] + 13.0, 15.0, H[2], 0.16 * GL[i][2] * fl, ly_min, ly_max);
    }
    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, 0.0, -3.0, 9.0, H[0], 0.16 * fl, ly_min, ly_max);
    kfa_floor_light_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, 0.0, 0.5, 48.0, 8.0, (uint32_t)GLOW, 0.3 * fl, ly_min, ly_max);
    ret_int(r_ret, kfa_pack_ly(ly_min, ly_max));
}

// 16. kfa_fireball_draw(C, L, lx0, lx1, H, sr, pi, pf) -> span
// pi: [pw, ph, pox, poy, S, GLOW, SMOKE]
// pf: [ptx, pty, pfx, fd, lk, t, R0, V]
static void fn_kfa_fireball_draw(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 8) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *H = arg_pi32_const(args[4]);
    const int32_t *sr = arg_pi32_const(args[5]);
    const int32_t *pi = arg_pi32_const(args[6]);
    const double *pf = arg_pf64_const(args[7]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int64_t S = pi[4];
    int32_t GLOW = pi[5];
    uint32_t SMOKE = (uint32_t)pi[6];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], R0 = pf[6], V = pf[7];
    constexpr double D = 1.2;
    int32_t SPARKS[4] = {H[1], H[2], H[4], H[5]};
    int32_t EMB[4] = {H[1], H[2], H[4], H[6]};
    int ly_min = ph, ly_max = -1;
    bool opaque = !(fd < 1.0);

    double hx = kfa_eval_N(t, D, 3.0, S + 50) * 0.5;
    double hy = kfa_eval_N(t, D, 2.5, S + 51) * 0.7;

    struct FireItem { double age, x, y, fl, s, f; };
    struct SmokeItem { double sa, x, y, sl, s; };
    std::vector<FireItem> fire;
    std::vector<SmokeItem> smoke;
    fire.reserve(128);
    smoke.reserve(64);
    for (int i = 0; i < 130; ++i) {
        KfaRng r(kfa_hash2_u32(S + 100, i));
        double born = r.next() * D;
        double fl = r.range(0.22, 0.55);
        bool sm = r.chance(0.55);
        double x = -r.range(2.0, 24.0);
        double y = r.range(-1.0, 1.0) * (R0 - 0.1 * -x);
        double v = V * r.range(0.3, 0.6);
        double vy = r.range(-16.0, 16.0);
        double sl = r.range(0.25, 0.45);
        double s = r.range(1.3, 2.9);
        double f = r.next() * 0.5 + 0.5 * (-x / 24.0);
        double life = fl + (sm ? 0.45 : 0.0);
        for (double age = kfa_fposmod(t - born, D); age < life; age += D) {
            double ta = std::min(age, fl);
            KfaDrift xy = kfa_drift(0.0, y, v, vy, ta, 0.0, -70.0, 4.5, 3.0);
            double px = x + xy.x - V * ta;
            if (age < fl) {
                fire.push_back({age, px, xy.y, fl, s, f});
                continue;
            }
            if (!sm || age - fl > sl) continue;
            double sa = age - fl;
            KfaDrift sd = kfa_drift(px, xy.y, xy.vx - V, xy.vy * 0.6 - 6.0, sa, V * 2.0, -30.0, 2.0, 1.2);
            smoke.push_back({sa, sd.x, sd.y, sl, s});
        }
    }

    for (const auto &e : smoke) {
        kfa_fire_smoke_puff_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, e.x, e.y, 1.0 - e.sa / e.sl, e.s * 0.9, SMOKE, false, 1.0, sr, 5);
    }
    std::stable_sort(fire.begin(), fire.end(), [](const FireItem &a, const FireItem &b) { return a.age > b.age; });
    for (const auto &e : fire) {
        double u = e.age / e.fl;
        kfa_fire_puff_unrot(C, L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, e.x, e.y, 1.0 - u, e.s * (1.0 + 1.3 * u), e.f, H, 9, 0.07, -0.86, -0.5, ly_min, ly_max);
    }

    static constexpr double BODY[4][3] = {{30.0, 4.2, 0.0}, {23.0, 4.4, -1.6}, {22.0, 4.4, 1.6}, {15.0, 4.6, 0.0}};
    for (int i = 0; i < 4; ++i) {
        int64_t n = (S * 5 + i) * 17;
        double Llen = BODY[i][0] * (0.82 + 0.25 * kfa_eval_N(t, D, 4.0, n)) * (1.0 + 0.3 * std::max(0.0, kfa_eval_N(t, D, 2.4, n + 3)));
        kfa_flame_blade_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, hx + 1.0, hy + BODY[i][2] * 0.5, -1.0, BODY[i][2] * 0.02, Llen, BODY[i][1] * R0 / 5.0, kfa_eval_N(t, D, 3.0, n + 5) * 3.0 + BODY[i][2], t, D, n, H, KFA_LAYERS, 4, 0.5, 1.1 + Llen * 0.05);
    }

    static constexpr double CORONA[6][3] = {{-1.3, 6.0, 1.1}, {-1.8, 8.0, 1.2}, {-2.3, 7.0, 1.1}, {1.3, 6.0, 1.1}, {1.8, 8.0, 1.2}, {2.3, 7.0, 1.1}};
    for (int i = 0; i < 6; ++i) {
        int64_t n = (S * 5 + i + 20) * 17;
        double Llen = CORONA[i][1] * (0.7 + 0.4 * (0.5 + 0.5 * kfa_eval_N(t, D, 6.0, n)));
        double ca = std::cos(CORONA[i][0]), sa = std::sin(CORONA[i][0]);
        double ox = ca * R0 * 0.85, oy = sa * R0 * 0.85;
        double dx = ca * 0.55 - 1.0, dy = sa * 0.55;
        double l = std::sqrt(dx * dx + dy * dy);
        double sgn = CORONA[i][0] > 0.0 ? 1.0 : (CORONA[i][0] < 0.0 ? -1.0 : 0.0);
        kfa_flame_blade_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, hx + ox, hy + oy, dx / l, dy / l, Llen, CORONA[i][2], -sgn * 1.5, t, D, n, H, KFA_LAYERS, 4);
    }

    // Head shade
    {
        double ph_v = t / D;
        double ax = ptx + (hx - R0 * 2.4) * pfx, bx = ptx + (hx + R0 * 1.5) * pfx;
        int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
        int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
        int sy0 = std::max((int)std::floor(pty + hy - R0 * 1.7), poy);
        int sy1 = std::min((int)std::ceil(pty + hy + R0 * 1.7), poy + ph - 1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double y = (double)sy + 0.5 - pty - hy;
            int row = (sy - poy) * pw - pox;
            int by_m = (sy & 3) << 2;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx - hx;
                double d = std::sqrt(x * x + y * y);
                double th = std::atan2(y, x);
                double back = std::max(0.0, -std::cos(th));
                double a = th / KFA_TAU;
                double bump = 0.55 * kfa_pnoise(a * 9.0 + ph_v * 9.0, 9.0, S) + 0.35 * kfa_pnoise(a * 5.0 - ph_v * 10.0, 5.0, S + 1);
                double rim = R0 * (1.0 + 0.55 * back * back) + bump;
                if (d > rim) continue;
                double swirl = kfa_pnoise(a * 5.0 - ph_v * 10.0 + d * 0.45, 5.0, S + 2);
                double h = 1.0 - d / rim + 0.26 * swirl + 0.1 * (1.0 - back);
                int32_t col;
                if (rim - d < 1.0 && back < 0.3) col = h > 0.3 ? H[3] : H[5];
                else if (h > 0.74) col = H[0];
                else if (h > 0.58) col = H[1];
                else if (h > 0.42) col = H[2];
                else if (h > 0.27) col = H[4];
                else if (h > 0.13) col = H[5];
                else col = H[6];
                if (opaque || fd > BAYER[by_m | (sx & 3)]) C[row + sx] = col;
            }
        }
    }

    // Motes (26)
    for (int i = 0; i < 26; ++i) {
        KfaRng r(kfa_hash2_u32(S + 200, i));
        double born = r.next() * D;
        double a = r.range(-2.4, 2.4), v = r.range(30.0, 70.0), life = r.range(0.08, 0.18);
        double ca = std::cos(a), sa = std::sin(a);
        for (double age = kfa_fposmod(t - born, D); age < life; age += D) {
            double d = R0 * 0.9 + v * age;
            double x = hx + ca * d - V * 0.4 * age;
            double y = hy + sa * d;
            double k = 1.0 - age / life;
            double Llen = 1.0 + 2.0 * k;
            sp_line_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x - ca * Llen + V * 0.02, y - sa * Llen, x, y, k > 0.5 ? H[1] : H[3], 1.0);
            sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 3.0, H[2], 0.4 * k, ly_min, ly_max);
        }
    }

    // Embers/sparks (30)
    for (int i = 0; i < 30; ++i) {
        KfaRng r(kfa_hash2_u32(S + 300, i));
        double born = r.next() * D;
        double x = -r.range(2.0, 16.0), y = r.range(-3.0, 3.0);
        double v = V * r.range(0.3, 0.8), vy = r.range(-20.0, 20.0);
        double life = r.range(0.25, 0.55);
        bool big = r.chance(0.25);
        double ph0 = r.range(0.0, 6.3);
        for (double age = kfa_fposmod(t - born, D); age < life; age += D) {
            KfaDrift xy = kfa_drift(0.0, y, v, vy, age, 0.0, 50.0, 3.0, 2.0);
            double px = x + xy.x - V * age;
            double k = 1.0 - age / life;
            if (big) kfa_fire_ember_unrot(C, L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, px, xy.y, k, 2.0, EMB, age * 40.0 + ph0, ly_min, ly_max);
            else kfa_fire_spark_unrot(C, L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, px, xy.y, xy.vx - V, xy.vy, k, SPARKS, ly_min, ly_max);
        }
    }

    double fl = 0.85 + 0.15 * kfa_eval_N(t, D, 9.0, S + 7);
    kfa_glow_line_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, hx - 6.0, hy, -50.0, -2.0, 12.0, (uint32_t)GLOW, 0.2 * fl, ly_min, ly_max);
    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, hx - 2.0, hy, 42.0, GLOW, 0.42 * fl, ly_min, ly_max);
    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, hx, hy, 13.0, H[1], 0.3 * fl, ly_min, ly_max);
    ret_int(r_ret, kfa_pack_ly(ly_min, ly_max));
}

// 17. kfa_flamethrower_draw(C, L, lx0, lx1, H, PL, sr, pi, pf) -> span
// pi: [pw, ph, pox, poy, S, GLOW, SMOKE]
// pf: [ptx, pty, pfx, fd, lk, t, L_reach, V]
static void fn_kfa_flamethrower_draw(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 9) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *H = arg_pi32_const(args[4]);
    const int32_t *PL = arg_pi32_const(args[5]);
    const int32_t *sr = arg_pi32_const(args[6]);
    const int32_t *pi = arg_pi32_const(args[7]);
    const double *pf = arg_pf64_const(args[8]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int64_t S = pi[4];
    int32_t GLOW = pi[5];
    uint32_t SMOKE = (uint32_t)pi[6];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], L_reach = pf[6], V = pf[7];
    constexpr double D = 1.6, COUGH = 0.55;
    int32_t SPARKS[4] = {H[1], H[2], H[4], H[5]};
    int ly_min = ph, ly_max = -1;

    auto flow_at = [&](double te) {
        double u = kfa_fposmod(te, D);
        double g = 1.0 - kfa_smooth(COUGH, COUGH + 0.04, u) * (1.0 - kfa_smooth(COUGH + 0.1, COUGH + 0.16, u));
        double z = (u - COUGH - 0.2) / 0.05;
        return g + 0.25 * std::exp(-(z * z));
    };
    auto cy_at = [&](double x) {
        double q = x / L_reach;
        return 5.0 * q * q + kfa_eval_N(t, D, 1.2, S + 9, x * 0.02) * 2.2 * std::pow(q, 1.5);
    };
    auto width_at = [&](double x) {
        return (2.1 + 5.0 * std::pow(x / L_reach, 0.7)) * flow_at(t - x / V);
    };

    struct FireItem { double u, x, y, s, f, k; };
    struct SmokeItem { double u, x, y, s; };
    std::vector<FireItem> fire;
    std::vector<SmokeItem> smoke;
    fire.reserve(80);
    smoke.reserve(80);
    double cyL = cy_at(L_reach);
    for (int i = 0; i < 80; ++i) {
        KfaRng r(kfa_hash2_u32(S + 100, i));
        double born = r.next() * D;
        double a0 = r.range(-0.3, 0.5), R = r.range(9.0, 15.0), w = r.range(5.0, 7.5), up = r.range(4.0, 12.0);
        double dx = r.range(-6.0, 2.0), fl = r.range(0.38, 0.62), sl = r.range(0.6, 1.0), s = r.range(2.4, 4.4), f = r.next();
        for (double age = kfa_fposmod(t - born, D); age < 1.6; age += D) {
            double k = flow_at(t - age - L_reach / V);
            if (k < 0.4) continue;
            double a = std::min(age, fl) * w + a0;
            double x = L_reach + dx + R * std::sin(a);
            double y = cyL - R * (1.0 - std::cos(a)) - up * age;
            if (age < fl) {
                fire.push_back({age / fl, x, y, s, f, k});
                continue;
            }
            if (age - fl < sl) {
                double sa = age - fl;
                smoke.push_back({sa / sl, x - sa * 6.0, y - sa * 16.0, s});
            }
        }
    }

    for (const auto &e : smoke) {
        kfa_fire_smoke_puff_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, e.x, e.y, 1.0 - e.u, e.s * 1.2, SMOKE, true, 0.85, sr, 5);
    }
    std::stable_sort(fire.begin(), fire.end(), [](const FireItem &a, const FireItem &b) { return a.u > b.u; });
    for (const auto &e : fire) {
        kfa_fire_puff_unrot(C, L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, e.x, e.y, 1.0 - e.u, e.s * (0.8 + 1.1 * e.u) * e.k, e.f, H, 9, 0.1, 0.0, -1.0, ly_min, ly_max);
    }

    for (int i = 0; i < 13; ++i) {
        int64_t n = (S * 3 + i) * 19;
        double ph_i = std::fmod((double)i * 0.618 + t / D, 1.0);
        double x = 10.0 + ph_i * (L_reach - 14.0);
        double k = flow_at(t - x / V);
        if (k < 0.35) continue;
        double h = (2.0 + 11.0 * (x / L_reach)) * (0.55 + 0.6 * (0.5 + 0.5 * kfa_eval_N(t, D, 5.0, n + 1))) * k * std::min(1.0, (1.0 - ph_i) * 6.0);
        kfa_flame_tongue_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, cy_at(x) - width_at(x) * 0.6, h, 1.1 + 1.6 * (x / L_reach), -h * 0.55, t, D, n, H, KFA_LAYERS, 4);
    }

    int P = (int)jround(D * 3.0);
    int32_t LV[5] = {H[0], H[2], H[4], H[6], H[7]};
    for (int x = 0; x <= (int)L_reach; ++x) {
        double c = cy_at((double)x);
        double w = width_at((double)x) * (1.0 + 0.15 * kfa_pnoise((double)x * 0.4 - (t / D) * 24.0, 24.0, S + 4));
        if (w >= 0.4) {
            int surge = kfa_fposmod((double)x * 0.035 - (t / D) * (double)P, 1.0) < 0.12 ? 1 : 0;
            int y0 = (int)std::floor(c - w - 1.0), y1 = (int)std::ceil(c + w + 1.0);
            for (int y = y0; y <= y1; ++y) {
                double q = std::fabs((double)y + 0.5 - c) / w;
                if (q <= 1.15) {
                    int lvl = q < 0.3 ? 0 : (q < 0.55 ? 1 : (q < 0.78 ? 2 : (q < 1.0 ? 3 : 4)));
                    if ((double)x > L_reach * 0.45 && q < 0.55) lvl += 1;
                    lvl = std::max(0, std::min(4, lvl - surge));
                    if (!(lvl == 4 && kfa_pnoise((double)x * 0.5 + (double)y * 7.3 - (t / D) * 40.0, 40.0, S + 6) < 0.0)) {
                        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, LV[lvl], 1.0);
                    }
                }
            }
            for (int p_i = 0; p_i < 2; ++p_i) {
                double a = (double)x * 0.22 - (t / D) * KFA_PI * 2.0 * 9.0 + (p_i ? KFA_PI : 0.0);
                double sy = c + std::sin(a) * w * 0.55;
                double ca = std::cos(a);
                if (ca > -0.1 && w > 1.2) {
                    put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, sy, ca > 0.55 ? H[0] : H[1], 1.0);
                }
            }
        }
    }

    double pk = flow_at(t);
    for (int px0 = 0; px0 < 6; ++px0) {
        for (int y = -2; y <= 2; ++y) {
            if (std::fabs((double)y) <= 2.0 - (double)px0 * 0.3) {
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)px0, (double)y, std::fabs((double)y) < 1.0 ? (px0 < 2 ? PL[2] : PL[1]) : PL[0], 1.0);
            }
        }
    }
    kfa_fire_solid_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, 1.0, 0.0, 1.6 * pk, KFA_WHITE);

    // Drops (10)
    for (int i = 0; i < 10; ++i) {
        KfaRng r(kfa_hash2_u32(S + 200, i));
        double born = r.next() * D;
        double d = r.range(20.0, 95.0), vx = r.range(0.3, 0.6), vy = r.range(-25.0, 15.0), life = r.range(0.35, 0.6);
        for (double age = kfa_fposmod(t - born, D); age < life; age += D) {
            if (flow_at(t - age - d / V) < 0.5) continue;
            double cyd = cy_at(d);
            for (int j = 4; j >= 1; --j) {
                double a = age - (double)j * 0.035;
                if (a < 0.0) continue;
                KfaDrift xy = kfa_drift(d, cyd, V * vx, vy, a, 0.0, 260.0, 1.2, 0.5);
                kfa_fire_puff_unrot(C, L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, xy.x, xy.y, 1.0 - std::min(0.99, (double)j * 0.18 + (age / life) * 0.4), 1.8 - (double)j * 0.25, 0.3, H, 9, 0.06, 0.0, -1.0, ly_min, ly_max);
            }
            KfaDrift xy2 = kfa_drift(d, cyd, V * vx, vy, age, 0.0, 260.0, 1.2, 0.5);
            double k = 1.0 - age / life;
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, xy2.x, xy2.y, k > 0.5 ? H[0] : H[2], 1.0);
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, xy2.x + 1.0, xy2.y, H[3], 1.0);
            sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, xy2.x, xy2.y, 6.0, H[3], 0.45 * k, ly_min, ly_max);
        }
    }

    // Cough sparks (12)
    for (int i = 0; i < 12; ++i) {
        KfaRng r(kfa_hash2_u32(S + 300, i));
        double born = r.next() * D;
        double cb = COUGH + r.range(0.0, 0.08), a = r.range(-0.8, 0.8), v = r.range(120.0, 240.0), life = r.range(0.2, 0.45);
        for (double age = kfa_fposmod(t - born, D); age < life; age += D) {
            if (std::fabs(kfa_fposmod(t - age, D) - cb) > 0.06) continue;
            KfaDrift xy = kfa_drift(4.0, 0.0, std::cos(a) * v, std::sin(a) * v, age, 0.0, 300.0, 2.5, 2.5);
            kfa_fire_spark_unrot(C, L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, xy.x, xy.y, xy.vx, xy.vy, 1.0 - age / life, SPARKS, ly_min, ly_max);
        }
    }

    // Cough blobs (5)
    for (int i = 0; i < 5; ++i) {
        KfaRng r(kfa_hash2_u32(S + 350, i));
        double born = r.next() * D;
        double cb = COUGH + r.range(0.01, 0.1), v = r.range(90.0, 170.0), vy = r.range(-30.0, 10.0), life = r.range(0.25, 0.4), s = r.range(1.6, 2.6);
        for (double age = kfa_fposmod(t - born, D); age < life; age += D) {
            if (std::fabs(kfa_fposmod(t - age, D) - cb) > 0.05) continue;
            KfaDrift xy = kfa_drift(4.0, 0.0, v, vy, age, 0.0, 200.0, 2.0, 1.0);
            kfa_fire_puff_unrot(C, L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, xy.x, xy.y, 1.0 - age / life, s, 0.2, H, 9, 0.1, -0.86, -0.5, ly_min, ly_max);
        }
    }

    double aa = kfa_fposmod(t, D) - COUGH;
    if (aa > 0.0 && aa < 0.7) {
        kfa_fire_smoke_puff_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, 8.0 + aa * 20.0, -aa * 18.0, 1.0 - aa / 0.7, 3.0, SMOKE, false, 0.8, sr, 5);
    }

    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, 2.0, 0.0, 34.0 * pk, GLOW, 0.8 * pk, ly_min, ly_max);
    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, 2.0, 0.0, 9.0, PL[2], 0.45 * pk, ly_min, ly_max);
    for (double dd = 8.0; dd <= L_reach; dd += 8.0) {
        sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, dd, cy_at(dd), 12.0 + dd * 0.16, GLOW, 0.3 * flow_at(t - dd / V), ly_min, ly_max);
    }
    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, L_reach, cyL - 10.0, 52.0, GLOW, 0.34 * flow_at(t - L_reach / V), ly_min, ly_max);
    ret_int(r_ret, kfa_pack_ly(ly_min, ly_max));
}

// 18. kfa_flame_pillar_column(C, L, lx0, lx1, H, s_off, s_wid, pi, pf) -> span
// pi: [pw, ph, pox, poy, S, GLOW, sn_cnt]
// pf: [ptx, pty, pfx, fd, lk, t, h, w0]
static void fn_kfa_flame_pillar_column(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 9) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *H = arg_pi32_const(args[4]);
    const double *s_off = arg_pf64_const(args[5]);
    const double *s_wid = arg_pf64_const(args[6]);
    const int32_t *pi = arg_pi32_const(args[7]);
    const double *pf = arg_pf64_const(args[8]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int64_t S = pi[4];
    int32_t GLOW = pi[5];
    int sn_cnt = pi[6];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], h = pf[6], w0 = pf[7];
    if (h < 1.0 || w0 < 0.3 || pw <= 0 || ph <= 0) { ret_int(r_ret, -1); return; }

    int64_t t_fr = (int64_t)std::floor(t * 20.0);
    double inv_w0 = 1.0 / w0;
    bool opaque = !(fd < 1.0);
    double gk = kfa_clamp(w0 / 12.0);
    int ly_min = ph, ly_max = -1;

    for (int y = 0; (double)y >= -h; --y) {
        double v = (double)(-y) / h;
        double cx = noise1((double)(-y) * 0.04 + t * 1.6, S + 2) * 1.6 * v;
        double f0 = std::max(0.0, 1.0 - (double)(-y) / 12.0);
        double foot = 1.0 + 0.7 * f0 * f0;
        double top = 1.0 - kfa_smooth(0.82, 1.0, v) * 0.7;
        double wl = w0 * foot * top * (1.0 + 0.65 * std::pow(std::max(0.0, noise1((double)y * 0.2 + t * 8.0, S + 3)), 1.5));
        double wr = w0 * foot * top * (1.0 + 0.65 * std::pow(std::max(0.0, noise1((double)y * 0.2 + t * 8.0, S + 4)), 1.5));
        int pulse = std::fmod((double)(-y) * 0.032 + t * 3.6, 1.0) < 0.09 ? 1 : 0;
        int x0 = (int)std::floor(cx - wl * 1.15);
        int x1 = (int)std::ceil(cx + wr * 1.15);
        int sy = (int)std::floor(pty + (double)y + 0.5);
        int ry = sy - poy;
        if (ry >= 0 && ry < ph) {
            int row = ry * pw;
            int by_m = (sy & 3) << 2;
            double inv_wl = 1.0 / wl, inv_wr = 1.0 / wr;
            for (int x = x0; x <= x1; ++x) {
                double dx = (double)x + 0.5 - cx;
                double q = dx < 0.0 ? (-dx * inv_wl) : (dx * inv_wr);
                if (q > 1.15) continue;
                int lvl = q < 0.12 ? 0 : (q < 0.26 ? 1 : (q < 0.42 ? 2 : (q < 0.56 ? 3 : (q < 0.7 ? 4 : (q < 0.84 ? 5 : (q < 0.96 ? 6 : 7))))));
                double dxw = dx * inv_w0;
                for (int si = 0; si < sn_cnt; ++si) {
                    if (std::fabs(dxw - s_off[si]) < s_wid[si]) lvl = std::max(0, lvl - 1);
                }
                lvl = std::max(0, lvl - pulse);
                if (lvl == 7 && h3(x, y, t_fr) < 0.5) continue;
                int sx = (int)std::floor(ptx + ((double)x + 0.5) * pfx);
                int rx = sx - pox;
                if (rx >= 0 && rx < pw && (opaque || fd > BAYER[by_m | (sx & 3)])) C[row + rx] = H[lvl];
            }
        }
        if ((y % 12) == 0) {
            sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, cx, (double)y, w0 * 2.4 + 8.0, GLOW, 0.28 * gk, ly_min, ly_max);
        }
    }
    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, 0.0, -h * 0.45, 92.0, GLOW, 0.3 * gk, ly_min, ly_max);
    ret_int(r_ret, kfa_pack_ly(ly_min, ly_max));
}

// 19. kfa_fire_rock_batch(C, bx, by, ba, bs, blife, pi, pf)
// pi: [n, pw, ph, pox, poy, outline, st_light, st_body, st_shade]
// pf: [ptx, pty, pfx, fd]
static void fn_kfa_fire_rock_batch(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 8) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *pi = arg_pi32_const(args[6]);
    int n = pi[0], pw = pi[1], ph = pi[2], pox = pi[3], poy = pi[4];
    if (n <= 0 || pw <= 0 || ph <= 0) return;
    int32_t *C = arg_pi32(args[0]);
    const double *bx = arg_pf64_const(args[1]);
    const double *by = arg_pf64_const(args[2]);
    const double *ba = arg_pf64_const(args[3]);
    const double *bs = arg_pf64_const(args[4]);
    const double *blife = arg_pf64_const(args[5]);
    int32_t outline = pi[5], st_light = pi[6], st_body = pi[7], st_shade = pi[8];
    const double *pf = arg_pf64_const(args[7]);
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    for (int i = 0; i < n; ++i) {
        double cx = bx[i], cy = by[i];
        double r = 0.6 + bs[i] * 0.75;
        double fade = std::min(1.0, blife[i] / 0.5);
        double al = fade * fd;
        double lx = std::cos(ba[i]) * r * 0.4, ly = std::sin(ba[i]) * r * 0.4;
        double ax = ptx + (cx - r - 1.0) * pfx, ex = ptx + (cx + r + 1.0) * pfx;
        int sx0 = std::max((int)std::floor(std::min(ax, ex)), pox);
        int sx1 = std::min((int)std::ceil(std::max(ax, ex)), pox + pw - 1);
        int sy0 = std::max((int)std::floor(pty + cy - r - 1.0), poy);
        int sy1 = std::min((int)std::ceil(pty + cy + r + 1.0), poy + ph - 1);
        double rp = r + 0.9;
        bool opaque = !(al < 1.0);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double dy = (double)sy + 0.5 - pty - cy;
            double dy2 = dy * dy;
            int row = (sy - poy) * pw - pox;
            int by_m = (sy & 3) << 2;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double dx = ((double)sx + 0.5 - ptx) * pfx - cx;
                double d = std::sqrt((dx * 1.15) * (dx * 1.15) + dy2);
                if (d > rp) continue;
                double lit = dx * lx + dy * ly;
                int32_t col = d > r ? outline : (lit < -0.4 ? st_light : (lit > 0.6 ? st_shade : st_body));
                if (opaque || al > BAYER[by_m | (sx & 3)]) C[row + sx] = col;
            }
        }
    }
}

// 20. kfa_meteor_ps_update(k, x, y, vx, vy, life, mx, col, sz, sd, delay, flag, state, pf, landed_out)
// state: [n, cap, rs_signed, landed_count, landed_cap]
// pf: [t, dt, g_val]
static void fn_kfa_meteor_ps_update(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 15) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *state = arg_pi32(args[12]);
    int n = state[0], cap = state[1], landed_cap = state[4];
    state[3] = 0;
    if (n <= 0) return;
    int32_t *ka = arg_pi32(args[0]);
    double *xa = arg_pf64(args[1]);
    double *ya = arg_pf64(args[2]);
    double *vxa = arg_pf64(args[3]);
    double *vya = arg_pf64(args[4]);
    double *lifea = arg_pf64(args[5]);
    double *maxa = arg_pf64(args[6]);
    int32_t *cola = arg_pi32(args[7]);
    double *sza = arg_pf64(args[8]);
    double *sda = arg_pf64(args[9]);
    double *delaya = arg_pf64(args[10]);
    int32_t *flaga = arg_pi32(args[11]);
    const double *pf = arg_pf64_const(args[13]);
    double *landed = arg_pf64(args[14]);
    KfaRng rng((uint32_t)state[2]);
    // Note: KfaRng constructor replaces 0 with 1, matching Rng, but restore exact state bits if needed
    rng.s = (uint32_t)state[2];
    double t = pf[0], dt = pf[1], g_val = pf[2];
    constexpr double GRAVITY = 950.0;

    int n_cur = n;
    int l_cnt = 0;
    bool any_dead = false;
    for (int i = n - 1; i >= 0; --i) {
        double dly = delaya[i];
        if (dly > 0.0) { delaya[i] = dly - dt; continue; }
        double lf = lifea[i] - dt;
        lifea[i] = lf;
        int32_t k = ka[i];
        if (lf <= 0.0) {
            if (k == 9 && (flaga[i] & 1) != 0 && n_cur < cap) {
                bool big_dead = (flaga[i] & 2) != 0;
                double slife = big_dead ? rng.range(1.3, 2.3) : rng.range(0.8, 1.4);
                double sseed = rng.next() * 100.0;
                ka[n_cur] = 8; xa[n_cur] = xa[i]; ya[n_cur] = ya[i];
                vxa[n_cur] = vxa[i] * 0.6; vya[n_cur] = vya[i] * 0.6 - 6.0;
                lifea[n_cur] = slife; maxa[n_cur] = slife; cola[n_cur] = 0;
                sza[n_cur] = sza[i] * (big_dead ? 0.85 : 0.7); sda[n_cur] = sseed;
                delaya[n_cur] = 0.0; flaga[n_cur] = big_dead ? 2 : 0;
                ++n_cur;
            }
            ka[i] = -1;
            any_dead = true;
            continue;
        }
        double x = xa[i], y = ya[i], vx = vxa[i], vy = vya[i], sd = sda[i];
        switch (k) {
            case 9:
                vy -= 95.0 * dt;
                vx += std::sin(t * 17.0 + sd) * 30.0 * dt;
                vx -= vx * 5.0 * dt;
                vy -= vy * 3.2 * dt;
                x += vx * dt; y += vy * dt;
                break;
            case 11: {
                vy += GRAVITY * dt;
                vx -= vx * 0.8 * dt;
                double next_y = y + vy * dt;
                x += vx * dt;
                if (vy > 0.0 && y <= g_val && next_y >= g_val) {
                    y = g_val - 0.25;
                    if (vy > 130.0 && rng.next() < 0.4) {
                        vy = -vy * 0.25;
                        vx = vx * 0.5 + rng.range(-10.0, 10.0);
                    } else {
                        vx = 0.0; vy = 0.0;
                        lifea[i] = std::min(lf, 0.5);
                    }
                } else y = next_y;
                break;
            }
            case 10: {
                vy += GRAVITY * 0.8 * dt;
                vx -= vx * 0.9 * dt;
                if (rng.next() < 0.9 * std::min(1.0, dt * 60.0) && n_cur < cap) {
                    double dvx = rng.range(-7.0, 7.0);
                    double flife = rng.range(0.16, 0.32);
                    double fsz = rng.range(0.9, 1.7) * (0.5 + (lf / maxa[i]) * 0.6);
                    int32_t fflag = (rng.next() < 0.4) ? 1 : 0;
                    double fseed = rng.next() * 100.0;
                    ka[n_cur] = 9; xa[n_cur] = x; ya[n_cur] = y;
                    vxa[n_cur] = vx * 0.1 + dvx; vya[n_cur] = vy * 0.1 - 10.0;
                    lifea[n_cur] = flife; maxa[n_cur] = flife; cola[n_cur] = 0;
                    sza[n_cur] = fsz; sda[n_cur] = fseed; delaya[n_cur] = 0.0; flaga[n_cur] = fflag;
                    ++n_cur;
                }
                double fall_y = y + vy * dt;
                x += vx * dt;
                if (vy > 0.0 && y <= g_val && fall_y >= g_val) {
                    double bl_life = rng.range(0.9, 1.6);
                    double bl_pow = rng.range(0.5, 0.85);
                    double bl_acc = rng.next();
                    if (l_cnt < landed_cap) {
                        int o = l_cnt * 5;
                        landed[o] = x;
                        landed[o + 1] = g_val - 0.25;
                        landed[o + 2] = bl_life;
                        landed[o + 3] = bl_pow;
                        landed[o + 4] = bl_acc;
                        ++l_cnt;
                    }
                    ka[i] = -1;
                    any_dead = true;
                    continue;
                }
                y = fall_y;
                break;
            }
            case 0: {
                vy += GRAVITY * 0.45 * dt;
                vx -= vx * 2.2 * dt;
                vy -= vy * 2.2 * dt;
                double step_y = y + vy * dt;
                x += vx * dt;
                if (vy > 0.0 && y <= g_val && step_y >= g_val) {
                    vy = -vy * 0.45; vx *= 0.7; y = g_val - 0.25;
                } else y = step_y;
                break;
            }
            case 2:
                vx += vx * 3.0 * dt; vy += vy * 3.0 * dt;
                x += vx * dt; y += vy * dt;
                break;
            case 3:
                vx -= vx * 2.2 * dt; vy -= vy * 2.2 * dt - 35.0 * dt;
                x += std::sin(t * 2.5 + sd) * 7.0 * dt;
                x += vx * dt; y += vy * dt;
                break;
            case 7:
                vy += (-30.0 + std::sin(t * 3.0 + sd) * 20.0) * dt;
                vx += std::cos(t * 2.3 + sd) * 45.0 * dt;
                vx -= vx * 1.6 * dt; vy -= vy * 1.6 * dt;
                x += vx * dt; y += vy * dt;
                break;
            case 8: {
                bool big_smoke = (flaga[i] & 2) != 0;
                vy -= (big_smoke ? 23.0 : 16.0) * dt;
                vx += std::sin(t * 1.3 + sd) * 8.0 * dt;
                vx -= vx * 1.6 * dt; vy -= vy * 1.2 * dt;
                x += vx * dt; y += vy * dt;
                break;
            }
            case 1:
                vx -= vx * 0.6 * dt; vy -= vy * 0.6 * dt;
                x += vx * dt; y += vy * dt;
                break;
            default: {
                double drag = (k == 4 || k == 5 || k == 8) ? 4.0 : 1.6;
                vx -= vx * drag * dt; vy -= vy * drag * dt + 5.0 * dt;
                x += vx * dt; y += vy * dt;
                break;
            }
        }
        xa[i] = x; ya[i] = y; vxa[i] = vx; vya[i] = vy;
    }
    int out_n = n_cur;
    if (any_dead) {
        int dst = 0;
        for (int i = 0; i < n_cur; ++i) {
            if (ka[i] < 0) continue;
            if (dst != i) {
                ka[dst] = ka[i]; xa[dst] = xa[i]; ya[dst] = ya[i]; vxa[dst] = vxa[i]; vya[dst] = vya[i];
                lifea[dst] = lifea[i]; maxa[dst] = maxa[i]; cola[dst] = cola[i];
                sza[dst] = sza[i]; sda[dst] = sda[i]; delaya[dst] = delaya[i]; flaga[dst] = flaga[i];
            }
            ++dst;
        }
        out_n = dst;
    }
    state[0] = out_n;
    state[2] = (int32_t)rng.s;
    state[3] = l_cnt;
}

// 21. kfa_meteor_crater(C, L, lx0, lx1, H, pi, pf) -> span
// pi: [pw, ph, pox, poy, S, SOOT, SOOT2, OUTLINE, st_light, st_shade]
// pf: [ptx, pty, pfx, fd, lk, a, end_v]
static void fn_kfa_meteor_crater(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *H = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int64_t S = pi[4];
    int32_t SOOT = pi[5], SOOT2 = pi[6], OUTLINE = pi[7], st_light = pi[8], st_shade = pi[9];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double a = pf[5], end_v = pf[6];
    double rx = 36.0 * std::min(1.0, a / 0.08);
    double ry = 6.0;
    double heat_base = std::pow(kfa_clamp(1.0 - a / 2.6), 1.3);
    int x0 = (int)std::floor(-rx), x1 = (int)std::ceil(rx);
    int ly_min = ph, ly_max = -1;
    for (int y = -1; y <= 3; ++y) {
        double dy = ((double)y + 0.5) / ry;
        double dy2 = dy * dy;
        for (int x = x0; x <= x1; ++x) {
            double dx = ((double)x + 0.5) / rx;
            double d = std::sqrt(dx * dx + dy2);
            if (d > 1.0) continue;
            double k = h2((int64_t)(x * 31 + y), S + 5);
            double T = heat_base * (1.25 - d) - k * 0.35;
            if (T > 0.06) {
                int32_t c = H[std::min(8, (int)std::floor((1.0 - std::min(1.0, T)) * 8.0))];
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, c, end_v);
                if ((x & 3) == 0) {
                    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)x + 0.5, (double)y, 7.0, c, 0.2 * T * end_v, ly_min, ly_max);
                }
            } else {
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, d < 0.55 ? SOOT : SOOT2, (d < 0.95 - k * 0.3 ? 1.0 : 1.0 - d) * end_v);
            }
        }
    }
    int32_t top_c = color_mix((uint32_t)st_light, (uint32_t)H[4], 0.5 * kfa_clamp(1.0 - a / 2.0));
    for (int x = -40; x <= 40; ++x) {
        double e = std::fabs((double)x) / 40.0;
        int hh = e < 0.7 ? 0 : (int)jround(2.4 * std::sin(((e - 0.7) / 0.3) * KFA_PI) * (0.6 + 0.4 * h2(x, S + 7)));
        for (int j = 0; j < hh; ++j) {
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)(-1 - j), j == hh - 1 ? top_c : st_shade, end_v);
        }
        if (hh != 0) put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, 0.0, OUTLINE, end_v);
    }
    ret_int(r_ret, kfa_pack_ly(ly_min, ly_max));
}

// 22. kfa_meteor_head(C, H, RK, pi, pf)
// pi: [pw, ph, pox, poy, S, OUTLINE]
// pf: [ptx, pty, pfx, fd, x, y, R0, cool, alpha, UX, UY]
static void fn_kfa_meteor_head(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    const int32_t *H = arg_pi32_const(args[1]);
    const int32_t *RK = arg_pi32_const(args[2]);
    const int32_t *pi = arg_pi32_const(args[3]);
    const double *pf = arg_pf64_const(args[4]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int64_t S = pi[4];
    int32_t OUTLINE = pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double cx = pf[4], cy = pf[5], R0 = pf[6], cool = pf[7], alpha = pf[8], UX = pf[9], UY = pf[10];
    double al = alpha * fd;
    bool opaque = !(al < 1.0);
    double ax = ptx + (cx - R0 - 2.0) * pfx, bx = ptx + (cx + R0 + 2.0) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + cy - R0 - 2.0), poy);
    int sy1 = std::min((int)std::ceil(pty + cy + R0 + 2.0), poy + ph - 1);
    for (int sy = sy0; sy <= sy1; ++sy) {
        double py = (double)sy + 0.5 - pty;
        double dy = py - cy;
        int row = (sy - poy) * pw - pox;
        int by_m = (sy & 3) << 2;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double px = ((double)sx + 0.5 - ptx) * pfx;
            double dx = px - cx;
            double d = std::sqrt(dx * dx + dy * dy);
            double a = std::atan2(dy, dx);
            double rr = R0 * (1.0 + 0.18 * noise1(a * 2.2 + 3.0, S) + 0.1 * noise1(a * 5.0, S + 1));
            if (d > rr + 1.0) continue;
            int32_t col;
            if (d > rr) col = OUTLINE;
            else {
                double face = (dx * UX + dy * UY) / std::max(1.0, d);
                double heat = (1.0 - cool) * (face * 0.6 + 0.5 - (d / rr) * 0.25);
                if (heat > 0.62) col = heat > 0.85 ? H[0] : (heat > 0.74 ? H[1] : H[2]);
                else if (heat > 0.42) col = H[4];
                else {
                    double h = h3((int64_t)std::floor(dx), (int64_t)std::floor(dy), S + 3);
                    if (h < 0.22 * (1.0 - cool * 0.7)) col = (1.0 - cool) > 0.5 ? H[4] : H[6];
                    else col = (dx * -0.6 + dy * -0.8 > 0.0) ? RK[2] : (d / rr > 0.6 ? RK[0] : RK[1]);
                }
            }
            if (opaque || al > BAYER[by_m | (sx & 3)]) C[row + sx] = col;
        }
    }
}

// =========================================================================
// ARCANE KERNELS
// =========================================================================

// 23. kfa_arcane_beam_draw(C, L, lx0, lx1, F, pi, pf) -> span
// pi: [pw, ph, pox, poy, S]
// pf: [ptx, pty, pfx, fd, lk, t]
static void fn_kfa_arcane_beam_draw(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *F = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int64_t S = pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4], t = pf[5];
    constexpr double D = 1.2, HX = 15.0, HY = -24.0, L_len = 168.0, W = 6.0;
    double ph_v = t / D;
    double EX = HX + L_len;
    int32_t LV[6] = {KFA_WHITE, F[6], F[5], F[4], F[3], F[2]};
    int ly_min = ph, ly_max = -1;

    // Main beam body + strands + glows
    for (double d = 0.0; d <= L_len; d += 0.5) {
        double x = HX + d;
        double w = W * (1.0 + 0.12 * std::sin(d * 0.35 - ph_v * KFA_TAU * 8.0)) * std::min(1.0, (d + 3.0) / 7.0);
        int pulse = kfa_fract(d * 0.025 - ph_v * 4.0) < 0.07 ? 1 : 0;
        double inv_w = 1.0 / w;
        for (double q0 = -w * 1.3; q0 <= w * 1.3; q0 += 0.5) {
            double q = std::fabs(q0) * inv_w;
            double y = HY + q0;
            int lv = q < 0.2 ? 0 : (q < 0.4 ? 1 : (q < 0.62 ? 2 : (q < 0.85 ? 3 : (q < 1.0 ? 4 : 5))));
            lv = std::max(0, lv - pulse);
            if (lv == 5 && kfa_bayer_at(x, y) > (1.3 - q) / 0.3) continue;
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, LV[lv], 1.0);
        }
        for (int s = 0; s < 3; ++s) {
            double a = d * 0.17 - ph_v * KFA_TAU * 6.0 + ((double)s * KFA_TAU) / 3.0;
            double ca = std::cos(a);
            if (ca > -0.15) {
                double off = std::sin(a) * w * 1.05;
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, HY + off, ca > 0.55 ? KFA_WHITE : F[6], 1.0);
            }
        }
        if (((int)jround(d * 2.0) & 11) == 0) {
            sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, HY, w * 2.2 + 4.0, F[5], 0.2, ly_min, ly_max);
        }
    }

    // Source flare
    double fr = 4.2 + std::sin(ph_v * KFA_TAU * 10.0) * 0.6;
    for (int i = 0; i < 4; ++i) {
        double a = ph_v * KFA_TAU * 2.5 + ((double)i * KFA_TAU) / 4.0;
        double l = 7.0 + 3.0 * std::sin(ph_v * KFA_TAU * 6.0 + (double)i);
        kfa_line_fn_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, HX, HY, HX + std::cos(a) * l, HY + std::sin(a) * l,
            [&](double u) { return u < 0.5 ? KFA_WHITE : F[6]; },
            [](double u) { return u < 0.6 ? 1.0 : 1.6 - u; });
    }
    sp_circle_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, HX, HY, fr + 1.5, F[4], 1.0);
    sp_circle_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, HX, HY, fr, F[6], 1.0);
    sp_circle_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, HX, HY, fr * 0.6, KFA_WHITE, 1.0);
    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, HX, HY, 32.0, F[5], 0.8, ly_min, ly_max);

    // Source cycle (10)
    for (int i = 0; i < 10; ++i) {
        KfaRng g(kfa_hash3_u32(S * 3 + 1, i, 911));
        double born = g.next() * D;
        double life = 0.18;
        for (double age = kfa_fposmod(t - born, D); age < life; age += D) {
            KfaRng r(kfa_hash2_u32(S * 3 + 1, i));
            double a = r.range(0.0, KFA_TAU);
            double dd = 16.0 * (1.0 - age / life) + 3.0;
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, HX + std::cos(a) * dd, HY + std::sin(a) * dd, age / life > 0.6 ? KFA_WHITE : F[6], 1.0);
        }
    }

    // Impact flare
    double ir = 5.0 + std::sin(ph_v * KFA_TAU * 12.0) * 0.8;
    for (int i = 0; i < 7; ++i) {
        double a = KFA_PI + (double)(i - 3) * 0.36;
        double ln_a = ph_v * KFA_TAU;
        double l = 8.0 + 8.0 * std::fabs(noise2(std::cos(ln_a) * 4.0 + 50.0, std::sin(ln_a) * 4.0 + 50.0, S * 7 + i));
        int32_t tip_c = (i % 2 != 0) ? F[5] : F[6];
        kfa_line_fn_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, EX, HY, EX + std::cos(a) * l, HY + std::sin(a) * l,
            [&](double u) { return u < 0.4 ? KFA_WHITE : tip_c; },
            [](double u) { return u < 0.6 ? 1.0 : 1.6 - u; });
    }
    for (int k = 0; k < 3; ++k) {
        double q = kfa_fract(ph_v * 3.0 + (double)k / 3.0);
        kfa_ring_const_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, EX, HY, 3.0 + 15.0 * kfa_ease_out_cubic(q), std::max(1.0, 2.0 * (1.0 - q)), q < 0.25 ? KFA_WHITE : F[5], 1.1 - q);
    }
    sp_circle_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, EX, HY, ir + 1.5, F[4], 1.0);
    sp_circle_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, EX, HY, ir, F[6], 1.0);
    sp_circle_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, EX, HY, ir * 0.55, KFA_WHITE, 1.0);
    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, EX, HY, 40.0, F[5], 0.9, ly_min, ly_max);
    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, EX, HY, 12.0, KFA_WHITE, 0.6, ly_min, ly_max);

    // Impact sparks (220)
    constexpr double G_SP = 480.0, DRAG_SP = 2.2, VT_SP = G_SP / DRAG_SP;
    for (int i = 0; i < 220; ++i) {
        KfaRng g(kfa_hash3_u32(S * 3 + 2, i, 911));
        double born = g.next() * D;
        double life = g.range(0.18, 0.5);
        for (double age = kfa_fposmod(t - born, D); age < life; age += D) {
            KfaRng r(kfa_hash2_u32(S * 3 + 2, i));
            double a = KFA_PI * 1.5 + r.range(-1.7, 0.45);
            double sp = r.range(70.0, 260.0);
            double vx = std::cos(a) * sp, vy = std::sin(a) * sp - 30.0;
            double e = std::exp(-DRAG_SP * age);
            double f = (1.0 - e) / DRAG_SP;
            double x = EX + vx * f;
            double y = HY + VT_SP * age + (vy - VT_SP) * f;
            if (y > -1.0) continue;
            double ux = vx * e, uy = VT_SP + (vy - VT_SP) * e;
            double kk = 1.0 - age / life;
            int32_t head = kk > 0.6 ? KFA_WHITE : (kk > 0.3 ? F[6] : F[5]);
            double sp2 = std::sqrt(ux * ux + uy * uy);
            if (sp2 == 0.0) sp2 = 1.0;
            double ln = std::min(8.0, 1.0 + sp2 * 0.022);
            kfa_line_fn_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x - (ux / sp2) * ln, y - (uy / sp2) * ln, x, y,
                [&](double u) { return u > 0.5 ? head : F[4]; },
                [](double) { return 1.0; });
            sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 3.0, head, 0.45 * kk, ly_min, ly_max);
        }
    }

    // Impact sparkles (6)
    for (int i = 0; i < 6; ++i) {
        KfaRng g(kfa_hash3_u32(S * 3 + 3, i, 911));
        double born = g.next() * D;
        double life = 0.3;
        for (double age = kfa_fposmod(t - born, D); age < life; age += D) {
            KfaRng r(kfa_hash2_u32(S * 3 + 3, i));
            double kk = std::sin((age / life) * KFA_PI);
            double sx = EX + r.range(-12.0, 4.0);
            double sy = HY + r.range(-12.0, 12.0);
            kfa_sparkle_unrot(C, L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, sx, sy, 1.0 + 2.5 * kk, F[6], F[5], 0.4 * kk, ly_min, ly_max);
        }
    }

    // Impact smoke discs (7)
    for (int i = 0; i < 7; ++i) {
        KfaRng g(kfa_hash3_u32(S * 3 + 5, i, 911));
        double born = g.next() * D;
        double life = g.range(0.8, 1.2);
        for (double age = kfa_fposmod(t - born, D); age < life; age += D) {
            KfaRng r(kfa_hash2_u32(S * 3 + 5, i));
            double q = age / life;
            double x = EX + r.range(-8.0, 4.0) - q * 6.0;
            double y = HY - 4.0 - q * r.range(14.0, 24.0);
            double rad = r.range(3.0, 5.0) * (0.7 + 0.8 * q);
            kfa_disc_falloff_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, rad, (uint32_t)F[4], 0.28 * std::sin(q * KFA_PI), 2);
        }
    }

    // Beam side motes (16)
    for (int i = 0; i < 16; ++i) {
        KfaRng g(kfa_hash3_u32(S * 3 + 4, i, 911));
        double born = g.next() * D;
        double life = g.range(0.3, 0.6);
        for (double age = kfa_fposmod(t - born, D); age < life; age += D) {
            KfaRng r(kfa_hash2_u32(S * 3 + 4, i));
            double q = age / life;
            double x = HX + r.range(10.0, L_len - 10.0) + q * 20.0;
            int sgn = r.sign_r();
            double y = HY + (double)sgn * (W + 1.0 + q * r.range(4.0, 10.0));
            int32_t col = r.chance(0.5) ? F[6] : F[5];
            kfa_arcane_mote_unrot(C, L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, x, y, 40.0, (y - HY) * 1.5, col, 0.6, 1.0 - q, 0.3, ly_min, ly_max);
        }
    }

    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, EX, -1.0, 30.0, F[5], 0.25, ly_min, ly_max);
    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, HX + L_len * 0.5, -1.0, 60.0, F[4], 0.12, ly_min, ly_max);
    ret_int(r_ret, kfa_pack_ly(ly_min, ly_max));
}

// 24. kfa_magic_circle_column(C, L, lx0, lx1, PAL, s_o, s_w, s_f, pi, pf) -> span
// pi: [pw, ph, pox, poy, S, ns, white_flag]
// pf: [ptx, pty, pfx, fd, lk, t, u, brk, top, w, fade, TOP, FLASH, BREAK]
static void fn_kfa_magic_circle_column(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 10) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *PAL = arg_pi32_const(args[4]);
    const double *s_o = arg_pf64_const(args[5]);
    const double *s_w = arg_pf64_const(args[6]);
    const double *s_f = arg_pf64_const(args[7]);
    const int32_t *pi = arg_pi32_const(args[8]);
    const double *pf = arg_pf64_const(args[9]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int64_t S = pi[4];
    int ns = std::min(pi[5], 16);
    bool white = pi[6] != 0;
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], u = pf[6], brk = pf[7], top = pf[8], w = pf[9], fade = pf[10], TOP = pf[11], FLASH = pf[12], BREAK_T = pf[13];
    int32_t COL[5] = {KFA_WHITE, PAL[6], PAL[5], PAL[4], PAL[3]};
    int ly_min = ph, ly_max = -1;

    double s_shift[16];
    for (int s = 0; s < ns; ++s) s_shift[s] = s_o[s] + 0.05 * std::sin(t * s_f[s] + s_o[s] * 9.0);
    double y_end = std::ceil(top);
    double brk_thresh = brk * 1.25 - 0.1;
    double brk_t = (t - BREAK_T) * 6.0;
    for (double y = 3.0; y >= y_end; y -= 1.0) {
        double h = -y;
        double ww = w * (1.0 + 0.5 * std::exp(-std::max(0.0, h) / 6.0));
        int pulse = kfa_fract(h * 0.022 - u * 2.6) < 0.07 ? 1 : 0;
        double inv_ww = 1.0 / ww;
        int x0 = (int)std::floor(-ww * 1.3), x1 = (int)std::ceil(ww * 1.3);
        for (int x = x0; x <= x1; ++x) {
            double xu = ((double)x + 0.5) * inv_ww;
            double q = std::fabs(xu);
            if (brk > 0.0 && noise2((double)x * 0.32, h * 0.11 - brk_t, S) * 0.5 + 0.5 < brk_thresh) continue;
            int lv = q < 0.2 ? 0 : (q < 0.42 ? 1 : (q < 0.66 ? 2 : (q < 0.88 ? 3 : 4)));
            for (int s = 0; s < ns; ++s) {
                if (std::fabs(xu - s_shift[s]) < s_w[s]) lv = std::max(0, lv - 1);
            }
            lv = white ? 0 : std::max(0, lv - pulse);
            double aa = (q < 0.88 ? 1.0 : (1.3 - q) / 0.42) * fade;
            if (aa <= kfa_bayer_at((double)x, y) * (q < 0.66 ? 0.2 : 1.0)) continue;
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, y, COL[lv], 1.0);
        }
        if (((int)h & 7) == 0 && h < TOP - ww * 2.4 - 8.0) {
            sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, 0.0, y, ww * 2.4 + 6.0, PAL[5], 0.3 * fade, ly_min, ly_max);
        }
    }
    for (int i = 0; i < 6; ++i) {
        double k = (t - (FLASH + 0.08 + (double)i * 0.16)) / 0.8;
        if (k < 0.0 || k > 1.0) continue;
        double rx = w * 1.4 * (1.0 + k * 0.35);
        double ry = rx * 0.3;
        double yc = -3.0 - kfa_ease_out_quad(k) * 120.0;
        int n = (int)std::ceil(rx * 7.0);
        double inv_n = 1.0 / (double)n;
        int32_t rc = k < 0.3 ? KFA_WHITE : PAL[6];
        double base_a = (1.0 - k) * fade;
        for (int j = 0; j < n; ++j) {
            double g = ((double)j * inv_n) * KFA_TAU;
            double sg = std::sin(g);
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, std::cos(g) * rx, yc + sg * ry, rc, base_a * (sg < 0.0 ? 0.6 : 1.0));
        }
    }
    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, 0.0, -4.0, 34.0, PAL[6], 0.45 * fade, ly_min, ly_max);
    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, 0.0, -60.0, 70.0, PAL[4], 0.25 * fade, ly_min, ly_max);
    ret_int(r_ret, kfa_pack_ly(ly_min, ly_max));
}

// 25. kfa_magic_circle_floor(C, PAL, pi, pf)
// pi: [pw, ph, pox, poy, far_flag, run_on]
// pf: [ptx, pty, pfx, fd, t, lvl, a, run, R, R2, RI, SY, p0, p1, p20, p21, in0, in1]
static void fn_kfa_magic_circle_floor(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    const int32_t *PAL = arg_pi32_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    bool far = pi[4] != 0, run_on = pi[5] != 0;
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double t = pf[4], lvl = pf[5], a_val = pf[6], run = pf[7];
    double R = pf[8], R2 = pf[9], RI = pf[10], SY = pf[11];
    double p0 = pf[12], p1 = pf[13], p20 = pf[14], p21 = pf[15], in0 = pf[16], in1 = pf[17];

    auto line_col = [&](double age) -> int32_t {
        if (age < 0.05) return KFA_WHITE;
        if (age < 0.16) return PAL[6];
        if (lvl > 1.0) return KFA_WHITE;
        if (lvl > 0.8) return PAL[6];
        if (lvl > 0.45) return PAL[5];
        if (lvl > 0.28) return PAL[4];
        return PAL[3];
    };
    auto from_front = [](double g) {
        return std::fabs(std::atan2(std::sin(g - KFA_PI * 0.5), std::cos(g - KFA_PI * 0.5)));
    };
    auto draw_ring = [&](double r, int mode, bool has_chase) {
        if (r < 0.5) return;
        double ry = r * SY;
        double ry_safe = std::max(0.3, ry);
        double ax = ptx + (-r - 1.0) * pfx, bx = ptx + (r + 1.0) * pfx;
        int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
        int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
        int sy0 = std::max((int)std::floor(pty - ry - 1.0), poy);
        int sy1 = std::min((int)std::ceil(pty + ry + 1.0), poy + ph - 1);
        double al = a_val * fd;
        bool opaque = !(al < 1.0);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double y = (double)sy + 0.5 - pty;
            double ny = y / ry_safe;
            double qy = ny / ry_safe;
            int row = (sy - poy) * pw - pox;
            int by_m = (sy & 3) << 2;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                double nx = x / r;
                double d = std::sqrt(nx * nx + ny * ny);
                if (d < 1e-6) continue;
                double qx = nx / r;
                double gval = std::sqrt(qx * qx + qy * qy) / d;
                if (std::fabs(d - 1.0) / gval > 0.5) continue;
                double ang = std::atan2(ny, nx);
                if ((std::sin(ang) < 0.0) != far) continue;
                double when;
                if (mode == 0) when = p0 + (from_front(ang) / KFA_PI) * (p1 - p0);
                else if (mode == 1) when = p20 + (from_front(ang) / KFA_PI) * (p21 - p20);
                else when = in0 + (kfa_fposmod(ang + KFA_PI * 0.5, KFA_TAU) / KFA_TAU) * (in1 - in0);
                if (t < when) continue;
                int32_t col;
                if (has_chase && (std::fabs(std::atan2(std::sin(ang - run), std::cos(ang - run))) < 0.22 ||
                                  std::fabs(std::atan2(std::sin(ang - run - KFA_PI), std::cos(ang - run - KFA_PI))) < 0.22)) {
                    col = KFA_WHITE;
                } else {
                    col = line_col(t - when);
                }
                if (opaque || al > BAYER[by_m | (sx & 3)]) C[row + sx] = col;
            }
        }
    };
    draw_ring(R, 0, run_on);
    draw_ring(R2, 1, false);
    draw_ring(RI, 2, false);
}

// 26. kfa_rune_circle_rings(C, F, pi, pf)
// pi: [pw, ph, pox, poy, far_flag]
// pf: [ptx, pty, pfx, fd, chase, R, RI, RC, SY]
static void fn_kfa_rune_circle_rings(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    const int32_t *F = arg_pi32_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    bool far = pi[4] != 0;
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double chase = pf[4], R = pf[5], RI = pf[6], RC = pf[7], SY = pf[8];
    bool opaque = !(fd < 1.0);
    auto gap = [](double a, double b) { return std::fabs(std::atan2(std::sin(a - b), std::cos(a - b))); };
    auto lit = [&](double g, double w) { return gap(g, chase) < w || gap(g, chase + KFA_PI) < w; };

    auto draw_one = [&](double r, int kind) {
        if (r < 0.5) return;
        double ry = r * SY, ry_safe = std::max(0.3, ry);
        double ax = ptx + (-r - 1.0) * pfx, bx = ptx + (r + 1.0) * pfx;
        int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
        int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
        int sy0 = std::max((int)std::floor(pty - ry - 1.0), poy);
        int sy1 = std::min((int)std::ceil(pty + ry + 1.0), poy + ph - 1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double y = (double)sy + 0.5 - pty;
            double ny = y / ry_safe, qy = ny / ry_safe;
            int row = (sy - poy) * pw - pox;
            int by_m = (sy & 3) << 2;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                double nx = x / r;
                double d = std::sqrt(nx * nx + ny * ny);
                if (d < 1e-6) continue;
                double qx = nx / r;
                double gval = std::sqrt(qx * qx + qy * qy) / d;
                if (std::fabs(d - 1.0) / gval > 0.5) continue;
                double ang = std::atan2(ny, nx);
                double sang = std::sin(ang);
                if ((sang < 0.0) != far) continue;
                int32_t col;
                if (kind == 0) col = lit(ang, 0.22) ? KFA_WHITE : (lit(ang, 0.5) ? F[6] : (sang < 0.0 ? F[5] : F[6]));
                else if (kind == 1) col = sang < 0.0 ? F[4] : F[5];
                else col = sang < 0.0 ? F[5] : F[6];
                if (opaque || fd > BAYER[by_m | (sx & 3)]) C[row + sx] = col;
            }
        }
    };
    draw_one(R, 0);
    draw_one(RI, 1);
    draw_one(RC, 2);
}

// 27. kfa_rune_circle_motes(C, L, lx0, lx1, F, pi, pf) -> span
// pi: [pw, ph, pox, poy, S, far_flag]
// pf: [ptx, pty, pfx, fd, lk, t, D, R, RR, RI, SY]
static void fn_kfa_rune_circle_motes(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *F = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int64_t S = pi[4];
    bool far = pi[5] != 0;
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], D = pf[6], R = pf[7], RR = pf[8], RI = pf[9], SY = pf[10];
    double rads[5] = {R, R, RR, RR, RI};
    int ly_min = ph, ly_max = -1;

    for (int i = 0; i < 76; ++i) {
        KfaRng g(kfa_hash3_u32(S * 5 + 1, i, 911));
        double born = g.next() * D;
        double life = g.range(1.1, 1.9);
        for (double age = kfa_fposmod(t - born, D); age < life; age += D) {
            KfaRng r(kfa_hash2_u32(S * 5 + 1, i));
            double g0 = r.range(0.0, KFA_TAU);
            double r0 = rads[r.pick_idx(5)];
            double q = age / life;
            double ang = g0 + q * r.range(0.6, 1.4);
            double sang = std::sin(ang);
            if ((sang < 0.0) != far) continue;
            double rr = r0 * (1.0 - 0.35 * q);
            double h = 2.0 + kfa_ease_out_quad(q) * r.range(26.0, 52.0);
            double x = std::cos(ang) * rr;
            double y = sang * rr * SY - h;
            double a = std::min(1.0, q * 5.0) * (1.0 - kfa_smooth(0.65, 1.0, q));
            bool big = r.chance(0.2);
            int32_t col = r.chance(0.3) ? KFA_WHITE : (r.chance(0.6) ? F[6] : F[5]);
            double sz = big ? 1.1 : r.range(0.55, 0.9);
            kfa_arcane_mote_unrot(C, L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, x, y, -sang * rr * 0.8, -36.0 * (1.0 - q) - 10.0, col, sz, a, big ? 0.5 : 0.3, ly_min, ly_max);
        }
    }
    for (int i = 0; i < 14; ++i) {
        KfaRng g(kfa_hash3_u32(S * 5 + 2, i, 911));
        double born = g.next() * D;
        double life = 0.45;
        for (double age = kfa_fposmod(t - born, D); age < life; age += D) {
            KfaRng r(kfa_hash2_u32(S * 5 + 2, i));
            double ang = r.range(0.0, KFA_TAU);
            double sang = std::sin(ang);
            if ((sang < 0.0) != far) continue;
            double rr = r.range(8.0, R);
            double x = std::cos(ang) * rr;
            double y = sang * rr * SY - r.range(6.0, 34.0);
            double k = std::sin((age / life) * KFA_PI);
            kfa_sparkle_unrot(C, L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, x, y, 1.0 + 2.4 * k, F[6], F[5], 0.35 * k, ly_min, ly_max);
        }
    }
    ret_int(r_ret, kfa_pack_ly(ly_min, ly_max));
}

// 28. kfa_arcane_missile_ribbon(C, L, lx0, lx1, F, px, py, pi, pf) -> span
// pi: [n, pw, ph, pox, poy]
// pf: [ptx, pty, pfx, fd, lk, t, fade, tw]
static void fn_kfa_arcane_missile_ribbon(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 9) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *pi = arg_pi32_const(args[7]);
    int n = pi[0], pw = pi[1], ph = pi[2], pox = pi[3], poy = pi[4];
    if (n < 2 || pw <= 0 || ph <= 0) { ret_int(r_ret, -1); return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *F = arg_pi32_const(args[4]);
    const double *px = arg_pf64_const(args[5]);
    const double *py = arg_pf64_const(args[6]);
    const double *pf = arg_pf64_const(args[8]);
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], fade = pf[6], tw = pf[7];
    if (fade <= 0.0) { ret_int(r_ret, -1); return; }
    double inv_nm1 = 1.0 / (double)(n - 1);
    double inv_n = 1.0 / (double)n;
    int ly_min = ph, ly_max = -1;
    for (int i = 0; i < n - 1; ++i) {
        double x0 = px[i], y0 = py[i], x1 = px[i + 1], y1 = py[i + 1];
        double dx = x1 - x0, dy = y1 - y0;
        double Llen = std::sqrt(dx * dx + dy * dy);
        if (Llen == 0.0) Llen = 1.0;
        double inv_L = 1.0 / Llen;
        double nx = -dy * inv_L, ny = dx * inv_L;
        for (double d = 0.0; d < Llen; d += 0.5) {
            double u = ((double)i + d * inv_L) * inv_nm1;
            double x = x0 + dx * (d * inv_L);
            double y = y0 + dy * (d * inv_L);
            double a = (1.0 - u) * 1.7 * fade;
            double w = 2.6 * std::pow(1.0 - u, 0.8) + 0.3;
            double inv_w = 1.0 / w;
            for (double q = -w; q <= w; q += 0.5) {
                double v = std::fabs(q) * inv_w;
                int32_t col;
                if (v < 0.35) col = u < 0.25 ? KFA_WHITE : F[6];
                else if (v < 0.7) col = u < 0.4 ? F[6] : F[5];
                else col = u < 0.5 ? F[5] : F[4];
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x + nx * q, y + ny * q, col, a * (v < 0.7 ? 1.0 : 0.75));
            }
            for (int si = 0; si < 2; ++si) {
                double ph_s = u * 10.0 - t * 26.0 + tw + (si ? KFA_PI : 0.0);
                double cp = std::cos(ph_s);
                if (cp > -0.2) {
                    double off = std::sin(ph_s) * (w + 1.4);
                    int32_t sc = cp > 0.4 ? (u < 0.35 ? KFA_WHITE : F[6]) : F[4];
                    put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x + nx * off, y + ny * off, sc, a);
                }
            }
        }
        if ((i % 3) == 0) {
            double f_i = 1.0 - (double)i * inv_n;
            sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x0, y0, 9.0 * f_i + 3.0, F[5], 0.3 * f_i * fade, ly_min, ly_max);
        }
    }
    ret_int(r_ret, kfa_pack_ly(ly_min, ly_max));
}

// 29. kfa_arcane_orb_draw(C, L, lx0, lx1, F, pi, pf) -> span
// pi: [pw, ph, pox, poy, pass_near] (0 = draw_back, 1 = draw)
// pf: [ptx, pty, pfx, fd, lk, ph, cx, cy, RAD]
static void fn_kfa_arcane_orb_draw(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *F = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    bool near = pi[4] != 0;
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double ph_v = pf[5], cx = pf[6], cy = pf[7], RAD = pf[8];
    int ly_min = ph, ly_max = -1;

    if (near) {
        // Glass orb disc: p.disc(cx, cy, RAD, F[2] if d>0.82 else F[1], 0.32 + 0.5*d*d)
        double rr = RAD * RAD, inv_r = 1.0 / RAD;
        double scx = ptx + cx * pfx;
        double ax = ptx + (cx - RAD) * pfx, bx = ptx + (cx + RAD) * pfx;
        int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
        int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
        int sy0 = std::max((int)std::floor(pty + cy - RAD), poy);
        int sy1 = std::min((int)std::ceil(pty + cy + RAD), poy + ph - 1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double dy = (double)sy + 0.5 - pty - cy;
            double dy2 = dy * dy;
            if (dy2 > rr) continue;
            double hw = std::sqrt(rr - dy2);
            int ex0 = std::max(sx0, (int)std::floor(scx - hw - 1.0));
            int ex1 = std::min(sx1, (int)std::ceil(scx + hw + 1.0));
            int row = (sy - poy) * pw - pox;
            for (int sx = ex0; sx <= ex1; ++sx) {
                double dx = ((double)sx + 0.5 - ptx) * pfx - cx;
                double d2 = dx * dx + dy2;
                if (d2 > rr) continue;
                double d = std::sqrt(d2) * inv_r;
                uint32_t col = (uint32_t)(d > 0.82 ? F[2] : F[1]);
                double aa = (0.32 + 0.5 * d * d) * fd;
                if (!(aa > 0.004)) continue;
                int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (col & 0xFFFFFFu));
                blend_px_inline(C, row + sx, col, (double)((col >> 16) & 255u), (double)((col >> 8) & 255u), (double)(col & 255u), aa, 1.0 - aa, emp);
            }
        }
        // Swirl arms
        static constexpr double ARMS[4][2] = {{0.0, 1.0}, {KFA_PI, 1.0}, {KFA_PI * 0.5, 0.0}, {KFA_PI * 1.5, 0.0}};
        for (int ai = 0; ai < 4; ++ai) {
            double s0 = ARMS[ai][0];
            bool main_arm = ARMS[ai][1] != 0.0;
            for (double u = 0.08; u <= 0.85; u += 0.012) {
                double a = ph_v * KFA_TAU * 2.0 + s0 + u * 3.4;
                double r = u * RAD * 0.92;
                double x = cx + std::cos(a) * r, y = cy + std::sin(a) * r;
                double fade = u < 0.6 ? 1.0 : 1.0 - (u - 0.6) / 0.25;
                if (!main_arm) {
                    put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, F[4], fade * 0.8);
                    continue;
                }
                double b = a - 0.16;
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, cx + std::cos(b) * r, cy + std::sin(b) * r, u < 0.4 ? F[6] : F[5], fade);
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, u < 0.3 ? KFA_WHITE : (u < 0.55 ? F[6] : F[5]), fade);
            }
        }
        double pulse = 0.85 + 0.15 * std::sin(ph_v * KFA_TAU * 3.0);
        sp_circle_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, cx, cy, 3.6 * pulse + 1.0, F[5], 1.0);
        sp_circle_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, cx, cy, 2.8 * pulse, F[6], 1.0);
        sp_circle_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, cx, cy, 1.7 * pulse, KFA_WHITE, 1.0);
        kfa_ring_const_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, cx, cy, RAD + 0.4, 1.0, F[5], 1.0);
        kfa_ring_const_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, cx, cy, RAD + 1.3, 1.0, F[2], 0.8);
        for (double a = 3.5; a < 4.7; a += 0.03) {
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, cx + std::cos(a) * (RAD - 2.4), cy + std::sin(a) * (RAD - 2.4), (a > 3.85 && a < 4.35) ? KFA_WHITE : F[6], 1.0);
        }
        sp_circle_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, cx - RAD * 0.42, cy - RAD * 0.5, 1.3, KFA_WHITE, 1.0);
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, cx + RAD * 0.52, cy + RAD * 0.55, F[6], 1.0);
        sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, cx, cy, 20.0, F[6], 0.26 * pulse, ly_min, ly_max);
    }

    // Two tilted orbiting rings
    static constexpr double RINGS[2][6] = {
        {31.0, 0.24, 0.36, 3.0, 2.0, 0.0},
        {27.0, 0.3, -0.55, 2.0, -3.0, 1.0},
    };
    for (int ri = 0; ri < 2; ++ri) {
        double rr = RINGS[ri][0], sy = RINGS[ri][1], rot0 = RINGS[ri][2];
        int beads = (int)RINGS[ri][3];
        double turn = RINGS[ri][4], c_off = RINGS[ri][5];
        double rot = rot0 + 0.12 * std::sin(ph_v * KFA_TAU + c_off);
        double cr = std::cos(rot), sr = std::sin(rot);
        int n = (int)std::ceil(rr * KFA_TAU * 1.5);
        double inv_n = 1.0 / (double)n;
        int32_t rc = near ? F[5] : F[4];
        double ra = near ? 0.7 : 0.4;
        for (int j = 0; j < n; ++j) {
            double g = ((double)j * inv_n) * KFA_TAU;
            double z = std::sin(g);
            if ((z > 0.0) != near) continue;
            double lx = std::cos(g) * rr, ly = z * rr * sy;
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, cx + lx * cr - ly * sr, cy + lx * sr + ly * cr, rc, ra);
        }
        double sgn_t = turn >= 0.0 ? 1.0 : -1.0;
        for (int b = 0; b < beads; ++b) {
            double g = ph_v * KFA_TAU * turn + ((double)b * KFA_TAU) / (double)beads;
            for (int k = 0; k < 7; ++k) {
                double gg = g - sgn_t * (double)k * 0.07;
                double z = std::sin(gg);
                if ((z > 0.0) != near) continue;
                double lx = std::cos(gg) * rr, ly = z * rr * sy;
                double x = cx + lx * cr - ly * sr, y = cy + lx * sr + ly * cr;
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, k == 0 ? KFA_WHITE : (k < 3 ? F[6] : F[5]), k < 4 ? 1.0 : 1.0 - (double)(k - 3) / 4.0);
                if (k == 0) {
                    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, near ? 7.0 : 5.0, F[6], near ? 0.5 : 0.25, ly_min, ly_max);
                }
            }
        }
    }
    ret_int(r_ret, kfa_pack_ly(ly_min, ly_max));
}

// 30. kfa_blink_in_bits(C, L, lx0, lx1, btx, bty, box, boy, bt0, bt1, bspin, bc, pi, pf) -> span
// pi: [n, pw, ph, pox, poy, F5, F6]
// pf: [ptx, pty, pfx, fd, lk, t]
static void fn_kfa_blink_in_bits(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 14) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *pi = arg_pi32_const(args[12]);
    int n = pi[0], pw = pi[1], ph = pi[2], pox = pi[3], poy = pi[4];
    int32_t F5 = pi[5], F6 = pi[6];
    if (n <= 0 || pw <= 0 || ph <= 0) { ret_int(r_ret, -1); return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *btx = arg_pf64_const(args[4]);
    const double *bty = arg_pf64_const(args[5]);
    const double *box = arg_pf64_const(args[6]);
    const double *boy = arg_pf64_const(args[7]);
    const double *bt0 = arg_pf64_const(args[8]);
    const double *bt1 = arg_pf64_const(args[9]);
    const double *bspin = arg_pf64_const(args[10]);
    const int32_t *bc = arg_pi32_const(args[11]);
    const double *pf = arg_pf64_const(args[13]);
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4], t = pf[5];
    int ly_min = ph, ly_max = -1;
    for (int i = 0; i < n; ++i) {
        double t0 = bt0[i], t1 = bt1[i];
        if (t < t0 || t > t1 + 0.02) continue;
        double inv_d = 1.0 / (t1 - t0);
        double k = kfa_clamp((t - t0) * inv_d);
        double r = 1.0 - kfa_ease_out_cubic(k);
        double sp = bspin[i] * r * 1.2;
        double cs = std::cos(sp), sn = std::sin(sp);
        double ox = box[i] * cs - boy[i] * sn;
        double oy = box[i] * sn + boy[i] * cs;
        double x = btx[i] + ox * r;
        double y = std::min(-1.0, bty[i] + oy * r);
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, k > 0.75 ? KFA_WHITE : bc[i], std::min(1.0, 0.35 + k * 2.0));
        if (k > 0.55) {
            double kp = kfa_clamp((t - 0.015 - t0) * inv_d);
            double rp = 1.0 - kfa_ease_out_cubic(kp);
            double spp = bspin[i] * rp * 1.2;
            double csp = std::cos(spp), snp = std::sin(spp);
            double oxp = box[i] * csp - boy[i] * snp;
            double oyp = box[i] * snp + boy[i] * csp;
            double px = btx[i] + oxp * rp;
            double py = std::min(-1.0, bty[i] + oyp * rp);
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (x + px) * 0.5, (y + py) * 0.5, F5, 0.8);
        }
        if (k > 0.8) {
            sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 3.0, F6, 0.3, ly_min, ly_max);
        }
    }
    ret_int(r_ret, kfa_pack_ly(ly_min, ly_max));
}

// 31. kfa_fire_ring_flames(C, H, sx, sy, sback, st0, slife, sh, sw, sn, pi, pf)
// pi: [ns, pw, ph, pox, poy, want_back]
// pf: [ptx, pty, pfx, fd, t]
static void fn_kfa_fire_ring_flames(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 12) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *pi = arg_pi32_const(args[10]);
    int ns = pi[0], pw = pi[1], ph = pi[2], pox = pi[3], poy = pi[4];
    bool want_back = pi[5] != 0;
    if (ns <= 0 || pw <= 0 || ph <= 0) return;
    int32_t *C = arg_pi32(args[0]);
    const int32_t *H = arg_pi32_const(args[1]);
    const double *sx = arg_pf64_const(args[2]);
    const double *sy = arg_pf64_const(args[3]);
    const int32_t *sback = arg_pi32_const(args[4]);
    const double *st0 = arg_pf64_const(args[5]);
    const double *slife = arg_pf64_const(args[6]);
    const double *sh = arg_pf64_const(args[7]);
    const double *sw = arg_pf64_const(args[8]);
    const int32_t *sn = arg_pi32_const(args[9]);
    const double *pf = arg_pf64_const(args[11]);
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], t = pf[4];
    static constexpr KfaLayer EMBER_LAYERS[3] = {{1.0, 1.0, 7}, {0.7, 0.8, 6}, {0.4, 0.55, 5}};
    for (int i = 0; i < ns; ++i) {
        if ((sback[i] != 0) != want_back) continue;
        double age = t - st0[i];
        if (age < 0.0 || age > slife[i]) continue;
        double u = age / slife[i];
        double ct = kfa_clamp(age / 0.08);
        double rise = ct <= 0.0 ? 0.0 : (ct >= 1.0 ? 1.0 : 1.0 + 3.0 * std::pow(ct - 1.0, 3.0) + 2.0 * std::pow(ct - 1.0, 2.0));
        double fade = 1.0 - std::pow(std::max(0.0, (u - 0.1) / 0.9), 1.3);
        int64_t n = sn[i];
        double h = sh[i] * rise * fade * (0.85 + 0.15 * noise1(t * 3.3, n)) * (1.0 + 0.5 * std::max(0.0, noise1(t * 2.6, n + 70) - 0.55));
        if (h < 1.0) continue;
        const KfaLayer *ly = u < 0.3 ? (want_back ? KFA_BACK_LAYERS : KFA_LAYERS) : (u < 0.65 ? KFA_BACK_LAYERS : EMBER_LAYERS);
        int nL = u < 0.65 ? 4 : 3;
        double sx_v = noise1(t * 2.2, n + 40) * 1.5 - sx[i] * 0.02;
        kfa_flame_tongue_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, sx[i], sy[i], h, sw[i] * (0.6 + 0.4 * fade), sx_v, t, 0.0, n, H, ly, nL, 0.5, 1.1);
    }
}

// 32. kfa_brazier_sparks(C, L, lx0, lx1, H, pi, pf) -> span
// pi: [pw, ph, pox, poy, S]
// pf: [ptx, pty, pfx, fd, lk, t, D, RIM]
static void fn_kfa_brazier_sparks(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *H = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int64_t S = pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4], t = pf[5], D = pf[6], RIM = pf[7];
    int32_t SPARKS[4] = {H[1], H[2], H[4], H[5]};
    int32_t EMB[4] = {H[1], H[2], H[4], H[6]};
    int ly_min = ph, ly_max = -1;
    for (int i = 0; i < 60; ++i) {
        KfaRng r(kfa_hash2_u32(S + 600, i));
        double born = r.next() * D;
        double side = r.range(-1.0, 1.0);
        double y0 = RIM - r.range(4.0, 18.0);
        double vx0 = side * r.range(10.0, 40.0);
        double vy0 = -r.range(70.0, 150.0);
        double life0 = r.range(0.7, 1.7);
        double a0 = r.range(0.0, 6.3);
        double w0 = r.range(1.8, 3.2);
        double m0 = r.range(3.0, 8.0);
        bool big0 = r.chance(0.12);
        double x0 = side * 8.0;
        for (double age = kfa_fposmod(t - born, D); age < life0; age += D) {
            KfaDrift xy = kfa_drift(x0, y0, vx0, vy0, age, 0.0, -22.0, 1.9, 1.9);
            double k = 1.0 - age / life0;
            double mm = std::min(1.0, age * 1.5);
            double wob = m0 * (std::sin(age * w0 + a0) - std::sin(a0)) * mm;
            double wv = m0 * w0 * std::cos(age * w0 + a0) * mm;
            double vx = xy.vx + wv;
            if (std::sqrt(vx * vx + xy.vy * xy.vy) > 40.0) {
                kfa_fire_spark_unrot(C, L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, xy.x + wob, xy.y, vx, xy.vy, k, SPARKS, ly_min, ly_max);
            } else {
                kfa_fire_ember_unrot(C, L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, xy.x + wob, xy.y, k, big0 ? 2.0 : 1.0, EMB, age * 40.0 + a0, ly_min, ly_max);
            }
        }
    }
    ret_int(r_ret, kfa_pack_ly(ly_min, ly_max));
}

// 33. kfa_spirit_flame_draw(C, L, lx0, lx1, H, pi, pf) -> span
// pi: [pw, ph, pox, poy, S, COLD]
// pf: [ptx, pty, pfx, fd, lk, t]
static void fn_kfa_spirit_flame_draw(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *H = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int64_t S = pi[4];
    int32_t COLD = pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4], t = pf[5];
    constexpr double D = 3.0;
    double ph_v = t / D;
    double bob = std::sin(ph_v * KFA_TAU) * 1.5;
    double lean = kfa_eval_N(t, D, 0.67, S + 2) * 3.0;
    auto wave = [&](double v, double r, double k) {
        return (std::sin(r * 0.24 - ph_v * KFA_TAU * 2.0 + k) * 2.2 + std::sin(r * 0.11 - ph_v * KFA_TAU + k * 0.5) * 3.2) * v * v + lean * v * v;
    };
    double H0 = 44.0 * (0.92 + 0.08 * kfa_eval_N(t, D, 1.3, S + 3));
    double y0 = bob;
    double br = 0.9 + 0.1 * kfa_eval_N(t, D, 2.0, S + 4);
    int ly_min = ph, ly_max = -1;

    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, 0.0, y0 - 16.0, 60.0, COLD, 0.36 * br, ly_min, ly_max);
    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, wave(0.5, 20.0, 0.0) * 0.5, y0 - 20.0, 26.0, H[2], 0.2 * br, ly_min, ly_max);

    double w_curl = wave(0.9, 26.0, 0.0) * 0.5;
    for (int i = 0; i < 40; ++i) {
        KfaRng r(kfa_hash2_u32(S + 300, i));
        double born = r.next() * D;
        double x0 = r.range(-4.0, 4.0), yc = -H0 * r.range(0.55, 0.95);
        double vx0 = r.range(-7.0, 7.0), vy0 = -r.range(10.0, 22.0);
        double life0 = r.range(1.0, 1.9), s0 = r.range(1.4, 2.8), a0 = r.range(0.0, KFA_TAU), w0 = r.range(2.0, 3.5);
        for (double age = kfa_fposmod(t - born, D); age < life0; age += D) {
            KfaDrift xy = kfa_drift(x0 + w_curl, yc + y0, vx0, vy0, age, 0.0, -6.0, 1.2, 0.6);
            double k = 1.0 - age / life0;
            double cx = xy.x + std::sin(age * w0 + a0) * 3.0 * (age + 0.2);
            double a = std::min(1.0, age * 5.0) * k;
            kfa_fire_soft_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, cx, xy.y, s0 * (0.8 + age * 0.8), (uint32_t)H[4], 0.35 * a);
            kfa_fire_soft_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, cx - 0.4, xy.y - 0.6, s0 * 0.5 * (0.8 + age * 0.5), (uint32_t)H[2], 0.4 * a * k);
            sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, cx, xy.y, 6.0, H[3], 0.15 * a, ly_min, ly_max);
        }
    }

    static constexpr KfaLayer GHOST[5] = {{1.0, 1.0, 1}, {0.8, 0.92, 3}, {0.6, 0.78, 6}, {0.3, 0.42, 2}, {0.14, 0.22, 0}};
    auto ghost_tongue = [&](double gx, double gy, double gh, double gw, int mode, int64_t n_seed, double jit) {
        for (int li = 0; li < 5; ++li) {
            double lw = GHOST[li].lw, lh = GHOST[li].lh;
            double Llen = gh * lh;
            int32_t col = H[GHOST[li].ri];
            for (double r = 0.0; r <= Llen; r += 1.0) {
                double u = r / std::max(1.0, Llen);
                double v = r / gh;
                double half = gw * lw * std::pow(1.0 - u, 0.75) * std::min(1.0, (r + 1.5) / 4.0) + kfa_eval_N(t, D, 6.0, n_seed, r * 0.4) * jit * u;
                if (half < 0.3) continue;
                double c_off;
                if (mode == 0) c_off = wave(v, r, 2.1) - 6.0 * v * v + 3.0 * std::sin(v * 5.0 - ph_v * KFA_TAU * 2.0) * v;
                else if (mode == 1) c_off = wave(v, r, -1.8) + 6.0 * v * v - 3.0 * std::sin(v * 5.0 - ph_v * KFA_TAU * 2.0 + 1.0) * v;
                else c_off = wave(v, r, 0.0);
                double cx = gx + c_off;
                double Y = jround(gy - r);
                int px0 = (int)jround(cx - half), px1 = (int)jround(cx + half);
                for (int px = px0; px <= px1; ++px) put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)px, Y, col, 1.0);
            }
        }
    };
    double wl = std::max(0.0, 0.25 + 0.55 * kfa_eval_N(t, D, 1.7, S + 6));
    double wr = std::max(0.0, 0.25 + 0.55 * kfa_eval_N(t, D, 1.7, S + 7));
    if (wl > 0.12) ghost_tongue(-4.0, y0 - 4.0, H0 * wl, 2.4, 0, S * 11 + 1, 0.5);
    if (wr > 0.12) ghost_tongue(4.2, y0 - 4.0, H0 * wr, 2.4, 1, S * 11 + 2, 0.5);
    ghost_tongue(0.0, y0, H0, 8.6, 2, S * 11, 0.6);

    for (int k = 0; k < 2; ++k) {
        for (double r = 4.0; r < H0 * 0.72; r += 1.0) {
            double v = r / H0;
            double x = wave(v, r, 0.0) + std::sin(r * 0.35 - ph_v * KFA_TAU * 3.0 + (double)k * KFA_PI) * 2.2 * (1.0 - v);
            if (std::sin(r * 0.2 - ph_v * KFA_TAU * 4.0 + (double)k * 2.0) > 0.2) {
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y0 - r, k != 0 ? H[2] : H[1], 1.0);
            }
        }
    }

    static constexpr double GV[3] = {0.2, 0.45, 0.7};
    for (int i = 0; i < 3; ++i) {
        sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, wave(GV[i], H0 * GV[i], 0.0), y0 - H0 * GV[i], 12.0, H[2], 0.16 * br, ly_min, ly_max);
    }
    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, 0.0, y0 - 4.0, 9.0, H[1], 0.22 + 0.06 * kfa_eval_N(t, D, 3.0, S + 5), ly_min, ly_max);

    for (int i = 0; i < 34; ++i) {
        KfaRng r(kfa_hash2_u32(S + 400, i));
        double born = r.next() * D;
        double x0 = r.range(-7.0, 7.0), yc = -r.range(4.0, 28.0);
        double vx0 = r.range(-12.0, 12.0), vy0 = -r.range(14.0, 34.0);
        double life0 = r.range(0.9, 1.8), a0 = r.range(0.0, KFA_TAU);
        for (double age = kfa_fposmod(t - born, D); age < life0; age += D) {
            KfaDrift xy = kfa_drift(x0, yc + y0, vx0, vy0, age, 0.0, -10.0, 1.2, 1.2);
            double k = 1.0 - age / life0;
            double tw = 0.5 + 0.5 * std::sin(age * 14.0 + a0);
            double sx = xy.x + std::sin(age * 3.0 + a0) * 3.0;
            if (k * (0.4 + 0.6 * tw) < 0.2) continue;
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, sx, xy.y, (tw > 0.7 && k > 0.5) ? H[0] : (k > 0.5 ? H[1] : H[3]), 1.0);
            if (tw > 0.85 && k > 0.6) {
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, sx - 1.0, xy.y, H[3], 1.0);
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, sx + 1.0, xy.y, H[3], 1.0);
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, sx, xy.y - 1.0, H[3], 1.0);
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, sx, xy.y + 1.0, H[3], 1.0);
            }
            sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, sx, xy.y, 4.0, H[2], 0.3 * k, ly_min, ly_max);
        }
    }
    ret_int(r_ret, kfa_pack_ly(ly_min, ly_max));
}

// 34. kfa_blink_in_arrive(C, L, lx0, lx1, mask_data, sh_data, pi, pf) -> span
// pi: [pw, ph, pox, poy, aw, ah, ax, ay, f_frame, F6]
// pf: [ptx, pty, pfx, fd, lk, k]
static void fn_kfa_blink_in_arrive(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 8) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const uint8_t *mask = arg_pba(args[4]);
    const uint8_t *sh = arg_pba(args[5]);
    const int32_t *pi = arg_pi32_const(args[6]);
    const double *pf = arg_pf64_const(args[7]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int aw = pi[4], ah = pi[5], ax = pi[6], ay = pi[7];
    int64_t f_frame = pi[8];
    int32_t F6 = pi[9];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4], k = pf[5];
    auto inside = [&](int x, int y) { return x >= 0 && y >= 0 && x < aw && y < ah && mask[y * aw + x] != 0; };
    int ly_min = ph, ly_max = -1;
    for (int y = 0; y < ah; ++y) {
        for (int x = 0; x < aw; ++x) {
            if (inside(x, y)) {
                double kl = k * k * (sh[y * aw + x] == 1 ? 0.3 : 0.8);
                int sx = (int)std::floor(ptx + (std::floor((double)(ax + x)) + 0.5) * pfx);
                int sy = (int)std::floor(pty + std::floor((double)(ay + y)) + 0.5);
                kfa_add_light_at(L, lx0, lx1, pw, ph, pox, poy, sx, sy, (uint32_t)F6, kl * lk, ly_min, ly_max);
            } else if ((inside(x - 1, y) || inside(x + 1, y) || inside(x, y - 1) || inside(x, y + 1)) && h3(x, y, f_frame) < 0.85 * k) {
                int32_t col = (k > 0.5 && h3(x, y, 7) < 0.5) ? KFA_WHITE : F6;
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(ax + x), (double)(ay + y), col, 1.0);
            }
        }
    }
    ret_int(r_ret, kfa_pack_ly(ly_min, ly_max));
}

// 35. kfa_mana_burst_ring(C, pi, pf)
// pi: [pw, ph, pox, poy, col]
// pf: [ptx, pty, pfx, fd, cx, cy, r, rw, r_clip, a]
static void fn_kfa_mana_burst_ring(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 3) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    const int32_t *pi = arg_pi32_const(args[1]);
    const double *pf = arg_pf64_const(args[2]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int32_t col = pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double cx = pf[4], cy = pf[5], r = pf[6], rw = pf[7], r_clip = pf[8], a = pf[9];
    if (col == 0 || pw <= 0 || ph <= 0) return;
    double r0 = std::max(0.0, r - rw), rr = r * r, r02 = r0 * r0;
    double al = a * fd;
    bool opaque = !(al < 1.0);
    double scx = ptx + cx * pfx;
    double ax = ptx + (cx - r) * pfx, bx = ptx + (cx + r) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + cy - r), poy);
    int sy1 = std::min((int)std::ceil(pty + cy + r), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) return;
    for (int sy = sy0; sy <= sy1; ++sy) {
        double dy = (double)sy + 0.5 - pty - cy;
        double dy2 = dy * dy;
        if (dy2 > rr) continue;
        double hw = std::sqrt(rr - dy2);
        int ex0 = std::max(sx0, (int)std::floor(scx - hw - 1.0));
        int ex1 = std::min(sx1, (int)std::ceil(scx + hw + 1.0));
        int row = (sy - poy) * pw - pox;
        int by_m = (sy & 3) << 2;
        for (int sx = ex0; sx <= ex1; ++sx) {
            double dx = ((double)sx + 0.5 - ptx) * pfx - cx;
            double d2 = dx * dx + dy2;
            if (d2 > rr || d2 < r02) continue;
            double ang = std::atan2(dy, dx);
            if (cy + std::sin(ang) * r_clip > 0.0) continue;
            if (opaque || al > BAYER[by_m | (sx & 3)]) C[row + sx] = col;
        }
    }
}

static void register_kernels_fire_arcane(const StringNameBuf &cls) {
    { const VT a[] = {T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_PF64};
      reg_method(cls, "kfa_respawn_beam_column", fn_kfa_respawn_beam_column, 6, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32};
      reg_method(cls, "kfa_respawn_beam_body", fn_kfa_respawn_beam_body, 8, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "kfa_spawn_portal_hole", fn_kfa_spawn_portal_hole, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "kfa_spawn_portal_lip", fn_kfa_spawn_portal_lip, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "kfa_spawn_portal_burst", fn_kfa_spawn_portal_burst, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PI32, T_PI32, T_PF64, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "kfa_disintegrate_update", fn_kfa_disintegrate_update, 15, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "kfa_disintegrate_draw_motes", fn_kfa_disintegrate_draw_motes, 18, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "kfa_disintegrate_draw_body", fn_kfa_disintegrate_draw_body, 13, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PF64, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "kfa_egg_hatch_draw", fn_kfa_egg_hatch_draw, 13, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64, T_PF64, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "kfa_fire_flame_blade", fn_kfa_fire_flame_blade, 7, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "kfa_fire_sim_puffs", fn_kfa_fire_sim_puffs, 16, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PI32, T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "kfa_fire_burn_phase1", fn_kfa_fire_burn_phase1, 13, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "kfa_fire_burn_phase2", fn_kfa_fire_burn_phase2, 13, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "kfa_fire_tornado_draw", fn_kfa_fire_tornado_draw, 8, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "kfa_fire_breath_draw", fn_kfa_fire_breath_draw, 8, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "kfa_campfire_draw", fn_kfa_campfire_draw, 10, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "kfa_fireball_draw", fn_kfa_fireball_draw, 8, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "kfa_flamethrower_draw", fn_kfa_flamethrower_draw, 9, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "kfa_flame_pillar_column", fn_kfa_flame_pillar_column, 9, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "kfa_fire_rock_batch", fn_kfa_fire_rock_batch, 8, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PI32, T_PF64, T_PF64, T_PF64, T_PI32, T_PI32, T_PF64, T_PF64};
      reg_method(cls, "kfa_meteor_ps_update", fn_kfa_meteor_ps_update, 15, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "kfa_meteor_crater", fn_kfa_meteor_crater, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "kfa_meteor_head", fn_kfa_meteor_head, 5, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "kfa_arcane_beam_draw", fn_kfa_arcane_beam_draw, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "kfa_magic_circle_column", fn_kfa_magic_circle_column, 10, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "kfa_magic_circle_floor", fn_kfa_magic_circle_floor, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "kfa_rune_circle_rings", fn_kfa_rune_circle_rings, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "kfa_rune_circle_motes", fn_kfa_rune_circle_motes, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "kfa_arcane_missile_ribbon", fn_kfa_arcane_missile_ribbon, 9, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "kfa_arcane_orb_draw", fn_kfa_arcane_orb_draw, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "kfa_blink_in_bits", fn_kfa_blink_in_bits, 14, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64, T_PF64, T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "kfa_fire_ring_flames", fn_kfa_fire_ring_flames, 12, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "kfa_brazier_sparks", fn_kfa_brazier_sparks, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "kfa_spirit_flame_draw", fn_kfa_spirit_flame_draw, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PBA, T_PBA, T_PI32, T_PF64};
      reg_method(cls, "kfa_blink_in_arrive", fn_kfa_blink_in_arrive, 8, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64};
      reg_method(cls, "kfa_mana_burst_ring", fn_kfa_mana_burst_ring, 3, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
}
