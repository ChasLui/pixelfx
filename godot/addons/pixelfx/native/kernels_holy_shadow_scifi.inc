// Slice 6 native kernels: holy/*, shadow/*, scifi/*, ice/*, status/*

static constexpr double khss_PI = 3.14159265358979323846;
static constexpr double khss_TAU = 6.28318530717958647692;
static constexpr int32_t khss_WHITE = (int32_t)0xFFFFFFFFu;

static inline double khss_clamp(double x, double a = 0.0, double b = 1.0) {
    return x < a ? a : (x > b ? b : x);
}

static inline double khss_lerp(double a, double b, double t) {
    return a + (b - a) * t;
}

static inline double khss_seg(double t, double t0, double t1) {
    return khss_clamp((t - t0) / (t1 - t0), 0.0, 1.0);
}

static inline double khss_smooth(double e0, double e1, double x) {
    double t = khss_seg(x, e0, e1);
    return t * t * (3.0 - 2.0 * t);
}

static inline double khss_fract(double x) {
    return x - std::floor(x);
}

static inline double khss_jmod(double x, double m) {
    double r = std::fmod(x, m);
    return std::fmod(r + m, m);
}

static inline double khss_fposmod(double x, double m) {
    double r = std::fmod(x, m);
    return r < 0.0 ? r + m : r;
}

static inline double khss_ease_outBack(double t, double s = 1.70158) {
    if (t <= 0.0) return 0.0;
    if (t >= 1.0) return 1.0;
    double u = t - 1.0;
    return 1.0 + (s + 1.0) * u * u * u + s * u * u;
}

static inline double khss_ease_inOutCubic(double t) {
    if (t < 0.5) return 4.0 * t * t * t;
    double u = -2.0 * t + 2.0;
    return 1.0 - u * u * u * 0.5;
}

static inline double khss_ease_inQuad(double t) {
    return t * t;
}

static inline double khss_ease_outCubic(double t) {
    double u = 1.0 - t;
    return 1.0 - u * u * u;
}

static inline double khss_ease_inCubic(double t) {
    return t * t * t;
}

static inline double khss_ease_outExpo(double t) {
    if (t >= 1.0) return 1.0;
    return 1.0 - std::pow(2.0, -10.0 * t);
}

static inline double khss_luma(uint32_t c) {
    return (0.299 * (double)(c & 255u) + 0.587 * (double)((c >> 8) & 255u) + 0.114 * (double)((c >> 16) & 255u)) / 255.0;
}

static inline int32_t khss_rgb(double r, double g, double b) {
    return (int32_t)(0xFF000000u | (((uint32_t)(int)b & 255u) << 16) | (((uint32_t)(int)g & 255u) << 8) | ((uint32_t)(int)r & 255u));
}

static inline double khss_tile_noise(double x, double y, int64_t ipx, int64_t ipy, int64_t iseed) {
    int64_t ix = (int64_t)std::floor(x);
    int64_t iy = (int64_t)std::floor(y);
    double fx = x - (double)ix;
    double fy = y - (double)iy;
    double ux = fx * fx * (3.0 - 2.0 * fx);
    double uy = fy * fy * (3.0 - 2.0 * fy);
    int64_t x0 = ipx != 0 ? (((ix % ipx) + ipx) % ipx) : ix;
    int64_t x1 = ipx != 0 ? ((((ix + 1) % ipx) + ipx) % ipx) : (ix + 1);
    int64_t y0 = ipy != 0 ? (((iy % ipy) + ipy) % ipy) : iy;
    int64_t y1 = ipy != 0 ? ((((iy + 1) % ipy) + ipy) % ipy) : (iy + 1);
    double a = h3(x0, y0, iseed);
    double b = h3(x1, y0, iseed);
    double c = h3(x0, y1, iseed);
    double d = h3(x1, y1, iseed);
    double ab = a + (b - a) * ux;
    double cd = c + (d - c) * ux;
    return (ab + (cd - ab) * uy) * 2.0 - 1.0;
}

static inline double khss_tile_fbm(double x, double y, double px, double py, int64_t seed, int octaves) {
    double s = 0.0, a = 0.5, n = 0.0, k = 1.0;
    for (int o = 0; o < octaves; ++o) {
        s += khss_tile_noise(x * k, y * k, (int64_t)(px * k), (int64_t)(py * k), seed + (int64_t)o * 101) * a;
        n += a;
        a *= 0.5;
        k *= 2.0;
    }
    return s / n;
}

static inline void khss_put_raw(int32_t *C, int pw, int ph, int pox, int poy, int sx, int sy, int32_t col, double al) {
    if (col == 0) return;
    if (al < 1.0 && al <= BAYER[((sy & 3) << 2) | (sx & 3)]) return;
    int rx = sx - pox, ry = sy - poy;
    if (rx >= 0 && ry >= 0 && rx < pw && ry < ph) C[ry * pw + rx] = col;
}

static inline void khss_blend_raw(int32_t *C, int pw, int ph, int pox, int poy, int sx, int sy, int32_t col, double al) {
    if (col == 0 || !(al > 0.004)) return;
    int rx = sx - pox, ry = sy - poy;
    if (rx < 0 || ry < 0 || rx >= pw || ry >= ph) return;
    uint32_t cu = (uint32_t)col;
    int32_t emp = (int32_t)((((uint32_t)(int)(al * 255.0) & 255u) << 24) | (cu & 0xFFFFFFu));
    blend_px_inline(C, ry * pw + rx, cu, (double)((cu >> 16) & 255u), (double)((cu >> 8) & 255u), (double)(cu & 255u), al, 1.0 - al, emp);
}

static inline void khss_add_raw(int32_t *L, int32_t *lx0, int32_t *lx1, int pw, int ph, int pox, int poy, int sx, int sy, int32_t col, double kk, int &ly_min, int &ly_max) {
    if (!(kk > 0.004)) return;
    int rx = sx - pox, ry = sy - poy;
    if (rx < 0 || ry < 0 || rx >= pw || ry >= ph) return;
    uint32_t cu = (uint32_t)col;
    add_light_px(L, ry * pw + rx, (double)(cu & 255u), (double)((cu >> 8) & 255u), (double)((cu >> 16) & 255u), kk, kk <= 1.0);
    if (rx < lx0[ry]) lx0[ry] = rx;
    if (rx > lx1[ry]) lx1[ry] = rx;
    if (ry < ly_min) ly_min = ry;
    if (ry > ly_max) ly_max = ry;
}

static inline void khss_light_unrot(int32_t *L, int32_t *lx0, int32_t *lx1, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double lk, double x, double y, int32_t col, double k, int &ly_min, int &ly_max) {
    double kk = k * lk;
    if (!(kk > 0.004)) return;
    int sx = (int)std::floor(ptx + (std::floor(x) + 0.5) * pfx);
    int sy = (int)std::floor(pty + std::floor(y) + 0.5);
    khss_add_raw(L, lx0, lx1, pw, ph, pox, poy, sx, sy, col, kk, ly_min, ly_max);
}

static inline void khss_glow_line_unrot(int32_t *L, int32_t *lx0, int32_t *lx1, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double lk, double x0, double y0, double x1, double y1, double r, int32_t col, double k, int &ly_min, int &ly_max) {
    double kfk = k * lk;
    if (r < 1.0 || !(k > 0.004) || !(kfk > 0.004)) return;
    double ax = ptx + x0 * pfx, ay = pty + y0;
    double bx = ptx + x1 * pfx, by = pty + y1;
    double dx = bx - ax, dy = by - ay;
    double L2 = dx * dx + dy * dy;
    if (L2 == 0.0) L2 = 1e-9;
    double r_lim = r * std::min(1.0, 1.0 - std::sqrt(0.004 / kfk) + 1e-5);
    int X0 = std::max((int)std::floor(std::min(ax, bx) - r_lim), pox);
    int X1 = std::min((int)std::ceil(std::max(ax, bx) + r_lim), pox + pw - 1);
    int Y0 = std::max((int)std::floor(std::min(ay, by) - r_lim), poy);
    int Y1 = std::min((int)std::ceil(std::max(ay, by) + r_lim), poy + ph - 1);
    if (X0 > X1 || Y0 > Y1) return;
    uint32_t cu = (uint32_t)col;
    double cr = (double)(cu & 255u), cg = (double)((cu >> 8) & 255u), cb = (double)((cu >> 16) & 255u);
    double rr_max = r_lim * r_lim;
    double inv_r = 1.0 / r;
    bool unit_k = kfk <= 1.0;
    bool has_dy = std::fabs(dy) > 1e-6;
    double inv_dy = has_dy ? (1.0 / dy) : 0.0;
    for (int sy = Y0; sy <= Y1; ++sy) {
        double py = (double)sy + 0.5;
        int ex0 = X0, ex1 = X1;
        if (has_dy) {
            double u0 = khss_clamp((py - r_lim - ay) * inv_dy, 0.0, 1.0);
            double u1 = khss_clamp((py + r_lim - ay) * inv_dy, 0.0, 1.0);
            double xa = ax + dx * u0, xb = ax + dx * u1;
            ex0 = std::max(X0, (int)std::floor(std::min(xa, xb) - r_lim - 1.0));
            ex1 = std::min(X1, (int)std::ceil(std::max(xa, xb) + r_lim + 1.0));
            if (ex0 > ex1) continue;
        }
        int ry = sy - poy;
        int row = ry * pw - pox;
        int rmin = pw, rmax = -1;
        double py_ay_dy = (py - ay) * dy;
        for (int sx = ex0; sx <= ex1; ++sx) {
            double pxv = (double)sx + 0.5;
            double u = ((pxv - ax) * dx + py_ay_dy) / L2;
            if (u < 0.0) u = 0.0;
            else if (u > 1.0) u = 1.0;
            double ddx = pxv - (ax + dx * u);
            double ddy = py - (ay + dy * u);
            double d2 = ddx * ddx + ddy * ddy;
            if (d2 >= rr_max) continue;
            double f = 1.0 - std::sqrt(d2) * inv_r;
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

static inline int64_t khss_pack_span(int ly_min, int ly_max) {
    return (ly_min <= ly_max) ? (int64_t)((ly_max << 16) | ly_min) : -1;
}

static inline void khss_shade_bounds(int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double x0, double y0, double x1, double y1, int &sx0, int &sx1, int &sy0, int &sy1) {
    double ax = ptx + x0 * pfx, bx = ptx + x1 * pfx;
    sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    sy0 = std::max((int)std::floor(pty + y0), poy);
    sy1 = std::min((int)std::ceil(pty + y1), poy + ph - 1);
}

// =========================================================================
// 1. khss_shadow_tendril(C, L, lx0, lx1, C8, pi, pf) -> span
// =========================================================================
static void fn_khss_shadow_tendril(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *C8 = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], has_whip = pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], Tx = pf[6], Ty = pf[7], TL = pf[8], TW = pf[9];
    double Tlean = pf[10], Tcurl = pf[11], Tlam = pf[12], Tom = pf[13], Tph = pf[14];
    double TA = pf[15], TH = pf[16], Tt0 = pf[17], Tt1 = pf[18], whip_t = pf[19], whip_a = pf[20];

    constexpr double SINK = 0.5, LX = -0.6, LY = -0.8;
    double e = khss_clamp((t - Tt0) / 0.2);
    double s1 = khss_clamp((t - Tt1) / SINK);
    if (e <= 0.0 || s1 >= 1.0) { ret_int(r_ret, -1); return; }

    double lift = 0.07 * std::sin(khss_PI * khss_clamp(s1 / 0.3));
    double down = khss_ease_inOutCubic(khss_clamp((s1 - 0.12) / 0.88));
    double rise = khss_ease_outBack(e, 1.8) * (1.0 + lift) * (1.0 - down);
    double hidden = (1.0 - rise) * TL;
    double writhe = TA * (0.25 + 0.75 * khss_smooth(Tt0 + 0.08, Tt0 + 0.5, t));
    double hook = (0.04 + TH * khss_ease_outBack(khss_clamp((t - Tt0 - 0.1) / 0.32), 2.5)) * (1.0 + 0.5 * s1) * (1.0 + 0.18 * std::sin(t * 2.3 + Tph));
    double lean = Tlean + 0.12 * std::sin(t * 1.6 + Tph);
    if (has_whip) {
        double wt = (t - whip_t) / 0.14;
        lean += whip_a * std::exp(-(wt * wt));
    }
    double th = -khss_PI * 0.5 + lean;
    double x = Tx - std::cos(th) * hidden;
    double y = Ty - std::sin(th) * hidden;
    int n = (int)std::ceil(TL / 0.5);

    struct Pt { double x, y, th, w, u, s; };
    std::vector<Pt> pts;
    pts.reserve((size_t)n + 1);
    for (int i = 0; i <= n; ++i) {
        double s = (double)i * 0.5;
        double u = s / TL;
        pts.push_back({x, y, th, TW * std::pow(1.0 - u, 0.75) + 0.45, u, s});
        th += 0.5 * (writhe * std::sin((s / Tlam) * khss_TAU - Tom * t + Tph) + Tcurl * hook * khss_smooth(0.58, 1.0, u));
        x += std::cos(th) * 0.5;
        y += std::sin(th) * 0.5;
    }

    double surf = Ty;
    int ly_min = ph, ly_max = -1;
    for (const auto &q : pts) {
        if (q.y > surf) continue;
        double nx = -std::sin(q.th), ny = std::cos(q.th);
        int ks = (nx * LX + ny * LY >= 0.0) ? 1 : -1;
        for (double v = -q.w; v <= q.w; v += 0.5) {
            double qx = q.x + nx * v, qy = q.y + ny * v;
            double u = (v / q.w) * (double)ks;
            if (qy <= surf) {
                int32_t col = u > 0.55 ? C8[2] : (u > -0.45 ? C8[1] : C8[0]);
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, qx, qy, col, 1.0);
            }
        }
    }
    double pulse = (t - Tt0) * 150.0;
    double slow = std::fmod((t - Tt0) * 55.0, TL * 1.8) - 4.0;
    for (const auto &q : pts) {
        if (q.y > surf) continue;
        double nx = -std::sin(q.th), ny = std::cos(q.th);
        double f = nx * LX + ny * LY;
        int ks = (f >= 0.0) ? 1 : -1;
        double lit = (double)ks * q.w;
        double x0 = q.x + nx * lit, y0 = q.y + ny * lit;
        double x1 = q.x - nx * lit, y1 = q.y - ny * lit;
        if (y1 <= surf) put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x1, y1, C8[3], 1.0);
        if (y0 <= surf) {
            double af = std::fabs(f);
            int32_t col = (af > 0.8 && q.u > 0.15) ? C8[7] : (q.u > 0.85 ? C8[6] : (af > 0.3 ? C8[6] : C8[5]));
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x0, y0, col, 1.0);
        }
        if (q.u > 0.62 && q.u < 0.93 && std::fmod(q.s, 3.0) < 0.5) {
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, q.x + nx * Tcurl * q.w * 0.45, q.y + ny * Tcurl * q.w * 0.45, C8[4], 1.0);
        }
        double dp = std::min(std::fabs(q.s - pulse), std::fabs(q.s - slow) * 1.6);
        if (dp < 2.5) {
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, q.x, q.y, dp < 1.0 ? C8[7] : C8[5], 1.0);
        }
    }
    const Pt &tip = pts.back();
    if (tip.y <= surf) {
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, tip.x, tip.y, khss_WHITE, 1.0);
        sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, tip.x, tip.y, 6.0, C8[6], 0.25, ly_min, ly_max);
    }
    for (int i = 0; i < (int)pts.size(); i += 8) {
        if (pts[i].y < surf) {
            sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, pts[i].x, pts[i].y, 9.0, C8[4], 0.1, ly_min, ly_max);
        }
    }
    int qi = std::min((int)pts.size() - 1, std::max(0, (int)jround(pulse * 2.0)));
    if (pulse < TL && pts[qi].y < surf) {
        sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, pts[qi].x, pts[qi].y, 10.0, C8[6], 0.45, ly_min, ly_max);
    }
    for (const auto &q : pts) {
        if (q.y <= surf) {
            double w = q.w + 1.5;
            sp_line_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, q.x - w, surf, q.x + w, surf, C8[5], 1.0);
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, q.x - w - 1.0, surf + 0.5, C8[3], 1.0);
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, q.x + w + 1.0, surf + 0.5, C8[3], 1.0);
            break;
        }
    }
    ret_int(r_ret, khss_pack_span(ly_min, ly_max));
}

// =========================================================================
// 2. khss_shadow_eclipse(C, L, lx0, lx1, C8, Q, st_f, pi, pf) -> span
// =========================================================================
static void fn_khss_shadow_eclipse(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 9) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *C8 = arg_pi32_const(args[4]);
    const int32_t *Q = arg_pi32_const(args[5]);
    const double *st_f = arg_pf64_const(args[6]);
    const int32_t *pi = arg_pi32_const(args[7]);
    const double *pf = arg_pf64_const(args[8]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], mode = pi[4], n_st = pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], moon_r = pf[6], D = pf[7], bead = pf[8];
    int ly_min = ph, ly_max = -1;

    if (mode == 0) {
        for (int i = 0; i < n_st; ++i) {
            double sa = st_f[i * 5 + 0], slen = st_f[i * 5 + 1], scurl = st_f[i * 5 + 2];
            double sk = st_f[i * 5 + 3], sph = st_f[i * 5 + 4];
            double Ls = slen * (1.0 + 0.18 * std::sin((khss_TAU * sk * t) / D + sph));
            for (double d = 4.0; d <= Ls; d += 0.5) {
                double u = d / Ls;
                double a = sa + scurl * d * d;
                double r = moon_r + 1.0 + d;
                double x = std::cos(a) * r, y = std::sin(a) * r;
                int32_t col = u < 0.3 ? Q[2] : (u < 0.65 ? Q[1] : C8[5]);
                double al = u < 0.75 ? 1.0 : (1.0 - u) * 4.0;
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, col, al);
            }
            double ca = std::cos(sa), sn_a = std::sin(sa);
            khss_glow_line_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, ca * (moon_r + 4.0), sn_a * (moon_r + 4.0), ca * (moon_r + Ls * 0.6), sn_a * (moon_r + Ls * 0.6), 3.0, Q[1], 0.12, ly_min, ly_max);
        }
    } else {
        double b = 1.0 + 0.08 * std::sin((khss_TAU * t) / D);
        double W = moon_r + 10.0;
        int sx0, sx1, sy0, sy1;
        khss_shade_bounds(pw, ph, pox, poy, ptx, pty, pfx, -W, -W, W, W, sx0, sx1, sy0, sy1);
        double r_hi = moon_r + 9.0 * b;
        double inv_9b = 1.0 / (9.0 * b);
        double tau_td = (khss_TAU * t) / D;
        for (int sy = sy0; sy <= sy1; ++sy) {
            double y = (double)sy + 0.5 - pty;
            int iy = (int)std::floor(y);
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                double r = std::sqrt(x * x + y * y);
                if (r < moon_r - 0.5 || r > r_hi) continue;
                double a = std::atan2(y, x);
                double e = (r - moon_r) * inv_9b;
                double streak = 0.55 + 0.3 * std::cos(a * 23.0 + std::sin(a * 5.0) * 2.0) + 0.15 * std::cos(a * 41.0 - tau_td);
                double I = std::pow(1.0 - e, 2.2) * streak * (0.75 + 0.4 * std::fabs(std::cos(a)));
                if (r < moon_r + 0.9) {
                    khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, Q[3], fd);
                    continue;
                }
                if (I < 0.1) continue;
                int32_t col = I > 0.72 ? Q[2] : (I > 0.42 ? Q[1] : (I > 0.22 ? C8[5] : C8[4]));
                khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, col, fd);
                if (I > 0.45 && ((((int)std::floor(x) + iy) & 1) == 0)) {
                    khss_add_raw(Lbuf, lx0, lx1, pw, ph, pox, poy, sx, sy, col, 0.2 * I * lk, ly_min, ly_max);
                }
            }
        }
        khss_shade_bounds(pw, ph, pox, poy, ptx, pty, pfx, -moon_r, -moon_r, moon_r, moon_r, sx0, sx1, sy0, sy1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double y = (double)sy + 0.5 - pty;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                double r = std::sqrt(x * x + y * y);
                if (r >= moon_r - 0.5) continue;
                int32_t col = (r > moon_r - 2.2 && x < -moon_r * 0.45) ? C8[1] : C8[0];
                khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, col, fd);
            }
        }
        double bx = std::cos(bead) * (moon_r + 0.4);
        double by = std::sin(bead) * (moon_r + 0.4);
        double k = 0.75 + 0.25 * std::sin((khss_TAU * 2.0 * t) / D + 1.0);
        double mr2 = (moon_r - 0.5) * (moon_r - 0.5);
        for (int i = 0; i < 8; ++i) {
            double a = ((double)i * khss_PI) * 0.25 + 0.12;
            double ln = ((i & 1) ? 7.0 : 22.0) * k * ((i == 1 || i == 5) ? 1.6 : 1.0);
            double ca = std::cos(a), sa = std::sin(a);
            for (double d = 1.0; d <= ln; d += 0.5) {
                double u = d / ln;
                double x = bx + ca * d, y = by + sa * d;
                if (x * x + y * y < mr2) break;
                int32_t col = u < 0.35 ? khss_WHITE : (u < 0.7 ? Q[2] : Q[1]);
                double al = u < 0.5 ? 1.0 : (1.0 - u) * 2.2;
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, col, al);
            }
        }
    }
    ret_int(r_ret, khss_pack_span(ly_min, ly_max));
}

// =========================================================================
// 3. khss_shadow_arm_hand(C, L, lx0, lx1, C8, pi, pf) -> span
// =========================================================================
static void fn_khss_shadow_arm_hand(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *C8 = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], Ax = pf[6], Ay = pf[7], AL = pf[8], AW = pf[9];
    double Alean = pf[10], Abend = pf[11], Acurve = pf[12], Acurl = pf[13];
    double At0 = pf[14], Atd = pf[15], Aph = pf[16];

    double e = khss_clamp((t - At0) / 0.22);
    double d_s = khss_clamp((t - Atd) / 0.34);
    if (e <= 0.0 || d_s >= 1.0) { ret_int(r_ret, -1); return; }

    double rise = khss_ease_outBack(e, 1.6) * (1.0 - khss_ease_inQuad(d_s));
    double hidden = (1.0 - rise) * AL;
    double shut = khss_ease_outBack(khss_clamp((t - At0 - 0.3) / 0.12), 2.2);
    double splay = khss_smooth(Atd, Atd + 0.12, t);
    double grip = shut * (1.0 - splay) - 0.35 * splay;
    double strain = (t > At0 + 0.5 && t < Atd) ? (std::sin(t * 47.0 + Aph) * 0.03) : 0.0;
    double elbow = Abend * (0.3 + 0.7 * grip) * (1.0 - d_s) + strain;
    double lean = Alean + 0.06 * std::sin(t * 2.2 + Aph) + d_s * Alean * 0.6;
    double th = -khss_PI * 0.5 + lean;
    double x = Ax - std::cos(th) * hidden;
    double y = Ay - std::sin(th) * hidden;
    int n = (int)std::ceil(AL / 0.5);
    double inv_denom = 1.0 / (0.07 * std::sqrt(khss_PI) * AL);

    struct Pt { double x, y, th, w; };
    std::vector<Pt> pts;
    pts.reserve((size_t)n + 1);
    for (int i = 0; i <= n; ++i) {
        double s = (double)i * 0.5;
        double u = s / AL;
        pts.push_back({x, y, th, AW * (1.0 - 0.5 * u) + 0.4});
        double eu = (u - 0.52) / 0.07;
        th += 0.5 * (elbow * std::exp(-(eu * eu)) * inv_denom + Acurve / AL);
        x += std::cos(th) * 0.5;
        y += std::sin(th) * 0.5;
    }

    constexpr double LX = -0.6, LY = -0.8;
    double surf = Ay;
    for (const auto &q : pts) {
        if (q.y > surf) continue;
        double nx = -std::sin(q.th), ny = std::cos(q.th);
        int ks = (nx * LX + ny * LY >= 0.0) ? 1 : -1;
        for (double v = -q.w; v <= q.w; v += 0.5) {
            double qx = q.x + nx * v, qy = q.y + ny * v;
            double u = (v / q.w) * (double)ks;
            if (qy <= surf) {
                int32_t col = u > 0.55 ? C8[2] : (u > -0.45 ? C8[1] : C8[0]);
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, qx, qy, col, 1.0);
            }
        }
    }
    for (const auto &q : pts) {
        if (q.y > surf) continue;
        double nx = -std::sin(q.th), ny = std::cos(q.th);
        double f = nx * LX + ny * LY;
        int ks = (f >= 0.0) ? 1 : -1;
        double l = (double)ks * q.w;
        if (q.y - ny * l <= surf) put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, q.x - nx * l, q.y - ny * l, C8[3], 1.0);
        if (q.y + ny * l <= surf) put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, q.x + nx * l, q.y + ny * l, std::fabs(f) > 0.8 ? C8[7] : C8[6], 1.0);
    }
    for (const auto &q : pts) {
        if (q.y <= surf) {
            sp_line_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, q.x - q.w - 1.5, surf, q.x + q.w + 1.5, surf, C8[5], 1.0);
            break;
        }
    }

    int ly_min = ph, ly_max = -1;
    const Pt &tip = pts.back();
    if (tip.y <= Ay - 2.0) {
        double tth = tip.th;
        double dx = std::cos(tth), dy = std::sin(tth);
        double nx = -dy, ny = dx;
        double side = Acurl;
        double cx = tip.x + dx * 2.6, cy = tip.y + dy * 2.6;
        int sx0, sx1, sy0, sy1;
        khss_shade_bounds(pw, ph, pox, poy, ptx, pty, pfx, cx - 5.0, cy - 5.0, cx + 5.0, cy + 5.0, sx0, sx1, sy0, sy1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double py = (double)sy + 0.5 - pty;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double px = ((double)sx + 0.5 - ptx) * pfx;
                double a = (px - cx) * dx + (py - cy) * dy;
                double b = (px - cx) * nx + (py - cy) * ny;
                double dd = (a / 3.0) * (a / 3.0) + (b / 2.7) * (b / 2.7);
                if (dd > 1.25) continue;
                int32_t col;
                if (dd > 1.0) col = (b * side < 0.0) ? C8[6] : C8[3];
                else col = (b * side < -1.0) ? C8[2] : C8[1];
                khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, col, fd);
            }
        }
        auto draw_bone = [&](double x0, double y0, double ang, double ln, bool last, double &ox1, double &oy1) {
            double x1 = x0 + std::cos(ang) * ln, y1 = y0 + std::sin(ang) * ln;
            double ox = jround(-std::sin(ang) * side * -1.0);
            double oy = jround(std::cos(ang) * side * -1.0);
            sp_line_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x0, y0, x1, y1, C8[1], 1.0);
            sp_line_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x0 + ox, y0 + oy, x1 + ox, y1 + oy, C8[5], 1.0);
            if (last) {
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x1, y1, khss_WHITE, 1.0);
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x1 + std::cos(ang), y1 + std::sin(ang), C8[7], 1.0);
            }
            ox1 = x1; oy1 = y1;
        };
        double spread = 1.0 - 0.65 * std::max(0.0, grip);
        double curl = grip * 1.2;
        const double offs[4] = {-2.2, -0.75, 0.75, 2.2};
        for (int i = 0; i < 4; ++i) {
            double o = offs[i];
            double bx = cx + dx * 2.6 + nx * o * 0.9;
            double by = cy + dy * 2.6 + ny * o * 0.9;
            double ln = (i == 0 || i == 3) ? 2.6 : 3.2;
            double a0 = tth + o * 0.2 * spread;
            double jx, jy, tx1, ty1;
            draw_bone(bx, by, a0 + curl * side * 0.6, ln, false, jx, jy);
            draw_bone(jx, jy, a0 + curl * side * 1.5, ln * 0.85, true, tx1, ty1);
        }
        double jx2, jy2, tx2, ty2;
        draw_bone(cx - nx * side * 2.4, cy - ny * side * 2.4, tth - side * (1.0 - 0.6 * grip), 2.4, false, jx2, jy2);
        draw_bone(jx2, jy2, tth - side * (0.6 - 1.4 * grip), 2.0, true, tx2, ty2);
        sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, cx, cy, 8.0, C8[5], 0.18 + 0.3 * std::max(0.0, grip), ly_min, ly_max);
    }
    ret_int(r_ret, khss_pack_span(ly_min, ly_max));
}

// =========================================================================
// 4. khss_shadow_necro_flame(C, L, lx0, lx1, pal, pi, pf) -> span
// =========================================================================
static void fn_khss_shadow_necro_flame(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *pal = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double scroll = pf[5], FB = pf[6], FH = pf[7], W = pf[8];
    int sx0, sx1, sy0, sy1;
    khss_shade_bounds(pw, ph, pox, poy, ptx, pty, pfx, -W - 4.0, FB - FH - 4.0, W + 4.0, FB + 2.0, sx0, sx1, sy0, sy1);
    int ly_min = ph, ly_max = -1;
    for (int sy = sy0; sy <= sy1; ++sy) {
        double y = (double)sy + 0.5 - pty;
        double u = (FB - y) / FH;
        if (u < -0.04 || u >= 1.0) continue;
        double prof = (u < 0.22) ? (0.35 + 0.65 * std::sqrt(std::max(0.0, u) / 0.22)) : std::pow(1.0 - (u - 0.22) / 0.78, 0.85);
        double u1 = std::pow(std::max(0.0, 1.0 - u), 0.55);
        int iy = (int)std::floor(y);
        for (int sx = sx0; sx <= sx1; ++sx) {
            double x = ((double)sx + 0.5 - ptx) * pfx;
            double n1 = khss_tile_noise(x * 0.3, y * 0.2 + scroll * 8.0, 0, 8, 3);
            double n2 = khss_tile_noise(x * 0.6, y * 0.45 + scroll * 16.0, 0, 16, 5);
            double w = W * prof * (1.0 + 0.3 * n1) + n2 * 2.2 * u;
            double sway = n1 * 3.0 * u * u;
            double d = std::fabs(x - sway) / std::max(0.6, w);
            if (d > 1.0) continue;
            double heat = std::pow(1.0 - d, 0.7) * u1 + n2 * 0.12;
            int32_t col = heat > 0.82 ? khss_WHITE : (heat > 0.66 ? pal[7] : (heat > 0.46 ? pal[6] : (heat > 0.27 ? pal[5] : (heat > 0.12 ? pal[4] : pal[3]))));
            khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, col, fd);
            if ((((int)std::floor(x) + iy) & 1) == 0 && heat > 0.0) {
                khss_add_raw(Lbuf, lx0, lx1, pw, ph, pox, poy, sx, sy, col, 0.16 * heat * lk, ly_min, ly_max);
            }
        }
    }
    ret_int(r_ret, khss_pack_span(ly_min, ly_max));
}

// =========================================================================
// 5. khss_shadow_flames_body(C, L, grid, pal, pi, pf)
// =========================================================================
static void fn_khss_shadow_flames_body(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 6) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *grid = arg_pi32(args[2]);
    const int32_t *C8 = arg_pi32_const(args[3]);
    const int32_t *pi = arg_pi32_const(args[4]);
    const double *pf = arg_pf64_const(args[5]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], mode = pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], t = pf[4], D = pf[5];
    constexpr int GX = 22, GY = 60, GW = 44;

    if (mode == 1) {
        for (int j = 0; j < GY; ++j) {
            int sy = (int)std::floor(pty + std::floor((double)(j - GY) + 0.5) + 0.5) - poy;
            if (sy < 0 || sy >= ph) continue;
            int row = sy * pw;
            int grow = j * GW;
            for (int i = 0; i < GW; ++i) {
                if (grid[grow + i] == 3) {
                    int sx = (int)std::floor(ptx + (std::floor((double)(i - GX) + 0.5) + 0.5) * pfx) - pox;
                    if (sx >= 0 && sx < pw) Lbuf[row + sx] = 0;
                }
            }
        }
        return;
    }

    for (int i = 0; i < GW * GY; ++i) grid[i] = -1;
    double ca = std::cos((khss_TAU * t) / D), sa = std::sin((khss_TAU * t) / D);
    auto lnoise = [&](double v, int64_t seed, double speed) -> double {
        return noise2(ca * speed + v, sa * speed, seed);
    };
    const double TONGUES[5][4] = {
        {-11.0, 20.0, 4.2, 1.0}, {11.0, 22.0, 4.4, 2.0}, {-6.0, 31.0, 5.4, 3.0}, {6.0, 29.0, 5.2, 4.0}, {0.0, 40.0, 6.6, 5.0}
    };
    const double LAYERS[4][3] = {
        {1.0, 1.0, 0.0}, {0.8, 0.88, 1.0}, {0.54, 0.68, 2.0}, {0.32, 0.48, 3.0}
    };
    for (int idx = 0; idx < 5; ++idx) {
        double dx = TONGUES[idx][0], H0 = TONGUES[idx][1], w = TONGUES[idx][2];
        int n = (int)TONGUES[idx][3];
        double h = H0 * (0.78 + 0.22 * lnoise((double)n * 3.0, n, 4.0));
        double sway = lnoise((double)n * 7.0, n + 9, 3.0) * 3.0;
        for (int li = 0; li < 4; ++li) {
            double lw = LAYERS[li][0], lh = LAYERS[li][1];
            int tone = (int)LAYERS[li][2];
            double Hl = h * lh;
            double inv_Hl = 1.0 / std::max(1.0, Hl);
            for (int ri = 0; (double)ri <= Hl; ++ri) {
                double r = (double)ri;
                double u = r * inv_Hl;
                double half = w * lw * std::pow(1.0 - u, 0.85) * std::min(1.0, (r + 1.5) / 3.5) + lnoise(r * 0.45 + (double)n, n + 20, 6.0) * 1.1 + lnoise(r * 1.3 + (double)n * 5.0, n + 50, 9.0) * 0.6;
                if (half < 0.3) continue;
                double cx = dx + sway * u * u * lh + lnoise(r * 0.2 + (double)n * 2.0, n + 30, 5.0) * u * 1.4;
                int xi0 = (int)jround(cx - half), xi1 = (int)jround(cx + half);
                int gj = -ri + GY;
                if (gj < 0 || gj >= GY) continue;
                for (int xi = xi0; xi <= xi1; ++xi) {
                    if (tone == 0 && u > 0.45 && lnoise((double)xi * 0.9 + r * 0.7 + (double)n, n + 60, 8.0) > 0.35) continue;
                    int gi = xi + GX;
                    if (gi >= 0 && gi < GW) grid[gj * GW + gi] = tone;
                }
            }
        }
    }
    const int32_t TONE[4] = {C8[6], C8[4], C8[2], C8[0]};
    for (int j = 0; j < GY; ++j) {
        int y = j - GY;
        for (int i = 0; i < GW; ++i) {
            int v = grid[j * GW + i];
            if (v < 0) continue;
            int x = i - GX;
            int32_t col = TONE[v];
            if (v == 0 && y < -24) {
                int up = j > 0 ? grid[(j - 1) * GW + i] : -1;
                if (up < 0) col = y < -32 ? khss_WHITE : C8[7];
            }
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x + 0.5, (double)y + 0.5, col, 1.0);
        }
    }
}

// =========================================================================
// 6. khss_shadow_soul_drain(C, C8, ln_f, pi, pf)
// =========================================================================
static void fn_khss_shadow_soul_drain(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *C8 = arg_pi32_const(args[1]);
    const double *ln_f = arg_pf64_const(args[2]);
    const int32_t *pi = arg_pi32_const(args[3]);
    const double *pf = arg_pf64_const(args[4]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], mode = pi[4], n_ln = pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], t = pf[4], D = pf[5], VY = pf[6];

    if (mode == 0) {
        for (int i = 0; i < n_ln; ++i) {
            double sx = ln_f[i * 6 + 0], sy = ln_f[i * 6 + 1];
            double c1x = ln_f[i * 6 + 2], c1y = ln_f[i * 6 + 3];
            double c2x = ln_f[i * 6 + 4], c2y = ln_f[i * 6 + 5];
            double ph_i = khss_fposmod(std::fmod(t + (double)i * 0.37, D) + D, D) / D;
            bool has_prev = false;
            double px = 0.0, py = 0.0;
            for (double u = 0.0; u <= 1.0001; u += 0.01) {
                double v = 1.0 - u;
                double a = v * v * v, b = 3.0 * v * v * u, c = 3.0 * v * u * u, d = u * u * u;
                double x = a * sx + b * c1x + c * c2x;
                double y = a * sy + b * c1y + c * c2y + d * (VY - sy) + d * sy;
                double dash = khss_fposmod(u * 5.0 - ph_i * 10.0 + (double)i * 0.3, 1.0);
                if (has_prev) {
                    sp_line_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, px, py, x, y, u > 0.6 ? C8[3] : C8[2], 0.4 + 0.6 * u);
                }
                if (dash < 0.18) {
                    put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, u > 0.7 ? C8[7] : (u > 0.35 ? C8[6] : C8[5]), 1.0);
                }
                px = x; py = y; has_prev = true;
            }
        }
    } else {
        double y0 = pf[7], f = pf[8];
        constexpr double W = 9.0, UP = 14.0, DN = 12.0;
        int sx0, sx1, sy0, sy1;
        khss_shade_bounds(pw, ph, pox, poy, ptx, pty, pfx, -W - 1.0, y0 - UP - 1.0, W + 1.0, y0 + DN + 1.0, sx0, sx1, sy0, sy1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double y = (double)sy + 0.5 - pty;
            double dy = y - y0;
            double half = dy < 0.0 ? W * (1.0 + dy / UP) : W * (1.0 - dy / DN);
            if (half <= 0.0) continue;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                double ax = std::fabs(x);
                if (ax > half + 0.6) continue;
                int32_t col;
                if (ax > half - 0.4) col = f > 0.5 ? C8[6] : C8[1];
                else if (ax + std::fabs(dy - 1.0) < 2.6 + f * 1.5) col = f > 0.4 ? khss_WHITE : C8[6];
                else if (std::fabs(x + dy * 0.12) < 0.6) col = f > 0.3 ? C8[7] : C8[5];
                else if (x < 0.0) col = dy < 0.0 ? (f > 0.2 ? C8[5] : C8[4]) : C8[3];
                else col = dy < 0.0 ? C8[2] : C8[1];
                khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, col, fd);
            }
        }
    }
}

// =========================================================================
// 7. khss_holy_sunburst(C, L, lx0, lx1, pal, pi, pf) -> span
// =========================================================================
static void fn_khss_holy_sunburst(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *pal = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], mode = pi[4], N = pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    int ly_min = ph, ly_max = -1;

    if (mode == 0) {
        double rot = pf[5], t = pf[6], T = pf[7], R0 = pf[8];
        for (int i = 0; i < N; ++i) {
            double a = rot + (((double)i + 0.5) * khss_TAU) / (double)N;
            double L = 14.0 + 6.0 * std::sin(a * 3.0 + (t / T) * khss_TAU);
            double ca = std::cos(a), sa = std::sin(a);
            int sx = (int)std::floor(ptx + (std::floor(ca * (R0 + 1.0)) + 0.5) * pfx);
            int sy = (int)std::floor(pty + std::floor(sa * (R0 + 1.0)) + 0.5);
            int ex = (int)std::floor(ptx + (std::floor(ca * (R0 + L)) + 0.5) * pfx);
            int ey = (int)std::floor(pty + std::floor(sa * (R0 + L)) + 0.5);
            int dx = std::abs(ex - sx), dy = -std::abs(ey - sy);
            int stepx = sx < ex ? 1 : -1, stepy = sy < ey ? 1 : -1;
            int nsteps = std::max(dx, -dy);
            if (nsteps == 0) nsteps = 1;
            double inv_n = 1.0 / (double)nsteps;
            int err_v = dx + dy, k = 0;
            for (;;) {
                double u = (double)k * inv_n;
                ++k;
                int32_t col = u < 0.3 ? pal[6] : pal[5];
                double al = (0.7 - u * 0.8) * fd;
                if (al >= 1.0 || al > BAYER[((sy & 3) << 2) | (sx & 3)]) {
                    int rx = sx - pox, ry = sy - poy;
                    if (rx >= 0 && ry >= 0 && rx < pw && ry < ph) Cbuf[ry * pw + rx] = col;
                }
                if (sx == ex && sy == ey) break;
                int e2 = 2 * err_v;
                if (e2 >= dy) { err_v += dy; sx += stepx; }
                if (e2 <= dx) { err_v += dx; sy += stepy; }
            }
        }
    } else if (mode == 1) {
        double a = pf[5], L = pf[6], w0 = pf[7], k = pf[8], R0 = pf[9];
        double ca = std::cos(a), sa = std::sin(a);
        double x1 = ca * (R0 + L), y1 = sa * (R0 + L);
        double pad = w0 + 1.0;
        int sx0, sx1, sy0, sy1;
        khss_shade_bounds(pw, ph, pox, poy, ptx, pty, pfx, std::min(0.0, x1) - pad, std::min(0.0, y1) - pad, std::max(0.0, x1) + pad, std::max(0.0, y1) + pad, sx0, sx1, sy0, sy1);
        double inv_L = 1.0 / L;
        double hw0 = w0 * 0.5;
        for (int sy = sy0; sy <= sy1; ++sy) {
            double y = (double)sy + 0.5 - pty;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                double along = x * ca + y * sa - R0;
                double u = along * inv_L;
                if (u < 0.0 || u > 1.0) continue;
                double across = std::fabs(-x * sa + y * ca);
                double w = hw0 * (1.0 - u * 0.85) + 0.25;
                if (across > w) continue;
                bool spine = across < 0.5;
                bool rim = across > w - 0.6 && w > 0.9;
                int32_t col;
                if (spine) col = u < 0.4 ? khss_WHITE : (u < 0.75 ? pal[6] : pal[5]);
                else if (rim && u > 0.15) col = pal[3];
                else col = u < 0.3 ? pal[6] : (u < 0.62 ? pal[5] : pal[4]);
                double al = (u < 0.72 ? k : k * (1.0 - (u - 0.72) / 0.28) * 1.2) * fd;
                khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, col, al);
            }
        }
        khss_glow_line_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, ca * R0, sa * R0, ca * (R0 + L * 0.8), sa * (R0 + L * 0.8), 5.0, pal[5], 0.16 * k, ly_min, ly_max);
    } else {
        double t = pf[5], T = pf[6], CORE = pf[7], RING = pf[8];
        int sx0, sx1, sy0, sy1;
        khss_shade_bounds(pw, ph, pox, poy, ptx, pty, pfx, -RING - 2.0, -RING - 2.0, RING + 2.0, RING + 2.0, sx0, sx1, sy0, sy1);
        double phase = (t / T) * khss_TAU * 3.0;
        for (int sy = sy0; sy <= sy1; ++sy) {
            double y = (double)sy + 0.5 - pty;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                double d = std::sqrt(x * x + y * y);
                if (d > RING) continue;
                double flick = 0.5 + 0.5 * std::sin(std::atan2(y, x) * 5.0 + phase);
                int32_t col = d < CORE ? khss_WHITE : (d < CORE + 1.5 ? (flick > 0.6 ? khss_WHITE : pal[6]) : (flick > 0.5 ? pal[5] : pal[4]));
                khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, col, fd);
            }
        }
    }
    ret_int(r_ret, khss_pack_span(ly_min, ly_max));
}

// =========================================================================
// 8. khss_holy_divine_shield(C, pal, pi, pf)
// =========================================================================
static void fn_khss_holy_divine_shield(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *pal = arg_pi32_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], mode = pi[4], back = pi[5], NN = pi[6];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double r = pf[4], CY = pf[5], TILT = pf[6], phi = pf[7], sw = pf[8];

    if (mode == 0) {
        double ct = std::cos(TILT), st = std::sin(TILT);
        int ri = (int)std::ceil(r) + 4;
        int gw = ri * 2 + 1, gh = ri * 2 + 1;
        int bx0 = -ri, by0 = (int)std::floor(CY) - ri;
        struct Entry { double x, y, f, hot; };
        std::vector<int> idx_grid((size_t)(gw * gh), -1);
        std::vector<Entry> entries;
        entries.reserve(1024);
        double inv_r1414 = 1.0 / (r * 1.414);
        auto add_pt = [&](double lat, double lon) {
            double cl = std::cos(lat), sl = std::sin(lat);
            double X = r * cl * std::sin(lon);
            double Y = r * sl;
            double Z = r * cl * std::cos(lon);
            double x = X;
            double y = CY - (Y * ct - Z * st);
            double z = Y * st + Z * ct;
            if ((z < 0.0) != (back != 0)) return;
            int gx = (int)std::floor(x) - bx0;
            int gy = (int)std::floor(y) - by0;
            if (gx < 0 || gy < 0 || gx >= gw || gy >= gh) return;
            double f = std::fabs(z) / r;
            double q = (x - (y - CY)) * inv_r1414;
            double hot = std::fabs(q - sw) < 0.12 ? 1.0 : 0.0;
            int gi = gy * gw + gx;
            int ei = idx_grid[gi];
            if (ei < 0) {
                idx_grid[gi] = (int)entries.size();
                entries.push_back({x, y, f, hot});
            } else if (f < entries[ei].f) {
                double hv = (hot == 0.0) ? entries[ei].hot : hot;
                entries[ei] = {x, y, f, hv};
            }
        };
        double step = 0.7 / r;
        for (int k = 0; k < 2 * NN; ++k) {
            double lon = phi + ((double)k * khss_PI) / (double)NN;
            for (double lat = -khss_PI * 0.5; lat <= khss_PI * 0.5; lat += step) {
                add_pt(lat, lon);
            }
        }
        for (double lon2 = 0.0; lon2 < khss_TAU; lon2 += step) {
            add_pt(0.0, lon2);
        }
        for (const auto &v : entries) {
            if (back) {
                sp_blend_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, v.x, v.y, pal[4], 0.32);
            } else if (v.hot != 0.0) {
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, v.x, v.y, khss_WHITE, 1.0);
            } else if (v.f < 0.4) {
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, v.x, v.y, pal[6], 1.0);
            } else {
                sp_blend_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, v.x, v.y, v.f < 0.7 ? pal[6] : pal[5], v.f < 0.7 ? 0.8 : 0.55);
            }
        }
    } else {
        int n = (int)std::ceil(r * khss_TAU * 1.4);
        double inv_r1414 = 1.0 / (r * 1.414);
        for (int j = 0; j < n; ++j) {
            double g = ((double)j / (double)n) * khss_TAU;
            double cg = std::cos(g), sg = std::sin(g);
            double x = cg * r, y = CY + sg * r;
            double q = (x - (y - CY)) * inv_r1414;
            double lit = std::cos(g + 2.36);
            bool hot = std::fabs(q - sw) < 0.15;
            int32_t col = (hot || lit > 0.75) ? khss_WHITE : (lit > -0.2 ? pal[6] : pal[5]);
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, col, 1.0);
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, cg * (r - 1.0), CY + sg * (r - 1.0), pal[4], 0.35 + 0.3 * lit);
        }
    }
}

// =========================================================================
// 9. khss_holy_blessing(C, L, lx0, lx1, pal, a_px, pi, pf) -> span
// =========================================================================
static void fn_khss_holy_blessing(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 8) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *pal = arg_pi32_const(args[4]);
    const int32_t *a_px = arg_pi32_const(args[5]);
    const int32_t *pi = arg_pi32_const(args[6]);
    const double *pf = arg_pf64_const(args[7]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], mode = pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    int ly_min = ph, ly_max = -1;

    if (mode == 0) {
        double TOP = pf[5], t = pf[6], T = pf[7];
        const double RAYS[4][4] = {{-0.62, 0.16, 1.0, 0.3}, {-0.2, 0.2, 2.0, 1.7}, {0.22, 0.14, 1.0, 4.1}, {0.6, 0.18, 2.0, 2.6}};
        double mid[4];
        for (int k = 0; k < 4; ++k) mid[k] = (0.55 + 0.45 * std::sin((t / T) * khss_TAU * RAYS[k][2] + RAYS[k][3])) * 0.6;
        int sx0, sx1, sy0, sy1;
        khss_shade_bounds(pw, ph, pox, poy, ptx, pty, pfx, -24.0, TOP, 24.0, 0.5, sx0, sx1, sy0, sy1);
        uint32_t p6 = (uint32_t)pal[6], p4 = (uint32_t)pal[4];
        double p6r = (double)((p6 >> 16) & 255u), p6g = (double)((p6 >> 8) & 255u), p6b = (double)(p6 & 255u);
        uint32_t p6rgb = p6 & 0xFFFFFFu;
        double p4r = (double)(p4 & 255u), p4g = (double)((p4 >> 8) & 255u), p4b = (double)((p4 >> 16) & 255u);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double y = (double)sy + 0.5 - pty;
            double hw = khss_lerp(5.0, 20.0, (y - TOP) / -TOP);
            double inv_hw = 1.0 / hw;
            double vfade = 0.6 + 0.4 * khss_smooth(TOP, 0.0, y);
            int ry = sy - poy;
            int row = ry * pw - pox;
            int rmin = pw, rmax = -1;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                double q = x * inv_hw;
                double aq = std::fabs(q);
                if (aq >= 1.25) continue;
                double I = 0.3 * std::max(0.0, 1.0 - q * q);
                for (int k = 0; k < 4; ++k) {
                    double d = (q - RAYS[k][0]) / RAYS[k][1];
                    I += std::exp(-(d * d)) * mid[k];
                }
                I = (I * khss_smooth(1.25, 0.75, aq)) * vfade;
                if (I < 0.02) continue;
                double al = I * 0.13 * fd;
                if (p6 != 0u && al > 0.004) {
                    int32_t emp = (int32_t)((((uint32_t)(int)(al * 255.0) & 255u) << 24) | p6rgb);
                    blend_px_inline(Cbuf, row + sx, p6, p6r, p6g, p6b, al, 1.0 - al, emp);
                }
                double kk = I * 0.22 * lk;
                if (kk > 0.004) {
                    add_light_px(Lbuf, row + sx, p4r, p4g, p4b, kk, kk <= 1.0);
                    int rx = sx - pox;
                    if (rx < rmin) rmin = rx;
                    if (rx > rmax) rmax = rx;
                }
            }
            if (rmin <= rmax) {
                if (rmin < lx0[ry]) lx0[ry] = rmin;
                if (rmax > lx1[ry]) lx1[ry] = rmax;
                if (ry < ly_min) ly_min = ry;
                if (ry > ly_max) ly_max = ry;
            }
        }
        const int idxs[2] = {1, 2};
        for (int ii = 0; ii < 2; ++ii) {
            int idx = idxs[ii];
            double o2 = RAYS[idx][0], k = RAYS[idx][2], ph_r = RAYS[idx][3];
            double mod_k = 0.5 + 0.5 * std::sin((t / T) * khss_TAU * k + ph_r);
            for (double y = TOP; y < -1.0; y += 1.0) {
                double pulse = 0.5 + 0.5 * std::sin(y * 0.11 - (t / T) * khss_TAU * 3.0 + ph_r);
                double hw = khss_lerp(5.0, 20.0, (y - TOP) / -TOP);
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, o2 * hw, y, pulse > 0.85 ? khss_WHITE : pal[6], (0.1 + 0.45 * pulse) * mod_k * khss_smooth(TOP, TOP + 20.0, y));
            }
        }
    } else {
        int aw = pi[5], ah = pi[6], ax = pi[7], ay = pi[8];
        if (aw > 0 && ah > 0) {
            for (int i = 0; i < aw; ++i) {
                for (int j = 0; j < ah; ++j) {
                    uint32_t c = (uint32_t)a_px[j * aw + i];
                    if (c == 0u || khss_luma(c) < 0.15) continue;
                    put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(ax + i), (double)(ay + j), color_mix(c, (uint32_t)pal[6], 0.35), 1.0);
                    break;
                }
            }
        }
        for (int y = 0; y < 4; ++y) {
            double y4 = ((double)y / 4.0) * ((double)y / 4.0);
            for (int x = -24; x <= 24; ++x) {
                double x24 = (double)x / 24.0;
                double u = std::sqrt(x24 * x24 + y4);
                if (u >= 1.0) continue;
                int32_t col = u < 0.3 ? (y != 0 ? pal[5] : khss_WHITE) : (u < 0.6 ? pal[5] : (u < 0.85 ? pal[4] : pal[3]));
                double a = (y == 0) ? std::sqrt(1.0 - u) : (1.0 - u) * 0.7;
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, col, a);
            }
        }
    }
    ret_int(r_ret, khss_pack_span(ly_min, ly_max));
}

// =========================================================================
// 10. khss_holy_pillar(C, L, lx0, lx1, pal, sh_f, mt_f, pi, pf) -> span
// =========================================================================
static void fn_khss_holy_pillar(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 9) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *pal = arg_pi32_const(args[4]);
    const double *sh_f = arg_pf64_const(args[5]);
    const double *mt_f = arg_pf64_const(args[6]);
    const int32_t *pi = arg_pi32_const(args[7]);
    const double *pf = arg_pf64_const(args[8]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], mode = pi[4], arg5 = pi[5], arg6 = pi[6];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    int ly_min = ph, ly_max = -1;

    if (mode == 0) {
        int back = arg5;
        double t = pf[5], RX = pf[6], SY = pf[7], HIT = pf[8], SHUT = pf[9];
        double u = khss_seg(t, HIT, HIT + 0.2);
        double heat = 1.0 - khss_smooth(SHUT, SHUT + 0.8, t);
        double out_a = 1.0 - khss_smooth(SHUT + 0.4, SHUT + 1.0, t);
        if (out_a <= 0.0) { ret_int(r_ret, -1); return; }
        int64_t t20 = (int64_t)std::floor(t * 20.0);
        auto burnt = [&](double g) -> bool {
            return std::fabs(khss_fposmod(g - khss_PI * 0.5 + khss_PI, khss_TAU) - khss_PI) <= u * khss_PI + 0.01;
        };
        auto col_of = [&](double g, bool hot) -> int32_t {
            if (!burnt(g)) return 0;
            bool flick = h2((int64_t)jround(g * 40.0), t20) < 0.18;
            if (t < HIT + 0.08 || (flick && heat > 0.4)) return khss_WHITE;
            if (heat > 0.6) return hot ? pal[6] : pal[5];
            if (heat > 0.3) return pal[4];
            if (heat > 0.1) return pal[3];
            return pal[2];
        };
        auto draw_oval = [&](double rx, double ry, bool hot) {
            int n = (int)std::ceil(std::max(rx, ry) * khss_TAU * 1.5) + 6;
            for (int j = 0; j < n; ++j) {
                double g = ((double)j / (double)n) * khss_TAU;
                double sg = std::sin(g);
                if (back ? (sg >= 0.0) : (sg < 0.0)) continue;
                if (!burnt(g)) continue;
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, std::cos(g) * rx, sg * ry, col_of(g, hot), out_a);
            }
        };
        draw_oval(RX, RX * SY, true);
        draw_oval(RX * 0.72, RX * 0.72 * SY, false);
        for (int j = 0; j < 12; ++j) {
            double g = t * 0.35 + ((double)j * khss_TAU) / 12.0;
            double sg = std::sin(g);
            if (back ? (sg >= 0.0) : (sg < 0.0)) continue;
            if (!burnt(g)) continue;
            int32_t c = col_of(g, (j % 2) == 0);
            if (c != 0) {
                double cg = std::cos(g);
                double r0 = RX * 0.78, r1 = RX * ((j % 3 == 0) ? 0.95 : 0.88);
                sp_line_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, cg * r0, sg * r0 * SY, cg * r1, sg * r1 * SY, c, out_a);
            }
        }
    } else if (mode == 1) {
        int sn = arg5, mn = arg6;
        double t = pf[5], TOP = pf[6], PY = pf[7], DMAX = pf[8], fade_v = pf[9], lift = pf[10], w_scale = pf[11];
        for (int mi = 0; mi < mn; ++mi) {
            double mx = mt_f[mi * 6 + 0], my = mt_f[mi * 6 + 1], mv = mt_f[mi * 6 + 2];
            double mamp = mt_f[mi * 6 + 3], mf = mt_f[mi * 6 + 4], mph = mt_f[mi * 6 + 5];
            double y = TOP + khss_fposmod(my * DMAX + t * mv, DMAX);
            double x = mx + std::sin(t * mf + mph) * mamp;
            double dy = PY - y;
            if (dy <= 0.0) continue;
            double I = 0.0;
            for (int si = 0; si < sn; ++si) {
                double ca = sh_f[si * 5 + 0], ta = sh_f[si * 5 + 1], fr = sh_f[si * 5 + 2], sp = sh_f[si * 5 + 3], sb = sh_f[si * 5 + 4];
                double d = dy / ca;
                if (d < lift || d < fr) continue;
                double xc = ta * dy;
                double hw = ((1.4 + d * sp) * w_scale) * 0.5 / ca;
                double v = (x - xc) / hw;
                if (std::fabs(v) < 1.0) I += (1.0 - v * v) * sb;
            }
            I *= fade_v;
            if (I < 0.2) continue;
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, I > 0.7 ? khss_WHITE : pal[6], std::min(1.0, I * 1.3));
            khss_light_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, pal[5], 0.4 * std::min(1.0, I), ly_min, ly_max);
        }
    } else {
        double r = pf[5], SUN = pf[6], spin = pf[7];
        int n1 = (int)std::ceil(r * 0.62 * khss_TAU * 1.5) + 6;
        for (int j = 0; j < n1; ++j) {
            double g = ((double)j / (double)n1) * khss_TAU;
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, std::cos(g) * r * 0.62, SUN + std::sin(g) * r * 0.62, pal[6], 1.0);
        }
        int n2 = (int)std::ceil(r * khss_TAU * 1.5) + 6;
        for (int j = 0; j < n2; ++j) {
            double g = ((double)j / (double)n2) * khss_TAU;
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, std::cos(g) * r, SUN + std::sin(g) * r, std::sin(g * 6.0 + spin * 4.0) > 0.5 ? khss_WHITE : pal[5], 1.0);
        }
        for (int j = 0; j < 16; ++j) {
            double g = spin + ((double)j * khss_TAU) / 16.0;
            double l = (j & 1) ? 3.0 : 6.0;
            double cg = std::cos(g), sg = std::sin(g);
            int sx = (int)std::floor(ptx + (std::floor(cg * (r + 2.0)) + 0.5) * pfx);
            int sy = (int)std::floor(pty + std::floor(SUN + sg * (r + 2.0)) + 0.5);
            int ex = (int)std::floor(ptx + (std::floor(cg * (r + 2.0 + l)) + 0.5) * pfx);
            int ey = (int)std::floor(pty + std::floor(SUN + sg * (r + 2.0 + l)) + 0.5);
            int dx = std::abs(ex - sx), dy = -std::abs(ey - sy);
            int stepx = sx < ex ? 1 : -1, stepy = sy < ey ? 1 : -1;
            int nsteps = std::max(dx, -dy);
            if (nsteps == 0) nsteps = 1;
            double inv_n = 1.0 / (double)nsteps;
            int err_v = dx + dy, k = 0;
            for (;;) {
                double u = (double)k * inv_n;
                ++k;
                khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, u < 0.4 ? pal[6] : pal[4], (1.1 - u) * fd);
                if (sx == ex && sy == ey) break;
                int e2 = 2 * err_v;
                if (e2 >= dy) { err_v += dy; sx += stepx; }
                if (e2 <= dx) { err_v += dx; sy += stepy; }
            }
        }
    }
    ret_int(r_ret, khss_pack_span(ly_min, ly_max));
}

// =========================================================================
// 11. khss_holy_plus(C, pal, pi, pf)
// =========================================================================
static void fn_khss_holy_plus(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *R = arg_pi32_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], n = pi[4], L = pi[5], th = pi[6], glint = pi[7];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], x = pf[4], y = pf[5], a = pf[6];
    int X = (int)jround(x), Y = (int)jround(y);
    int w = th > 1 ? 1 : 0;
    auto ins = [&](int i, int j) -> bool {
        return (std::abs(i) <= w && std::abs(j) <= L) || (std::abs(j) <= w && std::abs(i) <= L);
    };
    int32_t col_out = R[std::max(0, n - 6)];
    int32_t c_n2 = R[n - 2], c_n3 = R[n - 3], c_n5 = R[n - 5];
    for (int j = -L - 1; j <= L + 1; ++j) {
        for (int i = -L - 1; i <= L + 1; ++i) {
            if (!ins(i, j)) {
                if (w != 0 && (ins(i - 1, j) || ins(i + 1, j) || ins(i, j - 1) || ins(i, j + 1))) {
                    put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(X + i), (double)(Y + j), col_out, a * 0.9);
                }
                continue;
            }
            int32_t col;
            if (w == 0) col = (i == 0 && j == 0) ? khss_WHITE : ((std::abs(i) + std::abs(j) >= L) ? c_n3 : c_n2);
            else if (i == 0 && j == 0) col = khss_WHITE;
            else if (i == 0 || j == 0) col = (std::abs(i) + std::abs(j) < L) ? c_n2 : c_n3;
            else col = (i < 0 || j < 0) ? c_n3 : c_n5;
            if (glint && ((i == 0 && j == -L) || (i == -L && j == 0))) col = khss_WHITE;
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(X + i), (double)(Y + j), col, a);
        }
    }
}

// =========================================================================
// 12. khss_holy_heal(C, pal, a_px, pi, pf)
// =========================================================================
static void fn_khss_holy_heal(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *pal = arg_pi32_const(args[1]);
    const int32_t *a_px = arg_pi32_const(args[2]);
    const int32_t *pi = arg_pi32_const(args[3]);
    const double *pf = arg_pf64_const(args[4]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], mode = pi[4], arg5 = pi[5], arg6 = pi[6], arg7 = pi[7], arg8 = pi[8];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];

    if (mode == 0) {
        int back = arg5;
        double bx = pf[4], by = pf[5], tx_p = pf[6], ty_p = pf[7], L = pf[8], ux = pf[9], uy = pf[10], W = pf[11];
        double pad = W + 1.0;
        int sx0, sx1, sy0, sy1;
        khss_shade_bounds(pw, ph, pox, poy, ptx, pty, pfx, std::min(bx, tx_p) - pad, std::min(by, ty_p) - pad, std::max(bx, tx_p) + pad, std::max(by, ty_p) + pad, sx0, sx1, sy0, sy1);
        double inv_L = 1.0 / L;
        for (int sy = sy0; sy <= sy1; ++sy) {
            double y = (double)sy + 0.5 - pty;
            double dy = y - by;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                double dx = x - bx;
                double u = (dx * ux + dy * uy) * inv_L;
                if (u < 0.0 || u > 1.0) continue;
                double hw = W * std::pow(std::sin(khss_PI * std::pow(u, 0.6)), 0.7) + 0.2;
                double v = std::fabs(-dx * uy + dy * ux) / hw;
                if (v > 1.0) continue;
                if (u > 0.9) khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, khss_WHITE, fd);
                else if (v > 0.7) khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, u < 0.3 ? pal[3] : (u < 0.7 ? pal[5] : pal[6]), fd);
                else if (v < 0.2 && u > 0.15 && u < 0.85) khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, u < 0.55 ? pal[5] : pal[6], (back ? 0.75 : 0.85) * fd);
                else khss_blend_raw(Cbuf, pw, ph, pox, poy, sx, sy, u < 0.45 ? pal[3] : pal[4], (back ? 0.6 : 0.45) * fd);
            }
        }
    } else if (mode == 1) {
        int aw = arg5, ah = arg6, ax = arg7, ay = arg8, done = pi[9];
        double Y = pf[4], drain = pf[5], t = pf[6], LIFT1 = pf[7];
        for (int j = 0; j < ah; ++j) {
            int y = ay + j;
            double d = (double)y - Y;
            for (int i = 0; i < aw; ++i) {
                uint32_t c = (uint32_t)a_px[j * aw + i];
                if (c == 0u) continue;
                int32_t out_c = 0;
                if (!done && d < -0.5) {
                    double l = khss_luma(c) * 0.88;
                    out_c = color_mix(c, (uint32_t)khss_rgb(l * 236.0, l * 226.0, l * 222.0), 0.68 * drain);
                } else if (!done && d < 1.0) {
                    out_c = khss_WHITE;
                } else if (!done && d < 2.5) {
                    out_c = pal[6];
                } else {
                    double k = done ? (0.45 * (1.0 - khss_seg(t, LIFT1, LIFT1 + 0.35))) : (0.5 * std::exp(-(d - 2.5) / 5.0));
                    out_c = k > 0.05 ? color_mix(c, (uint32_t)pal[5], k) : 0;
                }
                if (out_c != 0) put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(ax + i), (double)y, out_c, 1.0);
            }
        }
    } else if (mode == 2) {
        int back = arg5;
        double cx = pf[4], cy = pf[5], rx = pf[6], ry = pf[7], k = pf[8], thresh = pf[9];
        int32_t c_hi = pi[6], c_lo = pi[7];
        if (rx < 0.5) return;
        int n = (int)std::ceil(std::max(rx, ry) * khss_TAU * 1.5) + 6;
        for (int j = 0; j < n; ++j) {
            double g = ((double)j / (double)n) * khss_TAU;
            double sg = std::sin(g);
            if (back ? (sg >= 0.0) : (sg < 0.0)) continue;
            int32_t col = sg > thresh ? c_hi : c_lo;
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, cx + std::cos(g) * rx, cy + sg * ry, col, k);
        }
    }
}

// =========================================================================
// 13. khss_scifi_tractor(C, L, lx0, lx1, pal, st, hu, band, pi, pf) -> span
// =========================================================================
static void fn_khss_scifi_tractor(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
#pragma STDC FP_CONTRACT OFF
    if (argc < 10) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *pal = arg_pi32_const(args[4]);
    const int32_t *st = arg_pi32_const(args[5]);
    const int32_t *H = arg_pi32_const(args[6]);
    const double *band = arg_pf64_const(args[7]);
    const int32_t *pi = arg_pi32_const(args[8]);
    const double *pf = arg_pf64_const(args[9]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], mode = pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    int ly_min = ph, ly_max = -1;
    constexpr double LENS = -84.0, TOPW = 5.5, BOTW = 32.0;

    if (mode == 0) {
        for (int y = -6; y <= 6; ++y) {
            double yv = ((double)y + 0.5) / 5.5;
            double yv2 = yv * yv;
            for (int x = -32; x <= 32; ++x) {
                double xv = ((double)x + 0.5) / BOTW;
                double d = std::sqrt(xv * xv + yv2);
                if (d <= 1.0) {
                    double al = 0.2 + 0.55 * std::pow(1.0 - d, 1.5);
                    sp_blend_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x + 0.5, (double)y + 0.5, d < 0.35 ? pal[6] : pal[5], al);
                }
            }
        }
        double rx = BOTW + 1.0, ry = rx * 0.17;
        int n = (int)std::ceil(rx * 7.0);
        for (int i = 0; i < n; ++i) {
            double g = ((double)i / (double)n) * khss_TAU;
            double s = std::sin(g);
            if (s >= 0.0) continue;
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, std::cos(g) * rx, s * ry, pal[5], 1.0);
        }
    } else if (mode == 1) {
        double ph_t = pf[5];
        double curb[4];
        for (int s = 0; s < 4; ++s) curb[s] = 0.12 * std::sin(khss_TAU * ph_t + (double)s * 1.7);
        int y0 = (int)std::ceil(LENS + 3.0);
        for (int y = y0; y < 0; ++y) {
            double w = khss_lerp(BOTW, TOPW, khss_clamp((double)y / LENS));
            double v = ((double)y - LENS) / -LENS;
            double pv = std::pow(1.0 - v, 1.6);
            double hi = 1.0 + 1.2 / w;
            double rim = 1.0 - 1.0 / w;
            bool pulse = khss_jmod(v * 3.2 + ph_t * 6.0, 1.0) < 0.08;
            int xl = (int)std::floor(-w) - 1;
            int xr = (int)std::ceil(w);
            double inv_w = 1.0 / w;
            for (int x = xl; x <= xr; ++x) {
                double xf = ((double)x + 0.5) * inv_w;
                double q = std::fabs(xf);
                if (q > hi) continue;
                if (q > 1.0) {
                    put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, pal[4], 0.6 - 0.3 * v);
                } else if (q > rim) {
                    put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, v < 0.2 ? khss_WHITE : (v < 0.45 ? pal[6] : pal[5]), 1.0);
                } else {
                    bool curtain = false;
                    for (int s = 0; s < 4; ++s) {
                        if (std::fabs(xf - band[s] - curb[s]) < 0.045) { curtain = true; break; }
                    }
                    double q2 = q * q;
                    double p1 = (1.0 - q) * (1.0 - q);
                    double core = p1 * pv;
                    double a = 0.08 + 0.22 * q2 * q2 + 0.6 * core + (pulse ? 0.12 : 0.0) + (curtain ? 0.18 : 0.0);
                    int32_t col = core > 0.45 ? khss_WHITE : ((curtain || pulse || v < 0.35) ? pal[5] : pal[4]);
                    sp_blend_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x + 0.5, (double)y + 0.5, col, khss_clamp(a));
                }
            }
            if ((y & 3) == 0) {
                sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, -w, (double)y, 8.0, pal[4], 0.18, ly_min, ly_max);
                sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, w, (double)y, 8.0, pal[4], 0.18, ly_min, ly_max);
            }
        }
    } else if (mode == 2) {
        double y = jround(pf[5]);
        int sx0, sx1, sy0, sy1;
        khss_shade_bounds(pw, ph, pox, poy, ptx, pty, pfx, -21.0, y - 12.0, 21.0, y + 6.0, sx0, sx1, sy0, sy1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double yy = (double)sy + 0.5 - pty;
            double dy = yy - y;
            double cy = (dy + 5.0) / 6.0;
            double hy = (dy + 0.5) / 4.5;
            double w = 19.5 - dy * 2.4;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                double cx = x / 8.5;
                if (cy < 0.0 && cx * cx + cy * cy <= 1.0) {
                    double d = cx * cx + cy * cy;
                    double l = -cx * 0.6 - cy * 0.8;
                    int32_t col = d > 0.8 ? H[0] : (l > 0.85 ? khss_WHITE : (l > 0.6 ? pal[6] : (l > 0.2 ? pal[4] : pal[3])));
                    khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, col, fd);
                    continue;
                }
                double hx = x / 20.0;
                if (dy <= 0.0 && hx * hx + hy * hy <= 1.0) {
                    double d = hx * hx + hy * hy;
                    double l = -hx * 0.55 - hy * 0.7;
                    int32_t col = d > 0.88 ? H[0] : (dy == -2.0 ? H[1] : (l > 0.55 ? H[5] : (l > 0.25 ? H[4] : (l > -0.1 ? H[3] : H[2]))));
                    khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, col, fd);
                    continue;
                }
                if (dy > 0.0 && dy <= 5.0 && std::fabs(x) <= w) {
                    int32_t col = std::fabs(x) > w - 1.0 ? H[0] : (dy == 1.0 ? H[2] : ((dy >= 4.0 && std::fabs(x) < 9.0) ? pal[3] : H[1]));
                    khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, col, fd);
                }
            }
        }
        khss_shade_bounds(pw, ph, pox, poy, ptx, pty, pfx, -7.5, y + 5.5 - 2.2, 7.5, y + 5.5 + 2.2, sx0, sx1, sy0, sy1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double dy = ((double)sy + 0.5 - pty - (y + 5.5)) / 2.2;
            double dy2 = dy * dy;
            if (dy2 > 1.0) continue;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double dx = (((double)sx + 0.5 - ptx) * pfx) / 7.5;
                double d2 = dx * dx + dy2;
                if (d2 > 1.0) continue;
                double d = std::sqrt(d2);
                int32_t col = d < 0.45 ? khss_WHITE : (d < 0.75 ? pal[6] : (d < 0.9 ? pal[5] : pal[3]));
                khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, col, fd);
            }
        }
    } else if (mode == 3) {
        int back = pi[5], rrid = pi[6];
        double qx = pf[5], qy = pf[6], qa = pf[7], qsize = pf[8], qlift = pf[9];
        double R = std::max(0.9, qsize);
        double ca = std::cos(qa), sa = std::sin(qa);
        int32_t lit = color_mix((uint32_t)st[4], (uint32_t)pal[6], 0.3 + 0.6 * qlift);
        double rv[6];
        for (int i = 0; i < 6; ++i) rv[i] = h2(rrid, i);
        int sx0, sx1, sy0, sy1;
        khss_shade_bounds(pw, ph, pox, poy, ptx, pty, pfx, qx - R - 2.0, qy - R - 2.0, qx + R + 2.0, qy + R + 2.0, sx0, sx1, sy0, sy1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double y = (double)sy + 0.5 - pty;
            double dy = y - qy;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                double dx = x - qx;
                double u = dx * ca + dy * sa, v = -dx * sa + dy * ca;
                double d = std::sqrt(u * u + v * v);
                double ang = std::atan2(v, u);
                double f = khss_jmod((ang / khss_TAU) * 6.0, 6.0);
                int idx = (int)std::floor(f);
                double e = R * (0.75 + 0.35 * khss_lerp(rv[idx % 6], rv[(idx + 1) % 6], f - (double)idx));
                if (d > e + 0.8) continue;
                int32_t col;
                if (d > e) col = st[0];
                else if (back) col = dy < -0.3 * R ? st[3] : st[1];
                else if (dy < -0.45 * R) col = (qlift > 0.35 && d > e - 1.0) ? khss_WHITE : lit;
                else if (dy < -0.1 * R) col = dx < 0.0 ? st[4] : st[3];
                else if (dy > 0.35 * R) col = st[1];
                else col = st[2];
                khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, col, fd);
            }
        }
    } else if (mode == 4) {
        int back = pi[5];
        int32_t col = pi[6];
        double y = pf[5], rx = pf[6], ry = rx * 0.17;
        int n = (int)std::ceil(rx * 7.0);
        for (int i = 0; i < n; ++i) {
            double g = ((double)i / (double)n) * khss_TAU;
            double s = std::sin(g);
            if ((s >= 0.0) == (back != 0)) continue;
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, std::cos(g) * rx, y + s * ry, col, 1.0);
        }
    }
    ret_int(r_ret, khss_pack_span(ly_min, ly_max));
}

// =========================================================================
// 14. khss_scifi_laser_grid(C, L, lx0, lx1, pal, H, beams_f, pi, pf) -> span
// =========================================================================
static void fn_khss_scifi_laser_grid(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 9) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *pal = arg_pi32_const(args[4]);
    const int32_t *H = arg_pi32_const(args[5]);
    const double *B = arg_pf64_const(args[6]);
    const int32_t *pi = arg_pi32_const(args[7]);
    const double *pf = arg_pf64_const(args[8]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int64_t seed = pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], D = pf[6], PX = pf[7], TOP = pf[8], IN_V = pf[9];
    int ly_min = ph, ly_max = -1;

    // 1. Haze (60x88)
    double ph_t = t / D, ph3 = ph_t * 3.0, sin_ph = 0.4 * std::sin(khss_TAU * ph_t);
    double gA[3 * 11], gB[6 * 20];
    for (int iy = -9; iy <= 1; ++iy) for (int mx = 0; mx < 3; ++mx) gA[(iy + 9) * 3 + mx] = h3(mx, iy, seed + 7);
    for (int iy = -18; iy <= 1; ++iy) for (int mx = 0; mx < 6; ++mx) gB[(iy + 18) * 6 + mx] = h3(mx, iy, seed + 108);

    double by0 = B[1], by1 = B[5], by2 = B[9];
    double b3x0 = B[12], b3y0 = B[13], b3dx = B[14] - b3x0, b3dy = B[15] - b3y0, b3inv = 1.0 / (b3dx * b3dx + b3dy * b3dy);
    double b4x0 = B[16], b4y0 = B[17], b4dx = B[18] - b4x0, b4dy = B[19] - b4y0, b4inv = 1.0 / (b4dx * b4dx + b4dy * b4dy);
    int x_start = (int)(-IN_V) + 1, x_end = (int)IN_V;

    for (int y = -60; y < 0; ++y) {
        double py = (double)y + 0.5;
        double dh = std::min(std::fabs(py - by0), std::min(std::fabs(py - by1), std::fabs(py - by2)));
        double low = 0.35 + 0.65 * khss_clamp(((double)y + 60.0) / 50.0);
        double vy = py / 7.0 + sin_ph;
        double ly = std::floor(vy), fy = vy - ly, uy = fy * fy * (3.0 - 2.0 * fy);
        int ry_g = ((int)ly + 9) * 3;
        double vy2 = vy * 2.0, ly2 = std::floor(vy2), fy2 = vy2 - ly2, uy2 = fy2 * fy2 * (3.0 - 2.0 * fy2);
        int ry2_g = ((int)ly2 + 18) * 6;
        double b3py = (py - b3y0) * b3dy, b4py = (py - b4y0) * b4dy;
        int ry_s = (int)std::floor(pty + (double)y + 0.5) - poy;
        if (ry_s < 0 || ry_s >= ph) continue;
        int rbase = ry_s * pw;
        for (int x = x_start; x < x_end; ++x) {
            double px = (double)x + 0.5;
            double d = dh;
            double u3 = khss_clamp(((px - b3x0) * b3dx + b3py) * b3inv);
            double e3x = b3x0 + b3dx * u3 - px, e3y = b3y0 + b3dy * u3 - py;
            double d3 = std::sqrt(e3x * e3x + e3y * e3y);
            if (d3 < d) d = d3;
            double u4 = khss_clamp(((px - b4x0) * b4dx + b4py) * b4inv);
            double e4x = b4x0 + b4dx * u4 - px, e4y = b4y0 + b4dy * u4 - py;
            double d4 = std::sqrt(e4x * e4x + e4y * e4y);
            if (d4 < d) d = d4;
            if (d > 11.0) continue;
            double vx = px / 18.0 + ph3;
            int lx = (int)std::floor(vx);
            double fx = vx - (double)lx, ux = fx * fx * (3.0 - 2.0 * fx);
            int mx0 = ((lx % 3) + 3) % 3, mx1 = (((lx + 1) % 3) + 3) % 3;
            double w0 = gA[ry_g + mx0] + (gA[ry_g + mx1] - gA[ry_g + mx0]) * ux;
            double w1 = gA[ry_g + 3 + mx0] + (gA[ry_g + 3 + mx1] - gA[ry_g + 3 + mx0]) * ux;
            double n0 = (w0 + (w1 - w0) * uy) * 2.0 - 1.0;
            double vx2 = vx * 2.0;
            int lx2 = (int)std::floor(vx2);
            double fx2 = vx2 - (double)lx2, ux2 = fx2 * fx2 * (3.0 - 2.0 * fx2);
            int qx0 = ((lx2 % 6) + 6) % 6, qx1 = (((lx2 + 1) % 6) + 6) % 6;
            double z0 = gB[ry2_g + qx0] + (gB[ry2_g + qx1] - gB[ry2_g + qx0]) * ux2;
            double z1 = gB[ry2_g + 6 + qx0] + (gB[ry2_g + 6 + qx1] - gB[ry2_g + 6 + qx0]) * ux2;
            double n1 = (z0 + (z1 - z0) * uy2) * 2.0 - 1.0;
            double n = 0.5 + 0.5 * ((n0 * 0.5 + n1 * 0.25) / 0.75);
            double dens = khss_clamp((n - 0.42) * 2.2) * low;
            if (dens <= 0.02) continue;
            double lit = std::exp(-d / 4.5);
            int32_t bc = lit > 0.5 ? pal[4] : (lit > 0.15 ? pal[3] : pal[1]);
            double ba = (dens * 0.8 * lit) * fd;
            if (ba > 0.004) {
                int rx_s = (int)std::floor(ptx + ((double)x + 0.5) * pfx) - pox;
                if (rx_s >= 0 && rx_s < pw) {
                    uint32_t cu = (uint32_t)bc;
                    int32_t emp = (int32_t)((((uint32_t)(int)(ba * 255.0) & 255u) << 24) | (cu & 0xFFFFFFu));
                    blend_px_inline(Cbuf, rbase + rx_s, cu, (double)((cu >> 16) & 255u), (double)((cu >> 8) & 255u), (double)(cu & 255u), ba, 1.0 - ba, emp);
                }
            }
        }
    }

    // 2. Both posts
    const double slide_by[3] = {by0, by1, by2};
    for (int s = -1; s <= 1; s += 2) {
        double x0 = (double)s * PX - 4.0;
        for (int y = (int)TOP + 4; y < 0; ++y) {
            double glint = 0.0;
            for (int bi = 0; bi < 3; ++bi) {
                double d = ((double)y - slide_by[bi]) / 2.5;
                glint = std::max(glint, std::exp(-(d * d)));
            }
            for (int i = 0; i < 8; ++i) {
                bool inner = s < 0 ? (i >= 6) : (i <= 1);
                int32_t col = (i == 0 || i == 7) ? H[0] : (i == 1 ? H[4] : (i == 2 ? H[3] : (i == 4 ? H[1] : (i == 6 ? H[2] : H[3]))));
                if (inner && i != 0 && i != 7 && glint > 0.35) col = glint > 0.75 ? pal[5] : pal[3];
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x0 + (double)i, (double)y, col, 1.0);
            }
        }
        for (int y2 = (int)TOP + 12; y2 < -4; y2 += 9) put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x0 + 3.0, (double)y2, H[5], 1.0);
        for (int y = (int)TOP; y < (int)TOP + 10; ++y) {
            for (int i = -1; i < 9; ++i) {
                int32_t col = (i == -1 || i == 8 || y == (int)TOP || y == (int)TOP + 9) ? H[0] : (y == (int)TOP + 1 ? H[5] : (i < 3 ? H[4] : H[2]));
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x0 + (double)i, (double)y, col, 1.0);
            }
        }
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)s * IN_V, TOP + 6.0, khss_WHITE, 1.0);
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)s * IN_V, TOP + 5.0, pal[5], 1.0);
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)s * IN_V, TOP + 7.0, pal[4], 1.0);
        for (int i = -3; i < 11; ++i) {
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x0 + (double)i, -2.0, (i == -3 || i == 10) ? H[0] : H[4], 1.0);
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x0 + (double)i, -1.0, (i == -3 || i == 10) ? H[0] : H[2], 1.0);
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x0 + (double)i, 0.0, H[1], 1.0);
        }
        for (int bi = 0; bi < 3; ++bi) {
            int y = (int)jround(slide_by[bi]);
            for (int j = -2; j <= 2; ++j) {
                for (int i = 0; i < 4; ++i) {
                    double bx = s < 0 ? (x0 + 5.0 + (double)i) : (x0 - 1.0 + (double)i);
                    int32_t col = (std::abs(j) == 2 || i == (s < 0 ? 3 : 0)) ? H[0] : (j < 0 ? H[5] : H[3]);
                    put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, bx, (double)(y + j), col, 1.0);
                }
            }
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)s * IN_V, (double)y, khss_WHITE, 1.0);
            sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)s * IN_V, (double)y, 7.0, pal[4], 0.55, ly_min, ly_max);
        }
        sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)s * IN_V, TOP + 6.0, 8.0, pal[4], 0.55, ly_min, ly_max);
    }

    // 3. All 5 lasers
    double lg0[4 * 8], lg1[8 * 14], lg2[16 * 26];
    for (int iy = -6; iy <= 1; ++iy) for (int mx = 0; mx < 4; ++mx) lg0[(iy + 6) * 4 + mx] = h3(mx, iy, seed);
    for (int iy = -12; iy <= 1; ++iy) for (int mx = 0; mx < 8; ++mx) lg1[(iy + 12) * 8 + mx] = h3(mx, iy, seed + 101);
    for (int iy = -24; iy <= 1; ++iy) for (int mx = 0; mx < 16; ++mx) lg2[(iy + 24) * 16 + mx] = h3(mx, iy, seed + 202);
    auto tile_l = [](const double *g, int pxi, int iy0, double x, double y) -> double {
        double ix = std::floor(x), fx = x - ix, ux = fx * fx * (3.0 - 2.0 * fx);
        double iy = std::floor(y), fy = y - iy, uy = fy * fy * (3.0 - 2.0 * fy);
        int o = ((int)iy - iy0) * pxi;
        int m0 = (int)khss_fposmod(ix, (double)pxi), m1 = (int)khss_fposmod(ix + 1.0, (double)pxi);
        double l0 = g[o + m0] + (g[o + m1] - g[o + m0]) * ux;
        double l1 = g[o + pxi + m0] + (g[o + pxi + m1] - g[o + pxi + m0]) * ux;
        return (l0 + (l1 - l0) * uy) * 2.0 - 1.0;
    };
    double st_g = ph_t * 4.0;
    for (int bi = 0; bi < 5; ++bi) {
        double x0 = B[bi * 4 + 0], y0 = B[bi * 4 + 1], x1 = B[bi * 4 + 2], y1 = B[bi * 4 + 3];
        bool steep = std::fabs(y1 - y0) > std::fabs(x1 - x0);
        double ox = steep ? 1.0 : 0.0, oy = steep ? 0.0 : 1.0;
        sp_line_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x0 - ox, y0 - oy, x1 - ox, y1 - oy, pal[4], 1.0);
        sp_line_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x0 + ox, y0 + oy, x1 + ox, y1 + oy, pal[3], 1.0);
        int sx = (int)std::floor(ptx + (std::floor(x0) + 0.5) * pfx);
        int sy = (int)std::floor(pty + std::floor(y0) + 0.5);
        int ex = (int)std::floor(ptx + (std::floor(x1) + 0.5) * pfx);
        int ey = (int)std::floor(pty + std::floor(y1) + 0.5);
        int dx = std::abs(ex - sx), dy = -std::abs(ey - sy);
        int stepx = sx < ex ? 1 : -1, stepy = sy < ey ? 1 : -1;
        int nsteps = std::max(dx, -dy);
        if (nsteps == 0) nsteps = 1;
        double inv_n = 1.0 / (double)nsteps;
        int err_v = dx + dy, k = 0;
        for (;;) {
            double u = (double)k * inv_n;
            ++k;
            int32_t col = khss_jmod(u * 5.0 - t * 3.0, 1.0) < 0.12 ? pal[6] : khss_WHITE;
            khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, col, fd);
            if (sx == ex && sy == ey) break;
            int e2 = 2 * err_v;
            if (e2 >= dy) { err_v += dy; sx += stepx; }
            if (e2 <= dx) { err_v += dx; sy += stepy; }
        }
        double L = std::sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0));
        for (double d = 0.0; d <= L; d += 5.0) {
            double x = khss_lerp(x0, x1, d / L), y = khss_lerp(y0, y1, d / L);
            double xb = x / 14.0 + st_g, yb = y / 10.0;
            double s0 = tile_l(lg0, 4, -6, xb, yb) * 0.5 + tile_l(lg1, 8, -12, xb * 2.0, yb * 2.0) * 0.25 + tile_l(lg2, 16, -24, xb * 4.0, yb * 4.0) * 0.125;
            double h = 0.5 + 0.5 * (s0 / 0.875);
            sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 6.0 + 4.0 * h, pal[3], 0.14 + 0.3 * h * h, ly_min, ly_max);
        }
    }

    // 4. 90 dust motes
    for (int i = 0; i < 90; ++i) {
        double x = (h2(seed, i) * 2.0 - 1.0) * (IN_V - 3.0) + 4.0 * std::sin(khss_TAU * ph_t + (double)i);
        double y = -2.0 - h3(seed, i, 1) * 62.0 + 3.0 * std::sin(khss_TAU * 2.0 * ph_t + (double)i * 1.7);
        double d = 9.0;
        for (int bi = 0; bi < 5; ++bi) {
            double bx0 = B[bi * 4 + 0], by0_b = B[bi * 4 + 1], bdx = B[bi * 4 + 2] - bx0, bdy = B[bi * 4 + 3] - by0_b;
            double u = khss_clamp(((x - bx0) * bdx + (y - by0_b) * bdy) / (bdx * bdx + bdy * bdy));
            double ex = bx0 + bdx * u - x, ey = by0_b + bdy * u - y;
            double dd = std::sqrt(ex * ex + ey * ey);
            if (dd < d) d = dd;
        }
        if (d < 1.6) {
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, d < 0.9 ? khss_WHITE : pal[6], 1.0);
            sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 3.0, pal[5], 0.45, ly_min, ly_max);
        }
    }
    ret_int(r_ret, khss_pack_span(ly_min, ly_max));
}

// =========================================================================
// 15. khss_scifi_teleporter_pad(C, L, lx0, lx1, pal, H, pi, pf) -> span
// =========================================================================
static void fn_khss_scifi_teleporter_pad(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 8) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *pal = arg_pi32_const(args[4]);
    const int32_t *H = arg_pi32_const(args[5]);
    const int32_t *pi = arg_pi32_const(args[6]);
    const double *pf = arg_pf64_const(args[7]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], mode = pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], D = pf[6], RX = pf[7], RY = pf[8], PY = pf[9], IN_V = pf[10], HIGH = pf[11];
    int ly_min = ph, ly_max = -1;

    auto draw_lift = [&](bool near) {
        for (int i = 0; i < 4; ++i) {
            double k = khss_jmod(t - ((double)i / 4.0) * D, D) / 1.25;
            if (k >= 1.0) continue;
            double y = khss_lerp(PY, HIGH + 12.0, std::pow(k, 0.85));
            double rx = RX * IN_V * (1.0 + 0.08 * k);
            double ry = rx * (RY / RX);
            int32_t c = k < 0.12 ? khss_WHITE : (k < 0.4 ? pal[6] : (k < 0.65 ? pal[5] : (k < 0.85 ? pal[4] : pal[3])));
            double glint = std::fmod((double)i * 0.37 + k * 1.5, 1.0) * khss_TAU;
            int n = (int)std::ceil(rx * 7.0);
            for (int j = 0; j < n; ++j) {
                double g = ((double)j / (double)n) * khss_TAU;
                double sg = std::sin(g);
                if ((sg >= 0.0) != near) continue;
                double x = std::cos(g) * rx, yy = y + sg * ry;
                bool hot = std::fabs(std::fmod(g - glint + khss_PI * 3.0, khss_TAU) - khss_PI) < 0.25;
                if (k > 0.85 && (j & 1) != 0) continue;
                int32_t col = (hot && k < 0.8) ? khss_WHITE : (near ? c : (k < 0.4 ? pal[5] : pal[3]));
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, yy, col, 1.0);
                if (k < 0.3) put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, yy + 1.0, near ? pal[5] : pal[3], 1.0);
            }
            if (near) sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, 0.0, y + ry * 0.5, rx + 8.0, pal[4], 0.22 * (1.0 - k), ly_min, ly_max);
        }
    };

    if (mode == 0) {
        double ph_t = t / D;
        int sx0, sx1, sy0, sy1;
        khss_shade_bounds(pw, ph, pox, poy, ptx, pty, pfx, -RX - 1.0, PY - RY - 1.0, RX + 1.0, 2.0, sx0, sx1, sy0, sy1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double y = (double)sy + 0.5 - pty;
            double v = (y - PY) / RY;
            double v2 = v * v;
            double v3 = (y - 3.0 - PY) / RY;
            double v32 = v3 * v3;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                double u = x / RX;
                double d = std::sqrt(u * u + v2);
                int32_t col = 0;
                if (d > 1.0) {
                    if (std::fabs(x) <= RX && y > PY && y <= 1.0 && std::sqrt(u * u + v32) <= 1.0) {
                        col = (y == 1.0 || std::fabs(x) > RX - 1.0) ? H[0] : (x < -RX * 0.4 ? H[3] : (x > RX * 0.4 ? H[1] : H[2]));
                    }
                } else if (d > 0.97) {
                    col = H[0];
                } else if (d > IN_V) {
                    col = std::fabs(d - (IN_V + 0.1)) < 0.03 ? H[1] : (d < IN_V + 0.03 ? pal[3] : (v < -0.3 ? H[5] : (v < 0.2 ? H[4] : H[3])));
                } else {
                    double r = d / IN_V;
                    bool ring = khss_jmod(r * 3.0 - ph_t * 3.0, 1.0) < 0.16;
                    double heat = std::pow(1.0 - r, 1.5);
                    if (r > 0.94) col = pal[3];
                    else if (ring) col = heat > 0.3 ? khss_WHITE : pal[6];
                    else col = heat > 0.55 ? pal[6] : (heat > 0.25 ? pal[5] : (r > 0.8 ? pal[3] : pal[4]));
                }
                if (col != 0) khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, col, fd);
            }
        }
        for (int i = 0; i < 10; ++i) {
            double a = ((double)i / 10.0) * khss_TAU + 0.15;
            double x = std::cos(a) * RX * 0.885, y = PY + std::sin(a) * RY * 0.885;
            double kk = 0.5 + 0.5 * std::cos(khss_TAU * (2.0 * ph_t - (double)i / 10.0));
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, kk > 0.7 ? khss_WHITE : (kk > 0.4 ? pal[5] : pal[2]), 1.0);
            if (kk > 0.5) sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 4.0, pal[4], 0.35 * kk, ly_min, ly_max);
        }
        double W = RX * IN_V;
        int xl = (int)std::floor(-W), xr = (int)std::ceil(W);
        double inv_W = 1.0 / W;
        for (int y = (int)HIGH; y < (int)PY; ++y) {
            double v = ((double)y - PY) / (HIGH - PY);
            double fade = std::pow(1.0 - v, 1.6);
            double omv4 = std::pow(1.0 - v, 4.0) * 0.12;
            for (int x = xl; x <= xr; ++x) {
                double q = std::fabs((double)x + 0.5) * inv_W;
                if (q > 1.0) continue;
                double q2 = q * q;
                sp_blend_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x + 0.5, (double)y + 0.5, q > 0.9 ? pal[6] : pal[5], fade * (0.07 + 0.26 * q2 * q2 + omv4));
            }
        }
    } else if (mode == 1) {
        draw_lift(false);
    } else {
        draw_lift(true);
    }
    ret_int(r_ret, khss_pack_span(ly_min, ly_max));
}

// =========================================================================
// 16. khss_scifi_jetpack(C, L, lx0, lx1, F, H, pi, pf) -> span
// =========================================================================
static void fn_khss_scifi_jetpack(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 8) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *F = arg_pi32_const(args[4]);
    const int32_t *H = arg_pi32_const(args[5]);
    const int32_t *pi = arg_pi32_const(args[6]);
    const double *pf = arg_pf64_const(args[7]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], f_idx = pi[4];
    int64_t seed = pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double ph_t = pf[5], dy = pf[6], o_len = pf[7], GAP = pf[8];
    int ly_min = ph, ly_max = -1;

    for (int s = -1; s <= 1; s += 2) {
        double cx = (double)s * GAP + (h3(seed, f_idx, s) < 0.15 ? (double)s * 0.5 : 0.0);
        double L = o_len * (0.92 + 0.08 * std::sin(khss_TAU * 7.0 * ph_t + (double)s) + 0.06 * (h4(seed, f_idx, s, 1) - 0.5));
        int sx0, sx1, sy0, sy1;
        khss_shade_bounds(pw, ph, pox, poy, ptx, pty, pfx, cx - 7.0, dy, cx + 7.0, dy + L + 4.0, sx0, sx1, sy0, sy1);
        int64_t nseed = seed + (s > 0 ? 9 : 0);
        double s5 = (double)s * 5.0, ph20 = ph_t * 20.0;
        for (int sy = sy0; sy <= sy1; ++sy) {
            double y = (double)sy + 0.5 - pty;
            double v = (y - dy) / L;
            if (v > 1.15) continue;
            double w = khss_lerp(3.4, 0.6, v) + 1.4 * std::sin(v * khss_PI) * (v < 1.0 ? 1.0 : 0.0);
            double ny = (y - dy) * 0.25 - ph20;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                double n = khss_tile_fbm((x - cx) / 3.0 + s5, ny, 0.0, 10.0, nseed, 2);
                double q = std::fabs(x - cx) / w + n * 0.45;
                if (q > 1.2) continue;
                double heat = (1.0 - v) * 1.15 - q * 0.9 + n * 0.25;
                if (q > 0.95) {
                    int32_t col = heat > 0.2 ? F[3] : F[2];
                    double al = (heat < -0.3 ? 0.5 : 1.0) * fd;
                    khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, col, al);
                    continue;
                }
                int32_t col = heat > 0.82 ? khss_WHITE : (heat > 0.62 ? F[6] : (heat > 0.42 ? F[5] : (heat > 0.22 ? F[4] : (heat > 0.02 ? F[3] : F[2]))));
                khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, col, fd);
            }
        }
        for (int i = 0; i < 3; ++i) {
            int y = (int)jround(dy + 5.0 + (double)i * 6.5 + std::sin(khss_TAU * 4.0 * ph_t + (double)i) * 0.5);
            int r = (int)jround(2.2 - (double)i * 0.45 + 0.4 * std::sin(khss_TAU * 8.0 * ph_t + (double)i * 2.0));
            if ((double)y > dy + L * 0.75 || r < 1) break;
            for (int yy = -r; yy <= r; ++yy) {
                for (int xx = -r; xx <= r; ++xx) {
                    int d = std::abs(xx) + std::abs(yy);
                    if (d <= r) put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, cx + (double)xx, (double)(y + yy), d < r ? khss_WHITE : (i == 0 ? F[6] : F[5]), 1.0);
                }
            }
            sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, cx, (double)y, 6.0, F[6], 0.35, ly_min, ly_max);
        }
        sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, cx, dy + 2.0, 9.0, khss_WHITE, 0.45, ly_min, ly_max);
        sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, cx, dy + L * 0.45, L * 0.8, F[4], 0.35, ly_min, ly_max);
    }
    // Pack
    for (int s = -1; s <= 1; s += 2) {
        double cx = (double)s * GAP;
        int sx0, sx1, sy0, sy1;
        khss_shade_bounds(pw, ph, pox, poy, ptx, pty, pfx, cx - 5.0, -24.0 + dy, cx + 5.0, -3.0 + dy, sx0, sx1, sy0, sy1);
        double top = -19.0 + dy;
        for (int sy = sy0; sy <= sy1; ++sy) {
            double y = (double)sy + 0.5 - pty;
            double v = y < top ? (y - top) / 4.5 : 0.0;
            double v2 = v * v;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                double u = (x - cx) / 4.5;
                double uv = u * u + v2;
                if (uv > 1.0) continue;
                double l = -u * 0.8 - v * 0.6;
                int32_t col = uv > 0.78 ? H[0] : (std::fabs(y - (-12.0 + dy)) < 0.6 ? H[1] : (l > 0.55 ? H[5] : (l > 0.15 ? H[4] : (l > -0.35 ? H[3] : H[2]))));
                khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, col, fd);
            }
        }
        for (int y = -3; y <= 0; ++y) {
            double w = 2.0 + (double)(y + 3) * 0.7;
            int xl = (int)std::floor(cx - w), xr = (int)std::ceil(cx + w);
            for (int x = xl; x <= xr; ++x) {
                double ax = std::fabs((double)x + 0.5 - cx);
                bool inner = ax < w - 1.2 && y >= -1;
                int32_t col = inner ? (y == 0 ? F[6] : F[4]) : (ax > w - 0.6 ? H[0] : ((double)x < cx ? H[3] : H[1]));
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y + dy, col, 1.0);
            }
        }
    }
    for (int y = -20; y < -5; ++y) {
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, -1.0, (double)y + dy, H[1], 1.0);
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, 0.0, (double)y + dy, H[2], 1.0);
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, 1.0, (double)y + dy, H[0], 1.0);
    }
    put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, 0.0, -16.0 + dy, F[5], 1.0);
    ret_int(r_ret, khss_pack_span(ly_min, ly_max));
}

// =========================================================================
// 17. khss_scifi_energy_core(C, pal, H, pi, pf) & khss_scifi_stroke_arc
// =========================================================================
static void fn_khss_scifi_energy_core(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *pal = arg_pi32_const(args[1]);
    const int32_t *H = arg_pi32_const(args[2]);
    const int32_t *pi = arg_pi32_const(args[3]);
    const double *pf = arg_pf64_const(args[4]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], mode = pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];

    if (mode == 0) {
        // Plinth
        int sx0, sx1, sy0, sy1;
        khss_shade_bounds(pw, ph, pox, poy, ptx, pty, pfx, -30.0, -10.0, 30.0, 2.0, sx0, sx1, sy0, sy1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double y = (double)sy + 0.5 - pty;
            double v = (y + 7.0) / 4.0;
            double v2 = v * v;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                double u = (x / 29.0) * (x / 29.0) + v2;
                bool top = u <= 1.0;
                bool side = std::fabs(x) <= 29.0 && y > -7.0 && y <= 0.0;
                if (!top && !side) continue;
                int32_t col = top ? (u > 0.82 ? H[0] : (y < -8.0 ? H[5] : (x < 0.0 ? H[4] : H[3])))
                                  : ((std::fabs(x) > 28.0 || y == 0.0) ? H[0] : (y == -6.0 ? H[4] : (x < -14.0 ? H[3] : (x > 14.0 ? H[1] : H[2]))));
                khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, col, fd);
            }
        }
    } else if (mode == 1) {
        // Core
        int64_t seed = pi[5];
        double ph_t = pf[4], CY = pf[5], R = pf[6], pulse = pf[7];
        int sx0, sx1, sy0, sy1;
        khss_shade_bounds(pw, ph, pox, poy, ptx, pty, pfx, -R - 2.0, CY - R - 2.0, R + 2.0, CY + R + 2.0, sx0, sx1, sy0, sy1);
        double inv_R = 1.0 / R;
        double bw = 0.05 + 0.05 * pulse;
        for (int sy = sy0; sy <= sy1; ++sy) {
            double y = (double)sy + 0.5 - pty;
            double dy = y - CY;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                double d = std::sqrt(x * x + dy * dy) * inv_R;
                if (d > 1.1) continue;
                int32_t col;
                if (d > 1.0) col = pal[2];
                else if (d > 0.9) col = (dy < -R * 0.3 && x < R * 0.3) ? pal[6] : pal[4];
                else {
                    double a = std::atan2(dy, x);
                    double n = 0.5 + 0.5 * khss_tile_fbm((a / khss_TAU) * 6.0 + ph_t * 6.0 + d * 1.5, d * 2.2 - ph_t * 4.0, 6.0, 4.0, seed, 2);
                    bool band = std::fabs(n - 0.5) < bw;
                    double heat = (1.0 - d) * (1.0 - d) + pulse * 0.45;
                    if (band) col = heat > 0.5 ? khss_WHITE : (heat > 0.2 ? pal[6] : pal[5]);
                    else col = heat > 0.7 ? pal[6] : (heat > 0.42 ? pal[5] : (heat > 0.2 ? pal[3] : (n > 0.5 ? pal[2] : pal[1])));
                }
                khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, col, fd);
            }
        }
    } else if (mode == 2) {
        // Top cap
        double TOPY = pf[4];
        int sx0, sx1, sy0, sy1;
        khss_shade_bounds(pw, ph, pox, poy, ptx, pty, pfx, -15.0, TOPY - 7.0, 15.0, TOPY, sx0, sx1, sy0, sy1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double y = (double)sy + 0.5 - pty;
            double vy = (y - TOPY) / 6.5;
            double vy2 = vy * vy;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                double d = (x / 14.5) * (x / 14.5) + vy2;
                if (d > 1.0) continue;
                double l = -x * 0.05 - (y - TOPY) * 0.12;
                int32_t col = d > 0.8 ? H[0] : (l > 0.55 ? H[5] : (l > 0.3 ? H[4] : H[3]));
                khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, col, fd);
            }
        }
    } else if (mode == 3) {
        // Orbiting ring
        int front = pi[5];
        double r = pf[4], tilt = pf[5], spin = pf[6], bead = pf[7], CY = pf[8], pulse = pf[9];
        double st = std::sin(tilt), ct = std::cos(tilt), ss = std::sin(spin), cs = std::cos(spin);
        int n = (int)std::ceil(r * 9.0);
        for (int i = 0; i < n; ++i) {
            double a = ((double)i / (double)n) * khss_TAU;
            double x0 = r * std::cos(a), z0 = r * std::sin(a);
            double y1 = -z0 * st, z1 = z0 * ct;
            double px = x0 * cs + z1 * ss;
            double py = CY - y1;
            double pz = -x0 * ss + z1 * cs;
            if ((pz >= 0.0) != (front != 0)) continue;
            double u = khss_jmod((a - bead) / khss_TAU, 1.0);
            int32_t col = u > 0.9 ? khss_WHITE : (!front ? pal[3] : ((pz > 0.5 * r || pulse > 0.6) ? pal[6] : pal[5]));
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, px, py, col, 1.0);
        }
    } else if (mode == 4) {
        // Cage hoop
        int near = pi[5];
        double y = pf[4], rx = pf[5], pulse = pf[6];
        int n = (int)std::ceil(rx * 8.0);
        for (int i = 0; i < n; ++i) {
            double g = ((double)i / (double)n) * khss_TAU;
            double s = std::sin(g);
            if ((s >= 0.0) != (near != 0)) continue;
            double x = std::cos(g) * rx, yy = y + s * 4.0;
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, yy, near ? (s > 0.6 ? H[4] : H[3]) : H[1], 1.0);
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, yy + 1.0, near ? H[1] : H[0], 1.0);
            if (near && s < 0.3) put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, yy - 1.0, pulse > 0.5 ? pal[5] : pal[3], 1.0);
        }
    }
}

static void fn_khss_scifi_stroke_arc(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 8) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *pts = arg_pf64_const(args[4]);
    const int32_t *cols = arg_pi32_const(args[5]);
    const int32_t *pi = arg_pi32_const(args[6]);
    const double *pf = arg_pf64_const(args[7]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], npts = pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4], k = pf[5], w = pf[6];
    int32_t halo = cols[0], body = cols[1], glow = cols[2];
    int ly_min = ph, ly_max = -1;
    double r0 = (k > 0.6 ? 1.6 : 1.1) * w;
    double r1 = (k > 0.6 ? 0.9 : 0.6) * w;
    for (int pass_i = 0; pass_i < 3; ++pass_i) {
        for (int i = 1; i < npts; ++i) {
            double ax = pts[(i - 1) * 2 + 0], ay = pts[(i - 1) * 2 + 1];
            double bx = pts[i * 2 + 0], by = pts[i * 2 + 1];
            double L = std::max(1.0, std::sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay)));
            for (double d = 0.0; d <= L; d += 0.5) {
                double x = ax + ((bx - ax) * d) / L, y = ay + ((by - ay) * d) / L;
                if (pass_i == 0) sp_circle_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, r0, halo, 1.0);
                else if (pass_i == 1) sp_circle_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, r1, body, 1.0);
                else if (k > 0.3) put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, khss_WHITE, 1.0);
            }
            if (pass_i == 0 && (i % 3) == 0) {
                sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, ax, ay, 9.0 * w, glow, 0.45 * k, ly_min, ly_max);
            }
        }
    }
    ret_int(r_ret, khss_pack_span(ly_min, ly_max));
}

// =========================================================================
// 18. khss_scifi_warp_out(C, L, lx0, lx1, pal, b_f, b_i, pi, pf) -> span
// =========================================================================
static void fn_khss_scifi_warp_out(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 9) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *pal = arg_pi32_const(args[4]);
    const double *bf = arg_pf64_const(args[5]);
    const int32_t *bi = arg_pi32_const(args[6]);
    const int32_t *pi = arg_pi32_const(args[7]);
    const double *pf = arg_pf64_const(args[8]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], mode = pi[4], nb = pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    int ly_min = ph, ly_max = -1;

    if (mode == 0) {
        double w = pf[5], f = pf[6], t = pf[7], TOP = pf[8], LIFT = pf[9];
        int xl = (int)std::floor(-w) - 1, xr = (int)std::ceil(w);
        double hi = 1.0 + 1.0 / w, rim = 1.0 - 1.2 / w, inv_w = 1.0 / w;
        for (int y = (int)std::floor(TOP); (double)y < f; ++y) {
            if ((double)y >= f && t >= LIFT) break;
            for (int x = xl; x <= xr; ++x) {
                double q = std::fabs((double)x + 0.5) * inv_w;
                if (q > hi) continue;
                if (w < 2.2) put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, q < 0.7 ? khss_WHITE : pal[6], 1.0);
                else if (q > 1.0) put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, pal[4], 0.5);
                else if (q > rim) put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, pal[6], 1.0);
                else sp_blend_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x + 0.5, (double)y + 0.5, pal[5], 0.12 + 0.25 * q * q);
            }
            if ((y & 7) == 0) {
                sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, 0.0, (double)y, std::min(w * 2.5 + 6.0, (double)y - TOP + 2.0), pal[4], 0.28, ly_min, ly_max);
            }
        }
    } else {
        // Draw bits: bf = [x, y, vx, vy, tr, y0, j] (stride 7), bi = [c, free, rim] (stride 3)
        double t = pf[5], FLASH = pf[6], TOP = pf[7];
        double ft40 = std::floor(t * 40.0);
        double a = t - FLASH;
        if (t >= FLASH) {
            for (int i = 0; i < nb; ++i) {
                if (bi[i * 3 + 1] != 0) continue;
                double bx = bf[i * 7 + 0], by = bf[i * 7 + 1], btr = bf[i * 7 + 4];
                int32_t bc = bi[i * 3 + 0];
                int brim = bi[i * 3 + 2];
                bool scan = khss_jmod(by + ft40, 4.0) == 0.0;
                int32_t c = a < 0.07 ? khss_WHITE : (a < 0.16 ? pal[6] : (brim ? pal[6] : color_mix((uint32_t)bc, (uint32_t)(scan ? pal[6] : pal[5]), scan ? 0.6 : 0.45)));
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, bx, by, (btr - t < 0.06) ? khss_WHITE : c, 1.0);
            }
        }
        for (int i = 0; i < nb; ++i) {
            if (bi[i * 3 + 1] == 0) continue;
            double bx = bf[i * 7 + 0], by = bf[i * 7 + 1], bvx = bf[i * 7 + 2], bvy = bf[i * 7 + 3];
            double by0 = bf[i * 7 + 5], bj = bf[i * 7 + 6];
            double L = std::min(8.0, std::fabs(bvy) * 0.02);
            double u = khss_clamp((by - TOP) / (by0 - TOP));
            int32_t head = u > 0.75 ? khss_WHITE : (u > 0.4 ? pal[6] : pal[5]);
            if (L >= 1.0 && bj < 0.33) {
                int sx = (int)std::floor(ptx + (std::floor(bx) + 0.5) * pfx);
                int sy = (int)std::floor(pty + std::floor(by) + 0.5);
                int ex = (int)std::floor(ptx + (std::floor(bx - bvx * 0.01) + 0.5) * pfx);
                int ey = (int)std::floor(pty + std::floor(by + L) + 0.5);
                int dx = std::abs(ex - sx), dy = -std::abs(ey - sy);
                int stepx = sx < ex ? 1 : -1, stepy = sy < ey ? 1 : -1;
                int nsteps = std::max(dx, -dy);
                if (nsteps == 0) nsteps = 1;
                double inv_n = 1.0 / (double)nsteps;
                int err_v = dx + dy, k = 0;
                for (;;) {
                    double s = (double)k * inv_n;
                    ++k;
                    khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, s < 0.25 ? head : (s < 0.6 ? pal[5] : pal[3]), fd);
                    if (sx == ex && sy == ey) break;
                    int e2 = 2 * err_v;
                    if (e2 >= dy) { err_v += dy; sx += stepx; }
                    if (e2 <= dx) { err_v += dx; sy += stepy; }
                }
            } else if (bj < 0.75 || u > 0.6) {
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, bx, by, bj > 0.9 ? khss_WHITE : head, 1.0);
            }
        }
    }
    ret_int(r_ret, khss_pack_span(ly_min, ly_max));
}

// =========================================================================
// 19. khss_scifi_warp_in(C, L, lx0, lx1, pal, body_i, body_f, pi, pf) -> span
// =========================================================================
static void fn_khss_scifi_warp_in(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 9) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *pal = arg_pi32_const(args[4]);
    const int32_t *bi = arg_pi32_const(args[5]);
    const double *bf = arg_pf64_const(args[6]);
    const int32_t *pi = arg_pi32_const(args[7]);
    const double *pf = arg_pf64_const(args[8]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], mode = pi[4], arg5 = pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    int ly_min = ph, ly_max = -1;

    if (mode == 0) {
        int hero = pi[5];
        int64_t seed = pi[6];
        double w = pf[5], bottom = pf[6], hollow = pf[7], thin = pf[8], t = pf[9], TOP = pf[10];
        int x_min = (int)std::floor(-w * 1.35), x_max = (int)std::ceil(w * 1.35);
        double inv_w = 1.0 / w;
        double st[5];
        for (int i = 0; i < 5; ++i) st[i] = (h2(seed, i) - 0.5) * 1.3 + 0.06 * std::sin(t * (1.5 + (double)i) + (double)(i * 2));
        for (int y = (int)std::floor(TOP); (double)y < bottom; ++y) {
            bool pulse = khss_jmod(((double)y - TOP) * 0.028 - t * 2.6, 1.0) < 0.09;
            int sy = (int)std::floor(pty + (double)y + 0.5);
            int ry = sy - poy;
            if (ry >= 0 && ry < ph) {
                for (int x = x_min; x <= x_max; ++x) {
                    double u_x = ((double)x + 0.5) * inv_w;
                    double q = std::fabs(u_x);
                    if (q > 1.35) continue;
                    int sx = (int)std::floor(ptx + ((double)x + 0.5) * pfx);
                    if (hero) {
                        int32_t col = q < 0.55 ? khss_WHITE : (q < 0.8 ? pal[6] : (q < 1.0 ? pal[5] : pal[4]));
                        khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, col, (q < 1.0 ? 1.0 : (1.35 - q) / 0.35) * fd);
                    } else if (w < 2.4) {
                        khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, q < 0.7 ? khss_WHITE : pal[6], (q < 1.0 ? 1.0 : (1.35 - q) / 0.35) * fd);
                    } else {
                        bool strand = std::fabs(u_x - st[0]) < 0.05 || std::fabs(u_x - st[1]) < 0.05 || std::fabs(u_x - st[2]) < 0.05 || std::fabs(u_x - st[3]) < 0.05 || std::fabs(u_x - st[4]) < 0.05;
                        if (q < hollow) {
                            int32_t bc = (strand || pulse) ? pal[6] : pal[5];
                            double ba = khss_clamp(0.12 + 0.3 * q * q + (strand ? 0.3 : 0.0) + (pulse ? 0.25 : 0.0) + 0.7 * thin) * fd;
                            khss_blend_raw(Cbuf, pw, ph, pox, poy, sx, sy, bc, ba);
                        } else if (q < 0.78) {
                            int lvl = std::max(0, (q < 0.22 ? 0 : (q < 0.45 ? 1 : 2)) - (pulse ? 1 : 0) - (strand ? 1 : 0));
                            khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, lvl == 0 ? khss_WHITE : pal[7 - lvl], fd);
                        } else if (q < 0.96) {
                            khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, (q > 0.86 && q < 0.93) ? khss_WHITE : pal[6], fd);
                        } else {
                            khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, q < 1.1 ? pal[5] : pal[4], ((1.35 - q) / 0.39) * fd);
                        }
                    }
                }
            }
            if ((y & 7) == 0) {
                if (hollow < 0.4) {
                    sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, 0.0, (double)y, std::min(w * 2.6 + 6.0, (double)y - TOP + 2.0), pal[4], hero ? 0.55 : 0.32, ly_min, ly_max);
                } else {
                    double r = std::min(w + 8.0, (double)y - TOP + 2.0);
                    sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, -(w + 3.0), (double)y, r, pal[4], 0.24, ly_min, ly_max);
                    sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, w + 3.0, (double)y, r, pal[4], 0.24, ly_min, ly_max);
                }
            }
        }
    } else if (mode == 1) {
        double rx = pf[5], ry = pf[6], on = pf[7];
        int xl = (int)std::floor(-rx), xr = (int)std::ceil(rx);
        for (int y = -4; y <= 4; ++y) {
            double yv = ((double)y + 0.5) / ry;
            double yv2 = yv * yv;
            for (int x = xl; x <= xr; ++x) {
                double xv = ((double)x + 0.5) / rx;
                double d = std::sqrt(xv * xv + yv2);
                if (d > 1.0) continue;
                int32_t col = d < 0.35 ? pal[7] : (d < 0.6 ? pal[6] : (d < 0.85 ? pal[5] : pal[4]));
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, col, on * khss_clamp((1.05 - d) * 2.4));
            }
        }
    } else if (mode == 2) {
        int nb = arg5;
        double t = pf[5], COOL = pf[6], SCAN0 = pf[7];
        int64_t blink = (int64_t)std::floor(t * 24.0);
        double edge_a = 0.8 * khss_smooth(SCAN0 - 0.25, SCAN0 - 0.05, t);
        for (int i = 0; i < nb; ++i) {
            int bx = bi[i * 4 + 0], by = bi[i * 4 + 1], bc = bi[i * 4 + 2], bedge = bi[i * 4 + 3];
            double bts = bf[i * 2 + 0], bj = bf[i * 2 + 1];
            double a = t - bts;
            if (a < 0.0) {
                if (bedge && h3(bx, by, blink) < 0.6) {
                    put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)bx, (double)by, pal[1], edge_a);
                }
                continue;
            }
            double k = a / COOL;
            int dx = (a < 0.06 && bj < 0.3) ? (bj < 0.15 ? -1 : 1) : 0;
            int32_t col = k < 0.18 ? khss_WHITE : (k < 0.45 ? color_mix((uint32_t)bc, (uint32_t)pal[6], 0.72) : (k < 0.75 ? color_mix((uint32_t)bc, (uint32_t)pal[5], 0.38) : bc));
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(bx + dx), (double)by, col, 1.0);
            if (k < 0.5) khss_light_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)(bx + dx), (double)by, pal[5], 0.22 * (1.0 - k / 0.5), ly_min, ly_max);
        }
    }
    ret_int(r_ret, khss_pack_span(ly_min, ly_max));
}

// =========================================================================
// 20. khss_scifi_hologram(C, pal, H, edges_f, tears_f, pi, pf)
// =========================================================================
static void fn_khss_scifi_hologram(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
#pragma STDC FP_CONTRACT OFF
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *pal = arg_pi32_const(args[1]);
    const int32_t *H = arg_pi32_const(args[2]);
    const double *edges_f = arg_pf64_const(args[3]);
    const double *tears_f = arg_pf64_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], mode = pi[4], flick = pi[5], n_tears = pi[6], n_edges = pi[7];
    int32_t SPLIT = pi[8];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];

    auto holo_put = [&](double x, double y, int32_t c, double a) {
        int yy = (int)std::floor(y);
        if (flick && (yy & 1) != 0) return;
        double dx = 0.0;
        for (int i = 0; i < n_tears; ++i) {
            if ((double)yy >= tears_f[i * 3 + 0] && (double)yy < tears_f[i * 3 + 0] + tears_f[i * 3 + 1]) {
                dx = tears_f[i * 3 + 2];
                break;
            }
        }
        if (dx != 0.0) {
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x + dx, y, SPLIT, a * 0.8);
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x + dx + (dx > 0.0 ? 1.0 : -1.0), y, c, a);
            return;
        }
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, c, a);
    };

    if (mode == 0) {
        double t = pf[4], LENS = pf[5], RAD = pf[6], top_y = pf[7];
        int sx0, sx1, sy0, sy1;
        khss_shade_bounds(pw, ph, pox, poy, ptx, pty, pfx, -16.0, -8.0, 16.0, 2.0, sx0, sx1, sy0, sy1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double y = (double)sy + 0.5 - pty;
            double v = (y + 5.0) / 3.0;
            double v2 = v * v;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                double u = (x / 15.0) * (x / 15.0) + v2;
                bool top = u <= 1.0;
                bool side = std::fabs(x) <= 15.0 && y > -5.0 && y <= 0.0;
                if (!top && !side) continue;
                int32_t col = top ? (u > 0.8 ? H[0] : (y < -6.0 ? H[5] : H[3]))
                                  : ((std::fabs(x) > 14.0 || y == 0.0) ? H[0] : (y == -4.0 ? H[4] : (x < -6.0 ? H[3] : (x > 6.0 ? H[1] : H[2]))));
                khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, col, fd);
            }
        }
        khss_shade_bounds(pw, ph, pox, poy, ptx, pty, pfx, -5.5, LENS + 0.5 - 1.6, 5.5, LENS + 0.5 + 1.6, sx0, sx1, sy0, sy1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double dy = ((double)sy + 0.5 - pty - (LENS + 0.5)) / 1.6;
            double dy2 = dy * dy;
            if (dy2 > 1.0) continue;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double dx = (((double)sx + 0.5 - ptx) * pfx) / 5.5;
                double d2 = dx * dx + dy2;
                if (d2 > 1.0) continue;
                double d = std::sqrt(d2);
                khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, d < 0.4 ? khss_WHITE : (d < 0.8 ? pal[6] : pal[4]), fd);
            }
        }
        for (int y = (int)std::ceil(top_y); y < (int)LENS; ++y) {
            double v = ((double)y - LENS) / (top_y - LENS);
            double w = khss_lerp(4.0, RAD + 4.0, v);
            bool line_on = khss_jmod((double)y + t * 24.0, 5.0) < 1.0;
            double rim = 1.0 - 1.0 / w;
            int xl = (int)std::floor(-w), xr = (int)std::ceil(w);
            double inv_w = 1.0 / w;
            for (int x = xl; x <= xr; ++x) {
                double q = std::fabs((double)x + 0.5) * inv_w;
                if (q > 1.0) continue;
                if (q > rim) holo_put((double)x, (double)y, v < 0.5 ? pal[5] : pal[4], 1.0);
                else sp_blend_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x + 0.5, (double)y + 0.5, line_on ? pal[5] : pal[4], (0.05 + 0.12 * (1.0 - v)) * (1.0 - 0.6 * q * q) + (line_on ? 0.06 : 0.0));
            }
        }
    } else {
        double scan_y = pf[4];
        for (int i = 0; i < n_edges; ++i) {
            double ax = edges_f[i * 5 + 0], ay = edges_f[i * 5 + 1];
            double bx = edges_f[i * 5 + 2], by = edges_f[i * 5 + 3], z = edges_f[i * 5 + 4];
            double L = std::sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay));
            for (double d = 0.0; d <= L; d += 0.5) {
                double x = khss_lerp(ax, bx, d / L), y = khss_lerp(ay, by, d / L);
                bool hot = std::fabs(y - scan_y) < 1.5;
                if (z < -0.15) holo_put(x, y, hot ? pal[5] : pal[3], 0.7);
                else holo_put(x, y, hot ? khss_WHITE : (z > 0.4 ? pal[6] : pal[5]), 1.0);
            }
        }
    }
}

// =========================================================================
// 21. khss_status_icon(C, R, rows_b, paint_k, paint_v, pi, pf)
// shape: 0=bitmap, 1=star, 2=heart, 3=heart_ring, 4=bird, 5=torn_bitmap
// =========================================================================
static void fn_khss_status_icon(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *R = arg_pi32_const(args[1]);
    const uint8_t *rows_b = arg_pba(args[2]);
    const int32_t *paint_k = arg_pi32_const(args[3]);
    const int32_t *paint_v = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int shape = pi[4], ext = pi[5], bw = pi[6], bh = pi[7], k_scale = pi[8], flip = pi[9], n_paint = pi[10], arg11 = pi[11];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double x = pf[4], y = pf[5], a = pf[6], p1 = pf[7], p2 = pf[8], p3 = pf[9];

    if (shape == 3) {
        // Heart ring: p1=S1, p2=u, p3=alpha
        double S1 = p1, S2 = S1 - 1.3;
        int E = (int)std::ceil(S1 * 1.2) + 1;
        auto heart_in = [](double dx, double dy, double s) -> bool {
            double u = (dx + 0.5) / s, v = (dy + 0.5) / s;
            double l1 = (u + 0.5) * (u + 0.5) + (v + 0.32) * (v + 0.32);
            double l2 = (u - 0.5) * (u - 0.5) + (v + 0.32) * (v + 0.32);
            return l1 <= 0.3025 || l2 <= 0.3025 || (v >= -0.32 && v <= 1.0 && std::fabs(u) <= 1.04 * std::pow(1.0 - (v + 0.32) / 1.32, 0.75));
        };
        int32_t col = R[0];
        for (int dy = -E; dy <= E; ++dy) {
            for (int dx = -E; dx <= E; ++dx) {
                if (heart_in((double)dx, (double)dy, S1) && !heart_in((double)dx, (double)dy, S2)) {
                    put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x + (double)dx, y + (double)dy, col, a);
                }
            }
        }
        return;
    }

    int X = (int)jround(x), Y = (int)jround(y);
    int grid_n = 2 * ext + 5;
    int off = ext + 2;
    uint8_t buf[32 * 32];
    int b_ox = (bw * k_scale) / 2, b_oy = (bh * k_scale) / 2;
    double ca = std::cos(p2), sa = std::sin(p2);
    double inv_s = (p1 != 0.0) ? (1.0 / p1) : 1.0;
    double seg5 = (2.0 * khss_PI) / 5.0;
    int64_t f_frame = (int64_t)arg11;

    auto eval_ch = [&](int dx, int dy) -> uint8_t {
        if (shape == 0) {
            int bx = (int)std::floor((double)(dx + b_ox) / (double)k_scale);
            int by = (int)std::floor((double)(dy + b_oy) / (double)k_scale);
            if (bx < 0 || by < 0 || bx >= bw || by >= bh) return 0;
            if (flip) bx = bw - 1 - bx;
            uint8_t ch = rows_b[by * bw + bx];
            return ch == '.' ? 0 : ch;
        } else if (shape == 1) {
            double fx = (double)dx + 0.5, fy = (double)dy + 0.5;
            double u = (fx * ca + fy * sa) * inv_s, v = (-fx * sa + fy * ca) * inv_s;
            double ang = std::atan2(v, u) + khss_PI * 0.5;
            double d = std::sqrt(u * u + v * v);
            double kk = 1.0 - std::fabs(khss_jmod(ang, seg5) - seg5 * 0.5) / (seg5 * 0.5);
            return (d <= 1.0 - (1.0 - p3) * std::pow(kk, 0.8)) ? (uint8_t)'#' : 0;
        } else if (shape == 2) {
            double u = ((double)dx + 0.5) * inv_s, v = ((double)dy + 0.5) * inv_s;
            double l1 = (u + 0.5) * (u + 0.5) + (v + 0.32) * (v + 0.32);
            double l2 = (u - 0.5) * (u - 0.5) + (v + 0.32) * (v + 0.32);
            bool ok = l1 <= 0.3025 || l2 <= 0.3025 || (v >= -0.32 && v <= 1.0 && std::fabs(u) <= 1.04 * std::pow(1.0 - (v + 0.32) / 1.32, 0.75));
            return ok ? (uint8_t)'#' : 0;
        } else if (shape == 4) {
            int ddx = flip ? -dx : dx;
            double fx = (double)ddx + 0.5, fy = (double)dy + 0.5;
            if (ddx == 3 && dy == -2) return (uint8_t)'e';
            if ((ddx == 5 || ddx == 4) && dy == -1) return (ddx == 5) ? (uint8_t)'b' : (uint8_t)'#';
            if (arg11 != 0) {
                if ((ddx == -1 && (dy == -1 || dy == -2)) || (ddx == -2 && (dy == -2 || dy == -3)) || (ddx == -3 && (dy == -3 || dy == -4))) return (uint8_t)'w';
            } else {
                if ((ddx == -1 && (dy == 1 || dy == 2)) || (ddx == -2 && (dy == 2 || dy == 3)) || (ddx == 0 && dy == 1)) return (uint8_t)'w';
            }
            if ((fx / 3.3) * (fx / 3.3) + ((fy - 0.6) / 1.9) * ((fy - 0.6) / 1.9) <= 1.0 || (fx - 2.8) * (fx - 2.8) + (fy + 1.2) * (fy + 1.2) <= 2.89) return (uint8_t)'#';
            if ((ddx == -4 && (dy == -1 || dy == 0)) || (ddx == -5 && dy == -1)) return (uint8_t)'#';
            return 0;
        } else {
            int row = dy + 6;
            int shift = 0;
            if (p1 > 0.0 && h3(f_frame, (int64_t)(row >> 1), 7) < p1 * 0.8) {
                shift = (int)jround((h3(f_frame, (int64_t)row, 9) - 0.5) * 6.0 * p1);
            }
            int bx = (int)std::floor((double)(dx - shift + b_ox) / (double)k_scale);
            int by = (int)std::floor((double)(dy + b_oy) / (double)k_scale);
            if (bx < 0 || by < 0 || bx >= bw || by >= bh) return 0;
            uint8_t ch = rows_b[by * bw + bx];
            return ch == '.' ? 0 : ch;
        }
    };

    for (int gy = 0; gy < grid_n; ++gy) {
        int dy = gy - off;
        for (int gx = 0; gx < grid_n; ++gx) {
            buf[gy * grid_n + gx] = eval_ch(gx - off, dy);
        }
    }
    for (int dy = -ext - 1; dy <= ext + 1; ++dy) {
        int gy = dy + off;
        for (int dx = -ext - 1; dx <= ext + 1; ++dx) {
            int gx = dx + off;
            uint8_t ch = buf[gy * grid_n + gx];
            int32_t col = 0;
            if (ch != 0) {
                bool painted = false;
                for (int pi_i = 0; pi_i < n_paint; ++pi_i) {
                    if ((uint8_t)paint_k[pi_i] == ch) { col = paint_v[pi_i]; painted = true; break; }
                }
                if (!painted) {
                    bool top = buf[(gy - 1) * grid_n + gx] == 0;
                    bool left = buf[gy * grid_n + (gx - 1)] == 0;
                    bool bottom = buf[(gy + 1) * grid_n + gx] == 0;
                    bool right = buf[gy * grid_n + (gx + 1)] == 0;
                    col = (top || left) ? R[3] : ((bottom || right) ? R[1] : R[2]);
                }
            } else if (R[0] != 0 && (buf[gy * grid_n + (gx - 1)] != 0 || buf[gy * grid_n + (gx + 1)] != 0 || buf[(gy - 1) * grid_n + gx] != 0 || buf[(gy + 1) * grid_n + gx] != 0)) {
                col = R[0];
            } else {
                continue;
            }
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(X + dx), (double)(Y + dy), col, a);
        }
    }
}

// =========================================================================
// 22. khss_status_effects(C, L, lx0, lx1, pal, body_xy, a_px, aux_f, pi, pf) -> span
// mode: 0=floor ellipse light shade, 1=burning flash+scorch, 2=poisoned body, 3=cursed stain+glow
// =========================================================================
static void fn_khss_status_effects(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 10) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *pal = arg_pi32_const(args[4]);
    const int32_t *body_xy = arg_pi32_const(args[5]);
    const int32_t *a_px = arg_pi32_const(args[6]);
    const double *aux_f = arg_pf64_const(args[7]);
    const int32_t *pi = arg_pi32_const(args[8]);
    const double *pf = arg_pf64_const(args[9]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], mode = pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    int ly_min = ph, ly_max = -1;

    if (mode == 0) {
        int32_t lcol = pi[5];
        double x0 = pf[5], y0 = pf[6], x1 = pf[7], y1 = pf[8];
        double cx = pf[9], cy = pf[10], rx = pf[11], ry = pf[12], k_scale = pf[13];
        int sx0, sx1, sy0, sy1;
        khss_shade_bounds(pw, ph, pox, poy, ptx, pty, pfx, x0, y0, x1, y1, sx0, sx1, sy0, sy1);
        double inv_rx = 1.0 / rx, inv_ry = 1.0 / ry;
        for (int sy = sy0; sy <= sy1; ++sy) {
            double dy = ((double)sy + 0.5 - pty - cy) * inv_ry;
            double dy2 = dy * dy;
            if (dy2 >= 1.0) continue;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double dx = (((double)sx + 0.5 - ptx) * pfx - cx) * inv_rx;
                double d2 = dx * dx + dy2;
                if (d2 >= 1.0) continue;
                double omd = 1.0 - std::sqrt(d2);
                khss_add_raw(Lbuf, lx0, lx1, pw, ph, pox, poy, sx, sy, lcol, k_scale * omd * omd * lk, ly_min, ly_max);
            }
        }
    } else if (mode == 1) {
        // Burning: body flash + scorch spots
        int nb = pi[5], ax = pi[6], ay = pi[7], nsc = pi[8];
        int32_t f3 = pal[3], f4 = pal[4], ch0 = pi[9], ch1 = pi[10];
        double ph_v = pf[5], t = pf[6];
        if (ph_v < 0.034) {
            for (int i = 0; i < nb; ++i) {
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(ax + body_xy[i * 2]), (double)(ay + body_xy[i * 2 + 1]), khss_WHITE, 1.0);
            }
        } else if (ph_v < 0.22) {
            double k = 1.0 - (ph_v - 0.034) / 0.186;
            for (int i = 0; i < nb; ++i) {
                sp_blend_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(ax + body_xy[i * 2]), (double)(ay + body_xy[i * 2 + 1]), f4, 0.55 * k);
            }
        }
        double grow = khss_clamp(ph_v / 0.14);
        double fade = 1.0 - khss_clamp((ph_v - 0.25) / 0.33);
        int64_t t20 = (int64_t)std::floor(t * 20.0);
        if (fade > 0.0) {
            for (int si = 0; si < nsc; ++si) {
                double scx = aux_f[si * 3 + 0], scy = aux_f[si * 3 + 1], r = aux_f[si * 3 + 2] * (0.4 + 0.6 * grow);
                for (int i = 0; i < nb; ++i) {
                    int mx = body_xy[i * 2], my = body_xy[i * 2 + 1];
                    double x = (double)(ax + mx) + 0.5, y = (double)(ay + my) + 0.5;
                    double dx = x - scx, dy = (y - scy) * 1.2;
                    double d = std::sqrt(dx * dx + dy * dy) + h3(mx, my, 7) * 0.9;
                    if (d > r) continue;
                    if (d > r - 1.0) {
                        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x - 0.5, y - 0.5, h3(mx, my, t20) < 0.5 ? f3 : f4, fade * 1.2);
                    } else {
                        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x - 0.5, y - 0.5, d < r * 0.5 ? ch0 : ch1, fade * 1.1);
                    }
                }
                sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, scx, scy, 6.0, f4, 0.3 * fade, ly_min, ly_max);
            }
        }
    } else if (mode == 2) {
        // Poisoned body wave recolor
        int nb = pi[5], ax = pi[6], ay = pi[7], aw = pi[8], ah = pi[9], has_px = pi[10];
        double t = pf[5], D = pf[6], ph_v = pf[7];
        double lean = 1.3 * std::sin((t / D) * khss_TAU);
        double w = (ph_v < 0.12) ? std::sin((ph_v / 0.12) * khss_PI) : 0.0;
        double inv_H = 1.0 / (double)ah;
        double t2d = (t / D) * 2.0;
        int32_t gray = khss_rgb(107, 107, 107);
        for (int i = 0; i < nb; ++i) {
            int mx = body_xy[i * 2], my = body_xy[i * 2 + 1];
            uint32_t c = has_px ? (uint32_t)a_px[my * aw + mx] : (uint32_t)gray;
            double l = khss_luma(c);
            double wave = 0.5 + 0.5 * std::sin(khss_TAU * (((double)my * inv_H) * 1.6 + t2d));
            int idx = (int)jround(l * 6.2) + 1;
            if (idx < 1) idx = 1; else if (idx > 7) idx = 7;
            int32_t sick = pal[idx];
            double k = 0.22 + 0.4 * wave * wave;
            int32_t target = (wave > 0.85 && l > 0.4) ? color_mix((uint32_t)sick, (uint32_t)pal[6], 0.3) : sick;
            int off_x = (int)jround(lean * (1.0 - (double)my * inv_H) + w * std::sin((double)my * 0.42 + ph_v * 40.0));
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(ax + mx + off_x), (double)(ay + my), color_mix(c, (uint32_t)target, k), 1.0);
        }
    } else if (mode == 3) {
        // Cursed stain + reach glow
        int nb = pi[5], ax = pi[6], ay = pi[7], aw = pi[8], ah = pi[9], has_px = pi[10];
        int64_t seed = pi[11];
        double t = pf[5], D = pf[6];
        double tide = 0.3 + 0.12 * std::sin((t / D) * khss_TAU);
        double ty_f = (t / D) * 4.0;
        std::vector<double> lv_col((size_t)aw);
        for (int mx = 0; mx < aw; ++mx) {
            lv_col[mx] = tide + 0.13 * khss_tile_fbm((double)mx * 0.35, ty_f, 0.0, 4.0, seed, 2);
        }
        double inv_H = 1.0 / (double)ah;
        int32_t gray = khss_rgb(107, 107, 107);
        for (int i = 0; i < nb; ++i) {
            int mx = body_xy[i * 2], my = body_xy[i * 2 + 1];
            double up = 1.0 - ((double)my + 0.5) * inv_H;
            double lv = lv_col[mx];
            if (up > lv + 0.035) continue;
            int32_t col;
            if (up > lv - 0.02) col = pal[6];
            else if (up > lv - 0.06) col = pal[4];
            else {
                uint32_t c = has_px ? (uint32_t)a_px[my * aw + mx] : (uint32_t)gray;
                col = color_mix((uint32_t)pal[1], (uint32_t)pal[3], khss_clamp(khss_luma(c) * 1.6));
            }
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(ax + mx), (double)(ay + my), col, 1.0);
        }
        // aux_f carries mask byte presence via a_px when has_px or separate? Actually pass mask via aux_f or just test in GD! Wait: check glow per column using a_px!=0 when has_px!
        for (int mx = 0; mx < aw; ++mx) {
            int my = (int)std::floor((1.0 - lv_col[mx]) * (double)ah);
            if (my >= 0 && my < ah && aux_f[my * aw + mx] > 0.0) {
                sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)(ax + mx), (double)(ay + my), 4.0, pal[5], 0.14, ly_min, ly_max);
            }
        }
    } else if (mode == 4) {
        // Frozen body frost recolor
        int nb = pi[5], ax = pi[6], ay = pi[7], aw = pi[8], ah = pi[9], has_px = pi[10], dx_sh = pi[11];
        int32_t gray = khss_rgb(107, 107, 107);
        auto on_m = [&](int x, int y) -> bool {
            return x >= 0 && y >= 0 && x < aw && y < ah && aux_f[y * aw + x] > 0.0;
        };
        double half_h = (double)ah * 0.5;
        for (int i = 0; i < nb; ++i) {
            int mx = body_xy[i * 2], my = body_xy[i * 2 + 1];
            uint32_t c = has_px ? (uint32_t)a_px[my * aw + mx] : (uint32_t)gray;
            double lit = khss_luma(c);
            int idx = (int)jround(lit * 5.6) + 1;
            if (idx < 1) idx = 1; else if (idx > 7) idx = 7;
            int32_t ice = pal[idx];
            bool no_l = !on_m(mx - 1, my);
            bool rim = no_l || !on_m(mx, my - 1) || !on_m(mx + 1, my);
            int32_t col = (rim && lit < 0.3 && ((double)my < half_h || no_l)) ? pal[5] : ((rim && lit < 0.3) ? pal[3] : color_mix(c, (uint32_t)ice, 0.38));
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(ax + mx + dx_sh), (double)(ay + my), col, 1.0);
        }
    }
    ret_int(r_ret, khss_pack_span(ly_min, ly_max));
}

// =========================================================================
// 23. khss_ice_freeze(C, L, lx0, lx1, col, arr_i, arr_f, pi, pf) -> span
// mode: 0=_floor_frost, 1=_draw_character, 2=_draw_block facets
// =========================================================================
static void fn_khss_ice_freeze(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 9) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *col = arg_pi32_const(args[4]);
    const int32_t *arr_i = arg_pi32_const(args[5]);
    const double *arr_f = arg_pf64_const(args[6]);
    const int32_t *pi = arg_pi32_const(args[7]);
    const double *pf = arg_pf64_const(args[8]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], mode = pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    int ly_min = ph, ly_max = -1;

    if (mode == 0) {
        double t = pf[5], out = pf[6], REACH = pf[7], SNAP = pf[8];
        int iR = (int)REACH;
        for (int x = -iR; x <= iR; ++x) {
            double d = std::fabs((double)x + 0.5) / REACH;
            double arrive = SNAP * (1.0 - d);
            double age = t - arrive;
            if (age < 0.0) continue;
            double a = out * khss_clamp((1.12 - d) / 0.2);
            if (a <= 0.0) continue;
            double g = khss_smooth(0.0, 0.4, age);
            double h = h2(x, 31);
            int s = x < 0 ? -1 : 1;
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, 0.0, (age < 0.05 || h < 0.3) ? khss_WHITE : col[6], a);
            if (h < 0.55) {
                int L = (int)jround(g * (1.0 + h2(x, 7) * 3.4) * (1.0 - d * 0.55));
                for (int j = 1; j <= L; ++j) put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)(-j), j == L ? khss_WHITE : col[5], a);
                if (L >= 2) put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(x + s), (double)(-L + 1), col[6], a);
                if (L >= 4) put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(x - s), (double)(-L + 2), col[5], a);
            }
            double D = g * (2.0 + h2(x, 11) * 4.0) * (1.0 - d * 0.5);
            for (double j2 = 1.0; j2 <= D; j2 += 1.0) {
                int32_t c = h2(x * 13 + (int)j2, 5) < 0.07 ? khss_WHITE : (j2 < 2.0 ? col[5] : (j2 < 4.0 ? col[4] : col[3]));
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, j2, c, a * (1.05 - j2 / (D + 1.0)));
            }
        }
    } else if (mode == 1) {
        // _draw_character: arr_i = [x, y, ice_col] (stride 3, n_ord), arr_f = [reach] (n_ord)
        int n_ord = pi[5], ax = pi[6], ay = pi[7], after_burst = pi[8];
        double t = pf[5], thaw = pf[6];
        for (int k = 0; k < n_ord; ++k) {
            double age = t - arr_f[k];
            if (age < 0.0) break;
            int x = arr_i[k * 3 + 0], y = arr_i[k * 3 + 1];
            if ((double)y < thaw) continue;
            int32_t c;
            if ((double)y < thaw + 1.2 && after_burst) c = col[7];
            else if (age < 0.016) c = khss_WHITE;
            else if (age < 0.045) c = col[6];
            else c = arr_i[k * 3 + 2];
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(ax + x), (double)(ay + y), c, 1.0);
            if (age < 0.03) khss_light_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)(ax + x), (double)(ay + y), col[6], 0.3, ly_min, ly_max);
        }
    } else if (mode == 2) {
        // _draw_block facets: arr_i = fid (BW*(Y1-Y0)), arr_f = [at, g, alpha, tint_as_f] (stride 4) -> wait: pass tint via pi[10..] or arr_i!
        // arr_i: [fid (BW*BH), facet_tint (n_f)] ; arr_f: [at, g, alpha] (stride 3)
        int X0 = pi[5], X1 = pi[6], Y0 = pi[7], Y1 = pi[8], wh = pi[9];
        int BW = X1 - X0, BH = Y1 - Y0;
        const int32_t *fid = arr_i;
        const int32_t *ftint = arr_i + BW * BH;
        double t = pf[5], jx = pf[6];
        for (int y = Y0; y < Y1; ++y) {
            int row_f = (y - Y0) * BW;
            for (int x = X0; x < X1; ++x) {
                int f = fid[row_f + (x - X0)];
                if (f < 0) continue;
                double age = t - arr_f[f * 3 + 0];
                if (age < 0.0) continue;
                if (wh) {
                    put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x + jx, (double)y, khss_WHITE, 1.0);
                    continue;
                }
                if (age < 0.03) {
                    sp_blend_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x + jx, (double)y, col[7], 0.55);
                    continue;
                }
                double fresh = 1.0 - khss_clamp((age - 0.03) / 0.1);
                double g = arr_f[f * 3 + 1];
                double falpha = arr_f[f * 3 + 2];
                int32_t c = (fresh > 0.5 || g > 0.5) ? col[6] : ftint[f];
                sp_blend_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x + jx, (double)y, c, falpha + 0.25 * fresh + 0.15 * g);
                if (g > 0.05) khss_light_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)x + jx, (double)y, col[5], 0.42 * g, ly_min, ly_max);
            }
        }
    }
    ret_int(r_ret, khss_pack_span(ly_min, ly_max));
}

// =========================================================================
// 24. khss_ice_lance(C, L, lx0, lx1, col, pi, pf) -> span
// mode: 0=wake each + spear shade + 3 shock rings
// =========================================================================
static void fn_khss_ice_lance(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *col = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], mode = pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double L = pf[5], ph_t = pf[6], pulse = pf[7], glint = pf[8];
    int ly_min = ph, ly_max = -1;

    if (mode == 0) {
        int sx0, sx1, sy0, sy1;
        khss_shade_bounds(pw, ph, pox, poy, ptx, pty, pfx, -L - 100.0, -12.0, -L + 4.0, 12.0, sx0, sx1, sy0, sy1);
        double ph_tau2 = ph_t * khss_TAU * 2.0;
        for (int sy = sy0; sy <= sy1; ++sy) {
            double y = (double)sy + 0.5 - pty;
            double ay = std::fabs(y);
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                double u = (-L + 4.0 - x) / 104.0;
                double w = 4.5 * std::pow(1.0 - u, 0.7) + 0.5 + 1.5 * std::sin(u * 9.0 - ph_tau2) * u;
                double v = ay / w;
                if (v >= 1.0) continue;
                double a = (1.0 - v * v) * std::pow(1.0 - u, 1.4);
                if (a < 0.04) continue;
                int32_t c = (v < 0.25 && u < 0.4) ? col[6] : (v < 0.6 ? col[5] : col[4]);
                khss_blend_raw(Cbuf, pw, ph, pox, poy, sx, sy, c, a * 0.7 * fd);
                if (a > 0.3) khss_add_raw(Lbuf, lx0, lx1, pw, ph, pox, poy, sx, sy, col[5], 0.12 * a * lk, ly_min, ly_max);
            }
        }
    } else if (mode == 1) {
        constexpr double T = 16.0, H = 3.5;
        int sx0, sx1, sy0, sy1;
        khss_shade_bounds(pw, ph, pox, poy, ptx, pty, pfx, -L - 1.0, -H - 2.0, 1.0, H + 2.0, sx0, sx1, sy0, sy1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double y = (double)sy + 0.5 - pty;
            double ay = std::fabs(y);
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                if (x > 0.0 || x < -L) continue;
                double h = x > -T ? (H * (-x / T) + 0.3) : (x < -L + 3.0 ? H * (0.7 + 0.3 * ((x + L) / 3.0)) : H);
                if (ay > h + 0.5) {
                    if (ay < h + 1.5) khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, col[1], fd);
                    continue;
                }
                double v = y / std::max(0.5, h);
                int32_t c;
                if (x > -1.5) c = khss_WHITE;
                else if (v > -0.3 && v < 0.35 && std::fabs(x - pulse) < 2.5) c = khss_WHITE;
                else if (v < -0.3 && std::fabs(x - glint) < 1.0) c = khss_WHITE;
                else if (v < -0.72) c = khss_WHITE;
                else if (v < -0.36) c = col[6];
                else if (v < -0.18) c = col[7];
                else if (v < 0.38) c = col[4];
                else if (v < 0.78) c = col[2];
                else c = col[1];
                khss_put_raw(Cbuf, pw, ph, pox, poy, sx, sy, c, fd);
            }
        }
    }
    ret_int(r_ret, khss_pack_span(ly_min, ly_max));
}

static void register_kernels_holy_shadow_scifi(const StringNameBuf &cls) {
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "khss_shadow_tendril", fn_khss_shadow_tendril, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "khss_shadow_eclipse", fn_khss_shadow_eclipse, 9, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "khss_shadow_arm_hand", fn_khss_shadow_arm_hand, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "khss_shadow_necro_flame", fn_khss_shadow_necro_flame, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "khss_shadow_flames_body", fn_khss_shadow_flames_body, 6, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "khss_shadow_soul_drain", fn_khss_shadow_soul_drain, 5, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "khss_holy_sunburst", fn_khss_holy_sunburst, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "khss_holy_divine_shield", fn_khss_holy_divine_shield, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "khss_holy_blessing", fn_khss_holy_blessing, 8, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "khss_holy_pillar", fn_khss_holy_pillar, 9, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "khss_holy_plus", fn_khss_holy_plus, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "khss_holy_heal", fn_khss_holy_heal, 5, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "khss_scifi_tractor", fn_khss_scifi_tractor, 10, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "khss_scifi_laser_grid", fn_khss_scifi_laser_grid, 9, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "khss_scifi_teleporter_pad", fn_khss_scifi_teleporter_pad, 8, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "khss_scifi_jetpack", fn_khss_scifi_jetpack, 8, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "khss_scifi_energy_core", fn_khss_scifi_energy_core, 5, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "khss_scifi_stroke_arc", fn_khss_scifi_stroke_arc, 8, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "khss_scifi_warp_out", fn_khss_scifi_warp_out, 9, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "khss_scifi_warp_in", fn_khss_scifi_warp_in, 9, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "khss_scifi_hologram", fn_khss_scifi_hologram, 7, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PBA, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "khss_status_icon", fn_khss_status_icon, 7, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "khss_status_effects", fn_khss_status_effects, 10, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "khss_ice_freeze", fn_khss_ice_freeze, 9, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "khss_ice_lance", fn_khss_ice_lance, 7, a, true, T_I); }
}
