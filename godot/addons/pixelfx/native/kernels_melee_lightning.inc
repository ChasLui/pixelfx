// Slice 2 native kernels: melee/*, lightning/*, projectiles/*

static constexpr double KML_PI = 3.14159265358979323846;
static constexpr double KML_TAU = 6.28318530717958647692;

static inline double kml_clamp01(double x) {
    return x < 0.0 ? 0.0 : (x > 1.0 ? 1.0 : x);
}

static inline int kml_clampi(int x, int lo, int hi) {
    return x < lo ? lo : (x > hi ? hi : x);
}

static inline void kml_shade_bounds(double bx0, double by0, double bx1, double by1,
                                    int pw, int ph, int pox, int poy,
                                    double ptx, double pty, double pfx, double pcs, double psn,
                                    bool unrot, int &sx0, int &sx1, int &sy0, int &sy1) {
    if (unrot) {
        double ax = ptx + bx0 * pfx, bx = ptx + bx1 * pfx;
        sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
        sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
        sy0 = std::max((int)std::floor(pty + by0), poy);
        sy1 = std::min((int)std::ceil(pty + by1), poy + ph - 1);
    } else {
        double ax2 = 1e30, bx2 = -1e30, ay2 = 1e30, by2 = -1e30;
        for (int k = 0; k < 4; ++k) {
            double x = (k & 1) ? bx1 : bx0;
            double y = (k & 2) ? by1 : by0;
            double sx = ptx + x * pfx * pcs - y * psn;
            double sy = pty + x * pfx * psn + y * pcs;
            if (sx < ax2) ax2 = sx;
            if (sx > bx2) bx2 = sx;
            if (sy < ay2) ay2 = sy;
            if (sy > by2) by2 = sy;
        }
        sx0 = std::max((int)std::floor(ax2), pox);
        sx1 = std::min((int)std::ceil(bx2), pox + pw - 1);
        sy0 = std::max((int)std::floor(ay2), poy);
        sy1 = std::min((int)std::ceil(by2), poy + ph - 1);
    }
}

// =========================================================================
// 1. melee_spin_body_smear
// pf64: [cx, cy, R, sy, rot, a0, dir, k, U, w0, t_minus_lag, sw]
// =========================================================================
static void kml_fn_melee_spin_body_smear(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 16) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *ramp = arg_pi32_const(args[1]);
    int n_ramp = (int)arg_int(args[2]);
    int pw = (int)arg_int(args[3]), ph = (int)arg_int(args[4]);
    int pox = (int)arg_int(args[5]), poy = (int)arg_int(args[6]);
    double ptx = arg_float(args[7]), pty = arg_float(args[8]), pfx = arg_float(args[9]);
    double pcs = arg_float(args[10]), psn = arg_float(args[11]), fd = arg_float(args[12]);
    const double *pf = arg_pf64_const(args[13]);
    int half = (int)arg_int(args[14]);
    bool rim = arg_bool(args[15]);
    double scx = pf[0], scy = pf[1], sR = pf[2], ssy = pf[3], srot = pf[4];
    double sa0 = pf[5], sdir = pf[6], sk = pf[7];
    double U = pf[8], w0 = pf[9], t_mlag = pf[10], sw = pf[11];
    if (U < 0.005 || n_ramp <= 0 || pw <= 0 || ph <= 0) return;

    double c = std::cos(srot), n = std::sin(srot);
    double A = sR + 2.0;
    double Bn = A * ssy + sk * (w0 + 2.0);
    double hx = std::sqrt(A * c * (A * c) + Bn * n * (Bn * n)) + 1.0;
    double hy = std::sqrt(A * n * (A * n) + Bn * c * (Bn * c)) + 1.0;
    double r_in = sR - w0 - 1.0;
    double over = std::fabs(n) * A + sk * (w0 + 2.0) + 2.0;
    double bx0 = scx - hx, bx1 = scx + hx;
    double by0 = half > 0 ? scy - over : scy - hy;
    double by1 = half < 0 ? scy + over : scy + hy;

    bool unrot = (psn == 0.0 && pcs == 1.0);
    int sx0, sx1, sy0, sy1;
    kml_shade_bounds(bx0, by0, bx1, by1, pw, ph, pox, poy, ptx, pty, pfx, pcs, psn, unrot, sx0, sx1, sy0, sy1);
    if (sx0 > sx1 || sy0 > sy1) return;

    double inv_sy = 1.0 / ssy;
    double qa = ssy * ssy - sk * sk;
    double inv_2qa = sk != 0.0 ? (1.0 / (2.0 * qa)) : 0.0;
    double r_max = sR + 1.0;
    double inv_tau = 1.0 / KML_TAU;
    constexpr double inv_16 = 1.0 / 1.6;
    constexpr double inv_075 = 1.0 / 0.075;
    constexpr double inv_085 = 1.0 / 0.85;
    constexpr double inv_13 = 1.0 / 1.3;
    constexpr double inv_11 = 1.0 / 1.1;
    double rim_off = rim ? 0.4 : 1.4;
    double nm1_07 = (double)(n_ramp - 1) * 0.7;

    for (int sy = sy0; sy <= sy1; ++sy) {
        int row = (sy - poy) * pw - pox;
        int by = (sy & 3) << 2;
        double sdy = (double)sy + 0.5 - pty;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double x, y;
            if (unrot) {
                x = ((double)sx + 0.5 - ptx) * pfx;
                y = sdy;
            } else {
                double sdx = (double)sx + 0.5 - ptx;
                x = (sdx * pcs + sdy * psn) * pfx;
                y = -sdx * psn + sdy * pcs;
            }
            double pdx = x - scx, pdy = y - scy;
            double lx = pdx * c + pdy * n;
            double ly = -pdx * n + pdy * c;
            double r, a;
            if (sk == 0.0) {
                double q = ly * inv_sy;
                double r2 = lx * lx + q * q;
                if (r2 > r_max * r_max || (r_in > 0.0 && r2 < r_in * r_in)) continue;
                r = std::sqrt(r2);
                a = std::atan2(q, lx);
            } else {
                double m = ly + sk * sR;
                double qb = 2.0 * m * sk;
                double qc = lx * lx * ssy * ssy + m * m;
                r = (-qb + std::sqrt(qb * qb + 4.0 * qa * qc)) * inv_2qa;
                if (r > r_max || r < r_in) continue;
                a = std::atan2((m - sk * r) * inv_sy, lx);
            }
            if (half != 0 && (std::sin(a) < 0.0 ? -1 : 1) != half) continue;
            double u = std::fmod(sdir * (a - sa0), KML_TAU);
            if (u < 0.0) u += KML_TAU;
            if (u > U) continue;

            double fu = kml_clamp01(u * inv_tau);
            double passed = sw * (1.0 - std::pow(1.0 - fu, inv_16));
            double age = t_mlag - passed;
            double lead = U - u;
            double w = w0 * std::sqrt(kml_clamp01(lead * inv_085)) * (0.3 + 0.7 * std::exp(-age * inv_075)) * std::pow(kml_clamp01(u * inv_13), 0.7);
            if (w < 0.45) continue;
            double q = (sR - r) / w;
            if (q < 0.0 || q > 1.0) continue;
            int ci = (rim && q < 0.26 && age < 0.06) ? 0 : (int)jround(q * nm1_07 + age * 13.0 + rim_off);
            ci = kml_clampi(ci, 0, n_ramp - 1);
            int32_t col = ramp[n_ramp - 1 - ci];
            if (col == 0) continue;
            double al = std::min(1.0, u * inv_11 + 0.2) * fd;
            if (!(al < 1.0) || al > BAYER[by | (sx & 3)]) Cbuf[row + sx] = col;
        }
    }
}

// =========================================================================
// 2. melee_spin_flare_smear
// pf64: [cx, cy, R, sy, rot, a0, dir, k, th, f]
// =========================================================================
static void kml_fn_melee_spin_flare_smear(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 16) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *ramp = arg_pi32_const(args[1]);
    int n_ramp = (int)arg_int(args[2]);
    int pw = (int)arg_int(args[3]), ph = (int)arg_int(args[4]);
    int pox = (int)arg_int(args[5]), poy = (int)arg_int(args[6]);
    double ptx = arg_float(args[7]), pty = arg_float(args[8]), pfx = arg_float(args[9]);
    double pcs = arg_float(args[10]), psn = arg_float(args[11]), fd = arg_float(args[12]);
    const double *pf = arg_pf64_const(args[13]);
    int half = (int)arg_int(args[14]);
    int32_t white_c = (int32_t)arg_int(args[15]);
    double scx = pf[0], scy = pf[1], sR = pf[2], ssy = pf[3], srot = pf[4];
    double sa0 = pf[5], sdir = pf[6], sk = pf[7];
    double th = pf[8], f = pf[9];
    if (n_ramp < 6 || pw <= 0 || ph <= 0) return;

    double c = std::cos(srot), n = std::sin(srot);
    double A = sR + 2.0;
    double Bn = A * ssy + sk * (th + 2.0);
    double hx = std::sqrt(A * c * (A * c) + Bn * n * (Bn * n)) + 1.0;
    double hy = std::sqrt(A * n * (A * n) + Bn * c * (Bn * c)) + 1.0;
    double r_in = sR - th - 1.0;
    double over = std::fabs(n) * A + sk * (th + 2.0) + 2.0;
    double bx0 = scx - hx, bx1 = scx + hx;
    double by0 = half > 0 ? scy - over : scy - hy;
    double by1 = half < 0 ? scy + over : scy + hy;

    bool unrot = (psn == 0.0 && pcs == 1.0);
    int sx0, sx1, sy0, sy1;
    kml_shade_bounds(bx0, by0, bx1, by1, pw, ph, pox, poy, ptx, pty, pfx, pcs, psn, unrot, sx0, sx1, sy0, sy1);
    if (sx0 > sx1 || sy0 > sy1) return;

    double inv_sy = 1.0 / ssy;
    double qa = ssy * ssy - sk * sk;
    double inv_2qa = sk != 0.0 ? (1.0 / (2.0 * qa)) : 0.0;
    double r_max = sR + 1.0;
    double inv_th = 1.0 / th;
    bool early = f < 0.13;
    int step = early ? 6 : (f < 0.3 ? 5 : (f < 0.55 ? 4 : 3));
    int32_t col_hi = early ? white_c : ramp[step];
    int32_t col_lo = early ? ramp[5] : ramp[step - 1];
    double q_split = early ? 0.6 : 0.45;
    double al = (f < 0.4 ? 1.0 : 1.3 - f) * fd;
    bool opaque = !(al < 1.0);

    for (int sy = sy0; sy <= sy1; ++sy) {
        int row = (sy - poy) * pw - pox;
        int by = (sy & 3) << 2;
        double sdy = (double)sy + 0.5 - pty;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double x, y;
            if (unrot) {
                x = ((double)sx + 0.5 - ptx) * pfx;
                y = sdy;
            } else {
                double sdx = (double)sx + 0.5 - ptx;
                x = (sdx * pcs + sdy * psn) * pfx;
                y = -sdx * psn + sdy * pcs;
            }
            double pdx = x - scx, pdy = y - scy;
            double lx = pdx * c + pdy * n;
            double ly = -pdx * n + pdy * c;
            double r, a;
            if (sk == 0.0) {
                double q = ly * inv_sy;
                double r2 = lx * lx + q * q;
                if (r2 > r_max * r_max || (r_in > 0.0 && r2 < r_in * r_in)) continue;
                r = std::sqrt(r2);
                a = std::atan2(q, lx);
            } else {
                double m = ly + sk * sR;
                double qb = 2.0 * m * sk;
                double qc = lx * lx * ssy * ssy + m * m;
                r = (-qb + std::sqrt(qb * qb + 4.0 * qa * qc)) * inv_2qa;
                if (r > r_max || r < r_in) continue;
                a = std::atan2((m - sk * r) * inv_sy, lx);
            }
            if (half != 0 && (std::sin(a) < 0.0 ? -1 : 1) != half) continue;
            double u = std::fmod(sdir * (a - sa0), KML_TAU);
            if (u < 0.0) u += KML_TAU;
            if (u > KML_TAU) continue;
            double q = (sR - r) * inv_th;
            if (q < 0.0 || q > 1.0) continue;
            int32_t col = (q < q_split) ? col_hi : col_lo;
            if (col == 0) continue;
            if (opaque || al > BAYER[by | (sx & 3)]) Cbuf[row + sx] = col;
        }
    }
}

// =========================================================================
// 3. melee_spin_trace
// pf64: [cx, cy, R, sy, rot, a0, dir, k, r, k_val]
// =========================================================================
static void kml_fn_melee_spin_trace(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 12) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int pw = (int)arg_int(args[1]), ph = (int)arg_int(args[2]);
    int pox = (int)arg_int(args[3]), poy = (int)arg_int(args[4]);
    double ptx = arg_float(args[5]), pty = arg_float(args[6]), pfx = arg_float(args[7]), fd = arg_float(args[8]);
    const double *pf = arg_pf64_const(args[9]);
    int32_t col = (int32_t)arg_int(args[10]);
    int half = (int)arg_int(args[11]);
    double scx = pf[0], scy = pf[1], sR = pf[2], ssy = pf[3], srot = pf[4];
    double sa0 = pf[5], sdir = pf[6], sk = pf[7], r = pf[8], kval = pf[9];
    if (col == 0 || pw <= 0 || ph <= 0) return;

    double c = std::cos(srot), n = std::sin(srot);
    double du = 0.6 / std::max(4.0, r);
    double k_off = sk * (sR - r);
    double u = 0.0;
    while (u <= KML_TAU) {
        double g = sa0 + sdir * u;
        if (half == 0 || (std::sin(g) < 0.0 ? -1 : 1) == half) {
            double lx = std::cos(g) * r;
            double ly = std::sin(g) * r * ssy - k_off;
            double px = scx + lx * c - ly * n;
            double py = scy + lx * n + ly * c;
            double a = kml_clamp01(kval * 1.5 - h2((int64_t)std::floor(u * 30.0), 5) * 0.8) * 0.95;
            if (a > 0.0) put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, px, py, col, a);
        }
        u += du;
    }
}

// =========================================================================
// 4. melee_sword_crescent
// pf64: [cx, cy, R, sy, rot, ta, L, W, age]
// =========================================================================
static void kml_fn_melee_sword_crescent(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 14) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *ramp = arg_pi32_const(args[1]);
    int n_ramp = (int)arg_int(args[2]);
    int pw = (int)arg_int(args[3]), ph = (int)arg_int(args[4]);
    int pox = (int)arg_int(args[5]), poy = (int)arg_int(args[6]);
    double ptx = arg_float(args[7]), pty = arg_float(args[8]), pfx = arg_float(args[9]);
    double pcs = arg_float(args[10]), psn = arg_float(args[11]), fd = arg_float(args[12]);
    const double *pf = arg_pf64_const(args[13]);
    double scx = pf[0], scy = pf[1], sR = pf[2], ssy = pf[3], srot = pf[4];
    double ta = pf[5], L = pf[6], W = pf[7], age = pf[8];
    double span = std::fabs(L);
    if (span < 0.02 || W < 0.3 || n_ramp <= 0 || pw <= 0 || ph <= 0) return;

    double dir = (L > 0.0) ? 1.0 : ((L < 0.0) ? -1.0 : 0.0);
    double c = std::cos(srot), sn = std::sin(srot);
    double B = sR + 2.0;
    bool unrot = (psn == 0.0 && pcs == 1.0);
    int sx0, sx1, sy0, sy1;
    kml_shade_bounds(scx - B, scy - B, scx + B, scy + B, pw, ph, pox, poy, ptx, pty, pfx, pcs, psn, unrot, sx0, sx1, sy0, sy1);
    if (sx0 > sx1 || sy0 > sy1) return;

    double inv_sy = 1.0 / ssy;
    double inv_span = 1.0 / span;
    double r_max = sR + 0.5;
    double r_min = sR - W - 1.0;
    double r_max2 = r_max * r_max;
    double r_min2 = r_min > 0.0 ? r_min * r_min : -1.0;
    double nm1_075 = (double)(n_ramp - 1) * 0.75;
    double age_24_04 = age * 2.4 + 0.4;

    for (int sy = sy0; sy <= sy1; ++sy) {
        int row = (sy - poy) * pw - pox;
        int by = (sy & 3) << 2;
        double sdy = (double)sy + 0.5 - pty;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double x, y;
            if (unrot) {
                x = ((double)sx + 0.5 - ptx) * pfx;
                y = sdy;
            } else {
                double sdx = (double)sx + 0.5 - ptx;
                x = (sdx * pcs + sdy * psn) * pfx;
                y = -sdx * psn + sdy * pcs;
            }
            double dx = x - scx, dy = y - scy;
            double lx = dx * c + dy * sn;
            double ly = (-dx * sn + dy * c) * inv_sy;
            double r2 = lx * lx + ly * ly;
            if (r2 > r_max2 || r2 < r_min2) continue;
            double r = std::sqrt(r2);
            double u = std::fmod(dir * (std::atan2(ly, lx) - ta), KML_TAU);
            if (u < 0.0) u += KML_TAU;
            if (u > span) continue;
            double v = u * inv_span;
            double w = W * std::pow(std::sin(KML_PI * std::pow(v, 2.2)), 0.6);
            if (w < 0.35) continue;
            double q = (sR - r) / w;
            if (q < 0.0 || q > 1.0) continue;
            int ci = (q < 0.22 && age < 0.5) ? 0 : (int)jround(q * nm1_075 + age_24_04 - v * 0.8);
            ci = kml_clampi(ci, 0, n_ramp - 1);
            int32_t col = ramp[n_ramp - 1 - ci];
            if (col == 0) continue;
            double al = std::min(1.0, v * 2.5) * fd;
            if (!(al < 1.0) || al > BAYER[by | (sx & 3)]) Cbuf[row + sx] = col;
        }
    }
}

// =========================================================================
// 5. melee_star(C, sp_a, sp_len, sp_w, n_sp, pi32, pf64)
// pi32: [pw, ph, pox, poy, core, body, inner, rim]
// pf64: [ptx, pty, pfx, fd, x, y, sc, th]
// =========================================================================
static void kml_fn_melee_star(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const double *sp_a = arg_pf64_const(args[1]);
    const double *sp_len = arg_pf64_const(args[2]);
    const double *sp_w = arg_pf64_const(args[3]);
    int n_sp = (int)arg_int(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int32_t core = pi[4], body = pi[5], inner = pi[6], rim = pi[7];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double x = pf[4], y = pf[5], sc = pf[6], th = pf[7];
    if (pw <= 0 || ph <= 0) return;

    for (int pass_i = 0; pass_i < 3; ++pass_i) {
        for (int si = 0; si < n_sp; ++si) {
            double ca = std::cos(sp_a[si]);
            double sa = std::sin(sp_a[si]);
            double L = sp_len[si] * sc;
            double sw = sp_w[si] * th;
            double inv_L = L > 0.0 ? (1.0 / L) : 0.0;
            for (double d = 0.0; d <= L; d += 0.5) {
                double hw0 = sw * (1.0 - d * inv_L) * std::min(1.0, 0.5 + d / 3.0);
                double hw = (pass_i == 0) ? (hw0 + 0.8) : ((pass_i == 1) ? hw0 : hw0 * 0.45);
                if (pass_i == 2 && d > L * 0.55) break;
                int32_t col = (pass_i == 0) ? rim : ((pass_i == 1) ? (d < L * 0.35 ? inner : body) : core);
                double bx = x + ca * d;
                double by = y + sa * d;
                for (double o = -hw; o <= hw; o += 0.5) {
                    put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, bx - sa * o, by + ca * o, col, 1.0);
                }
            }
        }
    }
    double r = 2.4 * sc * std::sqrt(th);
    sp_circle_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, r + 0.8, inner, 1.0);
    sp_circle_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, r, core, 1.0);
}

// =========================================================================
// Lightning scratch grid helpers (N=1024, HALF=512)
// =========================================================================
static constexpr int KML_LN = 1024;
static constexpr int KML_LHALF = 512;
static uint8_t kml_lgrid[KML_LN * KML_LN];
static std::vector<int32_t> kml_lhit;

static inline void kml_lmark(double x, double y, uint8_t lvl) {
    int X = (int)std::floor(x) + KML_LHALF;
    int Y = (int)std::floor(y) + KML_LHALF;
    if ((unsigned)X >= (unsigned)KML_LN || (unsigned)Y >= (unsigned)KML_LN) return;
    int idx = (Y << 10) | X;
    uint8_t v = kml_lgrid[idx];
    if (v == 0) kml_lhit.push_back(idx);
    if (lvl > v) kml_lgrid[idx] = lvl;
}

static inline void kml_lstamp(double x, double y, double r, uint8_t lvl) {
    if (r <= 0.5) {
        int X = (int)std::floor(x + 0.5) + KML_LHALF;
        int Y = (int)std::floor(y + 0.5) + KML_LHALF;
        if ((unsigned)X < (unsigned)KML_LN && (unsigned)Y < (unsigned)KML_LN) {
            int idx = (Y << 10) | X;
            uint8_t v = kml_lgrid[idx];
            if (v == 0) kml_lhit.push_back(idx);
            if (lvl > v) kml_lgrid[idx] = lvl;
        }
        return;
    }
    double r2 = r * r;
    int py_start = std::max(-KML_LHALF, (int)std::floor(y - r));
    int py_end = std::min(KML_LHALF - 1, (int)std::ceil(y + r));
    int px_min = std::max(-KML_LHALF, (int)std::floor(x - r));
    int px_max = std::min(KML_LHALF - 1, (int)std::ceil(x + r));
    for (int py = py_start; py <= py_end; ++py) {
        double dy = (double)py + 0.5 - y;
        double dy2 = dy * dy;
        if (dy2 > r2) continue;
        double hw = std::sqrt(r2 - dy2);
        int ex0 = std::max(px_min, (int)std::floor(x - hw - 1.0));
        int ex1 = std::min(px_max, (int)std::ceil(x + hw + 1.0));
        int row = ((py + KML_LHALF) << 10) + KML_LHALF;
        for (int px = ex0; px <= ex1; ++px) {
            double dx = (double)px + 0.5 - x;
            if (dx * dx + dy2 <= r2) {
                int idx = row + px;
                uint8_t v = kml_lgrid[idx];
                if (v == 0) kml_lhit.push_back(idx);
                if (lvl > v) kml_lgrid[idx] = lvl;
            }
        }
    }
}

static inline void kml_lflush(int32_t *Cbuf, int pw, int ph, int pox, int poy,
                              double ptx, double pty, double pfx, double fd,
                              const int32_t fcols[4], const double falphas[4]) {
    for (int32_t idx : kml_lhit) {
        uint8_t v = kml_lgrid[idx];
        kml_lgrid[idx] = 0;
        int32_t c = fcols[v - 1];
        if (c == 0) continue;
        double a = falphas[v - 1] * fd;
        if (!(a > 0.0)) continue;
        int x = (idx & 1023) - KML_LHALF;
        int y = (idx >> 10) - KML_LHALF;
        int sx = (int)std::floor(ptx + ((double)x + 0.5) * pfx);
        int sy = (int)std::floor(pty + (double)y + 0.5);
        if (a < 1.0 && a <= BAYER[((sy & 3) << 2) | (sx & 3)]) continue;
        int rx = sx - pox, ry = sy - poy;
        if ((unsigned)rx < (unsigned)pw && (unsigned)ry < (unsigned)ph) {
            Cbuf[ry * pw + rx] = c;
        }
    }
    kml_lhit.clear();
}

// =========================================================================
// 6. lightning_stroke(C, L, lx0, lx1, pts_xy, path_off, path_w, cols_i32, pi32, pf64) -> ly_span
// pi32: [pw, ph, pox, poy, n_paths, hero_flag, has_upTo, has_minY]
// pf64: [ptx, pty, pfx, fd, lk, k, s, light_k, core_r, a_val, upTo, minY]
// =========================================================================
static void kml_fn_lightning_stroke(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 10) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *pts_xy = arg_pf64_const(args[4]);
    const int32_t *path_off = arg_pi32_const(args[5]);
    const double *path_w = arg_pf64_const(args[6]);
    const int32_t *cols = arg_pi32_const(args[7]);
    const int32_t *pi = arg_pi32_const(args[8]);
    const double *pf = arg_pf64_const(args[9]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int n_paths = pi[4];
    bool hero = pi[5] != 0;
    bool has_upTo = pi[6] != 0;
    bool has_minY = pi[7] != 0;

    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double k = pf[5], s = pf[6], light_k = pf[7], core_r = pf[8], a_val = pf[9], upTo = pf[10], minY = pf[11];
    if (k <= 0.02 || n_paths <= 0 || pw <= 0 || ph <= 0) { ret_int(r_ret, -1); return; }

    int ly_min = ph, ly_max = -1;
    kml_lhit.clear();
    for (int qi = 0; qi < n_paths; ++qi) {
        double qw = path_w[qi];
        bool trunk = qw >= 1.0;
        if (!trunk && k < 0.5) continue;
        double rh = ((k > 0.6 ? 2.1 : 1.6) * (trunk ? 1.0 : 0.0) + (trunk ? 0.0 : 1.1)) * s;
        double rb = ((k > 0.6 ? 1.3 : 0.8) * (trunk ? 1.0 : 0.0) + (trunk ? 0.0 : 0.5)) * s;
        int off = path_off[qi * 2];
        int len = path_off[qi * 2 + 1];
        int n_pts = len;
        if (has_upTo && trunk) {
            n_pts = std::min(len, std::max(2, (int)std::ceil((double)len * upTo)));
        }
        uint8_t rb_lvl = trunk ? 3 : 2;
        bool do_core = trunk && k > 0.3;
        bool stamp_core = core_r != 0.0;
        for (int p_i = 0; p_i < n_pts - 1; ++p_i) {
            double ax = pts_xy[(off + p_i) * 2];
            double ay = pts_xy[(off + p_i) * 2 + 1];
            double bx = pts_xy[(off + p_i + 1) * 2];
            double by = pts_xy[(off + p_i + 1) * 2 + 1];
            double dx = bx - ax, dy = by - ay;
            double l = std::max(1.0, std::sqrt(dx * dx + dy * dy));
            double inv_l = 1.0 / l;
            for (double d = 0.0; d <= l; d += 0.5) {
                double x = ax + (dx * d) * inv_l;
                double y = ay + (dy * d) * inv_l;
                kml_lstamp(x, y, rh, 1);
                kml_lstamp(x, y, rb, rb_lvl);
                if (do_core) {
                    if (stamp_core) kml_lstamp(x, y, core_r, 4);
                    else kml_lmark(x, y, 4);
                }
            }
        }
        double gr = (trunk ? 14.0 : 7.0) * s;
        double gk = light_k * k * qw;
        for (int i = 0; i < n_pts - 1; i += 3) {
            double gx = pts_xy[(off + i) * 2];
            double gy = pts_xy[(off + i) * 2 + 1];
            if (!has_minY || gy > minY) {
                sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, gx, gy, gr, cols[4], gk, ly_min, ly_max);
            }
        }
    }
    int32_t fcols[4];
    if (hero) {
        fcols[0] = cols[3]; fcols[1] = cols[6]; fcols[2] = cols[7]; fcols[3] = cols[7];
    } else {
        fcols[0] = cols[2]; fcols[1] = cols[4]; fcols[2] = cols[5]; fcols[3] = cols[7];
    }
    double falphas[4] = { a_val, a_val, a_val, a_val };
    kml_lflush(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, fcols, falphas);
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// 7. lightning_crackle(C, L, lx0, lx1, pts_xy, path_off, path_w, cols_i32, pi32, pf64) -> ly_span
// pi32: [pw, ph, pox, poy, n_paths]
// pf64: [ptx, pty, pfx, fd, lk, k, glow_k, a_val]
// =========================================================================
static void kml_fn_lightning_crackle(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 10) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *pts_xy = arg_pf64_const(args[4]);
    const int32_t *path_off = arg_pi32_const(args[5]);
    const double *path_w = arg_pf64_const(args[6]);
    const int32_t *cols = arg_pi32_const(args[7]);
    const int32_t *pi = arg_pi32_const(args[8]);
    const double *pf = arg_pf64_const(args[9]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int n_paths = pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double k = pf[5], glow_k = pf[6], a_val = pf[7];
    if (k <= 0.02 || n_paths <= 0 || pw <= 0 || ph <= 0) { ret_int(r_ret, -1); return; }

    int ly_min = ph, ly_max = -1;
    kml_lhit.clear();
    for (int qi = 0; qi < n_paths; ++qi) {
        double qw = path_w[qi];
        bool thick = qw >= 1.0;
        int off = path_off[qi * 2];
        int len = path_off[qi * 2 + 1];
        bool do_cross = k > 0.45 && thick;
        bool do_side = k > 0.25 && (thick || qw > 0.4);
        uint8_t core_lvl = (thick && k > 0.3) ? 4 : 3;
        for (int p_i = 0; p_i < len - 1; ++p_i) {
            double ax = pts_xy[(off + p_i) * 2];
            double ay = pts_xy[(off + p_i) * 2 + 1];
            double bx = pts_xy[(off + p_i + 1) * 2];
            double by = pts_xy[(off + p_i + 1) * 2 + 1];
            double dx = bx - ax, dy = by - ay;
            double l = std::max(1.0, std::sqrt(dx * dx + dy * dy));
            double inv_l = 1.0 / l;
            for (double d = 0.0; d <= l; d += 0.5) {
                double x = ax + (dx * d) * inv_l;
                double y = ay + (dy * d) * inv_l;
                if (do_cross) {
                    kml_lmark(x + 1.5, y, 1);
                    kml_lmark(x - 1.5, y, 1);
                    kml_lmark(x, y + 1.5, 1);
                    kml_lmark(x, y - 1.5, 1);
                }
                if (do_side) {
                    kml_lmark(x + 1.0, y, 2);
                    kml_lmark(x, y + 1.0, 2);
                }
                kml_lmark(x, y, core_lvl);
            }
        }
        double gr = (thick ? 9.0 : 5.0) * (0.5 + k * 0.5);
        double gk = glow_k * k * qw;
        for (int i = 0; i < len - 1; i += 3) {
            double gx = pts_xy[(off + i) * 2];
            double gy = pts_xy[(off + i) * 2 + 1];
            sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, gx, gy, gr, cols[4], gk, ly_min, ly_max);
        }
    }
    int32_t fcols[4] = { cols[3], cols[5], cols[5], cols[7] };
    double falphas[4] = { std::min(1.0, (k - 0.45) * 1.6) * a_val, a_val, a_val, a_val };
    kml_lflush(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, fcols, falphas);
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// 8. lightning_scorch(C, L, lx0, lx1, fire_i32, pi32, pf64) -> ly_span
// pi32: [pw, ph, pox, poy, n_fire, soot, soot2]
// pf64: [ptx, pty, pfx, fd, lk, cx, cy, rx, ryv, T0, fade]
// =========================================================================
static void kml_fn_lightning_scorch(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *fire = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int n_fire = pi[4];
    int32_t soot = pi[5], soot2 = pi[6];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double cx = pf[5], cy = pf[6], rx = pf[7], ryv = pf[8], T0 = pf[9], fade = pf[10];
    if (fade <= 0.0 || n_fire <= 0 || pw <= 0 || ph <= 0) { ret_int(r_ret, -1); return; }

    int ly_min = ph, ly_max = -1;
    int y0 = (int)std::floor(cy);
    int y1 = (int)std::floor(cy + ryv);
    int x0 = (int)std::floor(cx - rx);
    int x1 = (int)std::ceil(cx + rx);
    double inv_rx = 1.0 / rx, inv_ry = 1.0 / ryv;
    int nm1 = n_fire - 1;
    for (int y = y0; y <= y1; ++y) {
        double dy = ((double)y + 0.5 - cy) * inv_ry;
        double dy2 = dy * dy;
        for (int x = x0; x <= x1; ++x) {
            double dx = ((double)x + 0.5 - cx) * inv_rx;
            double d = std::sqrt(dx * dx + dy2);
            if (d > 1.0) continue;
            double nn = h3(x, y, 41);
            double T = T0 * (1.25 - d) - nn * 0.35;
            if (T > 0.06) {
                int idx = std::min(nm1, (int)std::floor((1.0 - std::min(1.0, T)) * (double)nm1));
                int32_t c = fire[idx];
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, c, fade);
                if ((x & 3) == 0) {
                    sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)x + 0.5, (double)y, 6.0, c, 0.18 * T * fade, ly_min, ly_max);
                }
            } else {
                int32_t c = d < 0.5 ? soot : soot2;
                double a = (d < 0.95 - nn * 0.3 ? 1.0 : 1.0 - d) * fade;
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, c, a);
            }
        }
    }
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// 9. lightning_strike_cracks(C, L, lx0, lx1, xyd, br_meta, pal_i32, fire_i32, pi32, pf64) -> ly_span
// pi32: [pw, ph, pox, poy, n_br, n_fire, soot, soot2, white_c]
// pf64: [ptx, pty, pfx, fd, lk, reach, front, T0, fade, elec]
// =========================================================================
static void kml_fn_lightning_strike_cracks(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 10) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *xyd = arg_pf64_const(args[4]);
    const int32_t *br_meta = arg_pi32_const(args[5]);
    const int32_t *pal = arg_pi32_const(args[6]);
    const int32_t *fire = arg_pi32_const(args[7]);
    const int32_t *pi = arg_pi32_const(args[8]);
    const double *pf = arg_pf64_const(args[9]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int n_br = pi[4], n_fire = pi[5];
    int32_t soot = pi[6], soot2 = pi[7], white_c = pi[8];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double reach = pf[5], front = pf[6], T0 = pf[7], fade = pf[8], elec = pf[9];
    if (n_br <= 0 || n_fire <= 0 || pw <= 0 || ph <= 0) { ret_int(r_ret, -1); return; }

    int ly_min = ph, ly_max = -1;
    double inv_reach = 1.0 / reach;
    int nm1 = n_fire - 1;
    for (int bi = 0; bi < n_br; ++bi) {
        int off = br_meta[bi * 3];
        int len = br_meta[bi * 3 + 1];
        bool wide = br_meta[bi * 3 + 2] != 0;
        double w_mul = wide ? 1.0 : 0.8;
        for (int i = 0; i < len; ++i) {
            int base = (off + i) * 3;
            double x = xyd[base], y = xyd[base + 1], d = xyd[base + 2];
            if (d > front) break;
            double q = d * inv_reach;
            double n = h3((int64_t)jround(x * 2.0), (int64_t)jround(y * 2.0), 9);
            bool fresh = (d > front - 6.0) && (front < reach);
            double T = T0 * (1.15 - q) * w_mul - n * 0.25;
            int32_t c;
            if (fresh || (elec > 0.3 && n < 0.85)) {
                c = q < 0.5 ? white_c : pal[6];
            } else if (T > 0.06) {
                c = fire[std::min(nm1, (int)std::floor((1.0 - std::min(1.0, T)) * (double)nm1))];
            } else {
                c = soot2;
            }
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y + 1.0, soot, fade);
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, c, fade);
            if (wide && d < 9.0) {
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y + 2.0, soot, fade);
            }
            int jd = (int)jround(d);
            if ((fresh || elec > 0.3) && (jd & 3) == 0) {
                sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 7.0, pal[5], 0.4, ly_min, ly_max);
            } else if (T > 0.2 && (jd & 3) == 0) {
                sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 5.0, c, 0.2 * T, ly_min, ly_max);
            }
        }
    }
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// 10. lightning_plasma_ball(C, pal_i32, base_i32, pi32, pf64)
// pi32: [mode, pw, ph, pox, poy, white_c]
// pf64: [ptx, pty, pfx, fd, gx, gy, rg, pulse]
// mode 0: pedestal shade; mode 1: glass interior blend; mode 2: glass ring + arc
// =========================================================================
static void kml_fn_lightning_plasma_ball(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *PAL = arg_pi32_const(args[1]);
    const int32_t *BASE = arg_pi32_const(args[2]);
    const int32_t *pi = arg_pi32_const(args[3]);
    const double *pf = arg_pf64_const(args[4]);
    int mode = pi[0], pw = pi[1], ph = pi[2], pox = pi[3], poy = pi[4];
    int32_t white_c = pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double GX = pf[4], GY = pf[5], RG = pf[6], pulse = pf[7];
    if (pw <= 0 || ph <= 0) return;

    bool opaque = !(fd < 1.0);
    if (mode == 0) {
        int sx0, sx1, sy0, sy1;
        kml_shade_bounds(-18.0, -32.0, 18.0, 0.0, pw, ph, pox, poy, ptx, pty, pfx, 1.0, 0.0, true, sx0, sx1, sy0, sy1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            int row = (sy - poy) * pw - pox;
            int by = (sy & 3) << 2;
            double y = (double)sy + 0.5 - pty;
            double hw = y < -27.0 ? 7.0 : (y < -2.0 ? 9.0 + ((y + 27.0) / 25.0) * 6.0 : 16.0);
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                if (std::fabs(x) > hw) continue;
                double u = (x / hw + 1.0) * 0.5;
                int32_t col;
                if (y < -27.0) {
                    col = y < -30.0 ? (u < 0.6 ? PAL[4] : BASE[5]) : (u < 0.3 ? BASE[5] : (u < 0.75 ? BASE[3] : BASE[1]));
                } else if (y >= -2.0) {
                    col = y < -1.0 ? (u < 0.55 ? BASE[4] : BASE[2]) : BASE[1];
                } else {
                    int idx = u < 0.1 ? 2 : (u < 0.2 ? 3 : (u < 0.3 ? 5 : (u < 0.42 ? 4 : (u < 0.6 ? 3 : (u < 0.8 ? 2 : (u < 0.92 ? 1 : 0))))));
                    if (y < -24.0 && u < 0.5) col = color_mix((uint32_t)BASE[idx], (uint32_t)PAL[4], 0.3 * pulse);
                    else if (y > -5.0) col = BASE[idx > 0 ? idx - 1 : 0];
                    else col = BASE[idx];
                }
                if (col != 0 && (opaque || fd > BAYER[by | (sx & 3)])) Cbuf[row + sx] = col;
            }
        }
    } else if (mode == 1) {
        int sx0, sx1, sy0, sy1;
        kml_shade_bounds(GX - RG, GY - RG, GX + RG, GY + RG, pw, ph, pox, poy, ptx, pty, pfx, 1.0, 0.0, true, sx0, sx1, sy0, sy1);
        double inv_rg = 1.0 / RG;
        double r_lim = RG - 0.5;
        double r_lim2 = r_lim * r_lim;
        for (int sy = sy0; sy <= sy1; ++sy) {
            double y = (double)sy + 0.5 - pty;
            double dy = y - GY;
            double dy2 = dy * dy;
            if (dy2 >= r_lim2) continue;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                double dx = x - GX;
                double d2 = dx * dx + dy2;
                if (d2 >= r_lim2) continue;
                double d = std::sqrt(d2);
                double q = d * inv_rg;
                double q2 = q * q;
                double a = 0.22 + 0.4 * (q2 * q2);
                int32_t col = d > RG - 4.0 ? PAL[1] : PAL[0];
                sp_blend_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, col, a);
            }
        }
    } else if (mode == 2) {
        // Glass outer ring: r = RG + 0.6, wd = 1.1
        {
            double r = RG + 0.6, wd = 1.1;
            double r0 = std::max(0.0, r - wd);
            double rr = r * r, r02 = r0 * r0;
            int sx0, sx1, sy0, sy1;
            kml_shade_bounds(GX - r, GY - r, GX + r, GY + r, pw, ph, pox, poy, ptx, pty, pfx, 1.0, 0.0, true, sx0, sx1, sy0, sy1);
            double scx = ptx + GX * pfx;
            for (int sy = sy0; sy <= sy1; ++sy) {
                double dy = ((double)sy + 0.5 - pty) - GY;
                double dy2 = dy * dy;
                if (dy2 > rr) continue;
                double hw = std::sqrt(rr - dy2);
                int ex0 = std::max(sx0, (int)std::floor(scx - hw - 1.0));
                int ex1 = std::min(sx1, (int)std::ceil(scx + hw + 1.0));
                int row = (sy - poy) * pw - pox;
                int by = (sy & 3) << 2;
                int ix0 = 1, ix1 = 0;
                if (dy2 < r02) {
                    double iw = std::sqrt(r02 - dy2);
                    ix0 = (int)std::ceil(scx - iw + 1.0);
                    ix1 = (int)std::floor(scx + iw - 1.0);
                }
                for (int sx = ex0; sx <= ex1; ++sx) {
                    if (sx >= ix0 && sx <= ix1) continue;
                    double dx = ((double)sx + 0.5 - ptx) * pfx - GX;
                    double d2 = dx * dx + dy2;
                    if (d2 > rr || d2 < r02) continue;
                    double ang = std::atan2(dy, dx);
                    int32_t cc = (ang > 2.2 && ang < 3.3) ? PAL[5] : ((ang > 0.3 && ang < 1.3) ? PAL[4] : PAL[3]);
                    if (cc != 0 && (opaque || fd > BAYER[by | (sx & 3)])) Cbuf[row + sx] = cc;
                }
            }
        }
        // Highlight arc: r = RG - 1.6, wd = 1.3, a0 = 3.55, a1 = 4.55
        {
            double r = RG - 1.6, wd = 1.3, a0 = 3.55, a1 = 4.55;
            double span = a1 - a0;
            double rr = r * r, rmin = r - wd;
            int sx0, sx1, sy0, sy1;
            kml_shade_bounds(GX - r, GY - r, GX + r, GY + r, pw, ph, pox, poy, ptx, pty, pfx, 1.0, 0.0, true, sx0, sx1, sy0, sy1);
            for (int sy = sy0; sy <= sy1; ++sy) {
                int row = (sy - poy) * pw - pox;
                int by = (sy & 3) << 2;
                double dy = ((double)sy + 0.5 - pty) - GY;
                double dy2 = dy * dy;
                if (dy2 > rr) continue;
                for (int sx = sx0; sx <= sx1; ++sx) {
                    double dx = ((double)sx + 0.5 - ptx) * pfx - GX;
                    double d2 = dx * dx + dy2;
                    if (d2 > rr) continue;
                    double d = std::sqrt(d2);
                    if (d > r || d < rmin) continue;
                    double ang = std::atan2(dy, dx) - a0;
                    ang -= std::floor(ang / KML_TAU) * KML_TAU;
                    if (ang > span) continue;
                    double u = ang / span;
                    int32_t cc = (u > 0.25 && u < 0.7) ? white_c : PAL[6];
                    if (cc != 0 && (opaque || fd > BAYER[by | (sx & 3)])) Cbuf[row + sx] = cc;
                }
            }
        }
    }
}

// =========================================================================
// 11. lightning_tesla_coil(C, cu_i32, iron_i32, pal_i32, pi32, pf64)
// pi32: [pw, ph, pox, poy, n_cu]
// pf64: [ptx, pty, pfx, fd, ctop, cbot, lit0, lit1]
// =========================================================================
static void kml_fn_lightning_tesla_coil(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 6) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *Cu = arg_pi32_const(args[1]);
    const int32_t *IRON = arg_pi32_const(args[2]);
    const int32_t *PAL = arg_pi32_const(args[3]);
    const int32_t *pi = arg_pi32_const(args[4]);
    const double *pf = arg_pf64_const(args[5]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], n_cu = pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double ctop = pf[4], cbot = pf[5], lit0 = pf[6], lit1 = pf[7];
    if (pw <= 0 || ph <= 0 || n_cu <= 0) return;

    bool opaque = !(fd < 1.0);
    // Base shade (-14, -8, 14, 0)
    {
        int sx0, sx1, sy0, sy1;
        kml_shade_bounds(-14.0, -8.0, 14.0, 0.0, pw, ph, pox, poy, ptx, pty, pfx, 1.0, 0.0, true, sx0, sx1, sy0, sy1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            int row = (sy - poy) * pw - pox;
            int by = (sy & 3) << 2;
            double y = (double)sy + 0.5 - pty;
            if (y < -7.0) continue;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                if (x < -13.0 || x > 13.0) continue;
                int edge = x < -12.0 ? 2 : (x > 12.0 ? 0 : 1);
                int32_t col;
                if (y < -6.0) col = IRON[4];
                else if (y < -5.0) col = IRON[3];
                else if (y > -1.0) col = IRON[0];
                else col = IRON[(edge + 1 > 2) ? 2 : (edge + (y < -3.0 ? 1 : 0))];
                if (col != 0 && (opaque || fd > BAYER[by | (sx & 3)])) Cbuf[row + sx] = col;
            }
        }
    }
    put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, -10.0, -4.0, IRON[4], 1.0);
    put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, -10.0, -3.0, IRON[0], 1.0);
    put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, 10.0, -4.0, IRON[4], 1.0);
    put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, 10.0, -3.0, IRON[0], 1.0);

    auto draw_turn = [&](double y0, bool front) {
        double a = 0.0;
        while (a < KML_TAU) {
            double sa = std::sin(a);
            if ((sa >= 0.0) == front) {
                double ca = std::cos(a);
                double x = ca * 10.0;
                double yy = y0 + sa * 2.2;
                double l = 0.5 - 0.4 * ca + (front ? 0.25 : -0.2);
                int idx = (int)jround(l * (double)(n_cu - 1));
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, yy, Cu[kml_clampi(idx, 0, n_cu - 1)], 1.0);
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, yy + 1.0, Cu[kml_clampi(idx - 2, 0, n_cu - 1)], 1.0);
            }
            a += 0.04;
        }
    };
    draw_turn(-10.5, false);
    draw_turn(-13.5, false);

    // Coil shade (-6, ctop, 6, cbot)
    {
        int sx0, sx1, sy0, sy1;
        kml_shade_bounds(-6.0, ctop, 6.0, cbot, pw, ph, pox, poy, ptx, pty, pfx, 1.0, 0.0, true, sx0, sx1, sy0, sy1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            int row = (sy - poy) * pw - pox;
            int by = (sy & 3) << 2;
            double y = (double)sy + 0.5 - pty;
            bool wire = (((int)std::floor(y)) & 1) == 0;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                if (x < -5.0 || x > 5.0) continue;
                double u = (x + 5.5) / 11.0;
                double nx = u * 2.0 - 1.0;
                double l = 0.62 - 0.55 * nx - 0.35 * nx * nx + (std::fabs(nx + 0.35) < 0.12 ? 0.3 : 0.0);
                if (!wire) l -= 0.32;
                int32_t col = Cu[kml_clampi((int)jround(l * (double)(n_cu - 1)), 0, n_cu - 1)];
                if (wire && ((nx < -0.75 && lit0 > 0.25) || (nx > 0.75 && lit1 > 0.25))) {
                    col = nx < 0.0 ? (lit0 > 0.6 ? PAL[6] : PAL[4]) : (lit1 > 0.6 ? PAL[6] : PAL[4]);
                }
                if (col != 0 && (opaque || fd > BAYER[by | (sx & 3)])) Cbuf[row + sx] = col;
            }
        }
    }
    sp_line_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, -5.0, ctop - 1.0, 5.0, ctop - 1.0, IRON[3], 1.0);
    sp_line_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, -4.0, ctop - 2.0, 4.0, ctop - 2.0, IRON[2], 1.0);
    draw_turn(-10.5, true);
    draw_turn(-13.5, true);
}

// =========================================================================
// 12. lightning_electrified_jolt(C, pixels, pal_i32, pi32, pf64)
// pi32: [pw, ph, pox, poy, aw, ah]
// pf64: [ptx, pty, pfx, fd, ax, ay, lift]
// =========================================================================
static void kml_fn_lightning_electrified_jolt(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *pixels = arg_pi32_const(args[1]);
    const int32_t *PAL = arg_pi32_const(args[2]);
    const int32_t *pi = arg_pi32_const(args[3]);
    const double *pf = arg_pf64_const(args[4]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], aw = pi[4], ah = pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], ax = pf[4], ay = pf[5], lift = pf[6];
    if (pw <= 0 || ph <= 0 || aw <= 0 || ah <= 0) return;

    for (int y = 0; y < ah; ++y) {
        int row = y * aw;
        for (int x = 0; x < aw; ++x) {
            uint32_t c = (uint32_t)pixels[row + x];
            if (c == 0u) continue;
            double luma = (0.299 * (double)(c & 255u) + 0.587 * (double)((c >> 8) & 255u) + 0.114 * (double)((c >> 16) & 255u)) / 255.0;
            int ri = kml_clampi((int)jround(0.4 + luma * 6.0 + lift), 0, 6);
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, ax + (double)x, ay + (double)y, PAL[1 + ri], 1.0);
        }
    }
}

// =========================================================================
// 13. lightning_mask_edges(data, out_xy, pi32, pf64) -> count
// pi32: [mw, mh]
// pf64: [ax, ay]
// =========================================================================
static void kml_fn_lightning_mask_edges(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const uint8_t *data = arg_pba(args[0]);
    double *out_xy = arg_pf64(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);
    int mw = pi[0], mh = pi[1];
    double ax = pf[0], ay = pf[1];
    int cnt = 0;
    for (int y = 0; y < mh; ++y) {
        int row = y * mw;
        for (int x = 0; x < mw; ++x) {
            if (data[row + x] == 0) continue;
            bool edge = (x == 0 || y == 0 || x == mw - 1 || y == mh - 1);
            if (!edge) {
                edge = (data[row + x - 1] == 0 || data[row + x + 1] == 0 || data[row - mw + x] == 0 || data[row + mw + x] == 0);
            }
            if (edge) {
                out_xy[cnt * 2] = ax + (double)x + 0.5;
                out_xy[cnt * 2 + 1] = ay + (double)y + 0.5;
                ++cnt;
            }
        }
    }
    ret_int(r_ret, cnt);
}

// =========================================================================
// 14. projectiles_flash(C, lobes_pf64, n_lobes, cols_i32, pi32, pf64)
// lobes_pf64: 5 doubles per lobe [off, a, len, wid, core]
// cols_i32: [Cc0, Cc1, Cc2, Cc3]
// pi32: [pw, ph, pox, poy, seed]
// pf64: [ptx, pty, pfx, pcs, psn, fd, x, y, ang, ext]
// =========================================================================
static void kml_fn_projectiles_flash(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 6) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const double *lobes = arg_pf64_const(args[1]);
    int n_lobes = (int)arg_int(args[2]);
    const int32_t *Cc = arg_pi32_const(args[3]);
    const int32_t *pi = arg_pi32_const(args[4]);
    const double *pf = arg_pf64_const(args[5]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int64_t seed = (int64_t)pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], pcs = pf[3], psn = pf[4], fd = pf[5];
    double fx0 = pf[6], fy0 = pf[7], ang = pf[8], ext = pf[9];
    if (pw <= 0 || ph <= 0 || n_lobes <= 0) return;

    bool unrot = (psn == 0.0 && pcs == 1.0);
    int sx0, sx1, sy0, sy1;
    kml_shade_bounds(fx0 - ext, fy0 - ext, fx0 + ext, fy0 + ext, pw, ph, pox, poy, ptx, pty, pfx, pcs, psn, unrot, sx0, sx1, sy0, sy1);
    if (sx0 > sx1 || sy0 > sy1) return;

    struct Lobe { double off, ca, sa, len, inv_len, wid, core_len; };
    std::vector<Lobe> lb((size_t)n_lobes);
    for (int i = 0; i < n_lobes; ++i) {
        double off = lobes[i * 5 + 0];
        double la = lobes[i * 5 + 1];
        double len = lobes[i * 5 + 2];
        double wid = lobes[i * 5 + 3];
        double core = lobes[i * 5 + 4];
        lb[(size_t)i] = { off, std::cos(la), std::sin(la), len, 1.0 / len, wid, len * core };
    }

    double c = std::cos(ang), s = std::sin(ang);
    double noise_amp = 0.5 * std::min(1.0, ext / 14.0);
    bool opaque = !(fd < 1.0);

    for (int sy = sy0; sy <= sy1; ++sy) {
        int row = (sy - poy) * pw - pox;
        int by = (sy & 3) << 2;
        double sdy = (double)sy + 0.5 - pty;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double px, py;
            if (unrot) {
                px = ((double)sx + 0.5 - ptx) * pfx;
                py = sdy;
            } else {
                double sdx = (double)sx + 0.5 - ptx;
                px = (sdx * pcs + sdy * psn) * pfx;
                py = -sdx * psn + sdy * pcs;
            }
            double dx = px - fx0, dy = py - fy0;
            double along = dx * c + dy * s;
            double across = -dx * s + dy * c;
            double m = -9.0;
            bool hot = false, warm = false;
            for (int i = 0; i < n_lobes; ++i) {
                const Lobe &l = lb[(size_t)i];
                double ao = along - l.off;
                double lu = ao * l.ca + across * l.sa;
                if (lu < -1.5 || lu > l.len + 1.0) continue;
                double lv = -ao * l.sa + across * l.ca;
                double alv = std::fabs(lv);
                double u = lu > 0.0 ? lu : 0.0;
                double k = u * l.inv_len;
                double omk = 1.0 - k;
                double rad = l.wid * (omk > 0.0 ? std::pow(omk, 0.8) : 0.0) * std::min(1.0, 0.45 + k * 3.0);
                double mm = rad - alv;
                if (mm > m) m = mm;
                if (lu < l.core_len && alv <= rad * 0.5) hot = true;
                if (mm > rad * 0.4) warm = true;
            }
            double dm = 1.6 - std::sqrt((along - 0.5) * (along - 0.5) + across * across);
            if (dm > m) m = dm;
            if (dm > 0.6) hot = true;
            m += (h2((int64_t)std::floor(px) * 73 + (int64_t)std::floor(py) * 151, seed) - 0.5) * noise_amp;
            if (m < -0.85) continue;
            int32_t col = m < 0.0 ? Cc[3] : (hot ? Cc[0] : (warm ? Cc[1] : Cc[2]));
            if (col != 0 && (opaque || fd > BAYER[by | (sx & 3)])) Cbuf[row + sx] = col;
        }
    }
}

// =========================================================================
// 15. projectiles_plasma_shot(C, bx, by, b4r2, bh, bc2r2, bn, cc_i32, pi32, pf64)
// pi32: [pw, ph, pox, poy]
// pf64: [ptx, pty, pfx, pcs, psn, fd, R]
// =========================================================================
static void kml_fn_projectiles_plasma_shot(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 10) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const double *bx_a = arg_pf64_const(args[1]);
    const double *by_a = arg_pf64_const(args[2]);
    const double *b4r2 = arg_pf64_const(args[3]);
    const double *bh_a = arg_pf64_const(args[4]);
    const double *bc2r2 = arg_pf64_const(args[5]);
    int bn = (int)arg_int(args[6]);
    const int32_t *Cc = arg_pi32_const(args[7]);
    const int32_t *pi = arg_pi32_const(args[8]);
    const double *pf = arg_pf64_const(args[9]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], pcs = pf[3], psn = pf[4], fd = pf[5], R = pf[6];
    if (pw <= 0 || ph <= 0 || bn <= 0) return;

    double x0_l = -R * 2.6 - 60.0, x1_l = R * 1.6;
    double y0_l = -R * 2.0 - 8.0, y1_l = R * 2.0 + 8.0;
    bool unrot = (psn == 0.0 && pcs == 1.0);
    int sx0, sx1, sy0, sy1;
    kml_shade_bounds(x0_l, y0_l, x1_l, y1_l, pw, ph, pox, poy, ptx, pty, pfx, pcs, psn, unrot, sx0, sx1, sy0, sy1);
    if (sx0 > sx1 || sy0 > sy1) return;

    double r03 = R * 0.3;
    bool opaque = !(fd < 1.0);
    std::vector<double> dy2_a((size_t)bn);

    for (int sy = sy0; sy <= sy1; ++sy) {
        int row = (sy - poy) * pw - pox;
        int by = (sy & 3) << 2;
        double sdy = (double)sy + 0.5 - pty;
        if (unrot) {
            for (int bi = 0; bi < bn; ++bi) {
                double ddy = sdy - by_a[bi];
                dy2_a[(size_t)bi] = ddy * ddy;
            }
        }
        for (int sx = sx0; sx <= sx1; ++sx) {
            double px, py;
            if (unrot) {
                px = ((double)sx + 0.5 - ptx) * pfx;
                py = sdy;
            } else {
                double sdx = (double)sx + 0.5 - ptx;
                px = (sdx * pcs + sdy * psn) * pfx;
                py = -sdx * psn + sdy * pcs;
            }
            double f = 0.0, heat = 0.0, hh = 0.0;
            for (int bi = 0; bi < bn; ++bi) {
                double ddx = px - bx_a[bi];
                double d2;
                if (unrot) {
                    d2 = ddx * ddx + dy2_a[(size_t)bi];
                } else {
                    double ddy = py - by_a[bi];
                    d2 = ddx * ddx + ddy * ddy;
                }
                double r4 = b4r2[bi];
                if (d2 < r4) {
                    double oq = 1.0 - d2 / r4;
                    double cc = (oq * oq) / 0.5625;
                    f += cc;
                    heat += cc * bh_a[bi];
                }
                double c2 = bc2r2[bi];
                if (c2 != 0.0) hh += c2 / (d2 + 0.3);
            }
            if (f < 1.0) continue;
            if (!opaque && fd <= BAYER[by | (sx & 3)]) continue;
            int lvl = hh > 10.0 ? 7 : (hh > 4.6 ? 6 : (hh > 2.2 ? 5 : (f > 1.4 ? 4 : 3)));
            int cap = (int)std::floor(2.0 + (heat / f) * 5.4 + 0.5);
            int hot_lvl = (px > r03 && lvl < 5) ? lvl + 1 : lvl;
            int ci = hot_lvl < cap ? hot_lvl : cap;
            Cbuf[row + sx] = Cc[ci < 2 ? 2 : ci];
        }
    }
}

// =========================================================================
// 16. projectiles_rocket_jet(C, f_i32, dia_pf64, pi32, pf64)
// pi32: [pw, ph, pox, poy, fr]
// pf64: [ptx, pty, pfx, fd, x0, y0, J, wob]
// =========================================================================
static void kml_fn_projectiles_rocket_jet(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *F = arg_pi32_const(args[1]);
    const double *dia = arg_pf64_const(args[2]);
    const int32_t *pi = arg_pi32_const(args[3]);
    const double *pf = arg_pf64_const(args[4]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int64_t fr = (int64_t)pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double x0 = pf[4], y0 = pf[5], J = pf[6], wob = pf[7];
    if (pw <= 0 || ph <= 0 || J <= 0.0) return;

    int sx0, sx1, sy0, sy1;
    kml_shade_bounds(x0 - J - 2.0, y0 - 6.0, x0, y0 + 6.0, pw, ph, pox, poy, ptx, pty, pfx, 1.0, 0.0, true, sx0, sx1, sy0, sy1);
    if (sx0 > sx1 || sy0 > sy1) return;

    bool opaque = !(fd < 1.0);
    double inv_J = 1.0 / J;
    double j72 = J * 0.72;
    for (int sy = sy0; sy <= sy1; ++sy) {
        int row = (sy - poy) * pw - pox;
        int by = (sy & 3) << 2;
        double y = (double)sy + 0.5 - pty;
        double ady = std::fabs(y - y0);
        int64_t iy131 = (int64_t)std::floor(y) * 131;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double x = ((double)sx + 0.5 - ptx) * pfx;
            double u = x0 - x;
            if (u < 0.0) continue;
            double q = u * inv_J;
            if (q > 1.05) continue;
            double qq = q < 1.0 ? q : 1.0;
            double w = (2.6 + 2.4 * std::pow(qq, 0.7)) * (1.0 - qq * qq) * wob;
            double m = w - ady + (h2((int64_t)std::floor(x) * 7 + iy131, fr) - 0.5) * 0.9 * std::min(1.0, 0.25 + q * 2.0);
            if (m < -0.5) continue;
            int32_t col;
            if (m < 0.5) {
                col = q < 0.45 ? F[3] : F[2];
            } else {
                bool hit_dia = false;
                col = 0;
                for (int i = 0; i < 4; ++i) {
                    if (dia[i] > j72) break;
                    double d = std::fabs(u - dia[i]) / (1.9 - (double)i * 0.15) + ady / (1.7 - (double)i * 0.25);
                    if (d < 1.0) {
                        col = (d < 0.55 && i < 3) ? F[8] : F[7];
                        hit_dia = true;
                        break;
                    }
                }
                if (!hit_dia) {
                    if (u < 1.6 && ady < 1.6) {
                        col = F[8];
                    } else {
                        double lvl = (1.0 - ady / std::max(0.6, w)) * (1.0 - std::pow(qq, 1.5));
                        col = lvl > 0.62 ? (u < 3.0 ? F[7] : F[5]) : (lvl > 0.38 ? F[5] : (lvl > 0.16 ? F[4] : F[3]));
                    }
                }
            }
            if (col != 0 && (opaque || fd > BAYER[by | (sx & 3)])) Cbuf[row + sx] = col;
        }
    }
}

static void register_kernels_melee_lightning(const StringNameBuf &cls) {
    { const VT a[] = {T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_PF64, T_I, T_B};
      reg_method(cls, "melee_spin_body_smear", kml_fn_melee_spin_body_smear, 16, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_PF64, T_I, T_I};
      reg_method(cls, "melee_spin_flare_smear", kml_fn_melee_spin_flare_smear, 16, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_PF64, T_I, T_I};
      reg_method(cls, "melee_spin_trace", kml_fn_melee_spin_trace, 12, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_PF64};
      reg_method(cls, "melee_sword_crescent", kml_fn_melee_sword_crescent, 14, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF64, T_PF64, T_PF64, T_I, T_PI32, T_PF64};
      reg_method(cls, "melee_star", kml_fn_melee_star, 7, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PF64, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "lightning_stroke", kml_fn_lightning_stroke, 10, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PF64, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "lightning_crackle", kml_fn_lightning_crackle, 10, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "lightning_scorch", kml_fn_lightning_scorch, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "lightning_strike_cracks", kml_fn_lightning_strike_cracks, 10, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "lightning_plasma_ball", kml_fn_lightning_plasma_ball, 5, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "lightning_tesla_coil", kml_fn_lightning_tesla_coil, 6, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "lightning_electrified_jolt", kml_fn_lightning_electrified_jolt, 5, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PBA, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "lightning_mask_edges", kml_fn_lightning_mask_edges, 4, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PF64, T_I, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "projectiles_flash", kml_fn_projectiles_flash, 6, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_I, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "projectiles_plasma_shot", kml_fn_projectiles_plasma_shot, 10, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "projectiles_rocket_jet", kml_fn_projectiles_rocket_jet, 5, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
}
