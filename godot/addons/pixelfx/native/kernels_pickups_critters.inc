// =========================================================================
// Slice 5 kernels: pickups/* and critters/*
// =========================================================================

static constexpr double KPC_PI = 3.14159265358979323846;
static constexpr double KPC_TAU = 6.28318530717958647692;
static constexpr int32_t KPC_WHITE = (int32_t)0xFFFFFFFFu;

static inline double kpc_clamp01(double x) {
    return x < 0.0 ? 0.0 : (x > 1.0 ? 1.0 : x);
}

static inline double kpc_clamp(double x, double a, double b) {
    return x < a ? a : (x > b ? b : x);
}

static inline double kpc_lerp(double a, double b, double t) {
    return a + (b - a) * t;
}

static inline double kpc_smooth(double e0, double e1, double x) {
    double t = kpc_clamp01((x - e0) / (e1 - e0));
    return t * t * (3.0 - 2.0 * t);
}

static inline double kpc_wrap(double x, double m) {
    double v = std::fmod(x, m);
    if (v < 0.0) v += m;
    return v >= m ? 0.0 : v;
}

static inline double kpc_signf(double v) {
    return v > 0.0 ? 1.0 : (v < 0.0 ? -1.0 : 0.0);
}

static inline int kpc_ashr1(int x) {
    return x < 0 ? -((-x + 1) / 2) : (x / 2);
}

static inline void kpc_layer_set(int32_t *col, int lw, int lh, int lox, int loy, int x, int y, int32_t c) {
    int i = x - lox;
    int j = y - loy;
    if (i >= 0 && j >= 0 && i < lw && j < lh) {
        col[j * lw + i] = c;
    }
}

static inline void kpc_grid_set(int32_t *gc, float *ga, uint8_t *gtag, int gx0, int gy0, int gw, int gh, double x, double y, int32_t col, float al = 1.0f, uint8_t tg = 0) {
    if (col == 0) return;
    int ix = (int)std::floor(x) - gx0;
    int iy = (int)std::floor(y) - gy0;
    if (ix >= 0 && iy >= 0 && ix < gw && iy < gh) {
        int i = iy * gw + ix;
        gc[i] = col;
        ga[i] = al;
        gtag[i] = tg;
    }
}

static inline int kpc_grid_idx(int gx0, int gy0, int gw, int gh, double x, double y) {
    int ix = (int)std::floor(x) - gx0;
    int iy = (int)std::floor(y) - gy0;
    return (ix < 0 || iy < 0 || ix >= gw || iy >= gh) ? -1 : (iy * gw + ix);
}

// =========================================================================
// Kernel: pickups_layer_outline(col, tmp, w, h, c, corners)
// =========================================================================
static void fn_kpc_pickups_layer_outline(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 6) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *col = arg_pi32(args[0]);
    int32_t *tmp = arg_pi32(args[1]);
    int w = (int)arg_int(args[2]);
    int h = (int)arg_int(args[3]);
    int32_t c = (int32_t)arg_int(args[4]);
    bool corners = arg_bool(args[5]);
    if (w <= 0 || h <= 0 || c == 0) return;
    int total = w * h;
    std::memset(tmp, 0, (size_t)total * sizeof(int32_t));
    for (int j = 0; j < h; ++j) {
        int row = j * w;
        for (int i = 0; i < w; ++i) {
            int k = row + i;
            if (col[k] != 0) continue;
            bool n = (i > 0 && col[k - 1] != 0) || (i < w - 1 && col[k + 1] != 0) ||
                     (j > 0 && col[k - w] != 0) || (j < h - 1 && col[k + w] != 0);
            if (!n && corners) {
                n = (i > 0 && j > 0 && col[k - w - 1] != 0) || (i < w - 1 && j > 0 && col[k - w + 1] != 0) ||
                    (i > 0 && j < h - 1 && col[k + w - 1] != 0) || (i < w - 1 && j < h - 1 && col[k + w + 1] != 0);
            }
            if (n) tmp[k] = c;
        }
    }
    for (int k = 0; k < total; ++k) {
        if (tmp[k] != 0) col[k] = tmp[k];
    }
}

// =========================================================================
// Kernel: pickups_layer_draw(Cbuf, col, pi, pf)
// pi: [pw, ph, pox, poy, lw, lh, lox, loy, has_clip]
// pf: [ptx, pty, pfx, fd, dx, dy, a, clip0, clip1]
// =========================================================================
static void fn_kpc_pickups_layer_draw(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *col = arg_pi32_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int lw = pi[4], lh = pi[5], lox = pi[6], loy = pi[7];
    bool has_clip = pi[8] != 0;
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double dx = pf[4], dy = pf[5], a = pf[6], clip0 = pf[7], clip1 = pf[8];
    if (!(a > 0.0) || lw <= 0 || lh <= 0) return;

    double al = a * fd;
    bool opaque = !(al < 1.0);
    for (int j = 0; j < lh; ++j) {
        double y = (double)(j + loy) + dy;
        int sy = (int)std::floor(pty + std::floor(y) + 0.5);
        int ry = sy - poy;
        if (ry < 0 || ry >= ph) continue;
        int row = ry * pw;
        int by_m = (sy & 3) << 2;
        int lrow = j * lw;
        for (int i = 0; i < lw; ++i) {
            int32_t c = col[lrow + i];
            if (c == 0) continue;
            double x = (double)(i + lox) + dx;
            if (has_clip && (x < clip0 || x >= clip1)) continue;
            int sx = (int)std::floor(ptx + (std::floor(x) + 0.5) * pfx);
            int rx = sx - pox;
            if (rx < 0 || rx >= pw) continue;
            if (opaque || al > BAYER[by_m | (sx & 3)]) Cbuf[row + rx] = c;
        }
    }
}

// =========================================================================
// Kernel: pickups_draw_gem(col, c8, pn, pd, pk, pi, pf, out_best)
// pi: [lw, lh, lox, loy, X, Y, R, top, bot, nplanes, white_flag, edges_flag]
// pf: [spin, tilt, gain]
// out_best: [best_k, best_x, best_y]
// =========================================================================
static void fn_kpc_pickups_draw_gem(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 8) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *col = arg_pi32(args[0]);
    const int32_t *c8 = arg_pi32_const(args[1]);
    const double *pn = arg_pf64_const(args[2]);
    const double *pd = arg_pf64_const(args[3]);
    const int32_t *pk = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);
    double *out_best = arg_pf64(args[7]);

    int lw = pi[0], lh = pi[1], lox = pi[2], loy = pi[3];
    int X = pi[4], Y = pi[5], R = pi[6], top = pi[7], bot = pi[8];
    int np = pi[9];
    bool white = pi[10] != 0;
    bool edges = pi[11] != 0;
    double spin = pf[0], tilt = pf[1], gain = pf[2];

    double cs = std::cos(spin), sn = std::sin(spin);
    double ct = std::cos(tilt), st = std::sin(tilt);

    struct KpcPlane {
        double nx, ny, nz;
        double d;
        double nd;
        int kind;
    };
    static std::vector<KpcPlane> P;
    P.resize((size_t)np);
    for (int i = 0; i < np; ++i) {
        double qx = pn[i * 3], qy = pn[i * 3 + 1], qz = pn[i * 3 + 2];
        double rnx = qx * cs - qz * sn;
        double rny = qy;
        double rnz = qx * sn + qz * cs;
        P[i].nx = rnx;
        P[i].ny = rny;
        P[i].nz = rnz;
        P[i].d = pd[i];
        P[i].nd = rny * (-st) + rnz * (-ct);
        P[i].kind = pk[i];
    }

    const double Lx = -0.55, Ly = 0.72, Lz = 0.42;
    const double Lxz = std::sqrt(Lx * Lx + Lz * Lz);
    double Hx0 = Lx, Hy0 = Ly + st, Hz0 = Lz + ct;
    double Hl = std::sqrt(Hx0 * Hx0 + Hy0 * Hy0 + Hz0 * Hz0);
    double Hx = Hx0 / Hl, Hy = Hy0 / Hl, Hz = Hz0 / Hl;

    int total = lw * lh;
    static std::vector<int16_t> ids;
    ids.assign((size_t)total, (int16_t)-1);

    double best_k = -1.0;
    double best_x = (double)X;
    double best_y = (double)Y;

    int y0 = Y - top, y1 = Y + bot;
    int x0 = X - R, x1 = X + R;

    for (int yi = y0; yi <= y1; ++yi) {
        double py = (double)yi + 0.5;
        double sy = -(py - (double)Y);
        double oy = sy * ct;
        double oz = -sy * st;
        int lj = yi - loy;
        for (int xi = x0; xi <= x1; ++xi) {
            double px = (double)xi + 0.5;
            double sx = px - (double)X;
            double t0 = -1e9;
            double t1 = 1e9;
            int hit = -1;
            bool rejected = false;
            for (int p = 0; p < np; ++p) {
                const KpcPlane &q = P[p];
                double no = q.nx * sx + q.ny * oy + q.nz * oz;
                if (std::fabs(q.nd) < 1e-6) {
                    if (no > q.d) { rejected = true; break; }
                    continue;
                }
                double tt = (q.d - no) / q.nd;
                if (q.nd < 0.0) {
                    if (tt > t0) { t0 = tt; hit = p; }
                } else if (tt < t1) {
                    t1 = tt;
                }
            }
            if (rejected || hit < 0 || t0 > t1) continue;
            int li = xi - lox;
            bool in_b = (li >= 0 && lj >= 0 && li < lw && lj < lh);
            if (white) {
                if (in_b) col[lj * lw + li] = KPC_WHITE;
                continue;
            }
            if (in_b) ids[lj * lw + li] = (int16_t)hit;
            const KpcPlane &hp = P[hit];
            int kind = hp.kind;
            bool pav = (kind == 4 || kind == 5 || kind == 8);
            double mx = hp.nx;
            double my = pav ? (-hp.ny * 0.6) : hp.ny;
            double mz = hp.nz;
            double ml = std::sqrt(mx * mx + my * my + mz * mz);
            double lam = std::max(0.0, (mx * Lx + my * Ly + mz * Lz) / ml);
            double spec = std::pow(std::max(0.0, (mx * Hx + my * Hy + mz * Hz) / ml), 18.0);
            double b;
            if (pav) {
                b = 0.02 + 0.72 * std::pow(lam, 2.4);
            } else if (kind == 3) {
                b = 0.12 + 0.4 * lam;
            } else {
                b = 0.04 + 0.66 * std::pow(lam, 1.8);
            }
            if (kind == 6) {
                b = 0.16 + 0.66 * std::pow(std::max(0.0, (hp.nx * Lx + hp.nz * Lz) / Lxz), 1.3);
            } else if (kind == 7) {
                b = 0.22 + 0.62 * std::pow(lam, 1.2);
            } else if (kind == 9) {
                b = 0.62 + 0.25 * lam;
            } else if (kind == 10) {
                b = 0.3 + 0.5 * lam + (h3((int64_t)(xi - X), (int64_t)(yi - Y), 43) - 0.5) * 0.08;
            }
            if (kind != 9) b *= gain;
            if (kind == 0) b -= 0.04;
            double s = b + spec * 0.6;
            if (s > best_k) {
                best_k = s;
                best_x = px;
                best_y = py;
            }
            int32_t out_c;
            if (spec > 0.8) {
                out_c = pav ? c8[6] : KPC_WHITE;
            } else {
                int ci = (int)jround(1.0 + s * 5.6);
                if (ci < 1) ci = 1;
                else if (ci > 6) ci = 6;
                out_c = c8[ci];
            }
            if (in_b) col[lj * lw + li] = out_c;
        }
    }

    if (!white && edges) {
        struct KpcEdge { int idx; int32_t c; };
        static std::vector<KpcEdge> eout;
        eout.clear();
        for (int j = 0; j < lh; ++j) {
            int row = j * lw;
            for (int i = 0; i < lw; ++i) {
                int k = row + i;
                int id = (int)ids[k];
                if (id < 0) continue;
                int rr = (i + 1 < lw) ? (int)ids[k + 1] : -1;
                int dd = (j + 1 < lh) ? (int)ids[k + lw] : -1;
                if ((rr >= 0 && rr != id) || (dd >= 0 && dd != id)) {
                    int32_t cur_c = col[k];
                    int ci = -1;
                    for (int m = 0; m < 8; ++m) {
                        if (c8[m] == cur_c) { ci = m; break; }
                    }
                    if (ci > 0) {
                        int kind = P[id].kind;
                        bool pav = (kind == 4 || kind == 5 || kind == 8);
                        int32_t nc = pav ? c8[std::max(1, ci - 1)] : c8[std::min(7, ci + 1)];
                        eout.push_back({k, nc});
                    }
                }
            }
        }
        for (const KpcEdge &e : eout) {
            col[e.idx] = e.c;
        }
    }

    out_best[0] = best_k;
    out_best[1] = best_x;
    out_best[2] = best_y;
}

// =========================================================================
// Kernel: pickups_coin(col, c8, pi, pf)
// pi: [lw, lh, lox, loy, fx0, fy0, fx1, fy1, white_flag]
// pf: [X, Y, r, ax, spin]
// =========================================================================
static void fn_kpc_pickups_coin(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *col = arg_pi32(args[0]);
    const int32_t *c8 = arg_pi32_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);

    int lw = pi[0], lh = pi[1], lox = pi[2], loy = pi[3];
    int fx0 = pi[4], fy0 = pi[5], fx1 = pi[6], fy1 = pi[7];
    bool white = pi[8] != 0;
    double X = pf[0], Y = pf[1], r = pf[2], ax = pf[3], spin = pf[4];

    double cs = std::cos(spin), sn = std::sin(spin);
    double b = std::max(0.5, r * std::fabs(cs));
    double th = 1.2 * sn * (cs < 0.0 ? -1.0 : 1.0);
    double ca = std::cos(ax), sa = std::sin(ax);
    double face = std::fabs(cs);
    int dim = face < 0.45 ? 1 : 0;

    for (int yi = fy0; yi <= fy1; ++yi) {
        double dy = (double)yi + 0.5 - Y;
        for (int xi = fx0; xi <= fx1; ++xi) {
            double dx = (double)xi + 0.5 - X;
            double u = dx * ca + dy * sa;
            double w = -dx * sa + dy * ca;
            double ur = u / r;
            double wb = w / b;
            double wtb = (w - th) / b;
            double ef = std::sqrt(ur * ur + wb * wb);
            double er = std::sqrt(ur * ur + wtb * wtb);
            int32_t c = 0;
            if (white && (ef <= 1.0 || er <= 1.0)) {
                c = KPC_WHITE;
            } else if (ef <= 1.0) {
                double lit = -(dx * 0.62 + dy * 0.78) / std::max(1.0, std::sqrt(dx * dx + dy * dy));
                if (b < 1.1) {
                    c = lit > 0.0 ? c8[6] : c8[4];
                } else if (ef > 0.72) {
                    c = c8[(lit > 0.3 ? 6 : (lit > -0.35 ? 5 : 3)) - dim];
                } else if (b > 2.2 && ef > 0.42) {
                    c = c8[(lit > 0.2 ? 4 : 5) - dim];
                } else if (face > 0.6 && lit > 0.5) {
                    c = c8[7];
                } else {
                    c = c8[5 - dim];
                }
            } else if (er <= 1.0) {
                c = std::fabs(w - th) < std::fabs(w) ? c8[2] : c8[3];
            }
            if (c != 0) kpc_layer_set(col, lw, lh, lox, loy, xi, yi, c);
        }
    }
}

// =========================================================================
// Kernel: pickups_gemlet(col, G, pi, pf)
// pi: [lw, lh, lox, loy, X, Y, R, G_len, white_flag]
// pf: [r, ang]
// =========================================================================
static void fn_kpc_pickups_gemlet(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *col = arg_pi32(args[0]);
    const int32_t *Gcol = arg_pi32_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);

    int lw = pi[0], lh = pi[1], lox = pi[2], loy = pi[3];
    int X = pi[4], Y = pi[5], R = pi[6], n = pi[7];
    bool white = pi[8] != 0;
    double r = pf[0], ang = pf[1];
    double ca = std::cos(ang), sa = std::sin(ang);
    double ct = r * 0.75, tw = r * 0.5, pv = r * 1.3;
    static constexpr double NORMS[6][2] = {
        {0.0, -1.0}, {-0.7, -0.7}, {0.7, -0.7},
        {-0.6, 0.8}, {0.0, 1.0}, {0.6, 0.8}
    };

    for (int yi = Y - R; yi <= Y + R - 1; ++yi) {
        double dy = (double)yi + 0.5 - (double)Y;
        for (int xi = X - R; xi <= X + R - 1; ++xi) {
            double dx = (double)xi + 0.5 - (double)X;
            double u = dx * ca + dy * sa;
            double w = -dx * sa + dy * ca;
            int facet;
            if (w < 0.0) {
                if (w < -ct || std::fabs(u) > r - ((-w) / ct) * (r - tw)) continue;
                facet = (w < -ct * 0.45 && std::fabs(u) < tw * 0.95) ? 0 : (u < 0.0 ? 1 : 2);
            } else {
                if (w > pv || std::fabs(u) > r * (1.0 - w / pv)) continue;
                facet = std::fabs(u) < 0.5 ? 4 : (u < 0.0 ? 3 : 5);
            }
            int32_t c;
            if (white) {
                c = KPC_WHITE;
            } else {
                double n0 = NORMS[facet][0], n1 = NORMS[facet][1];
                double nx = n0 * ca - n1 * sa;
                double ny = n0 * sa + n1 * ca;
                double l = -(nx * 0.62 + ny * 0.78);
                if (facet == 0 && l > 0.3 && u < 0.0) c = KPC_WHITE;
                else if (l > 0.6) c = Gcol[n - 1];
                else if (l > 0.2) c = Gcol[n - 2];
                else if (l > -0.2) c = Gcol[n - 3];
                else if (l > -0.6) c = Gcol[n - 4];
                else c = Gcol[n - 5];
            }
            if (c != 0) kpc_layer_set(col, lw, lh, lox, loy, xi, yi, c);
        }
    }
}

// =========================================================================
// Kernel: pickups_coin3d(col, c8, pi, pf, out_flash)
// pi: [lw, lh, lox, loy, X, Y, B, white_flag]
// pf: [r, th, theta]
// out_flash: [flash]
// =========================================================================
static void fn_kpc_pickups_coin3d(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *col = arg_pi32(args[0]);
    const int32_t *c8 = arg_pi32_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);
    double *out_flash = arg_pf64(args[4]);

    int lw = pi[0], lh = pi[1], lox = pi[2], loy = pi[3];
    int X = pi[4], Y = pi[5], B = pi[6];
    bool white = pi[7] != 0;
    double r = pf[0], th = pf[1], theta = pf[2];

    double ct = std::cos(theta), st = std::sin(theta);
    double sg = ct < 0.0 ? -1.0 : 1.0;
    double act = std::fabs(ct), ast = std::fabs(st);
    double xc = (th / 2.0) * st * sg;
    double nfx = st * sg;
    const double Lx = -0.55, Ly = 0.45, Lz = 0.7;
    double Ln = std::sqrt(Lx * Lx + Ly * Ly + Lz * Lz);
    double lam = (nfx * Lx + act * Lz) / Ln;
    double Hx = Lx / Ln, Hz = Lz / Ln + 1.0;
    double Hn = std::sqrt(Hx * Hx + Hz * Hz);
    int base = std::max(2, std::min(5, (int)jround(2.0 + lam * 3.2)));
    double flash = 0.0;
    double rw = (th / 2.0) * ast;
    double st_sg = st < 0.0 ? -1.0 : 1.0;

    for (int yi = Y - B; yi <= Y + B; ++yi) {
        double sy = -((double)yi + 0.5 - (double)Y);
        if (std::fabs(sy) > r) continue;
        double syr = sy / r;
        double s = std::sqrt(1.0 - syr * syr);
        double hw = r * s * act;
        double xr = -st_sg * s * r * ct;
        for (int xi = X - B; xi <= X + B; ++xi) {
            double sx = (double)xi + 0.5 - (double)X;
            int32_t c = 0;
            if (white && (std::fabs(sx - xc) <= hw || std::fabs(sx - xr) <= rw + 0.05)) {
                c = KPC_WHITE;
            } else if (std::fabs(sx - xc) <= hw && act > 0.08) {
                double fx = (sx - xc) / act;
                double fy = sy;
                double fdist = std::sqrt(fx * fx + fy * fy);
                double d = fdist / r;
                double tx = nfx + (fx / r) * 0.3 * act;
                double sp = std::pow(std::max(0.0, (tx * Hx + act * Hz) / Hn / std::sqrt(tx * tx + act * act)), 130.0);
                if (sp > flash) flash = sp;
                double lit = (-fx * 0.6 + fy * 0.8) / std::max(0.5, fdist);
                int k;
                if (d > 0.76) {
                    k = base + (lit > 0.75 ? 2 : (lit > 0.3 ? 1 : (lit < -0.35 ? -1 : 0)));
                } else {
                    double q = (std::fabs(fx) + std::fabs(fy)) / (r * 0.52);
                    k = q >= 1.0 ? (base - 1) : (q < 0.45 ? (base + 1) : ((fx <= 0.0 && fy >= 0.0) ? (base + 1) : ((fx > 0.0 && fy < 0.0) ? (base - 2) : base)));
                }
                if (sp > 0.5) {
                    c = sp > 0.8 ? KPC_WHITE : c8[std::min(7, k + 2)];
                } else {
                    c = c8[std::max(2, std::min(6, k))];
                }
            } else if (std::fabs(sx - xr) <= rw + 0.05) {
                double cphi = xr < 0.0 ? -s : s;
                double nx = cphi * ct;
                double ny = syr;
                double nz = -cphi * st;
                double l = (nx * Lx + ny * Ly + nz * Lz) / Ln;
                int groove = ((int)std::floor((std::asin(syr) + KPC_PI) * 9.0)) % 2;
                bool edge = std::fabs(sx - xr) > rw - 0.6 && kpc_signf(sx - xr) == kpc_signf(xc - xr);
                int ci = (int)jround(2.6 + l * 2.6) - groove + (edge ? 1 : 0);
                c = c8[std::max(1, std::min(6, ci))];
            }
            if (c != 0) kpc_layer_set(col, lw, lh, lox, loy, xi, yi, c);
        }
    }
    out_flash[0] = flash;
}

// =========================================================================
// Kernel: pickups_crystal_splinter(col, c8, pi, pf)
// pi: [lw, lh, lox, loy, X, Y, far_flag]
// pf: [ln, a]
// =========================================================================
static void fn_kpc_pickups_crystal_splinter(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *col = arg_pi32(args[0]);
    const int32_t *c8 = arg_pi32_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);

    int lw = pi[0], lh = pi[1], lox = pi[2], loy = pi[3];
    int X = pi[4], Y = pi[5];
    bool far = pi[6] != 0;
    double ln = pf[0], a = pf[1];
    double ca = std::cos(a), sa = std::sin(a);

    for (int yi = Y - 7; yi <= Y + 6; ++yi) {
        double dy = (double)yi + 0.5 - (double)Y;
        for (int xi = X - 7; xi <= X + 6; ++xi) {
            double dx = (double)xi + 0.5 - (double)X;
            double u = dx * ca + dy * sa;
            double v = -dx * sa + dy * ca;
            if (std::fabs(u) / ln + std::fabs(v) / (u > 0.0 ? 1.7 : 1.1) > 1.0) continue;
            double sv = v < 0.0 ? -1.0 : 1.0;
            double lit = -(ca * 0.6 + sa * 0.8) * sv;
            int32_t c;
            if (far) {
                c = v < 0.0 ? c8[4] : c8[3];
            } else if (std::fabs(v) < 0.5 && u < 0.0) {
                c = KPC_WHITE;
            } else {
                c = ((v < 0.0) == (lit > 0.0)) ? c8[6] : c8[4];
            }
            if (c != 0) kpc_layer_set(col, lw, lh, lox, loy, xi, yi, c);
        }
    }
}

// =========================================================================
// Kernel: pickups_loot_beam_column(Cbuf, Lbuf, lx0, lx1, c8, pi, pf) -> ly_packed
// pi: [pw, ph, pox, poy, mode] (mode 0 = column, mode 1 = floor shade)
// pf: [ptx, pty, pfx, fd, lk, ph, beat0, gh, H]
// =========================================================================
static void fn_kpc_pickups_loot_beam_column(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *c8 = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], mode = pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    int ly_min = ph, ly_max = -1;

    if (mode == 1) {
        double ax = ptx + (-30.0) * pfx;
        double bx = ptx + 31.0 * pfx;
        int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
        int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
        int sy0 = std::max((int)std::floor(pty - 0.5), poy);
        int sy1 = std::min((int)std::ceil(pty + 6.0), poy + ph - 1);
        uint32_t cu = (uint32_t)c8[5];
        double cr = (double)(cu & 255u);
        double cg = (double)((cu >> 8) & 255u);
        double cb = (double)((cu >> 16) & 255u);
        bool unit_k = (0.4 * lk) <= 1.0;
        for (int sy = sy0; sy <= sy1; ++sy) {
            double py = (double)sy + 0.5 - pty;
            double dy = py / 6.0;
            double dy2 = dy * dy;
            if (dy2 >= 1.0) continue;
            int ry = sy - poy;
            int row = ry * pw - pox;
            int rmin = pw, rmax = -1;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double px = ((double)sx + 0.5 - ptx) * pfx;
                double dx = (px - 0.5) / 30.0;
                double d = dx * dx + dy2;
                if (d >= 1.0) continue;
                double f = 1.0 - std::sqrt(d);
                double kk = 0.4 * f * f * lk;
                if (!(kk > 0.004)) continue;
                add_light_px(Lbuf, row + sx, cr, cg, cb, kk, unit_k);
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
        ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
        return;
    }

    double phase = pf[5], beat0 = pf[6], gh = pf[7], H = pf[8];
    int shimmer = (int)std::floor(phase * 24.0);
    int flick = (int)std::floor(phase * 12.0);
    int iH = (int)H;

    for (int y = -1; y >= -iH; --y) {
        double h = (double)(-y) - 0.5;
        double u = h / H;
        double fade = 1.0 - kpc_smooth(0.25, 1.0, u);
        double w = (4.2 * (1.0 - 0.45 * u) + 3.2 * std::exp(-h / 7.0)) * (1.0 + 0.2 * beat0);
        int seg = (int)std::floor(h / 3.0 + h2((int64_t)std::floor(h / 9.0), 5) * 2.0);
        if (u > 0.66 && h3(seg, flick, 7) > 1.75 - u * 1.65) continue;
        bool thread = (u > 0.58 && h3(seg, flick, 9) < (u - 0.58) * 3.0);
        int climb_v = kpc_wrap(h / 30.0 - phase * 3.0, 1.0) < 0.1 ? 1 : 0;
        double trail = (gh - h > 0.0 && gh - h < 18.0) ? (1.0 - (gh - h) / 18.0) : 0.0;
        int X = thread ? 0 : (int)std::ceil(w * 1.6);
        double cw = 0.2 + 0.18 * (1.0 - kpc_smooth(0.0, 0.5, u));
        double sxs[3];
        for (int s = 0; s < 3; ++s) {
            sxs[s] = (double)(s - 1) * w * 0.55 + std::sin(h * 0.09 + phase * KPC_TAU * (double)(s + 1) + (double)(s * 2)) * 0.9;
        }
        bool shim_hit = h3(y, shimmer, 3) < 0.05;
        int trail_sub = trail > 0.3 ? 1 : 0;

        for (int x = -X; x <= X; ++x) {
            double xf = (double)x;
            double q = std::fabs(xf) / w;
            int lvl = q < cw ? 0 : (q < 0.47 ? 1 : (q < 0.72 ? 2 : (q < 1.0 ? 3 : 4)));
            for (int s = 0; s < 3; ++s) {
                if (std::fabs(xf - sxs[s]) < 0.5 && lvl > 0) lvl -= 1;
            }
            if (shim_hit && lvl > 0) lvl -= 1;
            if (q < 0.72) lvl = std::max(0, lvl - climb_v - trail_sub);
            double a = (lvl <= 2) ? 1.0 : ((1.55 - q) / 0.75) * fade * 1.2;
            if (a > 0.0) {
                int32_t cc;
                if (thread) cc = u > 0.85 ? c8[6] : KPC_WHITE;
                else if (lvl == 0) cc = u > 0.8 ? c8[6] : KPC_WHITE;
                else cc = c8[7 - lvl];
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, xf, (double)y, cc, a);
            }
        }
        double near = kpc_smooth(8.0, 20.0, h);
        if ((y & 3) == 0) {
            sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, 0.5, (double)y, w * 2.6 + 6.0, c8[5], 0.36 * near * (0.3 + 0.7 * fade) * (1.0 + 0.4 * beat0), ly_min, ly_max);
        }
        if ((y & 15) == 0) {
            sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, 0.5, (double)y, 34.0, c8[4], 0.2 * near * (0.25 + 0.75 * fade), ly_min, ly_max);
        }
    }
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel: pickups_chest_paint(col, c8, W, iron, pi, pf)
// pi: [lw, lh, lox, loy]
// pf: [th, g]
// =========================================================================
static void fn_kpc_pickups_chest_paint(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 6) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *col = arg_pi32(args[0]);
    const int32_t *c8 = arg_pi32_const(args[1]);
    const int32_t *W = arg_pi32_const(args[2]);
    const int32_t *iron = arg_pi32_const(args[3]);
    const int32_t *pi = arg_pi32_const(args[4]);
    const double *pf = arg_pf64_const(args[5]);

    int lw = pi[0], lh = pi[1], lox = pi[2], loy = pi[3];
    double th = pf[0], g = pf[1];

    const double HW = 12.0, FH = 9.0, CS = 0.94, SN = 0.34, HB = FH / CS, LA = 6.0, LB = 5.5;
    auto heat = [&](double k) -> int32_t {
        int idx = (int)jround(k + g * 2.2);
        if (idx < 0) idx = 0;
        else if (idx > 7) idx = 7;
        return c8[idx];
    };
    auto tone = [&](const int32_t *R, double l, int s0, int s1, int s2, int s3, int s4) -> int32_t {
        int st = l > 0.6 ? s0 : (l > 0.25 ? s1 : (l > -0.1 ? s2 : (l > -0.45 ? s3 : s4)));
        return R[st];
    };

    auto paint_hoard = [&]() {
        for (int y = -13; y <= -10; ++y) {
            for (int x = -12; x < 12; ++x) {
                double h = h3(x, y, 7);
                int k = h < 0.18 ? 5 : (h < 0.55 ? 4 : 3);
                int32_t cc = (y == -13 && std::fabs((double)x + 0.5) > 9.0) ? W[2] : heat((double)(k - (y == -13 ? 1 : 0)));
                kpc_layer_set(col, lw, lh, lox, loy, x, y, cc);
            }
        }
        for (int x2 = -9; x2 < 9; ++x2) {
            int top = -13 - (int)jround(2.2 * std::pow(std::cos((((double)x2 + 0.5) / 10.0) * (KPC_PI / 2.0)), 1.4));
            for (int yy = top; yy < -13; ++yy) {
                double kv = (yy == top) ? 5.0 : (4.0 + (h3(x2, yy, 3) < 0.3 ? 1.0 : 0.0));
                kpc_layer_set(col, lw, lh, lox, loy, x2, yy, heat(kv));
            }
        }
    };

    auto paint_lid = [&]() {
        struct LidRow {
            int row;
            double al;
            double dep;
            bool out;
            double lit;
            int seq;
            bool crest;
            bool seam;
        };
        static std::vector<LidRow> rows;
        rows.clear();
        double ct = std::cos(th), st = std::sin(th);
        for (int i = 0; i <= 260; ++i) {
            double al = ((double)i / 260.0) * KPC_PI;
            double dz = LA + LA * std::cos(al);
            double dy = LB * std::sin(al);
            double z = -LA + dz * ct - dy * st;
            double y = HB + dz * st + dy * ct;
            if (y >= HB - 0.05) {
                double nz = std::cos(al) / LA;
                double ny = std::sin(al) / LB;
                double nl = std::sqrt(nz * nz + ny * ny);
                nz /= nl;
                ny /= nl;
                double Nz = nz * ct - ny * st;
                double Ny = nz * st + ny * ct;
                double v = y * CS + (LA - z) * SN;
                double dep = z * CS + y * SN;
                int row = (int)std::floor(-v);
                int found = -1;
                for (int ri = 0; ri < (int)rows.size(); ++ri) {
                    if (rows[ri].row == row) { found = ri; break; }
                }
                if (found < 0) {
                    rows.push_back({row, al, dep, (Nz * CS + Ny * SN > 0.0), (Ny * 0.95 + Nz * 0.3 - 0.2), i, false, false});
                } else if (dep > rows[found].dep) {
                    rows[found] = {row, al, dep, (Nz * CS + Ny * SN > 0.0), (Ny * 0.95 + Nz * 0.3 - 0.2), i, false, false};
                }
            }
        }
        std::sort(rows.begin(), rows.end(), [](const LidRow &a, const LidRow &b) {
            if (a.row != b.row) return a.row < b.row;
            return a.seq < b.seq;
        });
        int hi = -1;
        for (int ri = 0; ri < (int)rows.size(); ++ri) {
            if (rows[ri].out && (hi < 0 || rows[ri].lit > rows[hi].lit)) hi = ri;
        }
        if (hi >= 0 && rows[hi].lit > 0.5) rows[hi].crest = true;
        double seams[2] = {KPC_PI / 3.0, (2.0 * KPC_PI) / 3.0};
        for (int si = 0; si < 2; ++si) {
            double s = seams[si];
            int best = -1;
            for (int ri = 0; ri < (int)rows.size(); ++ri) {
                if (best < 0 || std::fabs(rows[ri].al - s) < std::fabs(rows[best].al - s)) best = ri;
            }
            if (best >= 0 && std::fabs(rows[best].al - s) < 0.4) rows[best].seam = true;
        }
        int top = rows.empty() ? 0 : rows[0].row;
        for (const LidRow &r : rows) {
            double u = r.al;
            for (int x = -12; x < 12; ++x) {
                bool strap = (x == -9 || x == -8 || x == 7 || x == 8);
                bool left = (x == -9 || x == 7);
                double side = ((double)x + HW + 0.5) / (2.0 * HW);
                bool corner = (x == -12 || x == 11);
                int32_t cc = 0;
                if (r.out) {
                    if (r.row == top && corner && th < 0.6) continue;
                    double l = r.lit + 0.2 - side * 0.35 - (r.row == top ? 0.45 : 0.0);
                    if (u < 0.3 || (u < 0.55 && x >= -2 && x <= 1)) {
                        cc = tone(c8, l + ((x >= -2 && x <= 1) ? 0.15 : 0.1), 6, 5, 5, 4, 3);
                    } else if (corner) {
                        cc = x < 0 ? iron[4] : iron[2];
                    } else if (strap) {
                        cc = tone(iron, l + (left ? 0.3 : -0.3), 5, 4, 3, 2, 1);
                    } else if (r.seam) {
                        cc = W[0];
                    } else {
                        cc = (r.crest && side < 0.62) ? W[6] : tone(W, l, 5, 4, 3, 2, 1);
                        if (h3(kpc_ashr1(x), (int64_t)jround(u * 6.0), 11) < 0.2) {
                            int wi = -1;
                            for (int m = 0; m < 7; ++m) { if (W[m] == cc) { wi = m; break; } }
                            cc = W[std::max(0, wi - 1)];
                        }
                    }
                } else {
                    double k = g * std::pow(u / KPC_PI, 1.3);
                    if (u < 0.3) cc = heat(1.0);
                    else if (r.seam) cc = W[0];
                    else cc = k > 0.6 ? color_mix((uint32_t)W[4], (uint32_t)c8[5], 0.3) : (k > 0.35 ? W[3] : (k > 0.15 ? W[2] : W[1]));
                    if (corner) cc = W[0];
                }
                kpc_layer_set(col, lw, lh, lox, loy, x, r.row, cc);
            }
        }
    };

    if (th > 1.2) {
        paint_lid();
        paint_hoard();
    } else {
        paint_hoard();
        paint_lid();
    }

    for (int y = -9; y <= -1; ++y) {
        for (int x = -12; x < 12; ++x) {
            double side = ((double)x + HW + 0.5) / (2.0 * HW);
            int32_t cc = 0;
            if (y == -9) cc = side < 0.3 ? c8[6] : (side < 0.7 ? c8[5] : c8[4]);
            else if (y == -1) cc = W[1];
            else if (y == -5) cc = W[0];
            else {
                bool is_top = (y == -8 || y == -4);
                bool is_bot = (y == -6 || y == -2);
                cc = W[is_top ? (side < 0.45 ? 4 : 3) : (is_bot ? 2 : 3)];
                if (!is_top && h3(kpc_ashr1(x), y, 5) < 0.2) cc = W[is_bot ? 1 : 2];
            }
            if (x == -12) cc = y == -9 ? c8[5] : iron[4];
            if (x == 11) cc = y == -9 ? c8[3] : iron[2];
            if (y > -9) {
                if (x == -9 || x == 7) cc = (y == -7 || y == -3) ? iron[5] : iron[4];
                if (x == -8 || x == 8) cc = iron[2];
            }
            kpc_layer_set(col, lw, lh, lox, loy, x, y, cc);
        }
    }
    for (int y = -9; y <= -4; ++y) {
        for (int x = -2; x <= 1; ++x) {
            int32_t cc = (x == 1 || y == -4) ? c8[3] : ((x == -2 && y == -9) ? c8[7] : c8[5]);
            kpc_layer_set(col, lw, lh, lox, loy, x, y, cc);
        }
    }
    int32_t kh = g < 0.15 ? W[0] : (g < 0.4 ? c8[4] : (g < 0.7 ? c8[6] : KPC_WHITE));
    kpc_layer_set(col, lw, lh, lox, loy, -1, -7, kh);
    kpc_layer_set(col, lw, lh, lox, loy, 0, -7, kh);
    kpc_layer_set(col, lw, lh, lox, loy, -1, -6, kh);
    kpc_layer_set(col, lw, lh, lox, loy, 0, -6, sp_color_scale((uint32_t)kh, 0.85));
}

// =========================================================================
// Kernel: critters_ghost_sheet(gc, ga, gtag, pal, pi, pf)
// pi: [gx0, gy0, gw, gh]
// pf: [t, lag_x]
// =========================================================================
static void fn_kpc_critters_ghost_sheet(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 6) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *gc = arg_pi32(args[0]);
    float *ga = G.pf32_idx(G.ptr_pf32((GDExtensionVariantPtr)args[1]), 0);
    uint8_t *gtag = arg_pba(args[2]);
    const int32_t *pal = arg_pi32_const(args[3]);
    const int32_t *pi = arg_pi32_const(args[4]);
    const double *pf = arg_pf64_const(args[5]);

    int gx0 = pi[0], gy0 = pi[1], gw = pi[2], gh = pi[3];
    double t = pf[0], lag_x = pf[1];
    const double D = 2.4, R = 10.5, TOP = 2.0 * R + 9.0, HW = R + 2.2;
    const int NL = 4;
    const double LW = (2.0 * HW) / (double)NL;
    double ph = (t / D) * KPC_TAU * 2.0;

    auto half_w = [&](double h) -> double {
        if (h > TOP || h < -1.0) return -1.0;
        if (h > TOP - R) {
            double dh = h - (TOP - R);
            return std::sqrt(std::max(0.0, R * R - dh * dh));
        }
        return kpc_lerp(R + 2.2, R, std::pow(h / (TOP - R), 0.7));
    };
    auto off = [&](double h) -> double {
        return lag_x * std::pow(1.0 - kpc_clamp01(h / TOP), 1.4);
    };
    double arm_off = off(13.0);
    double ax_l = -(R + 1.2) + arm_off, ay_l = -13.0 + 1.6 * std::sin(ph - 1.3);
    double ax_r = (R + 1.2) + arm_off, ay_r = -13.0 + 1.6 * std::sin(ph + 1.3);
    double lobe_amp[4];
    double fold_cx[4];
    for (int j = 0; j < NL; ++j) {
        lobe_amp[j] = 2.2 + 1.1 * std::sin(ph - (double)j * 1.5);
        fold_cx[j] = -HW + (double)j * LW + 0.6 * std::sin(ph - (double)j);
    }

    auto lobe_eval = [&](double X, double &u_out, double &dd_out) {
        int j = (int)kpc_clamp(std::floor((X + HW) / LW), 0.0, (double)(NL - 1));
        double c = -HW + ((double)j + 0.5) * LW;
        double u = (X - c) / (LW / 2.0);
        u_out = u;
        dd_out = lobe_amp[j] * std::sqrt(std::max(0.0, 1.0 - u * u));
    };
    auto any_pt = [&](double x, double y) -> bool {
        double h = -y;
        double X = x - off(h);
        bool in_body = false;
        if (!(h < 0.0)) {
            double hw = half_w(h);
            in_body = (hw >= 0.0 && std::fabs(X) <= hw);
        } else {
            double lu, ldd;
            lobe_eval(X, lu, ldd);
            if (-h <= ldd) {
                double hw = half_w(0.0);
                in_body = (hw >= 0.0 && std::fabs(X) <= hw);
            }
        }
        if (in_body) return true;
        double dlx = (x - ax_l) / 3.0, dly = (y - ay_l) / 2.2;
        if (dlx * dlx + dly * dly <= 1.0) return true;
        double drx = (x - ax_r) / 3.0, dry = (y - ay_r) / 2.2;
        return (drx * drx + dry * dry <= 1.0);
    };

    const double lx = -9.0, ly = -TOP - 1.0;
    int yy0 = (int)std::floor(-TOP - 2.0), yy1 = 5;
    for (int yy = yy0; yy <= yy1; ++yy) {
        double y = (double)yy + 0.5;
        double h = -y;
        double oh = off(h);
        for (int xx = -19; xx <= 19; ++xx) {
            double x = (double)xx + 0.5;
            if (!any_pt(x, y)) continue;
            double X = x - oh;
            int idx_c = any_pt(lx + (x - lx) / 0.62, ly + (y - ly) / 0.62) ? 5 : 4;
            if (!any_pt(x + 2.4, y + 1.8)) idx_c = 3;
            if (!any_pt(x + 1.2, y + 1.0) && X > 2.0) idx_c = 2;
            if (h > TOP - R - 2.0 && X < 1.0 && !any_pt(x - 1.5, y - 1.5) && any_pt(x - 0.6, y - 0.6)) idx_c = 6;
            if (h < 1.0) {
                double lu, ldd;
                lobe_eval(X, lu, ldd);
                if (lu > 0.1 || -h > ldd - 1.2) idx_c = std::min(idx_c, 3);
            }
            if (h < 7.0 && h >= -0.5) {
                double w = (7.0 - h) * 0.09;
                for (int j = 1; j < NL; ++j) {
                    double cx = fold_cx[j];
                    if (std::fabs(X - cx) <= w + 0.3) idx_c = std::min(idx_c, 3);
                    else if (cx - X > w + 0.3 && cx - X < w + 1.3 && idx_c == 4) idx_c = 5;
                }
            }
            float al = h < 2.0 ? 0.86f : 0.95f;
            kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, (double)xx, (double)yy, pal[idx_c], al, 0);
        }
    }
}

// =========================================================================
// Kernel: critters_butterfly_wings(gc, ga, gtag, pal, sp, pi, pf)
// pi: [gx0, gy0, gw, gh]
// pf: [w]
// =========================================================================
static void fn_kpc_critters_butterfly_wings(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *gc = arg_pi32(args[0]);
    float *ga = G.pf32_idx(G.ptr_pf32((GDExtensionVariantPtr)args[1]), 0);
    uint8_t *gtag = arg_pba(args[2]);
    const int32_t *pal = arg_pi32_const(args[3]);
    const int32_t *sp = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);

    int gx0 = pi[0], gy0 = pi[1], gw = pi[2], gh = pi[3];
    double w = pf[0];

    static constexpr double FORE[9][2] = {
        {0.0, -1.0}, {3.0, -6.0}, {8.0, -11.0}, {13.0, -12.5}, {16.5, -10.5},
        {16.5, -6.0}, {13.0, -1.5}, {7.0, 1.0}, {2.0, 1.5}
    };
    static constexpr double HIND[8][2] = {
        {0.0, 1.0}, {6.0, 1.5}, {11.0, 4.0}, {12.5, 8.5},
        {10.5, 12.5}, {6.5, 13.5}, {3.0, 11.0}, {0.5, 6.0}
    };
    static constexpr double FSPOTS[4][2] = {
        {13.2, -10.2}, {15.2, -8.4}, {14.6, -5.6}, {11.6, -11.4}
    };
    static constexpr double VA_FORE[3] = {-1.2, -0.75, -0.3};
    static constexpr double VA_HIND[3] = {0.5, 1.0, 1.45};

    auto in_poly = [](const double (*pts)[2], int n, double x, double y) -> bool {
        bool inside = false;
        int j = n - 1;
        for (int i = 0; i < n; ++i) {
            double xi = pts[i][0], yi = pts[i][1];
            double xj = pts[j][0], yj = pts[j][1];
            if ((yi > y) != (yj > y) && x < ((xj - xi) * (y - yi)) / (yj - yi) + xi) {
                inside = !inside;
            }
            j = i;
        }
        return inside;
    };
    auto edge_dist = [](const double (*pts)[2], int n, double x, double y) -> double {
        double m = 1e30;
        int j = n - 1;
        for (int i = 0; i < n; ++i) {
            double ax = pts[j][0], ay = pts[j][1];
            double bx = pts[i][0], by = pts[i][1];
            double dx = bx - ax, dy = by - ay;
            double L2 = dx * dx + dy * dy;
            if (L2 == 0.0) L2 = 1.0;
            double u = kpc_clamp01(((x - ax) * dx + (y - ay) * dy) / L2);
            double px = ax + dx * u - x;
            double py = ay + dy * u - y;
            double d = std::sqrt(px * px + py * py);
            if (d < m) m = d;
            j = i;
        }
        return m;
    };

    auto wing_color = [&](bool hind, double u, double v) -> int32_t {
        const double (*pts)[2] = hind ? HIND : FORE;
        int n = hind ? 8 : 9;
        double e = edge_dist(pts, n, u, v);
        double r = std::sqrt(u * u + v * v);
        double ang = std::atan2(v, u);
        if (e < 1.0) return pal[0];
        if (!hind) {
            if (u + v * -0.45 > 14.2 || (r > 12.5 && v < -4.0)) {
                for (int k = 0; k < 4; ++k) {
                    double d0 = u - FSPOTS[k][0], d1 = v - FSPOTS[k][1];
                    if (std::sqrt(d0 * d0 + d1 * d1) < 0.9) return pal[6];
                }
                return pal[0];
            }
        } else {
            if (e < 2.0 && r > 8.0) return std::sin(ang * 10.0) > 0.5 ? pal[5] : pal[1];
            double dd = std::sqrt((u - 7.6) * (u - 7.6) + (v - 9.4) * (v - 9.4));
            if (dd < 0.7) return pal[6];
            if (dd < 1.4) return pal[0];
            if (dd < 2.2) return sp[2];
        }
        const double *vas = hind ? VA_HIND : VA_FORE;
        for (int k = 0; k < 3; ++k) {
            if (std::fabs(ang - vas[k]) * r < 0.45 && r > 3.5) return pal[1];
        }
        if (r < 3.0) return pal[2];
        if (r < 6.0) return pal[3];
        if (!hind && e < 2.4 && v < -3.0) return pal[5];
        return pal[4];
    };

    for (int si = 0; si < 2; ++si) {
        double s = si == 0 ? -1.0 : 1.0;
        for (int hi = 0; hi < 2; ++hi) {
            bool hind = (hi == 0);
            const double (*pts)[2] = hind ? HIND : FORE;
            int n = hind ? 8 : 9;
            for (int yy = -15; yy <= 16; ++yy) {
                double v = (double)yy + 0.5;
                for (int xx = -20; xx <= 20; ++xx) {
                    double x = (double)xx + 0.5;
                    if (kpc_signf(x + 0.001) != s) continue;
                    double u = (std::fabs(x) - 1.0) / w;
                    if (u < 0.0 || !in_poly(pts, n, u, v)) continue;
                    int32_t col = wing_color(hind, u, v);
                    if (w < 0.5 && col != pal[0]) {
                        col = color_mix((uint32_t)col, (uint32_t)pal[1], (0.5 - w) * 1.6);
                    }
                    kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, (double)xx, (double)yy, col, 1.0f, 0);
                }
            }
        }
    }
}

// =========================================================================
// Kernel: critters_jellyfish_bell(gc, ga, gtag, gdd, pal, pi, pf)
// pi: [gx0, gy0, gw, gh, bx, by]
// pf: [Bx, By, Bc, BW, BH]
// =========================================================================
static void fn_kpc_critters_jellyfish_bell(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *gc = arg_pi32(args[0]);
    float *ga = G.pf32_idx(G.ptr_pf32((GDExtensionVariantPtr)args[1]), 0);
    uint8_t *gtag = arg_pba(args[2]);
    uint8_t *gdd = arg_pba(args[3]);
    const int32_t *pal = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);

    int gx0 = pi[0], gy0 = pi[1], gw = pi[2], gh = pi[3], bx = pi[4], by = pi[5];
    double Bx = pf[0], By = pf[1], Bc = pf[2], BW = pf[3], BH = pf[4];
    int total = gw * gh;

    auto half_w = [&](double h) -> double {
        if (h > BH) return -1.0;
        double hh = std::max(0.0, h) / BH;
        double hw = (BW / 2.0) * std::sqrt(std::max(0.0, 1.0 - hh * hh));
        if (h < BH * 0.3) hw -= Bc * 2.4 * (1.0 - h / (BH * 0.3));
        return hw;
    };
    auto scallop = [&](double dx) -> double {
        return 1.1 * std::max(0.0, std::sin((dx / (BW / 2.0)) * KPC_PI * 4.0 + KPC_PI / 2.0));
    };

    for (int yy = -26; yy <= 3; ++yy) {
        double Y = (double)yy + 0.5 + (double)by;
        double h = By - Y;
        double hw = half_w(std::max(0.0, h));
        if (hw < 0.0) continue;
        for (int xx = -20; xx <= 20; ++xx) {
            double X = (double)xx + 0.5 + (double)bx;
            double dx = X - Bx;
            if (h < -scallop(dx) || std::fabs(dx) > hw) continue;
            kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, (double)xx, (double)yy, pal[3], 1.0f, 1);
        }
    }

    // depths(4)
    std::memset(gdd, 0, (size_t)total);
    static std::vector<int> q;
    q.clear();
    q.reserve((size_t)total);
    for (int i = 0; i < total; ++i) {
        if (gc[i] == 0) continue;
        int x = i % gw, y = i / gw;
        if (x == 0 || y == 0 || x == gw - 1 || y == gh - 1 || gc[i - 1] == 0 || gc[i + 1] == 0 || gc[i - gw] == 0 || gc[i + gw] == 0) {
            gdd[i] = 1;
            q.push_back(i);
        }
    }
    size_t qi = 0;
    while (qi < q.size()) {
        int i = q[qi++];
        int v = gdd[i];
        if (v >= 4) continue;
        int nb[4] = {i - 1, i + 1, i - gw, i + gw};
        for (int nbi = 0; nbi < 4; ++nbi) {
            int j = nb[nbi];
            if (j >= 0 && j < total && gc[j] != 0 && gdd[j] == 0) {
                gdd[j] = (uint8_t)(v + 1);
                q.push_back(j);
            }
        }
    }
    for (int i = 0; i < total; ++i) {
        if (gc[i] != 0 && gdd[i] == 0) gdd[i] = 4;
    }

    // recolor
    double iw = BW * 0.36, ih = BH * 0.66;
    double lx = Bx - BW * 0.22, ly = By - BH * 0.78;
    for (int i = 0; i < total; ++i) {
        if (gc[i] == 0 || gtag[i] != 1) continue;
        int x = gx0 + (i % gw);
        int y = gy0 + (i / gw);
        double X = (double)(x + bx) + 0.5;
        double Y = (double)(y + by) + 0.5;
        int dp = (int)gdd[i];
        double dx = X - Bx;
        double h = By - Y;
        double v = h / BH;
        int32_t col = pal[3];
        double al = 0.26 + 0.2 * kpc_clamp01(v);
        double dxw = dx / iw, hh = std::max(0.0, h) / ih;
        double ie = dxw * dxw + hh * hh;
        if (ie > 0.8 && ie < 1.12 && h > 0.5) { col = pal[4]; al = 0.55; }
        if (h < 1.0) { col = pal[5]; al = 0.85; }
        if (dp == 2) { col = (v > 0.5 && dx < 0.0) ? pal[5] : pal[4]; al = 0.75; }
        if (dp == 1) { col = (dx < 0.0 && v > 0.25) ? pal[6] : pal[5]; al = 0.92; }
        double gx = X - lx, gy = Y - ly;
        if (dp == 2 && dx < -1.0 && v > 0.45 && gx * gx + gy * gy < 26.0) { col = pal[7]; al = 1.0; }
        ga[i] = (float)al;
        gc[i] = col;
    }

    // ribs
    const double svals[2] = {-0.62, 0.62};
    for (int si = 0; si < 2; ++si) {
        double s = svals[si];
        for (double h = 2.0; h < BH - 2.0; h += 1.0) {
            double hw2 = half_w(h);
            double x = Bx + s * hw2 * 0.9 - (double)bx;
            double y = By - h - (double)by;
            int idx = kpc_grid_idx(gx0, gy0, gw, gh, x, y);
            if (idx >= 0 && gdd[idx] >= 3) {
                gc[idx] = pal[4];
                ga[idx] = 0.5f;
                gtag[idx] = 0;
            }
        }
    }

    // inner glowing core
    double cy = By - BH * 0.42;
    double rx = BW * 0.2, ry = BH * 0.2;
    int y2_end = (int)(cy + ry);
    int x2_end = (int)(Bx + rx);
    for (int y2 = (int)std::floor(cy - ry); y2 <= y2_end; ++y2) {
        double dy = ((double)y2 + 0.5 - cy) / ry;
        double dy2 = dy * dy;
        for (int x2 = (int)std::floor(Bx - rx); x2 <= x2_end; ++x2) {
            double dx = ((double)x2 + 0.5 - Bx) / rx;
            double d = dx * dx + dy2;
            if (d <= 1.0) {
                int idx = kpc_grid_idx(gx0, gy0, gw, gh, (double)(x2 - bx), (double)(y2 - by));
                if (idx >= 0 && gdd[idx] >= 2) {
                    gc[idx] = d < 0.3 ? pal[6] : (d < 0.65 ? pal[5] : pal[4]);
                    ga[idx] = d < 0.3 ? 0.9f : 0.6f;
                    gtag[idx] = 0;
                }
            }
        }
    }

    // outline(ny > 0 ? 0 : pal[1], 0.9)
    static std::vector<int32_t> src;
    src.assign(gc, gc + total);
    int32_t oc = pal[1];
    for (int y = 0; y < gh; ++y) {
        int row = y * gw;
        for (int x = 0; x < gw; ++x) {
            int i = row + x;
            if (src[i] != 0) continue;
            bool l = x > 0 && src[i - 1] != 0;
            bool r = x < gw - 1 && src[i + 1] != 0;
            bool u = y > 0 && src[i - gw] != 0;
            bool dn = y < gh - 1 && src[i + gw] != 0;
            if (!(l || r || u || dn)) continue;
            int ny = (u ? 1 : 0) - (dn ? 1 : 0);
            if (ny <= 0 && oc != 0) {
                gc[i] = oc;
                ga[i] = 0.9f;
                gtag[i] = 255;
            }
        }
    }
}

// =========================================================================
// Kernel: critters_jellyfish_arm(gc, ga, gtag, pal, pts_xy, pi)
// pi: [gx0, gy0, gw, gh, n, back_flag]
// =========================================================================
static void fn_kpc_critters_jellyfish_arm(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 6) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *gc = arg_pi32(args[0]);
    float *ga = G.pf32_idx(G.ptr_pf32((GDExtensionVariantPtr)args[1]), 0);
    uint8_t *gtag = arg_pba(args[2]);
    const int32_t *pal = arg_pi32_const(args[3]);
    const double *pts = arg_pf64_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);

    int gx0 = pi[0], gy0 = pi[1], gw = pi[2], gh = pi[3], n = pi[4];
    bool back = pi[5] != 0;
    float al = back ? 0.6f : 0.88f;
    int32_t c_neg = back ? pal[4] : pal[6];
    int32_t c_pos = back ? pal[2] : pal[4];
    int32_t c_mid = back ? pal[3] : pal[5];
    int last_row = -1000000000;

    for (int k = 1; k < n; ++k) {
        double x0 = pts[(k - 1) * 2], y0 = pts[(k - 1) * 2 + 1];
        double x1 = pts[k * 2], y1 = pts[k * 2 + 1];
        int m = std::max(1, (int)std::ceil(std::fabs(y1 - y0) * 2.0));
        for (int j = 0; j < m; ++j) {
            double q = (double)j / (double)m;
            double x = kpc_lerp(x0, x1, q);
            double y = kpc_lerp(y0, y1, q);
            double u = ((double)(k - 1) + q) / (double)(n - 1);
            double wd = kpc_lerp(2.2, 0.6, u);
            int iend = (int)std::ceil(wd);
            for (int ii = -iend; ii <= iend; ++ii) {
                if (std::fabs((double)ii) <= wd + 0.2) {
                    int32_t col = ii < 0 ? c_neg : (ii > 0 ? c_pos : c_mid);
                    kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, x + (double)ii, y, col, al, 0);
                }
            }
            int row = (int)std::floor(y);
            if (row != last_row && (row % 3) == 0 && u < 0.85) {
                double side = (std::fmod((double)row / 3.0, 2.0) != 0.0) ? (-wd - 1.2) : (wd + 1.2);
                kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, x + side, y, c_neg, al, 0);
            }
            last_row = row;
        }
    }
}

// =========================================================================
// Kernel: critters_flying_skull(gc, ga, gtag, B, F, pi, pf)
// pi: [gx0, gy0, gw, gh, socket_col]
// pf: [open_val]
// =========================================================================
static void fn_kpc_critters_flying_skull(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *gc = arg_pi32(args[0]);
    float *ga = G.pf32_idx(G.ptr_pf32((GDExtensionVariantPtr)args[1]), 0);
    uint8_t *gtag = arg_pba(args[2]);
    const int32_t *B = arg_pi32_const(args[3]);
    const int32_t *F = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);

    int gx0 = pi[0], gy0 = pi[1], gw = pi[2], gh = pi[3];
    int32_t SOCKET = pi[4];
    double open = pf[0];

    int32_t warm = color_mix((uint32_t)B[6], (uint32_t)F[6], 0.45);
    int32_t rim = color_mix((uint32_t)B[5], (uint32_t)F[5], 0.3);
    int32_t sock_rim = color_mix((uint32_t)B[2], (uint32_t)F[4], 0.55);
    int32_t top_out = color_mix((uint32_t)B[0], (uint32_t)F[1], 0.75);
    int32_t gap_bot = color_mix((uint32_t)SOCKET, (uint32_t)F[3], 0.5);

    auto in_skull = [](double x, double y) -> bool {
        double cx = x / 11.0, cy = (y + 6.0) / 10.5;
        if (cx * cx + cy * cy <= 1.0) return true;
        return y >= -3.0 && y <= 6.5 && std::fabs(x) <= kpc_lerp(10.2, 7.2, (y + 3.0) / 9.5);
    };
    auto brow_y = [](double x) -> double {
        return -6.6 + (8.5 - std::fabs(x)) * 0.3;
    };
    auto in_socket = [&](double x, double y) -> bool {
        double sx = (std::fabs(x) - 5.1) / 3.3, sy = (y + 2.9) / 3.3;
        return sx * sx + sy * sy <= 1.0 && y > brow_y(x);
    };
    auto in_jaw = [](double x, double y, double jy) -> bool {
        double v = y - jy;
        double hw = 7.4 - v * 0.45 - (v > 4.0 ? (v - 4.0) * 1.2 : 0.0);
        return v >= 0.0 && v <= 5.5 && std::fabs(x) <= hw;
    };

    const double lx = -4.0, ly = -15.0;
    for (int yy = -17; yy <= 8; ++yy) {
        double y = (double)yy + 0.5;
        for (int xx = -12; xx <= 12; ++xx) {
            double x = (double)xx + 0.5;
            if (!in_skull(x, y)) continue;
            int32_t col = in_skull(lx + (x - lx) / 0.45, ly + (y - ly) / 0.45) ? B[5]
                        : (in_skull(lx + (x - lx) / 0.74, ly + (y - ly) / 0.74) ? B[4] : B[3]);
            double ax = std::fabs(x);
            if (ax > 8.2 && y > -7.0 && y < -1.0) col = x < 0.0 ? B[3] : B[2];
            if (!in_skull(x + 2.0, y + 2.2) || (x > 0.0 && !in_skull(x + 2.6, y))) col = B[2];
            if (!in_skull(x + 1.0, y + 1.2) && y > 2.0) col = B[1];
            if (!in_skull(x, y - 1.5)) col = ax < 7.0 ? warm : rim;
            else if (!in_skull(x, y - 2.5) && ax < 6.0) col = rim;
            double byv = brow_y(x);
            if (y > byv - 1.2 && y < byv + 0.4 && ax > 1.6 && ax < 8.6) col = x < 0.0 ? B[4] : B[3];
            if (ax > 6.2 && ax < 9.2 && y > 0.0 && y < 2.0) col = x < 0.0 ? B[5] : B[3];
            if (y > 6.0) {
                if (ax > 6.4) continue;
                int cx = (int)std::floor(x);
                bool gap = (cx == -6 || cx == -3 || cx == 2 || cx == 5);
                if (gap) col = B[1];
                else if (y < 7.0) col = x < 0.0 ? B[5] : B[4];
                else col = (cx == -1 || cx == 0) ? B[3] : B[4];
            }
            kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, (double)xx, (double)yy, col, 1.0f, 0);
        }
    }

    for (int yy = -7; yy <= 1; ++yy) {
        double y = (double)yy + 0.5;
        for (int xx = -9; xx <= 9; ++xx) {
            double x = (double)xx + 0.5;
            if (!in_socket(x, y)) continue;
            int32_t col = !in_socket(x, y + 1.3) ? sock_rim : SOCKET;
            kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, (double)xx, (double)yy, col, 1.0f, 0);
        }
    }

    static constexpr int NOSE[8][2] = {{-1, 1}, {0, 1}, {-2, 2}, {-1, 2}, {0, 2}, {1, 2}, {-2, 3}, {1, 3}};
    for (int k = 0; k < 8; ++k) {
        kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, (double)NOSE[k][0], (double)NOSE[k][1], NOSE[k][1] == 3 ? B[1] : SOCKET);
    }
    kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, -1.0, 3.0, B[2]);
    kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, 0.0, 3.0, B[2]);

    static constexpr int CRACK[8][2] = {{4, -16}, {4, -15}, {5, -14}, {5, -13}, {4, -12}, {5, -11}, {6, -10}, {6, -9}};
    for (int k = 0; k < 8; ++k) {
        kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, (double)CRACK[k][0], (double)CRACK[k][1], B[1]);
        kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, (double)(CRACK[k][0] - 1), (double)CRACK[k][1], B[5]);
    }
    kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, 7.0, -7.0, B[1]);
    kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, 8.0, -6.0, B[1]);

    double jy = 8.0 + open;
    int jy_end = (int)std::floor(jy + 6.0);
    for (int yy = 4; yy <= jy_end; ++yy) {
        double y = (double)yy + 0.5;
        for (int xx = -8; xx <= 8; ++xx) {
            double x = (double)xx + 0.5;
            double ax = std::fabs(x);
            int32_t col = 0;
            if (ax > 6.6 && ax < 8.1 && y > 4.0 && y < jy + 2.0) {
                col = x < 0.0 ? B[3] : B[2];
            } else if (y >= jy && y <= jy + 5.5) {
                double v = y - jy;
                double hw = 7.4 - v * 0.45 - (v > 4.0 ? (v - 4.0) * 1.2 : 0.0);
                if (ax <= hw) {
                    if (v < 1.5) {
                        if (ax > 6.0) col = x < 0.0 ? B[4] : B[3];
                        else {
                            int cx = (int)std::floor(x);
                            bool gap = (cx == -5 || cx == -2 || cx == 1 || cx == 4);
                            col = gap ? B[1] : (v < 1.0 ? B[5] : B[4]);
                        }
                    } else if (!in_jaw(x + 1.6, y + 1.6, jy)) {
                        col = B[1];
                    } else {
                        col = v < 2.5 ? (x < 0.0 ? B[4] : B[3]) : B[3];
                    }
                }
            }
            if (col != 0) kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, (double)xx, (double)yy, col, 1.0f, 0);
        }
    }

    if (open > 0.0) {
        for (double y = 8.0; y < jy; y += 1.0) {
            int32_t col = (y == jy - 1.0) ? gap_bot : SOCKET;
            for (double x = -6.0; x <= 5.0; x += 1.0) {
                kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, x, y, col, 1.0f, 0);
            }
        }
    }

    int total = gw * gh;
    static std::vector<int32_t> src;
    src.assign(gc, gc + total);
    for (int y = 0; y < gh; ++y) {
        int row = y * gw;
        for (int x = 0; x < gw; ++x) {
            int i = row + x;
            if (src[i] != 0) continue;
            bool l = x > 0 && src[i - 1] != 0;
            bool r = x < gw - 1 && src[i + 1] != 0;
            bool u = y > 0 && src[i - gw] != 0;
            bool dn = y < gh - 1 && src[i + gw] != 0;
            if (!(l || r || u || dn)) continue;
            int ny = (u ? 1 : 0) - (dn ? 1 : 0);
            int32_t oc = ny < 0 ? top_out : B[0];
            if (oc != 0) {
                gc[i] = oc;
                ga[i] = 1.0f;
                gtag[i] = 255;
            }
        }
    }
}

// =========================================================================
// Kernel: critters_slime_body(gc, ga, gtag, pal, pi, pf)
// pi: [gx0, gy0, gw, gh]
// pf: [by, lean, rnd, W, H]
// =========================================================================
static void fn_kpc_critters_slime_body(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 6) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *gc = arg_pi32(args[0]);
    float *ga = G.pf32_idx(G.ptr_pf32((GDExtensionVariantPtr)args[1]), 0);
    uint8_t *gtag = arg_pba(args[2]);
    const int32_t *pal = arg_pi32_const(args[3]);
    const int32_t *pi = arg_pi32_const(args[4]);
    const double *pf = arg_pf64_const(args[5]);

    int gx0 = pi[0], gy0 = pi[1], gw = pi[2], gh = pi[3];
    double by = pf[0], lean = pf[1], rnd = pf[2], W = pf[3], H = pf[4];
    const double VC = 0.4;
    double yb = by - 1.0;
    double half = W / 2.0 + 3.0;
    double cx = lean * 0.45 * H;
    double cy = yb - H * 0.5;
    double lx = cx - W * 0.24;
    double ly = cy - H * 0.36;

    auto half_w = [&](double v) -> double {
        if (v < 0.0 || v > 1.0) return -1.0;
        if (v >= VC) {
            double q = (v - VC) / (1.0 - VC);
            return (W / 2.0) * std::sqrt(1.0 - q * q);
        }
        double q2 = (VC - v) / VC;
        double hb = v * H;
        const double rc = 3.0;
        double hw = (W / 2.0) * std::sqrt(std::max(0.0, 1.0 - rnd * q2 * q2));
        if (hb < rc) {
            double dh = rc - hb;
            hw -= rc - std::sqrt(rc * rc - dh * dh);
        }
        return hw;
    };
    auto inside = [&](double x, double y) -> bool {
        double v = (yb - y) / H;
        double hw = half_w(v);
        return hw >= 0.0 && std::fabs(x - lean * v * H) <= hw;
    };

    int yy0 = (int)std::floor(yb - H - 1.0), yy1 = (int)std::floor(yb);
    int xx0 = (int)std::floor(-half), xx1 = (int)std::floor(half);
    double hw_ratio = H / W;

    for (int yy = yy0; yy <= yy1; ++yy) {
        double y = (double)yy + 0.5;
        double v = (yb - y) / H;
        for (int xx = xx0; xx <= xx1; ++xx) {
            double x = (double)xx + 0.5;
            if (!inside(x, y)) continue;
            float al = 0.92f;
            int idx_c = inside(lx + (x - lx) / 0.42, ly + (y - ly) / 0.42) ? 5
                      : (inside(lx + (x - lx) / 0.7, ly + (y - ly) / 0.7) ? 4 : 3);
            if (v < 0.3 && inside(x, y + 1.4)) {
                idx_c = !inside(x, y + 2.4) ? 5 : (v < 0.2 ? 4 : idx_c);
            }
            bool not_dr = !inside(x + 2.0, y + 2.4);
            if (not_dr) {
                idx_c = 2;
                al = 1.0f;
            }
            double ang = std::atan2(y - cy, (x - cx) * hw_ratio);
            if (!inside(x - 1.6, y - 1.6) && inside(x - 0.7, y - 0.7) && ang > -2.75 && ang < -1.55) {
                idx_c = (ang > -2.45 && ang < -1.8) ? 6 : 5;
                al = 1.0f;
            }
            if (idx_c == 2 && inside(x + 1.0, y + 1.2) && not_dr && ang > 0.3 && ang < 1.5) {
                idx_c = 4;
            }
            kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, (double)xx, (double)yy, pal[idx_c], al, 1);
        }
    }

    int hx = (int)jround(cx - W * 0.27);
    int hy = (int)jround(cy - H * 0.14);
    if (inside((double)hx - 1.0, (double)hy) && inside((double)hx + 1.0, (double)hy + 1.0)) {
        kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, (double)hx, (double)hy, pal[6], 1.0f, 0);
        kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, (double)hx, (double)(hy + 1), pal[5], 1.0f, 0);
    }
}

// =========================================================================
// Kernel: critters_slime_outline(gc, ga, gtag, pi, y_thresh)
// pi: [gx0, gy0, gw, gh, pal0, pal1]
// =========================================================================
static void fn_kpc_critters_slime_outline(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *gc = arg_pi32(args[0]);
    float *ga = G.pf32_idx(G.ptr_pf32((GDExtensionVariantPtr)args[1]), 0);
    uint8_t *gtag = arg_pba(args[2]);
    const int32_t *pi = arg_pi32_const(args[3]);
    double y_thresh = arg_float(args[4]);

    int gy0 = pi[1], gw = pi[2], gh = pi[3];
    int32_t pal0 = pi[4], pal1 = pi[5];
    int total = gw * gh;
    static std::vector<int32_t> src;
    src.assign(gc, gc + total);
    for (int y = 0; y < gh; ++y) {
        int row = y * gw;
        bool y_lt = (double)(gy0 + y) < y_thresh;
        for (int x = 0; x < gw; ++x) {
            int i = row + x;
            if (src[i] != 0) continue;
            bool l = x > 0 && src[i - 1] != 0;
            bool r = x < gw - 1 && src[i + 1] != 0;
            bool u = y > 0 && src[i - gw] != 0;
            bool dn = y < gh - 1 && src[i + gw] != 0;
            if (!(l || r || u || dn)) continue;
            int nx = (l ? 1 : 0) - (r ? 1 : 0);
            int ny = (u ? 1 : 0) - (dn ? 1 : 0);
            int32_t cc = (ny < 0 && nx <= 0 && y_lt) ? pal1 : pal0;
            if (cc != 0) {
                gc[i] = cc;
                ga[i] = 1.0f;
                gtag[i] = 255;
            }
        }
    }
}

// =========================================================================
// Kernel: critters_fish(gc, ga, gtag, pal, sp, pi, pf)
// pi: [gx0, gy0, gw, gh, back_flag]
// pf: [s, t, ph, dart]
// =========================================================================
static void fn_kpc_critters_fish(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *gc = arg_pi32(args[0]);
    float *ga = G.pf32_idx(G.ptr_pf32((GDExtensionVariantPtr)args[1]), 0);
    uint8_t *gtag = arg_pba(args[2]);
    const int32_t *pal = arg_pi32_const(args[3]);
    const int32_t *sp = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);

    int gx0 = pi[0], gy0 = pi[1], gw = pi[2], gh = pi[3];
    bool back = pi[4] != 0;
    double s = pf[0], t = pf[1], ph = pf[2], dart = pf[3];
    const double D = 4.8;

    double L = 15.0 * s;
    double H = 8.0 * s;
    double beats = 12.0 + (dart > 0.0 ? 6.0 : 0.0);
    double w = (t / D) * KPC_TAU * beats + ph * KPC_TAU;
    double amp = (1.3 + 1.2 * dart) * s;

    auto bend = [&](double u) -> double {
        return amp * std::pow(u, 1.8) * std::sin(w - 4.0 * u);
    };
    auto hh = [&](double u) -> double {
        double p = u < 0.3 ? std::sqrt(u / 0.3) : (1.0 - std::pow((u - 0.3) / 0.7, 1.5) * 0.72);
        return (H / 2.0) * p;
    };

    int yy0 = (int)std::floor(-H), yy1 = (int)std::floor(H);
    int xx0 = (int)std::floor(-L), xx1 = 0;
    for (int yy = yy0; yy <= yy1; ++yy) {
        double y = (double)yy + 0.5;
        for (int xx = xx0; xx <= xx1; ++xx) {
            double x = (double)xx + 0.5;
            double u = -x / L;
            if (u < 0.0 || u > 1.0) continue;
            double dy = y - bend(u);
            double h = hh(u);
            if (std::fabs(dy) > h) continue;
            double v = dy / h;
            int32_t col;
            if (v > -0.12 && v < 0.12 && u > 0.22 && u < 0.92) col = u < 0.3 ? sp[1] : sp[v < 0.0 ? 2 : 1];
            else if (v < -0.6) col = (u < 0.5 && v < -0.8) ? pal[3] : pal[2];
            else if (v < -0.12) col = pal[3];
            else if (v < 0.5) col = pal[4];
            else col = v > 0.86 ? pal[4] : pal[5];
            kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, (double)xx, (double)yy, col, 1.0f, 0);
        }
    }

    auto fill_poly = [&](const double (*pts)[2], int n, float al, auto &&col_fn) {
        double bx0 = 1e30, by0 = 1e30, bx1 = -1e30, by1 = -1e30;
        for (int i = 0; i < n; ++i) {
            if (pts[i][0] < bx0) bx0 = pts[i][0];
            if (pts[i][0] > bx1) bx1 = pts[i][0];
            if (pts[i][1] < by0) by0 = pts[i][1];
            if (pts[i][1] > by1) by1 = pts[i][1];
        }
        int py0 = (int)std::floor(by0), py1 = (int)std::floor(by1);
        int px0 = (int)std::floor(bx0), px1 = (int)std::floor(bx1);
        for (int yy = py0; yy <= py1; ++yy) {
            double y = (double)yy + 0.5;
            for (int xx = px0; xx <= px1; ++xx) {
                double x = (double)xx + 0.5;
                bool inside = false;
                int j = n - 1;
                for (int i = 0; i < n; ++i) {
                    double xi = pts[i][0], yi = pts[i][1];
                    double xj = pts[j][0], yj = pts[j][1];
                    if ((yi > y) != (yj > y) && x < ((xj - xi) * (y - yi)) / (yj - yi) + xi) {
                        inside = !inside;
                    }
                    j = i;
                }
                if (inside) {
                    kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, (double)xx, (double)yy, col_fn(x, y), al, 0);
                }
            }
        }
    };

    double tb = bend(1.0);
    double ta = std::atan(amp * 1.8 * 0.9 * std::cos(w - 4.0)) * 0.8;
    double cta = std::cos(ta), sta = std::sin(ta);
    double TL = 6.0 * s;
    double hb = hh(1.0);
    auto rot_x = [&](double dx, double dy) -> double { return -(L + dx * cta - dy * sta); };
    auto rot_y = [&](double dx, double dy) -> double { return tb + dx * sta + dy * cta; };
    double tail[5][2] = {
        {rot_x(-0.5, -hb), rot_y(-0.5, -hb)},
        {rot_x(TL, -hb - 3.4 * s), rot_y(TL, -hb - 3.4 * s)},
        {rot_x(TL * 0.62, 0.0), rot_y(TL * 0.62, 0.0)},
        {rot_x(TL, hb + 3.4 * s), rot_y(TL, hb + 3.4 * s)},
        {rot_x(-0.5, hb), rot_y(-0.5, hb)}
    };
    fill_poly(tail, 5, 0.88f, [&](double, double y) -> int32_t { return y < tb - 1.0 ? pal[4] : pal[3]; });

    double d0 = 0.34, d1 = 0.66;
    double bd0 = bend(d0), hd0 = hh(d0), bd1 = bend(d1), hd1 = hh(d1);
    double dorsal[3][2] = {
        {-d0 * L, bd0 - hd0 + 0.5},
        {-(d0 + 0.08) * L, bd0 - hd0 - 3.6 * s},
        {-d1 * L, bd1 - hd1 + 0.5}
    };
    fill_poly(dorsal, 3, 0.85f, [&](double x, double) -> int32_t { return (((int)jround(x)) % 2 != 0) ? pal[3] : pal[4]; });

    double pf_v = std::sin(w * 0.5) * 1.2;
    kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, -0.34 * L, bd0 + 1.5 * s + pf_v * 0.3, pal[4], 0.85f);
    kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, -0.34 * L - 1.0, bd0 + 2.0 * s + pf_v * 0.6, pal[4], 0.85f);

    double b26 = bend(0.26);
    for (int y = -2; y <= 1; ++y) {
        kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, -0.26 * L, b26 + (double)y * s, pal[2], 1.0f);
    }

    double ex = -0.13 * L - 1.0;
    double ey = bend(0.13) - 0.25 * H;
    kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, ex, ey, pal[0], 1.0f);
    kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, ex + 1.0, ey, pal[0], 1.0f);
    kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, ex, ey + 1.0, pal[1], 1.0f);
    kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, ex + 1.0, ey + 1.0, pal[0], 1.0f);
    kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, ex + 1.0, ey, pal[6], 1.0f);

    int total = gw * gh;
    static std::vector<int32_t> src;
    src.assign(gc, gc + total);
    int32_t oc = pal[0];
    for (int y = 0; y < gh; ++y) {
        int row = y * gw;
        for (int x = 0; x < gw; ++x) {
            int i = row + x;
            if (src[i] != 0) continue;
            bool l = x > 0 && src[i - 1] != 0;
            bool r = x < gw - 1 && src[i + 1] != 0;
            bool u = y > 0 && src[i - gw] != 0;
            bool dn = y < gh - 1 && src[i + gw] != 0;
            if (!(l || r || u || dn)) continue;
            if (oc != 0) {
                gc[i] = oc;
                ga[i] = 1.0f;
                gtag[i] = 255;
            }
        }
    }

    if (back) {
        uint32_t p1 = (uint32_t)pal[1];
        for (int i = 0; i < total; ++i) {
            if (gc[i] != 0) gc[i] = color_mix((uint32_t)gc[i], p1, 0.42);
        }
    }
}

// =========================================================================
// Kernel: critters_shadow(Cbuf, pi, pf)
// pi: [pw, ph, pox, poy, col]
// pf: [ptx, pty, pfx, fd, cx, cy, rx, ry, a]
// =========================================================================
static void fn_kpc_critters_shadow(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 3) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *pi = arg_pi32_const(args[1]);
    const double *pf = arg_pf64_const(args[2]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int32_t col = pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double cx = pf[4], cy = pf[5], rx = pf[6], ry = pf[7], a = pf[8];
    if (rx <= 0.0 || ry <= 0.0 || a <= 0.0 || col == 0) return;

    int yy0 = (int)std::floor(cy - ry), yy1 = (int)std::ceil(cy + ry);
    int xx0 = (int)std::floor(cx - rx), xx1 = (int)std::ceil(cx + rx);
    for (int yy = yy0; yy <= yy1; ++yy) {
        double dy = ((double)yy + 0.5 - cy) / ry;
        double dy2 = dy * dy;
        if (dy2 >= 1.0) continue;
        for (int xx = xx0; xx <= xx1; ++xx) {
            double dx = ((double)xx + 0.5 - cx) / rx;
            double dd = dx * dx + dy2;
            if (dd < 1.0) {
                sp_blend_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)xx, (double)yy, col, a * std::pow(1.0 - dd, 0.7));
            }
        }
    }
}

// =========================================================================
// Kernel: critters_bubble(Cbuf, Lbuf, lx0, lx1, cols, pi, pf) -> ly_packed
// pi: [pw, ph, pox, poy]
// pf: [ptx, pty, pfx, fd, lk, cx, cy, r, al, wob]
// =========================================================================
static void fn_kpc_critters_bubble(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *cols = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double cx = pf[5], cy = pf[6], r = pf[7], al = pf[8], wob = pf[9];
    int32_t HI = cols[0], LIT = cols[1], RIM = cols[2], SHADE = cols[3];
    int ly_min = ph, ly_max = -1;

    if (r < 0.9) {
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, cx, cy, r < 0.7 ? RIM : LIT, al);
        ret_int(r_ret, -1);
        return;
    }
    if (r < 1.5) {
        double px = std::floor(cx), py = std::floor(cy);
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, px, py, HI, al);
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, px + 1.0, py, LIT, al);
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, px, py + 1.0, RIM, al);
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, px + 1.0, py + 1.0, SHADE, al);
        sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, cx + 0.5, cy + 0.5, 3.0, LIT, 0.12 * al, ly_min, ly_max);
        ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
        return;
    }
    double rx = r * (1.0 + wob), ry = r * (1.0 - wob);
    double inv_s2 = 1.0 / std::sqrt(2.0);
    int yy0 = (int)std::floor(cy - ry - 1.0), yy1 = (int)std::ceil(cy + ry + 1.0);
    int xx0 = (int)std::floor(cx - rx - 1.0), xx1 = (int)std::ceil(cx + rx + 1.0);
    for (int yy = yy0; yy <= yy1; ++yy) {
        double dy = ((double)yy + 0.5 - cy) / ry;
        double dy2 = dy * dy;
        for (int xx = xx0; xx <= xx1; ++xx) {
            double dx = ((double)xx + 0.5 - cx) / rx;
            double dd = std::sqrt(dx * dx + dy2) * r;
            if (dd <= r + 0.5 && dd > r - 0.6) {
                double l = (-dx - dy) * inv_s2 / std::max(0.01, dd / r);
                int32_t cc = l > 0.45 ? LIT : (l < -0.55 ? SHADE : RIM);
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)xx, (double)yy, cc, al);
            }
        }
    }
    double hx = jround(cx - rx * 0.45), hy = jround(cy - ry * 0.45);
    put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, hx, hy, HI, al);
    if (r >= 2.5) {
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, hx + 1.0, hy, LIT, al);
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, hx, hy + 1.0, LIT, al);
    }
    if (r >= 2.0) {
        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, jround(cx + rx * 0.5), jround(cy + ry * 0.5), LIT, al);
    }
    sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, cx, cy, r * 2.4 + 2.0, RIM, 0.14 * al, ly_min, ly_max);
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel: pickups_power_star_body(col, c8, pi, pf)
// pi: [lw, lh, lox, loy]
// pf: [cx, cy, rot, sc]
// =========================================================================
static void fn_kpc_pickups_power_star_body(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *col = arg_pi32(args[0]);
    const int32_t *c8 = arg_pi32_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);

    int lw = pi[0], lh = pi[1], lox = pi[2], loy = pi[3];
    double cx = pf[0], cy = pf[1], rot = pf[2], sc = pf[3];
    const double RO = 11.5, RI = 5.2;
    const double LA = std::atan2(-0.8, -0.6);
    int x0 = (int)std::floor(cx) - 21, x1 = (int)std::floor(cx) + 20;
    int y0 = (int)std::floor(cy) - 21, y1 = (int)std::floor(cy) + 20;

    for (int yi = y0; yi <= y1; ++yi) {
        double dy = ((double)yi + 0.5 - cy) / sc;
        for (int xi = x0; xi <= x1; ++xi) {
            double dx = ((double)xi + 0.5 - cx) / sc;
            double r = std::sqrt(dx * dx + dy * dy);
            if (r > RO + 0.5) continue;
            double at = std::atan2(dy, dx);
            double a = kpc_wrap(at - rot + KPC_PI / 2.0, KPC_TAU);
            int k = (int)std::floor(a / (KPC_PI / 5.0));
            int half = k % 2;
            double tip = (double)((int)std::floor((double)k / 2.0) + half) * ((2.0 * KPC_PI) / 5.0);
            double tA = tip - KPC_PI / 2.0 + rot;
            double iA = tA + (half ? -1.0 : 1.0) * (KPC_PI / 5.0);
            double tx = std::cos(tA) * RO, ty = std::sin(tA) * RO;
            double ix = std::cos(iA) * RI, iy = std::sin(iA) * RI;
            double ex = ix - tx, ey = iy - ty;
            double side = (dx - tx) * ey - (dy - ty) * ex;
            double cside = -tx * ey + ty * ex;
            if (side * cside < 0.0) continue;
            int32_t c;
            if (r < 1.2) {
                c = KPC_WHITE;
            } else {
                double n = tA + (half ? -1.0 : 1.0) * (KPC_PI / 2.0);
                double l = std::cos(n - LA);
                bool ridge = std::fabs(std::sin(at - tA)) * r < 0.6;
                if (ridge) {
                    double to_light = std::cos(tA - LA);
                    c = to_light > 0.3 ? KPC_WHITE : (to_light > -0.4 ? c8[6] : c8[5]);
                } else {
                    c = l > 0.6 ? c8[6] : (l > 0.15 ? c8[5] : (l > -0.35 ? c8[4] : (l > -0.75 ? c8[3] : c8[2])));
                }
            }
            kpc_layer_set(col, lw, lh, lox, loy, xi, yi, c);
        }
    }
}

static inline void kpc_grid_line(int32_t *gc, float *ga, uint8_t *gtag, int gx0, int gy0, int gw, int gh, double lx0, double ly0, double lx1, double ly1, int32_t col, float al = 1.0f) {
    int n = std::max(1, (int)std::ceil(std::max(std::fabs(lx1 - lx0), std::fabs(ly1 - ly0))));
    for (int i = 0; i <= n; ++i) {
        double f = (double)i / (double)n;
        kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, lx0 + (lx1 - lx0) * f, ly0 + (ly1 - ly0) * f, col, al, 0);
    }
}

static inline void kpc_grid_outline_const(int32_t *gc, float *ga, uint8_t *gtag, int gw, int gh, int32_t oc, float al = 1.0f) {
    int total = gw * gh;
    static std::vector<int32_t> src;
    src.assign(gc, gc + total);
    for (int y = 0; y < gh; ++y) {
        int row = y * gw;
        for (int x = 0; x < gw; ++x) {
            int i = row + x;
            if (src[i] != 0) continue;
            bool l = x > 0 && src[i - 1] != 0;
            bool r = x < gw - 1 && src[i + 1] != 0;
            bool u = y > 0 && src[i - gw] != 0;
            bool dn = y < gh - 1 && src[i + gw] != 0;
            if (!(l || r || u || dn)) continue;
            if (oc != 0) {
                gc[i] = oc;
                ga[i] = al;
                gtag[i] = 255;
            }
        }
    }
}

// =========================================================================
// Kernel: critters_frog_paint(gc, ga, gtag, pal, bl, eye, pi, pf)
// pi: [gx0, gy0, gw, gh, air_flag]
// pf: [rot, sq, leg, throat, shut]
// =========================================================================
static void fn_kpc_critters_frog_paint(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 8) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *gc = arg_pi32(args[0]);
    float *ga = G.pf32_idx(G.ptr_pf32((GDExtensionVariantPtr)args[1]), 0);
    uint8_t *gtag = arg_pba(args[2]);
    const int32_t *pal = arg_pi32_const(args[3]);
    const int32_t *bl = arg_pi32_const(args[4]);
    const int32_t *eye = arg_pi32_const(args[5]);
    const int32_t *pi = arg_pi32_const(args[6]);
    const double *pf = arg_pf64_const(args[7]);

    int gx0 = pi[0], gy0 = pi[1], gw = pi[2], gh = pi[3];
    bool air = pi[4] != 0;
    double rot = pf[0], sq = pf[1], leg = pf[2], throat = pf[3], shut = pf[4];
    double cs = std::cos(rot), sn = std::sin(rot);
    double sx = 1.0 + sq * -0.6, sy = 1.0 + sq;

    auto in_body = [](double x, double y) -> bool {
        double a1 = (x + 1.0) / 10.5, b1 = (y + 7.0) / 6.0;
        if (a1 * a1 + b1 * b1 <= 1.0) return true;
        double a2 = (x - 6.0) / 6.2, b2 = (y + 8.6) / 4.8;
        return a2 * a2 + b2 * b2 <= 1.0;
    };
    auto in_eye = [](double x, double y) -> bool {
        double dx = x - 5.5, dy = y + 13.2;
        return dx * dx + dy * dy <= 3.2 * 3.2;
    };
    static constexpr double DRY[4][3] = {
        {-5.0, -10.0, 1.6}, {0.0, -11.5, 1.3}, {-8.0, -7.0, 1.2}, {3.0, -12.5, 0.9}
    };

    for (int yy = -22; yy <= 1; ++yy) {
        double y = (double)yy + 0.5;
        double dy = y + 7.0;
        for (int xx = -15; xx <= 15; ++xx) {
            double x = (double)xx + 0.5;
            double u = (x * cs + dy * sn) / sx;
            double v = (-x * sn + dy * cs) / sy - 7.0;
            bool ie = in_eye(u, v);
            bool ib = ie ? false : in_body(u, v);
            if (!ie && !ib) continue;
            int32_t col = 0;
            if (ie) {
                double d = std::sqrt((u - 5.5) * (u - 5.5) + (v + 13.2) * (v + 13.2));
                if (shut != 0.0) col = v < -13.2 ? pal[4] : pal[3];
                else if (std::fabs(v + 13.0) < 0.7 && std::fabs(u - 6.0) < 1.8) col = pal[0];
                else if (u < 4.7 && v < -14.0) col = eye[2];
                else col = d < 2.4 ? eye[1] : eye[0];
            } else if (v > -5.0 && u > -6.0) {
                col = v > -3.0 ? bl[1] : bl[2];
            } else {
                bool spot = false;
                for (int si = 0; si < 4; ++si) {
                    double dx2 = u - DRY[si][0], dy2 = v - DRY[si][1];
                    if (std::sqrt(dx2 * dx2 + dy2 * dy2) < DRY[si][2]) { spot = true; break; }
                }
                if (spot) col = pal[2];
                else if (!in_body(u + 2.0, v + 2.4)) col = pal[2];
                else if (in_body(-4.0 + (u + 4.0) / 0.5, -13.0 + (v + 13.0) / 0.5)) col = pal[5];
                else if (in_body(-4.0 + (u + 4.0) / 0.8, -13.0 + (v + 13.0) / 0.8)) col = pal[4];
                else col = pal[3];
            }
            kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, (double)xx, (double)yy, col, 1.0f, 0);
        }
    }

    double leg_pts[4][2];
    if (leg < 0.5) {
        double ecx = -7.5, ecy = -4.5 + (1.0 - sy) * 3.0, erx = 5.0, ery = 3.6;
        for (int yy = (int)std::floor(ecy - ery); yy <= (int)std::floor(ecy + ery); ++yy) {
            double ny = ((double)yy + 0.5 - ecy) / ery;
            double ny2 = ny * ny;
            for (int xx = (int)std::floor(ecx - erx); xx <= (int)std::floor(ecx + erx); ++xx) {
                double nx = ((double)xx + 0.5 - ecx) / erx;
                if (nx * nx + ny2 > 1.0) continue;
                int32_t c = (nx * -0.6 + ny * -0.8 > 0.35) ? pal[4] : (ny > 0.4 ? pal[2] : pal[3]);
                kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, (double)xx, (double)yy, c, 1.0f, 0);
            }
        }
        leg_pts[0][0] = -4.0; leg_pts[0][1] = -1.5;
        leg_pts[1][0] = -9.0; leg_pts[1][1] = -1.0;
        leg_pts[2][0] = -3.0; leg_pts[2][1] = -0.5;
        leg_pts[3][0] = 4.0;  leg_pts[3][1] = -0.5;
    } else {
        double ex = -8.0 - 10.0 * leg, ey = 4.0 + 6.0 * leg;
        leg_pts[0][0] = -6.0; leg_pts[0][1] = -5.0;
        leg_pts[1][0] = -10.0; leg_pts[1][1] = 0.0;
        leg_pts[2][0] = ex; leg_pts[2][1] = ey;
        leg_pts[3][0] = ex - 5.0; leg_pts[3][1] = ey + 2.0;
    }

    for (int k = 1; k < 4; ++k) {
        double ax = leg_pts[k - 1][0], ay = leg_pts[k - 1][1];
        double bx = leg_pts[k][0], by = leg_pts[k][1];
        double L = std::max(1.0, std::sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay)));
        for (double s = 0.0; s <= L; s += 0.5) {
            double u = ((double)(k - 1) + s / L) / 3.0;
            double rr = kpc_lerp(2.0, 0.7, u);
            double x = ax + ((bx - ax) * s) / L;
            double y = ay + ((by - ay) * s) / L;
            if (rr < 0.75) {
                int32_t c = u > 0.66 ? pal[3] : pal[4];
                kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, x, y, c, 1.0f, 0);
            } else {
                int py0 = (int)std::floor(y - rr), py1 = (int)std::floor(y + rr);
                int px0 = (int)std::floor(x - rr), px1 = (int)std::floor(x + rr);
                for (int yy = py0; yy <= py1; ++yy) {
                    double ddy = (double)yy + 0.5 - y;
                    for (int xx = px0; xx <= px1; ++xx) {
                        double ddx = (double)xx + 0.5 - x;
                        double dd = std::sqrt(ddx * ddx + ddy * ddy) / rr;
                        if (dd > 1.0) continue;
                        int32_t c = dd > 0.55 ? pal[2] : (u > 0.66 ? pal[3] : pal[4]);
                        kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, (double)xx, (double)yy, c, 1.0f, 0);
                    }
                }
            }
        }
    }
    double fx = leg_pts[3][0], fy = leg_pts[3][1], px = leg_pts[2][0], py = leg_pts[2][1];
    double ldx = fx - px, ldy = fy - py;
    double ll = std::sqrt(ldx * ldx + ldy * ldy);
    if (ll == 0.0) ll = 1.0;
    for (int ki = -1; ki <= 1; ++ki) {
        double k = (double)ki;
        kpc_grid_line(gc, ga, gtag, gx0, gy0, gw, gh, fx, fy, fx + (ldx / ll) * 2.0 - (ldy / ll) * k * 1.6, fy + (ldy / ll) * 2.0 + (ldx / ll) * k * 1.6, pal[3]);
    }
    if (shut == 0.0) {
        double gx = 4.6, gy = -14.4;
        kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, gx * cs - (gy + 7.0) * sn, gx * sn + (gy + 7.0) * cs - 7.0, pal[6]);
    }
    for (int u = 3; u < 12; ++u) {
        double v = -7.8 + (double)(u - 3) * 0.05;
        kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, ((double)u * sx) * cs - ((v + 7.0) * sy) * sn, ((double)u * sx) * sn + ((v + 7.0) * sy) * cs - 7.0, pal[1]);
    }
    double flx1 = air ? 9.0 : 8.0, fly1 = air ? -1.0 : -0.5;
    kpc_grid_line(gc, ga, gtag, gx0, gy0, gw, gh, 7.0, -4.0, flx1, fly1, pal[3]);
    kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, flx1 + 1.0, fly1, pal[3]);
    kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, flx1 - 1.0, fly1, pal[3]);

    if (throat > 0.05) {
        double r = 0.8 + 2.8 * throat;
        double tcx = 7.0, tcy = -5.2 + r * 0.25, trx = r * 1.1, try_ = r;
        int32_t tmid = color_mix((uint32_t)bl[2], (uint32_t)pal[5], 0.4);
        for (int yy = (int)std::floor(tcy - try_); yy <= (int)std::floor(tcy + try_); ++yy) {
            double ny = ((double)yy + 0.5 - tcy) / try_;
            double ny2 = ny * ny;
            for (int xx = (int)std::floor(tcx - trx); xx <= (int)std::floor(tcx + trx); ++xx) {
                double nx = ((double)xx + 0.5 - tcx) / trx;
                if (nx * nx + ny2 > 1.0) continue;
                int32_t c = (nx * -0.6 + ny * -0.8 > 0.55) ? bl[2] : (ny > 0.5 ? bl[1] : tmid);
                kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, (double)xx, (double)yy, c, 0.9f, 0);
            }
        }
        kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, tcx - r * 0.4, tcy - r * 0.45, pal[6]);
    }
    kpc_grid_outline_const(gc, ga, gtag, gw, gh, pal[0], 1.0f);
}

// =========================================================================
// Kernel: critters_bat_paint(gc, ga, gtag, pal, eye, pi, pf)
// pi: [gx0, gy0, gw, gh, recolor_flag]
// pf: [arm, al, f0, f1, f2, fl0, fl1, fl2]
// =========================================================================
static void fn_kpc_critters_bat_paint(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *gc = arg_pi32(args[0]);
    float *ga = G.pf32_idx(G.ptr_pf32((GDExtensionVariantPtr)args[1]), 0);
    uint8_t *gtag = arg_pba(args[2]);
    const int32_t *pal = arg_pi32_const(args[3]);
    const int32_t *eye = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);

    int gx0 = pi[0], gy0 = pi[1], gw = pi[2], gh = pi[3];
    bool recolor = pi[4] != 0;
    double arm = pf[0], al_len = pf[1];
    double f_ang[3] = {pf[2], pf[3], pf[4]};
    double f_len[3] = {pf[5], pf[6], pf[7]};

    auto fill_poly = [&](const double (*pts)[2], int n, auto &&col_fn) {
        double bx0 = 1e30, by0 = 1e30, bx1 = -1e30, by1 = -1e30;
        for (int i = 0; i < n; ++i) {
            if (pts[i][0] < bx0) bx0 = pts[i][0];
            if (pts[i][0] > bx1) bx1 = pts[i][0];
            if (pts[i][1] < by0) by0 = pts[i][1];
            if (pts[i][1] > by1) by1 = pts[i][1];
        }
        int py0 = (int)std::floor(by0), py1 = (int)std::floor(by1);
        int px0 = (int)std::floor(bx0), px1 = (int)std::floor(bx1);
        for (int yy = py0; yy <= py1; ++yy) {
            double y = (double)yy + 0.5;
            for (int xx = px0; xx <= px1; ++xx) {
                double x = (double)xx + 0.5;
                bool inside = false;
                int j = n - 1;
                for (int i = 0; i < n; ++i) {
                    double xi = pts[i][0], yi = pts[i][1];
                    double xj = pts[j][0], yj = pts[j][1];
                    if ((yi > y) != (yj > y) && x < ((xj - xi) * (y - yi)) / (yj - yi) + xi) {
                        inside = !inside;
                    }
                    j = i;
                }
                if (inside) {
                    kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, (double)xx, (double)yy, col_fn(x, y), 1.0f, 0);
                }
            }
        }
    };

    double ar = (arm * KPC_PI) / 180.0;
    for (int si = 0; si < 2; ++si) {
        double s = si == 0 ? -1.0 : 1.0;
        double shx = s * 2.5, shy = -2.0;
        double wrx = shx + s * std::cos(ar) * al_len, wry = shy + std::sin(ar) * al_len;
        double tips[3][2];
        for (int i = 0; i < 3; ++i) {
            double rr = (f_ang[i] * KPC_PI) / 180.0;
            tips[i][0] = wrx + s * std::cos(rr) * f_len[i];
            tips[i][1] = wry + std::sin(rr) * f_len[i];
        }
        double hipx = s * 2.0, hipy = 3.5;
        auto px_fn = [&](double ax, double bx, double k) { return kpc_lerp((ax + bx) * 0.5, wrx, k); };
        auto py_fn = [&](double ay, double by, double k) { return kpc_lerp((ay + by) * 0.5, wry, k); };
        double wpoly[9][2] = {
            {shx, shy}, {wrx, wry}, {tips[0][0], tips[0][1]},
            {px_fn(tips[0][0], tips[1][0], 0.22), py_fn(tips[0][1], tips[1][1], 0.22)},
            {tips[1][0], tips[1][1]},
            {px_fn(tips[1][0], tips[2][0], 0.22), py_fn(tips[1][1], tips[2][1], 0.22)},
            {tips[2][0], tips[2][1]},
            {px_fn(tips[2][0], hipx, 0.38), py_fn(tips[2][1], hipy, 0.38)},
            {hipx, hipy}
        };
        double ldx = tips[0][0] - wrx, ldy = tips[0][1] - wry;
        double lL = std::sqrt(ldx * ldx + ldy * ldy);
        if (lL == 0.0) lL = 1.0;
        bool check_lead = arm < 20.0;
        fill_poly(wpoly, 9, [&](double x, double y) -> int32_t {
            double near = std::sqrt((x - shx) * (x - shx) + (y - shy) * (y - shy));
            if (check_lead && std::fabs(((x - wrx) * ldy - (y - wry) * ldx) / lL) < 1.2) return pal[3];
            return near < 4.5 ? pal[1] : pal[2];
        });
        kpc_grid_line(gc, ga, gtag, gx0, gy0, gw, gh, shx, shy, wrx, wry, pal[4]);
        for (int i = 0; i < 3; ++i) {
            double lx0 = wrx, ly0 = wry, lx1 = tips[i][0], ly1 = tips[i][1];
            int n = std::max(1, (int)std::ceil(std::max(std::fabs(lx1 - lx0), std::fabs(ly1 - ly0))));
            for (int j = 0; j <= n; ++j) {
                double u = (double)j / (double)n;
                kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, lx0 + (lx1 - lx0) * u, ly0 + (ly1 - ly0) * u, u < 0.6 ? pal[4] : pal[3]);
            }
        }
        kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, wrx, wry - 1.0, pal[5]);
    }

    for (int yy = (int)std::floor(0.5 - 4.8); yy <= (int)std::floor(0.5 + 4.8); ++yy) {
        double ny = ((double)yy + 0.5 - 0.5) / 4.8;
        double ny2 = ny * ny;
        for (int xx = (int)std::floor(-3.8); xx <= (int)std::floor(3.8); ++xx) {
            double nx = ((double)xx + 0.5) / 3.8;
            if (nx * nx + ny2 > 1.0) continue;
            int32_t c;
            if (nx * -0.6 + ny * -0.8 > 0.45) c = pal[4];
            else if (nx * 0.6 + ny * 0.8 > 0.55) c = pal[2];
            else if (ny > 0.1 && std::fabs(nx) < 0.5) c = pal[4];
            else c = pal[3];
            kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, (double)xx, (double)yy, c);
        }
    }
    for (int si = 0; si < 2; ++si) {
        double s = si == 0 ? -1.0 : 1.0;
        double ear[3][2] = {{s * 0.6, -3.5}, {s * 3.6, -9.5}, {s * 3.8, -3.0}};
        int32_t ec = s < 0.0 ? pal[4] : pal[3];
        fill_poly(ear, 3, [&](double, double) -> int32_t { return ec; });
        kpc_grid_line(gc, ga, gtag, gx0, gy0, gw, gh, s * 2.6, -4.0, s * 3.2, -7.5, pal[5]);
    }
    kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, -2.0, -1.0, eye[1]);
    kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, 1.0, -1.0, eye[1]);
    kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, -1.0, 0.0, pal[1]);
    kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, 0.0, 0.0, pal[1]);
    kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, -1.0, 1.0, pal[6]);
    kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, 0.0, 1.0, pal[6]);
    kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, -2.0, 5.0, pal[3]);
    kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, 1.0, 5.0, pal[3]);
    kpc_grid_outline_const(gc, ga, gtag, gw, gh, pal[0], 1.0f);

    if (recolor) {
        int total = gw * gh;
        uint32_t p4 = (uint32_t)pal[4];
        for (int i = 0; i < total; ++i) {
            if (gc[i] != 0) gc[i] = color_mix((uint32_t)gc[i], p4, 0.35);
            ga[i] = 0.35f;
        }
    }
}

// =========================================================================
// Kernel: critters_eyeball_paint(gc, ga, gtag, ngc, nga, ngtag, pal, fl, ir, veins_xy, pi, pf)
// pi: [gx0, gy0, gw, gh, nx0, ny0, nw, nh, vein_col]
// pf: [lx, ly, L, t, hover]
// =========================================================================
static void fn_kpc_critters_eyeball_paint(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 12) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *gc = arg_pi32(args[0]);
    float *ga = G.pf32_idx(G.ptr_pf32((GDExtensionVariantPtr)args[1]), 0);
    uint8_t *gtag = arg_pba(args[2]);
    int32_t *ngc = arg_pi32(args[3]);
    float *nga = G.pf32_idx(G.ptr_pf32((GDExtensionVariantPtr)args[4]), 0);
    uint8_t *ngtag = arg_pba(args[5]);
    const int32_t *pal = arg_pi32_const(args[6]);
    const int32_t *fl = arg_pi32_const(args[7]);
    const int32_t *ir_c = arg_pi32_const(args[8]);
    const double *veins_xy = arg_pf64_const(args[9]);
    const int32_t *pi = arg_pi32_const(args[10]);
    const double *pf = arg_pf64_const(args[11]);

    int gx0 = pi[0], gy0 = pi[1], gw = pi[2], gh = pi[3];
    int nx0 = pi[4], ny0 = pi[5], nw = pi[6], nh = pi[7];
    int32_t VEIN = pi[8];
    double lx = pf[0], ly = pf[1], L = pf[2], t = pf[3], hover = pf[4];
    const double D = 3.2, R = 13.0;

    // Nerve
    for (double s = 0.0; s <= 20.0; s += 0.5) {
        double a = ((t - s * 0.035) / D) * KPC_TAU;
        double Bx = 1.5 * std::sin(a);
        double By = -hover - 3.0 * std::sin(2.0 * a + 0.4);
        double sw = 2.6 * std::pow(s / 20.0, 1.3) * std::sin((t / D) * KPC_TAU * 2.0 - s * 0.16);
        double r = kpc_lerp(2.0, 0.6, s / 20.0);
        double cx = Bx + 1.0 + sw;
        double cy = By + R - 2.0 + s;
        double inv_r = 1.0 / std::max(0.6, r);
        int yy0 = (int)std::floor(cy - 1.0), yy1 = (int)std::floor(cy + 1.0);
        int xx0 = (int)std::floor(cx - r - 1.0), xx1 = (int)std::floor(cx + r + 1.0);
        for (int yy = yy0; yy <= yy1; ++yy) {
            if (std::fabs((double)yy + 0.5 - cy) > 0.5) continue;
            for (int xx = xx0; xx <= xx1; ++xx) {
                double v = ((double)xx + 0.5 - cx) * inv_r;
                if (std::fabs(v) > 1.0) continue;
                int32_t c = v < -0.35 ? fl[4] : (v < 0.4 ? fl[3] : fl[2]);
                kpc_grid_set(ngc, nga, ngtag, nx0, ny0, nw, nh, (double)xx, (double)yy, c);
            }
        }
    }
    kpc_grid_outline_const(ngc, nga, ngtag, nw, nh, fl[0], 1.0f);

    // Sclera
    for (int yy = -13; yy <= 13; ++yy) {
        double y = (double)yy + 0.5;
        for (int xx = -13; xx <= 13; ++xx) {
            double x = (double)xx + 0.5;
            if (std::sqrt(x * x + y * y) > R) continue;
            int32_t col;
            if (!(std::sqrt((x + 2.0) * (x + 2.0) + (y + 2.2) * (y + 2.2)) <= R)) {
                col = pal[2];
            } else {
                double d5x = -4.0 + (x + 4.0) / 0.5, d5y = -4.5 + (y + 4.5) / 0.5;
                if (std::sqrt(d5x * d5x + d5y * d5y) <= R) col = pal[5];
                else {
                    double d8x = -4.0 + (x + 4.0) / 0.8, d8y = -4.5 + (y + 4.5) / 0.8;
                    col = std::sqrt(d8x * d8x + d8y * d8y) <= R ? pal[4] : pal[3];
                }
            }
            kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, (double)xx, (double)yy, col);
        }
    }

    // Veins (7 chains of 5 points)
    int32_t vein_fade = color_mix((uint32_t)VEIN, (uint32_t)pal[3], 0.45);
    for (int vi = 0; vi < 7; ++vi) {
        double sh[5][2];
        for (int k = 0; k < 5; ++k) {
            double vx = veins_xy[(vi * 5 + k) * 2];
            double vy = veins_xy[(vi * 5 + k) * 2 + 1];
            double q = std::sqrt(vx * vx + vy * vy);
            sh[k][0] = vx + lx * 0.35 * (1.0 - q / R);
            sh[k][1] = vy + ly * 0.35 * (1.0 - q / R);
        }
        for (int k = 1; k < 5; ++k) {
            kpc_grid_line(gc, ga, gtag, gx0, gy0, gw, gh, sh[k - 1][0], sh[k - 1][1], sh[k][0], sh[k][1], k < 2 ? VEIN : vein_fade);
        }
    }

    // Iris
    double fx = 1.0 - 0.32 * std::pow(std::fabs(lx) / R, 1.4) * 3.0;
    double fy = 1.0 - 0.32 * std::pow(std::fabs(ly) / R, 1.4) * 3.0;
    const double ir = 6.4;
    double pr = 2.0 + 0.4 * std::sin((t / D) * KPC_TAU * 2.0);
    int iy0 = (int)std::floor(ly - ir - 1.0), iy1 = (int)std::floor(ly + ir + 1.0);
    int ix0 = (int)std::floor(lx - ir - 1.0), ix1 = (int)std::floor(lx + ir + 1.0);
    for (int yy = iy0; yy <= iy1; ++yy) {
        double y = (double)yy + 0.5;
        double dy = (y - ly) / (ir * fy);
        for (int xx = ix0; xx <= ix1; ++xx) {
            double x = (double)xx + 0.5;
            double dx = (x - lx) / (ir * fx);
            double d = std::sqrt(dx * dx + dy * dy);
            if (d > 1.0 || std::sqrt(x * x + y * y) > R - 0.5) continue;
            double pdx = (x - lx) / fx, pdy = (y - ly) / fy;
            double pd = std::sqrt(pdx * pdx + pdy * pdy);
            int32_t col;
            if (pd < pr) col = pal[0];
            else if (d > 0.86) col = ir_c[0];
            else {
                double ang = std::atan2(dy, dx);
                bool streak = std::sin(ang * 9.0 + d * 4.0) > 0.5;
                if (d < 0.5) col = streak ? ir_c[4] : ir_c[3];
                else if (d < 0.7) col = streak ? ir_c[3] : ir_c[2];
                else col = streak ? ir_c[2] : ir_c[1];
            }
            kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, (double)xx, (double)yy, col);
        }
    }

    if (L < 0.5) {
        kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, -4.0, -5.0, pal[5]);
        kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, -3.0, -5.0, pal[5]);
        kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, -4.0, -4.0, pal[5]);
        kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, 1.0, -2.0, pal[5]);
    }

    // Eyelids
    double up = kpc_lerp(-R + 3.0, R * 0.42, L);
    double dn = kpc_lerp(R - 2.2, R * 0.42, L);
    for (int yy = -14; yy <= 14; ++yy) {
        double y = (double)yy + 0.5;
        for (int xx = -14; xx <= 14; ++xx) {
            double x = (double)xx + 0.5;
            if (std::sqrt(x * x + y * y) > R + 0.6) continue;
            double xr2 = (x / R) * (x / R);
            double ue = up + 1.8 * xr2;
            double de = dn - 1.4 * xr2;
            if (!(y < ue) && !(y > de)) continue;
            int32_t tone;
            if (!(std::sqrt((x + 2.0) * (x + 2.0) + (y + 2.2) * (y + 2.2)) <= R + 0.6)) {
                tone = fl[1];
            } else {
                double f5x = -4.0 + (x + 4.0) / 0.55, f5y = -5.0 + (y + 5.0) / 0.55;
                if (std::sqrt(f5x * f5x + f5y * f5y) <= R + 0.6) tone = fl[4];
                else {
                    double f8x = -4.0 + (x + 4.0) / 0.85, f8y = -5.0 + (y + 5.0) / 0.85;
                    tone = std::sqrt(f8x * f8x + f8y * f8y) <= R + 0.6 ? fl[3] : fl[2];
                }
            }
            int32_t col;
            if (y < ue) col = y > ue - 1.2 ? fl[0] : tone;
            else col = y < de + 1.1 ? fl[0] : (tone == fl[4] ? fl[3] : tone);
            kpc_grid_set(gc, ga, gtag, gx0, gy0, gw, gh, (double)xx, (double)yy, col);
        }
    }
    kpc_grid_outline_const(gc, ga, gtag, gw, gh, pal[0], 1.0f);
}

// =========================================================================
// Kernel: critters_jellyfish_strands(Cbuf, Lbuf, lx0, lx1, agc, aga, agtag, pal, Gcol, specs, pi, pf) -> ly_packed
// specs: per strand [q, length, ph, back_f, idx_f] (5 doubles each)
// pi: [pw, ph, pox, poy, agx0, agy0, agw, agh, mode, nstrands]
//     mode: 0=back tentacles, 1=front tentacles, 2=back arms, 3=front arms
// pf: [ptx, pty, pfx, fd, lk, t]
// =========================================================================
static void fn_kpc_critters_jellyfish_strands(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 12) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    int32_t *agc = arg_pi32(args[4]);
    float *aga = G.pf32_idx(G.ptr_pf32((GDExtensionVariantPtr)args[5]), 0);
    uint8_t *agtag = arg_pba(args[6]);
    const int32_t *pal = arg_pi32_const(args[7]);
    const int32_t *Gcol = arg_pi32_const(args[8]);
    const double *specs = arg_pf64_const(args[9]);
    const int32_t *pi = arg_pi32_const(args[10]);
    const double *pf = arg_pf64_const(args[11]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int agx0 = pi[4], agy0 = pi[5], agw = pi[6], agh = pi[7];
    int mode = pi[8], nstrands = pi[9];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4], t = pf[5];

    const double D = 3.2, BEAT = D / 2.0, W0 = 32.0, H0 = 18.0;
    auto js_wrap = [](double x, double m) -> double {
        return std::fmod(std::fmod(x, m) + m, m);
    };
    auto out_cubic = [](double u) -> double {
        double oc = 1.0 - u;
        return 1.0 - oc * oc * oc;
    };
    auto inout_sine = [](double u) -> double {
        return -(std::cos(KPC_PI * u) - 1.0) * 0.5;
    };
    struct BellSt { double x, y, c, W, H; };
    auto bell_at = [&](double t0) -> BellSt {
        double tw = js_wrap(t0, D);
        double u = std::fmod(tw, BEAT) / BEAT;
        double c;
        if (u < 0.16) c = out_cubic(u / 0.16);
        else if (u < 0.22) c = 1.0;
        else if (u < 0.72) c = kpc_lerp(1.0, -0.14, inout_sine((u - 0.22) / 0.5));
        else c = kpc_lerp(-0.14, 0.0, inout_sine((u - 0.72) / 0.28));
        double ly = (u < 0.42) ? (-6.0 * out_cubic(kpc_clamp01((u - 0.04) / 0.38)))
                               : (-6.0 + 6.0 * inout_sine((u - 0.42) / 0.58));
        return {2.0 * std::sin((tw / D) * KPC_TAU), ly, c, W0 * (1.0 - 0.3 * c), H0 * (1.0 + 0.24 * c)};
    };
    auto half_w_05 = [](const BellSt &B) -> double {
        if (0.5 > B.H) return -1.0;
        double hh = 0.5 / B.H;
        double hw = (B.W / 2.0) * std::sqrt(std::max(0.0, 1.0 - hh * hh));
        if (0.5 < B.H * 0.3) hw -= B.c * 2.4 * (1.0 - 0.5 / (B.H * 0.3));
        return hw;
    };

    bool is_arm = (mode == 2 || mode == 3);
    bool want_back = (mode == 0 || mode == 2);
    double step = is_arm ? 1.0 : 1.5;
    double lag = is_arm ? 0.03 : 0.022;
    double sway = is_arm ? 0.06 : 0.065;
    double pull = is_arm ? 0.4 : 1.0;
    double oy1 = is_arm ? -1.0 : 0.5;
    BellSt B1 = bell_at(t);
    int ly_min = ph, ly_max = -1;

    static std::vector<double> pxs, pys;
    for (int si = 0; si < nstrands; ++si) {
        double qv = specs[si * 5];
        double length = specs[si * 5 + 1];
        double phase = specs[si * 5 + 2];
        bool back = specs[si * 5 + 3] != 0.0;
        int idx_i = (int)specs[si * 5 + 4];
        if (back != want_back) continue;

        double ox1 = is_arm ? (qv * B1.W * 0.5) : (qv * half_w_05(B1));
        pxs.clear();
        pys.clear();
        for (double s = 0.0; s <= length; s += step) {
            BellSt B = bell_at(t - s * lag);
            double relax = 1.0 - kpc_clamp01(B.c);
            double ox_b = is_arm ? (qv * B.W * 0.5) : (qv * half_w_05(B));
            double ox = kpc_lerp(ox1, ox_b, 0.4);
            double w = (0.3 + s * sway) * (0.55 + 0.65 * relax) * std::sin((t / D) * KPC_TAU * 2.0 - s * 0.11 + phase);
            pxs.push_back(B.x + ox + w + ox * s * (0.009 * relax - 0.005 * pull * B.c));
            pys.push_back(B.y + oy1 + s * (0.88 + 0.05 * B.c));
        }
        int n = (int)pxs.size();
        if (n < 2) continue;

        if (!is_arm) {
            for (int k = 1; k < n; ++k) {
                double u = (double)k / (double)(n - 1);
                int32_t col;
                if (back) col = u < 0.3 ? pal[3] : (u < 0.7 ? pal[2] : pal[1]);
                else col = u < 0.2 ? pal[5] : (u < 0.45 ? pal[4] : (u < 0.78 ? pal[3] : pal[2]));
                sp_line_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, pxs[k - 1], pys[k - 1], pxs[k], pys[k], col, 1.0);
            }
            if (!back) {
                for (int k2 = 3; k2 < n; k2 += 4) {
                    double tw = std::sin((t / D) * KPC_TAU * 2.0 - (double)k2 * 0.5 + (double)idx_i * 1.7);
                    if (tw >= 0.3) {
                        put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, pxs[k2], pys[k2], tw > 0.8 ? Gcol[3] : Gcol[2], 1.0);
                        sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, pxs[k2], pys[k2], 3.5, Gcol[2], 0.35 * tw, ly_min, ly_max);
                    }
                }
            }
        } else {
            float al = back ? 0.6f : 0.88f;
            int32_t c_neg = back ? pal[4] : pal[6];
            int32_t c_pos = back ? pal[2] : pal[4];
            int32_t c_mid = back ? pal[3] : pal[5];
            int last_row = -1000000000;
            for (int k = 1; k < n; ++k) {
                double x0 = pxs[k - 1], y0 = pys[k - 1], x1 = pxs[k], y1 = pys[k];
                int m = std::max(1, (int)std::ceil(std::fabs(y1 - y0) * 2.0));
                for (int j = 0; j < m; ++j) {
                    double q = (double)j / (double)m;
                    double x = kpc_lerp(x0, x1, q);
                    double y = kpc_lerp(y0, y1, q);
                    double u = ((double)(k - 1) + q) / (double)(n - 1);
                    double wd = kpc_lerp(2.2, 0.6, u);
                    int iend = (int)std::ceil(wd);
                    for (int ii = -iend; ii <= iend; ++ii) {
                        if (std::fabs((double)ii) <= wd + 0.2) {
                            int32_t col = ii < 0 ? c_neg : (ii > 0 ? c_pos : c_mid);
                            kpc_grid_set(agc, aga, agtag, agx0, agy0, agw, agh, x + (double)ii, y, col, al, 0);
                        }
                    }
                    int row = (int)std::floor(y);
                    if (row != last_row && (row % 3) == 0 && u < 0.85) {
                        double side = (std::fmod((double)row / 3.0, 2.0) != 0.0) ? (-wd - 1.2) : (wd + 1.2);
                        kpc_grid_set(agc, aga, agtag, agx0, agy0, agw, agh, x + side, y, c_neg, al, 0);
                    }
                    last_row = row;
                }
            }
        }
    }
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel: critters_fire_puff(Cbuf, Lbuf, lx0, lx1, heat, pi, pf) -> ly_packed
// pi: [pw, ph, pox, poy, nheat]
// pf: [ptx, pty, pfx, fd, lk, x, y, k, size, seed]
// =========================================================================
static void fn_kpc_critters_fire_puff(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *heat = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], n = pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double x = pf[5], y = pf[6], k = pf[7], size = pf[8], seed = pf[9];

    double age = 1.0 - k;
    double sf = std::fmod(seed, 1.0);
    if (sf < 0.0) sf += 1.0;
    double hot = std::min(0.999, std::pow(age, 0.62) + sf * 0.1);
    int idx = std::min(n - 2, (int)std::floor(hot * (double)(n - 1)));
    double r = size * (0.55 + 0.45 * std::min(1.0, age * 7.0)) * (1.0 - age * 0.55);
    int32_t c = heat[idx];
    int ly_min = ph, ly_max = -1;

    if (idx >= n - 2) {
        sp_disc_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, r, c, std::min(1.0, k * 3.0) * 0.85);
        ret_int(r_ret, -1);
        return;
    }
    sp_circle_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, r, heat[std::min(n - 1, idx + 2)], 1.0);
    sp_circle_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x - r * 0.16, y - r * 0.22, r * 0.78, c, 1.0);
    if (r > 1.6) {
        sp_circle_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y - r * 0.9, r * 0.42, c, 1.0);
    }
    if (idx <= 3 && r > 1.8) {
        sp_circle_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x - r * 0.28, y - r * 0.34, r * 0.36, heat[std::max(0, idx - 1)], 1.0);
    }
    if (idx < 6) {
        sp_glow_unrot(Lbuf, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, r * 2.4 + 2.0, c, 0.18 * k, ly_min, ly_max);
    }
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

static void register_kernels_pickups_critters(const StringNameBuf &cls) {
    { const VT a[] = {T_PI32, T_PI32, T_I, T_I, T_I, T_B};
      reg_method(cls, "pickups_layer_outline", fn_kpc_pickups_layer_outline, 6, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "pickups_layer_draw", fn_kpc_pickups_layer_draw, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64, T_PF64, T_PI32, T_PI32, T_PF64, T_PF64};
      reg_method(cls, "pickups_draw_gem", fn_kpc_pickups_draw_gem, 8, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "pickups_coin", fn_kpc_pickups_coin, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "pickups_gemlet", fn_kpc_pickups_gemlet, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64, T_PF64};
      reg_method(cls, "pickups_coin3d", fn_kpc_pickups_coin3d, 5, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "pickups_crystal_splinter", fn_kpc_pickups_crystal_splinter, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "pickups_loot_beam_column", fn_kpc_pickups_loot_beam_column, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "pickups_chest_paint", fn_kpc_pickups_chest_paint, 6, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "pickups_power_star_body", fn_kpc_pickups_power_star_body, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF32, T_PBA, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "critters_ghost_sheet", fn_kpc_critters_ghost_sheet, 6, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF32, T_PBA, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "critters_butterfly_wings", fn_kpc_critters_butterfly_wings, 7, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF32, T_PBA, T_PBA, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "critters_jellyfish_bell", fn_kpc_critters_jellyfish_bell, 7, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF32, T_PBA, T_PI32, T_PF64, T_PI32};
      reg_method(cls, "critters_jellyfish_arm", fn_kpc_critters_jellyfish_arm, 6, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF32, T_PBA, T_PI32, T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "critters_jellyfish_strands", fn_kpc_critters_jellyfish_strands, 12, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PF32, T_PBA, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "critters_flying_skull", fn_kpc_critters_flying_skull, 7, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF32, T_PBA, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "critters_slime_body", fn_kpc_critters_slime_body, 6, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF32, T_PBA, T_PI32, T_F};
      reg_method(cls, "critters_slime_outline", fn_kpc_critters_slime_outline, 5, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF32, T_PBA, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "critters_fish", fn_kpc_critters_fish, 7, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF32, T_PBA, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "critters_frog_paint", fn_kpc_critters_frog_paint, 8, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF32, T_PBA, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "critters_bat_paint", fn_kpc_critters_bat_paint, 7, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF32, T_PBA, T_PI32, T_PF32, T_PBA, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "critters_eyeball_paint", fn_kpc_critters_eyeball_paint, 12, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64};
      reg_method(cls, "critters_shadow", fn_kpc_critters_shadow, 3, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "critters_bubble", fn_kpc_critters_bubble, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "critters_fire_puff", fn_kpc_critters_fire_puff, 7, a, true, T_I); }
}
