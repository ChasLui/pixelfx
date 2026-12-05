// =========================================================================
// Slice 4: water/*, nature/*, weather/* native C++17 kernels
// All internal helpers prefixed with kwn_.
// =========================================================================

constexpr double KWN_PI = 3.14159265358979323846;
constexpr double KWN_TAU = 6.28318530717958647692;
constexpr int32_t KWN_WHITE = (int32_t)0xFFFFFFFFu;

static inline double kwn_clamp(double x, double a = 0.0, double b = 1.0) {
    return x < a ? a : (x > b ? b : x);
}

static inline double kwn_smooth(double e0, double e1, double x) {
    double t = kwn_clamp((x - e0) / (e1 - e0), 0.0, 1.0);
    return t * t * (3.0 - 2.0 * t);
}

static inline double kwn_sign(double x) {
    return x > 0.0 ? 1.0 : (x < 0.0 ? -1.0 : 0.0);
}

static inline double kwn_posmod(double x, double m) {
    double r = std::fmod(x, m);
    if (r < 0.0) r += m;
    if (r >= m) r = 0.0;
    return r;
}

static inline int64_t kwn_imod(int64_t a, int64_t m) {
    int64_t r = a % m;
    return r < 0 ? r + m : r;
}

static inline double kwn_ease_out_cubic(double t) {
    double oc = 1.0 - t;
    return 1.0 - oc * oc * oc;
}

static inline double kwn_ease_in_out_sine(double t) {
    return -(std::cos(KWN_PI * t) - 1.0) * 0.5;
}

static inline double kwn_tile_noise(double x, double y, int64_t px, int64_t py, int64_t seed) {
    int64_t ix = (int64_t)std::floor(x);
    int64_t iy = (int64_t)std::floor(y);
    double fx = x - (double)ix;
    double fy = y - (double)iy;
    double ux = fx * fx * (3.0 - 2.0 * fx);
    double uy = fy * fy * (3.0 - 2.0 * fy);
    int64_t x0 = px != 0 ? kwn_imod(ix, px) : ix;
    int64_t x1 = px != 0 ? kwn_imod(ix + 1, px) : ix + 1;
    int64_t y0 = py != 0 ? kwn_imod(iy, py) : iy;
    int64_t y1 = py != 0 ? kwn_imod(iy + 1, py) : iy + 1;
    double a = h3(x0, y0, seed);
    double b = h3(x1, y0, seed);
    double c = h3(x0, y1, seed);
    double d = h3(x1, y1, seed);
    double ab = a + (b - a) * ux;
    double cd = c + (d - c) * ux;
    return (ab + (cd - ab) * uy) * 2.0 - 1.0;
}

static inline double kwn_loop_noise(double phase, double radius, int64_t seed) {
    double a = phase * KWN_TAU;
    return noise2(std::cos(a) * radius + 50.0, std::sin(a) * radius + 50.0, seed);
}

static inline uint32_t kwn_rng2(int64_t a, int64_t b) {
    uint32_t h = 0x9e3779b9u;
    h = hash_step(h, a);
    h = hash_step(h, b);
    return h ? h : 1u;
}

static inline int kwn_rng_int_r(uint32_t &s, double a, double b) {
    return (int)std::floor(a + (b + 1.0 - a) * sp_rng_next(s));
}

static inline int64_t kwn_pack_span(int ly_min, int ly_max) {
    return (ly_min <= ly_max) ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1;
}

static inline void kwn_light_unrot(int32_t *L, int32_t *lx0, int32_t *lx1, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double lk, double x, double y, int32_t col, double k, int &ly_min, int &ly_max) {
    double kk = k * lk;
    if (!(kk > 0.004)) return;
    int rx = (int)std::floor(ptx + (std::floor(x) + 0.5) * pfx) - pox;
    int ry = (int)std::floor(pty + std::floor(y) + 0.5) - poy;
    if (rx < 0 || ry < 0 || rx >= pw || ry >= ph) return;
    uint32_t cu = (uint32_t)col;
    add_light_px(L, ry * pw + rx, (double)(cu & 255u), (double)((cu >> 8) & 255u), (double)((cu >> 16) & 255u), kk, kk <= 1.0);
    if (rx < lx0[ry]) lx0[ry] = rx;
    if (rx > lx1[ry]) lx1[ry] = rx;
    if (ry < ly_min) ly_min = ry;
    if (ry > ly_max) ly_max = ry;
}

static inline void kwn_put_screen(int32_t *C, int pw, int ph, int pox, int poy, int sx, int sy, int32_t col, double al) {
    if (col == 0 || !(al > 0.0)) return;
    if (al < 1.0 && al <= BAYER[((sy & 3) << 2) | (sx & 3)]) return;
    int rx = sx - pox, ry = sy - poy;
    if (rx >= 0 && ry >= 0 && rx < pw && ry < ph) C[ry * pw + rx] = col;
}

static inline void kwn_line_alpha_unrot(int32_t *C, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double fd, double x0, double y0, double x1, double y1, int32_t col, double a0, double a1) {
    if (col == 0) return;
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
    int err = dx + dy;
    double inv_n = 1.0 / (double)n;
    int i = 0;
    for (;;) {
        double u = (double)i * inv_n;
        ++i;
        double al = (a0 + a1 * u) * fd;
        if (!(al < 1.0) || al > BAYER[((sy & 3) << 2) | (sx & 3)]) {
            int rx = sx - pox, ry = sy - poy;
            if (rx >= 0 && ry >= 0 && rx < pw && ry < ph) C[ry * pw + rx] = col;
        }
        if (sx == ex && sy == ey) break;
        int e2 = 2 * err;
        if (e2 >= dy) { err += dy; sx += stepx; }
        if (e2 <= dx) { err += dx; sy += stepy; }
    }
}

static inline void kwn_sparkle_unrot(int32_t *C, int32_t *L, int32_t *lx0, int32_t *lx1, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double fd, double lk, double x, double y, double arm, int32_t col, int32_t tip, double k, int &ly_min, int &ly_max) {
    int n = (int)jround(arm);
    if (n < 1) return;
    int X = (int)std::floor(x);
    int Y = (int)std::floor(y);
    static const int CROSS[4][2] = {{1,0},{-1,0},{0,1},{0,-1}};
    static const int DIAG[4][2] = {{1,1},{-1,-1},{1,-1},{-1,1}};
    for (int d = 1; d <= n; ++d) {
        int32_t cc = ((double)d > (double)n * 0.6) ? tip : col;
        for (int e = 0; e < 4; ++e)
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(X + CROSS[e][0] * d), (double)(Y + CROSS[e][1] * d), cc, 1.0);
    }
    if (n >= 3) {
        for (int e = 0; e < 4; ++e)
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(X + DIAG[e][0]), (double)(Y + DIAG[e][1]), col, 1.0);
    }
    if (n >= 6) {
        for (int e = 0; e < 4; ++e)
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(X + DIAG[e][0] * 2), (double)(Y + DIAG[e][1] * 2), tip, 1.0);
    }
    put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)X, (double)Y, KWN_WHITE, 1.0);
    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 4.0 + (double)n * 2.0, col, k, ly_min, ly_max);
}

static inline double kwn_sample_field(const double *fd, int fw, int fh, double u, double v) {
    int x = (int)std::floor(u);
    int y = (int)std::floor(v);
    double fx = u - (double)x;
    double fy = v - (double)y;
    int m = fw - 1;
    int n = fh - 1;
    int x0 = x & m, x1 = (x + 1) & m;
    int y0 = (y & n) * fw, y1 = ((y + 1) & n) * fw;
    double a = fd[y0 + x0], b = fd[y0 + x1], c = fd[y1 + x0], e = fd[y1 + x1];
    return a + (b - a) * fx + (c - a + (a - b - c + e) * fx) * fy;
}

// =========================================================================
// 1. nature_tornado_crown(C, C_pal, pi, pf)
// pi: [w, h, ox, oy, back, seed]
// pf: [tx, ty, fx, fade, FH, cx, r, t, dur, flash, SY]
// =========================================================================
static void fn_nature_tornado_crown(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *Cp = arg_pi32_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    bool back = pi[4] != 0;
    int64_t seed = (int64_t)pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double FH = pf[4], cx = pf[5], r = pf[6], t = pf[7], dur = pf[8], flash = pf[9], SY = pf[10];
    double y0 = -FH - 3.0;
    int d = back ? 1 : 0;
    double fk = flash * 0.6;
    uint32_t c7 = (uint32_t)Cp[7];
    int32_t lit_tab[8];
    for (int i = 0; i < 8; ++i) lit_tab[i] = color_mix((uint32_t)Cp[i], c7, fk);
    double back_a = back ? 0.75 : 1.0;

    for (int j = 0; j < 16; ++j) {
        uint32_t rs = kwn_rng2(seed, j);
        double rr = r * sp_rng_range(rs, 0.4, 1.15);
        int K = kwn_rng_int_r(rs, 1.0, 2.0);
        double span = sp_rng_range(rs, 1.4, 2.8);
        double head = sp_rng_range(rs, 0.0, KWN_TAU) + (KWN_TAU * (double)K * t) / dur;
        double th0 = sp_rng_range(rs, 3.2, 6.0);
        double lift = sp_rng_range(rs, -4.0, 3.0) - (1.0 - rr / (r * 1.15)) * 5.0;
        double step = 0.6 / rr;
        for (double s2 = 0.0; s2 <= span; s2 += step) {
            double th = head - s2;
            double sn = std::sin(th);
            if ((sn > 0.0) == back) continue;
            double k = s2 / span;
            double th2 = th0 * std::sin(KWN_PI * std::pow(1.0 - k, 0.7));
            double x = cx + rr * std::cos(th);
            double y = y0 + lift + rr * SY * sn;
            int T = std::max(1, (int)jround(th2));
            bool is_lit = std::cos(th) < 0.3;
            double alpha = (0.55 + 0.35 * (1.0 - k)) * back_a;
            int32_t c_top = lit_tab[(is_lit ? 6 : 5) - d];
            int32_t c_i1 = lit_tab[4 - d];
            int32_t c_mid = lit_tab[3 - d];
            double ybase = y - (double)T * 0.5;
            for (int i = 0; i < T; ++i) {
                int32_t col;
                if (i == 0) col = c_top;
                else if (i == T - 1 && T > 2) col = Cp[1];
                else col = (i == 1) ? c_i1 : c_mid;
                sp_blend_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, ybase + (double)i, col, alpha);
            }
        }
    }
}

// =========================================================================
// 2. nature_root_snare_root(C, C_pal, pi, pf)
// pi: [w, h, ox, oy, back, NP, dir]
// pf: [tx, ty, fx, fade, th0, turns, r0, leg, h, cinch, g, a, SY]
// =========================================================================
static void fn_nature_root_snare_root(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *Cp = arg_pi32_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    bool back = pi[4] != 0;
    int NP = pi[5];
    double dir = (double)pi[6];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double th0 = pf[4], turns = pf[5], r0 = pf[6], leg = pf[7], rh = pf[8], cinch = pf[9], g = pf[10], alpha = pf[11], SY = pf[12];
    int n = (int)std::floor((double)NP * g);
    if (n <= 0 || NP <= 0 || NP > 128) return;

    double px_pts[129], py_pts[129], pz_pts[129], ps_pts[129];
    for (int i = 0; i <= n; ++i) {
        double s = (double)i / (double)NP;
        double th = th0 + dir * KWN_TAU * turns * s;
        double ec = kwn_ease_out_cubic(std::min(1.0, s * 3.5));
        double rad = r0 + ((leg - cinch * 1.6) - r0) * ec;
        double sn = std::sin(th);
        px_pts[i] = std::cos(th) * rad;
        py_pts[i] = -rh * std::pow(s, 1.05) + sn * rad * SY;
        pz_pts[i] = sn;
        ps_pts[i] = s;
    }
    int dim = back ? 1 : 0;
    for (int i = 0; i < n; ++i) {
        bool front = (pz_pts[i] + pz_pts[i + 1]) * 0.5 >= 0.0;
        if (front == back) continue;
        double ax = px_pts[i], ay = py_pts[i], bx = px_pts[i + 1], by = py_pts[i + 1];
        double dx = bx - ax, dy = by - ay;
        double L = std::sqrt(dx * dx + dy * dy);
        if (L == 0.0) L = 1.0;
        double invL = 1.0 / L;
        double invL2 = invL * invL;
        double nx = -dy * invL, ny = dx * invL;
        double up = (nx * -0.6 + ny * -0.8 > 0.0) ? 1.0 : -1.0;
        double w = (1.4 + 3.6 * std::pow(1.0 - ps_pts[i], 0.8)) * 0.5 + 0.35;
        double inv_w = 1.0 / w;
        bool bark_rnd = h2((int64_t)jround(ps_pts[i] * 40.0), 3) < 0.4;
        int y0 = (int)std::floor(std::min(ay, by) - w - 1.0);
        int y1 = std::min(0, (int)std::ceil(std::max(ay, by) + w + 1.0));
        int x0 = (int)std::floor(std::min(ax, bx) - w - 1.0);
        int x1 = (int)std::ceil(std::max(ax, bx) + w + 1.0);
        for (int y = y0; y <= y1; ++y) {
            double py = (double)y + 0.5 - ay;
            for (int x = x0; x <= x1; ++x) {
                double px = (double)x + 0.5 - ax;
                double u = (px * dx + py * dy) * invL2;
                if (u < -0.2 || u > 1.2) continue;
                double d = px * nx + py * ny;
                double ad = std::abs(d);
                if (ad > w) continue;
                double side = kwn_sign(d) * up;
                double q = ad * inv_w;
                int i2;
                if (q > 0.72) i2 = side > 0.0 ? 7 : 1;
                else if (side > 0.0) i2 = q > 0.3 ? 6 : 5;
                else i2 = q > 0.35 ? 2 : 3;
                if (q < 0.25 && bark_rnd) i2 = 4;
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, Cp[std::max(1, i2 - dim)], alpha);
            }
        }
        if ((i % 7) == 3 && w > 1.2) {
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, ax - nx * up * (w + 1.0), ay - ny * up * (w + 1.0), Cp[2 - dim], alpha);
        }
    }
}

// =========================================================================
// 3. nature_poison_cloud_heights(H_a, T_f64, pi, pf)
// T_f64: [s, q, x, h] * nT
// pi: [X, si, flow, seed, nT]
// pf: [E, sh_h, sh_e, ph]
// =========================================================================
static void fn_nature_poison_cloud_heights(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    double *H_a = arg_pf64(args[0]);
    const double *Tf = arg_pf64_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);
    int X = pi[0], si = pi[1], flow = pi[2], seed = pi[3], nT = pi[4];
    double E = pf[0], sh_h = pf[1], sh_e = pf[2], ph = pf[3];
    double inv_Ee = 1.0 / (E * sh_e);
    double ny = (double)si * 3.7;
    double ph_flow = ph * (double)flow;
    for (int xi = -X; xi <= X; ++xi) {
        double x = (double)xi + 0.5;
        double ax = std::abs(x);
        double env = 1.0 - kwn_smooth(0.5, 1.0, ax * inv_Ee);
        double r = kwn_tile_noise(ax * 0.07 - ph_flow, ny, flow, 0, seed + si);
        double h = sh_h * env * (0.55 + 0.45 * r);
        for (int ti = 0; ti < nT; ++ti) {
            double gs = Tf[ti * 4 + 0];
            double gq = Tf[ti * 4 + 1];
            double gx = Tf[ti * 4 + 2];
            double gh = Tf[ti * 4 + 3];
            double behind = gs * (gx - x);
            if (behind < -1.5 || behind > 30.0) continue;
            double v = gh * std::sqrt(std::max(0.0, 1.0 - behind / 30.0)) * kwn_smooth(-1.5, 1.5, behind) * (1.0 - kwn_smooth(0.75, 1.0, gq));
            if (v > h) h = v;
        }
        H_a[xi + X] = h;
    }
}

// =========================================================================
// 4. nature_poison_cloud_curls(C, C_pal, T_f64, pi, pf)
// pi: [w, h, ox, oy, d, nT]
// pf: [tx, ty, fx, fade, sh_a]
// =========================================================================
static void fn_nature_poison_cloud_curls(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *Cp = arg_pi32_const(args[1]);
    const double *Tf = arg_pf64_const(args[2]);
    const int32_t *pi = arg_pi32_const(args[3]);
    const double *pf = arg_pf64_const(args[4]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], d = pi[4], nT = pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], sh_a = pf[4];
    int32_t c_hi = Cp[5 - d], c_lo = Cp[4 - d];
    for (int ti = 0; ti < nT; ++ti) {
        double gs = Tf[ti * 4 + 0];
        double gq = Tf[ti * 4 + 1];
        double gx = Tf[ti * 4 + 2];
        double gh = Tf[ti * 4 + 3];
        double k = std::sin(KWN_PI * gq);
        if (k < 0.15 || gh < 4.0) continue;
        double r = 1.8 + gh * 0.22;
        double cx = gx - gs * r * 0.6;
        double cy = -gh * 0.72;
        double spin = -gs * gq * KWN_TAU * 2.2;
        for (double a = 0.0; a < 4.6; a += 0.1) {
            double rr = r * (1.0 - a * 0.12);
            double cs = std::cos(spin + a);
            double sn = std::sin(spin + a);
            double px = cx + gs * cs * rr;
            double py = cy + sn * rr;
            double w = 1.6 * (1.0 - a / 6.0);
            double al = sh_a * 0.75 * k * (1.0 - a / 5.5);
            for (double o = -w; o <= w; o += 0.8) {
                double qx = px + gs * cs * o;
                double qy = py + sn * o;
                sp_blend_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, qx, qy, o > w * 0.4 ? c_hi : c_lo, al);
            }
        }
    }
}

// =========================================================================
// 5. nature_poison_cloud_plume(C, C_pal, pi, pf)
// pi: [w, h, ox, oy]
// pf: [tx, ty, fx, fade, x0, amp, ph, age, head, tail, fade_p]
// =========================================================================
static void fn_nature_poison_cloud_plume(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *Cp = arg_pi32_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double x0 = pf[4], amp = pf[5], phv = pf[6], age = pf[7], head = pf[8], tail = pf[9], fade_p = pf[10];
    double span = std::max(1.0, head - tail);
    for (double h = tail; h <= head; h += 0.7) {
        double s = (h - tail) / span;
        double tw = std::cos(h * 0.22 + age * 2.4 + phv);
        double w = 0.6 + 2.2 * std::abs(tw) * (1.0 - s * 0.5);
        double x = x0 + amp * std::sin(h * 0.12 + age + phv) * (0.4 + s);
        double a = fade_p * std::sin(KWN_PI * std::min(1.0, s * 1.2)) * 0.32;
        int32_t c_in = tw > 0.0 ? Cp[6] : Cp[3];
        int32_t c_out = tw > 0.0 ? Cp[5] : Cp[2];
        double hw = w * 0.5;
        for (double o = -w; o <= w; o += 1.0) {
            sp_blend_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x + o, -h, std::abs(o) < hw ? c_in : c_out, a);
        }
    }
}

// =========================================================================
// 6. nature_vine_whip_vine(C, C_pal, pts_f64, pi, pf)
// pi: [w, h, ox, oy, N]
// pf: [tx, ty, fx, fade, LS]
// =========================================================================
static void fn_nature_vine_whip_vine(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *Cp = arg_pi32_const(args[1]);
    const double *pts = arg_pf64_const(args[2]);
    const int32_t *pi = arg_pi32_const(args[3]);
    const double *pf = arg_pf64_const(args[4]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], N = pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], LS = pf[4];
    for (int i = 0; i < N; ++i) {
        double ax = pts[i * 2], ay = pts[i * 2 + 1];
        double bx = pts[(i + 1) * 2], by = pts[(i + 1) * 2 + 1];
        double dx = bx - ax, dy = by - ay;
        double L = std::sqrt(dx * dx + dy * dy);
        if (L == 0.0) L = 1.0;
        double invL = 1.0 / L, invL2 = invL * invL;
        double nx = -dy * invL, ny = dx * invL;
        double w0 = (1.2 + 4.8 * std::pow(1.0 - (double)i / (double)N, 0.7)) * 0.5;
        double w1 = (1.2 + 4.8 * std::pow(1.0 - (double)(i + 1) / (double)N, 0.7)) * 0.5;
        double up = (nx * -0.6 + ny * -0.8 > 0.0) ? 1.0 : -1.0;
        int X0 = (int)std::floor(std::min(ax, bx) - 4.0);
        int X1 = (int)std::ceil(std::max(ax, bx) + 4.0);
        int Y0 = (int)std::floor(std::min(ay, by) - 4.0);
        int Y1 = std::min(0, (int)std::ceil(std::max(ay, by) + 4.0));
        for (int y = Y0; y <= Y1; ++y) {
            double py = (double)y + 0.5 - ay;
            for (int x = X0; x <= X1; ++x) {
                double px = (double)x + 0.5 - ax;
                double u = (px * dx + py * dy) * invL2;
                if (u < -0.15 || u > 1.15) continue;
                double d = px * nx + py * ny;
                double uc = kwn_clamp(u);
                double w = w0 + (w1 - w0) * uc + 0.35;
                double ad = std::abs(d);
                if (ad > w) continue;
                double side = kwn_sign(d) * up;
                double q = ad / w;
                double arc = ((double)i + u) * LS;
                int32_t col;
                if (q > 0.8) col = side > 0.0 ? Cp[5] : Cp[1];
                else if (side > 0.0) col = q > 0.35 ? Cp[4] : Cp[3];
                else if (q > 0.4) col = Cp[2];
                else col = Cp[3];
                if (w > 1.6 && std::abs(std::fmod(arc + d * 0.8, 5.0) - 2.5) < 0.45 && q < 0.8) col = Cp[2];
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, col, 1.0);
            }
        }
    }
}

// =========================================================================
// 7. nature_vine_whip_haze(C, pts_f64, pi, pf)
// pts_f64: [x0, y0, x1, y1, ...] (np points)
// pi: [w, h, ox, oy, np, col]
// pf: [tx, ty, fx, fade, alpha]
// =========================================================================
static void fn_nature_vine_whip_haze(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const double *pts = arg_pf64_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], np = pi[4];
    int32_t col = pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], alpha = pf[4];
    if (np < 3 || col == 0 || !(alpha * fd > 0.004)) return;
    double x0 = 1e30, y0 = 1e30, x1 = -1e30, y1 = -1e30;
    for (int i = 0; i < np; ++i) {
        double px = pts[i * 2], py = pts[i * 2 + 1];
        if (px < x0) x0 = px;
        if (px > x1) x1 = px;
        if (py < y0) y0 = py;
        if (py > y1) y1 = py;
    }
    int iy0 = (int)std::floor(y0), iy1 = (int)std::ceil(y1);
    int ix0 = (int)std::floor(x0), ix1 = (int)std::ceil(x1);
    for (int y = iy0; y <= iy1; ++y) {
        double py = (double)y + 0.5;
        for (int x = ix0; x <= ix1; ++x) {
            double px = (double)x + 0.5;
            bool inside = false;
            int j = np - 1;
            for (int i = 0; i < np; ++i) {
                double xi = pts[i * 2], yi = pts[i * 2 + 1];
                double xj = pts[j * 2], yj = pts[j * 2 + 1];
                if ((yi > py) != (yj > py) && px < ((xj - xi) * (py - yi)) / (yj - yi) + xi)
                    inside = !inside;
                j = i;
            }
            if (inside) sp_blend_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, col, alpha);
        }
    }
}

// =========================================================================
// 8. nature_toxic_puddle_pool(C, L, lx0, lx1, C_pal, Sh_pal, pi, pf) -> span
// pi: [w, h, ox, oy, seed]
// pf: [tx, ty, fx, fade, lk, W, t, D]
// =========================================================================
static inline double kwn_toxic_surf(double x, double W, double t, double D) {
    double d = std::min(1.0, std::abs(x) / W);
    double ph = (KWN_TAU * t) / D;
    double lens = std::sqrt(1.0 - d * d) * 6.6 + (d > 0.8 ? 1.6 * kwn_smooth(0.8, 0.9, d) : 0.0);
    double s1 = std::max(0.0, std::sin(x * 0.09 - ph));
    double s2 = std::max(0.0, std::sin(x * 0.06 + ph * 2.0 + 1.0));
    double s1_2 = s1 * s1, s1_6 = s1_2 * s1_2 * s1_2;
    double s2_2 = s2 * s2, s2_4 = s2_2 * s2_2, s2_8 = s2_4 * s2_4;
    double swell = s1_6 * 1.2 + s2_8 * 0.9;
    return -jround(lens + swell * (1.0 - d));
}

static void fn_nature_toxic_puddle_pool(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 8) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *Cp = arg_pi32_const(args[4]);
    const int32_t *Sh = arg_pi32_const(args[5]);
    const int32_t *pi = arg_pi32_const(args[6]);
    const double *pf = arg_pf64_const(args[7]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int64_t seed = (int64_t)pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double W = pf[5], t = pf[6], D = pf[7];
    double phv = t / D;
    int64_t t10 = (int64_t)std::floor(t * 10.0);
    int ly_min = ph, ly_max = -1;
    int x0 = (int)std::floor(-W - 1.0), x1 = (int)std::ceil(W + 1.0);
    for (int x = x0; x <= x1; ++x) {
        double d = std::abs((double)x + 0.5) / W;
        if (d > 1.03) continue;
        int top = (int)kwn_toxic_surf((double)x + 0.5, W, t, D);
        double oil = 0.6 * kwn_tile_noise((double)x * 0.08, phv * 4.0, 0, 4, seed)
                   + 0.6 * kwn_tile_noise((double)x * 0.11 - phv * 4.0, 1.0, 4, 0, seed + 1);
        double hue = kwn_tile_noise((double)x * 0.05, phv * 2.0 + 7.0, 0, 2, seed + 3);
        double pulse = 0.5 + 0.5 * std::sin((KWN_TAU * t) / D + (double)x * 0.03);
        double wv = 0.6 + 0.6 * pulse;
        double sin2 = 0.2 * std::sin((KWN_TAU * t * 2.0) / D + (double)x * 0.15);
        for (int y = top; y <= 2; ++y) {
            if ((y == 2 && d > 0.75) || (y == 1 && d > 0.9)) continue;
            int32_t col;
            if (d > 0.93 && y <= 0) {
                col = (y == top) ? Cp[7] : Cp[6];
            } else if (y == top) {
                bool glint = std::abs(kwn_posmod((double)x * 0.07 - phv * 3.0, 1.0) - 0.5) < 0.012
                          || h2((int64_t)x, t10) < 0.015;
                if (glint) {
                    col = KWN_WHITE;
                    kwn_light_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)x, (double)y, Cp[7], 0.5, ly_min, ly_max);
                } else if (oil > 0.55) {
                    col = hue > 0.0 ? Sh[3] : Sh[2];
                } else if (oil > 0.15) {
                    col = hue > 0.0 ? Sh[1] : Cp[5];
                } else {
                    col = Cp[5];
                }
            } else if (y == top + 1) {
                col = oil > 0.4 ? Sh[0] : Cp[3];
            } else if (y >= 1) {
                col = Cp[0];
            } else {
                double v = std::abs(kwn_tile_noise((double)x * 0.09, (double)y * 0.75 + phv * 4.0, 0, 4, seed + 7) + sin2);
                if (v < 0.035 * wv) col = Cp[7];
                else if (v < 0.08 * wv) col = Cp[6];
                else if (v < 0.14 * wv) col = Cp[4];
                else col = Cp[1];
                if (v < 0.08 * wv) {
                    kwn_light_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)x, (double)y, Cp[6], 0.25 + 0.3 * pulse, ly_min, ly_max);
                }
            }
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, col, 1.0);
        }
        if (d > 0.9 && d <= 1.03) {
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)(top - 1), Cp[1], 1.0);
        }
    }
    for (int si = 0; si < 2; ++si) {
        double s = si == 0 ? -1.0 : 1.0;
        for (int k = 1; k < 7; ++k) {
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, s * (W + (double)k), 0.0, k < 3 ? Cp[6] : Cp[5], 1.0 - (double)k / 7.0);
        }
    }
    ret_int(r_ret, kwn_pack_span(ly_min, ly_max));
}

// =========================================================================
// 9. nature_toxic_puddle_ribbon(C, pi, pf)
// pi: [w, h, ox, oy, grey_col, c6_col]
// pf: [tx, ty, fx, fade, x0, y0, age, amp, w, ph, head, tail, fray, fade_r]
// =========================================================================
static void fn_nature_toxic_puddle_ribbon(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 3) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *pi = arg_pi32_const(args[1]);
    const double *pf = arg_pf64_const(args[2]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    uint32_t grey = (uint32_t)pi[4], c6 = (uint32_t)pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double x0 = pf[4], y0 = pf[5], age = pf[6], amp = pf[7], w = pf[8], phv = pf[9];
    double head = pf[10], tail = pf[11], fray = pf[12], fade_r = pf[13];
    int n = fray > 0.05 ? 3 : 1;
    double span = std::max(1.0, head - tail);
    double amul = (n == 1) ? 1.0 : (0.65 - 0.25 * fray);
    for (double h = tail; h <= head; h += 0.5) {
        double s = (h - tail) / span;
        double cx = x0 + amp * std::sin(h * w + phv + age * 1.6) * (0.3 + s);
        double y = y0 - h;
        double a = fade_r * std::sin(KWN_PI * s) * 0.45;
        double lit = std::max(0.0, 1.0 - h / 22.0) * (1.0 - 0.6 * fray);
        int32_t vap = color_mix(grey, c6, 0.75 * lit);
        double af = a * amul * (0.8 + 0.4 * lit);
        for (int q = 0; q < n; ++q) {
            double off = 0.0;
            if (n != 1) {
                off = fray * s * (double)(q - 1) * 3.0 + fray * 2.5 * std::sin(h * (0.35 + (double)q * 0.17) + phv * (double)(q + 1) + age * 2.0);
            }
            sp_blend_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, cx + off, y, vap, af);
        }
    }
}

// =========================================================================
// 10. nature_toxic_puddle_bubble(C, C_pal, Sh_pal, pi, pf)
// pi: [w, h, ox, oy, X, Y]
// pf: [tx, ty, fx, fade, rx, ry, inner]
// =========================================================================
static void fn_nature_toxic_puddle_bubble(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *Cp = arg_pi32_const(args[1]);
    const int32_t *Sh = arg_pi32_const(args[2]);
    const int32_t *pi = arg_pi32_const(args[3]);
    const double *pf = arg_pf64_const(args[4]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], X = pi[4], Y = pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double rx = pf[4], ry = pf[5], inner = pf[6];
    double irx = 1.0 / std::max(0.6, rx), iry = 1.0 / std::max(0.6, ry);
    int j0 = -(int)std::ceil(ry) - 1;
    int i0 = -(int)std::ceil(rx) - 1, i1 = (int)std::ceil(rx) + 1;
    for (int j = j0; j <= 0; ++j) {
        double yv = (double)j * iry;
        double yv2 = yv * yv;
        for (int i = i0; i <= i1; ++i) {
            double xv = (double)i * irx;
            double dd = std::sqrt(xv * xv + yv2);
            if (dd > 1.1) continue;
            int32_t col;
            if (dd > 0.9) col = Cp[0];
            else if (dd < 0.55 * inner && (double)j > -ry * 0.75) col = dd < 0.3 * inner ? Cp[6] : Cp[5];
            else if (dd < 0.8 * inner) col = Cp[4];
            else col = (double)j < -ry * 0.5 ? Cp[2] : Cp[3];
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(X + i), (double)(Y + j), col, 1.0);
        }
    }
    if (rx > 1.8) {
        for (double a = 3.5; a < 4.7; a += 0.16) {
            int32_t col = a < 3.9 ? Sh[3] : (a < 4.3 ? Cp[7] : Sh[1]);
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)X + std::cos(a) * rx * 0.68, (double)Y + std::sin(a) * ry * 0.68, col, 1.0);
        }
    }
    if (rx > 1.2) {
        int ox0 = (int)jround(rx * 0.35), oy0 = (int)jround(ry * 0.62);
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(X - ox0), (double)(Y - oy0), KWN_WHITE, 1.0);
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(X - ox0 + 1), (double)(Y - oy0), Cp[7], 1.0);
    }
}

// =========================================================================
// 11. nature_leaf_storm_wind(C, L, lx0, lx1, C_pal, pi, pf) -> span
// pi: [w, h, ox, oy, back, seed_wind, seed_swirl]
// pf: [tx, ty, fx, fade, lk, t, dur, SY, TOP]
// =========================================================================
static void fn_nature_leaf_storm_wind(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *Cp = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    bool back = pi[4] != 0;
    int64_t seed_w = (int64_t)pi[5];
    int64_t seed_s = (int64_t)pi[6];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], dur = pf[6], SY = pf[7], TOP = pf[8];
    int ly_min = ph, ly_max = -1;

    if (seed_s != 0) {
        for (int j = 0; j < 6; ++j) {
            uint32_t rs = kwn_rng2(seed_s, j);
            double rr = sp_rng_range(rs, 12.0, 24.0);
            double th0 = sp_rng_range(rs, 0.0, KWN_TAU) + (KWN_TAU * 3.0 * t) / dur;
            double span = sp_rng_range(rs, 0.5, 1.0);
            double step = 0.6 / rr;
            for (double s = 0.0; s < span; s += step) {
                double th = th0 - s;
                double sn = std::sin(th);
                if ((sn > 0.0) == back) continue;
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, std::cos(th) * rr, 0.5 + rr * 0.2 * sn, s < span * 0.4 ? Cp[3] : Cp[2], 1.0 - s / span);
            }
        }
    }

    for (int j = 0; j < 16; ++j) {
        uint32_t rs = kwn_rng2(seed_w, j);
        double y0 = -sp_rng_range(rs, 4.0, TOP - 4.0);
        double ring_r = 15.0 + 9.0 * kwn_clamp(-y0 / TOP);
        double r = ring_r * sp_rng_range(rs, 1.0, 1.25);
        int K = kwn_rng_int_r(rs, 2.0, 3.0);
        double span = sp_rng_range(rs, 1.1, 2.4);
        double head = sp_rng_range(rs, 0.0, KWN_TAU) + (KWN_TAU * (double)K * t) / dur;
        double rise = sp_rng_range(rs, -0.18, 0.18);
        double step = 0.45 / r;
        for (double s = 0.0; s <= span; s += step) {
            double th = head - s;
            double sn = std::sin(th);
            if ((sn > 0.0) == back) continue;
            double k = s / span;
            double x = std::cos(th) * r;
            double y = y0 + sn * r * SY + (th - head) * rise * 4.0;
            int32_t col;
            if (back) col = k < 0.3 ? Cp[3] : Cp[2];
            else if (k < 0.06) { (void)sp_rng_next(rs); col = KWN_WHITE; }
            else if (k < 0.15) col = Cp[5];
            else if (k < 0.4) col = Cp[4];
            else col = Cp[3];
            if (k < 0.45) put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, col, 1.0);
            else sp_blend_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, col, 1.6 * (1.0 - k));
        }
        if (!back && std::sin(head) > 0.0) {
            sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, std::cos(head) * r, y0 + std::sin(head) * r * SY, 5.0, Cp[4], 0.25, ly_min, ly_max);
        }
    }
    ret_int(r_ret, kwn_pack_span(ly_min, ly_max));
}

// =========================================================================
// 12. nature_thorns_thorn(C, C_pal, pi, pf)
// pi: [w, h, ox, oy, white, s_seed]
// pf: [tx, ty, fx, fade, x, w, hook, lean, h, base, alpha]
// =========================================================================
static void fn_nature_thorns_thorn(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *Cp = arg_pi32_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    bool white = pi[4] != 0;
    int64_t s_seed = (int64_t)pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double sx = pf[4], sw = pf[5], hook = pf[6], lean = pf[7], h = pf[8], base = pf[9], alpha = pf[10];
    int y_min = (int)std::floor(base - h) - 1;
    int y_max = std::min(0, (int)std::ceil(base));
    int ny = y_max - y_min + 3;
    if (ny <= 0 || ny > 512) return;

    double rc[512], rr[512];
    uint8_t rok[512];
    double inv_h = 1.0 / h;
    double half_w = sw * 0.5;
    for (int idx_y = 0; idx_y < ny; ++idx_y) {
        double py5 = (double)(y_min - 1 + idx_y) + 0.5;
        double u = (base - py5) * inv_h;
        if (u >= 0.0 && u <= 1.0 && py5 <= 0.0) {
            rok[idx_y] = 1;
            rc[idx_y] = sx + lean * u + hook * std::pow(u, 2.4);
            rr[idx_y] = half_w * std::pow(1.0 - u, 0.9) + 0.25;
        } else {
            rok[idx_y] = 0;
            rc[idx_y] = 0.0;
            rr[idx_y] = 0.0;
        }
    }
    int X0 = (int)std::floor(sx - sw - 6.0);
    int X1 = (int)std::ceil(sx + sw * 0.5 + std::abs(lean) + std::abs(hook) + 2.0);
    int32_t c0_col = Cp[0];
    for (int py = y_min; py <= y_max; ++py) {
        int iy = py - (y_min - 1);
        bool ok_cur = rok[iy] != 0, ok_up = rok[iy - 1] != 0, ok_dn = rok[iy + 1] != 0;
        if (!ok_cur && !ok_up && !ok_dn) continue;
        double c_cur = rc[iy], r_cur = rr[iy];
        double c_up = rc[iy - 1], r_up = rr[iy - 1];
        double c_dn = rc[iy + 1], r_dn = rr[iy + 1];
        int row_x0 = X1 + 1, row_x1 = X0 - 1;
        if (ok_cur) {
            row_x0 = std::min(row_x0, (int)std::floor(c_cur - r_cur - 2.0));
            row_x1 = std::max(row_x1, (int)std::ceil(c_cur + r_cur + 2.0));
        }
        if (ok_up) {
            row_x0 = std::min(row_x0, (int)std::floor(c_up - r_up - 1.0));
            row_x1 = std::max(row_x1, (int)std::ceil(c_up + r_up + 1.0));
        }
        if (ok_dn) {
            row_x0 = std::min(row_x0, (int)std::floor(c_dn - r_dn - 1.0));
            row_x1 = std::max(row_x1, (int)std::ceil(c_dn + r_dn + 1.0));
        }
        row_x0 = std::max(X0, row_x0);
        row_x1 = std::min(X1, row_x1);
        double u = (base - ((double)py + 0.5)) * inv_h;
        int64_t row_band = (int64_t)std::floor(((double)py + 0.5 - base) / 3.0);
        double inv_2r = ok_cur ? (0.5 / r_cur) : 0.0;
        double c_minus_r = c_cur - r_cur;
        for (int px = row_x0; px <= row_x1; ++px) {
            double px5 = (double)px + 0.5;
            bool is_in = ok_cur && std::abs(px5 - c_cur) <= r_cur;
            if (!is_in) {
                if (py <= 0 && ((ok_cur && (std::abs(px5 - 1.0 - c_cur) <= r_cur || std::abs(px5 + 1.0 - c_cur) <= r_cur))
                    || (ok_dn && std::abs(px5 - c_dn) <= r_dn)
                    || (ok_up && std::abs(px5 - c_up) <= r_up))) {
                    put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)px, (double)py, c0_col, alpha);
                }
                continue;
            }
            if (white) {
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)px, (double)py, KWN_WHITE, 1.0);
                continue;
            }
            double q = (px5 - c_minus_r) * inv_2r;
            int ci;
            if (q < 0.0) ci = 4;
            else if (q < 0.16) ci = 6;
            else if (q < 0.36) ci = 5;
            else if (q < 0.46) ci = 7;
            else if (q < 0.7) ci = 4;
            else if (q < 0.86) ci = 3;
            else ci = 2;
            if (u > 0.86) ci = q < 0.6 ? 7 : 5;
            if (ci < 7 && ci > 2 && h3((int64_t)px, row_band, s_seed) < 0.12) --ci;
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)px, (double)py, Cp[ci], 1.0);
        }
    }
}

// =========================================================================
// 13. water_waterfall_sheet_waves(wl_a, wr_a, fan_a, pi, pf)
// pi: [y_start, ny, S]
// pf: [ph, H]
// =========================================================================
static void fn_water_waterfall_sheet_waves(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    double *wl = arg_pf64(args[0]);
    double *wr = arg_pf64(args[1]);
    double *fan = arg_pf64(args[2]);
    const int32_t *pi = arg_pi32_const(args[3]);
    const double *pf = arg_pf64_const(args[4]);
    int y_start = pi[0], ny = pi[1];
    int64_t S = (int64_t)pi[2];
    double ph = pf[0], H = pf[1];
    for (int yi = 0; yi < ny; ++yi) {
        double y = (double)(y_start + yi);
        double d = y + 0.5 + H;
        double v = d / H;
        double s = std::sqrt(d + 3.0);
        double split = kwn_smooth(0.56, 0.95, v);
        double m = 0.4 + 1.8 * v;
        double sy12 = s * 1.4 - ph * 12.0;
        wl[yi] = kwn_tile_noise(2.0, sy12, 0, 12, S + 2) * m;
        wr[yi] = kwn_tile_noise(11.0, sy12, 0, 12, S + 2) * m;
        fan[yi] = split > 0.0 ? kwn_tile_noise(3.0, s * 0.8 - ph * 4.0, 0, 4, S + 61) * 1.6 : 0.0;
    }
}

// =========================================================================
// 14. water_waterfall_outcrop(C, id, lit, gW, ST_pal, PAL_pal, lumps_f64, pi, pf)
// pi: [pw, ph, pox, poy, w, hgt, w0, nxw, S]
// pf: [ptx, pty, pfx, fd, ph_v, H, W, x0, y0]
// =========================================================================
static inline int kwn_at_id(const int32_t *id, int w, int hgt, int i, int j) {
    return (i < 0 || j < 0 || i >= w || j >= hgt) ? -1 : id[j * w + i];
}

static void fn_water_waterfall_outcrop(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 9) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *id = arg_pi32_const(args[1]);
    const double *lit = arg_pf64_const(args[2]);
    const double *gW = arg_pf64_const(args[3]);
    const int32_t *ST = arg_pi32_const(args[4]);
    const int32_t *PAL = arg_pi32_const(args[5]);
    const double *lumps = arg_pf64_const(args[6]);
    const int32_t *pi = arg_pi32_const(args[7]);
    const double *pf = arg_pf64_const(args[8]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int w = pi[4], hgt = pi[5], w0 = pi[6], nxw = pi[7];
    int64_t S = (int64_t)pi[8];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double phv = pf[4], H = pf[5], W = pf[6], x0 = pf[7], y0 = pf[8];

    // Shadow ellipse p.each(-W - 26, -H, W + 18, -H + 20)
    {
        double ax = ptx + (-W - 26.0) * pfx;
        double bx = ptx + (W + 18.0) * pfx;
        int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
        int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
        int sy0 = std::max((int)std::floor(pty - H), poy);
        int sy1 = std::min((int)std::ceil(pty - H + 20.0), poy + ph - 1);
        uint32_t c0 = (uint32_t)ST[0];
        double c0r = (double)((c0 >> 16) & 255u), c0g = (double)((c0 >> 8) & 255u), c0b = (double)(c0 & 255u);
        double inv_rx = 1.0 / (W + 22.0);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double ly = (double)sy + 0.5 - pty;
            double dy = (ly + H) * 0.05;
            double dy2 = dy * dy;
            int row = (sy - poy) * pw - pox;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double lx = ((double)sx + 0.5 - ptx) * pfx;
                double dx = (lx + 4.0) * inv_rx;
                double k = 1.0 - std::sqrt(dx * dx + dy2);
                if (k > 0.0) {
                    double al = 0.4 * std::min(1.0, k * 3.0) * fd;
                    if (al > 0.004) {
                        int32_t emp = (int32_t)((((uint32_t)(int)(al * 255.0) & 255u) << 24) | (c0 & 0xFFFFFFu));
                        blend_px_inline(Cbuf, row + sx, c0, c0r, c0g, c0b, al, 1.0 - al, emp);
                    }
                }
            }
        }
    }

    // Main rock pixel loop
    for (int j = 0; j < hgt; ++j) {
        double y = y0 + (double)j;
        double yw = y * 0.6 - phv * 8.0;
        double iyw = std::floor(yw);
        double fyw = yw - iyw;
        double uyw = fyw * fyw * (3.0 - 2.0 * fyw);
        int ow0 = (int)kwn_posmod(iyw, 8.0) * nxw;
        int ow1 = (int)kwn_posmod(iyw + 1.0, 8.0) * nxw;
        for (int i = 0; i < w; ++i) {
            int k = id[j * w + i];
            double x = x0 + (double)i;
            if ((k == 2 || k == 5 || k < 0) && y >= -H - 5.0 && y < -H + 1.0 && std::abs(x + 0.5) < W + 1.5)
                continue;
            if (k < 0) {
                if (kwn_at_id(id, w, hgt, i - 1, j) >= 0 || kwn_at_id(id, w, hgt, i + 1, j) >= 0
                    || kwn_at_id(id, w, hgt, i, j - 1) >= 0 || kwn_at_id(id, w, hgt, i, j + 1) >= 0) {
                    put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, ST[0], 1.0);
                }
                continue;
            }
            int r = kwn_at_id(id, w, hgt, i + 1, j);
            int b = kwn_at_id(id, w, hgt, i, j + 1);
            if ((r >= 0 && r != k && r < k) || (b >= 0 && b != k)) {
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, ST[1], 1.0);
                continue;
            }
            double l = lit[j * w + i];
            bool wet = std::abs(x + 0.5) < W + 6.0 && y > -H - 9.0;
            int32_t col = l > 0.9 ? ST[5] : (l > 0.64 ? ST[4] : (l > 0.3 ? ST[3] : (l > -0.05 ? ST[2] : ST[1])));
            if (k == 5) col = l > 0.7 ? ST[3] : (l > 0.2 ? ST[2] : ST[1]);
            if (kwn_at_id(id, w, hgt, i, j - 1) < 0 && l > 0.25) col = ST[5];
            if (wet) {
                col = l > 0.9 ? ST[4] : (l > 0.64 ? ST[3] : (l > 0.3 ? ST[2] : ST[1]));
                if (l > 0.3) {
                    double xw = x * 0.9;
                    double ixw = std::floor(xw);
                    double fxw = xw - ixw;
                    double uxw = fxw * fxw * (3.0 - 2.0 * fxw);
                    int cw = (int)ixw - w0;
                    double a0 = gW[ow0 + cw], a1 = gW[ow0 + cw + 1];
                    double b0 = gW[ow1 + cw], b1 = gW[ow1 + cw + 1];
                    double e0 = a0 + (a1 - a0) * uxw;
                    double e1 = b0 + (b1 - b0) * uxw;
                    double vw = (e0 + (e1 - e0) * uyw) * 2.0 - 1.0;
                    if (vw > 0.42) col = l > 0.6 ? PAL[6] : PAL[4];
                }
            }
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, col, 1.0);
        }
    }

    // Cracks
    for (int q = 0; q < 3; ++q) {
        const double *lp = &lumps[(q % 2) * 4];
        double cx = std::floor(lp[0] + (q == 2 ? -0.5 : 0.15) * lp[2]);
        double cy = std::floor(lp[1] + lp[3] * (q == 2 ? 0.1 : -0.25));
        int ln = 3 + (int)std::floor(h2(q, S + 74) * 4.0);
        double dx = h2(q, S + 75) < 0.5 ? 1.0 : -1.0;
        for (int n = 0; n <= ln; ++n) {
            double x = cx + jround((double)n * 0.6) * dx;
            double y = cy + (double)n;
            int ii = (int)(x - x0), jj = (int)(y - y0);
            int cur = kwn_at_id(id, w, hgt, ii, jj);
            if (cur < 0 || cur > 1 || kwn_at_id(id, w, hgt, ii, jj + 1) < 0) break;
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, n == ln ? ST[1] : ST[0], 1.0);
            if (n == 0) put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x - dx, y - 1.0, ST[4], 1.0);
        }
    }
    // Side drips
    double sxs[2] = {-W - 3.0, W + 3.0};
    for (int si = 0; si < 2; ++si) {
        double sx = sxs[si];
        int ii = (int)(std::floor(sx) - x0);
        for (int y = (int)(-H) - 2; y < (int)(-H) + 7; ++y) {
            double g = kwn_posmod((double)y * 0.35 - phv * 6.0, 1.0);
            int jj = (int)((double)y - y0);
            if (kwn_at_id(id, w, hgt, ii, jj) >= 0) {
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, sx, (double)y, g < 0.3 ? PAL[6] : PAL[3], 1.0);
            }
        }
    }
}

// =========================================================================
// 15. water_waterfall_river(C, gB, gN, PAL, pi, pf)
// pi: [pw, ph, pox, poy, e0, nxe, f0, nxf]
// pf: [ptx, pty, pfx, fd, ph_v, H, W]
// =========================================================================
static void fn_water_waterfall_river(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 6) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const double *gB = arg_pf64_const(args[1]);
    const double *gN = arg_pf64_const(args[2]);
    const int32_t *PAL = arg_pi32_const(args[3]);
    const int32_t *pi = arg_pi32_const(args[4]);
    const double *pf = arg_pf64_const(args[5]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int e0 = pi[4], f0 = pi[6], nxf = pi[7];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double phv = pf[4], H = pf[5], W = pf[6];
    double top = -H - 6.0;
    double ax = ptx + (-W - 3.0) * pfx, bx = ptx + (W + 3.0) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + top), poy);
    int sy1 = std::min((int)std::ceil(pty - H), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) return;
    for (int sy = sy0; sy <= sy1; ++sy) {
        double y = (double)sy + 0.5 - pty;
        double yn = (y - top) * 0.7 - phv * 8.0;
        double iyn = std::floor(yn);
        double fyn = yn - iyn;
        double uyn = fyn * fyn * (3.0 - 2.0 * fyn);
        int on0 = (int)kwn_posmod(iyn, 8.0) * nxf;
        int on1 = (int)kwn_posmod(iyn + 1.0, 8.0) * nxf;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double x = ((double)sx + 0.5 - ptx) * pfx;
            double xb = x * 0.3;
            double ixb = std::floor(xb);
            double fxb = xb - ixb;
            double uxb = fxb * fxb * (3.0 - 2.0 * fxb);
            int cb = (int)ixb - e0;
            double back = top + 1.5 + ((gB[cb] + (gB[cb + 1] - gB[cb]) * uxb) * 2.0 - 1.0) * 1.5;
            double v = (y - back) / (-H - back);
            double hw = W + 2.0 - (1.0 - v) * 3.0;
            if (y < back || std::abs(x) > hw) continue;
            double xn = x * 0.32;
            double ixn = std::floor(xn);
            double fxn = xn - ixn;
            double uxn = fxn * fxn * (3.0 - 2.0 * fxn);
            int cn = (int)ixn - f0;
            double t0 = gN[on0 + cn] + (gN[on0 + cn + 1] - gN[on0 + cn]) * uxn;
            double t1 = gN[on1 + cn] + (gN[on1 + cn + 1] - gN[on1 + cn]) * uxn;
            double n = (t0 + (t1 - t0) * uyn) * 2.0 - 1.0;
            int32_t col = n > 0.66 ? PAL[6] : (n > 0.4 ? PAL[5] : (v < 0.5 ? PAL[3] : PAL[4]));
            kwn_put_screen(Cbuf, pw, ph, pox, poy, sx, sy, col, fd);
        }
    }
}

// =========================================================================
// 16. water_waterfall_pool(C, L, lx0, lx1, gP, PAL, pi, pf) -> span
// pi: [pw, ph, pox, poy, p0, nxp]
// pf: [ptx, pty, pfx, fd, lk, ph_v, W, RX, RY, cy]
// =========================================================================
static void fn_water_waterfall_pool(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 8) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *gP = arg_pf64_const(args[4]);
    const int32_t *PAL = arg_pi32_const(args[5]);
    const int32_t *pi = arg_pi32_const(args[6]);
    const double *pf = arg_pf64_const(args[7]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], p0 = pi[4], nxp = pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double phv = pf[5], W = pf[6], RX = pf[7], RY = pf[8], cy = pf[9];
    double T = phv * KWN_TAU;
    int iRX = (int)RX;
    int nx_cols = iRX * 2;
    double col1[256], col2[256];
    for (int X = -iRX; X < iRX; ++X) {
        double x = (double)X + 0.5;
        col1[X + iRX] = std::sin(x * 0.11 - T * 2.0);
        col2[X + iRX] = std::sin(T + x * 0.05) * 1.4 + x * 0.13;
    }
    int ly_min = ph, ly_max = -1;
    int Y0 = (int)std::floor(cy - RY), Y1 = (int)std::ceil(cy + RY);
    for (int Y = Y0; Y < Y1; ++Y) {
        double y = (double)Y + 0.5;
        double dy = (y - cy) / RY;
        double dy2 = dy * dy;
        double syv = std::sin(y * 0.5 + T);
        for (int X = -iRX; X < iRX; ++X) {
            double x = (double)X + 0.5;
            double dx = x / RX;
            double d = dx * dx + dy2;
            if (d > 1.0) continue;
            sp_blend_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, d < 0.12 ? PAL[2] : PAL[1], 0.62 * std::min(1.0, (1.0 - d) * 4.0));
            int ci = X + iRX;
            double u = x * 0.2 + 1.8 * syv;
            double wv = y * 0.55 + 1.8 * col1[ci];
            double f = (std::max(0.0, 1.0 - std::abs(std::sin(u) + std::sin(wv)) * 2.6)
                      + 0.6 * std::max(0.0, 1.0 - std::abs(std::sin(col2[ci] + y * 0.3)) * 3.0)) * (1.0 - d);
            if (f > 0.5) {
                kwn_light_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, PAL[5], 0.18 * f, ly_min, ly_max);
            }
        }
    }
    for (int i = 0; i < 7; ++i) {
        double a = KWN_PI * (1.12 + 0.76 * (((double)i + 0.5) / 7.0));
        double x = std::cos(a) * RX * 0.96;
        double y = cy + std::sin(a) * RY * 0.96;
        double g = std::sin(phv * KWN_TAU * 2.0 + (double)i * 2.4);
        if (g > 0.2) put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, g > 0.8 ? PAL[6] : PAL[4], 1.0);
    }
    // Plume p.shade(-W - 3, 3, W + 3, 10)
    {
        double ax = ptx + (-W - 3.0) * pfx, bx = ptx + (W + 3.0) * pfx;
        int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
        int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
        int sy0 = std::max((int)std::floor(pty + 3.0), poy);
        int sy1 = std::min((int)std::ceil(pty + 10.0), poy + ph - 1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double y = (double)sy + 0.5 - pty;
            double yp = (y - 3.0) * 0.35 + phv * 6.0;
            double iyp = std::floor(yp);
            double fyp = yp - iyp;
            double uyp = fyp * fyp * (3.0 - 2.0 * fyp);
            int op0 = (int)kwn_posmod(iyp, 6.0) * nxp;
            int op1 = (int)kwn_posmod(iyp + 1.0, 6.0) * nxp;
            double k = 1.0 - (y - 3.0) / 7.0;
            double xlim = W + 2.0 - (y - 3.0) * 0.4;
            double nlim = 0.25 + (1.0 - k) * 0.4;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                if (std::abs(x) > xlim) continue;
                double xp = x * 0.9;
                double ixp = std::floor(xp);
                double fxp = xp - ixp;
                double uxp = fxp * fxp * (3.0 - 2.0 * fxp);
                int cp = (int)ixp - p0;
                double t0 = gP[op0 + cp] + (gP[op0 + cp + 1] - gP[op0 + cp]) * uxp;
                double t1 = gP[op1 + cp] + (gP[op1 + cp + 1] - gP[op1 + cp]) * uxp;
                double n = (t0 + (t1 - t0) * uyp) * 2.0 - 1.0;
                if (n < nlim) continue;
                kwn_put_screen(Cbuf, pw, ph, pox, poy, sx, sy, (n > 0.6 && k > 0.6) ? PAL[6] : PAL[5], fd);
            }
        }
    }
    (void)nx_cols;
    ret_int(r_ret, kwn_pack_span(ly_min, ly_max));
}

// =========================================================================
// 17. water_waterfall_foam(C, gL, gM, gN, gB, PAL, pi, pf)
// pi: [pw, ph, pox, poy, l0, nxl, m0, nxm, a0, nxn, z0, nxb]
// pf: [ptx, pty, pfx, fd, ph_v, R]
// =========================================================================
static void fn_water_waterfall_foam(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 8) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const double *gL = arg_pf64_const(args[1]);
    const double *gM = arg_pf64_const(args[2]);
    const double *gN = arg_pf64_const(args[3]);
    const double *gB = arg_pf64_const(args[4]);
    const int32_t *PAL = arg_pi32_const(args[5]);
    const int32_t *pi = arg_pi32_const(args[6]);
    const double *pf = arg_pf64_const(args[7]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int l0 = pi[4], nxl = pi[5], m0 = pi[6], nxm = pi[7], a0 = pi[8], nxn = pi[9], z0 = pi[10], nxb = pi[11];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], phv = pf[4], R = pf[5];

    double yl = phv * 6.0, iyl = std::floor(yl), fyl = yl - iyl, uyl = fyl * fyl * (3.0 - 2.0 * fyl);
    int ol = (int)kwn_posmod(iyl, 6.0) * nxl, ol1 = (int)kwn_posmod(iyl + 1.0, 6.0) * nxl;
    double ym = phv * 12.0, iym = std::floor(ym), fym = ym - iym, uym = fym * fym * (3.0 - 2.0 * fym);
    int om = (int)kwn_posmod(iym, 12.0) * nxm, om1 = (int)kwn_posmod(iym + 1.0, 12.0) * nxm;

    double ax = ptx + (-R) * pfx, bx = ptx + R * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty - 13.0), poy);
    int sy1 = std::min((int)std::ceil(pty + 3.0), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) return;

    for (int sy = sy0; sy <= sy1; ++sy) {
        double y = (double)sy + 0.5 - pty;
        double rlim = R - std::max(0.0, -y - 1.0) * 0.6;
        double ybb = y * 0.42 - phv * 8.0;
        double iybb = std::floor(ybb), fybb = ybb - iybb, uybb = fybb * fybb * (3.0 - 2.0 * fybb);
        int ob0 = (int)kwn_posmod(iybb, 8.0) * nxb, ob1 = (int)kwn_posmod(iybb + 1.0, 8.0) * nxb;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double x = ((double)sx + 0.5 - ptx) * pfx;
            double axv = std::abs(x);
            if (axv > rlim) continue;
            double xl = x * 0.22, ixl = std::floor(xl), fxl = xl - ixl, uxl = fxl * fxl * (3.0 - 2.0 * fxl);
            int cl = (int)ixl - l0;
            double nl = ((gL[ol + cl] + (gL[ol + cl + 1] - gL[ol + cl]) * uxl) * (1.0 - uyl)
                       + (gL[ol1 + cl] + (gL[ol1 + cl + 1] - gL[ol1 + cl]) * uxl) * uyl) * 2.0 - 1.0;
            double xm = x * 0.55 + 9.0, ixm = std::floor(xm), fxm = xm - ixm, uxm = fxm * fxm * (3.0 - 2.0 * fxm);
            int cm = (int)ixm - m0;
            double nm = ((gM[om + cm] + (gM[om + cm + 1] - gM[om + cm]) * uxm) * (1.0 - uym)
                       + (gM[om1 + cm] + (gM[om1 + cm + 1] - gM[om1 + cm]) * uxm) * uym) * 2.0 - 1.0;
            double ar = axv / R;
            double top = -8.0 + nl * 3.0 + nm * 1.5 + ar * ar * 7.0;
            if (y < top) continue;

            double xnn = x * 0.5, ixnn = std::floor(xnn), fxnn = xnn - ixnn, uxnn = fxnn * fxnn * (3.0 - 2.0 * fxnn);
            double ynn = (y - top) * 0.5 - phv * 10.0, iynn = std::floor(ynn), fynn = ynn - iynn, uynn = fynn * fynn * (3.0 - 2.0 * fynn);
            int on0 = (int)kwn_posmod(iynn, 10.0) * nxn, on1 = (int)kwn_posmod(iynn + 1.0, 10.0) * nxn;
            int cnn = (int)ixnn - a0;
            double tn0 = gN[on0 + cnn] + (gN[on0 + cnn + 1] - gN[on0 + cnn]) * uxnn;
            double tn1 = gN[on1 + cnn] + (gN[on1 + cnn + 1] - gN[on1 + cnn]) * uxnn;
            double n = (tn0 + (tn1 - tn0) * uynn) * 2.0 - 1.0;

            double xbb = x * 0.42 + 3.0, ixbb = std::floor(xbb), fxbb = xbb - ixbb, uxbb = fxbb * fxbb * (3.0 - 2.0 * fxbb);
            int cbb = (int)ixbb - z0;
            double tb0 = gB[ob0 + cbb] + (gB[ob0 + cbb + 1] - gB[ob0 + cbb]) * uxbb;
            double tb1 = gB[ob1 + cbb] + (gB[ob1 + cbb + 1] - gB[ob1 + cbb]) * uxbb;
            double boil = (tb0 + (tb1 - tb0) * uybb) * 2.0 - 1.0;

            double u = y - top;
            int32_t col;
            if (y > 1.0) col = n > 0.0 ? PAL[5] : PAL[4];
            else if (u < 1.2) col = KWN_WHITE;
            else if (boil < -0.3) col = u > 4.0 ? PAL[4] : PAL[5];
            else if (boil < -0.05) col = PAL[6];
            else col = n > -0.2 ? KWN_WHITE : PAL[6];
            kwn_put_screen(Cbuf, pw, ph, pox, poy, sx, sy, col, fd);
        }
    }
}

// =========================================================================
// 18. water_ripples_surface(C, PAL, rs_f64, pi, pf)
// rs_f64: [R, k, w] * nr
// pi: [pw, ph, pox, poy, nr]
// pf: [ptx, pty, pfx, fd, PATCH, SY]
// =========================================================================
static void fn_water_ripples_surface(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *PAL = arg_pi32_const(args[1]);
    const double *rs = arg_pf64_const(args[2]);
    const int32_t *pi = arg_pi32_const(args[3]);
    const double *pf = arg_pf64_const(args[4]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], nr = pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], PATCH = pf[4], SY = pf[5];
    int iP = (int)PATCH;
    int Y0 = (int)std::floor(-PATCH * SY), Y1 = (int)std::ceil(PATCH * SY);
    double inv_SY = 1.0 / SY, inv_P = 1.0 / PATCH;
    for (int Y = Y0; Y < Y1; ++Y) {
        double y = (double)Y + 0.5;
        double z = y * inv_SY;
        double z2 = z * z;
        for (int X = -iP; X < iP; ++X) {
            double x = (double)X + 0.5;
            double r = std::sqrt(x * x + z2);
            double e = r * inv_P;
            if (e > 1.0) continue;
            double edge = 1.0 - kwn_smooth(0.6, 1.0, e);
            sp_blend_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, PAL[1], 0.55 * edge);
            double slope = 0.0;
            for (int qi = 0; qi < nr; ++qi) {
                double R = rs[qi * 3 + 0], k = rs[qi * 3 + 1], w = rs[qi * 3 + 2];
                double d = r - R;
                double lim = 2.2 * w;
                if (d > lim || d < -lim) continue;
                double dw = d / w;
                slope += k * std::exp(-(dw * dw)) * (-std::sin(d * 1.15)) * 1.15;
            }
            if (slope == 0.0) continue;
            double face = slope * (-(x * -0.55 + z * -0.84) / std::max(1.0, r));
            if (face > 0.18) {
                sp_blend_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, face > 0.6 ? PAL[5] : PAL[4], std::min(0.9, (face - 0.18) * 2.2) * edge);
            } else if (face < -0.25) {
                sp_blend_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, PAL[0], std::min(0.8, (-face - 0.25) * 2.0) * edge);
            }
        }
    }
}

// =========================================================================
// 19. water_wave_crash_body(C, C_pal, pi, pf)
// mode 0 = body, mode 1 = sea, mode 2 = crashed foam lace
// pi: [pw, ph, pox, poy, mode, S]
// pf: [ptx, pty, pfx, fd, t, fade, xc, A, fw, EDGE, k_lace]
// =========================================================================
static void fn_water_wave_crash_body(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *Cp = arg_pi32_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], mode = pi[4];
    int64_t S = (int64_t)pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double t = pf[4], fade = pf[5], xc = pf[6], A = pf[7], fw = pf[8], EDGE = pf[9], k_lace = pf[10];
    int iE = (int)EDGE;
    if (mode == 0) {
        double inv_fw = 1.0 / fw;
        double inv_30 = 1.0 / 30.0;
        for (int X = -iE; X < iE; ++X) {
            double x = (double)X + 0.5;
            double dx = x - xc;
            double qh = dx < 0.0 ? (dx * inv_30) : (dx * inv_fw);
            double h = A * std::exp(-(qh * qh));
            double edge = 1.0 - kwn_smooth(EDGE - 24.0, EDGE, std::abs(x));
            if (h < 0.6 || edge <= 0.0) continue;
            bool face = x > xc;
            double qn = dx / 9.0;
            double near = std::exp(-(qn * qn));
            double a = fade * edge * 1.4;
            double sm = kwn_smooth(xc - 5.0, xc + 5.0, x);
            double inv_h = 1.0 / h;
            int Y0 = (int)std::floor(-h);
            for (int Y = Y0; Y < 0; ++Y) {
                double y = (double)Y + 0.5;
                double depth = y + h;
                double u = depth * inv_h;
                int32_t col;
                if (depth < 1.0) {
                    col = (near > 0.5 && A > 14.0 && noise1(x * 0.6 + t * 9.0, S) > -0.35) ? KWN_WHITE : (face ? Cp[5] : Cp[6]);
                } else if (depth < 2.4 && near > 0.35 && A > 14.0) {
                    col = noise2(x * 0.5, y * 0.5 + t * 6.0, S + 1) > -0.1 ? KWN_WHITE : Cp[6];
                } else {
                    double win = near * (1.0 - u) * 1.6;
                    double up = noise2((x * 0.9 - y * 0.35) * 0.8, y * 0.12 + t * 5.0, S + 2);
                    double wind = noise2(x * 0.18 - t * 2.0, y * 0.9, S + 3);
                    int fi = (up > 0.55 && u < 0.85) ? 6 : (win > 0.8 ? 5 : ((win > 0.45 || up > 0.3) ? 4 : ((win > 0.2 || up > 0.05) ? 3 : (u < 0.6 ? 2 : 1))));
                    int bi = u < 0.14 ? 4 : (wind > 0.55 ? 4 : ((wind > 0.25 || u < 0.32) ? 3 : (u < 0.7 ? 2 : 1)));
                    col = Cp[(int)jround((double)bi + (double)(fi - bi) * sm)];
                }
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)X, (double)Y, col, a);
            }
        }
    } else if (mode == 1) {
        for (int X = -iE; X < iE; ++X) {
            double x = (double)X + 0.5;
            double edge = 1.0 - kwn_smooth(EDGE - 30.0, EDGE, std::abs(x));
            double a = fade * edge;
            if (a <= 0.02) continue;
            double g = noise1(x * 0.3 - t * 3.0, S + 4);
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)X, 0.0, g > 0.55 ? Cp[6] : Cp[4], a * 1.2);
            sp_blend_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, 1.5, Cp[2], 0.6 * a);
            sp_blend_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, 2.5, Cp[1], 0.45 * a);
        }
    } else {
        int x1 = (int)(xc + 10.0);
        for (int X = -20; X < x1; ++X) {
            double x = (double)X + 0.5;
            double n = 1.0 - std::abs(noise2(x * 0.35, t * 0.8, S + 7)) * 4.0;
            if (n > 1.15 - k_lace * 1.1) put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)X, 0.0, n > 1.4 - k_lace ? KWN_WHITE : Cp[6], 1.0);
            if (n > 1.4 - k_lace * 0.9) put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)X, 1.0, Cp[5], 1.0);
        }
    }
}

// =========================================================================
// 20. water_wave_crash_curl(C, L, lx0, lx1, C_pal, pi, pf) -> span
// pi: [pw, ph, pox, poy]
// pf: [ptx, pty, pfx, fd, lk, k, xc, A]
// =========================================================================
static inline void kwn_wave_lip(double s, double k, double xc, double A, double &ox, double &oy, double &ow) {
    ox = xc + 1.0 + s * 30.0 * std::pow(k, 0.8);
    oy = -A - 4.0 * s * (1.0 - s) * (1.0 + 4.0 * k) + s * s * A * (k * k) * 0.98;
    ow = (11.0 - 8.5 * s) * (0.5 + 0.5 * k);
}

static void fn_water_wave_crash_curl(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *Cp = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double k = pf[5], xc = pf[6], A = pf[7];

    // Small fixed grid covering lip bbox in local integer coords
    int bx0 = (int)std::floor(xc - 20.0), bx1 = (int)std::ceil(xc + 55.0);
    int by0 = (int)std::floor(-A - 30.0), by1 = (int)std::ceil(20.0);
    int gw = bx1 - bx0 + 1, gh = by1 - by0 + 1;
    std::vector<double> best_q((size_t)(gw * gh), 2.0);
    std::vector<int32_t> best_c((size_t)(gw * gh), 0);
    std::vector<int> touched;
    touched.reserve(1024);

    for (double s = 0.0; s <= 1.0; s += 0.012) {
        double x1, y1, w1, x2, y2, w2;
        kwn_wave_lip(s, k, xc, A, x1, y1, w1);
        kwn_wave_lip(std::min(1.0, s + 0.012), k, xc, A, x2, y2, w2);
        double tx = x2 - x1, ty = y2 - y1;
        double l = std::sqrt(tx * tx + ty * ty);
        if (l == 0.0) l = 1.0;
        double nx = ty / l, ny = -tx / l;
        double step_q = 0.5 / std::max(1.0, w1);
        for (double q = 0.0; q <= 1.0; q += step_q) {
            double px = x1 + nx * (q - 0.5) * w1;
            double py = y1 + ny * (q - 0.5) * w1;
            int ix = (int)std::floor(px) - bx0;
            int iy = (int)std::floor(py) - by0;
            if (ix < 0 || iy < 0 || ix >= gw || iy >= gh) continue;
            int idx = iy * gw + ix;
            if (q < best_q[idx]) {
                if (best_q[idx] > 1.5) touched.push_back(idx);
                best_q[idx] = q;
                best_c[idx] = q < 0.18 ? KWN_WHITE : (q < 0.36 ? (s > 0.8 ? KWN_WHITE : Cp[6]) : (q < 0.56 ? Cp[5] : (q < 0.76 ? Cp[4] : Cp[3])));
            }
        }
    }
    for (int idx : touched) {
        int ix = idx % gw + bx0;
        int iy = idx / gw + by0;
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)ix, (double)iy, best_c[idx], 1.0);
    }
    int ly_min = ph, ly_max = -1;
    for (double s2 = 0.0; s2 <= 1.0; s2 += 0.125) {
        double lx, ly, lw;
        kwn_wave_lip(s2, k, xc, A, lx, ly, lw);
        sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, lx, ly, 6.0 + lw, Cp[5], 0.24 * k, ly_min, ly_max);
    }
    double tx, ty, tw;
    kwn_wave_lip(1.0, k, xc, A, tx, ty, tw);
    double g = std::sin(KWN_PI * kwn_clamp((k - 0.55) / 0.45));
    if (g > 0.05) {
        kwn_sparkle_unrot(Cbuf, Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, tx, ty, 6.0 * g, Cp[6], Cp[5], 0.5 * g, ly_min, ly_max);
    }
    double bx, by, bw;
    kwn_wave_lip(0.6, k, xc, A, bx, by, bw);
    sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, bx - 3.0, by + 8.0, 16.0, Cp[4], 0.25 * k, ly_min, ly_max);
    ret_int(r_ret, kwn_pack_span(ly_min, ly_max));
}

// =========================================================================
// 21. water_water_orb_body(C, PAL, pi, pf)
// pi: [pw, ph, pox, poy]
// pf: [ptx, pty, pfx, fd, cx, cy, R, ph_v, D, DRIP, LET]
// =========================================================================
static void fn_water_water_orb_body(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *PAL = arg_pi32_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double cx = pf[4], cy = pf[5], R = pf[6], phv = pf[7], D = pf[8], DRIP = pf[9], LET = pf[10];
    double T = phv * KWN_TAU;
    double cycle = std::fmod(phv * D, DRIP) / DRIP;
    double sag_k = (cycle < LET) ? (2.2 * kwn_smooth(0.1, LET, cycle)) : 0.0;
    double inv_sqrt2 = 1.0 / std::sqrt(2.0);

    double ax = ptx + (cx - R - 4.0) * pfx, bx = ptx + (cx + R + 4.0) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + cy - R - 4.0), poy);
    int sy1 = std::min((int)std::ceil(pty + cy + R + 6.0), poy + ph - 1);
    for (int sy = sy0; sy <= sy1; ++sy) {
        double y = (double)sy + 0.5 - pty;
        double dy = y - cy;
        double dy2 = dy * dy;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double x = ((double)sx + 0.5 - ptx) * pfx;
            double dx = x - cx;
            double d = std::sqrt(dx * dx + dy2);
            double a = std::atan2(dy, dx);
            double sa = std::max(0.0, std::sin(a));
            double sa2 = sa * sa, sa6 = sa2 * sa2 * sa2;
            double r = R + std::sin(a * 3.0 + T * 2.0) * 0.6 + std::sin(a * 5.0 - T * 3.0) * 0.35 + sa6 * sag_k;
            if (d > r) continue;
            double q = d / r;
            if (q > 0.9) {
                double lit = (-dx - dy) * inv_sqrt2 / std::max(0.5, d);
                int32_t col = lit > 0.35 ? KWN_WHITE : (lit > -0.2 ? PAL[5] : PAL[3]);
                kwn_put_screen(Cbuf, pw, ph, pox, poy, sx, sy, col, fd);
            } else {
                double gather = std::max(0.0, (dx + dy) * inv_sqrt2 / r) * q;
                int32_t col = gather > 0.45 ? PAL[4] : (gather > 0.25 ? PAL[3] : (q > 0.7 ? PAL[2] : PAL[1]));
                double al = gather > 0.25 ? 0.7 : (0.35 + 0.3 * q);
                sp_blend_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, col, al);
            }
        }
    }
    // Internal currents
    for (int k = 0; k < 3; ++k) {
        double rr = R * (0.38 + 0.2 * (double)k);
        double tilt = -0.5 + (double)k * 0.35;
        double cs_t = std::cos(tilt), sn_t = std::sin(tilt) * 0.6;
        double spin = T * ((k & 1) ? -2.0 : 3.0) + (double)k * 2.0;
        for (double s = 0.0; s < 1.0; s += 0.012) {
            double a = spin + s * KWN_TAU;
            double x = std::cos(a) * rr;
            double z = std::sin(a);
            double y = x * sn_t + z * rr * 0.62;
            double dash = std::fmod(s * 3.0 + (double)k * 0.3, 1.0);
            if (dash <= 0.62) {
                int32_t col = z > 0.0 ? (dash < 0.1 ? KWN_WHITE : (dash < 0.4 ? PAL[6] : PAL[5])) : PAL[3];
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, cx + x * cs_t, cy + y, col, 1.0);
            }
        }
    }
}

// =========================================================================
// 22. water_water_jet_stream(C, L, lx0, lx1, PAL, pi, pf) -> span
// pi: [pw, ph, pox, poy, S]
// pf: [ptx, pty, pfx, fd, lk, ph_v, length, SPEED]
// =========================================================================
static void fn_water_water_jet_stream(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *PAL = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int64_t S = (int64_t)pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double phv = pf[5], length = pf[6], SPEED = pf[7];
    int ly_min = ph, ly_max = -1;
    int32_t lvl_cols[4] = {KWN_WHITE, PAL[6], PAL[5], PAL[4]};
    int Xmax = (int)length + 3;
    for (int X = 0; X <= Xmax; ++X) {
        double x = (double)X + 0.5;
        double u = x / length;
        if (u > 1.0) break;
        double yc = u * u * 9.0;
        double rough = kwn_smooth(0.25, 1.0, u);
        double sd = kwn_posmod(x - phv * SPEED * 2.0, 130.0) - 65.0;
        double w0 = 2.6 + 5.4 * std::pow(u, 1.1) + std::exp(-(sd * sd) / 90.0) * 1.4 * (1.0 - u * 0.5);
        double nx1 = x * 0.18 - phv * 30.0;
        double up = w0 + kwn_tile_noise(nx1, 9.0, 30, 0, S + 1) * 2.2 * rough;
        double dn = w0 + kwn_tile_noise(nx1, 3.0, 30, 0, S + 1) * 2.2 * rough;
        double iup = 1.0 / std::max(0.8, up);
        double idn = 1.0 / std::max(0.8, dn);
        double cut_thr = -0.9 + 1.6 * kwn_smooth(0.55, 1.0, u);
        double nx2 = x * 0.12 - phv * 25.0;
        double nx0 = x * 0.06 - phv * 40.0;
        int Y0 = (int)std::floor(yc - up), Y1 = (int)std::ceil(yc + dn);
        for (int Y = Y0; Y <= Y1; ++Y) {
            double y = (double)Y + 0.5;
            double dy = y - yc;
            double q = dy * (y < yc ? iup : idn);
            double aq = std::abs(q);
            if (aq > 1.0) continue;
            if (u > 0.55 && kwn_tile_noise(nx2, dy * 0.25, 25, 0, S + 2) < cut_thr) continue;
            double streak = kwn_tile_noise(nx0, std::floor(dy + 20.0) * 1.7, 40, 0, S);
            int lvl = aq < 0.2 ? 0 : (aq < 0.48 ? 1 : (aq < 0.78 ? 2 : 3));
            if (streak > 0.35 && lvl > 0) --lvl;
            if (q > 0.4 && lvl < 3) ++lvl;
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)X, (double)Y, lvl_cols[lvl], 1.0);
            if (lvl == 0) kwn_light_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, PAL[5], 0.12, ly_min, ly_max);
        }
    }
    ret_int(r_ret, kwn_pack_span(ly_min, ly_max));
}

// =========================================================================
// 23. water_whirlpool_geometry(g_f64, pi, pf)
// pi: [pw, ph, pox, poy]
// pf: [tx, ty, fx, cs, sn, R, SY, K, EYE]
// =========================================================================
static void fn_water_whirlpool_geometry(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 3) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    double *g = arg_pf64(args[0]);
    const int32_t *pi = arg_pi32_const(args[1]);
    const double *pf = arg_pf64_const(args[2]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    double tx = pf[0], ty = pf[1], fx = pf[2], cs = pf[3], sn = pf[4];
    double R = pf[5], SY = pf[6], K = pf[7], EYE = pf[8];
    double ry = R * SY;
    double inv_R = 1.0 / R, inv_ry = 1.0 / ry, inv_1mE = 1.0 / (1.0 - EYE), inv_E = 1.0 / EYE;
    for (int sy = poy; sy < poy + ph; ++sy) {
        double sdy = (double)sy + 0.5 - ty;
        int row = (sy - poy) * pw;
        for (int sx = pox; sx < pox + pw; ++sx) {
            double sdx = (double)sx + 0.5 - tx;
            double x = (sdx * cs + sdy * sn) * fx;
            double y = -sdx * sn + sdy * cs;
            double dx = x * inv_R, dy = y * inv_ry;
            double rho = std::sqrt(dx * dx + dy * dy);
            double *o = &g[(row + (sx - pox)) * 15];
            o[0] = rho;
            if (rho > 1.0) continue;
            double th = std::atan2(dy, dx);
            if (rho < EYE) {
                double far = -dy / rho;
                double wall = (rho * inv_E - 0.35) / 0.65;
                int e = 0;
                if (far > 0.0) {
                    if (wall > 0.8) e = far > 0.6 ? 5 : 4;
                    else if (wall > 0.45) e = 3;
                    else if (wall > 0.15) e = 2;
                } else if (wall > 0.85 && far > -0.5) {
                    e = 2;
                }
                o[14] = (double)e;
                continue;
            }
            double k = (rho - EYE) * inv_1mE;
            o[1] = k;
            o[2] = 1.0 - kwn_smooth(0.62, 1.0, k);
            o[3] = (0.75 - 0.25 * k) * (1.0 - kwn_smooth(0.8, 1.0, k));
            o[4] = th * 9.0;
            if (k < 0.035) continue;
            double s = std::log(std::max(rho, 0.02));
            o[5] = s * 4.0;
            o[6] = s * 22.0;
            o[7] = th + K * s;
            o[8] = th + K * 1.35 * s;
            o[9] = th + K * 0.8 * s;
            o[10] = std::max(0.0, 1.0 - (rho - EYE) * 2.2);
            o[11] = std::sin((KWN_PI * (k - 0.3)) / 0.5);
            o[12] = std::sin(KWN_PI * std::min(1.0, k * 1.25));
            o[13] = std::min(1.0, (k - 0.08) * 4.0);
        }
    }
}

// =========================================================================
// 24. weather_bg_grad(C, pi, pf)
// Shared vertical gradient blend pass for fireflies, falling-leaves, cherry-blossoms
// pi: [pw, ph, pox, poy, y0, y1, bx0, bw, top_col, low_col, quad_mix]
// pf: [ptx, pty, pfx, fd, y_off, y_div, a0, a1]
// =========================================================================
static void fn_weather_bg_grad(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 3) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *pi = arg_pi32_const(args[1]);
    const double *pf = arg_pf64_const(args[2]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int y0 = pi[4], y1 = pi[5], bx0 = pi[6], bw = pi[7];
    uint32_t top_c = (uint32_t)pi[8], low_c = (uint32_t)pi[9];
    bool quad = pi[10] != 0;
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double y_off = pf[4], y_div = pf[5], a0 = pf[6], a1 = pf[7];

    int sx0_i = (int)std::floor(ptx + ((double)bx0 + 0.5) * pfx);
    int step_x = pfx > 0.0 ? 1 : -1;
    int rx_a = sx0_i - pox;
    int rx_b = sx0_i + (bw - 1) * step_x - pox;
    int rx0 = std::max(0, std::min(rx_a, rx_b));
    int rx1 = std::min(pw - 1, std::max(rx_a, rx_b));
    if (rx0 > rx1) return;

    for (int yi = y0; yi <= y1; ++yi) {
        int ry = (int)std::floor(pty + (double)yi + 0.5) - poy;
        if (ry < 0 || ry >= ph) continue;
        double k = ((double)yi + 0.5 + y_off) / y_div;
        double aa = (a0 + a1 * k) * fd;
        if (!(aa > 0.004)) continue;
        uint32_t cu = (uint32_t)color_mix(top_c, low_c, quad ? (k * k) : k);
        int32_t empty_px = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (cu & 0xFFFFFFu));
        double sr = (double)((cu >> 16) & 255u), sg = (double)((cu >> 8) & 255u), sb = (double)(cu & 255u);
        double oma = 1.0 - aa;
        int row = ry * pw;
        for (int rx = rx0; rx <= rx1; ++rx) {
            blend_px_inline(Cbuf, row + rx, cu, sr, sg, sb, aa, oma, empty_px);
        }
    }
}

// =========================================================================
// 25. weather_blizzard_streaks(C, L, lx0, lx1, pi, pf) -> span
// pi: [pw, ph, pox, poy, sd, cnt, m0, m1, c0, c1, c2, c5, near]
// pf: [ptx, pty, pfx, fd, lk, t, D, d0, d1, l0, l1]
// =========================================================================
static void fn_weather_blizzard_streaks(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 6) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *pi = arg_pi32_const(args[4]);
    const double *pf = arg_pf64_const(args[5]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int64_t sd = (int64_t)pi[4];
    int cnt = pi[5], m0 = pi[6], m1 = pi[7];
    int32_t c0 = pi[8], c1 = pi[9], c2 = pi[10], c5 = pi[11];
    bool near = pi[12] != 0;
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], D = pf[6], d0 = pf[7], d1 = pf[8], l0 = pf[9], l1 = pf[10];
    double dm = (double)(m1 - m0 + 1);
    double dspan = d1 - d0, lspan = l1 - l0;
    double t_shift = (2.0 * t) / D;
    double t_over_d = t / D;
    int ly_min = ph, ly_max = -1;

    for (int i = 0; i < cnt; ++i) {
        int m = (int)std::floor(h3(sd, i, 72) * dm) + m0;
        double dur = D / (double)m;
        double raw = t_over_d * (double)m + h3(sd, i, 71);
        int64_t k = (int64_t)std::floor(raw);
        double u = raw - (double)k;
        int64_t j = kwn_imod(k, m);
        double drop = d0 + h4(sd, i, j, 3) * dspan;
        double x = -190.0 + 380.0 * u;
        double y = -178.0 + h4(sd, i, j, 1) * 182.0 + drop * u + 3.0 * std::sin(u * KWN_TAU * (1.0 + h4(sd, i, j, 5)) + h4(sd, i, j, 6) * 6.0);
        if (y > -2.0 + 1.2 * std::sin(x * 0.05 + 2.0) + 0.8 * std::sin(x * 0.15 + 1.0) - 1.0) continue;
        double g = 0.5 + 0.5 * std::sin(KWN_TAU * ((x + 160.0) / 400.0 - t_shift) + 0.8);
        if (!near && h4(sd, i, j, 7) > 0.45 + 0.75 * g) continue;
        double Ln = (l0 + h4(sd, i, j, 2) * lspan) * (0.7 + 0.6 * g);
        double dx = 380.0 / dur, dy = drop / dur;
        double l = std::sqrt(dx * dx + dy * dy);
        double ux = dx / l, uy = dy / l;
        double ax = x - ux * Ln, ay = y - uy * Ln;
        double mx = x - ux * Ln * 0.45, my = y - uy * Ln * 0.45;
        // Exact blizzard.gd direct Bresenham for tail
        int sx0 = (int)std::floor(ptx + (std::floor(ax) + 0.5) * pfx);
        int sy0 = (int)std::floor(pty + std::floor(ay) + 0.5);
        int sx1 = (int)std::floor(ptx + (std::floor(mx) + 0.5) * pfx);
        int sy1 = (int)std::floor(pty + std::floor(my) + 0.5);
        int adx = std::abs(sx1 - sx0), ady = std::abs(sy1 - sy0);
        int stx = sx0 < sx1 ? 1 : -1, sty = sy0 < sy1 ? 1 : -1;
        int berr = adx - ady;
        int steps = std::max(1, std::max(adx, ady));
        double inv_s = 1.0 / (double)steps;
        int cx_i = sx0, cy_i = sy0, step_i = 0;
        for (;;) {
            double al = (0.3 + 0.7 * ((double)step_i * inv_s)) * fd;
            if (!(al < 1.0) || al > BAYER[((cy_i & 3) << 2) | (cx_i & 3)]) {
                int rx = cx_i - pox, ry = cy_i - poy;
                if (rx >= 0 && ry >= 0 && rx < pw && ry < ph) Cbuf[ry * pw + rx] = c0;
            }
            if (cx_i == sx1 && cy_i == sy1) break;
            int e2 = berr * 2;
            if (e2 > -ady) { berr -= ady; cx_i += stx; }
            if (e2 < adx) { berr += adx; cy_i += sty; }
            ++step_i;
        }
        sp_line_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, mx, my, x - ux, y - uy, c1, 1.0);
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, (g > 0.6 && near) ? KWN_WHITE : c2, 1.0);
        if (near) sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 5.0, c5, 0.12 + 0.12 * g, ly_min, ly_max);
    }
    ret_int(r_ret, kwn_pack_span(ly_min, ly_max));
}

// =========================================================================
// 26. weather_blizzard_ground(C, L, lx0, lx1, fd_f, gx, wv, gs, pi, pf) -> span
// pi: [pw, ph, pox, poy, c4, c5, c6, S]
// pf: [ptx, pty, pfx, fd, lk, t, D, shift]
// =========================================================================
static void fn_weather_blizzard_ground(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 10) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *fd_arr = arg_pf64_const(args[4]);
    const double *gx = arg_pf64_const(args[5]);
    const double *wv = arg_pf64_const(args[6]);
    const double *gs_a = arg_pf64_const(args[7]);
    const int32_t *pi = arg_pi32_const(args[8]);
    const double *pf = arg_pf64_const(args[9]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int32_t c4 = pi[4], c5 = pi[5], c6 = pi[6];
    int64_t S = (int64_t)pi[7];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], D = pf[6], shift = pf[7];

    uint32_t c6u = (uint32_t)c6;
    double c6r = (double)(c6u & 255u), c6g = (double)((c6u >> 8) & 255u), c6b = (double)((c6u >> 16) & 255u);
    double c6_16 = c6b, c6_8 = c6g, c6_0 = c6r;
    double sxf0 = ptx + (-160.0 + 0.5) * pfx;
    int ly_min = ph, ly_max = -1;

    for (int yi = -16; yi < 10; ++yi) {
        double y = (double)yi + 0.5;
        int sy = (int)std::floor(pty + y);
        int ry = sy - poy;
        if (ry < 0 || ry >= ph) continue;
        int row = ry * pw;
        int by_s = (sy & 3) << 2;
        int gsi = yi + 15;
        if (gsi < 0) gsi = 0; else if (gsi > 24) gsi = 24;
        double gs = gs_a[gsi];
        double fv = y * 3.0 + 9.0;
        int fy0 = (int)std::floor(fv);
        double ffy = fv - (double)fy0;
        int uy0 = (fy0 & 127) << 8;
        int uy1 = ((fy0 + 1) & 127) << 8;
        double sxf = sxf0;
        int rmin = pw, rmax = -1;
        bool below_14 = y < -14.0;
        for (int i = 0; i < 320; ++i) {
            int sx = (int)std::floor(sxf);
            sxf += pfx;
            int rx = sx - pox;
            if (rx < 0 || rx >= pw) continue;
            double x = (double)i - 159.5;
            double d = y - wv[i];
            int j = row + rx;
            if (d >= 0.0) {
                int32_t cc = d < 1.0 ? KWN_WHITE : (d < 2.0 ? c6 : (d < 4.0 ? c5 : c4));
                if (!(fd < 1.0) || fd > BAYER[by_s | (sx & 3)]) Cbuf[j] = cc;
                if (d < 1.0) {
                    double k2 = 0.1 * lk;
                    if (k2 > 0.004) {
                        add_light_px(Lbuf, j, c6r, c6g, c6b, k2, false);
                        if (rx < rmin) rmin = rx;
                        if (rx > rmax) rmax = rx;
                    }
                }
                continue;
            }
            if (below_14) continue;
            double fu = x * 0.5 - shift;
            int fx0 = (int)std::floor(fu);
            double ffx = fu - (double)fx0;
            int ux0 = fx0 & 255, ux1 = (fx0 + 1) & 255;
            double fa = fd_arr[uy0 + ux0], fb = fd_arr[uy0 + ux1], fc = fd_arr[uy1 + ux0], fe = fd_arr[uy1 + ux1];
            double n = fa + (fb - fa) * ffx + (fc - fa + (fa - fb - fc + fe) * ffx) * ffy;
            double s = (n - 0.5) * 3.0 * gs * (0.4 + gx[i]);
            if (s > 0.02) {
                double aa = std::min(0.55, s) * fd;
                if (aa > 0.004) {
                    int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (c6u & 0xFFFFFFu));
                    blend_px_inline(Cbuf, j, c6u, c6_16, c6_8, c6_0, aa, 1.0 - aa, emp);
                }
            }
        }
        if (rmin <= rmax) {
            if (rmin < lx0[ry]) lx0[ry] = rmin;
            if (rmax > lx1[ry]) lx1[ry] = rmax;
            if (ry < ly_min) ly_min = ry;
            if (ry > ly_max) ly_max = ry;
        }
    }
    // 40 ground spindrift trips
    int64_t sd23 = S * 23;
    for (int i = 0; i < 40; ++i) {
        int m = (int)std::floor(h3(sd23, i, 72) * 3.0) + 8;
        double raw = (t / D) * (double)m + h3(sd23, i, 71);
        int64_t k = (int64_t)std::floor(raw);
        double u = raw - (double)k;
        int64_t j = kwn_imod(k, m);
        double x = -175.0 + 350.0 * u;
        double bk = -2.0 + 1.2 * std::sin(x * 0.05 + 2.0) + 0.8 * std::sin(x * 0.15 + 1.0);
        double y = bk - 1.0 - h4(S, i, j, 1) * 6.0 * std::abs(std::sin(u * 9.0 + (double)i));
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, h4(S, i, j, 2) < 0.5 ? KWN_WHITE : c6, 1.0);
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x - 1.0, y, c5, 1.0);
    }
    ret_int(r_ret, kwn_pack_span(ly_min, ly_max));
}

// =========================================================================
// 27. weather_fireflies_pass(C, L, lx0, lx1, Cc_pal, G_pal, pi, pf) -> span
// pi: [pw, ph, pox, poy, S, front]
// pf: [ptx, pty, pfx, fd, lk, t, D]
// =========================================================================
struct kwn_FlyData {
    int depth;
    double k, cx, cy, ax, ay, ph1, ph2, glow;
    int n1, n2, idx;
    double x, y;
};

static inline void kwn_fly_pos(const kwn_FlyData &f, double tt, double D, double &ox, double &oy) {
    double ph = tt / D;
    ox = f.cx + f.ax * std::sin(KWN_TAU * (double)f.n1 * ph + f.ph1) + 10.0 * f.k * kwn_loop_noise(ph, 1.5, f.idx * 3);
    oy = f.cy + f.ay * std::sin(KWN_TAU * (double)f.n2 * ph + f.ph2) + 6.0 * f.k * kwn_loop_noise(ph, 1.5, f.idx * 3 + 1);
}

static inline double kwn_fly_pulse(double v) {
    return v < 0.06 ? (v / 0.06) : (v < 0.14 ? 1.0 : (v < 0.4 ? (1.0 - (v - 0.14) / 0.26) : 0.0));
}

static void fn_weather_fireflies_pass(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 8) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *Cc = arg_pi32_const(args[4]);
    const int32_t *Gp = arg_pi32_const(args[5]);
    const int32_t *pi = arg_pi32_const(args[6]);
    const double *pf = arg_pf64_const(args[7]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int64_t S = (int64_t)pi[4];
    bool front = pi[5] != 0;
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], D = pf[6];

    kwn_FlyData flies[32];
    double lit_x[32], lit_y[32], lit_g[32];
    int n_lit = 0;
    static const double DK[3] = {0.5, 0.8, 1.0};
    for (int i = 0; i < 32; ++i) {
        kwn_FlyData &f = flies[i];
        f.idx = i;
        f.depth = i < 14 ? 0 : (i < 26 ? 1 : 2);
        f.k = DK[f.depth];
        f.cx = -150.0 + h3(S, i, 1) * 300.0;
        f.cy = -16.0 - h3(S, i, 2) * (f.depth == 2 ? 70.0 : 130.0);
        f.ax = (14.0 + h3(S, i, 3) * 26.0) * f.k;
        f.ay = (8.0 + h3(S, i, 4) * 14.0) * f.k;
        f.n1 = 1 + (int)std::floor(h3(S, i, 5) * 2.0);
        f.n2 = 1 + (int)std::floor(h3(S, i, 6) * 3.0);
        f.ph1 = h3(S, i, 7) * KWN_TAU;
        f.ph2 = h3(S, i, 8) * KWN_TAU;
        double per = D / (3.0 + std::floor(h3(S, i, 9) * 4.0));
        double u = kwn_posmod(t / per + h3(S, i, 10), 1.0);
        bool two = h3(S, i, 11) < 0.35;
        double p1 = kwn_fly_pulse(u);
        double p2 = two ? (kwn_fly_pulse(u - 0.22) * 0.8) : 0.0;
        f.glow = std::max(p1, p2);
        kwn_fly_pos(f, t, D, f.x, f.y);
        if (f.glow > 0.25 && f.depth > 0) {
            lit_x[n_lit] = f.x;
            lit_y[n_lit] = f.y;
            lit_g[n_lit] = f.glow;
            ++n_lit;
        }
    }

    // Grass
    int ng = front ? 150 : 230;
    int64_t sd = S * 3 + (front ? 1 : 0);
    double inv_ng = 324.0 / (double)ng;
    double cyc2 = (KWN_TAU * 2.0 * t) / D;
    double cyc5 = (KWN_TAU * 5.0 * t) / D;
    for (int i = 0; i < ng; ++i) {
        double x = -162.0 + ((double)i + h3(sd, i, 1)) * inv_ng;
        double h = (front ? 4.0 : 5.0) + h3(sd, i, 2) * (front ? 8.0 : 11.0) + (h3(sd, i, 3) < 0.1 ? 6.0 : 0.0);
        double base = (front ? 9.0 : 2.0) - h3(sd, i, 4) * 3.0;
        double sway = (1.2 + h3(sd, i, 5)) * std::sin(cyc2 - x * 0.03 + h3(sd, i, 6)) + 0.6 * std::sin(cyc5 + x * 0.07);
        int tone = 1 + (int)std::floor(h3(sd, i, 7) * (front ? 3.0 : 2.0));
        double tip_light = 0.0;
        double tx = x + sway, ty = base - h;
        for (int li = 0; li < n_lit; ++li) {
            double ddx = lit_x[li] - tx, ddy = lit_y[li] - ty;
            double d2 = ddx * ddx + ddy * ddy;
            if (d2 < 784.0) {
                double val = lit_g[li] * (1.0 - std::sqrt(d2) / 28.0);
                if (val > tip_light) tip_light = val;
            }
        }
        int32_t g_hi = Gp[std::min(5, tone + 1)], g_lo = Gp[tone];
        double inv_h = 1.0 / h;
        for (double r = 0.0; r < h; r += 1.0) {
            double u = r * inv_h;
            int32_t col;
            if (u > 0.8 && tip_light > 0.2) col = (tip_light > 0.55 && u > 0.9) ? Cc[3] : Cc[2];
            else col = u > 0.7 ? g_hi : g_lo;
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x + sway * u * u, base - r, col, 1.0);
        }
        if (h3(sd, i, 8) < 0.07) {
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, tx, ty - 1.0, tip_light > 0.2 ? Cc[3] : Gp[5], 1.0);
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, tx - 1.0, ty, Gp[4], 1.0);
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, tx + 1.0, ty, Gp[4], 1.0);
        }
    }

    // Fireflies
    int ly_min = ph, ly_max = -1;
    int beat = ((int)std::floor(t * 30.0)) % 2;
    if (beat < 0) beat += 2;
    int32_t wing = color_mix((uint32_t)Cc[1], (uint32_t)KWN_WHITE, 0.4);
    for (int i = 0; i < 32; ++i) {
        const kwn_FlyData &f = flies[i];
        if (front ? (f.depth != 2) : (f.depth >= 2)) continue;
        double x = f.x, y = f.y, g = f.glow;
        int X = (int)jround(x), Y = (int)jround(y);
        if (f.depth == 0) {
            if (g < 0.08) continue;
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)X, (double)Y, g > 0.6 ? Cc[4] : Cc[3], std::min(1.0, g * 1.6));
            sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 6.0, Cc[2], 0.45 * g, ly_min, ly_max);
            continue;
        }
        if (g > 0.3) {
            for (int j = 1; j < 5; ++j) {
                double tpx, tpy;
                kwn_fly_pos(f, t - (double)j * 0.05, D, tpx, tpy);
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, tpx, tpy, Cc[2], (g - 0.3) * (1.0 - (double)j / 5.0) * 1.3);
            }
        }
        if (f.depth == 1) {
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)X, (double)Y, g > 0.5 ? Cc[5] : (g > 0.15 ? Cc[3] : Cc[1]), 1.0);
            if (g > 0.4) put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)X, (double)(Y + 1), Cc[2], 1.0);
            sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 9.0, Cc[2], 0.5 * g, ly_min, ly_max);
            sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 3.0, Cc[4], 0.5 * g, ly_min, ly_max);
            continue;
        }
        double nx, ny;
        kwn_fly_pos(f, t + 0.05, D, nx, ny);
        int dir = nx >= x ? 1 : -1;
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(X + dir), (double)Y, Cc[0], 1.0);
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(X + dir * 2), (double)Y, Cc[0], 1.0);
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)X, (double)(Y - 1 - beat), wing, 0.7);
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(X + dir), (double)(Y - 1 - beat), wing, 0.7);
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)X, (double)Y, g > 0.3 ? Cc[5] : Cc[1], 1.0);
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(X - dir), (double)Y, g > 0.5 ? Cc[4] : (g > 0.15 ? Cc[3] : Cc[1]), 1.0);
        if (g > 0.6) put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(X - dir), (double)(Y + 1), Cc[3], 1.0);
        if (g > 0.7) {
            static const int E4[4][2] = {{0,-2},{0,2},{-2,0},{2,0}};
            double ga = (g - 0.7) * 3.0;
            for (int e = 0; e < 4; ++e)
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(X - dir + E4[e][0]), (double)(Y + E4[e][1]), Cc[3], ga);
        }
        sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 28.0, Cc[2], 0.45 * g, ly_min, ly_max);
        sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 10.0, Cc[4], 0.5 * g, ly_min, ly_max);
        sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 4.0, Cc[5], 0.5 * g, ly_min, ly_max);
    }
    ret_int(r_ret, kwn_pack_span(ly_min, ly_max));
}

// =========================================================================
// 28. weather_rain_layer(C, L, lx0, lx1, gd, Cc_pal, pools_f64, pi, pf) -> span
// pi: [pw, ph, pox, poy, sd, li, n, m0, m1, zoned, near, c0, c1, c2, nP]
// pf: [ptx, pty, pfx, fd, lk, t, D, SLANT, UX, UY, ln, z0, zspan, sz0, szspan]
// =========================================================================
static void fn_weather_rain_layer(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 9) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *gd = arg_pf64_const(args[4]);
    const int32_t *Cc = arg_pi32_const(args[5]);
    const double *pools = arg_pf64_const(args[6]);
    const int32_t *pi = arg_pi32_const(args[7]);
    const double *pf = arg_pf64_const(args[8]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int64_t sd = (int64_t)pi[4];
    int li = pi[5], n = pi[6], m0 = pi[7], m1 = pi[8];
    bool zoned = pi[9] != 0, near = pi[10] != 0;
    int32_t c0 = pi[11], c1 = pi[12], c2 = pi[13];
    int nP = pi[14];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], D = pf[6], SLANT = pf[7], UX = pf[8], UY = pf[9], ln = pf[10];
    double z0 = pf[11], zspan = pf[12], sz0 = pf[13], szspan = pf[14];

    double m_span = (double)(m1 - m0 + 1);
    double td = t / D;
    double sweep = (256.0 * t) / D;
    double gy_const = 9.0 + (double)li * 40.0;
    int gy_i = (int)std::floor(gy_const);
    double gfy = gy_const - (double)gy_i;
    int gy0 = (gy_i & 127) << 8, gy1 = ((gy_i + 1) & 127) << 8;
    double y0 = -172.0 - ln;
    double ux_ln = UX * ln, uy_ln = UY * ln;
    double ux_mid = ux_ln * 0.45, uy_mid = uy_ln * 0.45;
    int32_t cold = Cc[5], chot = Cc[6], ccool = Cc[4];
    int ly_min = ph, ly_max = -1;

    for (int i = 0; i < n; ++i) {
        int m = (int)std::floor(h3(sd, i, 72) * m_span) + m0;
        double s = td * (double)m + h3(sd, i, 71);
        int64_t k = (int64_t)std::floor(s);
        double u = s - (double)k;
        int64_t j = kwn_imod(k, m);
        double rx_r = h4(sd, i, j, 2);
        if (li < 2) {
            double gu = (-166.0 + rx_r * 332.0) * 0.8 + sweep;
            int gx = (int)std::floor(gu);
            double gfx = gu - (double)gx;
            int gx0 = gx & 255, gx1 = (gx + 1) & 255;
            double ga = gd[gy0 + gx0], gb = gd[gy0 + gx1], gc = gd[gy1 + gx0], ge = gd[gy1 + gx1];
            double smp = ga + (gb - ga) * gfx + (gc - ga + (ga - gb - gc + ge) * gfx) * gfy;
            if (h4(sd, i, j, 7) > 0.35 + 1.3 * (smp - 0.32)) continue;
        }
        double end = z0 + h4(sd, i, j, 1) * zspan;
        double y = y0 + (end - y0) * u;
        double x = -166.0 + rx_r * 332.0 - (end - y) * SLANT;
        double a = zoned ? 1.0 : std::min(1.0, (1.0 - u) * 5.0);
        if (ln <= 2.0) {
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, c2, a);
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x - UX, y - UY, c1, a * 0.8);
        } else {
            kwn_line_alpha_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x - ux_ln, y - uy_ln, x - ux_mid, y - uy_mid, c0, a * 0.35, a * 0.65);
            sp_line_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x - ux_mid, y - uy_mid, x - UX, y - UY, c1, a);
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, c2, a);
        }
        if (near) sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y - 2.0, 4.0, cold, 0.12, ly_min, ly_max);
        if (!zoned) continue;
        double dur = D / (double)m;
        for (int back = 1; back < 4; ++back) {
            double age = u * dur + (double)(back - 1) * dur;
            if (age > 0.7) break;
            int64_t jp = kwn_imod(k - back, m);
            double z = z0 + h4(sd, i, jp, 1) * zspan;
            double xp = -166.0 + h4(sd, i, jp, 2) * 332.0;
            if (h4(sd, i, jp, 5) > (near ? 1.0 : 0.7)) continue;
            double size = sz0 + ((z - z0) / zspan) * szspan;
            int hit_p = -1;
            if (near) {
                for (int pi_i = 0; pi_i < nP; ++pi_i) {
                    double px0 = pools[pi_i * 3 + 0], px1 = pools[pi_i * 3 + 1], py = pools[pi_i * 3 + 2];
                    if (xp >= px0 + 2.0 && xp <= px1 - 2.0 && std::abs(z - py) < 1.5) { hit_p = pi_i; break; }
                }
            }
            if (hit_p >= 0) {
                double px0 = pools[hit_p * 3 + 0], px1 = pools[hit_p * 3 + 1], py = pools[hit_p * 3 + 2];
                int X = (int)jround(xp);
                if (age < 0.05) put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)X, py, Cc[7], 1.0);
                for (int rr = 0; rr < 2; ++rr) {
                    double ra = age - (double)rr * 0.16;
                    double ru = ra / 0.5;
                    if (ru <= 0.0 || ru >= 1.0) continue;
                    int rw = (int)jround(1.0 + 7.0 * std::sqrt(ru));
                    int32_t cc = (ru < 0.4 && rr == 0) ? Cc[6] : Cc[5];
                    int dmax = ru < 0.6 ? 2 : 1;
                    for (int si = -1; si <= 1; si += 2) {
                        for (int d = 0; d < dmax; ++d) {
                            int px = X + si * (rw - d);
                            if ((double)px > px0 && (double)px < px1) put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)px, py, cc, 1.0);
                        }
                    }
                }
            } else {
                // L.crown
                double Lc = 0.22 + 0.14 * size;
                double cu = age / Lc;
                if (cu >= 1.0) continue;
                int X = (int)jround(xp), Z = (int)jround(z);
                if (age < 0.1) {
                    int up = age < 0.033 ? 1 : (age < 0.067 ? 2 : 2 + (size > 0.5 ? 1 : 0));
                    put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)X, (double)(Z - 1), age < 0.05 ? KWN_WHITE : chot, 1.0);
                    int dlim = std::min(up, size > 0.5 ? 3 : 1);
                    for (int d = 1; d <= dlim; ++d) {
                        int oy = d > 1 ? d - 1 : 0;
                        int32_t col = d == 1 ? chot : ccool;
                        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(X - d), (double)(Z - 1 - oy), col, 1.0);
                        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(X + d), (double)(Z - 1 - oy), col, 1.0);
                    }
                }
                if (cu > 0.15) {
                    int rw = (int)jround(1.0 + (1.5 + 3.5 * size) * std::sqrt(cu));
                    int gap = cu > 0.55 ? std::max(0, rw - 2) : -1;
                    for (int d = -rw; d <= rw; ++d) {
                        int ad = std::abs(d);
                        if (ad > gap) {
                            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(X + d), (double)Z, (ad >= rw - 1 && cu < 0.6) ? chot : ccool, 1.0);
                        }
                    }
                }
                int nd = size > 0.5 ? 2 : 1;
                int64_t H = (int64_t)std::floor(h4(sd, i, jp, 4) * 1e6);
                for (int d = 0; d < nd; ++d) {
                    double vx = (h3(H, d, 1) - 0.5) * 2.0 * (20.0 + 30.0 * size);
                    double vy = -(50.0 + h3(H, d, 2) * 60.0 * (0.4 + size));
                    double dy = (double)Z - 1.0 + vy * age + 475.0 * age * age;
                    if (dy < (double)Z - 0.5 && age < 0.3)
                        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, xp + vx * age, dy, age < 0.1 ? KWN_WHITE : chot, 1.0);
                }
                if (near && age < 0.1) sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, xp, z - 1.0, 5.0, cold, 0.3 * (1.0 - age / 0.1), ly_min, ly_max);
            }
        }
    }
    ret_int(r_ret, kwn_pack_span(ly_min, ly_max));
}

// =========================================================================
// 29. weather_snow_layer(C, L, lx0, lx1, Cc_pal, pi, pf) -> span
// pi: [pw, ph, pox, poy, sd, li, n, m0, m1]
// pf: [ptx, pty, pfx, fd, lk, t, D, air, sw0, sw1, wind, gust_k]
// =========================================================================
static inline double kwn_snow_bank(double x) {
    return -3.0 + 1.6 * std::sin(x * 0.045 + 1.3) + 1.1 * std::sin(x * 0.12 + 0.4) + 0.6 * std::sin(x * 0.31 + 2.0);
}

static inline double kwn_snow_gust(double t, double D) {
    return 10.0 * std::sin((KWN_TAU * t) / D + 0.6) + 4.0 * std::sin((KWN_TAU * 2.0 * t) / D + 2.1);
}

static void fn_weather_snow_layer(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *Cc = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int64_t sd = (int64_t)pi[4];
    int li = pi[5], n = pi[6], m0 = pi[7], m1 = pi[8];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], D = pf[6], air = pf[7], sw0 = pf[8], sw1 = pf[9], wind = pf[10], gust_k = pf[11];
    double m_span = (double)(m1 - m0 + 1), sw_span = sw1 - sw0;
    double td = t / D;
    int32_t c4 = Cc[4], c5 = Cc[5], c6 = Cc[6], c7 = Cc[7];
    int ly_min = ph, ly_max = -1;
    static const int AXIS[4][2] = {{1,0},{-1,0},{0,1},{0,-1}};
    static const int DIAG[4][2] = {{1,1},{-1,-1},{1,-1},{-1,1}};

    for (int i = 0; i < n; ++i) {
        int m = (int)std::floor(h3(sd, i, 72) * m_span) + m0;
        double s = td * (double)m + h3(sd, i, 71);
        int64_t k = (int64_t)std::floor(s);
        double u = s - (double)k;
        int64_t j = kwn_imod(k, m);
        double dur = D / (double)m;
        double tf = dur * air;
        double age = std::min(u * dur, tf);
        double sw = sw0 + h4(sd, i, j, 3) * sw_span;
        double f = 0.25 + h4(sd, i, j, 4) * 0.35;
        double phv = h4(sd, i, j, 5) * KWN_TAU;
        double born = t - u * dur;
        double xbase = -175.0 + h4(sd, i, j, 2) * 350.0;
        double gb = kwn_snow_gust(born, D);
        double x = xbase + wind * age + (kwn_snow_gust(born + age, D) - gb) * gust_k + sw * std::sin(KWN_TAU * f * age + phv);
        double xl = xbase + wind * tf + (kwn_snow_gust(born + tf, D) - gb) * gust_k + sw * std::sin(KWN_TAU * f * tf + phv);
        double y0 = -176.0;
        double y1 = li != 0 ? (kwn_snow_bank(xl) - 0.5) : (-110.0 + h4(sd, i, j, 1) * 106.0);
        double y = y0 + (y1 - y0) * (age / tf);
        double rest = u * dur - tf;
        if (li == 0) {
            double a = std::min(1.0, (1.0 - u) * 6.0);
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, h4(sd, i, j, 6) < 0.5 ? c4 : c5, a);
            continue;
        }
        double fade = rest <= 0.0 ? 1.0 : (1.0 - rest / (dur - tf));
        if (li == 1) {
            bool big = h4(sd, i, j, 6) < 0.3;
            if (rest > 0.0) {
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, xl, y1, c7, fade * 0.9);
                continue;
            }
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, big ? KWN_WHITE : c7, 1.0);
            if (big) {
                for (int e = 0; e < 4; ++e)
                    put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x + (double)AXIS[e][0], y + (double)AXIS[e][1], c5, 1.0);
            } else {
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x + 1.0, y, c6, 1.0);
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y + 1.0, c6, 1.0);
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x + 1.0, y + 1.0, c5, 1.0);
            }
            continue;
        }
        double r6 = h4(sd, i, j, 6);
        int r = r6 < 0.4 ? 3 : (r6 < 0.8 ? 4 : 5);
        double spin = 1.5 + h4(sd, i, j, 7) * 2.5;
        if (rest > 0.0) {
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, xl - 1.0, y1, c6, fade);
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, xl, y1, KWN_WHITE, fade);
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, xl + 1.0, y1, c6, fade);
            sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, xl, y1, 5.0, c5, 0.25 * fade, ly_min, ly_max);
            continue;
        }
        int turn = ((int)std::floor(age * spin + h4(sd, i, j, 8) * 2.0)) % 2;
        if (turn < 0) turn += 2;
        int X = (int)jround(x), Y = (int)jround(y);
        const int (*lng)[2] = turn ? DIAG : AXIS;
        const int (*shrt)[2] = turn ? AXIS : DIAG;
        int R = turn ? (r - 1) : r;
        int nubs[2], nnubs = 0;
        if (turn) { if (R >= 3) nubs[nnubs++] = R - 1; }
        else { if (R >= 5) { nubs[nnubs++] = R - 1; nubs[nnubs++] = R - 2; } else if (R >= 4) nubs[nnubs++] = R - 1; }
        for (int e = 0; e < 4; ++e) {
            int dx = lng[e][0], dy = lng[e][1];
            for (int d = 1; d <= R; ++d)
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(X + dx * d), (double)(Y + dy * d), d == R ? KWN_WHITE : c6, 1.0);
            for (int ni = 0; ni < nnubs; ++ni) {
                int nv = nubs[ni];
                int ox = turn ? dx : dy;
                int oy = turn ? -dy : -dx;
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(X + dx * nv + (turn ? 0 : ox)), (double)(Y + dy * nv + oy), c4, 1.0);
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(X + dx * nv + (turn ? -dx : -ox) + (turn ? dx : 0)), (double)(Y + dy * nv + (turn ? 0 : -oy)), c4, 1.0);
            }
        }
        int lim = turn ? 1 : std::max(1, R / 2);
        for (int e = 0; e < 4; ++e) {
            int dx = shrt[e][0], dy = shrt[e][1];
            for (int d = 1; d <= lim; ++d)
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(X + dx * d), (double)(Y + dy * d), d == 1 ? c6 : c5, 1.0);
        }
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)X, (double)Y, KWN_WHITE, 1.0);
        sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)X + 0.5, (double)Y + 0.5, (double)r * 2.5 + 5.0, c5, 0.13, ly_min, ly_max);
        kwn_light_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)X, (double)Y, c6, 0.4, ly_min, ly_max);
    }
    ret_int(r_ret, kwn_pack_span(ly_min, ly_max));
}

// =========================================================================
// 30. weather_storm_rain(C, Cc_pal, V_pal, pi, pf)
// pi: [pw, ph, pox, poy, S, near]
// pf: [ptx, pty, pfx, fd, t, D, SLANT, BX1, f]
// =========================================================================
static inline int kwn_storm_lit_at(double x, double f, double BX1) {
    double lv = f * (0.3 + 0.7 * std::max(0.0, 1.0 - std::abs(x - BX1) / 170.0));
    return lv > 0.45 ? 2 : (lv > 0.15 ? 1 : 0);
}

static void fn_weather_storm_rain(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *Cc = arg_pi32_const(args[1]);
    const int32_t *V = arg_pi32_const(args[2]);
    const int32_t *pi = arg_pi32_const(args[3]);
    const double *pf = arg_pf64_const(args[4]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int64_t S = (int64_t)pi[4];
    bool near = pi[5] != 0;
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double t = pf[4], D = pf[5], SLANT = pf[6], BX1 = pf[7], f = pf[8];
    double inv_sl = 1.0 / std::sqrt(SLANT * SLANT + 1.0);
    double ux = SLANT * inv_sl, uy = inv_sl;
    bool f_on = f > 0.15;
    double td = t / D;

    if (!near) {
        int32_t body0 = Cc[4], body2 = Cc[5], head0 = Cc[5], head1 = Cc[6];
        int64_t seed_t = S * 7 + 1;
        for (int i = 0; i < 300; ++i) {
            int m = (int)std::floor(h3(seed_t, i, 72) * 7.0) + 22;
            double raw = td * (double)m + h3(seed_t, i, 71);
            int64_t k = (int64_t)std::floor(raw);
            double u = raw - (double)k;
            int64_t j = kwn_imod(k, m);
            double stop = -14.0 - h4(S, i, j, 1) * 90.0;
            double y = -176.0 + (stop + 176.0) * u;
            double x = -170.0 + h4(S, i, j, 2) * 360.0 - (stop - y) * SLANT;
            double l = 3.0 + h4(S, i, j, 3) * 2.0;
            int li = f_on ? kwn_storm_lit_at(x, f, BX1) : 0;
            double uxl = ux * l, uyl = uy * l;
            sp_line_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x - uxl, y - uyl, x - uxl * 0.4, y - uyl * 0.4, li == 2 ? body2 : body0, 1.0);
            sp_line_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x - uxl * 0.4, y - uyl * 0.4, x, y, li == 0 ? head0 : head1, 1.0);
        }
        return;
    }
    int32_t body2[3] = {Cc[6], Cc[6], V[4]};
    int32_t head2[3] = {Cc[7], KWN_WHITE, KWN_WHITE};
    int32_t tail2[3] = {Cc[4], Cc[5], V[3]};
    int32_t sp_cool[3] = {Cc[5], Cc[6], V[4]};
    int64_t seed_t = S * 7 + 2;
    for (int i = 0; i < 84; ++i) {
        int m = (int)std::floor(h3(seed_t, i, 72) * 9.0) + 30;
        double raw = td * (double)m + h3(seed_t, i, 71);
        int64_t k = (int64_t)std::floor(raw);
        double u = raw - (double)k;
        int64_t j = kwn_imod(k, m);
        double z = 1.0 + h4(S, i, j, 1) * 4.0;
        double y = -180.0 + (z + 180.0) * u;
        double x = -175.0 + h4(S, i, j, 2) * 370.0 - (z - y) * SLANT;
        double len = 9.0 + h4(S, i, j, 3) * 5.0;
        int li = f_on ? kwn_storm_lit_at(x, f, BX1) : 0;
        sp_line_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x - ux * len, y - uy * len, x - ux * len * 0.55, y - uy * len * 0.55, tail2[li], 1.0);
        sp_line_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x - ux * len * 0.55, y - uy * len * 0.55, x - ux, y - uy, body2[li], 1.0);
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, head2[li], 1.0);
        double dur = D / (double)m;
        double age = u * dur;
        if (age < 0.4) {
            int64_t jp = kwn_imod(k - 1, m);
            double zp = 1.0 + h4(S, i, jp, 1) * 4.0;
            double xp = -175.0 + h4(S, i, jp, 2) * 370.0;
            int li2 = f_on ? kwn_storm_lit_at(xp, f, BX1) : 0;
            int32_t chot = li2 != 0 ? KWN_WHITE : Cc[7];
            int32_t ccool = sp_cool[li2];
            double size = 0.25 + (zp - 1.0) / 5.3;
            double Ls = 0.3 + 0.12 * size;
            double su = age / Ls;
            if (su >= 1.0) continue;
            if (age < 0.07) {
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, xp, zp - 1.0, chot, 1.0);
                if (size > 0.3) {
                    double lift = age > 0.035 ? 1.0 : 0.0;
                    put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, xp - 1.0, zp - 1.0 - lift, chot, 1.0);
                    put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, xp + 1.0, zp - 1.0 - lift, chot, 1.0);
                }
                if (size > 0.65 && age > 0.03) {
                    put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, xp - 2.0, zp - 2.0, ccool, 1.0);
                    put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, xp + 2.0, zp - 2.0, ccool, 1.0);
                }
            }
            double rx = 1.0 + (1.2 + 3.6 * size) * std::sqrt(su);
            double ry = std::max(0.5, rx * 0.26);
            int nr = (int)std::ceil(rx * 6.5);
            for (int rj = 0; rj < nr; ++rj) {
                double a = ((double)rj / (double)nr) * KWN_TAU;
                double sn = std::sin(a);
                if (sn < -0.25) continue;
                int32_t col = (su < 0.3 && sn > 0.0) ? chot : ccool;
                double al = su < 0.45 ? (sn > 0.2 ? 1.0 : 0.7) : (1.0 - su) * 1.6 * (sn > 0.2 ? 1.0 : 0.6);
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, xp + std::cos(a) * rx, zp + sn * ry, col, al);
            }
            int nd = size > 0.55 ? 3 : 2;
            int64_t H = (int64_t)std::floor(h4(S, i, jp, 4) * 1e6);
            for (int d = 0; d < nd; ++d) {
                double vx = (h3(H, d, 1) - 0.5) * 2.0 * (25.0 + 35.0 * size);
                double vy = -(55.0 + h3(H, d, 2) * 70.0 * (0.5 + size));
                double dy = zp - 1.0 + vy * age + 475.0 * age * age;
                if (dy > zp - 0.5 || age > 0.34) continue;
                double xx = xp + vx * age;
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, xx, dy, age < 0.12 ? chot : ccool, 1.0);
                if (vy + 950.0 * age < -40.0) put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, xx - vx * 0.012, dy + 1.0, ccool, 0.7);
            }
        }
    }
}

// =========================================================================
// 31. weather_storm_sky_sheet(L, lx0, lx1, pi, pf) -> span
// mode 0 = sky flash, mode 1 = sheet glow
// pi: [pw, ph, pox, poy, mode, col]
// pf: [ptx, pty, pfx, lk, mid_x]
// =========================================================================
static void fn_weather_storm_sky_sheet(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Lbuf = arg_pi32(args[0]);
    int32_t *lx0 = arg_pi32(args[1]);
    int32_t *lx1 = arg_pi32(args[2]);
    const int32_t *pi = arg_pi32_const(args[3]);
    const double *pf = arg_pf64_const(args[4]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], mode = pi[4];
    uint32_t cu = (uint32_t)pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], lk = pf[3], mid_x = pf[4];
    if (!(lk > 0.004)) { ret_int(r_ret, -1); return; }
    double cr = (double)(cu & 255u), cg = (double)((cu >> 8) & 255u), cb = (double)((cu >> 16) & 255u);
    int sx0_i = (int)std::floor(ptx + (-160.0 + 0.5) * pfx);
    int step_x = pfx > 0.0 ? 1 : -1;
    int ly_min = ph, ly_max = -1;

    if (mode == 0) {
        double k2s[320];
        int rxs[320];
        for (int i = 0; i < 320; ++i) {
            int rx = sx0_i + i * step_x - pox;
            rxs[i] = (rx >= 0 && rx < pw) ? rx : -1;
            double d = std::abs(((double)i - 159.5) - mid_x) / 230.0;
            k2s[i] = lk * (0.2 + 0.8 * std::pow(std::max(0.0, 1.0 - d), 2.2));
        }
        for (int yy = -170; yy < 10; ++yy) {
            int ry = (int)std::floor(pty + (double)yy + 0.5) - poy;
            if (ry < 0 || ry >= ph) continue;
            int row = ry * pw;
            int rmin = pw, rmax = -1;
            for (int i = 0; i < 320; ++i) {
                int rx = rxs[i];
                double k2 = k2s[i];
                if (rx < 0 || !(k2 > 0.004)) continue;
                add_light_px(Lbuf, row + rx, cr, cg, cb, k2, k2 <= 1.0);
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
    } else {
        for (int yy = -170; yy <= 0; ++yy) {
            double yv = (double)yy + 0.5;
            double dy13 = (yv + 150.0) * 1.3;
            double dy2 = dy13 * dy13;
            if (dy2 >= 28900.0) continue;
            int ry = (int)std::floor(pty + yv) - poy;
            if (ry < 0 || ry >= ph) continue;
            int row = ry * pw;
            double hw = std::sqrt(28900.0 - dy2);
            int i_min = std::max(0, (int)std::floor(159.5 - 96.0 - hw));
            int i_max = std::min(319, (int)std::ceil(159.5 - 96.0 + hw));
            int rmin = pw, rmax = -1;
            for (int i = i_min; i <= i_max; ++i) {
                int rx = sx0_i + i * step_x - pox;
                if (rx < 0 || rx >= pw) continue;
                double xv = (double)i - 159.5 + 96.0;
                double d2 = xv * xv + dy2;
                if (d2 >= 28900.0) continue;
                double om = 1.0 - std::sqrt(d2) / 170.0;
                double k2 = lk * om * om;
                if (!(k2 > 0.004)) continue;
                add_light_px(Lbuf, row + rx, cr, cg, cb, k2, false);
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
    ret_int(r_ret, kwn_pack_span(ly_min, ly_max));
}

// =========================================================================
// 32. weather_falling_leaves_pass(C, L, lx0, lx1, R3_pal, pi, pf) -> span
// R3_pal: 18 ints (3 ramps * 6)
// mode 0 = back leaves, mode 1 = front leaves, mode 2 = litter
// pi: [pw, ph, pox, poy, S, mode]
// pf: [ptx, pty, pfx, fd, lk, t, D, FLOOR]
// =========================================================================
static inline double kwn_fl_gust(double t, double D) {
    return 16.0 * std::sin((KWN_TAU * t) / D - 1.2) + 5.0 * std::sin((KWN_TAU * 3.0 * t) / D);
}

static inline double kwn_fl_hc(double th) {
    double k = std::floor((th + KWN_PI * 0.5) / KWN_PI);
    return 2.0 * k + 1.0 + std::sin(th - k * KWN_PI);
}

static inline void kwn_draw_falling_leaf(int32_t *Cbuf, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double fd, double x, double y, double size, double ang, double flip, int shape, const int32_t *col, double a) {
    bool back = flip < -0.25;
    double fs = 0.35 + 0.65 * std::abs(flip);
    double c_ = std::cos(ang), s_ = std::sin(ang);
    double Ln = size, Wd = size * 0.9, Wdfs = Wd * fs;
    double ext = Ln + 1.5;
    int32_t f0, f1, f2, rim = col[0], vein;
    if (back) {
        f0 = color_mix((uint32_t)col[1], 0xFF788A9Cu, 0.2);
        f1 = color_mix((uint32_t)col[2], 0xFF9CB4C8u, 0.22);
        f2 = color_mix((uint32_t)col[3], 0xFFB8D0E0u, 0.22);
        vein = color_mix((uint32_t)col[2], 0xFFC8DCE8u, 0.5);
    } else {
        f0 = col[2]; f1 = col[3]; f2 = col[4];
        vein = col[1];
    }
    double ax = ptx + (x - ext) * pfx, bx = ptx + (x + ext) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + y - ext), poy);
    int sy1 = std::min((int)std::ceil(pty + y + ext), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) return;
    double al = a * fd;
    double inv_Ln = 1.0 / Ln, inv_Wdfs = 1.0 / Wdfs;
    for (int sy = sy0; sy <= sy1; ++sy) {
        double dy = ((double)sy + 0.5 - pty) - y;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double dx = (((double)sx + 0.5 - ptx) * pfx) - x;
            double lu = (dx * c_ + dy * s_) * inv_Ln;
            if (lu < -1.25 || lu > 1.1) continue;
            double lv_raw = -dx * s_ + dy * c_;
            double lv = lv_raw * inv_Wdfs;
            if (lu < -0.92 && std::abs(lv_raw) < 0.5) {
                kwn_put_screen(Cbuf, pw, ph, pox, poy, sx, sy, rim, al);
                continue;
            }
            double d;
            if (shape == 0) {
                d = std::abs(lu) >= 1.0 ? 9.0 : (lv * lv) / (0.36 * (1.0 - lu * lu) * (1.15 - 0.3 * lu));
            } else if (shape == 1) {
                double rr = std::sqrt(lu * lu + lv * lv * 1.21);
                double aa = std::atan2(lv, lu);
                d = rr / (0.62 + 0.38 * std::pow(std::abs(std::cos(2.5 * aa)), 1.5));
            } else {
                d = std::abs(lu) >= 1.0 ? 9.0 : (lv * lv) / (0.16 * (1.0 - lu * lu));
            }
            if (d > 1.32) continue;
            int32_t out_c;
            if (d > 1.0) out_c = rim;
            else if (std::abs(lv_raw) < 0.45 && lu > -0.9 && lu < 0.75) out_c = vein;
            else out_c = lv < -0.15 ? f2 : (lv < 0.35 ? f1 : f0);
            kwn_put_screen(Cbuf, pw, ph, pox, poy, sx, sy, out_c, al);
        }
    }
}

static void fn_weather_falling_leaves_pass(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *R3 = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int64_t S = (int64_t)pi[4];
    int mode = pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], D = pf[6], FLOOR = pf[7];

    if (mode == 2) {
        int32_t R3_lit[18];
        for (int ri = 0; ri < 3; ++ri) {
            uint32_t c0 = (uint32_t)R3[ri * 6];
            for (int ci = 0; ci < 6; ++ci) R3_lit[ri * 6 + ci] = color_mix((uint32_t)R3[ri * 6 + ci], c0, 0.12);
        }
        for (int i = 0; i < 64; ++i) {
            double x = -164.0 + h3(S, i, 91) * 328.0;
            double y = FLOOR - 2.0 + std::floor(h3(S, i, 92) * 4.0) * 2.0;
            int ri = (int)std::floor(h3(S, i, 93) * 3.0);
            double sz = 3.6 + h3(S, i, 94) * 1.8;
            double ang = (h3(S, i, 95) - 0.5) * 0.7;
            double fl = 0.45 + h3(S, i, 96) * 0.25;
            int sh = (int)std::floor(h3(S, i, 97) * 3.0);
            kwn_draw_falling_leaf(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, sz, ang, fl, sh, &R3_lit[ri * 6], 1.0);
        }
        ret_int(r_ret, -1);
        return;
    }

    bool front = mode == 1;
    int64_t sd = S * 19;
    double td = t / D;
    int ly_min = ph, ly_max = -1;
    for (int i = 0; i < 62; ++i) {
        int m = (int)std::floor(h3(sd, i, 72) * 2.0) + 2;
        double s = td * (double)m + h3(sd, i, 71);
        int64_t k = (int64_t)std::floor(s);
        double u = s - (double)k;
        int64_t j = kwn_imod(k, m);
        bool near = h4(sd, i, j, 1) < 0.35;
        if (near != front) continue;
        double dur = D / (double)m;
        double tf = dur * 0.72;
        double a = std::min(u * dur, tf);
        double rest = u * dur - tf;
        double w = 1.7 + h4(sd, i, j, 2) * 1.2;
        double ph0 = h4(sd, i, j, 3) * KWN_TAU;
        double amp = (near ? 14.0 : 8.0) + h4(sd, i, j, 4) * 10.0;
        double x0 = -180.0 + h4(sd, i, j, 5) * 340.0;
        double y0 = -186.0;
        double born = t - u * dur;
        double hc0 = kwn_fl_hc(ph0);
        double path_tf = 0.45 * tf + (0.9 * (kwn_fl_hc(w * tf + ph0) - hc0)) / w;
        double vy = (FLOOR - y0) / path_tf;
        double gborn = kwn_fl_gust(born, D);
        double gk = near ? 1.0 : 0.7;
        double size = (near ? 5.8 : 4.2) + h4(sd, i, j, 6) * 1.6;
        int shape = (int)std::floor(h4(sd, i, j, 7) * 3.0);
        int ri = (int)std::floor(h4(sd, i, j, 8) * 3.0);
        const int32_t *col = &R3[ri * 6];
        if (rest > 0.0) {
            double fade = 1.0 - rest / (dur - tf);
            double xt = x0 + 7.0 * tf + std::sin(w * tf + ph0) * amp + (kwn_fl_gust(born + tf, D) - gborn) * gk;
            double ang = (h4(sd, i, j, 9) - 0.5) * 0.5;
            kwn_draw_falling_leaf(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, xt, FLOOR - 1.0, size, ang, 0.42, shape, col, fade);
            continue;
        }
        double x = x0 + 7.0 * a + std::sin(w * a + ph0) * amp + (kwn_fl_gust(born + a, D) - gborn) * gk;
        double y = y0 + vy * (0.45 * a + (0.9 * (kwn_fl_hc(w * a + ph0) - hc0)) / w);
        double tilt = std::cos(w * a + ph0) * 0.75 + (near ? 0.0 : 0.3);
        double flip = std::cos(h4(sd, i, j, 10) * KWN_TAU + a * (h4(sd, i, j, 11) < 0.3 ? 5.0 : 1.2));
        kwn_draw_falling_leaf(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, size, tilt, flip, shape, col, 1.0);
        if (flip > 0.86) {
            double kk = (flip - 0.86) / 0.14;
            double hx = x - std::cos(tilt) * size * 0.3;
            double hy = y - std::sin(tilt) * size * 0.3 - 1.0;
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, hx, hy, col[5], 1.0);
            sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, hx, hy, 5.0 + size * 0.5, col[4], 0.22 * kk, ly_min, ly_max);
        }
    }
    ret_int(r_ret, kwn_pack_span(ly_min, ly_max));
}

// =========================================================================
// 33. weather_cherry_pass(C, L, lx0, lx1, Cc_pal, pi, pf) -> span
// mode 0 = back petals, mode 1 = front petals + blossoms, mode 2 = scatter
// pi: [pw, ph, pox, poy, S, mode]
// pf: [ptx, pty, pfx, fd, lk, t, D, FLOOR]
// =========================================================================
static inline double kwn_cb_gust(double t, double D) {
    return 22.0 * std::sin((KWN_TAU * t) / D + 0.4) + 7.0 * std::sin((KWN_TAU * 2.0 * t) / D - 1.0);
}

static inline void kwn_draw_cherry_petal(int32_t *Cbuf, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double fd, double x, double y, double len, double ang, double flip, const int32_t *Cc, double a) {
    double fs = 0.3 + 0.7 * std::abs(flip);
    bool back = flip < -0.2;
    double c_ = std::cos(ang), s_ = std::sin(ang);
    double e = len + 1.0;
    int32_t f0 = back ? Cc[1] : Cc[2], f1 = back ? Cc[2] : Cc[3], f2 = back ? Cc[3] : Cc[4];
    int32_t tip = back ? Cc[3] : Cc[5];
    double ax = ptx + (x - e) * pfx, bx = ptx + (x + e) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + y - e), poy);
    int sy1 = std::min((int)std::ceil(pty + y + e), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) return;
    double al = a * fd;
    double inv_l = 1.0 / len, inv_lfs = 1.0 / (len * fs);
    for (int sy = sy0; sy <= sy1; ++sy) {
        double dy = ((double)sy + 0.5 - pty) - y;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double dx = (((double)sx + 0.5 - ptx) * pfx) - x;
            double u = (dx * c_ + dy * s_) * inv_l;
            if (u < -1.0 || u > 1.0) continue;
            double v = (-dx * s_ + dy * c_) * inv_lfs;
            double hw = 0.55 * std::sqrt(1.0 - u * u) * (1.0 + 0.35 * u);
            if (std::abs(v) > hw || (u > 0.7 && std::abs(v) < 0.12)) continue;
            int32_t col = (u > 0.45 && v < 0.1) ? tip : (u < -0.45 ? f0 : (v < 0.0 ? f2 : f1));
            kwn_put_screen(Cbuf, pw, ph, pox, poy, sx, sy, col, al);
        }
    }
}

static void fn_weather_cherry_pass(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *Cc = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int64_t S = (int64_t)pi[4];
    int mode = pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], D = pf[6], FLOOR = pf[7];

    if (mode == 2) {
        for (int i = 0; i < 46; ++i) {
            double x = -164.0 + h3(S, i, 71) * 328.0;
            double y = FLOOR + std::floor(h3(S, i, 72) * 3.0) * 2.0;
            double len = 2.6 + h3(S, i, 73);
            double ang = (h3(S, i, 74) - 0.5) * 1.2;
            kwn_draw_cherry_petal(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, len, ang, 0.5, Cc, 1.0);
        }
        ret_int(r_ret, -1);
        return;
    }

    int near = mode == 1 ? 1 : 0;
    int n = near ? 54 : 90;
    int64_t sd = S * 7 + near;
    double td = t / D;
    int ly_min = ph, ly_max = -1;
    for (int i = 0; i < n; ++i) {
        int m = (int)std::floor(h3(sd, i, 72) * 2.0) + 1;
        double s = td * (double)m + h3(sd, i, 71);
        int64_t k = (int64_t)std::floor(s);
        double u = s - (double)k;
        int64_t j = kwn_imod(k, m);
        double dur = D / (double)m;
        double tf = dur * 0.84;
        double a = std::min(u * dur, tf);
        double rest = u * dur - tf;
        double born = t - u * dur;
        double x0 = -200.0 + h4(sd, i, j, 1) * 330.0;
        double y0 = -184.0;
        double vy = (FLOOR + (near ? 2.0 : 0.0) - y0) / tf;
        double vx = 9.0 + h4(sd, i, j, 2) * 10.0;
        double rho = (near ? 3.0 : 2.0) + h4(sd, i, j, 3) * 3.0;
        double w = 2.2 + h4(sd, i, j, 4) * 2.8;
        double phv = h4(sd, i, j, 5) * KWN_TAU;
        double gk = near ? 1.0 : 0.6;
        double len = (near ? 3.6 : 2.6) + h4(sd, i, j, 6) * 1.1;
        double gborn = kwn_cb_gust(born, D);
        if (rest > 0.0) {
            double fade = 1.0 - rest / (dur - tf);
            if (fade > 0.15) {
                double px = x0 + vx * tf + (kwn_cb_gust(born + tf, D) - gborn) * gk + rho * std::cos(w * tf + phv);
                double py = y0 + vy * tf + rho * 0.6 * std::sin(w * tf + phv);
                double ang = (h4(sd, i, j, 7) - 0.5) * 1.2;
                kwn_draw_cherry_petal(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, px, py, len * (0.35 + 0.65 * fade), ang, 0.5, Cc, 1.0);
            }
            continue;
        }
        double px = x0 + vx * a + (kwn_cb_gust(born + a, D) - gborn) * gk + rho * std::cos(w * a + phv);
        double py = y0 + vy * a + rho * 0.6 * std::sin(w * a + phv);
        double flip = std::cos(h4(sd, i, j, 8) * KWN_TAU + a * (3.0 + h4(sd, i, j, 9) * 5.0));
        double ang = h4(sd, i, j, 10) * KWN_TAU + a * (h4(sd, i, j, 11) - 0.5) * 3.0;
        kwn_draw_cherry_petal(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, px, py, len, ang, flip, Cc, 1.0);
        if (flip > 0.9) {
            double g = (flip - 0.9) / 0.1;
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, px, py - 1.0, KWN_WHITE, 1.0);
            sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, px, py, near ? 7.0 : 5.0, Cc[4], (near ? 0.32 : 0.22) * g, ly_min, ly_max);
        }
    }
    if (near) {
        int64_t sd31 = S * 31;
        double gt = kwn_cb_gust(t, D);
        constexpr int32_t CENTER_COL = (int32_t)0xFF8AE0FFu;
        for (int i = 0; i < 7; ++i) {
            double s = td + h3(sd31, i, 71);
            double u = s - std::floor(s);
            if (u > 0.9) continue;
            double y = -190.0 + (FLOOR + 2.0 + 190.0) * std::min(1.0, u / 0.9);
            double born = t - u * D;
            double x = -190.0 + h3(sd31, i, 1) * 330.0 + 14.0 * u * D * 0.1 + (gt - kwn_cb_gust(born, D)) + 6.0 * std::sin(u * KWN_TAU * 2.0 + h3(sd31, i, 2) * 6.0);
            double rot = h3(sd31, i, 3) * KWN_TAU + u * D * (h3(sd31, i, 4) - 0.5) * 2.0;
            double r = 3.6 + h3(sd31, i, 5) * 1.2;
            for (int p = 0; p < 5; ++p) {
                double an = rot + ((double)p * KWN_TAU) / 5.0;
                kwn_draw_cherry_petal(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x + std::cos(an) * r * 0.75, y + std::sin(an) * r * 0.75, r * 0.7, an, 1.0, Cc, 1.0);
            }
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, CENTER_COL, 1.0);
            sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 8.0, Cc[4], 0.2, ly_min, ly_max);
        }
    }
    ret_int(r_ret, kwn_pack_span(ly_min, ly_max));
}

// =========================================================================
// 34. weather_aurora_stars(C, L, lx0, lx1, U_pal, pi, pf) -> span
// pi: [pw, ph, pox, poy, S]
// pf: [ptx, pty, pfx, fd, lk, t, D]
// =========================================================================
static void fn_weather_aurora_stars(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *U = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int64_t S = (int64_t)pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], D = pf[6];
    int32_t col_a = color_mix((uint32_t)U[3], (uint32_t)KWN_WHITE, 0.2);
    int32_t col_b = color_mix((uint32_t)U[5], (uint32_t)KWN_WHITE, 0.5);
    int32_t col_sp = color_mix((uint32_t)U[5], (uint32_t)KWN_WHITE, 0.6);
    int ly_min = ph, ly_max = -1;

    for (int i = 0; i < 150; ++i) {
        double x = -160.0 + h3(S, i, 1) * 320.0;
        double y = -180.0 + h3(S, i, 2) * 175.0;
        double r = h3(S, i, 3);
        int c = 1 + (int)std::floor(h3(S, i, 4) * 4.0);
        double tw = 0.5 + 0.5 * std::sin((KWN_TAU * (double)c * t) / D + h3(S, i, 5) * KWN_TAU);
        if (r < 0.6) {
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, col_a, 0.35 + 0.5 * tw);
        } else if (r < 0.95) {
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, r < 0.9 ? col_b : KWN_WHITE, 1.0);
            sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x + 0.5, y + 0.5, 3.0, U[5], 0.25 * tw, ly_min, ly_max);
        } else {
            kwn_sparkle_unrot(Cbuf, Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, x, y, 1.0 + jround(tw * 2.0), col_sp, U[4], 0.35 * tw, ly_min, ly_max);
        }
    }
    ret_int(r_ret, kwn_pack_span(ly_min, ly_max));
}

// =========================================================================
// 35. weather_aurora_rays(C, rays_f64, pi, pf)
// rays_f64: [x, hem, h, k] * nr
// pi: [pw, ph, pox, poy, nr, g5, gm5, u5, g6]
// pf: [ptx, pty, pfx, fd]
// =========================================================================
static void fn_weather_aurora_rays(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const double *rays = arg_pf64_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], nr = pi[4];
    int32_t g5 = pi[5], gm5 = pi[6], u5 = pi[7], g6 = pi[8];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    for (int i = 0; i < nr; ++i) {
        double rx = rays[i * 4 + 0], hem = rays[i * 4 + 1], rh = rays[i * 4 + 2], rk = rays[i * 4 + 3];
        int n2 = (int)jround(rh);
        if (n2 > 1) {
            double inv_n2 = 1.0 / (double)n2;
            for (int j = 1; j < n2; ++j) {
                double u = (double)j * inv_n2;
                int32_t col = u < 0.35 ? g5 : (u < 0.6 ? gm5 : u5);
                sp_blend_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, rx, hem - (double)j, col, rk * std::pow(1.0 - u, 1.3));
            }
        }
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, rx, hem, g6, 1.0);
    }
}

// =========================================================================
// Registration
// =========================================================================
static void register_kernels_water_nature(const StringNameBuf &cls) {
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "nature_tornado_crown", fn_nature_tornado_crown, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "nature_root_snare_root", fn_nature_root_snare_root, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PF64, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "nature_poison_cloud_heights", fn_nature_poison_cloud_heights, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "nature_poison_cloud_curls", fn_nature_poison_cloud_curls, 5, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "nature_poison_cloud_plume", fn_nature_poison_cloud_plume, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "nature_vine_whip_vine", fn_nature_vine_whip_vine, 5, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "nature_vine_whip_haze", fn_nature_vine_whip_haze, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "nature_toxic_puddle_pool", fn_nature_toxic_puddle_pool, 8, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64};
      reg_method(cls, "nature_toxic_puddle_ribbon", fn_nature_toxic_puddle_ribbon, 3, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "nature_toxic_puddle_bubble", fn_nature_toxic_puddle_bubble, 5, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "nature_leaf_storm_wind", fn_nature_leaf_storm_wind, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "nature_thorns_thorn", fn_nature_thorns_thorn, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PF64, T_PF64, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "water_waterfall_sheet_waves", fn_water_waterfall_sheet_waves, 5, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64, T_PF64, T_PI32, T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "water_waterfall_outcrop", fn_water_waterfall_outcrop, 9, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF64, T_PF64, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "water_waterfall_river", fn_water_waterfall_river, 6, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "water_waterfall_pool", fn_water_waterfall_pool, 8, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "water_waterfall_foam", fn_water_waterfall_foam, 8, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "water_ripples_surface", fn_water_ripples_surface, 5, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "water_wave_crash_body", fn_water_wave_crash_body, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "water_wave_crash_curl", fn_water_wave_crash_curl, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "water_water_orb_body", fn_water_water_orb_body, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "water_water_jet_stream", fn_water_water_jet_stream, 7, a, true, T_I); }
    { const VT a[] = {T_PF64, T_PI32, T_PF64};
      reg_method(cls, "water_whirlpool_geometry", fn_water_whirlpool_geometry, 3, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64};
      reg_method(cls, "weather_bg_grad", fn_weather_bg_grad, 3, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "weather_blizzard_streaks", fn_weather_blizzard_streaks, 6, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "weather_blizzard_ground", fn_weather_blizzard_ground, 10, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "weather_fireflies_pass", fn_weather_fireflies_pass, 8, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "weather_rain_layer", fn_weather_rain_layer, 9, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "weather_snow_layer", fn_weather_snow_layer, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "weather_storm_rain", fn_weather_storm_rain, 5, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "weather_storm_sky_sheet", fn_weather_storm_sky_sheet, 5, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "weather_falling_leaves_pass", fn_weather_falling_leaves_pass, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "weather_cherry_pass", fn_weather_cherry_pass, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "weather_aurora_stars", fn_weather_aurora_stars, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "weather_aurora_rays", fn_weather_aurora_rays, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
}
