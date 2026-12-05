// Native C++17 kernels for Slice 1 (core/sim onLand + explosions + transitions + impacts + ui)
// Included inside anonymous namespace in pixelfx_native.cpp

static inline const float *kce_arg_pf32_const(GDExtensionConstVariantPtr v) {
    void *p = G.ptr_pf32((GDExtensionVariantPtr)v);
    return G.pf32_cidx(p, 0);
}

static inline const uint8_t *kce_arg_pba_const(GDExtensionConstVariantPtr v) {
    void *p = G.ptr_pba((GDExtensionVariantPtr)v);
    return G.pba_cidx(p, 0);
}

static inline double kce_clamp01(double x) {
    return x < 0.0 ? 0.0 : (x > 1.0 ? 1.0 : x);
}

static inline double kce_smooth(double e0, double e1, double x) {
    double t = kce_clamp01((x - e0) / (e1 - e0));
    return t * t * (3.0 - 2.0 * t);
}

static inline double kce_out_back(double t) {
    if (t <= 0.0) return 0.0;
    if (t >= 1.0) return 1.0;
    constexpr double s = 1.70158;
    double u = t - 1.0;
    return 1.0 + (s + 1.0) * u * u * u + s * u * u;
}

static inline double kce_fract(double x) {
    return x - std::floor(x);
}

static inline void kce_light_px(int32_t *L, int32_t *lx0, int32_t *lx1, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double lk, double x, double y, int32_t col, double k, int &ly_min, int &ly_max) {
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

static inline void kce_light_screen(int32_t *L, int32_t *lx0, int32_t *lx1, int pw, int ph, int pox, int poy, double lk, int sx, int sy, int32_t col, double k, int &ly_min, int &ly_max) {
    double kk = k * lk;
    if (!(kk > 0.004)) return;
    int rx = sx - pox;
    int ry = sy - poy;
    if (rx < 0 || ry < 0 || rx >= pw || ry >= ph) return;
    uint32_t cu = (uint32_t)col;
    add_light_px(L, ry * pw + rx, (double)(cu & 255u), (double)((cu >> 8) & 255u), (double)((cu >> 16) & 255u), kk, kk <= 1.0);
    if (rx < lx0[ry]) lx0[ry] = rx;
    if (rx > lx1[ry]) lx1[ry] = rx;
    if (ry < ly_min) ly_min = ry;
    if (ry > ly_max) ly_max = ry;
}

static inline void kce_put_screen(int32_t *C, int pw, int ph, int pox, int poy, double fd, int sx, int sy, int32_t col, double a) {
    if (col == 0 || !(a > 0.0)) return;
    double al = a * fd;
    if (al < 1.0 && al <= BAYER[((sy & 3) << 2) | (sx & 3)]) return;
    int rx = sx - pox, ry = sy - poy;
    if (rx >= 0 && ry >= 0 && rx < pw && ry < ph) C[ry * pw + rx] = col;
}

static inline void kce_blend_screen(int32_t *C, int pw, int ph, int pox, int poy, double fd, int sx, int sy, int32_t col, double a) {
    double al = a * fd;
    if (col == 0 || !(al > 0.004)) return;
    int rx = sx - pox, ry = sy - poy;
    if (rx < 0 || ry < 0 || rx >= pw || ry >= ph) return;
    uint32_t cu = (uint32_t)col;
    int32_t empty_px = (int32_t)((((uint32_t)(int)(al * 255.0) & 255u) << 24) | (cu & 0xFFFFFFu));
    blend_px_inline(C, ry * pw + rx, cu, (double)((cu >> 16) & 255u), (double)((cu >> 8) & 255u), (double)(cu & 255u), al, 1.0 - al, empty_px);
}

static inline void kce_rect_unrot(int32_t *C, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double fd, int X0, int Y0, int X1, int Y1, int32_t col, double a) {
    if (col == 0 || X0 >= X1 || Y0 >= Y1) return;
    double al = a * fd;
    int fx = (int)pfx;
    int b = pfx > 0.0 ? (int)std::floor(ptx + 0.5) : (int)std::floor(ptx - 0.5);
    bool opaque = !(al < 1.0);
    for (int yy = Y0; yy < Y1; ++yy) {
        int sy = (int)std::floor(pty + (double)yy + 0.5);
        int ry = sy - poy;
        if (ry < 0 || ry >= ph) continue;
        int row = ry * pw;
        if (opaque) {
            for (int xx = X0; xx < X1; ++xx) {
                int rx = b + fx * xx - pox;
                if (rx >= 0 && rx < pw) C[row + rx] = col;
            }
        } else {
            int by = (sy & 3) << 2;
            for (int xx = X0; xx < X1; ++xx) {
                int sx = b + fx * xx;
                int rx = sx - pox;
                if (rx >= 0 && rx < pw && al > BAYER[by | (sx & 3)]) C[row + rx] = col;
            }
        }
    }
}

static inline int64_t kce_pack_span(int ly_min, int ly_max) {
    if (ly_min <= ly_max) return (int64_t)(ly_min | (ly_max << 16));
    return -1;
}

// =========================================================================
// Kernel 1: sim_particles_update_land
// state_i32 (5): [n_cur, cap, rng_s_u32, start_idx, any_dead]
// pf64 (5): [t, dt, g_val, out_land_x, out_land_y]
// Returns 1 if BRAND landed (caller invokes on_land and resumes), 0 when finished & compacted.
// =========================================================================
static void kce_sim_particles_update_land(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 14) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *state = arg_pi32(args[12]);
    int n_cur = state[0];
    int cap = state[1];
    uint32_t rs = (uint32_t)state[2];
    int start_idx = state[3];
    bool any_dead = state[4] != 0;
    if (n_cur <= 0 && !any_dead) {
        ret_int(r_ret, 0);
        return;
    }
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
    double *pf = arg_pf64(args[13]);
    double t = pf[0], dt = pf[1], g_val = pf[2];
    constexpr double GRAVITY = 950.0;

    for (int i = start_idx; i >= 0; --i) {
        double dly = delaya[i];
        if (dly > 0.0) {
            delaya[i] = dly - dt;
            continue;
        }
        double lf = lifea[i] - dt;
        lifea[i] = lf;
        int32_t k = ka[i];
        if (lf <= 0.0) {
            if (k == 9 && (flaga[i] & 1) != 0 && n_cur < cap) {
                bool big_dead = (flaga[i] & 2) != 0;
                double slife = big_dead ? sp_rng_range(rs, 1.3, 2.3) : sp_rng_range(rs, 0.8, 1.4);
                double sseed = sp_rng_next(rs) * 100.0;
                ka[n_cur] = 8;
                xa[n_cur] = xa[i];
                ya[n_cur] = ya[i];
                vxa[n_cur] = vxa[i] * 0.6;
                vya[n_cur] = vya[i] * 0.6 - 6.0;
                lifea[n_cur] = slife;
                maxa[n_cur] = slife;
                cola[n_cur] = 0;
                sza[n_cur] = sza[i] * (big_dead ? 0.85 : 0.7);
                sda[n_cur] = sseed;
                delaya[n_cur] = 0.0;
                flaga[n_cur] = big_dead ? 2 : 0;
                ++n_cur;
            }
            ka[i] = -1;
            any_dead = true;
            continue;
        }
        double x = xa[i], y = ya[i], vx = vxa[i], vy = vya[i], sd = sda[i];
        switch (k) {
            case 9: // FIRE
                vy -= 95.0 * dt;
                vx += std::sin(t * 17.0 + sd) * 30.0 * dt;
                vx -= vx * 5.0 * dt;
                vy -= vy * 3.2 * dt;
                x += vx * dt;
                y += vy * dt;
                break;
            case 11: { // GRIT
                vy += GRAVITY * dt;
                vx -= vx * 0.8 * dt;
                double next_y = y + vy * dt;
                x += vx * dt;
                if (vy > 0.0 && y <= g_val && next_y >= g_val) {
                    y = g_val - 0.25;
                    if (vy > 130.0 && sp_rng_next(rs) < 0.4) {
                        vy = -vy * 0.25;
                        vx = vx * 0.5 + sp_rng_range(rs, -10.0, 10.0);
                    } else {
                        vx = 0.0;
                        vy = 0.0;
                        lifea[i] = std::min(lf, 0.5);
                    }
                } else {
                    y = next_y;
                }
                break;
            }
            case 10: { // BRAND
                vy += GRAVITY * 0.8 * dt;
                vx -= vx * 0.9 * dt;
                if (sp_rng_next(rs) < 0.9 * std::min(1.0, dt * 60.0) && n_cur < cap) {
                    double dvx = sp_rng_range(rs, -7.0, 7.0);
                    double flife = sp_rng_range(rs, 0.16, 0.32);
                    double fsz = sp_rng_range(rs, 0.9, 1.7) * (0.5 + (lf / maxa[i]) * 0.6);
                    int32_t fflag = (sp_rng_next(rs) < 0.4) ? 1 : 0;
                    double fseed = sp_rng_next(rs) * 100.0;
                    ka[n_cur] = 9;
                    xa[n_cur] = x;
                    ya[n_cur] = y;
                    vxa[n_cur] = vx * 0.1 + dvx;
                    vya[n_cur] = vy * 0.1 - 10.0;
                    lifea[n_cur] = flife;
                    maxa[n_cur] = flife;
                    cola[n_cur] = 0;
                    sza[n_cur] = fsz;
                    sda[n_cur] = fseed;
                    delaya[n_cur] = 0.0;
                    flaga[n_cur] = fflag;
                    ++n_cur;
                }
                double fall_y = y + vy * dt;
                x += vx * dt;
                if (vy > 0.0 && y <= g_val && fall_y >= g_val) {
                    ka[i] = -1;
                    any_dead = true;
                    state[0] = n_cur;
                    state[2] = (int32_t)rs;
                    state[3] = i - 1;
                    state[4] = 1;
                    pf[3] = x;
                    pf[4] = g_val;
                    ret_int(r_ret, 1);
                    return;
                }
                y = fall_y;
                break;
            }
            case 0: { // SPARK
                vy += GRAVITY * 0.45 * dt;
                vx -= vx * 2.2 * dt;
                vy -= vy * 2.2 * dt;
                double step_y = y + vy * dt;
                x += vx * dt;
                if (vy > 0.0 && y <= g_val && step_y >= g_val) {
                    vy = -vy * 0.45;
                    vx *= 0.7;
                    y = g_val - 0.25;
                } else {
                    y = step_y;
                }
                break;
            }
            case 2: // STREAK
                vx += vx * 3.0 * dt;
                vy += vy * 3.0 * dt;
                x += vx * dt;
                y += vy * dt;
                break;
            case 3: // FLAKE
                vx -= vx * 2.2 * dt;
                vy -= vy * 2.2 * dt - 35.0 * dt;
                x += std::sin(t * 2.5 + sd) * 7.0 * dt;
                x += vx * dt;
                y += vy * dt;
                break;
            case 7: // EMBER
                vy += (-30.0 + std::sin(t * 3.0 + sd) * 20.0) * dt;
                vx += std::cos(t * 2.3 + sd) * 45.0 * dt;
                vx -= vx * 1.6 * dt;
                vy -= vy * 1.6 * dt;
                x += vx * dt;
                y += vy * dt;
                break;
            case 8: { // SMOKE
                bool big_smoke = (flaga[i] & 2) != 0;
                vy -= (big_smoke ? 23.0 : 16.0) * dt;
                vx += std::sin(t * 1.3 + sd) * 8.0 * dt;
                vx -= vx * 1.6 * dt;
                vy -= vy * 1.2 * dt;
                x += vx * dt;
                y += vy * dt;
                break;
            }
            case 1: // MOTE
                vx -= vx * 0.6 * dt;
                vy -= vy * 0.6 * dt;
                x += vx * dt;
                y += vy * dt;
                break;
            default: {
                double drag = (k == 4 || k == 5 || k == 8) ? 4.0 : 1.6;
                vx -= vx * drag * dt;
                vy -= vy * drag * dt + 5.0 * dt;
                x += vx * dt;
                y += vy * dt;
                break;
            }
        }
        xa[i] = x;
        ya[i] = y;
        vxa[i] = vx;
        vya[i] = vy;
    }

    int out_n = n_cur;
    if (any_dead) {
        int dst = 0;
        for (int i = 0; i < n_cur; ++i) {
            if (ka[i] < 0) continue;
            if (dst != i) {
                ka[dst] = ka[i];
                xa[dst] = xa[i];
                ya[dst] = ya[i];
                vxa[dst] = vxa[i];
                vya[dst] = vya[i];
                lifea[dst] = lifea[i];
                maxa[dst] = maxa[i];
                cola[dst] = cola[i];
                sza[dst] = sza[i];
                sda[dst] = sda[i];
                delaya[dst] = delaya[i];
                flaga[dst] = flaga[i];
            }
            ++dst;
        }
        out_n = dst;
    }
    state[0] = out_n;
    state[2] = (int32_t)rs;
    state[3] = -1;
    state[4] = 0;
    ret_int(r_ret, 0);
}

// =========================================================================
// Kernel 2: explosions_scorch(C, L, lx0, lx1, hr_i32, pi32, pf64) -> span
// pi32: [pw, ph, pox, poy, n_hr, rows, soot, soot2, has_crack]
// pf64: [ptx, pty, pfx, fd, lk, t, rx0, cool, fade, ry]
// =========================================================================
static void kce_explosions_scorch(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *HR = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int n_hr = pi[4], rows = pi[5];
    int32_t soot = pi[6], soot2 = pi[7];
    bool has_crack = pi[8] != 0;
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], rx0 = pf[6], cool = pf[7], fade = pf[8], ry = pf[9];
    if (fade <= 0.0 || n_hr <= 0) { ret_int(r_ret, -1); return; }
    double rx = rx0 * std::min(1.0, t / 0.08);
    if (rx <= 0.0) { ret_int(r_ret, -1); return; }
    int x_lo = (int)std::floor(-rx);
    int x_hi = (int)std::ceil(rx);
    double t_pow = std::pow(kce_clamp01(1.0 - t / cool), 1.4);
    double c_pow = has_crack ? std::pow(kce_clamp01(1.0 - t / (cool * 2.0)), 1.2) : 0.0;
    int ly_min = ph, ly_max = -1;
    for (int y = 0; y < rows; ++y) {
        double dy = ((double)y + 0.5) / ry;
        double dy2 = dy * dy;
        for (int x = x_lo; x <= x_hi; ++x) {
            double dx = ((double)x + 0.5) / rx;
            double d = std::sqrt(dx * dx + dy2);
            if (d > 1.0) continue;
            double k = h2((int64_t)x * 31 + y, 3);
            double T = t_pow * (1.25 - d) - k * 0.35;
            double crack = (has_crack && k > 0.88 && d < 0.85) ? c_pow * (1.15 - d) * 0.8 : 0.0;
            double H = has_crack ? std::max(T, crack) : T;
            if (H > 0.06) {
                int idx = std::min(n_hr - 1, (int)std::floor((1.0 - std::min(1.0, H)) * (double)(n_hr - 1)));
                if (idx < 0) idx = 0;
                int32_t col = HR[idx];
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, col, fade);
                if ((x & 3) == 0 || (has_crack && crack > T)) {
                    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)x + 0.5, (double)y, 6.0, col, 0.18 * H * fade, ly_min, ly_max);
                }
            } else {
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, d < 0.5 ? soot : soot2, (d < 0.95 - k * 0.3 ? 1.0 : 1.0 - d) * fade);
            }
        }
    }
    ret_int(r_ret, kce_pack_span(ly_min, ly_max));
}

// =========================================================================
// Kernel 3: explosions_rock(C, L, lx0, lx1, fr_i32, pi32, pf64) -> span
// pi32: [pw, ph, pox, poy, n_fr, outline, st_light, st_body, st_shade]
// pf64: [ptx, pty, pfx, fd, lk, bx, by, bs, ba, blife, bheat]
// =========================================================================
static void kce_explosions_rock(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *FR = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int n_fr = pi[4];
    int32_t outline = pi[5], st_light = pi[6], st_body = pi[7], st_shade = pi[8];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double bx = pf[5], by = pf[6], bs = pf[7], ba = pf[8], blife = pf[9], heat = pf[10];
    double r = 0.6 + bs * 0.75;
    double fade = std::min(1.0, blife / 0.5);
    double lx = std::cos(ba) * r * 0.4;
    double ly = std::sin(ba) * r * 0.4;
    double ax = ptx + (bx - r - 1.0) * pfx;
    double bxx = ptx + (bx + r + 1.0) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bxx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bxx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + by - r - 1.0), poy);
    int sy1 = std::min((int)std::ceil(pty + by + r + 1.0), poy + ph - 1);
    double al = fade * fd;
    bool opaque = !(al < 1.0);
    for (int sy = sy0; sy <= sy1; ++sy) {
        double y = (double)sy + 0.5 - pty;
        double dy = y - by;
        double dy2 = dy * dy;
        int row = (sy - poy) * pw - pox;
        int by_b = (sy & 3) << 2;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double x = ((double)sx + 0.5 - ptx) * pfx;
            double dx = x - bx;
            double dx15 = dx * 1.15;
            double d = std::sqrt(dx15 * dx15 + dy2);
            if (d > r + 0.9) continue;
            int32_t col;
            if (d > r) {
                col = outline;
            } else {
                double lit = dx * lx + dy * ly;
                if (heat > 0.08 && n_fr >= 6) {
                    double g = heat * (1.1 - d / (r + 0.5)) + (lit > 0.3 ? heat * 0.45 : 0.0);
                    if (g > 0.5) col = FR[g > 1.0 ? 1 : (g > 0.8 ? 2 : (g > 0.62 ? 3 : 4))];
                    else if (g > 0.32) col = FR[5];
                    else col = lit < -0.4 ? st_light : (lit > 0.6 ? st_shade : st_body);
                } else {
                    col = lit < -0.4 ? st_light : (lit > 0.6 ? st_shade : st_body);
                }
            }
            if (col != 0 && (opaque || al > BAYER[by_b | (sx & 3)])) C[row + sx] = col;
        }
    }
    int ly_min = ph, ly_max = -1;
    if (heat > 0.05 && n_fr >= 4) {
        sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, bx, by, r * 2.0 + 3.0, FR[3], 0.32 * heat * fade, ly_min, ly_max);
    }
    ret_int(r_ret, kce_pack_span(ly_min, ly_max));
}

// =========================================================================
// Kernel 4: explosions_glow_dome(L, lx0, lx1, pi32, pf64) -> span
// pi32: [pw, ph, pox, poy, col]
// pf64: [ptx, pty, pfx, lk, x, y, R, w, k, bx0, by0, bx1, by1]
// =========================================================================
static void kce_explosions_glow_dome(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *L = arg_pi32(args[0]);
    int32_t *lx0 = arg_pi32(args[1]);
    int32_t *lx1 = arg_pi32(args[2]);
    const int32_t *pi = arg_pi32_const(args[3]);
    const double *pf = arg_pf64_const(args[4]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    uint32_t ci = (uint32_t)pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fk = pf[3];
    double x = pf[4], y = pf[5], R = pf[6], w = pf[7], k = pf[8];
    double bx0 = std::max(pf[9], x - R - w);
    double by0 = std::max(pf[10], y - R - w);
    double bx1 = std::min(pf[11], x + R + w);
    double by1 = std::min(pf[12], y + 0.5);
    double ax = ptx + bx0 * pfx, bx = ptx + bx1 * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + by0), poy);
    int sy1 = std::min((int)std::ceil(pty + by1), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) { ret_int(r_ret, -1); return; }
    double E = R + w, E2 = E * E;
    double r_in = std::max(0.0, R - w), r_in2 = r_in * r_in;
    double scx = ptx + x * pfx;
    double cr = (double)(ci & 255u), cg = (double)((ci >> 8) & 255u), cb = (double)((ci >> 16) & 255u);
    int ly_min = ph, ly_max = -1;
    for (int sy = sy0; sy <= sy1; ++sy) {
        double dy = (double)sy + 0.5 - pty - y;
        double dy2 = dy * dy;
        if (dy2 >= E2) continue;
        double hw = std::sqrt(E2 - dy2);
        int ex0 = std::max(sx0, (int)std::floor(scx - hw - 1.0));
        int ex1 = std::min(sx1, (int)std::ceil(scx + hw + 1.0));
        int ry0 = sy - poy;
        int row = ry0 * pw - pox;
        int rmin = pw, rmax = -1;
        for (int sx = ex0; sx <= ex1; ++sx) {
            double dx = ((double)sx + 0.5 - ptx) * pfx - x;
            double d2 = dx * dx + dy2;
            if (d2 >= E2 || (r_in > 0.0 && d2 <= r_in2)) continue;
            double d = std::abs(std::sqrt(d2) - R) / w;
            if (d >= 1.0) continue;
            double kk = ((1.0 - d) * (1.0 - d) * k) * fk;
            if (!(kk > 0.004)) continue;
            add_light_px(L, row + sx, cr, cg, cb, kk, false);
            int rxv = sx - pox;
            if (rxv < rmin) rmin = rxv;
            if (rxv > rmax) rmax = rxv;
        }
        if (rmin <= rmax) {
            if (rmin < lx0[ry0]) lx0[ry0] = rmin;
            if (rmax > lx1[ry0]) lx1[ry0] = rmax;
            if (ry0 < ly_min) ly_min = ry0;
            if (ry0 > ly_max) ly_max = ry0;
        }
    }
    ret_int(r_ret, kce_pack_span(ly_min, ly_max));
}

// =========================================================================
// Kernel 5: explosions_dome(C, f_i32, pi32, pf64)
// pi32: [pw, ph, pox, poy, white_c]
// pf64: [ptx, pty, pfx, fd, x, r, k]
// =========================================================================
static void kce_explosions_dome(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    const int32_t *F = arg_pi32_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int32_t white_c = pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double x = pf[4], r = pf[5], k = pf[6];
    if (r <= 0.0) return;
    double e = 1.4 / r;
    double ax = ptx + (x - r - 1.5) * pfx, bx = ptx + (x + r + 1.5) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty - r - 1.5), poy);
    int sy1 = std::min((int)std::ceil(pty + 0.5), poy + ph - 1);
    bool opaque = !(fd < 1.0);
    int32_t c_rim = F[2];
    int32_t c_out = k > 0.45 ? F[6] : F[5];
    int32_t c_mid = k > 0.45 ? white_c : F[6];
    int32_t c_in = k > 0.2 ? white_c : F[6];
    for (int sy = sy0; sy <= sy1; ++sy) {
        double py = (double)sy + 0.5 - pty;
        double py2 = py * py;
        int row = (sy - poy) * pw - pox;
        int by = (sy & 3) << 2;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double px = ((double)sx + 0.5 - ptx) * pfx;
            double d = std::sqrt((px - x) * (px - x) + py2) / r;
            if (d > 1.0 + e) continue;
            int32_t col = d > 1.0 ? c_rim : (d > 0.8 ? c_out : (d > 0.5 ? c_mid : c_in));
            if (opaque || fd > BAYER[by | (sx & 3)]) C[row + sx] = col;
        }
    }
}

// =========================================================================
// Kernel 6: explosions_crater(C, e_i32, pi32, pf64)
// pi32: [pw, ph, pox, poy, n_e]
// pf64: [ptx, pty, pfx, fd, x, r, k, a]
// =========================================================================
static void kce_explosions_crater(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    const int32_t *E = arg_pi32_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], n = pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double x = pf[4], r = pf[5], k = pf[6], a = pf[7];
    if (k <= 0.0 || a <= 0.0 || n < 4) return;
    double rx = r * k;
    double ry = std::max(1.5, r * 0.17 * k);
    int py1 = (int)std::ceil(ry) + 1;
    int px0 = (int)std::floor(-rx - 1.0);
    int px1 = (int)std::ceil(rx + 1.0);
    for (int py = -1; py <= py1; ++py) {
        double dy = ((double)py + 0.5 - ry * 0.35) / ry;
        double dy2 = dy * dy;
        for (int px = px0; px <= px1; ++px) {
            double dx = ((double)px + 0.5) / rx;
            double d = std::sqrt(dx * dx + dy2);
            if (d > 1.08) continue;
            int32_t c;
            if (d > 0.92) c = dy < 0.0 ? E[n - 2] : E[2];
            else if (dy < -0.2) c = E[0];
            else if (dy < 0.35) c = E[1];
            else c = E[2];
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x + (double)px, (double)py, c, a);
        }
    }
    constexpr double PI_D = 3.14159265358979323846;
    for (int s = -1; s <= 1; s += 2) {
        for (int i = 0; i < 9; ++i) {
            double u = (double)i / 8.0;
            int h = (int)jround(std::sin(PI_D * u) * 2.2 * k + (h2(i, s > 0 ? 3 : 4) < 0.4 ? 1.0 : 0.0) * k);
            double hx = x + (double)s * (rx * 0.82 + u * r * 0.55);
            for (int j = 0; j <= h; ++j) {
                int32_t c = j == h ? E[n - 2] : (j == h - 1 ? E[3] : E[2]);
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, hx, (double)(-j), c, a);
            }
        }
    }
    for (int i = 0; i < 26; ++i) {
        int s = h2(i, 7) < 0.5 ? -1 : 1;
        double d = rx * (1.05 + h2(i, 8) * 1.4);
        double y = jround(h2(i, 9) * 3.0) - 1.0;
        if (h2(i, 10) < k) {
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x + (double)s * d, y, h2(i, 11) < 0.5 ? E[3] : E[2], a);
        }
    }
}

// =========================================================================
// Kernel 7: explosions_nuke_wash(L, lx0, lx1, pi32, pf64) -> span
// pi32: [pw, ph, pox, poy, col]
// pf64: [ptx, pty, pfx, lk, OX, OY, W, H, cx, cy, k]
// =========================================================================
static void kce_explosions_nuke_wash(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *L = arg_pi32(args[0]);
    int32_t *lx0 = arg_pi32(args[1]);
    int32_t *lx1 = arg_pi32(args[2]);
    const int32_t *pi = arg_pi32_const(args[3]);
    const double *pf = arg_pf64_const(args[4]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    uint32_t ci = (uint32_t)pi[4];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], lk = pf[3];
    double OX = pf[4], OY = pf[5], W = pf[6], H = pf[7], cx = pf[8], cy = pf[9], k = pf[10];
    double rx = std::min(OX + cx, W - OX - cx) - 4.0;
    double up = OY + cy - 4.0;
    double down = H - OY - cy - 4.0;
    double ax = ptx + (-OX) * pfx, bx = ptx + (W - OX - 1.0) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty - OY), poy);
    int sy1 = std::min((int)std::ceil(pty + H - OY - 1.0), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) { ret_int(r_ret, -1); return; }
    double cr = (double)(ci & 255u), cg = (double)((ci >> 8) & 255u), cb = (double)((ci >> 16) & 255u);
    int ly_min = ph, ly_max = -1;
    for (int sy = sy0; sy <= sy1; ++sy) {
        double y = (double)sy + 0.5 - pty;
        double ry_v = y < cy ? up : down;
        double dy = (y - cy) / ry_v;
        double dy2 = dy * dy;
        int ry0 = sy - poy;
        int row = ry0 * pw - pox;
        int rmin = pw, rmax = -1;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double x = ((double)sx + 0.5 - ptx) * pfx;
            double dx = (x - cx) / rx;
            double d = std::sqrt(dx * dx + dy2);
            double kk = k * (1.0 - kce_smooth(0.0, 1.0, d)) * lk;
            if (!(kk > 0.004)) continue;
            add_light_px(L, row + sx, cr, cg, cb, kk, false);
            int rxv = sx - pox;
            if (rxv < rmin) rmin = rxv;
            if (rxv > rmax) rmax = rxv;
        }
        if (rmin <= rmax) {
            if (rmin < lx0[ry0]) lx0[ry0] = rmin;
            if (rmax > lx1[ry0]) lx1[ry0] = rmax;
            if (ry0 < ly_min) ly_min = ry0;
            if (ry0 > ly_max) ly_max = ry0;
        }
    }
    ret_int(r_ret, kce_pack_span(ly_min, ly_max));
}

// =========================================================================
// Kernel 8: explosions_nuke_haze(C, pi32, pf64)
// pi32: [pw, ph, pox, poy, cap4, fr5, fr6]
// pf64: [ptx, pty, pfx, fd, x, y, rx, ry, E, gone]
// =========================================================================
static void kce_explosions_nuke_haze(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 3) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    const int32_t *pi = arg_pi32_const(args[1]);
    const double *pf = arg_pf64_const(args[2]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    uint32_t cap4 = (uint32_t)pi[4], fr5 = (uint32_t)pi[5], fr6 = (uint32_t)pi[6];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double x = pf[4], y = pf[5], rx = pf[6], ry = pf[7], E = pf[8], gone = pf[9];
    if (rx < 0.5 || ry < 0.5) return;
    double ax = ptx + (x - rx) * pfx, bx = ptx + (x + rx) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + y - ry), poy);
    int sy1 = std::min((int)std::ceil(pty + y + ry), poy + ph - 1);
    int32_t c_hot5 = color_mix(cap4, fr5, 0.75 * E);
    int32_t c_hot6 = color_mix(cap4, fr6, 0.75 * E);
    double omgone = 1.0 - gone;
    for (int sy = sy0; sy <= sy1; ++sy) {
        double ly = (double)sy + 0.5 - pty;
        double dy = (ly - y) / ry;
        double dy2 = dy * dy;
        if (dy2 > 1.0) continue;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double lx = ((double)sx + 0.5 - ptx) * pfx;
            double dx = (lx - x) / rx;
            double d2 = dx * dx + dy2;
            if (d2 > 1.0) continue;
            double d = std::sqrt(d2);
            int32_t col = d < 0.55 * E ? (d < 0.3 * E ? c_hot5 : c_hot6) : (int32_t)cap4;
            double a = (d < 0.6 ? 0.8 : (d < 0.85 ? 0.5 : 0.22)) * omgone;
            kce_blend_screen(C, pw, ph, pox, poy, fd, sx, sy, col, a);
        }
    }
}

// =========================================================================
// Kernel 9: explosions_draw_dirt_grit(C, k, x, y, vx, vy, life, mx, col, sz, delay, pi32, pf64)
// pi32: [n, pw, ph, pox, poy]
// pf64: [ptx, pty, pfx, fd]
// =========================================================================
static void kce_explosions_draw_dirt_grit(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 13) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *pi = arg_pi32_const(args[11]);
    int n = pi[0], pw = pi[1], ph = pi[2], pox = pi[3], poy = pi[4];
    if (n <= 0) return;
    int32_t *C = arg_pi32(args[0]);
    const int32_t *ka = arg_pi32_const(args[1]);
    const double *xa = arg_pf64_const(args[2]);
    const double *ya = arg_pf64_const(args[3]);
    const double *vxa = arg_pf64_const(args[4]);
    const double *vya = arg_pf64_const(args[5]);
    const double *lifea = arg_pf64_const(args[6]);
    const double *maxa = arg_pf64_const(args[7]);
    const int32_t *cola = arg_pi32_const(args[8]);
    const double *sza = arg_pf64_const(args[9]);
    const double *delaya = arg_pf64_const(args[10]);
    const double *pf = arg_pf64_const(args[12]);
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    for (int i = 0; i < n; ++i) {
        if (ka[i] != 11 || delaya[i] > 0.0) continue;
        double k = lifea[i] / maxa[i];
        if (k < 0.25 && k * 4.0 < 0.5) continue;
        double qx = xa[i], qy = ya[i], qvx = vxa[i], qvy = vya[i];
        int32_t qcol = cola[i];
        double sp = std::sqrt(qvx * qvx + qvy * qvy);
        if (sp > 140.0) {
            double L = std::min(5.0, sp * 0.012);
            double ux = qvx / sp, uy = qvy / sp;
            int sx = (int)std::floor(ptx + (std::floor(qx - ux * L) + 0.5) * pfx);
            int sy = (int)std::floor(pty + std::floor(qy - uy * L) + 0.5);
            int ex = (int)std::floor(ptx + (std::floor(qx) + 0.5) * pfx);
            int ey = (int)std::floor(pty + std::floor(qy) + 0.5);
            int dx = std::abs(ex - sx), dy = -std::abs(ey - sy);
            int stepx = sx < ex ? 1 : -1, stepy = sy < ey ? 1 : -1;
            int ln = std::max(dx, -dy);
            if (ln == 0) ln = 1;
            double inv_n = 1.0 / (double)ln;
            int err_v = dx + dy, step_i = 0;
            int32_t c_dim = sp_color_scale((uint32_t)qcol, 0.7);
            for (;;) {
                double u = (double)step_i * inv_n;
                ++step_i;
                kce_put_screen(C, pw, ph, pox, poy, fd, sx, sy, u < 0.5 ? c_dim : qcol, 1.0);
                if (sx == ex && sy == ey) break;
                int e2 = 2 * err_v;
                if (e2 >= dy) { err_v += dy; sx += stepx; }
                if (e2 <= dx) { err_v += dx; sy += stepy; }
            }
        } else {
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, qx, qy, qcol, 1.0);
            if (sza[i] >= 2.0) {
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, qx + 1.0, qy, qcol, 1.0);
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, qx, qy + 1.0, sp_color_scale((uint32_t)qcol, 0.8), 1.0);
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, qx + 1.0, qy + 1.0, sp_color_scale((uint32_t)qcol, 0.7), 1.0);
            }
        }
    }
}

// =========================================================================
// Kernel 10: explosions_firework_stars(C, L, lx0, lx1, star_f64, star_i32, pts_f64, pal_i32, k_i32, pi32, pf64) -> span
// star_f64 (stride 5): [x, y, age, life, seed]
// star_i32 (stride 4): [pts_offset, pts_count, is_k_ramp, is_big]
// pi32: [n_stars, pw, ph, pox, poy, white_c]
// pf64: [ptx, pty, pfx, fd, lk, t, trail, turn]
// =========================================================================
static void kce_explosions_firework_stars(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 11) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *pi = arg_pi32_const(args[9]);
    int n_stars = pi[0], pw = pi[1], ph = pi[2], pox = pi[3], poy = pi[4];
    int32_t white_c = pi[5];
    if (n_stars <= 0) { ret_int(r_ret, -1); return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *sf = arg_pf64_const(args[4]);
    const int32_t *si = arg_pi32_const(args[5]);
    const double *pts = arg_pf64_const(args[6]);
    const int32_t *PAL = arg_pi32_const(args[7]);
    const int32_t *K = arg_pi32_const(args[8]);
    const double *pf = arg_pf64_const(args[10]);
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], trail = pf[6], turn = pf[7];
    int ly_min = ph, ly_max = -1;
    for (int i = 0; i < n_stars; ++i) {
        double sx = sf[i * 5 + 0], sy = sf[i * 5 + 1], age = sf[i * 5 + 2], life = sf[i * 5 + 3], sd = sf[i * 5 + 4];
        int p_off = si[i * 4 + 0], p_cnt = si[i * 4 + 1];
        bool is_k = si[i * 4 + 2] != 0, is_big = si[i * 4 + 3] != 0;
        const int32_t *sramp = is_k ? K : PAL;
        double k = age / life;
        for (int j = p_cnt - 1; j > 0; --j) {
            int base = p_off + j * 3;
            double pt_t = pts[base + 2];
            double u = (t - pt_t) / trail;
            if (u >= 1.0) break;
            const int32_t *rmp = (age - (t - pt_t) < turn) ? K : sramp;
            int32_t col = u < 0.3 ? rmp[5] : (u < 0.6 ? rmp[4] : rmp[3]);
            double a = std::pow(1.0 - u, 0.8) * (1.3 - k * 0.6);
            sp_line_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, pts[base], pts[base + 1], pts[base - 3], pts[base - 2], col, a);
        }
        if (k > 0.72 && std::sin(t * 60.0 + sd) < -0.2) continue;
        const int32_t *rmp2 = age < turn ? K : sramp;
        int32_t head = age < 0.04 ? white_c : (k < 0.55 ? rmp2[age < turn ? 5 : 6] : rmp2[5]);
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, sx, sy, head, 1.0);
        if (is_big && k < 0.6 && age > 0.06) {
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, sx + 1.0, sy, rmp2[5], 1.0);
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, sx - 1.0, sy, rmp2[5], 1.0);
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, sx, sy + 1.0, rmp2[5], 1.0);
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, sx, sy - 1.0, rmp2[5], 1.0);
        }
        double gk = (is_big ? 0.7 : 0.5) * (1.0 - k * 0.6) * std::min(1.0, age / 0.2);
        sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, sx, sy, is_big ? 7.0 : 5.0, rmp2[4], gk, ly_min, ly_max);
    }
    ret_int(r_ret, kce_pack_span(ly_min, ly_max));
}

// =========================================================================
// Kernel 11: transitions_burn_away_shed(ord, ff, ny, heat, out_i32, out_f64, state_i32, pf64)
// state_i32 (6): [p_idx, n_ord, rng_s_u32, in_a, out_cnt, max_out]
// pf64 (3): [k, t, endl]
// out_i32 (stride 2 per event): [ev_type (0=ps.FIRE,1=ps.EMBER,2=ps.SMOKE,3=ash.EMBER,4=light), extra_int]
// out_f64 (stride 8 per event): [x, y, vx, vy, life, size, delay, seed_or_kk]
// =========================================================================
static void kce_transitions_burn_away_shed(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 8) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *ord = arg_pi32_const(args[0]);
    const float *ff = kce_arg_pf32_const(args[1]);
    const float *ny = kce_arg_pf32_const(args[2]);
    const float *heat = kce_arg_pf32_const(args[3]);
    int32_t *out_i = arg_pi32(args[4]);
    double *out_f = arg_pf64(args[5]);
    int32_t *state = arg_pi32(args[6]);
    const double *pf = arg_pf64_const(args[7]);

    int p_idx = state[0], n_ord = state[1];
    uint32_t rs = (uint32_t)state[2];
    bool in_a = state[3] != 0;
    int max_out = state[5];
    int out_cnt = 0;
    double k = pf[0], t = pf[1], endl = pf[2];

    const double r0 = 0.006;
    const double r1 = in_a ? 0.0014 : 0.0005;
    const double r2 = in_a ? 0.0006 : 0.0004;
    const double r3 = in_a ? 0.0024 : 0.0012;
    const double r4 = in_a ? 0.0012 : 0.0004;
    const double r5 = 0.0004;

    while (p_idx < n_ord && (double)ff[ord[p_idx]] <= k) {
        if (out_cnt + 8 > max_out) break;
        int i = ord[p_idx++];
        double r = sp_rng_next(rs);
        r -= r0;
        if (r < 0.0) {
            double life = std::min(sp_rng_range(rs, 0.18, 0.4), endl - t);
            if (life > 0.08) {
                double vx = sp_rng_range(rs, -8.0, 8.0);
                double vy = -sp_rng_range(rs, 25.0, 50.0);
                double sz = sp_rng_range(rs, 0.8, 1.7);
                double sd = sp_rng_next(rs) * 100.0;
                double x = (double)(i % 320) + 0.5;
                double y = (double)(i / 320) + 0.5;
                out_i[out_cnt * 2 + 0] = 0;
                out_i[out_cnt * 2 + 1] = 0;
                double *of = out_f + out_cnt * 8;
                of[0] = x; of[1] = y - 3.0; of[2] = vx; of[3] = vy; of[4] = life; of[5] = sz; of[6] = 0.0; of[7] = sd;
                ++out_cnt;
            }
            continue;
        }
        r -= r1;
        if (r < 0.0) {
            double life = std::min(in_a ? sp_rng_range(rs, 0.6, 1.3) : sp_rng_range(rs, 0.5, 1.0), endl - t);
            if (life > 0.2) {
                double vx = sp_rng_range(rs, -30.0, 30.0);
                double vy = -sp_rng_range(rs, 40.0, 100.0);
                double sz = sp_rng_next(rs) < 0.25 ? 2.0 : 1.0;
                double sd = sp_rng_next(rs) * 100.0;
                double x = (double)(i % 320) + 0.5;
                double y = (double)(i / 320) + 0.5;
                out_i[out_cnt * 2 + 0] = 1;
                out_i[out_cnt * 2 + 1] = 0;
                double *of = out_f + out_cnt * 8;
                of[0] = x; of[1] = y - 2.0; of[2] = vx; of[3] = vy; of[4] = life; of[5] = sz; of[6] = 0.0; of[7] = sd;
                ++out_cnt;
            }
            continue;
        }
        double hi = (double)heat[i];
        r -= r2 + r3 * hi * hi;
        if (r < 0.0) {
            int nn = (int)std::floor(4.0 + 3.0 * sp_rng_next(rs));
            double vx0 = sp_rng_range(rs, -6.0, 6.0);
            bool up = (double)ny[i] < -0.25;
            double x = (double)(i % 320) + 0.5;
            double y = (double)(i / 320) + 0.5;
            for (int j = 0; j < nn; ++j) {
                double life = std::min(up ? sp_rng_range(rs, 0.8, 1.3) : sp_rng_range(rs, 0.35, 0.65), endl - (t + (double)j * 0.05));
                if (life > 0.4) {
                    double px = x + sp_rng_range(rs, -3.5, 3.5);
                    double vx = vx0 + sp_rng_range(rs, -3.0, 3.0);
                    double vy = -sp_rng_range(rs, 18.0, 34.0);
                    double sz = sp_rng_range(rs, 2.8, 4.8);
                    double sd = sp_rng_next(rs) * 100.0;
                    out_i[out_cnt * 2 + 0] = 2;
                    out_i[out_cnt * 2 + 1] = 0;
                    double *of = out_f + out_cnt * 8;
                    of[0] = px; of[1] = y - 4.0 - (double)j * 1.2; of[2] = vx; of[3] = vy; of[4] = life; of[5] = sz; of[6] = (double)j * 0.05; of[7] = sd;
                    ++out_cnt;
                }
            }
            continue;
        }
        r -= r4;
        if (r < 0.0) {
            double life = std::min(sp_rng_range(rs, 0.9, 1.6), endl - t);
            if (life > 0.3) {
                double vx = sp_rng_range(rs, -18.0, 18.0);
                double vy = -sp_rng_range(rs, 25.0, 60.0);
                double sd = sp_rng_next(rs) * 100.0;
                double x = (double)(i % 320) + 0.5;
                double y = (double)(i / 320) + 0.5;
                out_i[out_cnt * 2 + 0] = 3;
                out_i[out_cnt * 2 + 1] = 0;
                double *of = out_f + out_cnt * 8;
                of[0] = x; of[1] = y - 2.0; of[2] = vx; of[3] = vy; of[4] = life; of[5] = 1.0; of[6] = 0.0; of[7] = sd;
                ++out_cnt;
            }
            continue;
        }
        r -= r5;
        if (r < 0.0) {
            double rr = sp_rng_range(rs, 20.0, 32.0);
            double kk = sp_rng_range(rs, 0.14, 0.26);
            double life = sp_rng_range(rs, 0.18, 0.4);
            double x = (double)(i % 320) + 0.5;
            double y = (double)(i / 320) + 0.5;
            out_i[out_cnt * 2 + 0] = 4;
            out_i[out_cnt * 2 + 1] = 0;
            double *of = out_f + out_cnt * 8;
            of[0] = x; of[1] = y - 4.0; of[2] = rr; of[3] = 0.0; of[4] = life; of[5] = 0.0; of[6] = 0.0; of[7] = kk;
            ++out_cnt;
        }
    }
    state[0] = p_idx;
    state[2] = (int32_t)rs;
    state[4] = out_cnt;
}

// =========================================================================
// Kernel 12: transitions_burn_away_covered(C, L, lx0, lx1, ord, ff, gg, heat, ph, fleck, jit, vein, fl, hvarr, tw, pal, pi32, pf64) -> any_lit
// Handles exact_fs covered loop c0..c1 (fleck == 0 -> C[i]=ink, fleck != 0 -> full shade)
// pi32: [c0, c1, inph, ink, char_col, scorch, warm]
// pf64: [kv, skv, srv, blo, fadev, lk]
// =========================================================================
static void kce_transitions_burn_away_covered(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 18) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *ord = arg_pi32_const(args[4]);
    const float *ff = kce_arg_pf32_const(args[5]);
    const float *gg = kce_arg_pf32_const(args[6]);
    const float *heat = kce_arg_pf32_const(args[7]);
    const int32_t *ph = arg_pi32_const(args[8]);
    const float *fleck = kce_arg_pf32_const(args[9]);
    const float *jit = kce_arg_pf32_const(args[10]);
    const float *vein = kce_arg_pf32_const(args[11]);
    const float *fl = kce_arg_pf32_const(args[12]);
    const float *hvarr = kce_arg_pf32_const(args[13]);
    const int32_t *tw = arg_pi32_const(args[14]);
    const int32_t *PAL = arg_pi32_const(args[15]);
    const int32_t *pi = arg_pi32_const(args[16]);
    const double *pf = arg_pf64_const(args[17]);

    int c0 = pi[0], c1 = pi[1];
    bool inph = pi[2] != 0;
    int32_t ink = pi[3], char_col = pi[4];
    uint32_t scorch = (uint32_t)pi[5], warm = (uint32_t)pi[6];
    double kv = pf[0], skv = pf[1], srv = pf[2], blo = pf[3], fadev = pf[4], lk = pf[5];
    double wr = (double)(warm & 255u), wg = (double)((warm >> 8) & 255u), wb = (double)((warm >> 16) & 255u);
    uint32_t sc_rgb = scorch & 0xFFFFFFu;
    double scr = (double)((scorch >> 16) & 255u), scg = (double)((scorch >> 8) & 255u), scb = (double)(scorch & 255u);
    int any_lit = 0;
    auto add_warm = [&](int i, double k_val) {
        if (k_val > 0.004) {
            add_light_px(Lbuf, i, wr, wg, wb, k_val, false);
            int ry = i / 320;
            lx0[ry] = 0;
            lx1[ry] = 319;
            any_lit = 1;
        }
    };
    for (int j = c0; j < c1; ++j) {
        int i = ord[j];
        if (fleck[i] == 0.0f) {
            Cbuf[i] = ink;
            continue;
        }
        double e = inph ? (kv - (double)ff[i]) : ((double)ff[i] - kv);
        double s = e * (double)gg[i];
        if (e < 0.0) {
            if (inph && s > -2.5) {
                double aa = 0.5 * (1.0 + s / 2.5);
                if (aa > 0.004) {
                    int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | sc_rgb);
                    blend_px_inline(Cbuf, i, scorch, scr, scg, scb, aa, 1.0 - aa, emp);
                }
            }
            double u = std::max(0.0, 1.0 + e / 24.0);
            double v = 1.0 + e / 48.0;
            add_warm(i, (0.3 * u * u + 0.12 * v * v) * (double)fl[ph[i]] * lk);
            continue;
        }
        double hv = kce_clamp01((double)heat[i] + (double)hvarr[ph[i]]);
        double th = 0.6 + 0.6 * hv;
        double uu = s / th;
        if (uu < 6.4) {
            if (uu < 0.9) Cbuf[i] = hv > 0.6 ? PAL[8] : PAL[7];
            else if (uu < 1.7) Cbuf[i] = PAL[6];
            else if (uu < 2.4) Cbuf[i] = PAL[5];
            else if (uu < 3.1) Cbuf[i] = PAL[4];
            else if (uu < 3.8) Cbuf[i] = PAL[3];
            else if (uu < 4.6) Cbuf[i] = PAL[2];
            else if (uu < 5.5) Cbuf[i] = PAL[1];
            else Cbuf[i] = PAL[0];
            if (uu < 4.6) add_warm(i, 0.45 * (1.0 - uu / 4.6) * (0.7 + 0.3 * hv) * lk);
            continue;
        }
        if (skv > 0.0 && (double)ff[i] < blo + srv) {
            double hm = (1.0 - ((double)ff[i] - blo) / srv) * skv * (0.7 + 0.6 * hv);
            if ((double)vein[i] < 0.04 + 0.08 * hm) {
                Cbuf[i] = hm > 0.95 ? PAL[6] : (hm > 0.75 ? PAL[5] : (hm > 0.55 ? PAL[4] : (hm > 0.38 ? PAL[3] : (hm > 0.22 ? PAL[2] : PAL[1]))));
                add_warm(i, 0.4 * hm * lk);
                continue;
            }
            add_warm(i, 0.2 * hm * hm * lk);
        }
        double l = (double)fleck[i] * (0.8 + 0.4 * hv);
        if (l > 0.0 && s < l) {
            double vv = (s - 6.4 * th) / std::max(1.0, l - 6.4 * th);
            if (vv < 1.0 && tw[(ph[i] * 5) & 63] != 0 && !(fadev < 1.0 && fadev <= (double)jit[i] / 1.5 + 0.5)) {
                Cbuf[i] = vv < 0.3 ? PAL[4] : (vv < 0.55 ? PAL[3] : (vv < 0.8 ? PAL[2] : PAL[1]));
                add_warm(i, 0.3 * (1.0 - vv) * lk);
                continue;
            }
        }
        if (e < 22.0) {
            double e22 = 1.0 - e / 22.0;
            add_warm(i, 0.2 * e22 * e22 * lk);
        }
        Cbuf[i] = (uu - 6.4 < 1.6 * th + (double)jit[i]) ? char_col : ink;
    }
    ret_int(r_ret, any_lit);
}

// =========================================================================
// Kernel 13: transitions_burn_away_tongues(C, line_buf, ny, heat, pal, pi32, pf64)
// pi32: [lc, pw, ph, pox, poy, inph, seed]
// pf64: [ptx, pty, pfx, fd, t, fade]
// =========================================================================
static void kce_transitions_burn_away_tongues(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *pi = arg_pi32_const(args[5]);
    int lc = pi[0], pw = pi[1], ph = pi[2], pox = pi[3], poy = pi[4];
    bool inph = pi[5] != 0;
    int64_t seed = pi[6];
    if (lc <= 0) return;
    int32_t *C = arg_pi32(args[0]);
    const int32_t *line_buf = arg_pi32_const(args[1]);
    const float *ny = kce_arg_pf32_const(args[2]);
    const float *heat = kce_arg_pf32_const(args[3]);
    const int32_t *PAL = arg_pi32_const(args[4]);
    const double *pf = arg_pf64_const(args[6]);
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], t = pf[4], fade = pf[5];
    static const double LW[4] = {1.0, 0.76, 0.54, 0.3};
    static const double LH[4] = {1.0, 0.86, 0.68, 0.42};
    static const int RI[4] = {2, 4, 6, 8};

    for (int li = 0; li < lc; ++li) {
        int i = line_buf[li];
        int x = i % 320;
        int y = i / 320;
        double dn = inph ? -(double)ny[i] : (double)ny[i];
        double h0 = h3(x, y >> 3, seed + 51);
        if (h0 > 0.12 + 0.6 * std::max(0.0, dn)) continue;
        int64_t nn = ((int64_t)x * 7 + (int64_t)(y >> 4) * 131) % 977;
        double hv = (double)heat[i];
        double leap = 1.0 + std::max(0.0, noise1(t * 2.6 + (double)nn * 3.1, nn + 70) - 0.5) * 1.8;
        double h = (5.0 + 7.0 * h3(x, 1, seed + 53)) * (0.6 + 0.4 * noise1(t * 3.3 + (double)nn * 1.7, nn)) * (0.6 + 0.6 * hv) * leap * fade * (dn > 0.0 ? (0.65 + 0.5 * dn) : 0.5);
        if (h < 1.5) continue;
        double tx0 = (double)x + 0.5;
        double ty0 = (double)y + 1.0;
        double w = (1.1 + 0.7 * hv) * (0.8 + h / 16.0);
        double sway = noise1(t * 2.2 + (double)nn, nn + 40) * 1.5;
        for (int L = 0; L < 4; ++L) {
            double ht = h * LH[L];
            int32_t col = PAL[RI[L]];
            double inv_ht = 1.0 / std::max(1.0, ht);
            for (double r = 0.0; r <= ht; r += 1.0) {
                double u = r * inv_ht;
                double half = w * LW[L] * std::pow(1.0 - u, 0.85) * std::min(1.0, (r + 1.5) / 3.5) + noise1(t * 9.0 + r * 0.45, nn) * 0.5;
                if (half < 0.3) continue;
                double cx = tx0 + sway * u * u * LH[L] + noise1(t * 4.0 + r * 0.2, nn + 7) * u * 1.1;
                int x_lo = (int)jround(cx - half);
                int x_hi = (int)jround(cx + half);
                double yy = jround(ty0 - r);
                for (int cxp = x_lo; cxp <= x_hi; ++cxp) {
                    put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)cxp, yy, col, 1.0);
                }
            }
        }
    }
}

// =========================================================================
// Kernel 14: transitions_burn_away_smoke(C, k, x, y, life, mx, sz, delay, ff, pi32, pf64)
// pi32: [n, pw, ph, pox, poy, inph, opening, dim_col, lit_col, smoke2, white_c]
// pf64: [ptx, pty, pfx, fd, kv]
// =========================================================================
static void kce_transitions_burn_away_smoke(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 11) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *pi = arg_pi32_const(args[9]);
    int n = pi[0], pw = pi[1], ph = pi[2], pox = pi[3], poy = pi[4];
    if (n <= 0) return;
    bool inph = pi[5] != 0, opening = pi[6] != 0;
    uint32_t dim_col = (uint32_t)pi[7], lit_col = (uint32_t)pi[8], smoke2 = (uint32_t)pi[9], white_c = (uint32_t)pi[10];
    int32_t *C = arg_pi32(args[0]);
    const int32_t *ka = arg_pi32_const(args[1]);
    const double *xa = arg_pf64_const(args[2]);
    const double *ya = arg_pf64_const(args[3]);
    const double *lifea = arg_pf64_const(args[4]);
    const double *maxa = arg_pf64_const(args[5]);
    const double *sza = arg_pf64_const(args[6]);
    const double *delaya = arg_pf64_const(args[7]);
    const float *ff = kce_arg_pf32_const(args[8]);
    const double *pf = arg_pf64_const(args[10]);
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], kv = pf[4];

    for (int idx = 0; idx < n; ++idx) {
        if (ka[idx] != 8 || delaya[idx] > 0.0) continue;
        double qx = xa[idx], qy = ya[idx];
        double kk = lifea[idx] / maxa[idx];
        double age = 1.0 - kk;
        double r = sza[idx] * (0.65 + std::min(1.0, age * 2.5) * 0.45 + age * 0.4);
        int ix = std::clamp((int)std::floor(qx), 0, 319);
        int iy = std::clamp((int)std::floor(qy), 0, 179);
        double e = (inph || opening) ? (inph ? (kv - (double)ff[iy * 320 + ix]) : ((double)ff[iy * 320 + ix] - kv)) : 99.0;
        double lit = kce_clamp01(1.0 - std::abs(e) / 30.0);
        double al = std::min(1.0, age * 12.0) * std::min(1.0, kk * 2.4) * 0.58 * (e > 0.0 ? (0.05 + 0.95 * lit) : (inph ? 1.0 : 0.2 + 0.8 * lit));
        if (al < 0.04) continue;
        int32_t col = color_mix((uint32_t)color_mix(dim_col, lit_col, lit), smoke2, age * 0.5);
        sp_disc_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, qx, qy, r, col, al * 0.45);
        sp_disc_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, qx + r * 0.05, qy + r * 0.06, r * 0.74, col, al * 0.62);
        if (age < 0.5) {
            sp_disc_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, qx - r * 0.22, qy - r * 0.3, r * 0.5, color_mix((uint32_t)col, white_c, 0.15), al * 0.4 * (1.0 - age * 2.0));
        }
    }
}

// =========================================================================
// Kernel 15: transitions_pixel_dissolve(C, L, lx0, lx1, bx, by, bs, btin, btout, bglint, bgx, bgy, bspin, bL, pal, pi32, pf64) -> span
// pi32: [n, pw, ph, pox, poy, ink, white_c, frame]
// pf64: [ptx, pty, pfx, fd, lk, t, P]
// =========================================================================
static void kce_transitions_pixel_dissolve(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 17) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *pi = arg_pi32_const(args[15]);
    int nb = pi[0], pw = pi[1], ph = pi[2], pox = pi[3], poy = pi[4];
    int32_t ink = pi[5], white_c = pi[6];
    int64_t frame = pi[7];
    if (nb <= 0) { ret_int(r_ret, -1); return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *bx = arg_pf64_const(args[4]);
    const double *by = arg_pf64_const(args[5]);
    const double *bs = arg_pf64_const(args[6]);
    const double *btin = arg_pf64_const(args[7]);
    const double *btout = arg_pf64_const(args[8]);
    const int32_t *bglint = arg_pi32_const(args[9]);
    const double *bgx = arg_pf64_const(args[10]);
    const double *bgy = arg_pf64_const(args[11]);
    const double *bspin = arg_pf64_const(args[12]);
    const double *bL = arg_pf64_const(args[13]);
    const int32_t *PAL = arg_pi32_const(args[14]);
    const double *pf = arg_pf64_const(args[16]);
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4], t = pf[5], P = pf[6];

    auto draw_square = [&](double sx, double sy, double ss, int32_t fill, int32_t rim) {
        int X = (int)jround(sx);
        int Y = (int)jround(sy);
        int S = std::max(1, (int)jround(ss));
        if (fill != 0) kce_rect_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X, Y, X + S, Y + S, fill, 1.0);
        if (rim != 0 && S > 2) {
            kce_rect_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X, Y, X + S, Y + 1, rim, 1.0);
            kce_rect_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X, Y + S - 1, X + S, Y + S, rim, 1.0);
            kce_rect_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X, Y, X + 1, Y + S, rim, 1.0);
            kce_rect_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X + S - 1, Y, X + S, Y + S, rim, 1.0);
        }
    };
    auto draw_mote = [&](double mx, double my, int32_t col, bool cross) {
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, mx, my, col, 1.0);
        if (cross) {
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, mx + 1.0, my, col, 1.0);
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, mx - 1.0, my, col, 1.0);
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, mx, my + 1.0, col, 1.0);
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, mx, my - 1.0, col, 1.0);
        }
    };

    struct GlintEv { int idx; double u; double dir; };
    std::vector<GlintEv> glints;
    glints.reserve(64);
    int ly_min = ph, ly_max = -1;
    static const int DX[5] = {0, 1, -1, 0, 0};
    static const int DY[5] = {0, 0, 0, 1, -1};

    for (int n = 0; n < nb; ++n) {
        double ki = (t - btin[n]) / P;
        double ko = (t - btout[n]) / P;
        if (ki < 0.0 || ko >= 1.6) continue;
        double x = bx[n], y = by[n], s = bs[n];
        double cx = x + s * 0.5, cy = y + s * 0.5;
        if (ko < 0.0) {
            if (ki >= 1.0) {
                draw_square(x, y, s, ink, 0);
            } else {
                double g = ki < 0.35 ? (0.35 + 0.65 * kce_out_back(ki / 0.35)) : 1.0;
                double h = s * g;
                int32_t rim = ki < 0.45 ? white_c : (ki < 0.6 ? PAL[6] : (ki < 0.75 ? PAL[5] : (ki < 0.9 ? PAL[4] : PAL[3])));
                draw_square(cx - h * 0.5, cy - h * 0.5, h, ki > 0.2 ? ink : 0, rim);
                if (ki < 0.3 && s >= 10.0) {
                    for (int d = 0; d < 5; ++d) {
                        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, cx - 0.5 + DX[d], cy - 0.5 + DY[d], (d == 0) ? white_c : PAL[6], 1.0);
                    }
                }
                sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, cx, cy, s * 0.8 + 4.0, PAL[5], 0.45 * (1.0 - ki), ly_min, ly_max);
            }
            if (bglint[n] != 0 && ki > 0.15 && ki < 1.6) {
                glints.push_back({n, (ki - 0.15) / 1.45, 1.0});
            }
            if (ki < 1.4 && h3(frame, n, 9) < 0.35) {
                draw_mote(x + h3(frame, n, 10) * (s + 6.0) - 3.0, y + h3(frame, n, 11) * (s + 6.0) - 3.0, h3(frame, n, 12) < 0.5 ? white_c : PAL[6], h3(frame, n, 17) < 0.25);
            }
        } else {
            if (ko < 0.35) {
                double q = ko / 0.35;
                draw_square(x, y, s, ink, q < 0.4 ? PAL[4] : (q < 0.75 ? PAL[5] : PAL[6]));
                sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, cx, cy, s * 0.8 + 3.0, PAL[4], 0.35 * q, ly_min, ly_max);
            } else if (ko < 0.75) {
                double q = (ko - 0.35) / 0.4;
                double h = s * (1.0 - q * q * 0.85);
                draw_square(cx - h * 0.5, cy - h * 0.5, h, 0, q < 0.5 ? white_c : PAL[6]);
                sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, cx, cy, s * 0.8 + 4.0, PAL[5], 0.45 * (1.0 - q * 0.5), ly_min, ly_max);
            } else if (ko < 1.0) {
                double q = (ko - 0.75) / 0.25;
                for (int d = 0; d < 5; ++d) {
                    if (d == 0 || q < 0.5) {
                        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, cx - 0.5 + DX[d], cy - 0.5 + DY[d], (d == 0) ? white_c : PAL[6], 1.0);
                    }
                }
                sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, cx, cy, s * 0.5 + 3.0, PAL[5], 0.35 * (1.0 - q), ly_min, ly_max);
            }
            if (bglint[n] != 0 && ko > 0.3) {
                glints.push_back({n, (ko - 0.3) / 1.3, -1.0});
            }
            if (ko > 0.3 && ko < 1.5 && h3(frame, n, 13) < 0.3) {
                draw_mote(x + h3(frame, n, 14) * (s + 6.0) - 3.0, y + h3(frame, n, 15) * (s + 6.0) - 3.0, h3(frame, n, 16) < 0.5 ? white_c : PAL[6], h3(frame, n, 18) < 0.25);
            }
        }
    }

    constexpr double PI_D = 3.14159265358979323846;
    constexpr double TAU_D = PI_D * 2.0;
    for (const auto &ge : glints) {
        if (ge.u <= 0.0 || ge.u >= 1.0) continue;
        double su = std::sin(PI_D * ge.u);
        double L_val = bL[ge.idx] * std::pow(su, 0.7);
        double gx = bgx[ge.idx], gy = bgy[ge.idx];
        double ang = bspin[ge.idx] * ge.u * ge.dir + 0.4;
        if (L_val >= 0.8) {
            for (int i = 0; i < 8; ++i) {
                bool diag = (i & 1) == 1;
                double an = ang + ((double)i * TAU_D) / 8.0;
                double ln = diag ? L_val * 0.42 : L_val;
                double ca = std::cos(an), sa = std::sin(an);
                for (double d = 0.0; d <= ln; d += 0.5) {
                    double u = d / ln;
                    int32_t col = diag ? (u < 0.5 ? PAL[5] : PAL[4]) : (u < 0.3 ? white_c : (u < 0.65 ? PAL[5] : PAL[4]));
                    double al = u < 0.7 ? 1.0 : 1.0 - (u - 0.7) / 0.35;
                    put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, gx + ca * d, gy + sa * d, col, al);
                    if (!diag && u < 0.22 && L_val > 4.0) {
                        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, gx + ca * d - sa, gy + sa * d + ca, PAL[5], 1.0);
                        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, gx + ca * d + sa, gy + sa * d - ca, PAL[5], 1.0);
                    }
                }
            }
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, gx, gy, white_c, 1.0);
            sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, gx, gy, 4.0 + L_val * 1.4, PAL[5], 0.5, ly_min, ly_max);
            sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, gx, gy, 2.0 + L_val * 0.5, white_c, 0.4, ly_min, ly_max);
        }
        if (bL[ge.idx] > 8.0) {
            sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, gx, gy, 18.0 + L_val, PAL[5], 0.25 * su, ly_min, ly_max);
        }
    }
    ret_int(r_ret, kce_pack_span(ly_min, ly_max));
}

// =========================================================================
// Kernel 16: transitions_fill_convex(C, px_arr, py_arr, pi32, pf64)
// pi32: [n, pw, ph, pox, poy, col, W, H]
// pf64: [ptx, pty, pfx, fd, a]
// =========================================================================
static void kce_transitions_fill_convex(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *pi = arg_pi32_const(args[3]);
    int n = pi[0], pw = pi[1], ph = pi[2], pox = pi[3], poy = pi[4];
    int32_t col = pi[5];
    int W = pi[6], H = pi[7];
    if (n < 3 || col == 0) return;
    int32_t *C = arg_pi32(args[0]);
    const double *pxa = arg_pf64_const(args[1]);
    const double *pya = arg_pf64_const(args[2]);
    const double *pf = arg_pf64_const(args[4]);
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], a = pf[4];
    double y0 = 1e30, y1 = -1e30;
    for (int i = 0; i < n; ++i) {
        if (pya[i] < y0) y0 = pya[i];
        if (pya[i] > y1) y1 = pya[i];
    }
    int r0 = std::max(0, (int)std::ceil(y0 - 0.5));
    int r1 = std::min(H - 1, (int)std::floor(y1 - 0.5));
    int fx = (int)pfx;
    int b = pfx > 0.0 ? (int)std::floor(ptx + 0.5) : (int)std::floor(ptx - 0.5);
    double al = a * fd;
    bool opaque = !(al < 1.0);
    for (int y = r0; y <= r1; ++y) {
        double yc = (double)y + 0.5;
        double xl = 1e30, xr = -1e30;
        int j = n - 1;
        for (int i = 0; i < n; ++i) {
            double yi = pya[i], yj = pya[j];
            if ((yi > yc) != (yj > yc)) {
                double xv = pxa[i] + ((yc - yi) * (pxa[j] - pxa[i])) / (yj - yi);
                if (xv < xl) xl = xv;
                if (xv > xr) xr = xv;
            }
            j = i;
        }
        int c0 = std::max(0, (int)std::ceil(xl - 0.5));
        int c1 = std::min(W - 1, (int)std::floor(xr - 0.5));
        if (c0 > c1) continue;
        int sy = (int)std::floor(pty + yc);
        int ry = sy - poy;
        if (ry < 0 || ry >= ph) continue;
        int row = ry * pw;
        if (opaque) {
            for (int x = c0; x <= c1; ++x) {
                int rx = b + fx * x - pox;
                if (rx >= 0 && rx < pw) C[row + rx] = col;
            }
        } else {
            int by = (sy & 3) << 2;
            for (int x = c0; x <= c1; ++x) {
                int sx = b + fx * x;
                int rx = sx - pox;
                if (rx >= 0 && rx < pw && al > BAYER[by | (sx & 3)]) C[row + rx] = col;
            }
        }
    }
}

// =========================================================================
// Kernel 17: transitions_shatter_pane(C, L, lx0, lx1, crack_x, crack_y, crack_t0, pal, pi32, pf64) -> span
// pi32: [pw, ph, pox, poy, r1, n_cracks, white_c, has_shine, has_cracks]
// pf64: [ptx, pty, pfx, fd, lk, t, yb, shine, gx, break_t]
// =========================================================================
static void kce_transitions_shatter_pane(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 10) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *PAL = arg_pi32_const(args[7]);
    const int32_t *pi = arg_pi32_const(args[8]);
    const double *pf = arg_pf64_const(args[9]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int r1 = pi[4], n_cracks = pi[5];
    int32_t white_c = pi[6];
    bool has_shine = pi[7] != 0, has_cracks = pi[8] != 0;
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], yb = pf[6], shine = pf[7], gx = pf[8], break_t = pf[9];
    int ly_min = ph, ly_max = -1;

    if (has_shine && r1 > 0 && shine > 0.0) {
        static const double TOFF[3] = {0.0, 22.0, 30.0};
        static const double TW[3] = {16.0, 3.0, 1.0};
        static const double TA[3] = {0.05, 0.1, 0.12};
        for (int ti = 0; ti < 3; ++ti) {
            double off = TOFF[ti], ww = TW[ti], aa = TA[ti] * shine;
            for (int y = 0; y < r1; ++y) {
                double xc = 320.0 * 0.18 + off + (180.0 - ((double)y - (yb - 180.0))) * 0.7;
                int x0 = std::max(0, (int)std::floor(xc - ww * 0.5));
                int x1 = std::min(320, (int)std::ceil(xc + ww * 0.5));
                for (int x = x0; x < x1; ++x) {
                    sp_blend_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x + 0.5, (double)y + 0.5, PAL[6], aa);
                }
            }
        }
        int st = shine > 0.66 ? 0 : (shine > 0.33 ? 1 : 2);
        const int32_t ecols[3] = {PAL[6 - st * 2], PAL[4 - st], PAL[std::max(1, 2 - st)]};
        for (int ei = 0; ei < 3; ++ei) {
            int yy = r1 - (ei + 1);
            if (yy >= 0 && yy < 180) {
                kce_rect_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, 0, yy, 320, yy + 1, ecols[ei], 1.0);
            }
        }
        for (int x = 0; x < 320; ++x) {
            double kk = std::max(0.0, 1.0 - std::abs((double)x - gx) / 28.0);
            if (kk > 0.0 && r1 - 1 < 180) {
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)(r1 - 1), kk > 0.5 ? white_c : PAL[6], 1.0);
                kce_light_px(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)x, (double)(r1 - 1), PAL[6], 0.5 * kk, ly_min, ly_max);
            }
            for (int d = 0; d < 14; ++d) {
                if (r1 + d < 180) {
                    double f = 1.0 - (double)d / 14.0;
                    kce_light_px(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)x, (double)(r1 + d), PAL[5], 0.3 * shine * f * f * (0.6 + 0.8 * kk), ly_min, ly_max);
                }
            }
        }
    }
    if (has_cracks && n_cracks > 0) {
        const int32_t *cx = arg_pi32_const(args[4]);
        const int32_t *cy = arg_pi32_const(args[5]);
        const double *ct0 = arg_pf64_const(args[6]);
        for (int i = 0; i < n_cracks; ++i) {
            if (ct0[i] > t) break;
            double age = t - ct0[i];
            int x = cx[i], y = cy[i];
            if (x + 1 < 320 && y + 1 < 180) {
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(x + 1), (double)(y + 1), PAL[1], 1.0);
            }
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, age < 0.04 ? white_c : (age < 0.18 ? PAL[6] : PAL[5]), 1.0);
            if (age < 0.3) {
                kce_light_px(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)x, (double)y, PAL[5], 0.55 * (1.0 - age / 0.3), ly_min, ly_max);
            }
        }
        double w = (t - (break_t - 0.07)) / 0.07;
        if (w > 0.0) {
            for (int i = 0; i < n_cracks; ++i) {
                int x = cx[i], y = cy[i];
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, white_c, 1.0);
                kce_light_px(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)x, (double)y, PAL[6], 0.4 * w, ly_min, ly_max);
            }
        }
    }
    ret_int(r_ret, kce_pack_span(ly_min, ly_max));
}

// =========================================================================
// Kernel 18: transitions_iris(C, L, lx0, lx1, pal, pi32, pf64) -> span
// pi32: [pw, ph, pox, poy, ink, white_c]
// pf64: [ptx, pty, pfx, fd, lk, fx, fy, r, rw, hot, glo]
// =========================================================================
static void kce_transitions_iris(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *PAL = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int32_t ink = pi[4], white_c = pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double fx = pf[5], fy = pf[6], r = pf[7], rw = pf[8], hot = pf[9], glo = pf[10];
    double r_rw = r + rw, r_rw2 = r_rw * r_rw;
    double r_glo = r - glo, r_glo2 = r_glo * r_glo;
    int ly_min = ph, ly_max = -1;

    for (int y = 0; y < 180; ++y) {
        double dy = (double)y + 0.5 - fy;
        double dy2 = dy * dy;
        double xo = std::sqrt(std::max(0.0, r_rw2 - dy2));
        if (xo <= 0.0) {
            kce_rect_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, 0, y, 320, y + 1, ink, 1.0);
            continue;
        }
        int a0 = std::clamp((int)std::floor(fx - xo), 0, 320);
        int b1 = std::clamp((int)std::ceil(fx + xo), 0, 320);
        if (a0 > 0) kce_rect_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, 0, y, a0, y + 1, ink, 1.0);
        if (b1 < 320) kce_rect_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, b1, y, 320, y + 1, ink, 1.0);
        double g = r > glo ? std::sqrt(std::max(0.0, r_glo2 - dy2)) : 0.0;
        for (int x = a0; x < b1; ++x) {
            double dx = (double)x + 0.5 - fx;
            if (std::abs(dx) < g) continue;
            double d = std::sqrt(dx * dx + dy2) - r;
            if (d >= 0.0) {
                double q = d / rw;
                double lit = 0.5 - 0.5 * (dx * 0.7 + dy * 0.7) / (r + d + 0.01);
                double h = hot * (0.55 + 0.6 * lit);
                int32_t col;
                if (q >= 1.0) col = ink;
                else if (q < 0.2) col = h > 0.5 ? white_c : (h > 0.3 ? PAL[6] : PAL[5]);
                else if (q < 0.4) col = h > 0.38 ? PAL[6] : PAL[5];
                else if (q < 0.65) col = h > 0.3 ? PAL[5] : PAL[4];
                else if (q < 0.85) col = PAL[3];
                else col = PAL[2];
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, col, 1.0);
                if (q < 0.5) {
                    kce_light_px(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)x, (double)y, PAL[5], 0.45 * h * (1.0 - q * 2.0), ly_min, ly_max);
                }
            } else if (d > -glo) {
                double f = 1.0 + d / glo;
                kce_light_px(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)x, (double)y, PAL[5], (0.18 + 0.3 * hot) * f * f, ly_min, ly_max);
            }
        }
    }
    ret_int(r_ret, kce_pack_span(ly_min, ly_max));
}

// =========================================================================
// Kernel 19: transitions_star_iris(C, L, lx0, lx1, pts_f64, pal, pi32, pf64) -> span
// pts_f64 (20): [x0,y0, x1,y1, ... x9,y9]
// pi32: [pw, ph, pox, poy, ink, white_c]
// pf64: [ptx, pty, pfx, fd, lk, rw]
// =========================================================================
static void kce_transitions_star_iris(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 8) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *pts = arg_pf64_const(args[4]);
    const int32_t *PAL = arg_pi32_const(args[5]);
    const int32_t *pi = arg_pi32_const(args[6]);
    const double *pf = arg_pf64_const(args[7]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int32_t ink = pi[4], white_c = pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4], rw = pf[5];
    int ly_min = ph, ly_max = -1;

    for (int y = 0; y < 180; ++y) {
        double yc = (double)y + 0.5;
        double xs[12];
        int nx = 0;
        int j = 9;
        for (int i = 0; i < 10; ++i) {
            double xi = pts[i * 2], yi = pts[i * 2 + 1];
            double xj = pts[j * 2], yj = pts[j * 2 + 1];
            if ((yi > yc) != (yj > yc)) {
                xs[nx++] = xi + ((yc - yi) * (xj - xi)) / (yj - yi);
            }
            j = i;
        }
        std::sort(xs, xs + nx);
        int x = 0;
        for (int k = 0; k + 1 < nx; k += 2) {
            int a = std::clamp((int)jround(xs[k]), 0, 320);
            if (a > x) kce_rect_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, a, y + 1, ink, 1.0);
            x = std::max(x, std::clamp((int)jround(xs[k + 1]), 0, 320));
        }
        if (x < 320) kce_rect_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, 320, y + 1, ink, 1.0);
    }
    int j2 = 9;
    for (int i = 0; i < 10; ++i) {
        double ax = pts[j2 * 2], ay = pts[j2 * 2 + 1];
        double bx = pts[i * 2], by = pts[i * 2 + 1];
        j2 = i;
        double len = std::sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay));
        if (len < 0.5) continue;
        double ux = (bx - ax) / len, uy = (by - ay) / len;
        double nx = -uy, ny = ux;
        bool lit = (nx * -0.6 + ny * -0.8) > 0.1;
        for (double sx = 0.0; sx <= len; sx += 0.5) {
            double x0 = ax + ux * sx, y0 = ay + uy * sx;
            if (x0 < -rw || y0 < -rw || x0 > 320.0 + rw || y0 > 180.0 + rw) continue;
            for (double d = 0.0; d < rw; d += 0.5) {
                int32_t col = d < 1.0 ? (lit ? white_c : PAL[6]) : (d < 2.0 ? PAL[5] : (d < 3.0 ? PAL[4] : PAL[3]));
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x0 + nx * d, y0 + ny * d, col, 1.0);
            }
            if (std::fmod(sx, 2.0) == 0.0) {
                kce_light_px(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x0, y0, PAL[5], 0.5, ly_min, ly_max);
            }
        }
    }
    ret_int(r_ret, kce_pack_span(ly_min, ly_max));
}

// =========================================================================
// Kernel 20: impacts_shield_dome(C, L, lx0, lx1, pal, pi32, pf64) -> span
// pi32: [pw, ph, pox, poy, back, white_c]
// pf64: [ptx, pty, pfx, fd, lk, t, fade, cx, rx, ry, grid, hit_lon, hit_lat, gone]
// =========================================================================
static void kce_impacts_shield_dome(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *PAL = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    bool back = pi[4] != 0;
    int32_t white_c = pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], fade = pf[6], CX = pf[7], RX = pf[8], RY = pf[9], GRID = pf[10];
    double HIT_LON = pf[11], HIT_LAT = pf[12], GONE = pf[13];
    if (fade <= 0.0) { ret_int(r_ret, -1); return; }
    double cos_hlat = std::cos(HIT_LAT), sin_hlat = std::sin(HIT_LAT);
    int y0 = -(int)RY - 1;
    int x0 = (int)CX, x1 = (int)(CX + RX) + 1;
    int ly_min = ph, ly_max = -1;
    bool flash = t < 0.05;
    double k0 = t, f0 = k0 * 3.6;
    double k1 = t - 0.12, f1 = k1 * 3.6;

    for (int y = y0; y < 0; ++y) {
        double v = -((double)y + 0.5) / RY;
        if (v < 0.0) continue;
        double v2 = v * v;
        double lat = std::asin(kce_clamp01(v));
        double cos_lat = std::cos(lat), sin_lat = std::sin(lat);
        for (int x = x0; x <= x1; ++x) {
            double u = ((double)x + 0.5 - CX) / RX;
            if (u < 0.0) continue;
            double q = u * u + v2;
            if (q > 1.0) continue;
            double z = std::sqrt(1.0 - q) * (back ? -1.0 : 1.0);
            double lon = std::atan2(u, z);
            double a = (lon + lat) * GRID;
            double b = (lon - lat) * GRID;
            double fa_fl = std::floor(a), fb_fl = std::floor(b);
            double fa = a - fa_fl, fb = b - fb_fl;
            double cell = h3((int64_t)fa_fl, (int64_t)fb_fl, 31);
            bool line = std::min(std::min(fa, 1.0 - fa), std::min(fb, 1.0 - fb)) < 0.13;
            double gone = GONE + cell * 0.35;
            if (t > gone) continue;
            if (back) {
                if (line) put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, PAL[3], 0.5 * fade);
                continue;
            }
            double dot_v = cos_lat * cos_hlat * std::cos(lon - HIT_LON) + sin_lat * sin_hlat;
            double d = std::acos(std::clamp(dot_v, -1.0, 1.0));
            double hit = 0.0;
            if (k0 >= 0.0 && k0 <= 0.55) {
                if (std::abs(d - f0) < 0.2) hit = std::max(hit, 1.0 - k0 / 0.55);
                else if (d < f0) hit = std::max(hit, 0.3 * (1.0 - k0 / 0.55));
            }
            if (k1 >= 0.0 && k1 <= 0.55) {
                if (std::abs(d - f1) < 0.2) hit = std::max(hit, 0.55 * (1.0 - k1 / 0.55));
                else if (d < f1) hit = std::max(hit, 0.3 * 0.55 * (1.0 - k1 / 0.55));
            }
            double rim = 1.0 - std::abs(z);
            bool blink = t > gone - 0.06;
            double sh_v = lat * 0.8 - lon * 0.3 - t * 1.6;
            bool sheen = std::abs(sh_v - std::floor(sh_v) - 0.5) < 0.05;
            if (q > 0.9) {
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, (flash || hit > 0.5) ? white_c : PAL[6], fade);
            } else if (line) {
                int32_t col = (flash || blink || hit > 0.5) ? white_c : ((hit > 0.2 || sheen) ? PAL[6] : (rim > 0.7 ? PAL[5] : (rim > 0.35 ? PAL[4] : PAL[3])));
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, col, fade);
            } else {
                double a_b = fade * std::min(0.85, (flash ? 0.35 : 0.1 + 0.25 * rim * rim) + hit * 0.65);
                sp_blend_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, (flash || hit > 0.35) ? PAL[6] : PAL[3], a_b);
            }
            if (((x * 7 + y * 3) & 15) == 0) {
                kce_light_px(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)x, (double)y, PAL[4], 0.15 + 0.5 * hit, ly_min, ly_max);
            }
        }
    }
    ret_int(r_ret, kce_pack_span(ly_min, ly_max));
}

// =========================================================================
// Kernel 21: impacts_dust_ring(C, pi32, pf64)
// pi32: [pw, ph, pox, poy, col, lite, has_max_y]
// pf64: [ptx, pty, pfx, fd, cx, cy, r, w, k, sy, ph, brk, maxY, half]
// =========================================================================
static void kce_impacts_dust_ring(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 3) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    const int32_t *pi = arg_pi32_const(args[1]);
    const double *pf = arg_pf64_const(args[2]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int32_t col = pi[4], lite = pi[5];
    bool has_max_y = pi[6] != 0;
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double cx = pf[4], cy = pf[5], r = pf[6], w = pf[7], k = pf[8];
    double sy = pf[9], ph_v = pf[10], brk = pf[11], maxY = pf[12], half = pf[13];
    if (k <= 0.01 || r <= 0.0) return;
    double W = w * 1.6;
    int y0 = (int)std::floor(cy - (r + W) * sy) - 1;
    int y1 = (int)std::ceil(cy + (r + W) * sy) + 1;
    if (has_max_y) y1 = std::min((int)(maxY - 1.0), y1);
    int x0 = (int)std::floor(cx - r - W) - 1;
    int x1 = (int)std::ceil(cx + r + W) + 1;
    for (int y = y0; y <= y1; ++y) {
        double dy = ((double)y + 0.5 - cy) / sy;
        if ((half < 0.0 && dy >= 0.0) || (half > 0.0 && dy < 0.0)) continue;
        double dy2 = dy * dy;
        for (int x = x0; x <= x1; ++x) {
            double dx = (double)x + 0.5 - cx;
            double d = std::sqrt(dx * dx + dy2);
            double g = std::atan2(dy, dx);
            double lumpy = 0.6 + 0.3 * std::sin(5.0 * g + ph_v) + 0.18 * std::sin(11.0 * g + ph_v * 2.1) + 0.12 * std::sin(17.0 * g + ph_v * 0.7);
            double wt = w * lumpy;
            double off = std::abs(d - r - w * 0.25 * std::sin(7.0 * g + ph_v));
            if (off >= wt) continue;
            double tear = brk > 0.0 ? kce_clamp01((0.55 + 0.45 * std::sin(6.0 * g + ph_v * 1.7) - brk) / 0.25) : 1.0;
            double ratio = off / wt;
            double a = k * (1.0 - ratio * ratio) * tear;
            if (a > 0.01) {
                sp_blend_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, (dy < 0.0 && d > r - wt * 0.3) ? lite : col, a);
            }
        }
    }
}

// =========================================================================
// Kernel 22: impacts_rock(C, pts_f64, pi32, pf64)
// pi32: [pw, ph, pox, poy, n_pts, outline, st_light, st_body, st_shade]
// pf64: [ptx, pty, pfx, fd, bx, by, bs, ba, blife, light_ang]
// =========================================================================
static void kce_impacts_rock(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *pi = arg_pi32_const(args[2]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], n = pi[4];
    if (n <= 0) return;
    int32_t *C = arg_pi32(args[0]);
    const double *pts = arg_pf64_const(args[1]);
    int32_t outline = pi[5], st_light = pi[6], st_body = pi[7], st_shade = pi[8];
    const double *pf = arg_pf64_const(args[3]);
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double bx = pf[4], by = pf[5], bs = pf[6], ba = pf[7], blife = pf[8], light_ang = pf[9];
    double r = 0.75 + bs * 0.8;
    double fade = std::min(1.0, blife / 0.5);
    double ca = std::cos(ba), sa = std::sin(ba);
    double ax = ptx + (bx - r - 2.0) * pfx, bxx = ptx + (bx + r + 2.0) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bxx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bxx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + by - r - 2.0), poy);
    int sy1 = std::min((int)std::ceil(pty + by + r + 2.0), poy + ph - 1);
    double al = fade * fd;
    bool opaque = !(al < 1.0);
    constexpr double TAU_D = 6.28318530717958647692;
    for (int sy = sy0; sy <= sy1; ++sy) {
        double y = (double)sy + 0.5 - pty;
        double dy = y - by;
        int row = (sy - poy) * pw - pox;
        int by_b = (sy & 3) << 2;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double x = ((double)sx + 0.5 - ptx) * pfx;
            double dx = x - bx;
            double u = dx * ca + dy * sa;
            double v = -dx * sa + dy * ca;
            double d = std::sqrt(u * u + v * v);
            double ang = std::atan2(v, u);
            if (ang < 0.0) ang += TAU_D;
            double f = (ang / TAU_D) * (double)n;
            int idx = ((int)std::floor(f)) % n;
            double w = f - std::floor(f);
            double edge = r * (pts[idx] * (1.0 - w) + pts[(idx + 1) % n] * w);
            if (d > edge + 0.85) continue;
            int32_t col;
            if (d > edge) {
                col = outline;
            } else {
                double lit = std::cos((((double)idx + 0.5) / (double)n) * TAU_D + ba - light_ang);
                if (d < edge * 0.42) col = lit > 0.55 ? st_light : st_body;
                else col = lit > 0.35 ? st_light : (lit < -0.4 ? st_shade : st_body);
            }
            if (opaque || al > BAYER[by_b | (sx & 3)]) C[row + sx] = col;
        }
    }
}

// =========================================================================
// Kernel 23: impacts_front_crescent(C, pi32, pf64)
// pi32: [pw, ph, pox, poy, c0, c1, c2]
// pf64: [ptx, pty, pfx, fd, x, dir, h, w, k]
// =========================================================================
static void kce_impacts_front_crescent(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 3) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    const int32_t *pi = arg_pi32_const(args[1]);
    const double *pf = arg_pf64_const(args[2]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int32_t c0 = pi[4], c1 = pi[5], c2 = pi[6];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double x = pf[4], dir = pf[5], h = pf[6], w = pf[7], k = pf[8];
    if (h < 1.0 || w < 0.3 || k <= 0.0) return;
    double ry = h * 0.8, cy = -h * 0.2, rx = std::max(2.0, h * 0.55);
    double lx0 = dir > 0.0 ? x - rx - w - 1.0 : x - 1.0;
    double lx1 = dir > 0.0 ? x + 1.0 : x + rx + w + 1.0;
    double ax = ptx + lx0 * pfx, bx = ptx + lx1 * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty - h - 1.0), poy);
    int sy1 = std::min((int)std::ceil(pty + 0.0), poy + ph - 1);
    for (int sy = sy0; sy <= sy1; ++sy) {
        double py = (double)sy + 0.5 - pty;
        if (py > 0.0) continue;
        double ey = (py - cy) / ry;
        if (ey <= -1.0 || ey >= 1.0) continue;
        double e2 = 1.0 - ey * ey;
        double edge = rx * std::sqrt(e2) - rx;
        double wt = std::max(0.5, w * std::pow(e2, 0.45));
        double ey_f = ey < -0.8 ? 0.7 : 1.0;
        int row = (sy - poy) * pw - pox;
        int by_b = (sy & 3) << 2;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double px = ((double)sx + 0.5 - ptx) * pfx;
            double q = (edge - (px - x) * dir) / wt;
            if (q < 0.0 || q > 1.0) continue;
            int32_t col = q < 0.28 ? c0 : (q < 0.62 ? c1 : c2);
            double al = k * ey_f * (q > 0.7 ? 1.25 - q * 0.8 : 1.0) * fd;
            if (al >= 1.0 || al > BAYER[by_b | (sx & 3)]) C[row + sx] = col;
        }
    }
}

// =========================================================================
// Kernel 24: impacts_star(C, sp_f64, pi32, pf64)
// sp_f64 (stride 3): [a, len, w]
// pi32: [n, pw, ph, pox, poy, rim, body, inner, core]
// pf64: [ptx, pty, pfx, fd, x, y, sc, th, a, heart]
// =========================================================================
static void kce_impacts_star(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *pi = arg_pi32_const(args[2]);
    int n = pi[0], pw = pi[1], ph = pi[2], pox = pi[3], poy = pi[4];
    int32_t rim = pi[5], body = pi[6], inner = pi[7], core = pi[8];
    int32_t *C = arg_pi32(args[0]);
    const double *pf = arg_pf64_const(args[3]);
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double x = pf[4], y = pf[5], sc = pf[6], th = pf[7], a = pf[8], heart = pf[9];
    if (n > 0) {
        const double *sp = arg_pf64_const(args[1]);
        for (int pa = 0; pa < 3; ++pa) {
            for (int i = 0; i < n; ++i) {
                double sa_ang = sp[i * 3 + 0], slen = sp[i * 3 + 1], sw = sp[i * 3 + 2];
                double ca = std::cos(sa_ang), sa = std::sin(sa_ang);
                double L = slen * sc;
                for (double d = 0.0; d <= L; d += 0.5) {
                    if (pa == 2 && d > L * 0.55) break;
                    double hw0 = sw * th * (1.0 - d / L) * std::min(1.0, 0.5 + d / 3.0);
                    double hw = pa == 0 ? hw0 + 0.8 : (pa == 1 ? hw0 : hw0 * 0.45);
                    int32_t col = pa == 0 ? rim : (pa == 1 ? (d < L * 0.35 ? inner : body) : core);
                    for (double o = -hw; o <= hw; o += 0.5) {
                        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x + ca * d - sa * o, y + sa * d + ca * o, col, a);
                    }
                }
            }
        }
    }
    double r = heart * sc * std::sqrt(th);
    sp_circle_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, r + 0.8, inner, a);
    sp_circle_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, r, core, a);
}

// =========================================================================
// Kernel 25: impacts_cracks(C, L, lx0, lx1, seg_f64, seg_g_f64, hot_i32, pi32, pf64) -> span
// seg_f64 (stride 6 per segment): [x0, y0, d0, x1, y1, d1]
// seg_g_f64 (stride 1 per segment): [G]
// hot_i32 (4): [hot0, hot1, hot2, hot3]
// pi32: [n_segs, pw, ph, pox, poy, dark, lip]
// pf64: [ptx, pty, pfx, fd, lk, H, k]
// =========================================================================
static void kce_impacts_cracks(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 9) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *pi = arg_pi32_const(args[7]);
    int n_segs = pi[0], pw = pi[1], ph = pi[2], pox = pi[3], poy = pi[4];
    int32_t dark = pi[5], lip = pi[6];
    if (n_segs <= 0) { ret_int(r_ret, -1); return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *segs = arg_pf64_const(args[4]);
    const double *segg = arg_pf64_const(args[5]);
    const int32_t *hot = arg_pi32_const(args[6]);
    const double *pf = arg_pf64_const(args[8]);
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4], H = pf[5], k = pf[6];
    if (k <= 0.0) { ret_int(r_ret, -1); return; }
    int ly_min = ph, ly_max = -1;

    auto heat_at = [&](double d) -> double {
        return H * kce_clamp01(1.2 - d / 40.0);
    };
    auto col_at = [&](double d) -> int32_t {
        double hh = heat_at(d);
        return hh > 0.75 ? hot[0] : (hh > 0.5 ? hot[1] : (hh > 0.3 ? hot[2] : (hh > 0.12 ? hot[3] : dark)));
    };

    for (int i = 0; i < n_segs; ++i) {
        double G = segg[i];
        if (G <= 0.0) continue;
        double x0 = segs[i * 6 + 0], y0 = segs[i * 6 + 1], d0 = segs[i * 6 + 2];
        double x1 = segs[i * 6 + 3], y1 = segs[i * 6 + 4], d1 = segs[i * 6 + 5];
        if (d0 >= G) continue;
        double f = d1 > G ? (G - d0) / (d1 - d0) : 1.0;
        double ex = x0 + (x1 - x0) * f;
        double ey = y0 + (y1 - y0) * f;
        // lip line (y+1)
        {
            int sx = (int)std::floor(ptx + (std::floor(x0) + 0.5) * pfx);
            int sy = (int)std::floor(pty + std::floor(y0 + 1.0) + 0.5);
            int exi = (int)std::floor(ptx + (std::floor(ex) + 0.5) * pfx);
            int eyi = (int)std::floor(pty + std::floor(ey + 1.0) + 0.5);
            int dx = std::abs(exi - sx), dy = -std::abs(eyi - sy);
            int stepx = sx < exi ? 1 : -1, stepy = sy < eyi ? 1 : -1;
            int ln = std::max(dx, -dy);
            if (ln == 0) ln = 1;
            double inv_n = 1.0 / (double)ln;
            int err_v = dx + dy, si = 0;
            for (;;) {
                double u = (double)si * inv_n;
                ++si;
                double al = h3((int64_t)jround(x0 + (ex - x0) * u), (int64_t)jround(y0 + (ey - y0) * u), 5) < 0.3 ? k * 0.8 : 0.0;
                if (al > 0.0) kce_put_screen(C, pw, ph, pox, poy, fd, sx, sy, lip, al);
                if (sx == exi && sy == eyi) break;
                int e2 = 2 * err_v;
                if (e2 >= dy) { err_v += dy; sx += stepx; }
                if (e2 <= dx) { err_v += dx; sy += stepy; }
            }
        }
        // main crack line
        {
            int sx = (int)std::floor(ptx + (std::floor(x0) + 0.5) * pfx);
            int sy = (int)std::floor(pty + std::floor(y0) + 0.5);
            int exi = (int)std::floor(ptx + (std::floor(ex) + 0.5) * pfx);
            int eyi = (int)std::floor(pty + std::floor(ey) + 0.5);
            int dx = std::abs(exi - sx), dy = -std::abs(eyi - sy);
            int stepx = sx < exi ? 1 : -1, stepy = sy < eyi ? 1 : -1;
            int ln = std::max(dx, -dy);
            if (ln == 0) ln = 1;
            double inv_n = 1.0 / (double)ln;
            int err_v = dx + dy, si = 0;
            for (;;) {
                double u = (double)si * inv_n;
                ++si;
                int32_t col = col_at(d0 + (d1 - d0) * f * u);
                kce_put_screen(C, pw, ph, pox, poy, fd, sx, sy, col, k);
                if (sx == exi && sy == eyi) break;
                int e2 = 2 * err_v;
                if (e2 >= dy) { err_v += dy; sx += stepx; }
                if (e2 <= dx) { err_v += dx; sy += stepy; }
            }
        }
        double hh = heat_at(d0);
        if (hh > 0.12) {
            sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (x0 + ex) * 0.5, (y0 + ey) * 0.5, 4.0 + hh * 4.0, hot[2], 0.22 * hh * k, ly_min, ly_max);
        }
    }
    ret_int(r_ret, kce_pack_span(ly_min, ly_max));
}

// =========================================================================
// Kernel 26: impacts_blunt_puffs(C, pf_arr, pi32, pf64)
// pf_arr (stride 6): [x, y, r, life, max, t0]
// pi32: [n, pw, ph, pox, poy, col, col_lit]
// pf64: [ptx, pty, pfx, fd, t]
// =========================================================================
static void kce_impacts_blunt_puffs(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *pi = arg_pi32_const(args[2]);
    int n = pi[0], pw = pi[1], ph = pi[2], pox = pi[3], poy = pi[4];
    int32_t col = pi[5], col_lit = pi[6];
    if (n <= 0) return;
    int32_t *C = arg_pi32(args[0]);
    const double *pa = arg_pf64_const(args[1]);
    const double *pf = arg_pf64_const(args[3]);
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], t = pf[4];

    auto draw_fdisc = [&](double cx, double cy, double r, int32_t c, double base_a, double falloff_k) {
        if (r < 0.5) {
            sp_blend_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, cx, cy, c, base_a);
            return;
        }
        double rr = r * r, inv_rr = 1.0 / rr;
        double scx = ptx + cx * pfx;
        double ax = ptx + (cx - r) * pfx, bx = ptx + (cx + r) * pfx;
        int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
        int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
        int sy0 = std::max((int)std::floor(pty + cy - r), poy);
        int sy1 = std::min((int)std::ceil(pty + cy + r), poy + ph - 1);
        if (sx0 > sx1 || sy0 > sy1) return;
        uint32_t cu = (uint32_t)c;
        double sr = (double)((cu >> 16) & 255u), sg = (double)((cu >> 8) & 255u), sb = (double)(cu & 255u);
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
                double aa = base_a * (1.0 - (d2 * inv_rr) * falloff_k) * fd;
                if (!(aa > 0.004)) continue;
                int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (cu & 0xFFFFFFu));
                blend_px_inline(C, row + sx, cu, sr, sg, sb, aa, 1.0 - aa, emp);
            }
        }
    };

    for (int i = 0; i < n; ++i) {
        double qx = pa[i * 6 + 0], qy = pa[i * 6 + 1], qr = pa[i * 6 + 2];
        double qlife = pa[i * 6 + 3], qmax = pa[i * 6 + 4], qt0 = pa[i * 6 + 5];
        double k = qlife / qmax;
        if (t < qt0 || k <= 0.0) continue;
        double r = qr * (0.7 + (1.0 - k) * 0.85);
        double a = std::pow(k, 1.25) * std::min(1.0, (t - qt0) / 0.03);
        draw_fdisc(qx, qy, r, col, 0.58 * a, 0.75);
        draw_fdisc(qx - r * 0.22, qy - r * 0.32, r * 0.58, col_lit, 0.48 * a, 1.0);
    }
}

// =========================================================================
// Kernel 27: ui_draw_word_raster(ids, edges, gbits, it_i32, it_f64, pi32)
// gbits: flat packed bytes (0/1) for all item glyphs concatenated
// it_i32 (stride 3): [g_off, gw, gh]
// it_f64 (stride 5): [x, y, sx, sy, slant]
// pi32: [n_items, ix0, iy0, W, H]
// =========================================================================
static void kce_ui_draw_word_raster(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 6) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *pi = arg_pi32_const(args[5]);
    int n_items = pi[0], ix0 = pi[1], iy0 = pi[2], W = pi[3], H = pi[4];
    int total = W * H;
    if (n_items <= 0 || total <= 0) return;
    int32_t *ids = arg_pi32(args[0]);
    uint8_t *edges = arg_pba(args[1]);
    const uint8_t *gbits = kce_arg_pba_const(args[2]);
    const int32_t *it_i = arg_pi32_const(args[3]);
    const double *it_f = arg_pf64_const(args[4]);

    std::memset(ids, 0, (size_t)total * sizeof(int32_t));
    std::memset(edges, 0, (size_t)total);

    auto row_open = [&](const uint8_t *rptr, int gw, int gx) -> bool {
        if (!rptr) return true;
        if (gx >= 0 && gx < gw && rptr[gx]) return false;
        if (gx - 1 >= 0 && gx - 1 < gw && rptr[gx - 1]) return false;
        if (gx + 1 >= 0 && gx + 1 < gw && rptr[gx + 1]) return false;
        return true;
    };

    for (int k = 0; k < n_items; ++k) {
        int goff = it_i[k * 3 + 0], gw = it_i[k * 3 + 1], gh = it_i[k * 3 + 2];
        double itx = it_f[k * 5 + 0], ity = it_f[k * 5 + 1];
        double sx = it_f[k * 5 + 2], sy = it_f[k * 5 + 3], sl = it_f[k * 5 + 4];
        double h = (double)gh * sy;
        double bot = ity + h;
        int py = (int)std::floor(ity);
        int py1 = (int)std::ceil(bot);
        for (; py < py1; ++py) {
            int gy = (int)std::floor(((double)py + 0.5 - ity) / sy);
            if (gy < 0 || gy >= gh) continue;
            int shift = (int)jround(((bot - (double)py - 0.5) / sy) * sl);
            double ry = (double)py + 0.5 - ity - (double)gy * sy;
            const uint8_t *row = gbits + goff + gy * gw;
            const uint8_t *up = gy > 0 ? (gbits + goff + (gy - 1) * gw) : nullptr;
            const uint8_t *dn = gy < gh - 1 ? (gbits + goff + (gy + 1) * gw) : nullptr;
            int px = (int)std::floor(itx + (double)shift) - 1;
            int px1 = (int)std::ceil(itx + (double)shift + (double)gw * sx);
            int row_off = (py - iy0) * W;
            for (; px <= px1; ++px) {
                double fx = (double)px + 0.5 - itx - (double)shift;
                int gx = (int)std::floor(fx / sx);
                if (gx >= 0 && gx < gw && row[gx]) {
                    int idx = row_off + (px - ix0);
                    if (idx >= 0 && idx < total) {
                        ids[idx] = k + 1;
                        double rx = fx - (double)gx * sx;
                        uint8_t e = 0;
                        if (ry < 1.0 && row_open(up, gw, gx)) e |= 1;
                        if (ry >= sy - 1.0 && row_open(dn, gw, gx)) e |= 2;
                        if (rx < 1.0 && !(gx > 0 && row[gx - 1])) e |= 4;
                        edges[idx] = e;
                    }
                }
            }
        }
    }
}

// =========================================================================
// Kernel 28: ui_panel(C, pi32, pf64)
// pi32: [pw, ph, pox, poy, outline, rim, top, body, low, white_c, has_shine]
// pf64: [ptx, pty, pfx, fd, x, y, w, h, r, a, shine]
// =========================================================================
static void kce_ui_panel(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 3) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    const int32_t *pi = arg_pi32_const(args[1]);
    const double *pf = arg_pf64_const(args[2]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int32_t c_out = pi[4], c_rim = pi[5], c_top = pi[6], c_body = pi[7], c_low = pi[8], white_c = pi[9];
    bool has_shine = pi[10] != 0;
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double x = pf[4], y = pf[5], w = pf[6], h = pf[7], r = pf[8], a = pf[9], shine = pf[10];
    if (w < 2.0 || h < 2.0) return;
    double X1 = x + w, Y1 = y + h;
    double ax = ptx + x * pfx, bx = ptx + X1 * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + y), poy);
    int sy1 = std::min((int)std::ceil(pty + Y1), poy + ph - 1);
    double al = a * fd;
    bool opaque = !(al < 1.0);
    for (int sy = sy0; sy <= sy1; ++sy) {
        double py = (double)sy + 0.5 - pty;
        double cy = std::max(y + r - py, std::max(0.0, py - (Y1 - r)));
        double dy_top = py - y, dy_bot = Y1 - py;
        int row = (sy - poy) * pw - pox;
        int by_b = (sy & 3) << 2;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double px = ((double)sx + 0.5 - ptx) * pfx;
            double cx = std::max(x + r - px, std::max(0.0, px - (X1 - r)));
            double e = (cx > 0.0 && cy > 0.0) ? (r - std::sqrt(cx * cx + cy * cy)) : std::min(std::min(px - x, X1 - px), std::min(dy_top, dy_bot));
            if (e < 0.0) continue;
            int32_t col;
            if (e < 1.0) col = c_out;
            else if (dy_top < 2.0) col = c_rim;
            else if (dy_bot < 2.0) col = c_low;
            else if (has_shine && std::abs(px - dy_top * 0.6 - shine) < 3.0) {
                col = std::abs(px - dy_top * 0.6 - shine) < 1.3 ? white_c : c_rim;
            } else {
                col = dy_top < h * 0.45 ? c_top : c_body;
            }
            if (opaque || al > BAYER[by_b | (sx & 3)]) C[row + sx] = col;
        }
    }
}

// =========================================================================
// Kernel 29: ui_actor_fx(C, L, lx0, lx1, mask_pba, pix_i32, pi32, pf64) -> span
// mode 0=tint_actor, 1=light_actor, 2=halo_actor
// pi32: [mode, pw, ph, pox, poy, mw, mh, has_pix, c0, c1, c2, white_c]
// pf64: [ptx, pty, pfx, fd, lk, ax, ay, k, rim, t]
// =========================================================================
static void kce_ui_actor_fx(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 8) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *pi = arg_pi32_const(args[6]);
    int mode = pi[0], pw = pi[1], ph = pi[2], pox = pi[3], poy = pi[4];
    int mw = pi[5], mh = pi[6];
    bool has_pix = pi[7] != 0;
    int32_t c0 = pi[8], c1 = pi[9], c2 = pi[10], white_c = pi[11];
    if (mw <= 0 || mh <= 0) { ret_int(r_ret, -1); return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const uint8_t *mdata = kce_arg_pba_const(args[4]);
    const int32_t *pix = has_pix ? arg_pi32_const(args[5]) : nullptr;
    const double *pf = arg_pf64_const(args[7]);
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double ax = pf[5], ay = pf[6], k = pf[7], rim = pf[8], t = pf[9];
    int ly_min = ph, ly_max = -1;

    auto mhas = [&](int i, int j) -> bool {
        return i >= 0 && j >= 0 && i < mw && j < mh && mdata[j * mw + i] != 0;
    };

    if (mode == 0) {
        if (k <= 0.12) { ret_int(r_ret, -1); return; }
        double cut = k > 0.6 ? 0.0 : (k > 0.3 ? 0.22 : 0.5);
        for (int j = 0; j < mh; ++j) {
            for (int i = 0; i < mw; ++i) {
                int q = j * mw + i;
                if (mdata[q] == 0) continue;
                double l = 0.6;
                if (pix) {
                    uint32_t ci = (uint32_t)pix[q];
                    l = (0.299 * (double)(ci & 255u) + 0.587 * (double)((ci >> 8) & 255u) + 0.114 * (double)((ci >> 16) & 255u)) / 255.0;
                }
                if (l < cut) continue;
                int32_t col = l > 0.5 ? (k > 0.8 ? white_c : c2) : (l > 0.22 ? c1 : c0);
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, ax + (double)i, ay + (double)j, col, 1.0);
            }
        }
    } else if (mode == 1) {
        if (k <= 0.01 && rim <= 0.01) { ret_int(r_ret, -1); return; }
        for (int j = 0; j < mh; ++j) {
            for (int i = 0; i < mw; ++i) {
                int q = j * mw + i;
                if (mdata[q] == 0) continue;
                if (k > 0.01) {
                    kce_light_px(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, ax + (double)i, ay + (double)j, c0, k * (1.1 - (0.5 * (double)j) / (double)mh), ly_min, ly_max);
                }
                if (rim <= 0.01 || !mhas(i - 1, j) || !mhas(i + 1, j) || !mhas(i, j - 1)) continue;
                if (mhas(i - 2, j) && mhas(i + 2, j) && mhas(i, j - 2)) continue;
                double f = rim * (0.75 + 0.35 * noise1((double)j * 0.6 - t * 8.0, i * 3));
                if (f > 0.25) {
                    int32_t base = (pix && pix[q] != 0) ? pix[q] : c0;
                    put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, ax + (double)i, ay + (double)j, color_mix((uint32_t)base, (uint32_t)c0, std::min(0.85, f)), 1.0);
                }
            }
        }
    } else if (mode == 2) {
        if (k <= 0.02) { ret_int(r_ret, -1); return; }
        for (int my = -1; my <= mh; ++my) {
            for (int mx = -1; mx <= mw; ++mx) {
                if (mhas(mx, my)) continue;
                if (mhas(mx - 1, my) || mhas(mx + 1, my) || mhas(mx, my - 1) || mhas(mx, my + 1)) {
                    double al = k * (0.75 + 0.45 * noise1((double)my * 0.45 - t * 7.0, mx * 3));
                    put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, ax + (double)mx, ay + (double)my, c0, al);
                }
            }
        }
    }
    ret_int(r_ret, kce_pack_span(ly_min, ly_max));
}

// =========================================================================
// Kernel 30: ui_confetti_draw(C, L, lx0, lx1, paper_f64, paper_i32, pi32, pf64) -> span
// paper_f64 (stride 6): [x, y, w, h, ang, flip]
// paper_i32 (stride 2): [col, mode]
// pi32: [n_paper, pw, ph, pox, poy, white_c, ink, pal2, c_grey]
// pf64: [ptx, pty, pfx, fd, lk, fade, p0x, p0y, p0a, p0k, p1x, p1y, p1a, p1k, pop_a]
// =========================================================================
static void kce_ui_confetti_draw(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 8) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *pi = arg_pi32_const(args[6]);
    const double *pf = arg_pf64_const(args[7]);
    int n_paper = pi[0], pw = pi[1], ph = pi[2], pox = pi[3], poy = pi[4];
    int32_t white_c = pi[5], ink = pi[6], pal2 = pi[7], c_grey = pi[8];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4], fade = pf[5];
    int ly_min = ph, ly_max = -1;

    // Draw 2 poppers if pop_a > 0
    double pop_a = pf[14];
    if (pop_a > 0.0) {
        int32_t pal2_dark = sp_color_scale((uint32_t)pal2, 0.75);
        double al = pop_a * fd;
        bool opaque = !(al < 1.0);
        for (int p_i = 0; p_i < 2; ++p_i) {
            double px0 = pf[6 + p_i * 4 + 0], py0 = pf[6 + p_i * 4 + 1], pa = pf[6 + p_i * 4 + 2], pk = pf[6 + p_i * 4 + 3];
            double ca = std::cos(pa), sa = std::sin(pa);
            double bx = px0 - ca * pk, by = py0 - sa * pk;
            double ax = ptx + (bx - 12.0) * pfx, bxx = ptx + (bx + 12.0) * pfx;
            int sx0 = std::max((int)std::floor(std::min(ax, bxx)), pox);
            int sx1 = std::min((int)std::ceil(std::max(ax, bxx)), pox + pw - 1);
            int sy0 = std::max((int)std::floor(pty + by - 12.0), poy);
            int sy1 = std::min((int)std::ceil(pty + by + 12.0), poy + ph - 1);
            for (int sy = sy0; sy <= sy1; ++sy) {
                double py = (double)sy + 0.5 - pty;
                double dy = py - by;
                int row = (sy - poy) * pw - pox;
                int by_b = (sy & 3) << 2;
                for (int sx = sx0; sx <= sx1; ++sx) {
                    double px = ((double)sx + 0.5 - ptx) * pfx;
                    double dx = px - bx;
                    double u = dx * ca + dy * sa;
                    if (u < 0.0 || u > 11.0) continue;
                    double v = -dx * sa + dy * ca;
                    double hw = 0.8 + u * 0.32;
                    if (std::abs(v) > hw + 0.6) continue;
                    int32_t col;
                    if (std::abs(v) > hw - 0.4 || u > 10.2 || u < 0.8) {
                        col = ink;
                    } else {
                        bool stripe = (((int64_t)std::floor((u + v * 0.6) / 2.2)) & 1) == 0;
                        col = stripe ? (v < 0.0 ? pal2 : pal2_dark) : (v < 0.0 ? white_c : c_grey);
                    }
                    if (opaque || al > BAYER[by_b | (sx & 3)]) C[row + sx] = col;
                }
            }
        }
    }

    if (n_paper > 0) {
        const double *paf = arg_pf64_const(args[4]);
        const int32_t *pai = arg_pi32_const(args[5]);
        double al = fade * fd;
        bool opaque = !(al < 1.0);
        for (int i = 0; i < n_paper; ++i) {
            double bx = paf[i * 6 + 0], by = paf[i * 6 + 1];
            if (by > 1.0) continue;
            double bw = paf[i * 6 + 2], bh = paf[i * 6 + 3], bang = paf[i * 6 + 4], bflip = paf[i * 6 + 5];
            int32_t bc = pai[i * 2 + 0], bmode = pai[i * 2 + 1];
            if (bmode == 2) {
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, bx, by, sp_color_scale((uint32_t)bc, 0.8), fade);
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, bx + 1.0, by, sp_color_scale((uint32_t)bc, 0.6), fade);
                continue;
            }
            double fw = std::cos(bflip);
            double afw = std::abs(fw);
            double w = std::max(0.5, afw * bw);
            double ca = std::cos(bang), sa = std::sin(bang);
            int32_t c = fw >= 0.0 ? bc : sp_color_scale((uint32_t)bc, 0.62);
            double ax = ptx + (bx - 4.0) * pfx, bxx = ptx + (bx + 4.0) * pfx;
            int sx0 = std::max((int)std::floor(std::min(ax, bxx)), pox);
            int sx1 = std::min((int)std::ceil(std::max(ax, bxx)), pox + pw - 1);
            int sy0 = std::max((int)std::floor(pty + by - 4.0), poy);
            int sy1 = std::min((int)std::ceil(pty + by + 4.0), poy + ph - 1);
            double hw = w * 0.5 + 0.2, hh = bh * 0.5, hl = -hh + 1.0;
            bool shine_ok = afw > 0.92;
            for (int sy = sy0; sy <= sy1; ++sy) {
                double py = (double)sy + 0.5 - pty;
                double dy = py - by;
                int row = (sy - poy) * pw - pox;
                int by_b = (sy & 3) << 2;
                for (int sx = sx0; sx <= sx1; ++sx) {
                    double px = ((double)sx + 0.5 - ptx) * pfx;
                    double dx = px - bx;
                    double u = dx * ca + dy * sa;
                    double v = -dx * sa + dy * ca;
                    if (std::abs(u) > hw || std::abs(v) > hh) continue;
                    int32_t col = (shine_ok && v < hl) ? white_c : c;
                    if (opaque || al > BAYER[by_b | (sx & 3)]) C[row + sx] = col;
                }
            }
            if (afw > 0.97) {
                sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, bx, by, 5.0, color_mix((uint32_t)bc, (uint32_t)white_c, 0.5), 0.35 * fade, ly_min, ly_max);
            }
        }
    }
    ret_int(r_ret, kce_pack_span(ly_min, ly_max));
}

// =========================================================================
// Kernel 31: ui_achievement_medal(C, st_f64, g_i32, pi32, pf64)
// st_f64 (20): 10 star vertices [x0,y0, ...]
// pi32: [pw, ph, pox, poy, n_st, white, has_shine, white_c]
// pf64: [ptx, pty, pfx, fd, x, y, r, shine]
// =========================================================================
static void kce_ui_achievement_medal(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    const double *st = arg_pf64_const(args[1]);
    const int32_t *G = arg_pi32_const(args[2]);
    const int32_t *pi = arg_pi32_const(args[3]);
    const double *pf = arg_pf64_const(args[4]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], n_st = pi[4];
    bool white = pi[5] != 0, has_shine = pi[6] != 0;
    int32_t white_c = pi[7];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double x = pf[4], y = pf[5], r = pf[6], shine = pf[7];

    auto in_star = [&](double px, double py) -> bool {
        bool inside = false;
        int j = n_st - 1;
        for (int i = 0; i < n_st; ++i) {
            double xi = st[i * 2], yi = st[i * 2 + 1];
            double xj = st[j * 2], yj = st[j * 2 + 1];
            if ((yi > py) != (yj > py) && px < ((xj - xi) * (py - yi)) / (yj - yi) + xi) inside = !inside;
            j = i;
        }
        return inside;
    };

    double ax = ptx + (x - r - 1.0) * pfx, bx = ptx + (x + r + 1.0) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + y - r - 1.0), poy);
    int sy1 = std::min((int)std::ceil(pty + y + r + 1.0), poy + ph - 1);
    bool opaque = !(fd < 1.0);
    for (int sy = sy0; sy <= sy1; ++sy) {
        double py = (double)sy + 0.5 - pty;
        double dy = py - y;
        double dy2 = dy * dy;
        int row = (sy - poy) * pw - pox;
        int by_b = (sy & 3) << 2;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double px = ((double)sx + 0.5 - ptx) * pfx;
            double dx = px - x;
            double d = std::sqrt(dx * dx + dy2);
            if (d > r) continue;
            int32_t col;
            if (white) {
                col = r - d < 1.0 ? G[6] : white_c;
            } else if (r - d < 1.0) {
                col = G[0];
            } else {
                double l = -(dx * 0.6 + dy * 0.8) / r;
                if (has_shine && std::abs(dx - dy * 0.6 - shine) < 1.2) col = white_c;
                else if (r - d < 2.5) col = l > 0.2 ? G[6] : (l > -0.3 ? G[4] : G[3]);
                else if (in_star(px, py)) {
                    if (!in_star(px + 1.0, py) || !in_star(px - 1.0, py) || !in_star(px, py + 1.0) || !in_star(px, py - 1.0)) col = G[2];
                    else col = dx + dy < 0.0 ? G[7] : G[6];
                } else {
                    col = l > 0.4 ? G[5] : (l > -0.2 ? G[4] : G[3]);
                }
            }
            if (opaque || fd > BAYER[by_b | (sx & 3)]) C[row + sx] = col;
        }
    }
}

// =========================================================================
// Kernel 32: ui_quest_shapes(C, rb_i32, g_i32, pi32, pf64)
// mode 0 = ribbon (tails + body), mode 1 = seal
// pi32: [mode, pw, ph, pox, poy, white, white_c]
// pf64: mode 0: [ptx, pty, pfx, fd, l, tails, BH]
//       mode 1: [ptx, pty, pfx, fd, x, y, r, sx, sy]
// =========================================================================
static void kce_ui_quest_shapes(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    const int32_t *Rb = arg_pi32_const(args[1]);
    const int32_t *G = arg_pi32_const(args[2]);
    const int32_t *pi = arg_pi32_const(args[3]);
    const double *pf = arg_pf64_const(args[4]);
    int mode = pi[0], pw = pi[1], ph = pi[2], pox = pi[3], poy = pi[4];
    bool white = pi[5] != 0;
    int32_t white_c = pi[6];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    bool opaque = !(fd < 1.0);

    if (mode == 0) {
        double l = pf[4], tails = pf[5], BH = pf[6], s = pf[7];
        double drop = 6.0 * tails;
        double x0 = s * (l - 8.0);
        double x1 = s * (l + 16.0 * tails);
        double lx0 = std::min(x0, x1) - 1.0, lx1 = std::max(x0, x1) + 1.0;
        double ax = ptx + lx0 * pfx, bx = ptx + lx1 * pfx;
        int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
        int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
        int sy0 = std::max((int)std::floor(pty - BH + drop - 1.0), poy);
        int sy1 = std::min((int)std::ceil(pty + BH + drop + 1.0), poy + ph - 1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double py = (double)sy + 0.5 - pty;
            double v = py - drop;
            if (std::abs(v) > BH) continue;
            int row = (sy - poy) * pw - pox;
            int by_b = (sy & 3) << 2;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double px = ((double)sx + 0.5 - ptx) * pfx;
                double u = (px - x0) / (x1 - x0);
                if (u < 0.0 || u > 1.0) continue;
                if (u > 1.0 - (0.3 * (BH - std::abs(v))) / BH) continue;
                double e = std::min(BH - std::abs(v), (1.0 - u) * (x1 - x0) * s);
                int32_t col = (e < 1.0 || u < 0.02) ? Rb[0] : (v < -BH + 2.0 ? Rb[3] : (v < 0.0 ? Rb[2] : Rb[1]));
                if (opaque || fd > BAYER[by_b | (sx & 3)]) C[row + sx] = col;
            }
        }
    } else if (mode == 2) {
        double l = pf[4], BH = pf[6];
        double ax = ptx + (-l - 1.0) * pfx, bx = ptx + (l + 1.0) * pfx;
        int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
        int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
        int sy0 = std::max((int)std::floor(pty - BH - 1.0), poy);
        int sy1 = std::min((int)std::ceil(pty + BH + 1.0), poy + ph - 1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double v = (double)sy + 0.5 - pty;
            if (std::abs(v) > BH) continue;
            bool stitch_y = std::abs(v + BH - 2.5) < 0.5 || std::abs(v - BH + 3.5) < 0.5;
            int row = (sy - poy) * pw - pox;
            int by_b = (sy & 3) << 2;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double px = ((double)sx + 0.5 - ptx) * pfx;
                double axv = std::abs(px);
                if (axv > l) continue;
                double e = std::min(l - axv, BH - std::abs(v));
                int32_t col;
                if (e < 1.0) col = Rb[0];
                else if (v < -BH + 2.0) col = Rb[5];
                else if (v > BH - 2.0) col = Rb[1];
                else if (stitch_y && ((int)std::floor(px + 0.5) % 3) != 0 && axv < l - 3.0) col = G[3];
                else col = v < -1.0 ? Rb[4] : Rb[3];
                if (opaque || fd > BAYER[by_b | (sx & 3)]) C[row + sx] = col;
            }
        }
    } else {
        double x = pf[4], y = pf[5], r = pf[6], scx = pf[7], scy = pf[8];
        double Mx = r * 1.25 + 2.0;
        double ax = ptx + (x - Mx * scx) * pfx, bx = ptx + (x + Mx * scx) * pfx;
        int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
        int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
        int sy0 = std::max((int)std::floor(pty + y - Mx * scy), poy);
        int sy1 = std::min((int)std::ceil(pty + y + Mx * scy), poy + ph - 1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double py = (double)sy + 0.5 - pty;
            double dy = (py - y) / scy;
            double dy2 = dy * dy;
            int row = (sy - poy) * pw - pox;
            int by_b = (sy & 3) << 2;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double px = ((double)sx + 0.5 - ptx) * pfx;
                double dx = (px - x) / scx;
                double d = std::sqrt(dx * dx + dy2);
                double an = std::atan2(dy, dx);
                double edge = r * (1.0 + 0.09 * std::cos(an * 14.0));
                if (d > edge) continue;
                int32_t col;
                if (white) {
                    col = edge - d < 1.0 ? G[5] : white_c;
                } else if (edge - d < 1.0) {
                    col = G[0];
                } else {
                    double l = -(dx * 0.6 + dy * 0.8) / r;
                    if (edge - d < 3.0) col = l > 0.3 ? G[6] : (l > -0.3 ? G[5] : G[3]);
                    else if (std::abs(d - r * 0.66) < 0.5) col = l > 0.0 ? G[3] : G[2];
                    else col = l > 0.45 ? G[7] : (l > 0.1 ? G[6] : (l > -0.35 ? G[5] : G[4]));
                }
                if (opaque || fd > BAYER[by_b | (sx & 3)]) C[row + sx] = col;
            }
        }
    }
}

// =========================================================================
// Kernel 33: ui_level_up_column(C, cp_i32, strands_f64, strands_i32, pi32, pf64)
// strands_f64 (stride 6): [x, sp, per, duty, ph, end]
// strands_i32 (9): [lvl]
// pi32: [mode(0=column,1=plate), pw, ph, pox, poy, white_c]
// pf64: mode 0: [ptx, pty, pfx, fd, t, top, bot, W, a, RET, TOP]
//       mode 1: [ptx, pty, pfx, fd, rx, ry, k]
// =========================================================================
static void kce_ui_level_up_column(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 6) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    const int32_t *Cp = arg_pi32_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[4]);
    const double *pf = arg_pf64_const(args[5]);
    int mode = pi[0], pw = pi[1], ph = pi[2], pox = pi[3], poy = pi[4];
    int32_t white_c = pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];

    if (mode == 0) {
        const double *sf = arg_pf64_const(args[2]);
        const int32_t *slvl = arg_pi32_const(args[3]);
        double t = pf[4], top = pf[5], bot = pf[6], W = pf[7], a = pf[8], RET = pf[9], TOP = pf[10];
        if (a < 0.04) {
            int y = (int)std::floor(top);
            while ((double)y < bot) {
                double wr = W * 0.55 * (1.0 - 0.3 * (-(double)y / TOP));
                int x0 = (int)std::floor(-wr), x1 = (int)std::ceil(wr);
                double al = kce_clamp01(((double)y + TOP) / 20.0) * 1.5;
                for (int x = x0; x <= x1; ++x) {
                    put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, std::abs((double)x + 0.5) < wr - 1.5 ? white_c : Cp[6], al);
                }
                ++y;
            }
            return;
        }
        int y2 = (int)std::ceil(top), y_end = (int)std::ceil(bot);
        for (; y2 < y_end; ++y2) {
            double h = -(double)y2 / TOP;
            double fade = kce_clamp01(((double)y2 + TOP) / 16.0) * (t < RET ? 1.0 : kce_clamp01((bot - (double)y2) / 10.0));
            bool head = ((double)y2 - top < 3.0) && (a < 0.16);
            double wr = W * (1.0 - 0.3 * h) + 0.9 * noise2((double)y2 * 0.2, t * 12.0, 3);
            for (int s = -1; s <= 1; s += 2) {
                bool run = kce_fract((double)y2 * 0.06 + t * 3.4 + (s > 0 ? 0.5 : 0.0)) < 0.78;
                double xw = (double)s * wr;
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, xw, (double)y2, head ? white_c : (run ? Cp[6] : Cp[5]), fade * 1.4);
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, xw + (double)s, (double)y2, Cp[4], fade * (run ? 0.5 : 0.25));
                if (run) put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, xw - (double)s, (double)y2, Cp[5], fade * 1.2);
            }
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, 0.0, (double)y2, white_c, fade * 1.6);
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, -1.0, (double)y2, noise2((double)y2 * 0.3, t * 14.0, 5) > -0.2 ? white_c : Cp[6], fade * 1.3);
            if (noise2((double)y2 * 0.25, t * 9.0, 8) > 0.25) {
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, 1.0, (double)y2, Cp[6], fade * 1.2);
            }
            for (int si = 0; si < 9; ++si) {
                if (h > sf[si * 6 + 5]) continue;
                double ph_v = kce_fract(((double)y2 + t * sf[si * 6 + 1]) / sf[si * 6 + 2] + sf[si * 6 + 4]);
                double duty = sf[si * 6 + 3];
                if (ph_v > duty) continue;
                double u = ph_v / duty;
                int lvl = slvl[si];
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, sf[si * 6 + 0] * wr, (double)y2, (head || u < 0.2) ? white_c : (u < 0.65 ? Cp[7 - lvl] : Cp[6 - lvl]), 1.0);
            }
        }
    } else {
        double rx = pf[4], ry = pf[5], k = pf[6];
        double ax = ptx + (-rx) * pfx, bx = ptx + rx * pfx;
        int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
        int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
        int sy0 = std::max((int)std::floor(pty - ry), poy);
        int sy1 = std::min((int)std::ceil(pty + ry), poy + ph - 1);
        double inv_k = 1.0 / std::max(0.05, k);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double dy = ((double)sy + 0.5 - pty) / ry;
            double dy2 = dy * dy;
            int row = (sy - poy) * pw - pox;
            int by_b = (sy & 3) << 2;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double dx = (((double)sx + 0.5 - ptx) * pfx) / rx;
                double d = std::sqrt(dx * dx + dy2);
                if (d > 1.0) continue;
                double u = d * inv_k;
                int32_t col = u < 0.3 ? white_c : (u < 0.55 ? Cp[6] : (u < 0.8 ? Cp[5] : Cp[4]));
                double al = (d < 0.6 * k ? 1.0 : k * (1.0 - d) * 2.2) * fd;
                if (al >= 1.0 || al > BAYER[by_b | (sx & 3)]) C[row + sx] = col;
            }
        }
    }
}

// =========================================================================
// Kernel 34: ui_exclamation_bang(C, cp_i32, pi32, pf64)
// pi32: [pw, ph, pox, poy, white, white_c]
// pf64: [ptx, pty, pfx, fd, x, y, sx, sy, a]
// =========================================================================
static void kce_ui_exclamation_bang(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    const int32_t *Cp = arg_pi32_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    bool white = pi[4] != 0;
    int32_t white_c = pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double x = pf[4], y = pf[5], scx = pf[6], scy = pf[7], a = pf[8];
    double ca = std::cos(a), sa = std::sin(a);
    double ex = 1.0 / scx, ey = 1.0 / scy;

    auto hw = [](double V) -> double { return 2.3 + (-V - 10.0) * 0.09; };
    auto in_bar = [&](double U, double V) -> bool { return V > -24.0 && V < -9.5 && std::abs(U) < hw(V); };
    auto in_dot = [](double U, double V) -> bool { double dv = V + 3.6; return std::sqrt(U * U + dv * dv) < 3.3; };
    auto inside = [&](double U, double V) -> bool { return in_bar(U, V) || in_dot(U, V); };

    double ax = ptx + (x - 16.0) * pfx, bx = ptx + (x + 16.0) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + y - 34.0), poy);
    int sy1 = std::min((int)std::ceil(pty + y + 6.0), poy + ph - 1);
    bool opaque = !(fd < 1.0);
    for (int sy = sy0; sy <= sy1; ++sy) {
        double py = (double)sy + 0.5 - pty;
        double dy = py - y;
        int row = (sy - poy) * pw - pox;
        int by_b = (sy & 3) << 2;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double px = ((double)sx + 0.5 - ptx) * pfx;
            double dx = px - x;
            double u = (dx * ca + dy * sa) * ex;
            double v = (-dx * sa + dy * ca) * ey;
            int32_t col = 0;
            if (!inside(u, v)) {
                if (inside(u - ex, v) || inside(u + ex, v) || inside(u, v - ey) || inside(u, v + ey)) col = Cp[0];
                else continue;
            } else if (white) {
                col = white_c;
            } else if (in_dot(u, v)) {
                double du = u + 1.2, dv = v + 4.8;
                if (std::sqrt(du * du + dv * dv) < 1.2) col = white_c;
                else {
                    double uv = u + v + 3.6;
                    col = uv < -0.5 ? Cp[6] : (uv < 1.5 ? Cp[5] : Cp[4]);
                }
            } else {
                double w = hw(v);
                double q = (u + w) / (2.0 * w);
                if (q < 0.28) col = v < -20.0 ? white_c : Cp[7];
                else if (q > 0.74) col = Cp[4];
                else col = v < -18.0 ? Cp[6] : Cp[5];
            }
            if (opaque || fd > BAYER[by_b | (sx & 3)]) C[row + sx] = col;
        }
    }
}

// =========================================================================
// Kernel 35: ui_health_bar(C, pal, pi32, pf64)
// pi32: [pw, ph, pox, poy, white, white_c, pale, empty_top, empty_low]
// pf64: [ptx, pty, pfx, fd, bx, by, bw, bh, val, ghost]
// =========================================================================
static void kce_ui_health_bar(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    const int32_t *PAL = arg_pi32_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    bool white = pi[4] != 0;
    int32_t white_c = pi[5], pale = pi[6], empty_top = pi[7], empty_low = pi[8];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double bx = pf[4], by = pf[5], bw = pf[6], bh = pf[7], val = pf[8], ghost = pf[9];
    double ax = ptx + bx * pfx, bxx = ptx + (bx + bw) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bxx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bxx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + by), poy);
    int sy1 = std::min((int)std::ceil(pty + by + bh), poy + ph - 1);
    bool opaque = !(fd < 1.0);
    for (int sy = sy0; sy <= sy1; ++sy) {
        double v = (double)sy + 0.5 - pty - by;
        int32_t c_val = v < 1.0 ? PAL[6] : (v < 2.0 ? PAL[5] : (v < 5.0 ? PAL[4] : (v < 7.0 ? PAL[3] : PAL[2])));
        int32_t c_gh = white ? white_c : (v < 1.0 ? white_c : (v < 6.0 ? pale : PAL[5]));
        int32_t c_emp = v < 1.0 ? empty_top : empty_low;
        int row = (sy - poy) * pw - pox;
        int by_b = (sy & 3) << 2;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double u = (((double)sx + 0.5 - ptx) * pfx - bx) / bw;
            int32_t col = u < val ? c_val : (u < ghost ? c_gh : c_emp);
            if (opaque || fd > BAYER[by_b | (sx & 3)]) C[row + sx] = col;
        }
    }
}

// =========================================================================
// Kernel 36: ui_coin(C, cp_i32, pi32, pf64)
// pi32: [pw, ph, pox, poy, white, white_c]
// pf64: [ptx, pty, pfx, fd, x, y, r, w]
// =========================================================================
static void kce_ui_coin(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    const int32_t *Cp = arg_pi32_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    bool white = pi[4] != 0;
    int32_t white_c = pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double x = pf[4], y = pf[5], r = pf[6], w = pf[7];
    double rx = std::max(0.7, r * w), ry = r;
    double ax = ptx + (x - rx - 1.0) * pfx, bx = ptx + (x + rx + 1.0) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + y - ry - 1.0), poy);
    int sy1 = std::min((int)std::ceil(pty + y + ry + 1.0), poy + ph - 1);
    double mr = std::min(rx * 1.6, ry);
    bool opaque = !(fd < 1.0);
    for (int sy = sy0; sy <= sy1; ++sy) {
        double py = (double)sy + 0.5 - pty;
        double v = (py - y) / ry;
        double v2 = v * v;
        int row = (sy - poy) * pw - pox;
        int by_b = (sy & 3) << 2;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double px = ((double)sx + 0.5 - ptx) * pfx;
            double u = (px - x) / rx;
            double d = std::sqrt(u * u + v2);
            if (d > 1.0) continue;
            double e = (1.0 - d) * mr;
            int32_t col;
            if (white) col = e < 1.0 ? Cp[6] : white_c;
            else if (e < 1.0) col = Cp[1];
            else if (rx < 2.0) col = v < -0.2 ? Cp[6] : (v < 0.4 ? Cp[4] : Cp[3]);
            else if (e < 2.0) col = u + v < -0.2 ? Cp[6] : Cp[3];
            else if (std::abs(px - x) < 0.55 && std::abs(v) < 0.5) col = Cp[3];
            else if (px - x >= 0.55 && px - x < 1.55 && std::abs(v) < 0.5) col = Cp[7];
            else {
                double l = -(u * 0.6 + v * 0.8);
                col = l > 0.4 ? Cp[7] : (l > 0.05 ? Cp[6] : (l > -0.35 ? Cp[5] : Cp[4]));
            }
            if (opaque || fd > BAYER[by_b | (sx & 3)]) C[row + sx] = col;
        }
    }
}

// =========================================================================
// Kernel 37: ui_heart_lost(C, cp_i32, pi32, pf64)
// mode 0 = socket, mode 1 = draw_part
// pi32: [mode, pw, ph, pox, poy, side, white, white_c, sock0, sock1, sock2]
// pf64: [ptx, pty, pfx, fd, x, y, a, crack_k, alpha]
// =========================================================================
static void kce_ui_heart_lost(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    const int32_t *Cp = arg_pi32_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);
    int mode = pi[0], pw = pi[1], ph = pi[2], pox = pi[3], poy = pi[4];
    int side = pi[5];
    bool white = pi[6] != 0;
    int32_t white_c = pi[7], sock0 = pi[8], sock1 = pi[9], sock2 = pi[10];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double x = pf[4], y = pf[5], a = pf[6], crack_k = pf[7], alpha = pf[8];

    static const char *HMASK[16] = {
        "....xxxx...xxxx....",
        "..xxxxxxx.xxxxxxx..",
        ".xxxxxxxxxxxxxxxxx.",
        "xxxxxxxxxxxxxxxxxxx",
        "xxxxxxxxxxxxxxxxxxx",
        "xxxxxxxxxxxxxxxxxxx",
        "xxxxxxxxxxxxxxxxxxx",
        ".xxxxxxxxxxxxxxxxx.",
        "..xxxxxxxxxxxxxxx..",
        "...xxxxxxxxxxxxx...",
        "....xxxxxxxxxxx....",
        ".....xxxxxxxxx.....",
        "......xxxxxxx......",
        ".......xxxxx.......",
        "........xxx........",
        ".........x.........",
    };
    static const int CRACK_X[16] = {9, 9, 10, 9, 8, 8, 9, 10, 10, 9, 8, 9, 9, 10, 9, 9};
    auto in_mask = [&](int i, int j) -> bool {
        return i >= 0 && j >= 0 && i < 19 && j < 16 && HMASK[j][i] == 'x';
    };
    auto own = [&](int i, int j) -> bool {
        if (!in_mask(i, j)) return false;
        if (side == 0) return true;
        return side < 0 ? (i < CRACK_X[j]) : (i >= CRACK_X[j]);
    };

    double al = alpha * fd;
    bool opaque = !(al < 1.0);
    if (mode == 0) {
        double ax = ptx + (-12.0) * pfx, bx = ptx + 12.0 * pfx;
        int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
        int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
        int sy0 = std::max((int)std::floor(pty - 10.0), poy);
        int sy1 = std::min((int)std::ceil(pty + 10.0), poy + ph - 1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            int j = (int)std::floor(((double)sy + 0.5 - pty) + 8.0);
            int row = (sy - poy) * pw - pox;
            int by_b = (sy & 3) << 2;
            for (int sx = sx0; sx <= sx1; ++sx) {
                int i = (int)std::floor((((double)sx + 0.5 - ptx) * pfx) + 9.5);
                if (!in_mask(i, j)) continue;
                bool edge = !in_mask(i - 1, j) || !in_mask(i + 1, j) || !in_mask(i, j - 1) || !in_mask(i, j + 1);
                int32_t col = edge ? sock2 : (j < 3 ? sock1 : sock0);
                if (opaque || al > BAYER[by_b | (sx & 3)]) C[row + sx] = col;
            }
        }
    } else {
        double ca = std::cos(a), sa = std::sin(a);
        double px0 = side < 0 ? -4.5 : (side > 0 ? 4.5 : 0.0);
        double ax = ptx + (x - 13.0) * pfx, bx = ptx + (x + 13.0) * pfx;
        int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
        int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
        int sy0 = std::max((int)std::floor(pty + y - 13.0), poy);
        int sy1 = std::min((int)std::ceil(pty + y + 13.0), poy + ph - 1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double dy = (double)sy + 0.5 - pty - y;
            int row = (sy - poy) * pw - pox;
            int by_b = (sy & 3) << 2;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double dx = ((double)sx + 0.5 - ptx) * pfx - x;
                double lx = dx * ca + dy * sa + px0;
                double ly = -dx * sa + dy * ca;
                int i = (int)std::floor(lx + 9.5);
                int j = (int)std::floor(ly + 8.0);
                if (!own(i, j)) continue;
                bool edge = !own(i - 1, j) || !own(i + 1, j) || !own(i, j - 1) || !own(i, j + 1);
                int32_t col;
                if (white) col = edge ? Cp[6] : white_c;
                else if (edge) col = Cp[0];
                else if (side == 0 && ((double)j / 16.0) < crack_k && i == CRACK_X[j]) col = Cp[0];
                else if (side == 0 && ((double)j / 16.0) < crack_k && i == CRACK_X[j] - 1) col = Cp[6];
                else {
                    double u = ((double)i - 9.0) / 9.5, v = ((double)j - 7.0) / 8.0;
                    if ((i == 3 || i == 4) && (j == 2 || j == 3) && !(i == 4 && j == 3)) col = white_c;
                    else if (i >= 2 && i <= 5 && j >= 2 && j <= 5 && u + v < -0.75) col = Cp[5];
                    else {
                        double l = -(u * 0.55 + v * 0.65);
                        col = l > 0.25 ? Cp[4] : (l > -0.3 ? Cp[3] : (l > -0.6 ? Cp[2] : Cp[1]));
                    }
                }
                if (opaque || al > BAYER[by_b | (sx & 3)]) C[row + sx] = col;
            }
        }
    }
}

// =========================================================================
// Kernel 38: ui_countdown_timer(C, pal, pi32, pf64)
// Draws timer outer ring + burning arc in ui/countdown.gd
// pi32: [pw, ph, pox, poy, flash, white_c]
// pf64: [ptx, pty, pfx, fd, x, y, rad, f, top, head]
// =========================================================================
static void kce_ui_countdown_timer(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    const int32_t *PAL = arg_pi32_const(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    bool flash = pi[4] != 0;
    int32_t white_c = pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double cx = pf[4], cy = pf[5], rad = pf[6], f = pf[7], top = pf[8], head = pf[9];
    bool opaque = !(fd < 1.0);
    constexpr double TAU_D = 6.28318530717958647692;

    // 1) Ring: r = rad+4, wd = 8
    {
        double r = rad + 4.0, r0 = std::max(0.0, r - 8.0);
        double rr = r * r, r02 = r0 * r0, denom = (r != r0) ? (r - r0) : 1.0;
        double ax = ptx + (cx - r) * pfx, bx = ptx + (cx + r) * pfx;
        int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
        int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
        int sy0 = std::max((int)std::floor(pty + cy - r), poy);
        int sy1 = std::min((int)std::ceil(pty + cy + r), poy + ph - 1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double dy = (double)sy + 0.5 - pty - cy;
            double dy2 = dy * dy;
            if (dy2 > rr) continue;
            int row = (sy - poy) * pw - pox;
            int by_b = (sy & 3) << 2;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double dx = ((double)sx + 0.5 - ptx) * pfx - cx;
                double d2 = dx * dx + dy2;
                if (d2 > rr || d2 < r02) continue;
                double v = (std::sqrt(d2) - r0) / denom;
                int32_t col = (v < 0.13 || v > 0.87) ? PAL[0] : PAL[1];
                if (opaque || fd > BAYER[by_b | (sx & 3)]) C[row + sx] = col;
            }
        }
    }
    // 2) Arc: r = rad+2, wd = 5, a0 = head, a1 = top + TAU
    if (f > 0.002) {
        double r = rad + 2.0, wd = 5.0, rr = r * r, rmin = r - wd;
        double a0 = head, span = (top + TAU_D) - head;
        double ax = ptx + (cx - r) * pfx, bx = ptx + (cx + r) * pfx;
        int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
        int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
        int sy0 = std::max((int)std::floor(pty + cy - r), poy);
        int sy1 = std::min((int)std::ceil(pty + cy + r), poy + ph - 1);
        for (int sy = sy0; sy <= sy1; ++sy) {
            double dy = (double)sy + 0.5 - pty - cy;
            double dy2 = dy * dy;
            if (dy2 > rr) continue;
            int row = (sy - poy) * pw - pox;
            int by_b = (sy & 3) << 2;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double dx = ((double)sx + 0.5 - ptx) * pfx - cx;
                double d2 = dx * dx + dy2;
                if (d2 > rr) continue;
                double d = std::sqrt(d2);
                if (d > r || d < rmin) continue;
                double ang = std::atan2(dy, dx) - a0;
                ang -= std::floor(ang / TAU_D) * TAU_D;
                if (ang > span) continue;
                double u = ang / span;
                double v = (d - rmin) / wd;
                double dd = u * TAU_D * f;
                int32_t col;
                if (flash || dd < 0.1) col = white_c;
                else if (dd < 0.32) col = v > 0.5 ? white_c : PAL[6];
                else col = v > 0.75 ? PAL[6] : (v > 0.4 ? PAL[5] : (v > 0.15 ? PAL[4] : PAL[3]));
                if (opaque || fd > BAYER[by_b | (sx & 3)]) C[row + sx] = col;
            }
        }
    }
}

static inline void kce_puff_one(
    int32_t *cbuf, int32_t *lbuf, int32_t *lx0, int32_t *lx1,
    const int32_t *FR, int n, const int32_t *SM, int m,
    int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double fd, double lk,
    double x, double y, double r, double fire, double glow, double a, double z, int dark, int style,
    int &ly_min, int &ly_max
) {
    if (r < 0.7 || a <= 0.01) return;
    int back = z < -0.35 ? 1 : 0;
    int bd = back + dark;
    double rim = 1.0 - std::min(0.35, 1.6 / r);
    double seam = 1.0 - std::min(0.3, 1.3 / r);
    double soft = 0.55 + 0.4 * (1.0 - std::min(1.0, a));
    double ax = ptx + (x - r) * pfx, bx = ptx + (x + r) * pfx;
    int sx0 = std::max(pox, (int)std::floor(std::min(ax, bx)));
    int sx1 = std::min(pox + pw - 1, (int)std::ceil(std::max(ax, bx)));
    int sy0 = std::max(poy, (int)std::floor(pty + y - r));
    int sy1 = std::min(poy + ph - 1, (int)std::ceil(pty + y + r));
    if (sx0 > sx1 || sy0 > sy1) return;
    double cx = ptx + x * pfx;
    double inv_r = 1.0 / r;
    int32_t sm0 = SM[std::min(m - 1, 0 + bd)];
    int32_t sm1 = SM[std::min(m - 1, 1 + bd)];
    int32_t sm2 = SM[std::min(m - 1, 2 + bd)];
    int32_t sm3 = SM[std::min(m - 1, 3 + bd)];
    int32_t sm4 = SM[std::min(m - 1, 4 + bd)];
    bool has_fire = fire > 0.0;
    bool has_glow = glow > 0.0;
    int32_t fr4 = 0, fr5 = 0, fr6 = 0, fr7 = 0;
    int32_t sm3_g6 = 0, sm4_g6 = 0, sm3_g7 = 0, sm4_g7 = 0;
    if (has_glow && n >= 8) {
        fr4 = FR[4]; fr5 = FR[5]; fr6 = FR[6]; fr7 = FR[7];
        sm3_g6 = color_mix((uint32_t)sm3, (uint32_t)fr6, 0.6);
        sm4_g6 = color_mix((uint32_t)sm4, (uint32_t)fr6, 0.6);
        sm3_g7 = color_mix((uint32_t)sm3, (uint32_t)fr7, 0.45);
        sm4_g7 = color_mix((uint32_t)sm4, (uint32_t)fr7, 0.45);
    }
    double a_solid = a * fd;
    double a_rim = a * soft * fd;
    for (int sy = sy0; sy <= sy1; ++sy) {
        double ly = (double)sy + 0.5 - pty;
        double dy = (ly - y) * inv_r;
        double dy2 = dy * dy;
        if (dy2 >= 1.0) continue;
        double hw = r * std::sqrt(1.0 - dy2);
        int ex0 = std::max(sx0, (int)std::floor(cx - hw - 0.5));
        int ex1 = std::min(sx1, (int)std::ceil(cx + hw));
        int ry0 = sy - poy;
        int row = ry0 * pw - pox;
        int rmin = pw, rmax = -1;
        for (int sx = ex0; sx <= ex1; ++sx) {
            double dx = (((double)sx + 0.5 - ptx) * pfx - x) * inv_r;
            double d2 = dx * dx + dy2;
            if (d2 > 1.0) continue;
            double d = std::sqrt(d2);
            double nz = std::sqrt(1.0 - d2);
            double sky = -0.5 * dx - 0.66 * dy + 0.56 * nz;
            double v = has_fire ? (fire * (1.32 - 0.78 * d) + 0.14 * sky * fire) : 0.0;
            uint32_t c = 0u;
            double kk = 0.0;
            bool solid = false;
            if (v > 0.44) {
                int i = std::min(n - 3, std::max(0, (int)std::floor((1.3 - v) * (double)(n - 1) * 0.78)));
                if (d > seam) i = std::min(6, std::max(4, i + 2));
                else if (d > seam - 0.22) i = std::min(n - 3, i + 1);
                c = (uint32_t)FR[i];
                kk = 0.05 * fire;
                solid = true;
            } else if (style != 0) {
                double lam = -0.42 * dx - 0.78 * dy + 0.46 * nz;
                if (lam > 0.66 && d > 0.4) c = (uint32_t)sm0;
                else if (lam > 0.16) c = (uint32_t)sm1;
                else if (lam > -0.3) c = (uint32_t)sm2;
                else {
                    bool deep = lam < -0.64;
                    c = (uint32_t)(deep ? sm4 : sm3);
                    if (has_glow) {
                        double g = glow * (0.6 + 0.4 * dy);
                        if (g > 0.55) { c = (uint32_t)(g > 0.8 ? fr5 : fr6); kk = 0.08 * g; }
                        else if (g > 0.34) c = (uint32_t)(deep ? sm4_g6 : sm3_g6);
                        else if (g > 0.16) c = (uint32_t)(deep ? sm4_g7 : sm3_g7);
                    }
                }
            } else {
                double g = has_glow ? (glow * (0.82 * dy + 0.3 * nz)) : 0.0;
                if (g > 0.45) { c = (uint32_t)(g > 0.66 ? fr4 : fr5); kk = 0.1 * glow; }
                else if (g > 0.3) c = (uint32_t)fr6;
                else if (g > 0.2) c = (uint32_t)fr7;
                else {
                    double s = sky * 0.5 + 0.5;
                    c = (uint32_t)(s > 0.8 ? sm0 : (s > 0.62 ? sm1 : (s > 0.42 ? sm2 : (s > 0.22 ? sm3 : sm4))));
                }
            }
            double aa = (solid || d <= rim) ? a_solid : a_rim;
            int idx = row + sx;
            if (c != 0u && aa > 0.004) {
                int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (c & 0xFFFFFFu));
                blend_px_inline(cbuf, idx, c, (double)((c >> 16) & 255u), (double)((c >> 8) & 255u), (double)(c & 255u), aa, 1.0 - aa, emp);
            }
            if (kk > 0.0) {
                double k2 = kk * lk;
                if (k2 > 0.004) {
                    add_light_px(lbuf, idx, (double)(c & 255u), (double)((c >> 8) & 255u), (double)((c >> 16) & 255u), k2, false);
                    int rxv = sx - pox;
                    if (rxv < rmin) rmin = rxv;
                    if (rxv > rmax) rmax = rxv;
                }
            }
        }
        if (rmin <= rmax) {
            if (rmin < lx0[ry0]) lx0[ry0] = rmin;
            if (rmax > lx1[ry0]) lx1[ry0] = rmax;
            if (ry0 < ly_min) ly_min = ry0;
            if (ry0 > ly_max) ly_max = ry0;
        }
    }
}

// =========================================================================
// Kernel 39: explosions_plume_draw(C, L, lx0, lx1, lobes_f64, fr_i32, sm_i32, pi32, pf64) -> span
// lobes_f64 (stride 9): [th, ph, j, s, h, dx, dy, f, gv]
// pi32: [n_lobes, n_fr, n_sm, pw, ph, pox, poy, style, inner, hollow, z_mode(0=all,-1=back,1=front)]
// pf64: [ptx, pty, pfx, fd, lk, t, roll, sx, sy, tube, ring, g, heat, cool, under, tilt, squash, swell, fade0, fade1, glow_o, spread]
// =========================================================================
static void kce_explosions_plume_draw(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 9) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *pi = arg_pi32_const(args[7]);
    int nl = pi[0], n_fr = pi[1], n_sm = pi[2], pw = pi[3], ph = pi[4], pox = pi[5], poy = pi[6];
    int style = pi[7];
    bool inner = pi[8] != 0, hollow = pi[9] != 0;
    int z_mode = pi[10];
    if (nl <= 0 || n_fr < 5 || n_sm < 1) { ret_int(r_ret, -1); return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *lb = arg_pf64_const(args[4]);
    const int32_t *FR = arg_pi32_const(args[5]);
    const int32_t *SM = arg_pi32_const(args[6]);
    const double *pf = arg_pf64_const(args[8]);
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], roll = pf[6], Sx = pf[7], Sy = pf[8], Stube = pf[9], Sring = pf[10], Sg = pf[11];
    double o_heat = pf[12], o_cool = pf[13], o_under = pf[14], o_tilt = pf[15], o_squash = pf[16];
    double o_swell = pf[17], fade0 = pf[18], fade1 = pf[19], o_glow = pf[20], o_spread = pf[21];

    double base = o_heat - o_cool * t;
    double span = Sring + Stube;
    if (span == 0.0) span = 1.0;

    struct LobeItem {
        double x, y, z, up, heat, fade, r, d, c, gv;
        int idx;
    };
    std::vector<LobeItem> list;
    list.reserve((size_t)nl);
    for (int i = 0; i < nl; ++i) {
        const double *q = lb + i * 9;
        double qf = q[7];
        double fade = 1.0 - kce_smooth(fade0 + qf, fade1 + qf * 0.5, t);
        if (fade <= 0.0) continue;
        double loose = std::pow(kce_smooth(fade0 - 1.8 + qf, fade1, t), 1.5) * o_spread;
        double th = q[0] - roll;
        double rt = Stube * (1.0 + q[2]);
        double cth = std::cos(th), sth = std::sin(th);
        double rho = Sring + rt * cth;
        double X = rho * std::cos(q[1]);
        double Z = rho * std::sin(q[1]);
        double heat = base + q[4] - 0.18 * std::max(0.0, cth) * kce_clamp01(t * 2.0) + o_under * std::max(0.0, -sth) * kce_clamp01(base + 0.6);
        double r = q[3] * (0.5 + 0.5 * Sg) * (1.0 + o_swell * kce_clamp01(1.0 - heat)) * (1.0 + 0.35 * (1.0 - fade));
        LobeItem it;
        it.x = Sx + X + q[5] * loose;
        it.y = Sy - rt * sth * o_squash + Z * o_tilt + q[6] * loose;
        it.z = Z / span;
        it.up = sth;
        it.heat = heat;
        it.fade = fade;
        it.r = r;
        it.d = std::sqrt(X * X + Z * Z) / span;
        it.c = 1.0 - std::min(1.0, std::abs(X) / span);
        it.gv = q[8];
        it.idx = i;
        list.push_back(it);
    }
    std::sort(list.begin(), list.end(), [](const LobeItem &a, const LobeItem &b) {
        return a.z != b.z ? (a.z < b.z) : (a.idx < b.idx);
    });

    double age = kce_clamp01(t / fade1);
    double E = kce_clamp01((o_heat - o_cool * t + 1.0) / 1.1);
    double reach = 0.3 + 1.15 * E;
    int dark_age = age > 0.72 ? 1 : 0;
    int ly_min = ph, ly_max = -1;

    for (const auto &e : list) {
        if (z_mode < 0 && e.z >= 0.0) continue;
        if (z_mode > 0 && e.z < 0.0) continue;
        double fire = kce_clamp01((e.heat - 0.2) / 0.75);
        double glow;
        if (inner) {
            glow = E * kce_clamp01((reach - e.d) / 0.45) * (0.45 + 0.55 * std::max(0.0, -e.up)) * e.gv * o_glow;
        } else {
            glow = kce_clamp01((base + 0.45) / 0.85) * o_glow * (0.4 + 0.35 * std::max(0.0, -e.up) + 0.4 * e.c) * e.gv;
        }
        int dark = dark_age + ((hollow && e.up < -0.35) ? 1 : 0);
        kce_puff_one(C, L, lx0, lx1, FR, n_fr, SM, n_sm, pw, ph, pox, poy, ptx, pty, pfx, fd, lk,
            e.x, e.y, e.r, fire, glow, e.fade * (0.82 + 0.18 * fire), e.z, dark, style, ly_min, ly_max);
        if (fire > 0.25) {
            sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, e.x, e.y, e.r * 1.25 + 2.0, FR[2], 0.07 * fire, ly_min, ly_max);
        }
    }
    if (z_mode >= 0) {
        double hh = kce_clamp01(o_heat - o_cool * t + 0.3);
        if (hh > 0.0) {
            sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, Sx, Sy, span * 1.8 + 14.0, FR[3], 0.32 * hh * o_glow, ly_min, ly_max);
        }
        if (inner && E > 0.05) {
            sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, Sx, Sy + Stube * 0.3, span * (0.5 + 0.7 * E) + 8.0, FR[4], 0.22 * E * E, ly_min, ly_max);
        }
    }
    ret_int(r_ret, kce_pack_span(ly_min, ly_max));
}

// =========================================================================
// Kernel 40: explosions_column_draw(C, L, lx0, lx1, lobes_f64, fr_i32, sm_i32, pi32, pf64) -> span
// lobes_f64 (stride 5): [y, x, s, ph, a]
// pi32: [n_lobes, n_fr, n_sm, pw, ph, pox, poy, style]
// pf64: [ptx, pty, pfx, fd, lk, t, top, o_w, o_foot, o_sway, fire, glow]
// =========================================================================
static void kce_explosions_column_draw(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 9) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *pi = arg_pi32_const(args[7]);
    int nl = pi[0], n_fr = pi[1], n_sm = pi[2], pw = pi[3], ph = pi[4], pox = pi[5], poy = pi[6], style = pi[7];
    if (nl <= 0 || n_fr < 5 || n_sm < 1) { ret_int(r_ret, -1); return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *lb = arg_pf64_const(args[4]);
    const int32_t *FR = arg_pi32_const(args[5]);
    const int32_t *SM = arg_pi32_const(args[6]);
    const double *pf = arg_pf64_const(args[8]);
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], top = pf[6], o_w = pf[7], o_foot = pf[8], o_sway = pf[9], fire = pf[10], glow = pf[11];

    std::vector<int> ord((size_t)nl);
    for (int i = 0; i < nl; ++i) ord[i] = i;
    std::sort(ord.begin(), ord.end(), [&](int a, int b) {
        double ya = lb[a * 5], yb = lb[b * 5];
        return ya != yb ? (ya < yb) : (a < b);
    });

    double L_val = std::max(10.0, -top);
    int ly_min = ph, ly_max = -1;
    for (int idx : ord) {
        const double *b = lb + idx * 5;
        double by = b[0], bx = b[1], bs = b[2], bph = b[3], ba = b[4];
        double u = kce_clamp01(-by / L_val);
        double omu = 1.0 - u;
        double foot = omu * omu * omu * omu;
        double w = o_w + o_foot * foot;
        double x = bx * w * 0.45 + std::sin(t * 1.7 + bph + u * 3.0) * o_sway * u;
        double r = bs * (0.75 + 0.5 * foot + 0.35 * u) * std::min(1.0, ba * 1.5);
        double end_v = 1.0 - kce_smooth(0.85, 1.0, u);
        kce_puff_one(C, L, lx0, lx1, FR, n_fr, SM, n_sm, pw, ph, pox, poy, ptx, pty, pfx, fd, lk,
            x, by - r * 0.3 * foot, r, kce_clamp01(fire * (1.1 - u * 0.9)), glow * kce_smooth(0.55, 1.0, u),
            std::min(1.0, ba) * end_v * 0.9, 0.0, u > 0.5 ? 0 : 1, style, ly_min, ly_max);
    }
    ret_int(r_ret, kce_pack_span(ly_min, ly_max));
}

// =========================================================================
// Kernel 41: explosions_nuke_skirt(C, veil_f64, skirt_f64, pi32, pf64)
// veil_f64 (stride 6): [a, s, w, e, dx, dy]
// skirt_f64 (stride 7): [ph, v, s, w, e, dx, dy]
// pi32: [n_veil, n_skirt, pw, ph, pox, poy, back, white_c]
// pf64: [ptx, pty, pfx, fd, u, Sy, Stube, Sring]
// =========================================================================
static void kce_explosions_nuke_skirt(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *pi = arg_pi32_const(args[3]);
    int nv = pi[0], ns = pi[1], pw = pi[2], ph = pi[3], pox = pi[4], poy = pi[5];
    bool back = pi[6] != 0;
    int32_t white_c = pi[7];
    int32_t *C = arg_pi32(args[0]);
    const double *pf = arg_pf64_const(args[4]);
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double u = pf[4], Sy = pf[5], Stube = pf[6], Sring = pf[7];
    if (u <= 0.0 || u >= 1.0) return;
    double a = std::min(1.0, u / 0.06) * std::pow(1.0 - u, 1.5) * 0.6;
    double cap_r = (Sring + Stube) * 1.1;
    double y0 = Sy + Stube * 0.3;
    double y1 = Sy * 0.55;
    if (!back && nv > 0) {
        const double *vl = arg_pf64_const(args[1]);
        for (int i = 0; i < nv; ++i) {
            const double *q = vl + i * 6;
            double ev = u * u * q[3];
            double R = cap_r * q[2] * (1.0 + ev * 0.2);
            sp_disc_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd,
                std::cos(q[0]) * R + q[4] * ev * 10.0,
                Sy + std::sin(q[0]) * (Stube * 1.15 + 6.0) * q[2] + q[5] * ev * 8.0,
                q[1] * (1.0 - 0.5 * u), white_c, a * 0.38);
        }
    }
    if (ns > 0) {
        const double *sk = arg_pf64_const(args[2]);
        double amul = back ? 0.3 : 0.55;
        for (int i = 0; i < ns; ++i) {
            const double *q = sk + i * 7;
            double z = std::sin(q[0]);
            if ((z < 0.0) != back) continue;
            double pv = std::pow(q[1], 0.6);
            double R = (cap_r * 0.82 + (13.0 - cap_r * 0.82) * pv) * q[3];
            double ev = u * u * q[4];
            double x = std::cos(q[0]) * R * (1.0 + ev * 0.25) + q[5] * ev * 10.0;
            double y = (y0 + (y1 - y0) * q[1]) + z * R * 0.18 + q[6] * ev * 8.0;
            sp_disc_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, q[2] * (1.0 - 0.55 * u), white_c, a * amul * (1.0 - q[1] * 0.3));
        }
    }
    if (u < 0.7) {
        constexpr double TAU_D = 6.28318530717958647692;
        double R = 13.0 * 1.25;
        double kk = (1.0 - u / 0.7) * (back ? 0.6 : 1.0);
        for (int i = 0; i < 64; ++i) {
            double g = ((double)i / 64.0) * TAU_D;
            double z = std::sin(g);
            if ((z < 0.0) != back) continue;
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, std::cos(g) * R * (1.0 + u * 0.6), y1 + 2.0 + z * R * 0.22, white_c, kk);
        }
    }
}

// =========================================================================
// Kernel 42: explosions_ring_clipped(C, pi32, pf64)
// mode 0: big-explosion (sin(a) > 0 ? 0 : min(1, (1-u)*1.6))
// mode 1: nuke (cy+sin(a)*r > 0 || abs(cos(a)*r) > OX-3 || cy+sin(a)*r < 3-OY ? 0 : 1.1-u)
// pi32: [mode, pw, ph, pox, poy, col]
// pf64: [ptx, pty, pfx, fd, cx, cy, r, wd, u, OX, OY]
// =========================================================================
static void kce_explosions_ring_clipped(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 3) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    const int32_t *pi = arg_pi32_const(args[1]);
    const double *pf = arg_pf64_const(args[2]);
    int mode = pi[0], pw = pi[1], ph = pi[2], pox = pi[3], poy = pi[4];
    int32_t col = pi[5];
    if (col == 0) return;
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double cx = pf[4], cy = pf[5], r = pf[6], wd = pf[7], u = pf[8], OX = pf[9], OY = pf[10];
    double r0 = std::max(0.0, r - wd);
    double rr = r * r, r02 = r0 * r0;
    double scx = ptx + cx * pfx;
    double ax = ptx + (cx - r) * pfx, bx = ptx + (cx + r) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + cy - r), poy);
    int sy1 = std::min((int)std::ceil(pty + cy + r), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) return;
    double al_const = (mode == 0 ? std::min(1.0, (1.0 - u) * 1.6) : (1.1 - u)) * fd;
    for (int sy = sy0; sy <= sy1; ++sy) {
        double dy = (double)sy + 0.5 - pty - cy;
        double dy2 = dy * dy;
        if (dy2 > rr) continue;
        double hw = std::sqrt(rr - dy2);
        int ex0 = std::max(sx0, (int)std::floor(scx - hw - 1.0));
        int ex1 = std::min(sx1, (int)std::ceil(scx + hw + 1.0));
        int row = (sy - poy) * pw - pox;
        int by_b = (sy & 3) << 2;
        bool has_hole = dy2 < r02;
        int ix0 = 0, ix1 = -1;
        if (has_hole) {
            double iw = std::sqrt(r02 - dy2);
            ix0 = (int)std::ceil(scx - iw + 1.0);
            ix1 = (int)std::floor(scx + iw - 1.0);
        }
        for (int sx = ex0; sx <= ex1; ++sx) {
            if (has_hole && sx >= ix0 && sx <= ix1) continue;
            double dx = ((double)sx + 0.5 - ptx) * pfx - cx;
            double d2 = dx * dx + dy2;
            if (d2 > rr || d2 < r02) continue;
            double ang = std::atan2(dy, dx);
            double sa = std::sin(ang);
            if (mode == 0) {
                if (sa > 0.0) continue;
            } else {
                double py_r = cy + sa * r;
                if (py_r > 0.0 || std::abs(std::cos(ang) * r) > OX - 3.0 || py_r < 3.0 - OY) continue;
            }
            if (al_const >= 1.0 || al_const > BAYER[by_b | (sx & 3)]) C[row + sx] = col;
        }
    }
}

// =========================================================================
// Kernel 43: transitions_pixel_dissolve_layout(bx, by, bs, btin, btout, bglint, bgx, bgy, bspin, bL, seed) -> n_blocks
// Buffers must have size >= 2304 (16*9*16)
// =========================================================================
static void kce_transitions_pixel_dissolve_layout(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 11) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    double *bx = arg_pf64(args[0]);
    double *by = arg_pf64(args[1]);
    double *bs = arg_pf64(args[2]);
    double *btin = arg_pf64(args[3]);
    double *btout = arg_pf64(args[4]);
    int32_t *bglint = arg_pi32(args[5]);
    double *bgx = arg_pf64(args[6]);
    double *bgy = arg_pf64(args[7]);
    double *bspin = arg_pf64(args[8]);
    double *bL = arg_pf64(args[9]);
    int64_t seed = arg_int(args[10]);

    int nb = 0;
    for (int cy = 0; cy < 9; ++cy) {
        for (int cx = 0; cx < 16; ++cx) {
            double h = h3(cx, cy, seed);
            int n = h < 0.32 ? 1 : (h < 0.74 ? 2 : 4);
            double s = 20.0 / (double)n;
            for (int j = 0; j < n; ++j) {
                for (int i = 0; i < n; ++i) {
                    bx[nb] = (double)cx * 20.0 + (double)i * s;
                    by[nb] = (double)cy * 20.0 + (double)j * s;
                    bs[nb] = s;
                    ++nb;
                }
            }
        }
    }
    auto fbm3 = [](double x, double y, int64_t sd) -> double {
        double s = 0.0, a = 0.5, norm = 0.0;
        for (int o = 0; o < 3; ++o) {
            s += noise2(x, y, sd + (int64_t)o * 101) * a;
            norm += a;
            x *= 2.03;
            y *= 2.03;
            a *= 0.5;
        }
        return s / norm;
    };
    std::vector<double> ki_v(nb), ko_v(nb);
    std::vector<int> oi(nb), oo(nb);
    for (int i = 0; i < nb; ++i) {
        double fx = (bx[i] + bs[i] * 0.5) / 64.0;
        double fy = (by[i] + bs[i] * 0.5) / 64.0;
        int64_t ix = (int64_t)bx[i], iy = (int64_t)by[i];
        double s = bs[i];
        ki_v[i] = fbm3(fx, fy, seed) + 0.22 * h3(ix, iy, seed + 1) + (s == 20.0 ? 0.12 : (s == 5.0 ? -0.08 : 0.0));
        ko_v[i] = fbm3(fx, fy, seed + 7) + 0.22 * h3(ix, iy, seed + 2) + (s == 20.0 ? -0.14 : (s == 5.0 ? 0.1 : 0.0));
        oi[i] = i;
        oo[i] = i;
    }
    std::sort(oi.begin(), oi.end(), [&](int a, int b) { return ki_v[a] != ki_v[b] ? (ki_v[a] < ki_v[b]) : (a < b); });
    std::sort(oo.begin(), oo.end(), [&](int a, int b) { return ko_v[a] != ko_v[b] ? (ko_v[a] < ko_v[b]) : (a < b); });
    double inv_m1 = 1.0 / (double)(nb - 1);
    for (int k = 0; k < nb; ++k) {
        double uin = (double)((float)((double)k * inv_m1));
        double uout = (double)((float)((double)k * inv_m1));
        btin[oi[k]] = 0.04 + uin * (0.8 - 0.04);
        btout[oo[k]] = 1.12 + uout * (1.85 - 1.12);
    }
    for (int i = 0; i < nb; ++i) {
        int64_t ix = (int64_t)bx[i], iy = (int64_t)by[i];
        double s = bs[i];
        bglint[i] = (h3(ix, iy, seed + 3) < (s >= 10.0 ? 0.32 : 0.1)) ? 1 : 0;
        bgx[i] = bx[i] + (h3(ix, iy, seed + 4) < 0.5 ? 0.0 : s);
        bgy[i] = by[i] + (h3(ix, iy, seed + 5) < 0.5 ? 0.0 : s);
        bspin[i] = (h3(ix, iy, seed + 6) - 0.5) * 3.0;
        bL[i] = (s == 20.0 && h3(ix, iy, seed + 8) < 0.45) ? (9.0 + 6.0 * h3(ix, iy, seed + 9)) : (2.5 + s * 0.32);
    }
    ret_int(r_ret, nb);
}

// =========================================================================
// Kernel 44: transitions_glitch_wipe(C, L, lx0, lx1, b_i32, b_f64, pal, pi32, pf64) -> span
// b_i32 (stride 4): [i, y, h, dir]
// b_f64 (stride 5): [off, t0, t1, o0, o1]
// pi32: [n_bands, pw, ph, pox, poy, ink, red, white_c, fr, out_flag]
// pf64: [ptx, pty, pfx, fd, lk, t]
// =========================================================================
static void kce_transitions_glitch_wipe(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 9) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *pi = arg_pi32_const(args[7]);
    int nb = pi[0], pw = pi[1], ph = pi[2], pox = pi[3], poy = pi[4];
    int32_t ink = pi[5], red = pi[6], white_c = pi[7];
    int64_t fr = pi[8];
    bool out_f = pi[9] != 0;
    if (nb <= 0) { ret_int(r_ret, -1); return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *bi = arg_pi32_const(args[4]);
    const double *bf = arg_pf64_const(args[5]);
    const int32_t *PAL = arg_pi32_const(args[6]);
    const double *pf = arg_pf64_const(args[8]);
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4], t = pf[5];
    constexpr double TICK = 1.0 / 18.0;
    constexpr double PI_D = 3.14159265358979323846;
    const int32_t cols4[4] = {white_c, PAL[6], PAL[5], red};
    int ly_min = ph, ly_max = -1;

    auto tear = [&](int b_idx, double off, double t0, double t1, int64_t salt) -> double {
        if (t <= t0) return 0.0;
        if (t >= t1) return 1.0;
        int64_t n = (int64_t)std::floor((t + off * TICK) / TICK);
        while (n > 0 && h3(n, b_idx, salt) < 0.22) --n;
        double tq = (double)n * TICK - off * TICK;
        double u = kce_clamp01((tq - t0) / (t1 - t0));
        double q2 = -2.0 * u + 2.0;
        double e = u < 0.5 ? 2.0 * u * u : 1.0 - q2 * q2 * 0.5;
        return kce_clamp01(e + (h3(n, b_idx, salt + 1) - 0.6) * 0.12 * std::sin(PI_D * u));
    };

    for (int idx = 0; idx < nb; ++idx) {
        int b_i = bi[idx * 4 + 0], b_y = bi[idx * 4 + 1], b_h = bi[idx * 4 + 2], fwd = bi[idx * 4 + 3];
        double off = bf[idx * 5 + 0], t0 = bf[idx * 5 + 1], t1 = bf[idx * 5 + 2], o0 = bf[idx * 5 + 3], o1 = bf[idx * 5 + 4];
        double k = out_f ? tear(b_i, off, o0, o1, 7) : tear(b_i, off, t0, t1, 3);
        if ((!out_f && k <= 0.0) || (out_f && k >= 1.0)) continue;
        bool moving = k > 0.0 && k < 1.0;
        int slip = 0;
        if (moving && h3(fr, b_i, 11) < 0.12) slip = (int)jround((h3(fr, b_i, 12) - 0.5) * 18.0);
        double e = (fwd > 0 ? k * 320.0 : 320.0 - k * 320.0) + (double)slip;
        bool behind = (fwd > 0) != out_f;
        for (int y = b_y; y < b_y + b_h; ++y) {
            int jag = 0;
            if (moving) jag = (int)jround((h3(fr, y, 14) - 0.5) * 6.0 + (h3(fr >> 1, b_i, 15) - 0.5) * 6.0);
            int ex = std::clamp((int)jround(e + (double)jag), 0, 320);
            if (behind) {
                if (ex > 0) kce_rect_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, 0, y, ex, y + 1, ink, 1.0);
            } else {
                if (ex < 320) kce_rect_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, ex, y, 320, y + 1, ink, 1.0);
            }
            if (!moving) continue;
            int e1 = behind ? ex - 1 : ex;
            int side = behind ? 1 : -1;
            int sp = 2 + (int)((b_i + fr) % 3);
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)e1, (double)y, white_c, 1.0);
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(e1 + side * sp), (double)y, red, 1.0);
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(e1 + side * (sp + 1)), (double)y, red, 1.0);
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(e1 - side * (sp + 1)), (double)y, PAL[5], 1.0);
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)(e1 - side * (sp + 2)), (double)y, PAL[4], 1.0);
            kce_light_px(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)e1, (double)y, white_c, 0.45, ly_min, ly_max);
            kce_light_px(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)(e1 + side * (sp + 1)), (double)y, red, 0.5, ly_min, ly_max);
            kce_light_px(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)(e1 + side * (sp + 3)), (double)y, red, 0.22, ly_min, ly_max);
            kce_light_px(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)(e1 - side * (sp + 1)), (double)y, PAL[5], 0.45, ly_min, ly_max);
            kce_light_px(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)(e1 - side * (sp + 3)), (double)y, PAL[5], 0.22, ly_min, ly_max);
        }
        if (!moving) continue;
        int ex2 = std::clamp((int)jround(e), 0, 320);
        int op = behind ? 1 : -1;
        sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)ex2, (double)b_y + (double)b_h * 0.5, (double)b_h * 0.7 + 7.0, (b_i & 1) ? red : PAL[5], 0.28, ly_min, ly_max);
        for (int s = 0; s < b_h; ++s) {
            if (h3(fr, b_i, 100 + s) > 0.55) continue;
            double r2 = h3(fr, b_i, 200 + s);
            int x = ex2 + op * (int)jround(r2 * r2 * 22.0 - 4.0);
            int y = b_y + (int)std::floor(h3(fr, b_i, 300 + s) * (double)b_h);
            int ci = (int)std::floor(h3(fr, b_i, 400 + s) * 4.0);
            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)x, (double)y, cols4[ci & 3], 1.0);
        }
        for (int s = 0; s < 4; ++s) {
            if (h3(fr, b_i, 20 + s) > 0.5) continue;
            double r3 = h3(fr, b_i, 30 + s);
            int ln = 2 + (int)std::floor(r3 * r3 * 60.0);
            bool ahead = h3(fr, b_i, 40 + s) < 0.6;
            int d = (int)std::floor(std::pow(h3(fr, b_i, 50 + s), 1.5) * 70.0) + 4;
            int y = b_y + (int)std::floor(h3(fr, b_i, 60 + s) * (double)b_h);
            int x = ahead ? (op > 0 ? ex2 + d : ex2 - d - ln) : (op > 0 ? ex2 - d - ln : ex2 + d);
            int32_t c = cols4[(int)std::floor(h3(fr, b_i, 70 + s) * 4.0) & 3];
            kce_rect_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, x + ln, y + 1, c, 1.0);
            for (int q = 0; q < ln; q += 3) {
                kce_light_px(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)(x + q), (double)y, c, 0.35, ly_min, ly_max);
            }
        }
        if (b_h >= 8 && h3(fr, b_i, 80) < 0.35) {
            int bw = 6 + (int)std::floor(h3(fr, b_i, 81) * 10.0);
            int bh = 3 + (int)std::floor(h3(fr, b_i, 82) * std::min(6.0, (double)(b_h - 3)));
            int x = ex2 + op * (int)std::floor(h3(fr, b_i, 83) * 24.0 - 4.0) - (op < 0 ? bw : 0);
            int y = b_y + (int)std::floor(h3(fr, b_i, 84) * (double)(b_h - bh));
            int32_t c = h3(fr, b_i, 85) < 0.5 ? PAL[5] : red;
            kce_rect_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, x + bw, y + 1, c, 1.0);
            kce_rect_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y + bh - 1, x + bw, y + bh, c, 1.0);
            kce_rect_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, x + 1, y + bh, c, 1.0);
            kce_rect_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x + bw - 1, y, x + bw, y + bh, c, 1.0);
            for (int q = 0; q < bw; q += 2) {
                kce_light_px(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, (double)(x + q), (double)y, c, 0.25, ly_min, ly_max);
            }
        }
    }
    if (t > 0.78 && t < 0.98 + 0.05) {
        for (int s = 0; s < 3; ++s) {
            if (h3(fr, s, 90) > 0.4) continue;
            int y = (int)std::floor(h3(fr, s, 91) * 180.0);
            int x = (int)std::floor(h3(fr, s, 92) * 320.0);
            double r4 = h3(fr, s, 93);
            int ln = 3 + (int)std::floor(r4 * r4 * 40.0);
            int32_t c = s == 0 ? PAL[4] : (s == 1 ? PAL[3] : red);
            kce_rect_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, x + ln, y + 1, c, 1.0);
        }
    }
    ret_int(r_ret, kce_pack_span(ly_min, ly_max));
}

static void register_kernels_core_exp(const StringNameBuf &cls) {
    { const VT a[] = {T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PI32, T_PF64, T_PF64, T_PF64, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "sim_particles_update_land", kce_sim_particles_update_land, 14, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "explosions_scorch", kce_explosions_scorch, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "explosions_rock", kce_explosions_rock, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "explosions_glow_dome", kce_explosions_glow_dome, 5, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "explosions_dome", kce_explosions_dome, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "explosions_crater", kce_explosions_crater, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "explosions_nuke_wash", kce_explosions_nuke_wash, 5, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64};
      reg_method(cls, "explosions_nuke_haze", kce_explosions_nuke_haze, 3, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PI32, T_PF64, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "explosions_draw_dirt_grit", kce_explosions_draw_dirt_grit, 13, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PF64, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "explosions_firework_stars", kce_explosions_firework_stars, 11, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PF32, T_PF32, T_PF32, T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "transitions_burn_away_shed", kce_transitions_burn_away_shed, 8, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF32, T_PF32, T_PF32, T_PI32, T_PF32, T_PF32, T_PF32, T_PF32, T_PF32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "transitions_burn_away_covered", kce_transitions_burn_away_covered, 18, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PF32, T_PF32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "transitions_burn_away_tongues", kce_transitions_burn_away_tongues, 7, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF32, T_PI32, T_PF64};
      reg_method(cls, "transitions_burn_away_smoke", kce_transitions_burn_away_smoke, 11, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "transitions_pixel_dissolve", kce_transitions_pixel_dissolve, 17, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PF64, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "transitions_fill_convex", kce_transitions_fill_convex, 5, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "transitions_shatter_pane", kce_transitions_shatter_pane, 10, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "transitions_iris", kce_transitions_iris, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "transitions_star_iris", kce_transitions_star_iris, 8, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "impacts_shield_dome", kce_impacts_shield_dome, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64};
      reg_method(cls, "impacts_dust_ring", kce_impacts_dust_ring, 3, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "impacts_rock", kce_impacts_rock, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64};
      reg_method(cls, "impacts_front_crescent", kce_impacts_front_crescent, 3, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "impacts_star", kce_impacts_star, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "impacts_cracks", kce_impacts_cracks, 9, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "impacts_blunt_puffs", kce_impacts_blunt_puffs, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PBA, T_PBA, T_PI32, T_PF64, T_PI32};
      reg_method(cls, "ui_draw_word_raster", kce_ui_draw_word_raster, 6, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64};
      reg_method(cls, "ui_panel", kce_ui_panel, 3, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PBA, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "ui_actor_fx", kce_ui_actor_fx, 8, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "ui_confetti_draw", kce_ui_confetti_draw, 8, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PF64, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "ui_achievement_medal", kce_ui_achievement_medal, 5, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "ui_quest_shapes", kce_ui_quest_shapes, 5, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "ui_level_up_column", kce_ui_level_up_column, 6, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "ui_exclamation_bang", kce_ui_exclamation_bang, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "ui_health_bar", kce_ui_health_bar, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "ui_coin", kce_ui_coin, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "ui_heart_lost", kce_ui_heart_lost, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "ui_countdown_timer", kce_ui_countdown_timer, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "explosions_plume_draw", kce_explosions_plume_draw, 9, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "explosions_column_draw", kce_explosions_column_draw, 9, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PF64, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "explosions_nuke_skirt", kce_explosions_nuke_skirt, 5, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64};
      reg_method(cls, "explosions_ring_clipped", kce_explosions_ring_clipped, 3, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_I};
      reg_method(cls, "transitions_pixel_dissolve_layout", kce_transitions_pixel_dissolve_layout, 11, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "transitions_glitch_wipe", kce_transitions_glitch_wipe, 9, a, true, T_I); }
}
