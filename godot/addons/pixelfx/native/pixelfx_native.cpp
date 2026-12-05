#include "gdextension_interface.h"

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <vector>

namespace {

constexpr double BAYER[16] = {
    (0 + 0.5) / 16.0,  (8 + 0.5) / 16.0,  (2 + 0.5) / 16.0,  (10 + 0.5) / 16.0,
    (12 + 0.5) / 16.0, (4 + 0.5) / 16.0,  (14 + 0.5) / 16.0, (6 + 0.5) / 16.0,
    (3 + 0.5) / 16.0,  (11 + 0.5) / 16.0, (1 + 0.5) / 16.0,  (9 + 0.5) / 16.0,
    (15 + 0.5) / 16.0, (7 + 0.5) / 16.0,  (13 + 0.5) / 16.0, (5 + 0.5) / 16.0,
};

uint8_t DIV_LUT[65536];

void init_div_lut() {
    std::memset(DIV_LUT, 0, sizeof(DIV_LUT));
    for (int m = 1; m < 256; ++m) {
        double na = (double)m / 255.0;
        int base = m << 8;
        DIV_LUT[base] = 0;
        DIV_LUT[base | m] = 255;
        for (int v = 1; v < m; ++v) {
            double vr = (double)v / na;
            int iv = (int)vr;
            double dv = vr - (double)iv;
            DIV_LUT[base | v] = (uint8_t)((dv > 0.5 || (dv == 0.5 && (iv & 1) != 0)) ? iv + 1 : iv);
        }
    }
}

static inline uint8_t clamp_byte_even(double v) {
    if (!(v > 0.0)) return 0;
    if (v >= 255.0) return 255;
    int iv = (int)v;
    double dv = v - (double)iv;
    return (uint8_t)((dv > 0.5 || (dv == 0.5 && (iv & 1) != 0)) ? iv + 1 : iv);
}

static inline uint32_t hash_step(uint32_t h, int64_t n) {
    h = (h ^ (uint32_t)n) * 2246822507u;
    h ^= h >> 13;
    h *= 3266489909u;
    h ^= h >> 16;
    return h;
}

static inline double h2(int64_t x, int64_t seed) {
    uint32_t h = 0x9e3779b9u;
    h = hash_step(h, x);
    h = hash_step(h, seed);
    return (double)h / 4294967296.0;
}

static inline double h3(int64_t x, int64_t y, int64_t seed) {
    uint32_t h = 0x9e3779b9u;
    h = hash_step(h, x);
    h = hash_step(h, y);
    h = hash_step(h, seed);
    return (double)h / 4294967296.0;
}

static inline double noise1(double x, int64_t seed) {
    int64_t i = (int64_t)std::floor(x);
    double f = x - (double)i;
    double u = f * f * (3.0 - 2.0 * f);
    double a = h2(i, seed);
    double b = h2(i + 1, seed);
    return (a + (b - a) * u) * 2.0 - 1.0;
}

static inline double noise2(double x, double y, int64_t seed) {
    int64_t ix = (int64_t)std::floor(x);
    int64_t iy = (int64_t)std::floor(y);
    double fx = x - (double)ix;
    double fy = y - (double)iy;
    double ux = fx * fx * (3.0 - 2.0 * fx);
    double uy = fy * fy * (3.0 - 2.0 * fy);
    double a = h3(ix, iy, seed);
    double b = h3(ix + 1, iy, seed);
    double c = h3(ix, iy + 1, seed);
    double d = h3(ix + 1, iy + 1, seed);
    double ab = a + (b - a) * ux;
    double cd = c + (d - c) * ux;
    return (ab + (cd - ab) * uy) * 2.0 - 1.0;
}

static inline double jround(double x) {
    return std::floor(x + 0.5);
}

static inline int32_t color_mix(uint32_t a, uint32_t b, double t) {
    double k = t < 0.0 ? 0.0 : (t > 1.0 ? 1.0 : t);
    int ar = (int)(a & 255u), ag = (int)((a >> 8) & 255u), ab = (int)((a >> 16) & 255u);
    int rr = (int)((double)ar + (double)((int)(b & 255u) - ar) * k) & 255;
    int gg = (int)((double)ag + (double)((int)((b >> 8) & 255u) - ag) * k) & 255;
    int bb = (int)((double)ab + (double)((int)((b >> 16) & 255u) - ab) * k) & 255;
    return (int32_t)(0xFF000000u | ((uint32_t)bb << 16) | ((uint32_t)gg << 8) | (uint32_t)rr);
}

static inline void put_px_unrot(int32_t *C, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double fd, double x, double y, int32_t col, double a) {
    if (col == 0 || !(a > 0.0)) return;
    double al = a * fd;
    int sx = (int)std::floor(ptx + (std::floor(x) + 0.5) * pfx);
    int sy = (int)std::floor(pty + std::floor(y) + 0.5);
    if (al < 1.0 && al <= BAYER[((sy & 3) << 2) | (sx & 3)]) return;
    int rx = sx - pox, ry = sy - poy;
    if (rx >= 0 && ry >= 0 && rx < pw && ry < ph) C[ry * pw + rx] = col;
}

static inline double h4(int64_t a, int64_t b, int64_t c, int64_t d) {
    uint32_t h = 0x9e3779b9u;
    h = hash_step(h, a);
    h = hash_step(h, b);
    h = hash_step(h, c);
    h = hash_step(h, d);
    return (double)h / 4294967296.0;
}

static inline void add_light_px(int32_t *L, int idx, double cr, double cg, double cb, double kk, bool unit_k) {
    uint32_t dd = (uint32_t)L[idx];
    if (dd == 0u && unit_k) {
        L[idx] = (int32_t)(0xFF000000u | ((uint32_t)(int)(cb * kk) << 16) | ((uint32_t)(int)(cg * kk) << 8) | (uint32_t)(int)(cr * kk));
    } else {
        int rr = (int)std::min(255.0, (double)(dd & 255u) + cr * kk);
        int gg = (int)std::min(255.0, (double)((dd >> 8) & 255u) + cg * kk);
        int bb = (int)std::min(255.0, (double)((dd >> 16) & 255u) + cb * kk);
        L[idx] = (int32_t)(0xFF000000u | ((uint32_t)bb << 16) | ((uint32_t)gg << 8) | (uint32_t)rr);
    }
}

static inline void blend_px_inline(int32_t *C, int idx, uint32_t c_u, double sr, double sg, double sb, double aa, double oma, int32_t empty_px) {
    uint32_t d = (uint32_t)C[idx];
    if (d == 0u) {
        C[idx] = empty_px;
        return;
    }
    double da = (double)((d >> 24) & 255u) / 255.0;
    double oa = aa + da * oma;
    double k = aa / oa;
    double ik = 1.0 - k;
    uint32_t cb = (uint32_t)(int)(sr * k + (double)((d >> 16) & 255u) * ik) & 255u;
    uint32_t cg = (uint32_t)(int)(sg * k + (double)((d >> 8) & 255u) * ik) & 255u;
    uint32_t cr = (uint32_t)(int)(sb * k + (double)(d & 255u) * ik) & 255u;
    C[idx] = (int32_t)((((uint32_t)(int)(oa * 255.0) & 255u) << 24) | (cb << 16) | (cg << 8) | cr);
    (void)c_u;
}

struct GodotApi {
    GDExtensionClassLibraryPtr library = nullptr;
    GDExtensionInterfaceClassdbRegisterExtensionClass4 register_class4 = nullptr;
    GDExtensionInterfaceClassdbRegisterExtensionClassMethod register_method = nullptr;
    GDExtensionInterfaceClassdbConstructObject2 construct_object2 = nullptr;
    GDExtensionInterfaceObjectSetInstance object_set_instance = nullptr;
    GDExtensionInterfaceStringNameNewWithLatin1Chars string_name_new = nullptr;
    GDExtensionInterfaceStringNewWithLatin1Chars string_new = nullptr;
    GDExtensionInterfaceVariantGetType variant_get_type = nullptr;
    GDExtensionInterfaceGetVariantFromTypeConstructor variant_from_type = nullptr;
    GDExtensionInterfaceGetVariantToTypeConstructor variant_to_type = nullptr;
    GDExtensionInterfaceGetVariantGetInternalPtrFunc variant_internal_ptr = nullptr;
    GDExtensionInterfaceVariantGetPtrDestructor variant_destructor = nullptr;
    GDExtensionInterfacePackedInt32ArrayOperatorIndex pi32_idx = nullptr;
    GDExtensionInterfacePackedInt32ArrayOperatorIndexConst pi32_cidx = nullptr;
    GDExtensionInterfacePackedByteArrayOperatorIndex pba_idx = nullptr;
    GDExtensionInterfacePackedByteArrayOperatorIndexConst pba_cidx = nullptr;
    GDExtensionInterfacePackedFloat64ArrayOperatorIndex pf64_idx = nullptr;
    GDExtensionInterfacePackedFloat64ArrayOperatorIndexConst pf64_cidx = nullptr;
    GDExtensionInterfacePackedFloat32ArrayOperatorIndex pf32_idx = nullptr;
    GDExtensionInterfacePackedFloat32ArrayOperatorIndexConst pf32_cidx = nullptr;

    GDExtensionVariantFromTypeConstructorFunc from_int = nullptr;
    GDExtensionVariantFromTypeConstructorFunc from_bool = nullptr;
    GDExtensionTypeFromVariantConstructorFunc to_int = nullptr;
    GDExtensionTypeFromVariantConstructorFunc to_float = nullptr;
    GDExtensionTypeFromVariantConstructorFunc to_bool = nullptr;
    GDExtensionVariantGetInternalPtrFunc ptr_pi32 = nullptr;
    GDExtensionVariantGetInternalPtrFunc ptr_pba = nullptr;
    GDExtensionVariantGetInternalPtrFunc ptr_pf64 = nullptr;
    GDExtensionVariantGetInternalPtrFunc ptr_pf32 = nullptr;
    GDExtensionPtrDestructor destroy_string_name = nullptr;
    GDExtensionPtrDestructor destroy_string = nullptr;
};

GodotApi G;

struct StringNameBuf {
    uint64_t data[2] = {0, 0};
};

struct StringBuf {
    uint64_t data[2] = {0, 0};
};

static StringNameBuf make_sn(const char *s) {
    StringNameBuf b;
    G.string_name_new(&b, s, 1);
    return b;
}

static StringBuf make_str(const char *s) {
    StringBuf b;
    G.string_new(&b, s);
    return b;
}

static inline int64_t arg_int(GDExtensionConstVariantPtr v) {
    GDExtensionVariantType t = G.variant_get_type(v);
    if (t == GDEXTENSION_VARIANT_TYPE_INT) {
        int64_t r = 0;
        G.to_int(&r, (GDExtensionVariantPtr)v);
        return r;
    }
    if (t == GDEXTENSION_VARIANT_TYPE_FLOAT) {
        double d = 0.0;
        G.to_float(&d, (GDExtensionVariantPtr)v);
        return (int64_t)d;
    }
    if (t == GDEXTENSION_VARIANT_TYPE_BOOL) {
        GDExtensionBool b = 0;
        G.to_bool(&b, (GDExtensionVariantPtr)v);
        return b ? 1 : 0;
    }
    return 0;
}

static inline double arg_float(GDExtensionConstVariantPtr v) {
    GDExtensionVariantType t = G.variant_get_type(v);
    if (t == GDEXTENSION_VARIANT_TYPE_FLOAT) {
        double d = 0.0;
        G.to_float(&d, (GDExtensionVariantPtr)v);
        return d;
    }
    if (t == GDEXTENSION_VARIANT_TYPE_INT) {
        int64_t r = 0;
        G.to_int(&r, (GDExtensionVariantPtr)v);
        return (double)r;
    }
    return 0.0;
}

static inline bool arg_bool(GDExtensionConstVariantPtr v) {
    GDExtensionVariantType t = G.variant_get_type(v);
    if (t == GDEXTENSION_VARIANT_TYPE_BOOL) {
        GDExtensionBool b = 0;
        G.to_bool(&b, (GDExtensionVariantPtr)v);
        return b != 0;
    }
    return arg_int(v) != 0;
}

static inline int32_t *arg_pi32(GDExtensionConstVariantPtr v) {
    void *p = G.ptr_pi32((GDExtensionVariantPtr)v);
    return G.pi32_idx(p, 0);
}

static inline const int32_t *arg_pi32_const(GDExtensionConstVariantPtr v) {
    void *p = G.ptr_pi32((GDExtensionVariantPtr)v);
    return G.pi32_cidx(p, 0);
}

static inline uint8_t *arg_pba(GDExtensionConstVariantPtr v) {
    void *p = G.ptr_pba((GDExtensionVariantPtr)v);
    return G.pba_idx(p, 0);
}

static inline double *arg_pf64(GDExtensionConstVariantPtr v) {
    void *p = G.ptr_pf64((GDExtensionVariantPtr)v);
    return G.pf64_idx(p, 0);
}

static inline const double *arg_pf64_const(GDExtensionConstVariantPtr v) {
    void *p = G.ptr_pf64((GDExtensionVariantPtr)v);
    return G.pf64_cidx(p, 0);
}

static inline void ret_int(GDExtensionVariantPtr r_return, int64_t v) {
    if (r_return) G.from_int(r_return, &v);
}

// =========================================================================
// Kernel 1: composite_transparent(C, L, lx0, lx1, out, w, h, ly0, ly1, light_k, has_light)
// =========================================================================
static void fn_composite_transparent(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 11) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int w = (int)arg_int(args[5]);
    int h = (int)arg_int(args[6]);
    int n = w * h;
    if (n <= 0) return;
    const int32_t *C = arg_pi32_const(args[0]);
    uint8_t *out = arg_pba(args[4]);
    std::memcpy(out, C, (size_t)n * 4u);
    bool has_light = arg_bool(args[10]);
    double light_k = arg_float(args[9]);
    if (!has_light || light_k <= 0.0) return;
    const int32_t *L = arg_pi32_const(args[1]);
    const int32_t *lx0 = arg_pi32_const(args[2]);
    const int32_t *lx1 = arg_pi32_const(args[3]);
    int ly0 = std::max(0, (int)arg_int(args[7]));
    int ly1 = std::min(h - 1, (int)arg_int(args[8]));
    if (ly0 > ly1) return;
    uint32_t *out32 = reinterpret_cast<uint32_t *>(out);
    bool lk1 = (light_k == 1.0);
    for (int y = ly0; y <= ly1; ++y) {
        int x0 = lx0[y];
        int x1 = lx1[y];
        if (x0 > x1) continue;
        if (x0 < 0) x0 = 0;
        if (x1 >= w) x1 = w - 1;
        int row = y * w;
        for (int i = row + x0; i <= row + x1; ++i) {
            uint32_t l0 = (uint32_t)L[i] & 0xFFFFFFu;
            if (l0 == 0u) continue;
            uint32_t c0 = (uint32_t)C[i];
            uint32_t ca = (c0 >> 24) & 255u;
            if (ca == 255u && lk1) {
                uint32_t ri = (c0 & 255u) + (l0 & 255u);
                if (ri > 255u) ri = 255u;
                uint32_t gi = ((c0 >> 8) & 255u) + ((l0 >> 8) & 255u);
                if (gi > 255u) gi = 255u;
                uint32_t bi = ((c0 >> 16) & 255u) + ((l0 >> 16) & 255u);
                if (bi > 255u) bi = 255u;
                out32[i] = 0xFF000000u | (bi << 16) | (gi << 8) | ri;
                continue;
            }
            if (c0 == 0u && lk1) {
                uint32_t lri = l0 & 255u;
                uint32_t lgi = (l0 >> 8) & 255u;
                uint32_t lbi = (l0 >> 16) & 255u;
                uint32_t m = lri >= lgi ? (lri >= lbi ? lri : lbi) : (lgi >= lbi ? lgi : lbi);
                uint32_t base = m << 8;
                out32[i] = (m << 24) | ((uint32_t)DIV_LUT[base | lbi] << 16) | ((uint32_t)DIV_LUT[base | lgi] << 8) | (uint32_t)DIV_LUT[base | lri];
                continue;
            }
            if (lk1) {
                uint32_t lri = l0 & 255u;
                uint32_t lgi = (l0 >> 8) & 255u;
                uint32_t lbi = (l0 >> 16) & 255u;
                uint32_t lm = lri >= lgi ? (lri >= lbi ? lri : lbi) : (lgi >= lbi ? lgi : lbi);
                uint32_t na_i = ca >= lm ? ca : lm;
                double pa = (double)ca / 255.0;
                double na = (double)na_i / 255.0;
                double pr = (double)(c0 & 255u) * pa + (double)lri;
                double pg = (double)((c0 >> 8) & 255u) * pa + (double)lgi;
                double pb = (double)((c0 >> 16) & 255u) * pa + (double)lbi;
                out32[i] = (na_i << 24) | ((uint32_t)clamp_byte_even(pb / na) << 16) | ((uint32_t)clamp_byte_even(pg / na) << 8) | (uint32_t)clamp_byte_even(pr / na);
                continue;
            }
            double r = (double)(c0 & 255u);
            double g = (double)((c0 >> 8) & 255u);
            double b = (double)((c0 >> 16) & 255u);
            double a = (double)ca;
            double lr = (double)(l0 & 255u) * light_k;
            double lg = (double)((l0 >> 8) & 255u) * light_k;
            double lb = (double)((l0 >> 16) & 255u) * light_k;
            if (ca < 255u) {
                double pa = a / 255.0;
                double pr = r * pa + lr;
                double pg = g * pa + lg;
                double pb = b * pa + lb;
                double na = std::min(1.0, std::max(pa, std::max(lr, std::max(lg, lb)) / 255.0));
                if (na > 0.0) {
                    r = std::min(255.0, pr / na);
                    g = std::min(255.0, pg / na);
                    b = std::min(255.0, pb / na);
                    a = na * 255.0;
                }
            } else {
                r = std::min(255.0, r + lr);
                g = std::min(255.0, g + lg);
                b = std::min(255.0, b + lb);
            }
            out32[i] = ((uint32_t)clamp_byte_even(a) << 24) | ((uint32_t)clamp_byte_even(b) << 16) | ((uint32_t)clamp_byte_even(g) << 8) | (uint32_t)clamp_byte_even(r);
        }
    }
}

// =========================================================================
// Kernel 2: glow(L, lx0, lx1, w, h, ox, oy, cx, cy, r, col, k, fk) -> packed ly0|(ly1<<16) or -1
// =========================================================================
static void fn_glow(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 13) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int w = (int)arg_int(args[3]);
    int h = (int)arg_int(args[4]);
    int ox = (int)arg_int(args[5]);
    int oy = (int)arg_int(args[6]);
    double cx = arg_float(args[7]);
    double cy = arg_float(args[8]);
    double r = arg_float(args[9]);
    uint32_t col = (uint32_t)arg_int(args[10]);
    double k = arg_float(args[11]);
    double fk = arg_float(args[12]);
    double kfk = k * fk;
    if (r < 1.0 || !(k > 0.004) || !(kfk > 0.004) || w <= 0 || h <= 0) {
        ret_int(r_ret, -1);
        return;
    }
    double d_lim = std::min(1.0, 1.0 - std::sqrt(0.004 / kfk) + 1e-5);
    double r_lim = r * d_lim;
    int x0 = std::max((int)std::floor(cx - r_lim), ox);
    int x1 = std::min((int)std::ceil(cx + r_lim), ox + w - 1);
    int y0 = std::max((int)std::floor(cy - r_lim), oy);
    int y1 = std::min((int)std::ceil(cy + r_lim), oy + h - 1);
    if (x0 > x1 || y0 > y1) {
        ret_int(r_ret, -1);
        return;
    }
    int32_t *L = arg_pi32(args[0]);
    int32_t *lx0 = arg_pi32(args[1]);
    int32_t *lx1 = arg_pi32(args[2]);
    double cr = (double)(col & 255u);
    double cg = (double)((col >> 8) & 255u);
    double cb = (double)((col >> 16) & 255u);
    double r_lim2 = r_lim * r_lim;
    double d_lim2 = d_lim * d_lim;
    double inv_r = 1.0 / r;
    bool unit_k = kfk <= 1.0;
    int ly_min = h;
    int ly_max = -1;
    for (int sy = y0; sy <= y1; ++sy) {
        double dys = (double)sy + 0.5 - cy;
        double dys2 = dys * dys;
        if (dys2 >= r_lim2) continue;
        double dy = dys * inv_r;
        double dy2 = dy * dy;
        double hw = std::sqrt(r_lim2 - dys2);
        int ex0 = std::max(x0, (int)std::floor(cx - hw - 1.0));
        int ex1 = std::min(x1, (int)std::ceil(cx + hw + 1.0));
        int ry = sy - oy;
        int row = ry * w - ox;
        int rmin = w;
        int rmax = -1;
        for (int sx = ex0; sx <= ex1; ++sx) {
            double dx = ((double)sx + 0.5 - cx) * inv_r;
            double d = dx * dx + dy2;
            if (d >= d_lim2) continue;
            double f = 1.0 - std::sqrt(d);
            double kk = f * f * k * fk;
            if (!(kk > 0.004)) continue;
            add_light_px(L, row + sx, cr, cg, cb, kk, unit_k);
            int rx = sx - ox;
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
}

// =========================================================================
// Kernel 3: glow_line(L, lx0, lx1, w, h, ox, oy, ax, ay, bx, by, r, col, k, fk)
// =========================================================================
static void fn_glow_line(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 15) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int w = (int)arg_int(args[3]);
    int h = (int)arg_int(args[4]);
    int ox = (int)arg_int(args[5]);
    int oy = (int)arg_int(args[6]);
    double ax = arg_float(args[7]);
    double ay = arg_float(args[8]);
    double bx = arg_float(args[9]);
    double by = arg_float(args[10]);
    double r = arg_float(args[11]);
    uint32_t col = (uint32_t)arg_int(args[12]);
    double k = arg_float(args[13]);
    double fk = arg_float(args[14]);
    double kfk = k * fk;
    if (r < 1.0 || !(k > 0.004) || !(kfk > 0.004) || w <= 0 || h <= 0) {
        ret_int(r_ret, -1);
        return;
    }
    double dx = bx - ax;
    double dy = by - ay;
    double L2 = dx * dx + dy * dy;
    if (L2 == 0.0) L2 = 1e-9;
    double inv_L2 = 1.0 / L2;
    double inv_r = 1.0 / r;
    double r_lim = r * std::min(1.0, 1.0 - std::sqrt(0.004 / kfk) + 1e-5);
    int X0 = std::max((int)std::floor(std::min(ax, bx) - r_lim), ox);
    int X1 = std::min((int)std::ceil(std::max(ax, bx) + r_lim), ox + w - 1);
    int Y0 = std::max((int)std::floor(std::min(ay, by) - r_lim), oy);
    int Y1 = std::min((int)std::ceil(std::max(ay, by) + r_lim), oy + h - 1);
    if (X0 > X1 || Y0 > Y1) {
        ret_int(r_ret, -1);
        return;
    }
    int32_t *L = arg_pi32(args[0]);
    int32_t *lx0 = arg_pi32(args[1]);
    int32_t *lx1 = arg_pi32(args[2]);
    double cr = (double)(col & 255u);
    double cg = (double)((col >> 8) & 255u);
    double cb = (double)((col >> 16) & 255u);
    double rr = r_lim * r_lim;
    bool unit_k = kfk <= 1.0;
    bool has_dy = std::fabs(dy) > 1e-6;
    double inv_dy = has_dy ? (1.0 / dy) : 0.0;
    int ly_min = h;
    int ly_max = -1;
    for (int sy = Y0; sy <= Y1; ++sy) {
        double py = (double)sy + 0.5;
        int ex0 = X0;
        int ex1 = X1;
        if (has_dy) {
            double u0 = std::clamp((py - r_lim - ay) * inv_dy, 0.0, 1.0);
            double u1 = std::clamp((py + r_lim - ay) * inv_dy, 0.0, 1.0);
            double xa = ax + dx * u0;
            double xb = ax + dx * u1;
            ex0 = std::max(X0, (int)std::floor(std::min(xa, xb) - r_lim - 1.0));
            ex1 = std::min(X1, (int)std::ceil(std::max(xa, xb) + r_lim + 1.0));
            if (ex0 > ex1) continue;
        }
        int ry = sy - oy;
        int row = ry * w - ox;
        double py_ay_dy = (py - ay) * dy;
        int rmin = w;
        int rmax = -1;
        for (int sx = ex0; sx <= ex1; ++sx) {
            double px = (double)sx + 0.5;
            double u = ((px - ax) * dx + py_ay_dy) * inv_L2;
            if (u < 0.0) u = 0.0;
            else if (u > 1.0) u = 1.0;
            double ex = ax + dx * u - px;
            double ey = ay + dy * u - py;
            double d2 = ex * ex + ey * ey;
            if (d2 >= rr) continue;
            double f = 1.0 - std::sqrt(d2) * inv_r;
            double kk = f * f * k * fk;
            if (!(kk > 0.004)) continue;
            add_light_px(L, row + sx, cr, cg, cb, kk, unit_k);
            int rx = sx - ox;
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
}

// =========================================================================
// Kernel 4: glow_ring(L, lx0, lx1, w, h, ox, oy, cx, cy, R, r, col, k, fk)
// =========================================================================
static void fn_glow_ring(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 14) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int w = (int)arg_int(args[3]);
    int h = (int)arg_int(args[4]);
    int ox = (int)arg_int(args[5]);
    int oy = (int)arg_int(args[6]);
    double cx = arg_float(args[7]);
    double cy = arg_float(args[8]);
    double R = arg_float(args[9]);
    double r = arg_float(args[10]);
    uint32_t col = (uint32_t)arg_int(args[11]);
    double k = arg_float(args[12]);
    double fk = arg_float(args[13]);
    double kfk = k * fk;
    if (r < 1.0 || !(k > 0.004) || !(kfk > 0.004) || w <= 0 || h <= 0) {
        ret_int(r_ret, -1);
        return;
    }
    double r_lim = r * std::min(1.0, 1.0 - std::sqrt(0.004 / kfk) + 1e-5);
    double E = R + r_lim;
    double E2 = E * E;
    double r_in = std::max(0.0, R - r_lim);
    double r_in2 = r_in * r_in;
    int X0 = std::max((int)std::floor(cx - E), ox);
    int X1 = std::min((int)std::ceil(cx + E), ox + w - 1);
    int Y0 = std::max((int)std::floor(cy - E), oy);
    int Y1 = std::min((int)std::ceil(cy + E), oy + h - 1);
    if (X0 > X1 || Y0 > Y1) {
        ret_int(r_ret, -1);
        return;
    }
    int32_t *L = arg_pi32(args[0]);
    int32_t *lx0 = arg_pi32(args[1]);
    int32_t *lx1 = arg_pi32(args[2]);
    double cr = (double)(col & 255u);
    double cg = (double)((col >> 8) & 255u);
    double cb = (double)((col >> 16) & 255u);
    double inv_r = 1.0 / r;
    bool unit_k = kfk <= 1.0;
    int ly_min = h;
    int ly_max = -1;
    for (int sy = Y0; sy <= Y1; ++sy) {
        double dy = (double)sy + 0.5 - cy;
        double dy2 = dy * dy;
        if (dy2 >= E2) continue;
        double hw = std::sqrt(E2 - dy2);
        int ex0 = std::max(X0, (int)std::floor(cx - hw - 1.0));
        int ex1 = std::min(X1, (int)std::ceil(cx + hw + 1.0));
        int ry = sy - oy;
        int row = ry * w - ox;
        int rmin = w;
        int rmax = -1;
        for (int sx = ex0; sx <= ex1; ++sx) {
            double dx = (double)sx + 0.5 - cx;
            double d2 = dx * dx + dy2;
            if (d2 >= E2 || (r_in > 0.0 && d2 <= r_in2)) continue;
            double d = std::fabs(std::sqrt(d2) - R) * inv_r;
            if (d >= 1.0) continue;
            double f = 1.0 - d;
            double kk = f * f * k * fk;
            if (!(kk > 0.004)) continue;
            add_light_px(L, row + sx, cr, cg, cb, kk, unit_k);
            int rx = sx - ox;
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
}

// =========================================================================
// Kernel 5: disc_const(C, w, h, ox, oy, ptx, pty, pfx, cx, cy, r, col, aa)
// =========================================================================
static void fn_disc_const(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 13) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int w = (int)arg_int(args[1]);
    int h = (int)arg_int(args[2]);
    int ox = (int)arg_int(args[3]);
    int oy = (int)arg_int(args[4]);
    double ptx = arg_float(args[5]);
    double pty = arg_float(args[6]);
    double pfx = arg_float(args[7]);
    double cx = arg_float(args[8]);
    double cy = arg_float(args[9]);
    double r = arg_float(args[10]);
    uint32_t col = (uint32_t)arg_int(args[11]);
    double aa = arg_float(args[12]);
    if (col == 0u || !(aa > 0.004) || w <= 0 || h <= 0) return;
    double rr = r * r;
    double scx = ptx + cx * pfx;
    double ax = ptx + (cx - r) * pfx;
    double bx = ptx + (cx + r) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), ox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), ox + w - 1);
    int sy0 = std::max((int)std::floor(pty + cy - r), oy);
    int sy1 = std::min((int)std::ceil(pty + cy + r), oy + h - 1);
    if (sx0 > sx1 || sy0 > sy1) return;
    int32_t *C = arg_pi32(args[0]);
    int32_t empty_px = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (col & 0xFFFFFFu));
    double sr = (double)((col >> 16) & 255u);
    double sg = (double)((col >> 8) & 255u);
    double sb = (double)(col & 255u);
    double oma = 1.0 - aa;
    for (int sy = sy0; sy <= sy1; ++sy) {
        double dy = (double)sy + 0.5 - pty - cy;
        double dy2 = dy * dy;
        if (dy2 > rr) continue;
        double hw = std::sqrt(rr - dy2);
        int ex0 = std::max(sx0, (int)std::floor(scx - hw - 1.0));
        int ex1 = std::min(sx1, (int)std::ceil(scx + hw + 1.0));
        int row = (sy - oy) * w - ox;
        for (int sx = ex0; sx <= ex1; ++sx) {
            double dx = ((double)sx + 0.5 - ptx) * pfx - cx;
            if (dx * dx + dy2 > rr) continue;
            blend_px_inline(C, row + sx, col, sr, sg, sb, aa, oma, empty_px);
        }
    }
}

// =========================================================================
// Kernel 6: circle_const(C, w, h, ox, oy, ptx, pty, pfx, cx, cy, r, col, al)
// =========================================================================
static void fn_circle_const(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 13) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int w = (int)arg_int(args[1]);
    int h = (int)arg_int(args[2]);
    int ox = (int)arg_int(args[3]);
    int oy = (int)arg_int(args[4]);
    double ptx = arg_float(args[5]);
    double pty = arg_float(args[6]);
    double pfx = arg_float(args[7]);
    double cx = arg_float(args[8]);
    double cy = arg_float(args[9]);
    double r = arg_float(args[10]);
    int32_t col = (int32_t)arg_int(args[11]);
    double al = arg_float(args[12]);
    if (col == 0 || w <= 0 || h <= 0) return;
    double rr = r * r;
    double scx = ptx + cx * pfx;
    double ax = ptx + (cx - r) * pfx;
    double bx = ptx + (cx + r) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), ox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), ox + w - 1);
    int sy0 = std::max((int)std::floor(pty + cy - r), oy);
    int sy1 = std::min((int)std::ceil(pty + cy + r), oy + h - 1);
    if (sx0 > sx1 || sy0 > sy1) return;
    int32_t *C = arg_pi32(args[0]);
    bool opaque = !(al < 1.0);
    for (int sy = sy0; sy <= sy1; ++sy) {
        double dy = (double)sy + 0.5 - pty - cy;
        double dy2 = dy * dy;
        if (dy2 > rr) continue;
        double hw = std::sqrt(rr - dy2);
        int ex0 = std::max(sx0, (int)std::floor(scx - hw - 1.0));
        int ex1 = std::min(sx1, (int)std::ceil(scx + hw + 1.0));
        int row = (sy - oy) * w - ox;
        if (opaque) {
            for (int sx = ex0; sx <= ex1; ++sx) {
                double dx = ((double)sx + 0.5 - ptx) * pfx - cx;
                if (dx * dx + dy2 <= rr) C[row + sx] = col;
            }
        } else {
            int by = (sy & 3) << 2;
            for (int sx = ex0; sx <= ex1; ++sx) {
                double dx = ((double)sx + 0.5 - ptx) * pfx - cx;
                if (dx * dx + dy2 <= rr && al > BAYER[by | (sx & 3)]) C[row + sx] = col;
            }
        }
    }
}

// =========================================================================
// Kernel 7: ellipse_const(C, w, h, ox, oy, ptx, pty, pfx, cx, cy, rx, ry, col, al)
// =========================================================================
static void fn_ellipse_const(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 14) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int w = (int)arg_int(args[1]);
    int h = (int)arg_int(args[2]);
    int ox = (int)arg_int(args[3]);
    int oy = (int)arg_int(args[4]);
    double ptx = arg_float(args[5]);
    double pty = arg_float(args[6]);
    double pfx = arg_float(args[7]);
    double cx = arg_float(args[8]);
    double cy = arg_float(args[9]);
    double rx = arg_float(args[10]);
    double ry = arg_float(args[11]);
    int32_t col = (int32_t)arg_int(args[12]);
    double al = arg_float(args[13]);
    if (col == 0 || rx <= 0.0 || ry <= 0.0 || w <= 0 || h <= 0) return;
    double scx = ptx + cx * pfx;
    double ax = ptx + (cx - rx) * pfx;
    double bx = ptx + (cx + rx) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), ox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), ox + w - 1);
    int sy0 = std::max((int)std::floor(pty + cy - ry), oy);
    int sy1 = std::min((int)std::ceil(pty + cy + ry), oy + h - 1);
    if (sx0 > sx1 || sy0 > sy1) return;
    int32_t *C = arg_pi32(args[0]);
    bool opaque = !(al < 1.0);
    double inv_rx = 1.0 / rx;
    double inv_ry = 1.0 / ry;
    for (int sy = sy0; sy <= sy1; ++sy) {
        double dy = ((double)sy + 0.5 - pty - cy) * inv_ry;
        double dy2 = dy * dy;
        if (dy2 > 1.0) continue;
        double hw = rx * std::sqrt(1.0 - dy2);
        int ex0 = std::max(sx0, (int)std::floor(scx - hw - 1.0));
        int ex1 = std::min(sx1, (int)std::ceil(scx + hw + 1.0));
        int row = (sy - oy) * w - ox;
        if (opaque) {
            for (int sx = ex0; sx <= ex1; ++sx) {
                double dx = (((double)sx + 0.5 - ptx) * pfx - cx) * inv_rx;
                if (dx * dx + dy2 <= 1.0) C[row + sx] = col;
            }
        } else {
            int by = (sy & 3) << 2;
            for (int sx = ex0; sx <= ex1; ++sx) {
                double dx = (((double)sx + 0.5 - ptx) * pfx - cx) * inv_rx;
                if (dx * dx + dy2 <= 1.0 && al > BAYER[by | (sx & 3)]) C[row + sx] = col;
            }
        }
    }
}

// =========================================================================
// Kernel 8: ring_const(C, w, h, ox, oy, ptx, pty, pfx, cx, cy, r, rw, col, al)
// =========================================================================
static void fn_ring_const(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 14) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int w = (int)arg_int(args[1]);
    int h = (int)arg_int(args[2]);
    int ox = (int)arg_int(args[3]);
    int oy = (int)arg_int(args[4]);
    double ptx = arg_float(args[5]);
    double pty = arg_float(args[6]);
    double pfx = arg_float(args[7]);
    double cx = arg_float(args[8]);
    double cy = arg_float(args[9]);
    double r = arg_float(args[10]);
    double rw = arg_float(args[11]);
    int32_t col = (int32_t)arg_int(args[12]);
    double al = arg_float(args[13]);
    if (col == 0 || w <= 0 || h <= 0) return;
    double r0 = std::max(0.0, r - rw);
    double rr = r * r;
    double r02 = r0 * r0;
    double scx = ptx + cx * pfx;
    double ax = ptx + (cx - r) * pfx;
    double bx = ptx + (cx + r) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), ox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), ox + w - 1);
    int sy0 = std::max((int)std::floor(pty + cy - r), oy);
    int sy1 = std::min((int)std::ceil(pty + cy + r), oy + h - 1);
    if (sx0 > sx1 || sy0 > sy1) return;
    int32_t *C = arg_pi32(args[0]);
    bool opaque = !(al < 1.0);
    for (int sy = sy0; sy <= sy1; ++sy) {
        double dy = (double)sy + 0.5 - pty - cy;
        double dy2 = dy * dy;
        if (dy2 > rr) continue;
        double hw = std::sqrt(rr - dy2);
        int ex0 = std::max(sx0, (int)std::floor(scx - hw - 1.0));
        int ex1 = std::min(sx1, (int)std::ceil(scx + hw + 1.0));
        int row = (sy - oy) * w - ox;
        int by = (sy & 3) << 2;
        for (int sx = ex0; sx <= ex1; ++sx) {
            double dx = ((double)sx + 0.5 - ptx) * pfx - cx;
            double d2 = dx * dx + dy2;
            if (d2 > rr || d2 < r02) continue;
            if (opaque || al > BAYER[by | (sx & 3)]) C[row + sx] = col;
        }
    }
}

// =========================================================================
// Kernel 9: rect_const(C, w, h, ox, oy, ptx, pty, pfx, X0, Y0, X1, Y1, col, al)
// =========================================================================
static void fn_rect_const(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 14) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int w = (int)arg_int(args[1]);
    int h = (int)arg_int(args[2]);
    int ox = (int)arg_int(args[3]);
    int oy = (int)arg_int(args[4]);
    double ptx = arg_float(args[5]);
    double pty = arg_float(args[6]);
    double pfx = arg_float(args[7]);
    int X0 = (int)arg_int(args[8]);
    int Y0 = (int)arg_int(args[9]);
    int X1 = (int)arg_int(args[10]);
    int Y1 = (int)arg_int(args[11]);
    int32_t col = (int32_t)arg_int(args[12]);
    double al = arg_float(args[13]);
    if (col == 0 || X0 >= X1 || Y0 >= Y1 || w <= 0 || h <= 0) return;
    int32_t *C = arg_pi32(args[0]);
    bool opaque = !(al < 1.0);
    for (int yy = Y0; yy < Y1; ++yy) {
        int sy = (int)std::floor(pty + (double)yy + 0.5);
        int ry = sy - oy;
        if (ry < 0 || ry >= h) continue;
        int row = ry * w - ox;
        int by = (sy & 3) << 2;
        for (int xx = X0; xx < X1; ++xx) {
            int sx = (int)std::floor(ptx + ((double)xx + 0.5) * pfx);
            if (sx < ox || sx >= ox + w) continue;
            if (opaque || al > BAYER[by | (sx & 3)]) C[row + sx] = col;
        }
    }
}

// =========================================================================
// Kernel 10: beam_const(C, w, h, ox, oy, ptx, pty, pfx, x0, y0, x1, y1, width, col, al)
// =========================================================================
static void fn_beam_const(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 15) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int w = (int)arg_int(args[1]);
    int h = (int)arg_int(args[2]);
    int ox = (int)arg_int(args[3]);
    int oy = (int)arg_int(args[4]);
    double ptx = arg_float(args[5]);
    double pty = arg_float(args[6]);
    double pfx = arg_float(args[7]);
    double x0 = arg_float(args[8]);
    double y0 = arg_float(args[9]);
    double x1 = arg_float(args[10]);
    double y1 = arg_float(args[11]);
    double width = arg_float(args[12]);
    int32_t col = (int32_t)arg_int(args[13]);
    double al = arg_float(args[14]);
    if (col == 0 || w <= 0 || h <= 0) return;
    double r = width * 0.5;
    double rr = r * r;
    double dx = x1 - x0;
    double dy = y1 - y0;
    double L2 = dx * dx + dy * dy;
    if (L2 == 0.0) L2 = 1e-9;
    double inv_L2 = 1.0 / L2;
    double lx0 = std::min(x0, x1) - r;
    double lx1 = std::max(x0, x1) + r;
    double ly0 = std::min(y0, y1) - r;
    double ly1 = std::max(y0, y1) + r;
    double ax = ptx + lx0 * pfx;
    double bx = ptx + lx1 * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), ox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), ox + w - 1);
    int sy0 = std::max((int)std::floor(pty + ly0), oy);
    int sy1 = std::min((int)std::ceil(pty + ly1), oy + h - 1);
    if (sx0 > sx1 || sy0 > sy1) return;
    int32_t *C = arg_pi32(args[0]);
    bool opaque = !(al < 1.0);
    for (int sy = sy0; sy <= sy1; ++sy) {
        double y = (double)sy + 0.5 - pty;
        int row = (sy - oy) * w - ox;
        int by = (sy & 3) << 2;
        double y_y0_dy = (y - y0) * dy;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double x = ((double)sx + 0.5 - ptx) * pfx;
            double u = ((x - x0) * dx + y_y0_dy) * inv_L2;
            if (u < 0.0) u = 0.0;
            else if (u > 1.0) u = 1.0;
            double px = x0 + dx * u - x;
            double py = y0 + dy * u - y;
            if (px * px + py * py > rr) continue;
            if (opaque || al > BAYER[by | (sx & 3)]) C[row + sx] = col;
        }
    }
}

// =========================================================================
// Kernel 11: weather_field(out_d, w, h, cells_i32, ncells, seed)
// =========================================================================
static void fn_weather_field(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 6) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int w = (int)arg_int(args[1]);
    int h = (int)arg_int(args[2]);
    int ncells = (int)arg_int(args[4]);
    int64_t seed = arg_int(args[5]);
    if (w <= 0 || h <= 0 || ncells <= 0) return;
    double *d = arg_pf64(args[0]);
    const int32_t *cells = arg_pi32_const(args[3]);
    std::memset(d, 0, (size_t)w * (size_t)h * sizeof(double));
    double amp = 0.5;
    double total = 0.0;
    std::vector<int> ix0_a(w), ix1_a(w);
    std::vector<double> su_a(w);
    std::vector<double> lat;
    for (int ci = 0; ci < ncells; ++ci) {
        int nv = cells[ci];
        double cs = (double)w / (double)nv;
        int rows = std::max(1, (int)std::floor((double)h / cs + 0.5));
        lat.resize((size_t)rows * (size_t)nv);
        for (int ly = 0; ly < rows; ++ly) {
            int rbase = ly * nv;
            for (int lx = 0; lx < nv; ++lx) {
                lat[rbase + lx] = h4(lx, ly, seed, nv);
            }
        }
        for (int x = 0; x < w; ++x) {
            double gx = (double)x / cs;
            int ix = (int)std::floor(gx);
            double u = gx - (double)ix;
            ix0_a[x] = ix;
            ix1_a[x] = (ix + 1) % nv;
            su_a[x] = u * u * (3.0 - 2.0 * u);
        }
        double row_scale = (double)rows / (double)h;
        for (int y = 0; y < h; ++y) {
            double gy = (double)y * row_scale;
            int iy = (int)std::floor(gy);
            double v = gy - (double)iy;
            double sv = v * v * (3.0 - 2.0 * v);
            const double *r0 = &lat[iy * nv];
            const double *r1 = &lat[((iy + 1) % rows) * nv];
            double *dst = &d[y * w];
            for (int x = 0; x < w; ++x) {
                int i0 = ix0_a[x];
                int i1 = ix1_a[x];
                double su = su_a[x];
                double top = r0[i0] + (r0[i1] - r0[i0]) * su;
                double bot = r1[i0] + (r1[i1] - r1[i0]) * su;
                dst[x] += (top + (bot - top) * sv) * amp;
            }
        }
        total += amp;
        amp *= 0.5;
    }
    double inv_total = 1.0 / total;
    int n = w * h;
    for (int i = 0; i < n; ++i) d[i] *= inv_total;
}

// =========================================================================
// Kernel 12: fbm_row(out_d, x0, dx, count, y, seed, oct)
// =========================================================================
static void fn_fbm_row(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    double x0 = arg_float(args[1]);
    double dx = arg_float(args[2]);
    int count = (int)arg_int(args[3]);
    double y = arg_float(args[4]);
    int64_t seed = arg_int(args[5]);
    int oct = (int)arg_int(args[6]);
    if (count <= 0) return;
    double *out = arg_pf64(args[0]);
    double amp = 0.5;
    double norm = 0.0;
    double sx = x0;
    double sdx = dx;
    double sy = y;
    for (int o = 0; o < oct; ++o) {
        int iy = (int)std::floor(sy);
        double fy = sy - (double)iy;
        double uy = fy * fy * (3.0 - 2.0 * fy);
        int64_t iseed = seed + (int64_t)o * 101;
        int prev_ix = -2147483647;
        double a = 0.0, ba = 0.0, c = 0.0, dc = 0.0;
        for (int i = 0; i < count; ++i) {
            double tx = sx + sdx * (double)i;
            int ix = (int)std::floor(tx);
            if (ix != prev_ix) {
                prev_ix = ix;
                a = h3(ix, iy, iseed);
                ba = h3(ix + 1, iy, iseed) - a;
                c = h3(ix, iy + 1, iseed);
                dc = h3(ix + 1, iy + 1, iseed) - c;
            }
            double fx = tx - (double)ix;
            double ux = fx * fx * (3.0 - 2.0 * fx);
            double ab = a + ba * ux;
            double cd = c + dc * ux;
            double v = ((ab + (cd - ab) * uy) * 2.0 - 1.0) * amp;
            if (o == 0) out[i] = v;
            else out[i] += v;
        }
        norm += amp;
        sx *= 2.03;
        sdx *= 2.03;
        sy *= 2.03;
        amp *= 0.5;
    }
    double inv_n = 1.0 / norm;
    for (int i = 0; i < count; ++i) out[i] *= inv_n;
}

// =========================================================================
// Kernel 13: tile_fbm_row(out_d, x0, dx, count, y, px, py, seed, oct)
// =========================================================================
static void fn_tile_fbm_row(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 9) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    double x0 = arg_float(args[1]);
    double dx = arg_float(args[2]);
    int count = (int)arg_int(args[3]);
    double y = arg_float(args[4]);
    int px = (int)arg_int(args[5]);
    int py = (int)arg_int(args[6]);
    int64_t seed = arg_int(args[7]);
    int oct = (int)arg_int(args[8]);
    if (count <= 0) return;
    double *out = arg_pf64(args[0]);
    double amp = 0.5;
    double norm = 0.0;
    double k = 1.0;
    for (int o = 0; o < oct; ++o) {
        double ty = y * k;
        int iy = (int)std::floor(ty);
        double fy = ty - (double)iy;
        double uy = fy * fy * (3.0 - 2.0 * fy);
        int ipx = (int)(px * k);
        int ipy = (int)(py * k);
        int64_t iseed = seed + (int64_t)o * 101;
        int y0 = ipy != 0 ? (((iy % ipy) + ipy) % ipy) : iy;
        int y1 = ipy != 0 ? ((((iy + 1) % ipy) + ipy) % ipy) : (iy + 1);
        int prev_ix = -2147483647;
        double a = 0.0, ba = 0.0, c = 0.0, dc = 0.0;
        double sx = x0 * k;
        double sdx = dx * k;
        for (int i = 0; i < count; ++i) {
            double tx = sx + sdx * (double)i;
            int ix = (int)std::floor(tx);
            if (ix != prev_ix) {
                prev_ix = ix;
                int rx0 = ipx != 0 ? (((ix % ipx) + ipx) % ipx) : ix;
                int rx1 = ipx != 0 ? ((((ix + 1) % ipx) + ipx) % ipx) : (ix + 1);
                a = h3(rx0, y0, iseed);
                ba = h3(rx1, y0, iseed) - a;
                c = h3(rx0, y1, iseed);
                dc = h3(rx1, y1, iseed) - c;
            }
            double fx = tx - (double)ix;
            double ux = fx * fx * (3.0 - 2.0 * fx);
            double ab = a + ba * ux;
            double cd = c + dc * ux;
            double v = ((ab + (cd - ab) * uy) * 2.0 - 1.0) * amp;
            if (o == 0) out[i] = v;
            else out[i] += v;
        }
        norm += amp;
        amp *= 0.5;
        k *= 2.0;
    }
    double inv_n = 1.0 / norm;
    for (int i = 0; i < count; ++i) out[i] *= inv_n;
}

// =========================================================================
// Kernel 14: weather_storm_veil(C, fd, w, h, ox, oy, ptx, pty, pfx, pfade, shift, slant, bx1, flash, c1, glow_col)
// =========================================================================
static void fn_weather_storm_veil(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 16) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    const double *fd = arg_pf64_const(args[1]);
    int PW = (int)arg_int(args[2]);
    int PH = (int)arg_int(args[3]);
    int pox = (int)arg_int(args[4]);
    int poy = (int)arg_int(args[5]);
    double ptx = arg_float(args[6]);
    double pty = arg_float(args[7]);
    double pfx = arg_float(args[8]);
    double pfade = arg_float(args[9]);
    double shift = arg_float(args[10]);
    double slant = arg_float(args[11]);
    double bx1 = arg_float(args[12]);
    double f = arg_float(args[13]);
    uint32_t c1 = (uint32_t)arg_int(args[14]);
    uint32_t glow_col = (uint32_t)arg_int(args[15]);
    int sx0_i = (int)std::floor(ptx + (-160.0 + 0.5) * pfx);
    int step_x = pfx > 0.0 ? 1 : -1;
    bool full_x = (step_x == 1 && sx0_i == pox && PW >= 320);
    bool flash_on = f > 0.05;
    uint32_t c1rgb = c1 & 0xFFFFFFu;
    int c1r = (int)(c1 & 255u);
    int c1g = (int)((c1 >> 8) & 255u);
    int c1b = (int)((c1 >> 16) & 255u);
    int dgr = (int)(glow_col & 255u) - c1r;
    int dgg = (int)((glow_col >> 8) & 255u) - c1g;
    int dgb = (int)((glow_col >> 16) & 255u) - c1b;
    for (int yy = -170; yy < 1; ++yy) {
        double y = (double)yy + 0.5;
        int ry = (int)std::floor(pty + y) - poy;
        if (ry < 0 || ry >= PH) continue;
        int row = ry * PW;
        double fv = y * 0.16 + 7.0;
        int fy0 = (int)std::floor(fv);
        double ffy = fv - (double)fy0;
        int uy0 = (fy0 & 127) << 8;
        int uy1 = ((fy0 + 1) & 127) << 8;
        double y_sl = y * slant;
        int rx = sx0_i - pox;
        for (int i = 0; i < 320; ++i) {
            int cur_rx = full_x ? i : rx;
            rx += step_x;
            if (!full_x && (cur_rx < 0 || cur_rx >= PW)) continue;
            double x = (double)i - 159.5;
            double fu = (x - y_sl) * 1.9 - shift;
            int fx0 = (int)std::floor(fu);
            double ffx = fu - (double)fx0;
            int ux0 = fx0 & 255;
            int ux1 = (fx0 + 1) & 255;
            double fa = fd[uy0 + ux0];
            double fb = fd[uy0 + ux1];
            double fc = fd[uy1 + ux0];
            double fe = fd[uy1 + ux1];
            double n = fa + (fb - fa) * ffx + (fc - fa + (fa - fb - fc + fe) * ffx) * ffy;
            double dens = std::clamp(0.45 + (n - 0.5) * 2.6, 0.0, 1.0);
            uint32_t cc = c1;
            if (flash_on) {
                double mk = std::min(1.0, f * dens * 0.7 * std::max(0.25, 1.0 - std::fabs(x - bx1) / 220.0));
                uint32_t mr = (uint32_t)(int)(c1r + dgr * mk) & 255u;
                uint32_t mg = (uint32_t)(int)(c1g + dgg * mk) & 255u;
                uint32_t mb = (uint32_t)(int)(c1b + dgb * mk) & 255u;
                cc = 0xFF000000u | (mb << 16) | (mg << 8) | mr;
            }
            double aa = (0.4 + 0.38 * dens) * pfade;
            if (!(aa > 0.004)) continue;
            int j = row + cur_rx;
            int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (flash_on ? (cc & 0xFFFFFFu) : c1rgb));
            blend_px_inline(C, j, cc, (double)((cc >> 16) & 255u), (double)((cc >> 8) & 255u), (double)(cc & 255u), aa, 1.0 - aa, emp);
        }
    }
}

// =========================================================================
// Kernel 15: weather_god_rays(C, L, lx0, lx1, str_b, cc_i32, lp_i32, sc_f64, si_f64, sk_f64, w, h, ox, oy, ptx, pty, pfx, pfade, lk) -> 1 if lit
// =========================================================================
static void fn_weather_god_rays(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 19) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *str_b = arg_pf64_const(args[4]);
    const int32_t *Cc = arg_pi32_const(args[5]);
    const int32_t *Lp = arg_pi32_const(args[6]);
    const double *SC = arg_pf64_const(args[7]);
    const double *SI = arg_pf64_const(args[8]);
    const double *SK = arg_pf64_const(args[9]);
    int PW = (int)arg_int(args[10]);
    int PH = (int)arg_int(args[11]);
    int pox = (int)arg_int(args[12]);
    int poy = (int)arg_int(args[13]);
    double ptx = arg_float(args[14]);
    double pty = arg_float(args[15]);
    double pfx = arg_float(args[16]);
    double pfade = arg_float(args[17]);
    double lk = arg_float(args[18]);
    constexpr double SX = -230.0, SY = -300.0;
    const double AX = std::cos(0.94), AY = std::sin(0.94);
    const double NX = -AY, NY = AX;
    uint32_t c0 = (uint32_t)Cc[0];
    uint32_t c0rgb = c0 & 0xFFFFFFu;
    double c0r = (double)((c0 >> 16) & 255u);
    double c0g = (double)((c0 >> 8) & 255u);
    double c0b = (double)(c0 & 255u);
    uint32_t c4 = (uint32_t)Cc[4];
    double c4r = (double)(c4 & 255u);
    double c4g = (double)((c4 >> 8) & 255u);
    double c4b = (double)((c4 >> 16) & 255u);
    int sx0_i = (int)std::floor(ptx + (-160.0 + 0.5) * pfx);
    int step_x = pfx > 0.0 ? 1 : -1;
    bool full_x = (step_x == 1 && sx0_i == pox && PW >= 320);
    bool any_lit = false;
    for (int yi = -170; yi < 10; ++yi) {
        double y = (double)yi + 0.5;
        int ry = (int)std::floor(pty + y) - poy;
        if (ry < 0 || ry >= PH) continue;
        int row = ry * PW;
        bool on_floor = y > 0.0;
        double dy = y - SY;
        double air_a = (on_floor ? 0.8 : 0.66) * pfade;
        int32_t air_empty = (int32_t)((((uint32_t)(int)(air_a * 255.0) & 255u) << 24) | c0rgb);
        double boost = on_floor ? 1.6 : 1.0;
        double lk_m = (on_floor ? 0.32 : 0.26) * lk;
        const int32_t *pal_arr = on_floor ? Cc : Lp;
        double r = (-159.5 - SX) * AX + dy * AY;
        double nn = (-159.5 - SX) * NX + dy * NY;
        int rx = sx0_i - pox;
        bool row_lit = false;
        for (int i = 0; i < 320; ++i) {
            int cur_rx = full_x ? i : rx;
            rx += step_x;
            if (full_x || (cur_rx >= 0 && cur_rx < PW)) {
                double ang = nn / r;
                double e = 0.0;
                for (int b = 0; b < 6; ++b) {
                    double q = (ang - SC[b]) * SI[b];
                    if (q > -1.0 && q < 1.0) {
                        double w0 = 1.0 - q * q;
                        e += SK[b] * w0 * std::sqrt(w0);
                    }
                }
                int j = row + cur_rx;
                bool hit = false;
                if (e > 0.0) {
                    double fall = 1.35 - (r - 200.0) / 330.0;
                    int si = (int)((ang + 0.36) * 700.0);
                    if (si < 0) si = 0;
                    else if (si > 511) si = 511;
                    double fi = std::clamp(fall, 0.0, 1.0) * (0.7 + 0.45 * str_b[si]) * boost;
                    e *= fi;
                    if (e >= 0.06) {
                        hit = true;
                        int lv = e > 1.05 ? 6 : (e > 0.78 ? 5 : (e > 0.52 ? 4 : (e > 0.3 ? 3 : 2)));
                        uint32_t cc = (uint32_t)pal_arr[lv];
                        double aa = (on_floor ? 0.85 : std::min(0.78, 0.12 + e * 0.5)) * pfade;
                        if (aa > 0.004) {
                            int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (cc & 0xFFFFFFu));
                            blend_px_inline(C, j, cc, (double)((cc >> 16) & 255u), (double)((cc >> 8) & 255u), (double)(cc & 255u), aa, 1.0 - aa, emp);
                        }
                        double k2 = e * lk_m;
                        if (k2 > 0.004) {
                            add_light_px(L, j, c4r, c4g, c4b, k2, false);
                            row_lit = true;
                        }
                    }
                }
                if (!hit && air_a > 0.004) {
                    blend_px_inline(C, j, c0, c0r, c0g, c0b, air_a, 1.0 - air_a, air_empty);
                }
            }
            r += AX;
            nn += NX;
        }
        if (row_lit) {
            lx0[ry] = 0;
            lx1[ry] = PW - 1;
            any_lit = true;
        }
    }
    ret_int(r_ret, any_lit ? 1 : 0);
}

// =========================================================================
// Kernel 16: weather_fog_bank(C, L, lx0, lx1, fd, gd, br, params_f64, cols_i32, w, h, ox, oy, ptx, pty, pfx, pfade, lk) -> 1 if lit
// params_f64: [b_top, b_base, b_bot, b_sx, b_sy, b_alpha, b_warp, drift, boil, gu_off, lk_b2, lk_cr, bot_e0, bot_e1]
// cols_i32: [tn0, tn1, tn2, crest, c5, c6, b_cf, ya, yb]
// =========================================================================
static void fn_weather_fog_bank(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 18) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *fd = arg_pf64_const(args[4]);
    const double *gd = arg_pf64_const(args[5]);
    const double *br_b = arg_pf64_const(args[6]);
    const double *pf = arg_pf64_const(args[7]);
    const int32_t *ci = arg_pi32_const(args[8]);
    int PW = (int)arg_int(args[9]);
    int PH = (int)arg_int(args[10]);
    int pox = (int)arg_int(args[11]);
    int poy = (int)arg_int(args[12]);
    double ptx = arg_float(args[13]);
    double pty = arg_float(args[14]);
    double pfx = arg_float(args[15]);
    double pfade = arg_float(args[16]);
    double lk = arg_float(args[17]);

    double b_top = pf[0], b_base = pf[1], b_sx = pf[3], b_sy = pf[4], b_alpha = pf[5], b_warp = pf[6];
    double drift = pf[7], boil = pf[8], gu_off = pf[9], lk_b2 = pf[10], lk_cr = pf[11], bot_e0 = pf[12], bot_e1 = pf[13];
    double inv_top = 1.0 / (b_base - b_top);
    double inv_bot = 1.0 / (bot_e1 - bot_e0);
    uint32_t tn0 = (uint32_t)ci[0], tn1 = (uint32_t)ci[1], tn2 = (uint32_t)ci[2], crest = (uint32_t)ci[3];
    uint32_t c5 = (uint32_t)ci[4], c6 = (uint32_t)ci[5];
    int b_cf = ci[6], ya = ci[7], yb = ci[8];
    double c5r = (double)(c5 & 255u), c5g = (double)((c5 >> 8) & 255u), c5b = (double)((c5 >> 16) & 255u);
    double c6r = (double)(c6 & 255u), c6g = (double)((c6 >> 8) & 255u), c6b = (double)((c6 >> 16) & 255u);
    double a_cr = b_alpha * 0.95 * pfade;
    double a_b0 = b_alpha * 0.55 * pfade;
    double a_b1 = b_alpha * 0.80 * pfade;
    double a_b2 = b_alpha * 1.05 * pfade;
    int32_t e_cr = (int32_t)((((uint32_t)(int)(a_cr * 255.0) & 255u) << 24) | (crest & 0xFFFFFFu));
    int32_t e_b0 = (int32_t)((((uint32_t)(int)(a_b0 * 255.0) & 255u) << 24) | (tn0 & 0xFFFFFFu));
    int32_t e_b1 = (int32_t)((((uint32_t)(int)(a_b1 * 255.0) & 255u) << 24) | (tn1 & 0xFFFFFFu));
    int32_t e_b2 = (int32_t)((((uint32_t)(int)(a_b2 * 255.0) & 255u) << 24) | (tn2 & 0xFFFFFFu));
    int sx0_i = (int)std::floor(ptx + (-160.0 + 0.5) * pfx);
    int step_x = pfx > 0.0 ? 1 : -1;
    bool full_x = (step_x == 1 && sx0_i == pox && PW >= 320);

    double p1[320] = {}, p2[320] = {}, warp_b[320];
    double *p1p = p1, *p2p = p2;
    bool any_lit = false;
    (void)lk;
    for (int yi = ya; yi <= yb; ++yi) {
        double y = (double)yi + 0.5;
        double s1 = std::clamp((y - b_top) * inv_top, 0.0, 1.0);
        double s2 = std::clamp((y - bot_e0) * inv_bot, 0.0, 1.0);
        double prof = (s1 * s1 * (3.0 - 2.0 * s1)) * (1.0 - s2 * s2 * (3.0 - 2.0 * s2));
        if (prof <= 0.01) {
            std::memset(p2p, 0, sizeof(p1));
            std::swap(p1p, p2p);
            continue;
        }
        double gv = y * 0.5 + boil;
        int g_y = (int)std::floor(gv);
        double g_fy = gv - (double)g_y;
        int g_y0 = (g_y & 127) << 8;
        int g_y1 = ((g_y + 1) & 127) << 8;
        for (int i = 0; i < 320; i += 2) {
            double gu = (double)i * 0.35 + gu_off;
            int gx = (int)std::floor(gu);
            double gfx = gu - (double)gx;
            int gx0 = gx & 255, gx1 = (gx + 1) & 255;
            double ga = gd[g_y0 + gx0], gb = gd[g_y0 + gx1], gc = gd[g_y1 + gx0], ge = gd[g_y1 + gx1];
            double wv = ga + (gb - ga) * gfx + (gc - ga + (ga - gb - gc + ge) * gfx) * g_fy - 0.5;
            warp_b[i] = wv;
            warp_b[i + 1] = wv;
        }
        double prof_a = prof * 0.72;
        double prof_m = 0.6 + 0.5 * prof;
        int ry = (int)std::floor(pty + y) - poy;
        bool in_y = (ry >= 0 && ry < PH);
        int row = ry * PW;
        int by = (yi & 3) << 2;
        int rx = sx0_i - pox;
        bool row_lit = false;
        for (int i2 = 0; i2 < 320; ++i2) {
            int cur_rx = full_x ? i2 : rx;
            rx += step_x;
            double xx = (double)i2 - 159.5;
            double wv = warp_b[i2];
            double fu = xx * b_sx + drift + wv * b_warp;
            double fv = (y + br_b[i2]) * b_sy + wv * 8.0;
            int fx0 = (int)std::floor(fu), fy0 = (int)std::floor(fv);
            double ffx = fu - (double)fx0, ffy = fv - (double)fy0;
            int ux0 = fx0 & 255, ux1 = (fx0 + 1) & 255;
            int uy0 = (fy0 & 127) << 8, uy1 = ((fy0 + 1) & 127) << 8;
            double fa = fd[uy0 + ux0], fb = fd[uy0 + ux1], fc = fd[uy1 + ux0], fe = fd[uy1 + ux1];
            double smp = fa + (fb - fa) * ffx + (fc - fa + (fa - fb - fc + fe) * ffx) * ffy;
            double nn = std::clamp((smp - 0.5) * 2.6 + 0.5, 0.0, 1.0) - 0.5;
            double f = (prof_a + nn * 0.95) * prof_m;
            double above = p2p[i2];
            p2p[i2] = f;
            if (f <= 0.3 || !in_y) continue;
            if (!full_x && (cur_rx < 0 || cur_rx >= PW)) continue;
            double th = BAYER[by | (i2 & 3)] * 0.06;
            int band = f > 0.7 + th ? 2 : (f > 0.5 + th ? 1 : 0);
            int solid = f > 0.7 ? 2 : (f > 0.5 ? 1 : 0);
            uint32_t cc;
            double aa;
            int32_t emp;
            double lr_s = 0.0, lg_s = 0.0, lb_s = 0.0, k2 = 0.0;
            double t_sol = solid == 2 ? 0.7 : (solid == 1 ? 0.5 : 0.3);
            if (solid >= b_cf && above < t_sol) {
                cc = crest; aa = a_cr; emp = e_cr; lr_s = c6r; lg_s = c6g; lb_s = c6b; k2 = lk_cr;
            } else if (band == 2) {
                cc = tn2; aa = a_b2; emp = e_b2; lr_s = c5r; lg_s = c5g; lb_s = c5b; k2 = lk_b2;
            } else if (band == 1) {
                cc = tn1; aa = a_b1; emp = e_b1;
            } else {
                cc = tn0; aa = a_b0; emp = e_b0;
            }
            int j = row + cur_rx;
            if (aa > 0.004) {
                blend_px_inline(C, j, cc, (double)((cc >> 16) & 255u), (double)((cc >> 8) & 255u), (double)(cc & 255u), aa, 1.0 - aa, emp);
            }
            if (k2 > 0.004) {
                add_light_px(L, j, lr_s, lg_s, lb_s, k2, false);
                row_lit = true;
            }
        }
        std::swap(p1p, p2p);
        if (row_lit) {
            lx0[ry] = 0;
            lx1[ry] = PW - 1;
            any_lit = true;
        }
    }
    ret_int(r_ret, any_lit ? 1 : 0);
}

// =========================================================================
// Kernel 17: weather_fog_streaks(C, L, lx0, lx1, fd, w, h, ox, oy, ptx, pty, pfx, pfade, lk, y0, y1, sx, drift, c4, c5) -> 1 if lit
// =========================================================================
static void fn_weather_fog_streaks(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 20) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *fd = arg_pf64_const(args[4]);
    int PW = (int)arg_int(args[5]), PH = (int)arg_int(args[6]);
    int pox = (int)arg_int(args[7]), poy = (int)arg_int(args[8]);
    double ptx = arg_float(args[9]), pty = arg_float(args[10]), pfx = arg_float(args[11]);
    double pfade = arg_float(args[12]), lk = arg_float(args[13]);
    double y0 = arg_float(args[14]), y1 = arg_float(args[15]);
    double sx_s = arg_float(args[16]), drift = arg_float(args[17]);
    uint32_t c4 = (uint32_t)arg_int(args[18]), c5 = (uint32_t)arg_int(args[19]);
    double c5r = (double)(c5 & 255u), c5g = (double)((c5 >> 8) & 255u), c5b = (double)((c5 >> 16) & 255u);
    int sx0_i = (int)std::floor(ptx + (-160.0 + 0.5) * pfx);
    int step_x = pfx > 0.0 ? 1 : -1;
    bool full_x = (step_x == 1 && sx0_i == pox && PW >= 320);
    bool any_lit = false;
    for (int yi = (int)y0; yi <= (int)y1; ++yi) {
        double y = (double)yi + 0.5;
        double s1 = std::clamp((y - y0) / 10.0, 0.0, 1.0);
        double s2 = std::clamp((y - (y1 - 10.0)) / 10.0, 0.0, 1.0);
        double env = (s1 * s1 * (3.0 - 2.0 * s1)) * (1.0 - s2 * s2 * (3.0 - 2.0 * s2));
        if (env <= 0.0) continue;
        int ry = (int)std::floor(pty + y) - poy;
        if (ry < 0 || ry >= PH) continue;
        int row = ry * PW;
        double fv = y * 6.5 + 30.0;
        int fy0 = (int)std::floor(fv);
        double ffy = fv - (double)fy0;
        int uy0 = (fy0 & 127) << 8, uy1 = ((fy0 + 1) & 127) << 8;
        int rx = sx0_i - pox;
        bool row_lit = false;
        for (int i = 0; i < 320; ++i) {
            int cur_rx = full_x ? i : rx;
            rx += step_x;
            double fu = ((double)i - 159.5) * sx_s + drift;
            int fx0 = (int)std::floor(fu);
            double ffx = fu - (double)fx0;
            int ux0 = fx0 & 255, ux1 = (fx0 + 1) & 255;
            double fa = fd[uy0 + ux0], fb = fd[uy0 + ux1], fc = fd[uy1 + ux0], fe = fd[uy1 + ux1];
            double smp = fa + (fb - fa) * ffx + (fc - fa + (fa - fb - fc + fe) * ffx) * ffy;
            double s = (smp - 0.64) * 3.0 * env;
            if (s <= 0.05) continue;
            if (!full_x && (cur_rx < 0 || cur_rx >= PW)) continue;
            int j = row + cur_rx;
            uint32_t cc = s > 0.35 ? c5 : c4;
            double aa = std::min(0.4, s) * pfade;
            if (aa > 0.004) {
                int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (cc & 0xFFFFFFu));
                blend_px_inline(C, j, cc, (double)((cc >> 16) & 255u), (double)((cc >> 8) & 255u), (double)(cc & 255u), aa, 1.0 - aa, emp);
            }
            double k2 = s * 0.05 * lk;
            if (k2 > 0.004) {
                add_light_px(L, j, c5r, c5g, c5b, k2, false);
                row_lit = true;
            }
        }
        if (row_lit) {
            lx0[ry] = 0;
            lx1[ry] = PW - 1;
            any_lit = true;
        }
    }
    ret_int(r_ret, any_lit ? 1 : 0);
}

// =========================================================================
// Kernel 18: weather_blizzard_sheets(C, L, lx0, lx1, fd, wv_b, gx_b, w, h, ox, oy, ptx, pty, pfx, pfade, lk, is_near, y0_i, sy_s, th, shift, col_c, col_h, col_c5) -> 1 if lit
// =========================================================================
static void fn_weather_blizzard_sheets(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 24) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *fd = arg_pf64_const(args[4]);
    const double *wv_b = arg_pf64_const(args[5]);
    const double *gx_b = arg_pf64_const(args[6]);
    int PW = (int)arg_int(args[7]), PH = (int)arg_int(args[8]);
    int pox = (int)arg_int(args[9]), poy = (int)arg_int(args[10]);
    double ptx = arg_float(args[11]), pty = arg_float(args[12]), pfx = arg_float(args[13]);
    double pfade = arg_float(args[14]), lk = arg_float(args[15]);
    bool is_near = arg_bool(args[16]);
    int y0_i = (int)arg_int(args[17]);
    double sy_s = arg_float(args[18]), th = arg_float(args[19]), shift = arg_float(args[20]);
    uint32_t col_c = (uint32_t)arg_int(args[21]), col_h = (uint32_t)arg_int(args[22]), col_c5 = (uint32_t)arg_int(args[23]);
    uint32_t c_rgb = col_c & 0xFFFFFFu, h_rgb = col_h & 0xFFFFFFu;
    double c_16 = (double)((col_c >> 16) & 255u), c_8 = (double)((col_c >> 8) & 255u), c_0 = (double)(col_c & 255u);
    double h_16 = (double)((col_h >> 16) & 255u), h_8 = (double)((col_h >> 8) & 255u), h_0 = (double)(col_h & 255u);
    double c5r = (double)(col_c5 & 255u), c5g = (double)((col_c5 >> 8) & 255u), c5b = (double)((col_c5 >> 16) & 255u);
    int sx0_i = (int)std::floor(ptx + (-160.0 + 0.5) * pfx);
    int step_x = pfx > 0.0 ? 1 : -1;
    bool full_x = (step_x == 1 && sx0_i == pox && PW >= 320);
    bool any_lit = false;
    for (int yi = y0_i; yi < 5; ++yi) {
        double y = (double)yi + 0.5;
        int ry = (int)std::floor(pty + y) - poy;
        if (ry < 0 || ry >= PH) continue;
        int row = ry * PW;
        double fade_y = 1.0;
        if (is_near) {
            double sf = std::clamp((y + 110.0) / 70.0, 0.0, 1.0);
            fade_y = sf * sf * (3.0 - 2.0 * sf);
        }
        int rx = sx0_i - pox;
        bool row_lit = false;
        double y_mul = 2.2 * fade_y;
        for (int i = 0; i < 320; ++i) {
            int cur_rx = full_x ? i : rx;
            rx += step_x;
            if (!full_x && (cur_rx < 0 || cur_rx >= PW)) continue;
            double fu = (double)(i - 160) * 0.16 - shift;
            double fv = (y + wv_b[i]) * sy_s + 40.0;
            int fx0 = (int)std::floor(fu), fy0 = (int)std::floor(fv);
            double ffx = fu - (double)fx0, ffy = fv - (double)fy0;
            int ux0 = fx0 & 255, ux1 = (fx0 + 1) & 255;
            int uy0 = (fy0 & 127) << 8, uy1 = ((fy0 + 1) & 127) << 8;
            double fa = fd[uy0 + ux0], fb = fd[uy0 + ux1], fc = fd[uy1 + ux0], fe = fd[uy1 + ux1];
            double n = fa + (fb - fa) * ffx + (fc - fa + (fa - fb - fc + fe) * ffx) * ffy;
            if (is_near && n <= th) continue;
            double g = gx_b[i];
            double d = (n - th) * y_mul * (0.35 + g);
            bool use_c;
            double aa;
            if (is_near) {
                if (d <= 0.02) continue;
                use_c = true;
                aa = std::min(0.5, d) * pfade;
            } else {
                use_c = d > 0.08;
                aa = (0.3 + 0.12 * g + std::min(0.42, std::max(0.0, d))) * pfade;
            }
            int j = row + cur_rx;
            if (aa > 0.004) {
                int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (use_c ? c_rgb : h_rgb));
                blend_px_inline(C, j, use_c ? col_c : col_h, use_c ? c_16 : h_16, use_c ? c_8 : h_8, use_c ? c_0 : h_0, aa, 1.0 - aa, emp);
            }
            if (d > 0.05) {
                double k2 = d * 0.08 * lk;
                if (k2 > 0.004) {
                    add_light_px(L, j, c5r, c5g, c5b, k2, false);
                    row_lit = true;
                }
            }
        }
        if (row_lit) {
            lx0[ry] = 0;
            lx1[ry] = PW - 1;
            any_lit = true;
        }
    }
    ret_int(r_ret, any_lit ? 1 : 0);
}

// =========================================================================
// Kernel 19: weather_aurora_blur(src, tmp, dst, W, H, r)
// =========================================================================
static void fn_weather_aurora_blur(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 6) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const double *src = arg_pf64_const(args[0]);
    double *tmp = arg_pf64(args[1]);
    double *dst = arg_pf64(args[2]);
    int W = (int)arg_int(args[3]), H = (int)arg_int(args[4]), r = (int)arg_int(args[5]);
    double inv_n = 1.0 / (double)(2 * r + 1);
    for (int y = 0; y < H; ++y) {
        double acc = 0.0;
        int o = y * W;
        for (int x = -r; x < 0; ++x) acc += src[o + x + r];
        for (int x = 0; x <= r; ++x) { acc += src[o + x + r]; tmp[o + x] = acc * inv_n; }
        for (int x = r + 1; x < W - r; ++x) { acc += src[o + x + r] - src[o + x - r - 1]; tmp[o + x] = acc * inv_n; }
        for (int x = W - r; x < W; ++x) { acc -= src[o + x - r - 1]; tmp[o + x] = acc * inv_n; }
    }
    for (int x = 0; x < W; ++x) {
        double acc = 0.0;
        for (int y = -r; y < 0; ++y) acc += tmp[(y + r) * W + x];
        for (int y = 0; y <= r; ++y) { acc += tmp[(y + r) * W + x]; dst[y * W + x] = acc * inv_n; }
        for (int y = r + 1; y < H - r; ++y) { acc += tmp[(y + r) * W + x] - tmp[(y - r - 1) * W + x]; dst[y * W + x] = acc * inv_n; }
        for (int y = H - r; y < H; ++y) { acc -= tmp[(y - r - 1) * W + x]; dst[y * W + x] = acc * inv_n; }
    }
}

// =========================================================================
// Kernel 20: weather_aurora_draw(C, L, lx0, lx1, I, HV, BL, G, GM, U, w, h, ox, oy, ptx, pty, pfx, pfade, lk, y0) -> 1 if lit
// =========================================================================
static void fn_weather_aurora_draw(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 20) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *Ibuf = arg_pf64_const(args[4]);
    const double *HVbuf = arg_pf64_const(args[5]);
    const double *BLbuf = arg_pf64_const(args[6]);
    const int32_t *Gp = arg_pi32_const(args[7]);
    const int32_t *GMp = arg_pi32_const(args[8]);
    const int32_t *Up = arg_pi32_const(args[9]);
    int PW = (int)arg_int(args[10]), PH = (int)arg_int(args[11]);
    int pox = (int)arg_int(args[12]), poy = (int)arg_int(args[13]);
    double ptx = arg_float(args[14]), pty = arg_float(args[15]), pfx = arg_float(args[16]);
    double pfade = arg_float(args[17]), lk = arg_float(args[18]);
    int y0 = (int)arg_int(args[19]);
    uint32_t g4 = (uint32_t)Gp[4], u4 = (uint32_t)Up[4], gm4 = (uint32_t)GMp[4];
    int sx0_i = (int)std::floor(ptx + (-160.0 + 0.5) * pfx);
    int step_x = pfx > 0.0 ? 1 : -1;
    bool any_lit = false;
    for (int yi = y0; yi < -11; ++yi) {
        double y = (double)yi + 0.5;
        int sy = (int)std::floor(pty + y);
        int ry = sy - poy;
        if (ry < 0 || ry >= PH) continue;
        int row = ry * PW;
        int base = (yi - y0) * 320;
        int by = (yi & 3) << 2;
        int by_s = (sy & 3) << 2;
        int sx = sx0_i;
        bool row_lit = false;
        for (int xi = 0; xi < 320; ++xi) {
            int cur_sx = sx;
            sx += step_x;
            int idx = base + xi;
            double raw = Ibuf[idx];
            double bl = BLbuf[idx];
            double k = bl > 0.015 ? std::min(0.4, bl * 0.6) : 0.0;
            if (raw < 0.03 && k <= 0.0) continue;
            int rx = cur_sx - pox;
            if (rx < 0 || rx >= PW) continue;
            int j = row + rx;
            uint32_t lc = g4;
            if (raw >= 0.03) {
                double e = (raw * 1.5) / (1.0 + raw * 1.5);
                double v = HVbuf[idx] / raw;
                double th = e > 0.45 ? (BAYER[by | (xi & 3)] * 0.06) : 0.0;
                int lv = e > 0.86 + th ? 6 : (e > 0.72 + th ? 5 : (e > 0.56 + th ? 4 : (e > 0.4 + th ? 3 : (e > 0.24 ? 2 : 1))));
                if (v > 0.35 && lv > 5) lv = 5;
                uint32_t cc = (uint32_t)(v < 0.3 ? Gp[lv] : (v < 0.5 ? GMp[lv] : Up[lv]));
                if (lv >= 3) {
                    double aa = std::clamp((e - 0.3) * 2.2, 0.0, 1.0) * pfade;
                    if (lv < 5) {
                        if (aa > 0.004) {
                            int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (cc & 0xFFFFFFu));
                            blend_px_inline(C, j, cc, (double)((cc >> 16) & 255u), (double)((cc >> 8) & 255u), (double)(cc & 255u), aa, 1.0 - aa, emp);
                        }
                    } else if (!(aa < 1.0) || aa > BAYER[by_s | (cur_sx & 3)]) {
                        C[j] = (int32_t)cc;
                    }
                    lc = v < 0.4 ? g4 : u4;
                } else {
                    lc = (cc == (uint32_t)Gp[lv]) ? g4 : ((cc == (uint32_t)Up[lv]) ? u4 : gm4);
                }
                k += e * (lv >= 3 ? 0.28 : 0.72);
            }
            double k2 = k * lk;
            if (k2 > 0.004) {
                add_light_px(L, j, (double)(lc & 255u), (double)((lc >> 8) & 255u), (double)((lc >> 16) & 255u), k2, false);
                row_lit = true;
            }
        }
        if (row_lit) {
            lx0[ry] = 0;
            lx1[ry] = PW - 1;
            any_lit = true;
        }
    }
    ret_int(r_ret, any_lit ? 1 : 0);
}

// =========================================================================
// Kernel 21: explosions_puff(C, L, lx0, lx1, fr_i32, fr_n, sm_i32, w, h, ox, oy, ptx, pty, pfx, fd, lk, x, y, r, fire, glow, a, style, rim, seam, soft) -> packed ly0|(ly1<<16) or -1
// sm_i32: [sm0, sm1, sm2, sm3, sm4, sm3_g6, sm4_g6, sm3_g7, sm4_g7]
// =========================================================================
static void fn_explosions_puff(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 26) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *cbuf = arg_pi32(args[0]);
    int32_t *lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *FR = arg_pi32_const(args[4]);
    int n = (int)arg_int(args[5]);
    const int32_t *SM = arg_pi32_const(args[6]);
    int pw = (int)arg_int(args[7]), ph = (int)arg_int(args[8]);
    int pox = (int)arg_int(args[9]), poy = (int)arg_int(args[10]);
    double ptx = arg_float(args[11]), pty = arg_float(args[12]), pfx = arg_float(args[13]);
    double fd = arg_float(args[14]), lk = arg_float(args[15]);
    double x = arg_float(args[16]), y = arg_float(args[17]), r = arg_float(args[18]);
    double fire = arg_float(args[19]), glow = arg_float(args[20]), a = arg_float(args[21]);
    int style = (int)arg_int(args[22]);
    double rim = arg_float(args[23]), seam = arg_float(args[24]), soft = arg_float(args[25]);

    double ax = ptx + (x - r) * pfx, bx = ptx + (x + r) * pfx;
    int sx0 = std::max(pox, (int)std::floor(std::min(ax, bx)));
    int sx1 = std::min(pox + pw - 1, (int)std::ceil(std::max(ax, bx)));
    int sy0 = std::max(poy, (int)std::floor(pty + y - r));
    int sy1 = std::min(poy + ph - 1, (int)std::ceil(pty + y + r));
    if (sx0 > sx1 || sy0 > sy1) { ret_int(r_ret, -1); return; }
    double cx = ptx + x * pfx;
    double inv_r = 1.0 / r;
    int32_t sm0 = SM[0], sm1 = SM[1], sm2 = SM[2], sm3 = SM[3], sm4 = SM[4];
    int32_t sm3_g6 = SM[5], sm4_g6 = SM[6], sm3_g7 = SM[7], sm4_g7 = SM[8];
    bool has_fire = fire > 0.0;
    bool has_glow = glow > 0.0;
    int32_t fr4 = (n >= 8) ? FR[4] : 0;
    int32_t fr5 = (n >= 8) ? FR[5] : 0;
    int32_t fr6 = (n >= 8) ? FR[6] : 0;
    int32_t fr7 = (n >= 8) ? FR[7] : 0;
    double a_solid = a * fd;
    double a_rim = a * soft * fd;
    int ly_min = ph, ly_max = -1;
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
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel 22: explosions_pool(L, lx0, lx1, w, h, ox, oy, ptx, pty, pfx, x, y, rx, ry, col, k, fk) -> packed ly0|(ly1<<16) or -1
// =========================================================================
static void fn_explosions_pool(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 17) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *lbuf = arg_pi32(args[0]);
    int32_t *lx0 = arg_pi32(args[1]);
    int32_t *lx1 = arg_pi32(args[2]);
    int pw = (int)arg_int(args[3]), ph = (int)arg_int(args[4]);
    int pox = (int)arg_int(args[5]), poy = (int)arg_int(args[6]);
    double ptx = arg_float(args[7]), pty = arg_float(args[8]), pfx = arg_float(args[9]);
    double x = arg_float(args[10]), y = arg_float(args[11]), rx = arg_float(args[12]), ry = arg_float(args[13]);
    uint32_t ci = (uint32_t)arg_int(args[14]);
    double k = arg_float(args[15]), fk = arg_float(args[16]);
    double scx = ptx + x * pfx;
    double ax = ptx + (x - rx) * pfx, bx = ptx + (x + rx) * pfx;
    int sx0 = std::max(pox, (int)std::floor(std::min(ax, bx)));
    int sx1 = std::min(pox + pw - 1, (int)std::ceil(std::max(ax, bx)));
    int sy0 = std::max(poy, (int)std::floor(pty + y - ry));
    int sy1 = std::min(poy + ph - 1, (int)std::ceil(pty + y + ry));
    if (sx0 > sx1 || sy0 > sy1) { ret_int(r_ret, -1); return; }
    double cr = (double)(ci & 255u), cg = (double)((ci >> 8) & 255u), cb = (double)((ci >> 16) & 255u);
    double inv_rx = 1.0 / rx, inv_ry = 1.0 / ry;
    int ly_min = ph, ly_max = -1;
    for (int sy = sy0; sy <= sy1; ++sy) {
        double dy = ((double)sy + 0.5 - pty - y) * inv_ry;
        double dy2 = dy * dy;
        if (dy2 >= 1.0) continue;
        double hw = rx * std::sqrt(1.0 - dy2);
        int ex0 = std::max(sx0, (int)std::floor(scx - hw - 1.0));
        int ex1 = std::min(sx1, (int)std::ceil(scx + hw + 1.0));
        int ry0 = sy - poy;
        int row = ry0 * pw - pox;
        int rmin = pw, rmax = -1;
        for (int sx = ex0; sx <= ex1; ++sx) {
            double dx = (((double)sx + 0.5 - ptx) * pfx - x) * inv_rx;
            double d = dx * dx + dy2;
            if (d >= 1.0) continue;
            double f = 1.0 - std::sqrt(d);
            double kk = f * f * k * fk;
            if (!(kk > 0.004)) continue;
            add_light_px(lbuf, row + sx, cr, cg, cb, kk, false);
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
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel 23: line_const(C, w, h, ox, oy, sx, sy, ex, ey, col, al)
// =========================================================================
static void fn_line_const(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 11) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *cbuf = arg_pi32(args[0]);
    int pw = (int)arg_int(args[1]), ph = (int)arg_int(args[2]);
    int pox = (int)arg_int(args[3]), poy = (int)arg_int(args[4]);
    int sx = (int)arg_int(args[5]), sy = (int)arg_int(args[6]);
    int ex = (int)arg_int(args[7]), ey = (int)arg_int(args[8]);
    int32_t ci = (int32_t)arg_int(args[9]);
    double al = arg_float(args[10]);
    if (ci == 0 || pw <= 0 || ph <= 0) return;
    int dx = std::abs(ex - sx);
    int dy = -std::abs(ey - sy);
    int stepx = sx < ex ? 1 : -1;
    int stepy = sy < ey ? 1 : -1;
    int e = dx + dy;
    bool opaque = !(al < 1.0);
    for (;;) {
        if (opaque || al > BAYER[((sy & 3) << 2) | (sx & 3)]) {
            int px0 = sx - pox, py0 = sy - poy;
            if (px0 >= 0 && py0 >= 0 && px0 < pw && py0 < ph) cbuf[py0 * pw + px0] = ci;
        }
        if (sx == ex && sy == ey) break;
        int e2 = 2 * e;
        if (e2 >= dy) { e += dy; sx += stepx; }
        if (e2 <= dx) { e += dx; sy += stepy; }
    }
}

// =========================================================================
// Kernel 24: poly_const(C, pxs, pys, n, w, h, ox, oy, ptx, pty, pfx, sx0, sx1, sy0, sy1, col, al)
// =========================================================================
static void fn_poly_const(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 17) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *cbuf = arg_pi32(args[0]);
    const double *pxs = arg_pf64_const(args[1]);
    const double *pys = arg_pf64_const(args[2]);
    int n = (int)arg_int(args[3]);
    int pw = (int)arg_int(args[4]), ph = (int)arg_int(args[5]);
    int pox = (int)arg_int(args[6]), poy = (int)arg_int(args[7]);
    double ptx = arg_float(args[8]), pty = arg_float(args[9]), pfx = arg_float(args[10]);
    int sx0 = (int)arg_int(args[11]), sx1 = (int)arg_int(args[12]);
    int sy0 = (int)arg_int(args[13]), sy1 = (int)arg_int(args[14]);
    int32_t ci = (int32_t)arg_int(args[15]);
    double al = arg_float(args[16]);
    if (ci == 0 || n <= 0 || pw <= 0 || ph <= 0) return;
    bool opaque = !(al < 1.0);
    for (int sy = sy0; sy <= sy1; ++sy) {
        double ly = (double)sy + 0.5 - pty;
        int row = (sy - poy) * pw - pox;
        int by = (sy & 3) << 2;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double lx = ((double)sx + 0.5 - ptx) * pfx;
            bool inside = false;
            int j = n - 1;
            for (int i = 0; i < n; j = i++) {
                double yi = pys[i], yj = pys[j];
                if ((yi > ly) != (yj > ly) && lx < ((pxs[j] - pxs[i]) * (ly - yi)) / (yj - yi) + pxs[i]) {
                    inside = !inside;
                }
            }
            if (!inside) continue;
            if (opaque || al > BAYER[by | (sx & 3)]) cbuf[row + sx] = ci;
        }
    }
}

// =========================================================================
// Kernel 25: weather_aurora_curtain(I, HV, fd, prof, rays_out, params_f64, n_idx) -> ray count
// params_f64: [s0, s1, fold, flam, y, slope, amp, lam, rip, k_breath, height, hue, ph0, ph1, ph2, ph_rip, off1, off2, off3]
// rays_out: PackedFloat64Array resized to 4 * 512: [x, hem, h, k, ...]
// =========================================================================
static void fn_weather_aurora_curtain(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    double *Ibuf = arg_pf64(args[0]);
    double *HVbuf = arg_pf64(args[1]);
    const double *fd = arg_pf64_const(args[2]);
    const double *prof = arg_pf64_const(args[3]);
    double *rays_out = arg_pf64(args[4]);
    const double *pf = arg_pf64_const(args[5]);
    int n = (int)arg_int(args[6]);

    constexpr double X0 = -160.0, Y0 = -180.0, TAU = 6.28318530717958647692;
    constexpr int W = 320, H = 180;
    double s0 = pf[0], s1 = pf[1], c_fold = pf[2], c_flam = pf[3], c_y = pf[4], c_slope = pf[5];
    double c_amp = pf[6], c_lam = pf[7], c_rip = pf[8], c_k = pf[9], c_height = pf[10], c_hue = pf[11];
    double ph0 = pf[12], ph1 = pf[13], ph2 = pf[14], ph_rip = pf[15];
    double off1 = pf[16], off2 = pf[17], off3 = pf[18];

    auto sample_row_y = [](double yf, int &r0, int &r1, double &fr) {
        int yi = (int)std::floor(yf);
        fr = yf - (double)yi;
        r0 = (yi & 127) << 8;
        r1 = ((yi + 1) & 127) << 8;
    };
    int y1_r0, y1_r1, y2_r0, y2_r1, y3_r0, y3_r1;
    double y1_fr, y2_fr, y3_fr;
    sample_row_y(10.0 + n * 30.0, y1_r0, y1_r1, y1_fr);
    sample_row_y(50.0 + n * 13.0, y2_r0, y2_r1, y2_fr);
    sample_row_y(80.0 + n * 9.0, y3_r0, y3_r1, y3_fr);

    auto samp = [&](double u, int r0, int r1, double fr) -> double {
        int ix = (int)std::floor(u);
        double fx = u - (double)ix;
        int g0 = ix & 255, g1 = (ix + 1) & 255;
        double a = fd[r0 + g0], b = fd[r0 + g1], c = fd[r1 + g0], e = fd[r1 + g1];
        return a + (b - a) * fx + (c - a + (a - b - c + e) * fx) * fr;
    };

    double p1 = 0.0, p2 = 0.0, last_x = -999.0;
    int ray_count = 0;
    for (double s = s0; s < s1; s += 0.5) {
        double x = s + c_fold * std::sin((TAU * s) / c_flam + ph0) + 5.0 * std::sin((TAU * s) / 64.0 + ph2);
        if (x < X0 - 2.0 || x >= X0 + W + 1.0) continue;
        double hem = c_y + c_slope * s + c_amp * std::sin((TAU * s) / c_lam + ph1) + c_rip * std::sin((TAU * s) / 23.0 - ph_rip);
        double e1 = std::clamp((s - s0) / 60.0, 0.0, 1.0);
        double e2 = std::clamp((s - (s1 - 70.0)) / 70.0, 0.0, 1.0);
        double env = (e1 * e1 * (3.0 - 2.0 * e1)) * (1.0 - e2 * e2 * (3.0 - 2.0 * e2));
        double s1v = samp(s * 5.0 + off1, y1_r0, y1_r1, y1_fr);
        double r1 = std::clamp((s1v - 0.38) * 3.2, 0.0, 1.0);
        double s2v = samp(s * 4.3 + off2, y2_r0, y2_r1, y2_fr);
        double r2 = std::clamp((s2v - 0.35) * 3.0, 0.0, 1.0);
        double patch = samp(s * 0.7 + off3, y3_r0, y3_r1, y3_fr);
        double k = c_k * env * (0.2 + 0.8 * r1) * (0.3 + 1.4 * std::max(0.0, patch - 0.3));
        if (k < 0.01) continue;
        double h = c_height * (0.45 + 0.75 * r2) * (0.75 + 0.5 * patch);
        int xi = (int)std::floor(x - X0);
        double fr = x - X0 - (double)xi;
        if (p1 > 0.75 && p1 >= p2 && p1 >= r1 && std::fabs(x - last_x) > 2.0 && k > 0.25 && ray_count < 512) {
            rays_out[ray_count * 4 + 0] = x;
            rays_out[ray_count * 4 + 1] = hem - 1.0;
            rays_out[ray_count * 4 + 2] = h * 0.9;
            rays_out[ray_count * 4 + 3] = std::min(0.85, k * 0.9);
            ray_count++;
            last_x = x;
        }
        p2 = p1;
        p1 = r1;
        if (xi < -1 || xi >= W) continue;
        int top = std::max(0, (int)std::floor(hem - h - Y0));
        int bot = std::min(H - 1, (int)std::floor(hem - Y0) + 3);
        double inv = 1.0 / h;
        double k0 = k * 0.5 * (1.0 - fr);
        double k1 = k * 0.5 * fr;
        double v = (hem - Y0 - 0.5 - (double)top) * inv;
        int o = top * W + xi;
        double h16 = h * 0.16;
        bool has_l = xi >= 0, has_r = xi + 1 < W;
        for (int yi = top; yi <= bot; ++yi) {
            double pr;
            if (v >= 0.0) {
                int pi = (int)(v * 200.0);
                pr = prof[pi > 200 ? 200 : pi];
            } else {
                pr = 0.45 + v * h16;
            }
            if (pr > 0.0) {
                double hv = std::clamp(v + c_hue, 0.0, 1.0);
                if (has_l) {
                    double w0 = k0 * pr;
                    Ibuf[o] += w0;
                    HVbuf[o] += w0 * hv;
                }
                if (has_r) {
                    double w1 = k1 * pr;
                    Ibuf[o + 1] += w1;
                    HVbuf[o + 1] += w1 * hv;
                }
            }
            v -= inv;
            o += W;
        }
    }
    ret_int(r_ret, ray_count);
}

// =========================================================================
// Kernel 26: weather_rain_haze_mist(C, L, lx0, lx1, haze_a, mist_prof, md, w, h, ox, oy, ptx, pty, pfx, fade, lk, haze_col, c3, c4, crest, drift) -> 1 if lit
// =========================================================================
static void fn_weather_rain_haze(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 12) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    const double *haze_a = arg_pf64_const(args[1]);
    int PW = (int)arg_int(args[2]), PH = (int)arg_int(args[3]);
    int pox = (int)arg_int(args[4]), poy = (int)arg_int(args[5]);
    double ptx = arg_float(args[6]), pty = arg_float(args[7]), pfx = arg_float(args[8]);
    double fade = arg_float(args[9]);
    uint32_t haze = (uint32_t)arg_int(args[10]);
    int y_end = (int)arg_int(args[11]);
    if (y_end <= 0) y_end = 1;
    int hmax = (y_end == 1) ? 171 : (y_end + 171);
    double hr = (double)((haze >> 16) & 255u), hg = (double)((haze >> 8) & 255u), hb = (double)(haze & 255u);
    uint32_t hrgb = haze & 0xFFFFFFu;
    double ax = ptx + (-160.0 + 0.5) * pfx, bx = ptx + (159.0 + 0.5) * pfx;
    int rx0 = std::max(0, (int)std::floor(std::min(ax, bx)) - pox);
    int rx1 = std::min(PW - 1, (int)std::floor(std::max(ax, bx)) - pox);
    if (rx0 > rx1) return;
    for (int yy = -170; yy < y_end; ++yy) {
        int ry = (int)std::floor(pty + (double)yy + 0.5) - poy;
        if (ry < 0 || ry >= PH) continue;
        double aa = haze_a[std::clamp(yy + 171, 0, hmax)] * fade;
        if (!(aa > 0.004)) continue;
        int row = ry * PW;
        int32_t empty_px = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | hrgb);
        double oma = 1.0 - aa;
        for (int rx = rx0; rx <= rx1; ++rx) {
            blend_px_inline(C, row + rx, haze, hr, hg, hb, aa, oma, empty_px);
        }
    }
}

static void fn_weather_rain_mist(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 19) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *mist_prof = arg_pf64_const(args[4]);
    const double *md = arg_pf64_const(args[5]);
    int PW = (int)arg_int(args[6]), PH = (int)arg_int(args[7]);
    int pox = (int)arg_int(args[8]), poy = (int)arg_int(args[9]);
    double ptx = arg_float(args[10]), pty = arg_float(args[11]), pfx = arg_float(args[12]);
    double fade = arg_float(args[13]), lk = arg_float(args[14]), drift = arg_float(args[15]);
    uint32_t c3 = (uint32_t)arg_int(args[16]), c4 = (uint32_t)arg_int(args[17]), crest = (uint32_t)arg_int(args[18]);
    double c4r = (double)(c4 & 255u), c4g = (double)((c4 >> 8) & 255u), c4b = (double)((c4 >> 16) & 255u);
    double prev[320];
    double fy_init = (-21.0 + 0.5) * 4.0 + 30.0;
    int iy_init = (int)std::floor(fy_init);
    double ffy_init = fy_init - (double)iy_init;
    int uy0_i = (iy_init & 127) << 8, uy1_i = ((iy_init + 1) & 127) << 8;
    double pr_init = mist_prof[1];
    for (int i = 0; i < 320; ++i) {
        double fu = ((double)i - 159.5) * 0.45 + drift;
        int fx0 = (int)std::floor(fu);
        double ffx = fu - (double)fx0;
        int ux0 = fx0 & 255, ux1 = (fx0 + 1) & 255;
        double fa = md[uy0_i + ux0], fb = md[uy0_i + ux1], fc = md[uy1_i + ux0], fe = md[uy1_i + ux1];
        double smp = fa + (fb - fa) * ffx + (fc - fa + (fa - fb - fc + fe) * ffx) * ffy_init;
        prev[i] = pr_init * (0.62 + (smp - 0.5) * 2.0);
    }
    double sxf0 = ptx + (-160.0 + 0.5) * pfx;
    bool any_lit = false;
    for (int yy = -20; yy < 10; ++yy) {
        double y = (double)yy + 0.5;
        double pr = mist_prof[std::clamp(yy + 22, 0, 33)];
        double fv = y * 4.0 + 30.0;
        int fy0 = (int)std::floor(fv);
        double ffy = fv - (double)fy0;
        int uy0 = (fy0 & 127) << 8, uy1 = ((fy0 + 1) & 127) << 8;
        int ry = (int)std::floor(pty + y) - poy;
        bool in_y = (ry >= 0 && ry < PH);
        int row = ry * PW;
        int by = (yy & 3) << 2;
        double sxf = sxf0;
        bool row_lit = false;
        for (int i = 0; i < 320; ++i) {
            int sx = (int)std::floor(sxf);
            sxf += pfx;
            double fu = ((double)i - 159.5) * 0.45 + drift;
            int fx0 = (int)std::floor(fu);
            double ffx = fu - (double)fx0;
            int ux0 = fx0 & 255, ux1 = (fx0 + 1) & 255;
            double fa = md[uy0 + ux0], fb = md[uy0 + ux1], fc = md[uy1 + ux0], fe = md[uy1 + ux1];
            double smp = fa + (fb - fa) * ffx + (fc - fa + (fa - fb - fc + fe) * ffx) * ffy;
            double d = pr * (0.62 + (smp - 0.5) * 2.0);
            double above_d = prev[i];
            prev[i] = d;
            if (d < 0.28 || !in_y) continue;
            int rx = sx - pox;
            if (rx < 0 || rx >= PW) continue;
            double th = BAYER[by | ((i - 160) & 3)] * 0.06;
            uint32_t cc;
            double aa;
            if (d > 0.46 + th && above_d < 0.43) {
                cc = crest; aa = 0.5 * fade;
            } else {
                cc = d > 0.58 + th ? c4 : c3;
                aa = std::clamp((d - 0.28) * 1.6, 0.0, 1.0) * 0.5 * fade;
            }
            int j = row + rx;
            if (aa > 0.004) {
                int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (cc & 0xFFFFFFu));
                blend_px_inline(C, j, cc, (double)((cc >> 16) & 255u), (double)((cc >> 8) & 255u), (double)(cc & 255u), aa, 1.0 - aa, emp);
            }
            double k2 = (d - 0.3) * 0.1 * lk;
            if (k2 > 0.004) {
                add_light_px(L, j, c4r, c4g, c4b, k2, false);
                row_lit = true;
            }
        }
        if (row_lit) {
            lx0[ry] = 0;
            lx1[ry] = PW - 1;
            any_lit = true;
        }
    }
    ret_int(r_ret, any_lit ? 1 : 0);
}

// =========================================================================
// Kernel 27: transitions_diamond_one(C, L, lx0, lx1, pal_i32, w, h, ox, oy, ptx, pty, pfx, lk, dcx, dcy, hd, heat, t_sheen, ink) -> 1 if lit
// =========================================================================
static void fn_transitions_diamond_one(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 19) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *PAL = arg_pi32_const(args[4]);
    int PW = (int)arg_int(args[5]), PH = (int)arg_int(args[6]);
    int pox = (int)arg_int(args[7]), poy = (int)arg_int(args[8]);
    double ptx = arg_float(args[9]), pty = arg_float(args[10]), pfx = arg_float(args[11]);
    double lk = arg_float(args[12]);
    double dcx = arg_float(args[13]), dcy = arg_float(args[14]), hd = arg_float(args[15]);
    double heat = arg_float(args[16]), t_sheen = arg_float(args[17]);
    int32_t ink = (int32_t)arg_int(args[18]);
    constexpr int W = 320, H = 180;
    constexpr int32_t WHITE = (int32_t)0xFFFFFFFFu;
    bool settled = heat <= 0.0;
    int y0 = std::max(0, (int)std::floor(dcy - hd));
    int y1 = std::min(H - 1, (int)std::ceil(dcy + hd));
    int st = heat > 0.66 ? 0 : (heat > 0.33 ? 1 : 2);
    int32_t face[4][3] = {
        {PAL[2], PAL[1], PAL[0]},
        {PAL[1], PAL[0], PAL[0]},
        {PAL[1], PAL[0], PAL[0]},
        {PAL[0], PAL[0], ink},
    };
    int32_t f0 = heat > 0.15 ? face[0][st] : ink;
    int32_t f1 = heat > 0.15 ? face[1][st] : ink;
    int32_t f2 = heat > 0.15 ? face[2][st] : ink;
    int32_t f3 = heat > 0.15 ? face[3][st] : ink;
    int32_t r0 = heat > 0.15 ? (heat > 0.5 ? WHITE : PAL[6]) : ink;
    int32_t r1 = heat > 0.15 ? (heat > 0.5 ? PAL[6] : PAL[5]) : ink;
    int32_t r2 = heat > 0.15 ? (heat > 0.5 ? PAL[5] : PAL[4]) : ink;
    int32_t r3 = heat > 0.15 ? (heat > 0.5 ? PAL[4] : PAL[3]) : ink;
    double k_q0 = 0.4 * heat * lk;
    double k_q1 = 0.24 * heat * lk;
    bool heat15 = heat > 0.15, heat30 = heat > 0.3, heat40 = heat > 0.4, heat50 = heat > 0.5, heat60 = heat > 0.6;
    int32_t vr_col = heat60 ? PAL[6] : PAL[5];
    int32_t hr_col = heat60 ? PAL[3] : PAL[2];
    uint32_t p5 = (uint32_t)PAL[5];
    double p5r = (double)(p5 & 255u), p5g = (double)((p5 >> 8) & 255u), p5b = (double)((p5 >> 16) & 255u);
    bool any_lit = false;
    for (int y = y0; y <= y1; ++y) {
        double dy = (double)y + 0.5 - dcy;
        double w = hd - std::fabs(dy);
        if (w <= 0.0) continue;
        int x0 = std::max(0, (int)std::ceil(dcx - w - 0.5));
        int x1 = std::min(W - 1, (int)std::floor(dcx + w - 0.5));
        if (x1 < x0) continue;
        int sy = (int)std::floor(pty + (double)y + 0.5) - poy;
        if (sy < 0 || sy >= PH) continue;
        int row = sy * PW;
        if (settled) {
            for (int x = x0; x <= x1; ++x) {
                int sx = (int)std::floor(ptx + ((double)x + 0.5) * pfx) - pox;
                if (sx >= 0 && sx < PW) Cbuf[row + sx] = ink;
            }
            continue;
        }
        bool hr = (dy > -1.0 && dy <= 0.0);
        int qy = dy < 0.0 ? 0 : 2;
        bool dy_neg = dy < 0.0;
        bool dy_tip = dy < -hd + 4.0;
        bool row_lit = false;
        for (int x = x0; x <= x1; ++x) {
            int sx = (int)std::floor(ptx + ((double)x + 0.5) * pfx) - pox;
            if (sx < 0 || sx >= PW) continue;
            double dx = (double)x + 0.5 - dcx;
            double e = w - std::fabs(dx);
            int q = qy + (dx < 0.0 ? 0 : 1);
            int idx = row + sx;
            if (e < 1.0) {
                Cbuf[idx] = q == 0 ? r0 : (q == 1 ? r1 : (q == 2 ? r2 : r3));
                if (heat15) {
                    double k2 = q == 0 ? k_q0 : k_q1;
                    if (k2 > 0.004) {
                        add_light_px(Lbuf, idx, p5r, p5g, p5b, k2, false);
                        row_lit = true;
                    }
                }
            } else if (e < 2.0 && q == 0 && heat40) {
                Cbuf[idx] = PAL[5];
            } else if (heat30 && ((dx > -1.0 && dx <= 0.0) || hr)) {
                bool vr = (dx > -1.0 && dx <= 0.0);
                bool tip = vr && dy_tip;
                double sm = std::fmod((double)(x + y) - t_sheen, 90.0);
                if (sm < 0.0) sm += 90.0;
                bool sheen = std::fabs(sm - 45.0) < 3.0;
                Cbuf[idx] = (tip || (sheen && heat50)) ? WHITE : ((vr && dy_neg) ? vr_col : hr_col);
            } else {
                Cbuf[idx] = q == 0 ? f0 : (q == 1 ? f1 : (q == 2 ? f2 : f3));
            }
        }
        if (row_lit) {
            lx0[sy] = 0;
            lx1[sy] = PW - 1;
            any_lit = true;
        }
    }
    ret_int(r_ret, any_lit ? 1 : 0);
}

// =========================================================================
// Kernel 28: weather_row_commit(C, L, lx0, lx1, rc, ra, rb, rl, rk, PW, PH, pox, poy, sy, sx0_i, step_x, row_w, fade, lk) -> 1 if lit
// =========================================================================
static void fn_weather_row_commit(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 19) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *rc = arg_pi32_const(args[4]);
    const double *ra = arg_pf64_const(args[5]);
    const int32_t *rb = arg_pi32_const(args[6]);
    const int32_t *rl = arg_pi32_const(args[7]);
    const double *rk = arg_pf64_const(args[8]);
    int PW = (int)arg_int(args[9]), PH = (int)arg_int(args[10]);
    int pox = (int)arg_int(args[11]), poy = (int)arg_int(args[12]);
    int sy = (int)arg_int(args[13]), sx0_i = (int)arg_int(args[14]);
    int step_x = (int)arg_int(args[15]), row_w = (int)arg_int(args[16]);
    double fade = arg_float(args[17]), lk = arg_float(args[18]);
    int ry = sy - poy;
    if (ry < 0 || ry >= PH) { ret_int(r_ret, 0); return; }
    int row = ry * PW;
    int by = (sy & 3) << 2;
    int sx = sx0_i;
    int rmin = PW, rmax = -1;
    for (int i = 0; i < row_w; ++i) {
        int32_t c = rc[i];
        double kk = rk[i];
        int cur_sx = sx;
        sx += step_x;
        if (c == 0 && kk <= 0.0) continue;
        int rx = cur_sx - pox;
        if (rx < 0 || rx >= PW) continue;
        int j = row + rx;
        if (c != 0) {
            double a = ra[i] * fade;
            if (rb[i] != 0) {
                if (a > 0.004) {
                    uint32_t cu = (uint32_t)c;
                    int32_t emp = (int32_t)((((uint32_t)(int)(a * 255.0) & 255u) << 24) | (cu & 0xFFFFFFu));
                    blend_px_inline(Cbuf, j, cu, (double)((cu >> 16) & 255u), (double)((cu >> 8) & 255u), (double)(cu & 255u), a, 1.0 - a, emp);
                }
            } else if (!(a < 1.0) || a > BAYER[by | (cur_sx & 3)]) {
                Cbuf[j] = c;
            }
        }
        if (kk > 0.0) {
            double k2 = kk * lk;
            if (k2 > 0.004) {
                uint32_t lc = (uint32_t)(rl[i] != 0 ? rl[i] : c);
                add_light_px(Lbuf, j, (double)(lc & 255u), (double)((lc >> 8) & 255u), (double)((lc >> 16) & 255u), k2, false);
                if (rx < rmin) rmin = rx;
                if (rx > rmax) rmax = rx;
            }
        }
    }
    if (rmin <= rmax) {
        if (rmin < lx0[ry]) lx0[ry] = rmin;
        if (rmax > lx1[ry]) lx1[ry] = rmax;
        ret_int(r_ret, 1);
    } else {
        ret_int(r_ret, 0);
    }
}

// =========================================================================
// Kernel 29: disc_step(C, w, h, ox, oy, ptx, pty, pfx, cx, cy, r, col, d_cut, a_in, a_out)
// =========================================================================
static void fn_disc_step(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 15) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int w = (int)arg_int(args[1]), h = (int)arg_int(args[2]);
    int ox = (int)arg_int(args[3]), oy = (int)arg_int(args[4]);
    double ptx = arg_float(args[5]), pty = arg_float(args[6]), pfx = arg_float(args[7]);
    double cx = arg_float(args[8]), cy = arg_float(args[9]), r = arg_float(args[10]);
    uint32_t col = (uint32_t)arg_int(args[11]);
    double d_cut = arg_float(args[12]), a_in = arg_float(args[13]), a_out = arg_float(args[14]);
    if (col == 0u || w <= 0 || h <= 0) return;
    double rr = r * r, r_in2 = (r * d_cut) * (r * d_cut);
    double scx = ptx + cx * pfx;
    double ax = ptx + (cx - r) * pfx, bx = ptx + (cx + r) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), ox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), ox + w - 1);
    int sy0 = std::max((int)std::floor(pty + cy - r), oy);
    int sy1 = std::min((int)std::ceil(pty + cy + r), oy + h - 1);
    if (sx0 > sx1 || sy0 > sy1) return;
    int32_t *C = arg_pi32(args[0]);
    double sr = (double)((col >> 16) & 255u), sg = (double)((col >> 8) & 255u), sb = (double)(col & 255u);
    int32_t emp_in = (int32_t)((((uint32_t)(int)(a_in * 255.0) & 255u) << 24) | (col & 0xFFFFFFu));
    int32_t emp_out = (int32_t)((((uint32_t)(int)(a_out * 255.0) & 255u) << 24) | (col & 0xFFFFFFu));
    double oma_in = 1.0 - a_in, oma_out = 1.0 - a_out;
    for (int sy = sy0; sy <= sy1; ++sy) {
        double dy = (double)sy + 0.5 - pty - cy;
        double dy2 = dy * dy;
        if (dy2 > rr) continue;
        double hw = std::sqrt(rr - dy2);
        int ex0 = std::max(sx0, (int)std::floor(scx - hw - 1.0));
        int ex1 = std::min(sx1, (int)std::ceil(scx + hw + 1.0));
        int row = (sy - oy) * w - ox;
        for (int sx = ex0; sx <= ex1; ++sx) {
            double dx = ((double)sx + 0.5 - ptx) * pfx - cx;
            double d2 = dx * dx + dy2;
            if (d2 > rr) continue;
            if (d2 < r_in2) {
                if (a_in > 0.004) blend_px_inline(C, row + sx, col, sr, sg, sb, a_in, oma_in, emp_in);
            } else {
                if (a_out > 0.004) blend_px_inline(C, row + sx, col, sr, sg, sb, a_out, oma_out, emp_out);
            }
        }
    }
}

// =========================================================================
// Kernel 30: shadow_halo(L, lx0, lx1, w, h, ox, oy, ptx, pty, pfx, x, y, r0, r1, col, k, fk) -> packed ly0|(ly1<<16) or -1
// =========================================================================
static void fn_shadow_halo(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 17) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *L = arg_pi32(args[0]);
    int32_t *lx0 = arg_pi32(args[1]);
    int32_t *lx1 = arg_pi32(args[2]);
    int pw = (int)arg_int(args[3]), ph = (int)arg_int(args[4]);
    int pox = (int)arg_int(args[5]), poy = (int)arg_int(args[6]);
    double ptx = arg_float(args[7]), pty = arg_float(args[8]), pfx = arg_float(args[9]);
    double x = arg_float(args[10]), y = arg_float(args[11]);
    double r0 = arg_float(args[12]), r1 = arg_float(args[13]);
    uint32_t col = (uint32_t)arg_int(args[14]);
    double k = arg_float(args[15]), fk = arg_float(args[16]);
    double kfk = k * fk;
    if (r1 <= r0 || !(kfk > 0.004)) { ret_int(r_ret, -1); return; }
    double r0c = std::max(0.0, r0);
    double r02 = r0c > 0.0 ? r0c * r0c : -1.0;
    double r12 = r1 * r1;
    double inv_w = 1.0 / (r1 - r0);
    double cr = (double)(col & 255u), cg = (double)((col >> 8) & 255u), cb = (double)((col >> 16) & 255u);
    bool unit_k = kfk <= 1.0;
    int py0 = (int)std::floor(y - r1), py1 = (int)std::ceil(y + r1);
    int ly_min = ph, ly_max = -1;
    for (int py = py0; py <= py1; ++py) {
        double cy = (double)py + 0.5;
        double dy = cy - y, dy2 = dy * dy;
        if (dy2 >= r12) continue;
        int ry = (int)std::floor(pty + (double)py + 0.5) - poy;
        if (ry < 0 || ry >= ph) continue;
        double xo = std::sqrt(r12 - dy2);
        int px0 = (int)std::floor(x - xo), px1 = (int)std::ceil(x + xo);
        int row = ry * pw;
        int rmin = pw, rmax = -1;
        for (int px = px0; px <= px1; ++px) {
            double cx = (double)px + 0.5;
            double dx = cx - x, d2 = dx * dx + dy2;
            if (d2 >= r12 || d2 < r02) continue;
            double f = 1.0 - (std::sqrt(d2) - r0) * inv_w;
            double kk = f * f * kfk;
            if (!(kk > 0.004)) continue;
            int rx = (int)std::floor(ptx + ((double)px + 0.5) * pfx) - pox;
            if (rx < 0 || rx >= pw) continue;
            add_light_px(L, row + rx, cr, cg, cb, kk, unit_k);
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
}

// =========================================================================
// Kernel 31: ui_draw_word_emit(C, ids, edges, fill_i32, nF, it_y, it_h, it_a, it_flash, w, h, ox, oy, ptx, pty, pfx, fd, ix0, iy0, W, H, ow, edge_col, under_col, outline_col, shadow_col, glint, has_shine, shine, sy0)
// =========================================================================
static void fn_ui_draw_word_emit(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 30) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *ids = arg_pi32_const(args[1]);
    const uint8_t *edges = G.pba_cidx(G.ptr_pba((GDExtensionVariantPtr)args[2]), 0);
    const int32_t *F = arg_pi32_const(args[3]);
    int nF = (int)arg_int(args[4]);
    const double *it_y = arg_pf64_const(args[5]);
    const double *it_h = arg_pf64_const(args[6]);
    const double *it_a = arg_pf64_const(args[7]);
    const double *it_flash = arg_pf64_const(args[8]);
    int pw = (int)arg_int(args[9]), ph = (int)arg_int(args[10]);
    int pox = (int)arg_int(args[11]), poy = (int)arg_int(args[12]);
    double ptx = arg_float(args[13]), pty = arg_float(args[14]), pfx = arg_float(args[15]);
    double fd = arg_float(args[16]);
    int ix0 = (int)arg_int(args[17]), iy0 = (int)arg_int(args[18]);
    int W = (int)arg_int(args[19]), H = (int)arg_int(args[20]), ow = (int)arg_int(args[21]);
    int32_t edge_col = (int32_t)arg_int(args[22]);
    int32_t under_col = (int32_t)arg_int(args[23]);
    int32_t outline_col = (int32_t)arg_int(args[24]);
    int32_t shadow_col = (int32_t)arg_int(args[25]);
    int32_t glint = (int32_t)arg_int(args[26]);
    bool has_shine = arg_bool(args[27]);
    double shine = arg_float(args[28]);
    double sy0_s = arg_float(args[29]);
    constexpr int32_t WHITE = (int32_t)0xFFFFFFFFu;
    int ix1 = ix0 + W, iy1 = iy0 + H;

    auto at_id = [&](int x, int y) -> int {
        if (x < ix0 || y < iy0 || x >= ix1 || y >= iy1) return 0;
        return ids[(y - iy0) * W + (x - ix0)];
    };
    auto put_dot = [&](int x, int y, int32_t col, double a) {
        if (col == 0 || !(a > 0.0)) return;
        double al = a * fd;
        int sx = (int)std::floor(ptx + ((double)x + 0.5) * pfx);
        int sy = (int)std::floor(pty + (double)y + 0.5);
        if (al < 1.0 && al <= BAYER[((sy & 3) << 2) | (sx & 3)]) return;
        int rx = sx - pox, ry = sy - poy;
        if (rx >= 0 && ry >= 0 && rx < pw && ry < ph) Cbuf[ry * pw + rx] = col;
    };

    for (int y = iy0; y < iy1; ++y) {
        int rbase = (y - iy0) * W;
        for (int x = ix0; x < ix1; ++x) {
            int id = ids[rbase + (x - ix0)];
            if (id != 0) {
                int idx = id - 1;
                double v = ((double)y + 0.5 - it_y[idx]) / it_h[idx];
                int i = std::min(nF - 1, std::max(0, (int)std::floor((1.0 - v) * (double)nF)));
                int32_t col = F[i];
                uint8_t e = edges[rbase + (x - ix0)];
                if ((e & 1u) != 0u) col = edge_col != 0 ? edge_col : F[nF - 1];
                else if ((e & 2u) != 0u) col = under_col != 0 ? under_col : F[0];
                else if ((e & 4u) != 0u && i < nF - 1) col = F[i + 1];
                if (has_shine) {
                    double d = std::fabs((double)x + 0.5 - ((double)y + 0.5 - sy0_s) * 0.6 - shine);
                    if (d < 1.1) col = WHITE;
                    else if (d < 2.4) col = glint;
                }
                double fl = it_flash[idx];
                if (fl > 0.6 || (fl > 0.25 && v < 0.5)) col = WHITE;
                put_dot(x, y, col, it_a[idx]);
                continue;
            }
            int n = 0;
            for (int dy = -ow; dy <= ow && n == 0; ++dy) {
                int ny = y + dy;
                if (ny < iy0 || ny >= iy1) continue;
                int nrbase = (ny - iy0) * W;
                for (int dx = -ow; dx <= ow && n == 0; ++dx) {
                    if (ow >= 2 && std::abs(dx) + std::abs(dy) >= 4) continue;
                    int nx = x + dx;
                    if (nx >= ix0 && nx < ix1) n = ids[nrbase + (nx - ix0)];
                }
            }
            if (n != 0) {
                put_dot(x, y, outline_col, it_a[n - 1]);
                continue;
            }
            if (shadow_col != 0) {
                int s = at_id(x - ow, y - 1 - ow);
                if (s == 0) s = at_id(x + 1 - ow, y - 1 - ow);
                if (s == 0) s = at_id(x - ow, y - ow);
                if (s != 0) put_dot(x, y, shadow_col, it_a[s - 1] * 0.9);
            }
        }
    }
}

// =========================================================================
// Kernel 32: blit_mask3(C, mask, pw, ph, pox, poy, ptx, pty, pfx, fd, c1, c2, mw, mh, ox_m, oy_m)
// =========================================================================
static void fn_blit_mask3(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 16) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const uint8_t *mask = G.pba_cidx(G.ptr_pba((GDExtensionVariantPtr)args[1]), 0);
    int pw = (int)arg_int(args[2]), ph = (int)arg_int(args[3]);
    int pox = (int)arg_int(args[4]), poy = (int)arg_int(args[5]);
    double ptx = arg_float(args[6]), pty = arg_float(args[7]), pfx = arg_float(args[8]);
    double fd = arg_float(args[9]);
    int32_t c1 = (int32_t)arg_int(args[10]), c2 = (int32_t)arg_int(args[11]);
    int mw = (int)arg_int(args[12]), mh = (int)arg_int(args[13]);
    int ox_m = (int)arg_int(args[14]), oy_m = (int)arg_int(args[15]);
    double ax = ptx + (double)(-ox_m) * pfx, bx = ptx + (double)(mw - ox_m) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty - (double)oy_m), poy);
    int sy1 = std::min((int)std::ceil(pty + (double)(mh - oy_m)), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) return;
    bool opaque = !(fd < 1.0);
    for (int sy = sy0; sy <= sy1; ++sy) {
        int j = (int)std::floor((double)sy + 0.5 - pty + (double)oy_m);
        if (j < 0 || j >= mh) continue;
        int mrow = j * mw;
        int crow = (sy - poy) * pw - pox;
        int by = (sy & 3) << 2;
        for (int sx = sx0; sx <= sx1; ++sx) {
            int i = (int)std::floor(((double)sx + 0.5 - ptx) * pfx + (double)ox_m);
            if (i < 0 || i >= mw) continue;
            uint8_t v = mask[mrow + i];
            if (v == 0u) continue;
            int32_t col = v == 1u ? c1 : c2;
            if (col != 0 && (opaque || fd > BAYER[by | (sx & 3)])) Cbuf[crow + sx] = col;
        }
    }
}

// =========================================================================
// Kernel 33: water_bubbles_bg(C, L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, ph_t, pal1, pal4) -> 1 if lit
// =========================================================================
static void fn_water_bubbles_bg(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 16) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    int pw = (int)arg_int(args[4]), ph = (int)arg_int(args[5]);
    int pox = (int)arg_int(args[6]), poy = (int)arg_int(args[7]);
    double ptx = arg_float(args[8]), pty = arg_float(args[9]), pfx = arg_float(args[10]);
    double fd = arg_float(args[11]), lk = arg_float(args[12]), ph_t = arg_float(args[13]);
    uint32_t pal1 = (uint32_t)arg_int(args[14]), pal4 = (uint32_t)arg_int(args[15]);
    constexpr double TOP = -92.0, HALF = 48.0, TAU = 6.28318530717958647692;
    double p1r = (double)((pal1 >> 16) & 255u), p1g = (double)((pal1 >> 8) & 255u), p1b = (double)(pal1 & 255u);
    uint32_t p1rgb = pal1 & 0xFFFFFFu;
    double p4r = (double)(pal4 & 255u), p4g = (double)((pal4 >> 8) & 255u), p4b = (double)((pal4 >> 16) & 255u);
    double ph_tau = ph_t * TAU, ph_tau2 = ph_tau * 2.0;
    double surf[96], edge_x[96];
    int rx_x[96];
    for (int xi = 0; xi < 96; ++xi) {
        int X = xi - 48;
        double x = (double)X + 0.5;
        surf[xi] = TOP + std::sin(x * 0.13 + ph_tau2) * 1.1 + std::sin(x * 0.051 - ph_tau) * 1.3;
        double sm = std::clamp((std::fabs(x) - (HALF - 14.0)) / 14.0, 0.0, 1.0);
        edge_x[xi] = 1.0 - sm * sm * (3.0 - 2.0 * sm);
        int rx = (int)std::floor(ptx + ((double)X + 0.5) * pfx) - pox;
        rx_x[xi] = (rx >= 0 && rx < pw) ? rx : -1;
    }
    bool any_lit = false;
    for (int Y = -94; Y < 0; ++Y) {
        double y = (double)Y + 0.5;
        int ry = (int)std::floor(pty + (double)Y + 0.5) - poy;
        if (ry < 0 || ry >= ph) continue;
        int row = ry * pw;
        double depth = (y - TOP) / (-TOP);
        double a_base = (0.22 + 0.22 * depth) * fd;
        double sh_mul = (1.0 - depth * 0.7);
        double y_off = (y - TOP) * 0.32;
        int rmin = pw, rmax = -1;
        for (int xi = 0; xi < 96; ++xi) {
            if (y < surf[xi]) continue;
            int rx = rx_x[xi];
            if (rx < 0) continue;
            double e = edge_x[xi];
            double aa = a_base * e;
            int j = row + rx;
            if (aa > 0.004) {
                int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | p1rgb);
                blend_px_inline(Cbuf, j, pal1, p1r, p1g, p1b, aa, 1.0 - aa, emp);
            }
            double x = (double)(xi - 48) + 0.5;
            double u = x + y_off;
            double sv = std::sin(u * 0.16 + ph_tau) * 0.6 + std::sin(u * 0.07 - ph_tau + 1.0) * 0.4;
            double s = (std::max(0.0, sv - 0.35) / 0.65) * sh_mul * e;
            if (s > 0.05) {
                double k2 = 0.2 * s * lk;
                if (k2 > 0.004) {
                    add_light_px(Lbuf, j, p4r, p4g, p4b, k2, false);
                    if (rx < rmin) rmin = rx;
                    if (rx > rmax) rmax = rx;
                }
            }
        }
        if (rmin <= rmax) {
            if (rmin < lx0[ry]) lx0[ry] = rmin;
            if (rmax > lx1[ry]) lx1[ry] = rmax;
            any_lit = true;
        }
    }
    ret_int(r_ret, any_lit ? 1 : 0);
}

// =========================================================================
// Kernel 34: water_whirlpool_draw(C, L, lx0, lx1, G_f64, pal_i32, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, ph_t, sx0, sx1, sy0, sy1) -> 1 if lit
// =========================================================================
static void fn_water_whirlpool_draw(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 20) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *Gf = arg_pf64_const(args[4]);
    const int32_t *PAL = arg_pi32_const(args[5]);
    int pw = (int)arg_int(args[6]), ph = (int)arg_int(args[7]);
    int pox = (int)arg_int(args[8]), poy = (int)arg_int(args[9]);
    double ptx = arg_float(args[10]), pty = arg_float(args[11]), pfx = arg_float(args[12]);
    double fd = arg_float(args[13]), lk = arg_float(args[14]), phT = arg_float(args[15]);
    int sx0 = (int)arg_int(args[16]), sx1 = (int)arg_int(args[17]);
    int sy0 = (int)arg_int(args[18]), sy1 = (int)arg_int(args[19]);
    (void)ptx; (void)pty; (void)pfx;
    constexpr double EYE = 0.16;
    constexpr int32_t WHITE = (int32_t)0xFFFFFFFFu;
    double phT2 = phT * 2.0, phT3 = phT * 3.0, phT4 = phT * 4.0, phT6 = phT * 6.0;
    uint32_t p0 = (uint32_t)PAL[0], p1 = (uint32_t)PAL[1], p2 = (uint32_t)PAL[2], p5 = (uint32_t)PAL[5];
    double p0r = (double)((p0 >> 16) & 255u), p0g = (double)((p0 >> 8) & 255u), p0b = (double)(p0 & 255u);
    double p1r = (double)((p1 >> 16) & 255u), p1g = (double)((p1 >> 8) & 255u), p1b = (double)(p1 & 255u);
    double p2r = (double)((p2 >> 16) & 255u), p2g = (double)((p2 >> 8) & 255u), p2b = (double)(p2 & 255u);
    double p5r = (double)(p5 & 255u), p5g = (double)((p5 >> 8) & 255u), p5b = (double)((p5 >> 16) & 255u);
    bool opaque = !(fd < 1.0);
    bool any_lit = false;
    for (int sy = sy0; sy <= sy1; ++sy) {
        int ry = sy - poy;
        if (ry < 0 || ry >= ph) continue;
        int row = ry * pw;
        int by = (sy & 3) << 2;
        int rmin = pw, rmax = -1;
        for (int sx = sx0; sx <= sx1; ++sx) {
            int rx = sx - pox;
            if (rx < 0 || rx >= pw) continue;
            int idx = row + rx;
            const double *g = &Gf[idx * 15];
            double rho = g[0];
            if (rho > 1.0) continue;
            if (rho < EYE) {
                int32_t col = PAL[(int)g[14]];
                if (col != 0 && (opaque || fd > BAYER[by | (sx & 3)])) Cbuf[idx] = col;
                continue;
            }
            double k = g[1];
            double fade = g[2];
            double ab = g[3] * fd;
            if (ab > 0.004) {
                if (k < 0.25) {
                    int32_t emp = (int32_t)((((uint32_t)(int)(ab * 255.0) & 255u) << 24) | (p0 & 0xFFFFFFu));
                    blend_px_inline(Cbuf, idx, p0, p0r, p0g, p0b, ab, 1.0 - ab, emp);
                } else {
                    int32_t emp = (int32_t)((((uint32_t)(int)(ab * 255.0) & 255u) << 24) | (p1 & 0xFFFFFFu));
                    blend_px_inline(Cbuf, idx, p1, p1r, p1g, p1b, ab, 1.0 - ab, emp);
                }
            }
            if (k > 0.3 && k < 0.8) {
                double a2 = 0.18 * g[11] * fd;
                if (a2 > 0.004) {
                    int32_t emp = (int32_t)((((uint32_t)(int)(a2 * 255.0) & 255u) << 24) | (p2 & 0xFFFFFFu));
                    blend_px_inline(Cbuf, idx, p2, p2r, p2g, p2b, a2, 1.0 - a2, emp);
                }
            }
            if (k < 0.035) {
                double gv = 0.5 + 0.5 * std::cos(g[4] - phT6);
                int32_t col = gv > 0.7 ? WHITE : (gv > 0.3 ? PAL[6] : PAL[4]);
                if (opaque || fd > BAYER[by | (sx & 3)]) Cbuf[idx] = col;
                continue;
            }
            double a = g[7] + phT;
            double one = std::pow(0.5 + 0.5 * std::cos(7.0 * a + 0.9 * std::sin(3.0 * a + g[5])), 26.0);
            double b = g[8] + phT2;
            double two = std::pow(0.5 + 0.5 * std::cos(11.0 * b + 1.3), 34.0) * 0.7;
            double c3 = g[9] + phT3;
            double three = std::pow(0.5 + 0.5 * std::cos(17.0 * c3), 30.0) * 0.8 * g[10];
            double dash = 0.55 + 0.45 * std::sin(g[6] - phT4 + a * 2.0);
            double Iv = (one + two + three) * dash * fade * g[13] * (0.45 + 0.55 * g[12]);
            if (Iv > 0.12) {
                int32_t col = Iv > 0.75 ? WHITE : (Iv > 0.45 ? PAL[6] : (Iv > 0.25 ? PAL[5] : PAL[4]));
                if (opaque || fd > BAYER[by | (sx & 3)]) Cbuf[idx] = col;
                if (Iv > 0.25) {
                    double k2 = (0.08 + 0.14 * std::min(1.0, Iv)) * lk;
                    if (k2 > 0.004) {
                        add_light_px(Lbuf, idx, p5r, p5g, p5b, k2, false);
                        if (rx < rmin) rmin = rx;
                        if (rx > rmax) rmax = rx;
                    }
                }
            }
        }
        if (rmin <= rmax) {
            if (rmin < lx0[ry]) lx0[ry] = rmin;
            if (rmax > lx1[ry]) lx1[ry] = rmax;
            any_lit = true;
        }
    }
    ret_int(r_ret, any_lit ? 1 : 0);
}

// =========================================================================
// Kernel 35: transitions_burn_away_fs(C, L, lx0, lx1, ord, ff, gg, heat, ph, fleck, jit, vein, fl, hvarr, tw, pal_i32, line_out, params_i32, params_f64) -> packed line_count | (any_lit << 20)
// params_i32: [a0, a1, inph, ink, char_col, scorch, warm]
// params_f64: [kv, skv, srv, blo, fadev, lk]
// =========================================================================
static void fn_transitions_burn_away_fs(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 19) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *ord = arg_pi32_const(args[4]);
    const float *ff = G.pf32_cidx(G.ptr_pf32((GDExtensionVariantPtr)args[5]), 0);
    const float *gg = G.pf32_cidx(G.ptr_pf32((GDExtensionVariantPtr)args[6]), 0);
    const float *heat = G.pf32_cidx(G.ptr_pf32((GDExtensionVariantPtr)args[7]), 0);
    const int32_t *ph = arg_pi32_const(args[8]);
    const float *fleck = G.pf32_cidx(G.ptr_pf32((GDExtensionVariantPtr)args[9]), 0);
    const float *jit = G.pf32_cidx(G.ptr_pf32((GDExtensionVariantPtr)args[10]), 0);
    const float *vein = G.pf32_cidx(G.ptr_pf32((GDExtensionVariantPtr)args[11]), 0);
    const float *fl = G.pf32_cidx(G.ptr_pf32((GDExtensionVariantPtr)args[12]), 0);
    const float *hvarr = G.pf32_cidx(G.ptr_pf32((GDExtensionVariantPtr)args[13]), 0);
    const int32_t *tw = arg_pi32_const(args[14]);
    const int32_t *PAL = arg_pi32_const(args[15]);
    int32_t *line_out = arg_pi32(args[16]);
    const int32_t *pi = arg_pi32_const(args[17]);
    const double *pf = arg_pf64_const(args[18]);

    int a0 = pi[0], a1 = pi[1];
    bool inph = pi[2] != 0;
    int32_t ink = pi[3], char_col = pi[4];
    uint32_t scorch = (uint32_t)pi[5], warm = (uint32_t)pi[6];
    double kv = pf[0], skv = pf[1], srv = pf[2], blo = pf[3], fadev = pf[4], lk = pf[5];
    double wr = (double)(warm & 255u), wg = (double)((warm >> 8) & 255u), wb = (double)((warm >> 16) & 255u);
    uint32_t sc_rgb = scorch & 0xFFFFFFu;
    double scr = (double)((scorch >> 16) & 255u), scg = (double)((scorch >> 8) & 255u), scb = (double)(scorch & 255u);
    int line_count = 0;
    bool any_lit = false;
    auto add_warm = [&](int i, double k_val) {
        if (k_val > 0.004) {
            add_light_px(Lbuf, i, wr, wg, wb, k_val, false);
            int ry = i / 320;
            lx0[ry] = 0;
            lx1[ry] = 319;
            any_lit = true;
        }
    };
    for (int j = a0; j < a1; ++j) {
        int i = ord[j];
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
        double hv = std::clamp((double)heat[i] + (double)hvarr[ph[i]], 0.0, 1.0);
        double th = 0.6 + 0.6 * hv;
        double uu = s / th;
        if (uu < 6.4) {
            if (uu < 0.9) {
                if (line_count < 57600) line_out[line_count++] = i;
                Cbuf[i] = hv > 0.6 ? PAL[8] : PAL[7];
            } else if (uu < 1.7) Cbuf[i] = PAL[6];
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
    ret_int(r_ret, (int64_t)line_count | (any_lit ? (1LL << 20) : 0LL));
}

// =========================================================================
// Kernel 36: fire_solid(C, w, h, ox, oy, cx, cy, r, col, fd)
// =========================================================================
static void fn_fire_solid(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 10) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int pw = (int)arg_int(args[1]), ph = (int)arg_int(args[2]);
    int pox = (int)arg_int(args[3]), poy = (int)arg_int(args[4]);
    double cx = arg_float(args[5]), cy = arg_float(args[6]), r = arg_float(args[7]);
    int32_t col = (int32_t)arg_int(args[8]);
    double fd = arg_float(args[9]);
    if (col == 0 || pw <= 0 || ph <= 0) return;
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
            for (int sx = sx0; sx <= sx1; ++sx) Cbuf[row + sx] = col;
        } else {
            int by = (sy & 3) << 2;
            for (int sx = sx0; sx <= sx1; ++sx) {
                if (fd > BAYER[by | (sx & 3)]) Cbuf[row + sx] = col;
            }
        }
    }
}

// =========================================================================
// Kernel 37: fire_soft(C, w, h, ox, oy, cx, cy, r, col, aa)
// =========================================================================
static void fn_fire_soft(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 10) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int pw = (int)arg_int(args[1]), ph = (int)arg_int(args[2]);
    int pox = (int)arg_int(args[3]), poy = (int)arg_int(args[4]);
    double cx = arg_float(args[5]), cy = arg_float(args[6]), r = arg_float(args[7]);
    uint32_t col = (uint32_t)arg_int(args[8]);
    double aa = arg_float(args[9]);
    if (col == 0u || !(aa > 0.004) || pw <= 0 || ph <= 0) return;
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
            blend_px_inline(Cbuf, row + sx, col, sr, sg, sb, aa, oma, emp);
        }
    }
}

// =========================================================================
// Kernel 38: fire_ring_scorch(C, L, lx0, lx1, H_i32, w, h, ox, oy, ptx, pty, pfx, fd, lk, t, fr, REACH, CHARGE, SPREAD, SY, S_seed, end_v, soot, soot2) -> packed ly0|(ly1<<16) or -1
// =========================================================================
static void fn_fire_ring_scorch(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 24) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *H = arg_pi32_const(args[4]);
    int pw = (int)arg_int(args[5]), ph = (int)arg_int(args[6]);
    int pox = (int)arg_int(args[7]), poy = (int)arg_int(args[8]);
    double ptx = arg_float(args[9]), pty = arg_float(args[10]), pfx = arg_float(args[11]);
    double fd = arg_float(args[12]), lk = arg_float(args[13]);
    double t = arg_float(args[14]), fr = arg_float(args[15]), REACH = arg_float(args[16]);
    double CHARGE = arg_float(args[17]), SPREAD = arg_float(args[18]), SY = arg_float(args[19]);
    int64_t S_seed = arg_int(args[20]);
    double end_v = arg_float(args[21]);
    uint32_t soot = (uint32_t)arg_int(args[22]), soot2 = (uint32_t)arg_int(args[23]);
    uint32_t h4 = (uint32_t)H[4];
    double h4r = (double)(h4 & 255u), h4g = (double)((h4 >> 8) & 255u), h4b = (double)((h4 >> 16) & 255u);
    double s1r = (double)((soot >> 16) & 255u), s1g = (double)((soot >> 8) & 255u), s1b = (double)(soot & 255u);
    double s2r = (double)((soot2 >> 16) & 255u), s2g = (double)((soot2 >> 8) & 255u), s2b = (double)(soot2 & 255u);
    int y0 = (int)std::floor(-fr * SY), y1 = (int)std::ceil(fr * SY);
    int x0 = (int)std::floor(-fr), x1 = (int)std::ceil(fr);
    double fr2 = fr * fr;
    double inv_sy = 1.0 / SY;
    double inv_reach = 1.0 / REACH;
    int ly_min = ph, ly_max = -1;
    for (int y = y0; y <= y1; ++y) {
        double yv = ((double)y + 0.5) * inv_sy;
        double yv2 = yv * yv;
        if (yv2 > fr2) continue;
        int sy = (int)std::floor(pty + (double)y + 0.5);
        int ry = sy - poy;
        if (ry < 0 || ry >= ph) continue;
        int row = ry * pw;
        int by = (sy & 3) << 2;
        double hw = std::sqrt(fr2 - yv2);
        int ex0 = std::max(x0, (int)std::floor(-hw - 1.5));
        int ex1 = std::min(x1, (int)std::ceil(hw + 0.5));
        int rmin = pw, rmax = -1;
        for (int x = ex0; x <= ex1; ++x) {
            double xv = (double)x + 0.5;
            double d2 = xv * xv + yv2;
            if (d2 > fr2) continue;
            int sx = (int)std::floor(ptx + xv * pfx);
            int rx = sx - pox;
            if (rx < 0 || rx >= pw) continue;
            double d = std::sqrt(d2);
            double reached = CHARGE + SPREAD * (1.0 - std::pow(1.0 - std::min(1.0, d * inv_reach), 1.0 / 3.0));
            double since = t - reached;
            double hh = h3(x, y, S_seed);
            double hot = 1.0 - since / (1.2 + hh * 0.9);
            int idx = row + rx;
            if (hot > 0.0 && hh < 0.03 + 0.06 * hot) {
                int32_t col = hot > 0.7 ? H[3] : (hot > 0.45 ? H[4] : (hot > 0.2 ? H[5] : H[6]));
                if (!(fd < 1.0) || fd > BAYER[by | (sx & 3)]) Cbuf[idx] = col;
                double k2 = 0.3 * hot * lk;
                if (k2 > 0.004) {
                    add_light_px(Lbuf, idx, h4r, h4g, h4b, k2, false);
                    if (rx < rmin) rmin = rx;
                    if (rx > rmax) rmax = rx;
                }
                continue;
            }
            double aa = std::min(1.0, since * 3.0) * (0.55 - (d * inv_reach) * 0.25) * end_v * fd;
            if (aa > 0.004) {
                if (hh < 0.5) {
                    int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (soot & 0xFFFFFFu));
                    blend_px_inline(Cbuf, idx, soot, s1r, s1g, s1b, aa, 1.0 - aa, emp);
                } else {
                    int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (soot2 & 0xFFFFFFu));
                    blend_px_inline(Cbuf, idx, soot2, s2r, s2g, s2b, aa, 1.0 - aa, emp);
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
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel 39: projectiles_cloud(C, xs, ys, rs, as_, bs, ws, count, R_i32, WR_i32, nR, w, h, ox, oy, ptx, pty, pfx, fd, dens, maxa, lit)
// =========================================================================
static void fn_projectiles_cloud(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 22) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int count = (int)arg_int(args[7]);
    if (count <= 0) return;
    int32_t *Cbuf = arg_pi32(args[0]);
    const double *xs = arg_pf64_const(args[1]);
    const double *ys = arg_pf64_const(args[2]);
    const double *rs = arg_pf64_const(args[3]);
    const double *as_ = arg_pf64_const(args[4]);
    const double *bs = arg_pf64_const(args[5]);
    const double *ws = arg_pf64_const(args[6]);
    const int32_t *R = arg_pi32_const(args[8]);
    const int32_t *WR = arg_pi32_const(args[9]);
    int nR = (int)arg_int(args[10]);
    int pw = (int)arg_int(args[11]), ph = (int)arg_int(args[12]);
    int pox = (int)arg_int(args[13]), poy = (int)arg_int(args[14]);
    double ptx = arg_float(args[15]), pty = arg_float(args[16]), pfx = arg_float(args[17]);
    double fd = arg_float(args[18]), dens = arg_float(args[19]), maxa = arg_float(args[20]), lit = arg_float(args[21]);

    double X0 = 1e30, Y0 = 1e30, X1 = -1e30, Y1 = -1e30;
    for (int i = 0; i < count; ++i) {
        X0 = std::min(X0, std::floor(xs[i] - rs[i]));
        X1 = std::max(X1, std::ceil(xs[i] + rs[i]));
        Y0 = std::min(Y0, std::floor(ys[i] - rs[i]));
        Y1 = std::max(Y1, std::ceil(ys[i] + rs[i]));
    }
    int W = (int)(X1 - X0 + 3.0);
    int H = (int)(Y1 - Y0 + 3.0);
    if (W <= 2 || H <= 2) return;
    int sz = W * H;
    static std::vector<float> D, L, F, B1, B;
    D.assign(sz, 0.0f);
    L.assign(sz, 0.0f);
    F.assign(sz, 0.0f);
    B1.resize(sz);
    B.resize(sz);
    X0 -= 1.0;
    Y0 -= 1.0;
    int ix0 = (int)X0, iy0 = (int)Y0;
    for (int qi = 0; qi < count; ++qi) {
        double qx = xs[qi], qy = ys[qi], r = rs[qi], qa = as_[qi], qb = bs[qi], qw = ws[qi];
        double r2 = r * r;
        int py0 = (int)std::floor(qy - r), py1 = (int)std::ceil(qy + r);
        int px0 = (int)std::floor(qx - r), px1 = (int)std::ceil(qx + r);
        for (int y = py0; y <= py1; ++y) {
            double dy = (double)y + 0.5 - qy;
            double dy2 = dy * dy;
            int row = (y - iy0) * W - ix0;
            for (int x = px0; x <= px1; ++x) {
                double dx = (double)x + 0.5 - qx;
                double d2 = (dx * dx + dy2) / r2;
                if (d2 >= 1.0) continue;
                double k = std::sqrt(1.0 - d2) * qa;
                int idx = row + x;
                D[idx] += (float)k;
                L[idx] += (float)(k * qb);
                F[idx] += (float)(k * qw * (0.5 + 0.5 * std::clamp(0.5 + dx / r, 0.0, 1.0)));
            }
        }
    }
    auto blur_pass = [](const std::vector<float> &src, std::vector<float> &dst, int w, int h, int step, int rad) {
        int n = step == 1 ? w : h;
        int lines = step == 1 ? h : w;
        double k = 1.0 / (double)(2 * rad + 1);
        for (int l = 0; l < lines; ++l) {
            int base = step == 1 ? l * w : l;
            double acc = 0.0;
            for (int j = -rad; j <= rad; ++j) {
                if (j >= 0 && j < n) acc += (double)src[base + j * step];
            }
            for (int j = 0; j < n; ++j) {
                dst[base + j * step] = (float)(acc * k);
                int a = j - rad;
                int b = j + rad + 1;
                if (a >= 0) acc -= (double)src[base + a * step];
                if (b < n) acc += (double)src[base + b * step];
            }
        }
    };
    blur_pass(D, B1, W, H, 1, 2);
    blur_pass(B1, B, W, H, W, 2);

    double ax = ptx + (X0 + 1.0) * pfx, bx = ptx + (X1 + 1.0) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + Y0 + 1.0), poy);
    int sy1 = std::min((int)std::ceil(pty + Y1 + 1.0), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) return;
    for (int sy = sy0; sy <= sy1; ++sy) {
        double ly = (double)sy + 0.5 - pty;
        int cy = (int)std::floor(ly) - iy0;
        if (cy < 1 || cy >= H - 1) continue;
        int crow = (sy - poy) * pw - pox;
        int drow = cy * W;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double lx = ((double)sx + 0.5 - ptx) * pfx;
            int cx = (int)std::floor(lx) - ix0;
            if (cx < 1 || cx >= W - 1) continue;
            int idx = drow + cx;
            double d = (double)D[idx];
            if (d < 0.05) continue;
            double a = std::min(maxa, std::ceil((1.0 - std::exp(-d * dens)) * 6.0) / 6.0);
            if (a < 0.15) continue;
            double aa = a * fd;
            if (!(aa > 0.004)) continue;
            double gy = (double)B[idx + W] - (double)B[idx - W];
            double gx = (double)B[idx + 1] - (double)B[idx - 1];
            double up = std::clamp(0.5 + std::atan((gy * 0.9 + gx * 0.35) / ((double)B[idx] * 0.16 + 0.03)) * 0.42 * lit, 0.0, 1.0);
            double wv = (double)F[idx] / d;
            int j = (int)std::clamp(jround(((double)L[idx] / d) * (0.3 + 0.7 * up) * (double)(nR - 1) + 0.25 + wv * 1.5), 0.0, (double)(nR - 1));
            uint32_t col = wv <= 0.03 ? (uint32_t)R[j] : (uint32_t)color_mix((uint32_t)R[j], (uint32_t)WR[j], std::min(0.9, std::ceil(wv * 10.0) / 10.0));
            if (col == 0u) continue;
            int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (col & 0xFFFFFFu));
            blend_px_inline(Cbuf, crow + sx, col, (double)((col >> 16) & 255u), (double)((col >> 8) & 255u), (double)(col & 255u), aa, 1.0 - aa, emp);
        }
    }
}

// =========================================================================
// Kernel 40: melee_slash_smear(C, ramp_i32, n_ramp, w, h, ox, oy, ptx, pty, pfx, pcs, psn, fd, pf64, half, lens)
// pf64: [cx, cy, R, sy, rot, a0, dir, k, T, U, W, age, hot]
// =========================================================================
static void fn_melee_slash_smear(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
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
    bool lens = arg_bool(args[15]);
    double scx = pf[0], scy = pf[1], sR = pf[2], ssy = pf[3], srot = pf[4];
    double sa0 = pf[5], sdir = pf[6], sk = pf[7];
    double T = pf[8], U = pf[9], W = pf[10], age = pf[11], hot = pf[12];
    if (U - T < 0.005 || n_ramp <= 0 || pw <= 0 || ph <= 0) return;

    constexpr double PI_D = 3.14159265358979323846;
    constexpr double TAU = 6.28318530717958647692;
    double c = std::cos(srot), n = std::sin(srot);
    double A = sR + 2.0;
    double Bn = A * ssy + sk * (W + 2.0);
    double hx = std::sqrt(A * c * (A * c) + Bn * n * (Bn * n)) + 1.0;
    double hy = std::sqrt(A * n * (A * n) + Bn * c * (Bn * c)) + 1.0;
    double r_in = sR - W - 1.0;
    double over = std::fabs(n) * A + sk * (W + 2.0) + 2.0;
    double bx0 = scx - hx, bx1 = scx + hx;
    double by0 = half > 0 ? scy - over : scy - hy;
    double by1 = half < 0 ? scy + over : scy + hy;

    bool unrot = (psn == 0.0 && pcs == 1.0);
    int sx0, sx1, sy0, sy1;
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
    if (sx0 > sx1 || sy0 > sy1) return;

    double inv_span = 1.0 / (U - T);
    double inv_sy = 1.0 / ssy;
    double qa = ssy * ssy - sk * sk;
    double inv_2qa = sk != 0.0 ? (1.0 / (2.0 * qa)) : 0.0;
    double p_exp1 = lens ? 1.0 : 2.2;
    double p_exp2 = lens ? 0.75 : 0.6;
    double a_div = lens ? 0.1 : 0.4;
    double r_max = sR + 1.0;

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
            double u = std::fmod(sdir * (a - sa0), TAU);
            if (u < 0.0) u += TAU;
            while (u < T) u += TAU;
            if (u > U) continue;
            double v = (u - T) * inv_span;
            double w = W * std::pow(std::sin(PI_D * (lens ? v : std::pow(v, p_exp1))), p_exp2);
            if (w < 0.35) continue;
            double q = (sR - r) / w;
            if (q < 0.0 || q > 1.0) continue;
            int ci = ((q < 0.22 && age < 0.5) || q < hot * 0.7)
                ? 0
                : (int)jround(q * (double)(n_ramp - 1) * 0.75 + age * 2.4 - v * 0.8 + 0.4 - hot * 3.0);
            if (ci < 0) ci = 0;
            else if (ci > n_ramp - 1) ci = n_ramp - 1;
            int32_t col = ramp[n_ramp - 1 - ci];
            if (col == 0) continue;
            double al = std::min(1.0, v / a_div) * fd;
            if (!(al < 1.0) || al > BAYER[by | (sx & 3)]) Cbuf[row + sx] = col;
        }
    }
}

// =========================================================================
// Kernel 41: water_ring(C, L, lx0, lx1, pal_i32, w, h, ox, oy, ptx, pty, pfx, fd, lk, cx, cy, r, sy, k, n_rings, gap, half, hot, seed, wob) -> packed ly0|(ly1<<16) or -1
// =========================================================================
static void fn_water_ring(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 25) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *PAL = arg_pi32_const(args[4]);
    int pw = (int)arg_int(args[5]), ph = (int)arg_int(args[6]);
    int pox = (int)arg_int(args[7]), poy = (int)arg_int(args[8]);
    double ptx = arg_float(args[9]), pty = arg_float(args[10]), pfx = arg_float(args[11]);
    double fd = arg_float(args[12]), lk = arg_float(args[13]);
    double cx = arg_float(args[14]), cy = arg_float(args[15]), r = arg_float(args[16]);
    double sy_s = arg_float(args[17]), k = arg_float(args[18]);
    int n_rings = (int)arg_int(args[19]);
    double gap = arg_float(args[20]);
    int half = (int)arg_int(args[21]);
    bool hot = arg_bool(args[22]);
    double seed_f = arg_float(args[23]);
    double wob = arg_float(args[24]);
    int64_t seed_i = (int64_t)seed_f;
    int64_t seed3 = (int64_t)(seed_f + 3.0);
    int64_t seed11 = (int64_t)(seed_f + 11.0);
    constexpr double TAU = 6.28318530717958647692;
    constexpr int32_t WHITE = (int32_t)0xFFFFFFFFu;
    uint32_t c4 = (uint32_t)PAL[4];
    double c4r = (double)(c4 & 255u), c4g = (double)((c4 >> 8) & 255u), c4b = (double)((c4 >> 16) & 255u);
    int ly_min = ph, ly_max = -1;
    for (int j = 0; j < n_rings; ++j) {
        double rr = r - (double)j * gap;
        if (rr < 0.6) break;
        double kj = k * (1.0 - (double)j * 0.42);
        int m = std::max(6, (int)std::ceil(rr * TAU * 1.3));
        double need = 1.15 - 2.3 * std::min(1.0, kj * 1.25);
        double inv_m_tau = TAU / (double)m;
        for (int i = 0; i < m; ++i) {
            double a = (double)i * inv_m_tau;
            double s = std::sin(a);
            bool near = s > 0.0;
            if ((half > 0 && !near) || (half < 0 && near)) continue;
            if (noise1(a * 4.7 + seed_f * 13.1 + (double)j * 5.3, seed_i) * 0.65 + noise1(a * 11.3 + seed_f * 7.7, seed3) * 0.35 < need) continue;
            double ca = std::cos(a);
            double lit = kj * (near ? 1.0 : 0.7) * (0.88 - 0.12 * ca);
            int32_t col = (hot && near && j == 0) ? WHITE : PAL[lit > 0.7 ? 6 : (lit > 0.38 ? 5 : 4)];
            double ra = wob != 0.0 ? (rr + wob * noise1(a * 2.6 + seed_f * 1.9 + (double)j, seed11)) : rr;
            double x = cx + ca * ra;
            double y = cy + s * ra * sy_s;
            int sx = (int)std::floor(ptx + (std::floor(x) + 0.5) * pfx);
            int sy = (int)std::floor(pty + std::floor(y) + 0.5);
            int rx = sx - pox, ry = sy - poy;
            if (rx < 0 || ry < 0 || rx >= pw || ry >= ph) continue;
            int idx = ry * pw + rx;
            if (!(fd < 1.0) || fd > BAYER[((sy & 3) << 2) | (sx & 3)]) Cbuf[idx] = col;
            if (j == 0) {
                double k2 = 0.3 * lit * lk;
                if (k2 > 0.004) {
                    add_light_px(Lbuf, idx, c4r, c4g, c4b, k2, false);
                    if (rx < lx0[ry]) lx0[ry] = rx;
                    if (rx > lx1[ry]) lx1[ry] = rx;
                    if (ry < ly_min) ly_min = ry;
                    if (ry > ly_max) ly_max = ry;
                }
            }
        }
    }
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel 42: water_lace(C, pal6, w, h, ox, oy, ptx, pty, pfx, fd, cx, cy, rx, ry, k, t, seed)
// =========================================================================
static void fn_water_lace(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 17) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t pal6 = (int32_t)arg_int(args[1]);
    int pw = (int)arg_int(args[2]), ph = (int)arg_int(args[3]);
    int pox = (int)arg_int(args[4]), poy = (int)arg_int(args[5]);
    double ptx = arg_float(args[6]), pty = arg_float(args[7]), pfx = arg_float(args[8]);
    double fd = arg_float(args[9]);
    double cx = arg_float(args[10]), cy = arg_float(args[11]), rx = arg_float(args[12]), ry = arg_float(args[13]);
    double k = arg_float(args[14]), t = arg_float(args[15]), seed_f = arg_float(args[16]);
    if (k <= 0.01 || rx < 1.0 || pw <= 0 || ph <= 0) return;
    double ax = ptx + (cx - rx) * pfx, bx = ptx + (cx + rx) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + cy - ry), poy);
    int sy1 = std::min((int)std::ceil(pty + cy + ry), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) return;
    double sy_ratio = ry / rx;
    double inv_rx = 1.0 / rx, inv_ry = 1.0 / ry, inv_sy = 1.0 / sy_ratio;
    int64_t seed_i = (int64_t)seed_f, seed9 = (int64_t)(seed_f + 9.0);
    double scx = ptx + cx * pfx;
    constexpr int32_t WHITE = (int32_t)0xFFFFFFFFu;
    bool opaque = !(fd < 1.0);
    for (int sy = sy0; sy <= sy1; ++sy) {
        double ly = (double)sy + 0.5 - pty;
        double dy = (ly - cy) * inv_ry;
        double dy2 = dy * dy;
        if (dy2 > 1.0) continue;
        double hw = rx * std::sqrt(1.0 - dy2);
        int ex0 = std::max(sx0, (int)std::floor(scx - hw - 1.0));
        int ex1 = std::min(sx1, (int)std::ceil(scx + hw + 1.0));
        double v = (ly - cy) * inv_sy * 0.36;
        int row = (sy - poy) * pw - pox;
        int by = (sy & 3) << 2;
        for (int sx = ex0; sx <= ex1; ++sx) {
            double lx = ((double)sx + 0.5 - ptx) * pfx;
            double dx = (lx - cx) * inv_rx;
            double d = dx * dx + dy2;
            if (d > 1.0) continue;
            double u = (lx - cx) * 0.36;
            double n = noise2(u + seed_f * 7.13, v - t * 0.35, seed_i);
            double m = noise2(u * 2.2 - t * 0.3, v * 2.2 + seed_f * 3.1, seed9);
            double net = 1.0 - std::fabs(n) * 4.6 + m * 0.3;
            double need = 1.02 - k * (1.15 - d * 0.9);
            if (net < need) continue;
            if (opaque || fd > BAYER[by | (sx & 3)]) {
                Cbuf[row + sx] = net > need + 0.4 ? WHITE : pal6;
            }
        }
    }
}

// =========================================================================
// Kernel 43: water_rain_splash_puddle(C, L, lx0, lx1, pal_i32, dx_a, dz_a, da_a, dR_a, dk_a, n_drops, w, h, ox, oy, ptx, pty, pfx, fd, lk, ph) -> packed ly0|(ly1<<16) or -1
// =========================================================================
static void fn_water_rain_splash_puddle(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 21) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *PAL = arg_pi32_const(args[4]);
    const double *dx_a = arg_pf64_const(args[5]);
    const double *dz_a = arg_pf64_const(args[6]);
    const double *da_a = arg_pf64_const(args[7]);
    const double *dR_a = arg_pf64_const(args[8]);
    const double *dk_a = arg_pf64_const(args[9]);
    int n_drops = (int)arg_int(args[10]);
    int pw = (int)arg_int(args[11]), ph = (int)arg_int(args[12]);
    int pox = (int)arg_int(args[13]), poy = (int)arg_int(args[14]);
    double ptx = arg_float(args[15]), pty = arg_float(args[16]), pfx = arg_float(args[17]);
    double fd = arg_float(args[18]), lk = arg_float(args[19]), ph_t = arg_float(args[20]);

    constexpr double SY = 0.3, RX = 92.0, LAMP = 34.0, TAU = 6.28318530717958647692;
    constexpr double ry = RX * SY;
    constexpr int32_t WHITE = (int32_t)0xFFFFFFFFu;
    uint32_t p0 = (uint32_t)PAL[0], p2 = (uint32_t)PAL[2], p4 = (uint32_t)PAL[4], p5 = (uint32_t)PAL[5];
    double p0r = (double)((p0 >> 16) & 255u), p0g = (double)((p0 >> 8) & 255u), p0b = (double)(p0 & 255u);
    double p2r = (double)((p2 >> 16) & 255u), p2g = (double)((p2 >> 8) & 255u), p2b = (double)(p2 & 255u);
    double p4r = (double)((p4 >> 16) & 255u), p4g = (double)((p4 >> 8) & 255u), p4b = (double)(p4 & 255u);
    double p5r = (double)((p5 >> 16) & 255u), p5g = (double)((p5 >> 8) & 255u), p5b = (double)(p5 & 255u);
    double p5lr = (double)(p5 & 255u), p5lg = (double)((p5 >> 8) & 255u), p5lb = (double)((p5 >> 16) & 255u);
    int act_idx[16];
    int ly_min = ph, ly_max = -1;
    int Y0 = (int)std::floor(-ry), Y1 = (int)std::ceil(ry);
    for (int Y = Y0; Y < Y1; ++Y) {
        double y = (double)Y + 0.5;
        double z = y / SY;
        int n_act = 0;
        for (int i = 0; i < n_drops && n_act < 16; ++i) {
            if (std::fabs(z - dz_a[i]) <= dR_a[i] + 12.0) act_idx[n_act++] = i;
        }
        double far = (y + ry) / (2.0 * ry);
        double dash_w = (1.5 + far * 4.0) * (0.35 + 0.65 * (0.5 + 0.5 * std::sin((double)Y * 1.73 + ph_t * TAU * 3.0 + std::sin((double)Y * 0.61) * 3.0)));
        double h_prev = 0.0;
        int sy = (int)std::floor(pty + (double)Y + 0.5);
        int ry0 = sy - poy;
        if (ry0 < 0 || ry0 >= ph) continue;
        int row = ry0 * pw;
        int by = (sy & 3) << 2;
        double dy2 = (y / ry) * (y / ry);
        double lamp_sin = std::sin(y * 0.8 + ph_t * TAU * 2.0) * 1.4;
        int rmin = pw, rmax = -1;
        for (int X = -88; X < 88; ++X) {
            double x = (double)X + 0.5;
            double d = (x / RX) * (x / RX) + dy2;
            if (d > 1.0) continue;
            int sx = (int)std::floor(ptx + ((double)X + 0.5) * pfx);
            int rx0 = sx - pox;
            bool in_x = (rx0 >= 0 && rx0 < pw);
            double edge = std::min(1.0, (1.0 - d) * 6.0);
            int idx = row + rx0;
            if (in_x) {
                double a0 = (0.62 + 0.2 * far) * edge * fd;
                if (a0 > 0.004) {
                    int32_t emp = (int32_t)((((uint32_t)(int)(a0 * 255.0) & 255u) << 24) | (p0 & 0xFFFFFFu));
                    blend_px_inline(Cbuf, idx, p0, p0r, p0g, p0b, a0, 1.0 - a0, emp);
                }
                if (far < 0.45) {
                    double a1 = 0.3 * (1.0 - far / 0.45) * edge * fd;
                    if (a1 > 0.004) {
                        int32_t emp = (int32_t)((((uint32_t)(int)(a1 * 255.0) & 255u) << 24) | (p2 & 0xFFFFFFu));
                        blend_px_inline(Cbuf, idx, p2, p2r, p2g, p2b, a1, 1.0 - a1, emp);
                    }
                }
            }
            double hv = 0.0;
            for (int ai = 0; ai < n_act; ++ai) {
                int qi = act_idx[ai];
                double ddx = x - dx_a[qi];
                if (ddx > dR_a[qi] + 10.0 || ddx < -dR_a[qi] - 10.0) continue;
                double ddz = z - dz_a[qi];
                double dd = std::sqrt(ddx * ddx + ddz * ddz) - dR_a[qi];
                double wv = 3.6 + da_a[qi] * 3.0;
                if (dd > 2.0 * wv || dd < -3.0 * wv) continue;
                double u = dd / wv;
                hv += dk_a[qi] * std::cos(dd * 1.1) * std::exp(-(u * u));
            }
            double hx = hv - h_prev;
            h_prev = hv;
            if (!in_x) continue;
            if (hv > 0.24) {
                double ah = std::min(0.95, (hv - 0.24) * 2.2) * edge * fd;
                if (ah > 0.004) {
                    if (hv > 0.75) {
                        int32_t emp = (int32_t)((((uint32_t)(int)(ah * 255.0) & 255u) << 24) | (p5 & 0xFFFFFFu));
                        blend_px_inline(Cbuf, idx, p5, p5r, p5g, p5b, ah, 1.0 - ah, emp);
                    } else {
                        int32_t emp = (int32_t)((((uint32_t)(int)(ah * 255.0) & 255u) << 24) | (p4 & 0xFFFFFFu));
                        blend_px_inline(Cbuf, idx, p4, p4r, p4g, p4b, ah, 1.0 - ah, emp);
                    }
                }
            } else if (hv < -0.4) {
                double ah = std::min(0.85, (-hv - 0.4) * 1.8) * edge * fd;
                if (ah > 0.004) {
                    int32_t emp = (int32_t)((((uint32_t)(int)(ah * 255.0) & 255u) << 24) | (p0 & 0xFFFFFFu));
                    blend_px_inline(Cbuf, idx, p0, p0r, p0g, p0b, ah, 1.0 - ah, emp);
                }
            }
            if (x < LAMP - 14.0 || x > LAMP + 14.0) continue;
            double lx_v = std::fabs(x - LAMP - hx * 9.0 - lamp_sin);
            if (lx_v < dash_w) {
                double kv = (1.0 - lx_v / dash_w) * edge;
                int32_t col = kv > 0.72 ? WHITE : (kv > 0.35 ? PAL[6] : PAL[5]);
                if (!(fd < 1.0) || fd > BAYER[by | (sx & 3)]) Cbuf[idx] = col;
                double k2 = 0.2 * kv * lk;
                if (k2 > 0.004) {
                    add_light_px(Lbuf, idx, p5lr, p5lg, p5lb, k2, false);
                    if (rx0 < rmin) rmin = rx0;
                    if (rx0 > rmax) rmax = rx0;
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
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel 44: disc_falloff(C, w, h, ox, oy, ptx, pty, pfx, cx, cy, r, col, a_fd, mode)
// mode 0: a * (1 - d^2) * (1 - 0.5*d)
// mode 1: a * (1 - d)^2
// =========================================================================
static void fn_disc_falloff(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 14) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int pw = (int)arg_int(args[1]), ph = (int)arg_int(args[2]);
    int pox = (int)arg_int(args[3]), poy = (int)arg_int(args[4]);
    double ptx = arg_float(args[5]), pty = arg_float(args[6]), pfx = arg_float(args[7]);
    double cx = arg_float(args[8]), cy = arg_float(args[9]), r = arg_float(args[10]);
    uint32_t col = (uint32_t)arg_int(args[11]);
    double a_fd = arg_float(args[12]);
    int mode = (int)arg_int(args[13]);
    if (col == 0u || !(a_fd > 0.004) || r < 0.5 || pw <= 0 || ph <= 0) return;
    double rr = r * r, inv_r = 1.0 / r;
    double scx = ptx + cx * pfx;
    double ax = ptx + (cx - r) * pfx, bx = ptx + (cx + r) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + cy - r), poy);
    int sy1 = std::min((int)std::ceil(pty + cy + r), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) return;
    double sr = (double)((col >> 16) & 255u), sg = (double)((col >> 8) & 255u), sb = (double)(col & 255u);
    uint32_t crgb = col & 0xFFFFFFu;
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
            double aa = mode == 0 ? (a_fd * (1.0 - d * d) * (1.0 - d * 0.5)) : (mode == 1 ? (a_fd * (1.0 - d) * (1.0 - d)) : (a_fd * (1.0 - d * d)));
            if (!(aa > 0.004)) continue;
            int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | crgb);
            blend_px_inline(Cbuf, row + sx, col, sr, sg, sb, aa, 1.0 - aa, emp);
        }
    }
}

// =========================================================================
// Kernel 45: holy_feather(C, B_i32, w, h, ox, oy, ptx, pty, pfx, pcs, psn, fd, x, y, ang, ln, wid, a, side, quill, edge, lead)
// =========================================================================
static void fn_holy_feather(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 22) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *B = arg_pi32_const(args[1]);
    int pw = (int)arg_int(args[2]), ph = (int)arg_int(args[3]);
    int pox = (int)arg_int(args[4]), poy = (int)arg_int(args[5]);
    double ptx = arg_float(args[6]), pty = arg_float(args[7]), pfx = arg_float(args[8]);
    double pcs = arg_float(args[9]), psn = arg_float(args[10]), fd = arg_float(args[11]);
    double x = arg_float(args[12]), y = arg_float(args[13]), ang = arg_float(args[14]);
    double ln = arg_float(args[15]), wid = arg_float(args[16]), a = arg_float(args[17]);
    int side = (int)arg_int(args[18]);
    double quill = arg_float(args[19]);
    int32_t edge = (int32_t)arg_int(args[20]), lead = (int32_t)arg_int(args[21]);
    if (ln < 1.5 || a <= 0.02 || pw <= 0 || ph <= 0) return;

    double ca = std::cos(ang), sa = std::sin(ang);
    double x1 = x + ca * ln, y1 = y + sa * ln;
    double pad = wid + 1.2;
    double bx0 = std::min(x, x1) - pad, by0 = std::min(y, y1) - pad;
    double bx1 = std::max(x, x1) + pad, by1 = std::max(y, y1) + pad;
    bool unrot = (psn == 0.0 && pcs == 1.0);
    int sx0, sx1, sy0, sy1;
    if (unrot) {
        double ax = ptx + bx0 * pfx, bx = ptx + bx1 * pfx;
        sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
        sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
        sy0 = std::max((int)std::floor(pty + by0), poy);
        sy1 = std::min((int)std::ceil(pty + by1), poy + ph - 1);
    } else {
        double ax2 = 1e30, bx2 = -1e30, ay2 = 1e30, by2 = -1e30;
        for (int k = 0; k < 4; ++k) {
            double xx = (k & 1) ? bx1 : bx0;
            double yy = (k & 2) ? by1 : by0;
            double sx = ptx + xx * pfx * pcs - yy * psn;
            double sy = pty + xx * pfx * psn + yy * pcs;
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
    if (sx0 > sx1 || sy0 > sy1) return;
    constexpr int32_t WHITE = (int32_t)0xFFFFFFFFu;
    double inv_ln = 1.0 / ln;
    uint32_t b2 = (uint32_t)B[2];
    double b2r = (double)((b2 >> 16) & 255u), b2g = (double)((b2 >> 8) & 255u), b2b = (double)(b2 & 255u);
    auto put_raw = [&](int idx, int sx, int by, int32_t col, double av) {
        if (col == 0) return;
        double al = av * fd;
        if (!(al < 1.0) || al > BAYER[by | (sx & 3)]) Cbuf[idx] = col;
    };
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
            double dx = px - x, dy = py - y;
            double u = (dx * ca + dy * sa) * inv_ln;
            if (u < 0.0 || u > 1.05) continue;
            double v = (-dx * sa + dy * ca) * (double)side;
            double av = std::fabs(v);
            double q1 = std::clamp((u - quill) / 0.22, 0.0, 1.0);
            double q2 = std::max(0.0, (u - 0.55) / 0.47);
            double wv = wid * std::sqrt(q1) * std::sqrt(std::max(0.0, 1.0 - q2 * q2));
            double lim = v < 0.0 ? wv * 0.42 : wv;
            double fv = u < 0.72 ? 1.0 : 1.0 - (u - 0.72) * 1.6;
            int idx = row + sx;
            if (av < 0.5 && u < 0.9) {
                put_raw(idx, sx, by, u < 0.5 ? WHITE : B[0], a);
                continue;
            }
            if (av > lim + 0.05 || wv < 0.5) continue;
            if (lim - av < 1.0) {
                if (v > 0.0) put_raw(idx, sx, by, u > 0.85 ? B[2] : edge, a * fv);
                else put_raw(idx, sx, by, lead, a);
                continue;
            }
            if (u < 0.72) {
                put_raw(idx, sx, by, u < 0.38 ? B[0] : B[1], a);
                continue;
            }
            double aa = a * fv * fd;
            if (b2 != 0u && aa > 0.004) {
                int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (b2 & 0xFFFFFFu));
                blend_px_inline(Cbuf, idx, b2, b2r, b2g, b2b, aa, 1.0 - aa, emp);
            }
        }
    }
}

// =========================================================================
// Kernel 46: nature_draw_spike(C, S_i32, nS, notch_u, notch_side, notch_d, n_notches, strata, n_strata, w, h, ox, oy, ptx, pty, pfx, fd, pf64, pi32)
// pf64: [x, base, sh, sw, lean, a, glint, clip, floor_y, slope]
// pi32: [white, half, seed]
// =========================================================================
static void fn_nature_draw_spike(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 19) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *S = arg_pi32_const(args[1]);
    int nS = (int)arg_int(args[2]);
    const double *nu = arg_pf64_const(args[3]);
    const int32_t *nside = arg_pi32_const(args[4]);
    const double *nd = arg_pf64_const(args[5]);
    int n_notches = (int)arg_int(args[6]);
    const double *strata = arg_pf64_const(args[7]);
    int n_strata = (int)arg_int(args[8]);
    int pw = (int)arg_int(args[9]), ph = (int)arg_int(args[10]);
    int pox = (int)arg_int(args[11]), poy = (int)arg_int(args[12]);
    double ptx = arg_float(args[13]), pty = arg_float(args[14]), pfx = arg_float(args[15]), fd = arg_float(args[16]);
    const double *pf = arg_pf64_const(args[17]);
    const int32_t *pi = arg_pi32_const(args[18]);

    double x = pf[0], base = pf[1], sh = pf[2], sw = pf[3], lean = pf[4];
    double a = pf[5], glint = pf[6], clip = pf[7], floor_y = pf[8], slope = pf[9];
    bool white = pi[0] != 0;
    int half = pi[1];
    int64_t seed = pi[2];
    if (sh < 1.5 || nS <= 0 || pw <= 0 || ph <= 0) return;

    int Y0 = (int)std::floor(base - sh) - 2;
    int NR = std::min(400, (int)std::ceil(base) - Y0 + 2);
    float RL[400], RR[400], RU[400];
    for (int k = 0; k < NR; ++k) {
        double u = (base - ((double)(Y0 + k) + 0.5)) / sh;
        RU[k] = (float)u;
        if (u < 0.0 || u > 1.0 || (double)(Y0 + k) + 0.5 > floor_y) {
            RL[k] = 1e30f;
            RR[k] = -1e30f;
        } else {
            double base_hw = (sw * 0.5) * std::pow(std::max(0.0, 1.0 - u), 0.85) + 0.3;
            double hwl = base_hw, hwr = base_hw;
            for (int ni = 0; ni < n_notches; ++ni) {
                if (u > nu[ni] && u < nu[ni] + 0.07) {
                    double dv = nd[ni] * (1.0 - u * 0.5);
                    if (nside[ni] == -1) hwl -= dv;
                    else if (nside[ni] == 1) hwr -= dv;
                }
            }
            RL[k] = (float)(x + lean * u - std::max(0.0, hwl));
            RR[k] = (float)(x + lean * u + std::max(0.0, hwr));
        }
    }

    auto inside = [&](int px, int py) -> bool {
        int k = py - Y0;
        double fx = (double)px + 0.5;
        if (k < 0 || k >= NR || fx < (double)RL[k] || fx > (double)RR[k]) return false;
        if (clip < 1.0 && (double)RU[k] > clip + (h2(px, 77) - 0.5) * 0.07) return false;
        if (half == 0) return true;
        double q = ((fx - (double)RL[k]) / std::max(0.5, (double)RR[k] - (double)RL[k])) * 2.0 - 1.0;
        return half < 0 ? (q < -0.18) : (q >= -0.18);
    };

    constexpr int32_t WHITE = (int32_t)0xFFFFFFFFu;
    int X0 = (int)std::floor(x - sw * 0.5 - std::fabs(lean) - 2.0);
    int X1 = (int)std::ceil(x + sw * 0.5 + std::fabs(lean) + 2.0);
    int py0 = (int)std::floor(base - sh) - 1;
    int py1 = (int)std::ceil(base);
    double al = a * fd;
    bool opaque = !(al < 1.0);
    for (int py = py0; py < py1; ++py) {
        int sy = (int)std::floor(pty + (double)py + 0.5);
        int ry = sy - poy;
        if (ry < 0 || ry >= ph) continue;
        int row = ry * pw;
        int by = (sy & 3) << 2;
        int k0 = py - Y0;
        double u = (k0 >= 0 && k0 < NR) ? (double)RU[k0] : -1.0;
        double c_axis = x + lean * u;
        double lv = (k0 >= 0 && k0 < NR) ? (double)RL[k0] : 1e30;
        double rv = (k0 >= 0 && k0 < NR) ? (double)RR[k0] : -1e30;
        double span = std::max(0.5, rv - lv);
        double inv_span = 1.0 / span;
        double ridge_w = std::max(0.09, 0.55 / std::max(1.0, rv - lv));
        bool floor_ok = ((double)py + 0.5 <= floor_y);
        bool above_base = ((double)py < base - 1.0);
        for (int px = X0; px <= X1; ++px) {
            int32_t col = 0;
            if (!inside(px, py)) {
                if (floor_ok && (inside(px - 1, py) || inside(px + 1, py) || inside(px, py + 1) || (inside(px, py - 1) && above_base))) {
                    col = S[0];
                } else {
                    continue;
                }
            } else if (white) {
                col = WHITE;
            } else {
                double fx = (double)px + 0.5;
                int band = 0;
                bool st = false;
                for (int si = 0; si < n_strata; ++si) {
                    double d = u * sh - strata[si] * sh - slope * (fx - c_axis);
                    if (d > 0.0) band++;
                    if (std::fabs(d) < 0.5) st = true;
                }
                double jog = (h2(band, seed) - 0.5) * 0.3;
                double q = ((fx - lv) * inv_span) * 2.0 - 1.0;
                double qr = -0.18 + jog;
                int i = 0;
                if (u > 0.93) i = q < qr + 0.3 ? 7 : 5;
                else if (std::fabs(q - qr) < ridge_w) i = 7;
                else if (q < qr) i = (fx - lv < 1.0) ? 7 : (q < -0.5 + jog ? 6 : 5);
                else i = (rv - fx < 1.0) ? 3 : (q < 0.38 + jog ? 4 : 2);
                if (st && i < 7) i--;
                double fleck = h2((int64_t)px * 7 + 3, (int64_t)py * 13 + 5);
                if (fleck < 0.035) i = q < qr ? 7 : i - 1;
                else if (fleck > 0.965) i--;
                if (glint >= 0.0 && q < qr + 0.1) {
                    double g = std::fabs(u - glint);
                    if (g < 0.035) i = 8;
                    else if (g < 0.07) i = std::max(i, 7);
                }
                col = i >= 8 ? WHITE : S[std::clamp(i, 0, nS - 1)];
            }
            if (col == 0 || !(a > 0.0)) continue;
            int sx = (int)std::floor(ptx + ((double)px + 0.5) * pfx);
            int rx = sx - pox;
            if (rx < 0 || rx >= pw) continue;
            if (opaque || al > BAYER[by | (sx & 3)]) Cbuf[row + rx] = col;
        }
    }
}

// =========================================================================
// Kernel 47: nature_draw_rock(C, pts_x, pts_y, n_pts, S_i32, nS, w, h, ox, oy, ptx, pty, pfx, fd, x, y, s, a, alpha, white)
// =========================================================================
static void fn_nature_draw_rock(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 20) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const double *ptx_a = arg_pf64_const(args[1]);
    const double *pty_a = arg_pf64_const(args[2]);
    int m = (int)arg_int(args[3]);
    const int32_t *S = arg_pi32_const(args[4]);
    int nS = (int)arg_int(args[5]);
    int pw = (int)arg_int(args[6]), ph = (int)arg_int(args[7]);
    int pox = (int)arg_int(args[8]), poy = (int)arg_int(args[9]);
    double ptx = arg_float(args[10]), pty = arg_float(args[11]), pfx = arg_float(args[12]), fd = arg_float(args[13]);
    double x = arg_float(args[14]), y = arg_float(args[15]), s = arg_float(args[16]);
    double a = arg_float(args[17]), alpha = arg_float(args[18]);
    bool white = arg_bool(args[19]);
    if (m <= 0 || m > 32 || nS <= 0 || !(alpha > 0.0)) return;
    constexpr double LX = -0.6, LY = -0.8, TAU = 6.28318530717958647692;
    constexpr int32_t WHITE = (int32_t)0xFFFFFFFFu;
    int top = nS - 2;
    double ca = std::cos(a), sa = std::sin(a);
    double vx[32], vy[32], ang[32], lit[32];
    for (int i = 0; i < m; ++i) {
        vx[i] = (ptx_a[i] * ca - pty_a[i] * sa) * s;
        vy[i] = (ptx_a[i] * sa + pty_a[i] * ca) * s;
        ang[i] = std::atan2(vy[i], vx[i]);
    }
    for (int i = 0; i < m; ++i) {
        int ni = (i + 1) % m;
        double ex = vx[ni] - vx[i], ey = vy[ni] - vy[i];
        double l = std::sqrt(ex * ex + ey * ey);
        if (l == 0.0) l = 1.0;
        double nx = ey / l, ny = -ex / l;
        if (nx * (vx[i] + vx[ni]) + ny * (vy[i] + vy[ni]) < 0.0) { nx = -nx; ny = -ny; }
        lit[i] = nx * LX + ny * LY;
    }
    int X0 = (int)std::floor(x) - (int)std::ceil(s * 1.25) - 1;
    int Y0 = (int)std::floor(y) - (int)std::ceil(s * 1.25) - 1;
    int N = std::min(62, 2 * (int)std::ceil(s * 1.25) + 3);
    uint8_t mask[64 * 64];
    uint8_t face[64 * 64];
    for (int j = 0; j < N; ++j) {
        double dy = (double)(Y0 + j) + 0.5 - y;
        for (int i = 0; i < N; ++i) {
            double dx = (double)(X0 + i) + 0.5 - x;
            bool ins = false;
            int pj = m - 1;
            for (int pi = 0; pi < m; pj = pi++) {
                if ((vy[pi] > dy) != (vy[pj] > dy) && dx < ((vx[pj] - vx[pi]) * (dy - vy[pi])) / (vy[pj] - vy[pi]) + vx[pi]) {
                    ins = !ins;
                }
            }
            int k = j * 64 + i;
            mask[k] = ins ? 1 : 0;
            if (!ins) continue;
            double g = std::atan2(dy, dx);
            int f = 0;
            for (int q = 0; q < m; ++q) {
                double a0 = ang[q], a1 = ang[(q + 1) % m];
                double d = std::fmod(g - a0, TAU);
                double span = std::fmod(a1 - a0, TAU);
                if (d < 0.0) d += TAU;
                if (span < 0.0) span += TAU;
                if (d <= span) { f = q; break; }
            }
            face[k] = (uint8_t)f;
        }
    }
    auto at = [&](int i, int j) -> bool {
        return i >= 0 && j >= 0 && i < N && j < N && mask[j * 64 + i] == 1;
    };
    double al = alpha * fd;
    bool opaque = !(al < 1.0);
    for (int j = -1; j <= N; ++j) {
        int Y = Y0 + j;
        int sy = (int)std::floor(pty + (double)Y + 0.5);
        int ry = sy - poy;
        if (ry < 0 || ry >= ph) continue;
        int row = ry * pw;
        int by = (sy & 3) << 2;
        for (int i = -1; i <= N; ++i) {
            int32_t col = 0;
            if (!at(i, j)) {
                if (at(i - 1, j) || at(i + 1, j) || at(i, j - 1) || at(i, j + 1)) col = S[0];
                else continue;
            } else if (white) {
                col = WHITE;
            } else {
                double L = lit[face[j * 64 + i]];
                bool edge = !at(i - 1, j) || !at(i + 1, j) || !at(i, j - 1) || !at(i, j + 1);
                if (L > 0.55) col = S[top];
                else if (L > 0.15) col = S[top - 1];
                else if (L > -0.3) col = S[top - 2];
                else col = S[top - 3];
                if (edge) col = L > 0.3 ? S[top + 1] : (L < -0.2 ? S[std::max(1, top - 4)] : col);
            }
            if (col == 0) continue;
            int sx = (int)std::floor(ptx + ((double)(X0 + i) + 0.5) * pfx);
            int rx = sx - pox;
            if (rx < 0 || rx >= pw) continue;
            if (opaque || al > BAYER[by | (sx & 3)]) Cbuf[row + rx] = col;
        }
    }
}

// =========================================================================
// Kernel 48: nature_draw_leaf(C, pal_i32, w, h, ox, oy, ptx, pty, pfx, fd, x, y, len, wid, ang, fl, alpha)
// =========================================================================
static void fn_nature_draw_leaf(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 17) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *pal = arg_pi32_const(args[1]);
    int pw = (int)arg_int(args[2]), ph = (int)arg_int(args[3]);
    int pox = (int)arg_int(args[4]), poy = (int)arg_int(args[5]);
    double ptx = arg_float(args[6]), pty = arg_float(args[7]), pfx = arg_float(args[8]), fd = arg_float(args[9]);
    double x = arg_float(args[10]), y = arg_float(args[11]), len = arg_float(args[12]), wid = arg_float(args[13]);
    double ang = arg_float(args[14]), fl = arg_float(args[15]), alpha = arg_float(args[16]);
    if (!(alpha > 0.0) || len <= 0.0) return;
    constexpr double PI_D = 3.14159265358979323846;
    double ca = std::cos(ang), sa = std::sin(ang), sq = std::cos(fl);
    double wv = std::max(0.55, std::fabs(sq) * wid);
    bool under = sq < 0.0;
    int R = (int)std::ceil(len * 0.5 + 2.0);
    int X = (int)jround(x), Y = (int)jround(y);
    double inv_len = 1.0 / len;
    auto leaf_side = [&](int i, int j) -> int {
        double u = ((double)i + 0.5) * ca + ((double)j + 0.5) * sa + len * 0.5;
        if (u < 0.0 || u > len) return 0;
        double v = -((double)i + 0.5) * sa + ((double)j + 0.5) * ca;
        double half = wv * std::pow(std::sin(PI_D * u * inv_len), 0.75);
        if (std::fabs(v) > half) return 0;
        return v < 0.0 ? 1 : 2;
    };
    double al = alpha * fd;
    bool opaque = !(al < 1.0);
    for (int j = -R; j <= R; ++j) {
        int sy = (int)std::floor(pty + (double)(Y + j) + 0.5);
        int ry = sy - poy;
        if (ry < 0 || ry >= ph) continue;
        int row = ry * pw;
        int by = (sy & 3) << 2;
        for (int i = -R; i <= R; ++i) {
            int s = leaf_side(i, j);
            int32_t col = 0;
            if (s == 0) {
                if (leaf_side(i - 1, j) != 0 || leaf_side(i + 1, j) != 0 || leaf_side(i, j - 1) != 0 || leaf_side(i, j + 1) != 0) col = pal[0];
                else continue;
            } else {
                double u = ((double)i + 0.5) * ca + ((double)j + 0.5) * sa + len * 0.5;
                double v = -((double)i + 0.5) * sa + ((double)j + 0.5) * ca;
                bool rib = std::fabs(v) < 0.5 && u > len * 0.12 && u < len * 0.88 && wv > 1.2;
                col = rib ? pal[1] : (((s == 1) != under) ? pal[3] : pal[2]);
            }
            if (col == 0) continue;
            int sx = (int)std::floor(ptx + ((double)(X + i) + 0.5) * pfx);
            int rx = sx - pox;
            if (rx < 0 || rx >= pw) continue;
            if (opaque || al > BAYER[by | (sx & 3)]) Cbuf[row + rx] = col;
        }
    }
    put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, (double)X - ca * (len * 0.5 + 1.0), (double)Y - sa * (len * 0.5 + 1.0), pal[1], alpha);
}

// =========================================================================
// Kernel 49: ice_blade(C, C_i32, nC, w, h, ox, oy, ptx, pty, pfx, pcs, psn, fd, bx, by, tx_b, ty_b, wid, a, dim, jag, glint, white)
// =========================================================================
static void fn_ice_blade(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 23) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *PAL = arg_pi32_const(args[1]);
    int nC = (int)arg_int(args[2]);
    int pw = (int)arg_int(args[3]), ph = (int)arg_int(args[4]);
    int pox = (int)arg_int(args[5]), poy = (int)arg_int(args[6]);
    double ptx = arg_float(args[7]), pty = arg_float(args[8]), pfx = arg_float(args[9]);
    double pcs = arg_float(args[10]), psn = arg_float(args[11]), fd = arg_float(args[12]);
    double bx = arg_float(args[13]), by_b = arg_float(args[14]), tx_b = arg_float(args[15]), ty_b = arg_float(args[16]);
    double wid = arg_float(args[17]), a = arg_float(args[18]);
    int dim = (int)arg_int(args[19]);
    double jag = arg_float(args[20]), glint = arg_float(args[21]);
    bool white = arg_bool(args[22]);
    double dx = tx_b - bx, dy = ty_b - by_b;
    double L = std::sqrt(dx * dx + dy * dy);
    if (L < 1.5 || wid < 0.5 || nC <= 0 || pw <= 0 || ph <= 0) return;
    double ux = dx / L, uy = dy / L, nx = -uy, ny = ux;
    double hw = wid * 0.5, pad = hw + 2.0;
    double bx0 = std::min(bx, tx_b) - pad, by0 = std::min(by_b, ty_b) - pad;
    double bx1 = std::max(bx, tx_b) + pad, by1 = std::max(by_b, ty_b);
    bool unrot = (psn == 0.0 && pcs == 1.0);
    int sx0, sx1, sy0, sy1;
    if (unrot) {
        double ax = ptx + bx0 * pfx, bxx = ptx + bx1 * pfx;
        sx0 = std::max((int)std::floor(std::min(ax, bxx)), pox);
        sx1 = std::min((int)std::ceil(std::max(ax, bxx)), pox + pw - 1);
        sy0 = std::max((int)std::floor(pty + by0), poy);
        sy1 = std::min((int)std::ceil(pty + by1), poy + ph - 1);
    } else {
        double ax2 = 1e30, bx2 = -1e30, ay2 = 1e30, by2 = -1e30;
        for (int k = 0; k < 4; ++k) {
            double xx = (k & 1) ? bx1 : bx0;
            double yy = (k & 2) ? by1 : by0;
            double sx = ptx + xx * pfx * pcs - yy * psn;
            double sy = pty + xx * pfx * psn + yy * pcs;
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
    if (sx0 > sx1 || sy0 > sy1) return;
    auto K = [&](int i) -> int32_t { return PAL[std::clamp(i - dim, 0, nC - 1)]; };
    int32_t k0 = K(0), k1 = K(1), k2 = K(2), k3 = K(3), k4 = K(4), k5 = K(5), k6 = K(6), k7 = K(7);
    constexpr int32_t WHITE = (int32_t)0xFFFFFFFFu;
    double inv_L = 1.0 / L;
    double al = a * fd;
    bool opaque = !(al < 1.0);
    for (int sy = sy0; sy <= sy1; ++sy) {
        int row = (sy - poy) * pw - pox;
        int by_m = (sy & 3) << 2;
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
            double rx = x - bx, ry = y - by_b;
            double u = (rx * ux + ry * uy) * inv_L;
            if (u < 0.0) continue;
            double s = rx * nx + ry * ny;
            double uc = u < 1.0 ? u : 1.0;
            double lv = hw * (1.0 - uc) + 0.35;
            double rv = hw * (1.0 - uc) * ((jag >= 0.0 && uc > jag) ? 0.55 : 1.0) + 0.35;
            int32_t col = 0;
            if (u > 1.0 || s < -lv || s > rv) {
                double over = u > 1.0 ? (u - 1.0) * L : 0.0;
                double outd = std::max(over, s < -lv ? (-lv - s) : (s - rv));
                if (outd < 1.0 && u < 1.0 + inv_L) col = k0;
                else continue;
            } else if (white) {
                col = WHITE;
            } else {
                double rd = -wid * 0.12 * (1.0 - u);
                if (u > 0.88) col = WHITE;
                else if (std::fabs(s - rd) < 0.55) col = k6;
                else if (s < rd) col = (s + lv < 1.0) ? k6 : ((s + lv) / std::max(1.0, rd + lv) > 0.55 ? k5 : k4);
                else col = (rv - s < 1.1) ? k1 : ((s - rd) / std::max(1.0, rv - rd) > 0.5 ? k2 : k3);
                int32_t hv = (int32_t)(((uint32_t)(int32_t)std::floor(x) * 73856093u) ^ ((uint32_t)(int32_t)std::floor(y) * 19349663u));
                if (jag >= 0.0 && std::fabs(u - jag) * L < 0.8 && s > rd) col = k6;
                else if (s < rd && col != k6 && (hv % 997) < 30) col = k7;
                if (glint >= 0.0 && s <= rd + 0.6) {
                    double g = std::fabs(u - glint) * L;
                    if (g < 0.8) col = WHITE;
                    else if (g < 1.8) col = k6;
                }
            }
            if (col == 0) continue;
            if (opaque || al > BAYER[by_m | (sx & 3)]) Cbuf[row + sx] = col;
        }
    }
}

// =========================================================================
// Kernel 50: poly_blend(C, pxs, pys, n, w, h, ox, oy, ptx, pty, pfx, col, aa)
// =========================================================================
static void fn_poly_blend(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 13) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const double *pxs = arg_pf64_const(args[1]);
    const double *pys = arg_pf64_const(args[2]);
    int n = (int)arg_int(args[3]);
    int pw = (int)arg_int(args[4]), ph = (int)arg_int(args[5]);
    int pox = (int)arg_int(args[6]), poy = (int)arg_int(args[7]);
    double ptx = arg_float(args[8]), pty = arg_float(args[9]), pfx = arg_float(args[10]);
    uint32_t col = (uint32_t)arg_int(args[11]);
    double aa = arg_float(args[12]);
    if (col == 0u || !(aa > 0.004) || n <= 0 || pw <= 0 || ph <= 0) return;
    double x0 = 1e30, y0 = 1e30, x1 = -1e30, y1 = -1e30;
    for (int i = 0; i < n; ++i) {
        if (pxs[i] < x0) x0 = pxs[i];
        if (pxs[i] > x1) x1 = pxs[i];
        if (pys[i] < y0) y0 = pys[i];
        if (pys[i] > y1) y1 = pys[i];
    }
    int iy0 = (int)std::floor(y0), iy1 = (int)std::ceil(y1);
    int ix0 = (int)std::floor(x0), ix1 = (int)std::ceil(x1);
    double sr = (double)((col >> 16) & 255u), sg = (double)((col >> 8) & 255u), sb = (double)(col & 255u);
    double oma = 1.0 - aa;
    int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (col & 0xFFFFFFu));
    for (int y = iy0; y <= iy1; ++y) {
        int ry = (int)std::floor(pty + (double)y + 0.5) - poy;
        if (ry < 0 || ry >= ph) continue;
        double py = (double)y + 0.5;
        int row = ry * pw;
        for (int x = ix0; x <= ix1; ++x) {
            double px = (double)x + 0.5;
            bool inside = false;
            int j = n - 1;
            for (int i = 0; i < n; j = i++) {
                double yi = pys[i], yj = pys[j];
                if ((yi > py) != (yj > py) && px < ((pxs[j] - pxs[i]) * (py - yi)) / (yj - yi) + pxs[i]) {
                    inside = !inside;
                }
            }
            if (!inside) continue;
            int rx = (int)std::floor(ptx + ((double)x + 0.5) * pfx) - pox;
            if (rx >= 0 && rx < pw) blend_px_inline(Cbuf, row + rx, col, sr, sg, sb, aa, oma, emp);
        }
    }
}

// =========================================================================
// Kernel 51: poly_ridge(C, pxs, pys, n, w, h, ox, oy, ptx, pty, pfx, fd, qx, qy, nx, ny, lit_c, mid_c, deep_c, a)
// =========================================================================
static void fn_poly_ridge(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 20) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const double *pxs = arg_pf64_const(args[1]);
    const double *pys = arg_pf64_const(args[2]);
    int n = (int)arg_int(args[3]);
    int pw = (int)arg_int(args[4]), ph = (int)arg_int(args[5]);
    int pox = (int)arg_int(args[6]), poy = (int)arg_int(args[7]);
    double ptx = arg_float(args[8]), pty = arg_float(args[9]), pfx = arg_float(args[10]), fd = arg_float(args[11]);
    double qx = arg_float(args[12]), qy = arg_float(args[13]), nx = arg_float(args[14]), ny = arg_float(args[15]);
    int32_t lit_c = (int32_t)arg_int(args[16]), mid_c = (int32_t)arg_int(args[17]), deep_c = (int32_t)arg_int(args[18]);
    double a = arg_float(args[19]);
    if (n <= 0 || pw <= 0 || ph <= 0) return;
    double x0 = 1e30, y0 = 1e30, x1 = -1e30, y1 = -1e30;
    for (int i = 0; i < n; ++i) {
        if (pxs[i] < x0) x0 = pxs[i];
        if (pxs[i] > x1) x1 = pxs[i];
        if (pys[i] < y0) y0 = pys[i];
        if (pys[i] > y1) y1 = pys[i];
    }
    double ax = ptx + x0 * pfx, bx = ptx + x1 * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + y0), poy);
    int sy1 = std::min((int)std::ceil(pty + y1), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) return;
    double al = a * fd;
    bool opaque = !(al < 1.0);
    for (int sy = sy0; sy <= sy1; ++sy) {
        double ly = (double)sy + 0.5 - pty;
        int row = (sy - poy) * pw - pox;
        int by = (sy & 3) << 2;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double lx = ((double)sx + 0.5 - ptx) * pfx;
            bool inside = false;
            int j = n - 1;
            for (int i = 0; i < n; j = i++) {
                double yi = pys[i], yj = pys[j];
                if ((yi > ly) != (yj > ly) && lx < ((pxs[j] - pxs[i]) * (ly - yi)) / (yj - yi) + pxs[i]) {
                    inside = !inside;
                }
            }
            if (!inside) continue;
            double d = (lx - qx) * nx + (ly - qy) * ny;
            int32_t col = d > 0.6 ? lit_c : (d > -0.6 ? mid_c : deep_c);
            if (col != 0 && (opaque || al > BAYER[by | (sx & 3)])) Cbuf[row + sx] = col;
        }
    }
}

// =========================================================================
// Kernel 52: shadow_sphere(C, L, lx0, lx1, pal_i32, w, h, ox, oy, ptx, pty, pfx, fd, lk, Y_pos, r, t, heat) -> packed ly0|(ly1<<16) or -1
// =========================================================================
static void fn_shadow_sphere(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 18) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *pal = arg_pi32_const(args[4]);
    int pw = (int)arg_int(args[5]), ph = (int)arg_int(args[6]);
    int pox = (int)arg_int(args[7]), poy = (int)arg_int(args[8]);
    double ptx = arg_float(args[9]), pty = arg_float(args[10]), pfx = arg_float(args[11]);
    double fd = arg_float(args[12]), lk = arg_float(args[13]);
    double Y_pos = arg_float(args[14]), r = arg_float(args[15]), t = arg_float(args[16]), heat = arg_float(args[17]);
    if (r < 0.6 || pw <= 0 || ph <= 0) { ret_int(r_ret, -1); return; }
    double E = r + 12.0 * heat + 2.0;
    double ax = ptx - E * pfx, bx = ptx + E * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + Y_pos - E), poy);
    int sy1 = std::min((int)std::ceil(pty + Y_pos + E), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) { ret_int(r_ret, -1); return; }
    constexpr double TAU = 6.28318530717958647692;
    constexpr int32_t WHITE = (int32_t)0xFFFFFFFFu;
    double E2 = E * E;
    int ly_min = ph, ly_max = -1;
    for (int sy = sy0; sy <= sy1; ++sy) {
        double y = (double)sy + 0.5 - pty;
        double dy = y - Y_pos;
        double dy2 = dy * dy;
        if (dy2 > E2) continue;
        int ry = sy - poy;
        int row = ry * pw - pox;
        int by = (sy & 3) << 2;
        int rmin = pw, rmax = -1;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double x = ((double)sx + 0.5 - ptx) * pfx;
            double d2 = x * x + dy2;
            if (d2 > E2) continue;
            double d = std::sqrt(d2);
            int32_t col = 0;
            double a_out = 1.0, k_out = 0.0;
            if (d < r - 0.5) {
                double e = r - d;
                double ang = std::atan2(dy, x);
                if (e < 1.4 && std::cos(ang - 0.8) > 0.55) col = pal[2];
                else if (r > 8.0 && (x + r * 0.45) * (x + r * 0.45) + (dy + r * 0.45) * (dy + r * 0.45) < 1.6) col = pal[3];
                else col = pal[0];
            } else {
                double e2 = d - (r - 0.5);
                if (e2 < 1.0) {
                    col = std::sin(std::atan2(dy, x) * 7.0 + t * 9.0) > -0.6 ? WHITE : pal[7];
                    k_out = 0.4;
                } else {
                    double ang2 = std::atan2(dy + e2 * 0.6, x);
                    double top = std::max(0.0, -std::sin(ang2));
                    double a1 = ang2 - t * 0.9;
                    double a2 = ang2 + t * 1.7;
                    int i1 = (int)jround((a1 * 9.0) / TAU);
                    int i2 = (int)jround((a2 * 15.0) / TAU);
                    double c1 = 0.5 + 0.5 * std::cos(a1 * 9.0);
                    double T1 = (c1 * c1 * c1) * (0.55 + 0.45 * noise1(t * 7.0 + (double)i1 * 3.7, 1));
                    double c2 = 0.5 + 0.5 * std::cos(a2 * 15.0);
                    double c2_2 = c2 * c2;
                    double T2 = (c2_2 * c2_2) * (0.5 + 0.5 * noise1(t * 11.0 + (double)i2 * 5.1, 2));
                    double hv = heat * (0.3 + 0.95 * top) * (1.5 + 12.0 * std::max(0.0, T1) + 6.0 * std::max(0.0, T2));
                    if (e2 > hv + 1.0) continue;
                    double u = (e2 - 1.0) / hv;
                    col = u < 0.18 ? WHITE : (u < 0.4 ? pal[7] : (u < 0.62 ? pal[6] : (u < 0.84 ? pal[5] : pal[4])));
                    a_out = u < 0.8 ? 1.0 : (1.0 - u) * 5.0;
                    if (u < 0.6 && (((int)std::floor(x) + (int)std::floor(y)) & 1) == 0) k_out = 0.25 * (1.0 - u);
                }
            }
            int idx = row + sx;
            if (col != 0) {
                double al = a_out * fd;
                if (!(al < 1.0) || al > BAYER[by | (sx & 3)]) Cbuf[idx] = col;
            }
            if (k_out > 0.0) {
                double kk = k_out * lk;
                if (kk > 0.004) {
                    uint32_t lc = (uint32_t)col;
                    add_light_px(Lbuf, idx, (double)(lc & 255u), (double)((lc >> 8) & 255u), (double)((lc >> 16) & 255u), kk, false);
                    int rx = sx - pox;
                    if (rx < rmin) rmin = rx;
                    if (rx > rmax) rmax = rx;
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
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel 53: shadow_shard(C, pal_i32, w, h, ox, oy, ptx, pty, pfx, fd, bx, by, ba, bs, fa, lx, ly, lk)
// =========================================================================
static void fn_shadow_shard(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 18) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *pal = arg_pi32_const(args[1]);
    int pw = (int)arg_int(args[2]), ph = (int)arg_int(args[3]);
    int pox = (int)arg_int(args[4]), poy = (int)arg_int(args[5]);
    double ptx = arg_float(args[6]), pty = arg_float(args[7]), pfx = arg_float(args[8]), fd = arg_float(args[9]);
    double bx = arg_float(args[10]), by_b = arg_float(args[11]), ba = arg_float(args[12]), bs = arg_float(args[13]);
    double fa = arg_float(args[14]), lx = arg_float(args[15]), ly = arg_float(args[16]), lk = arg_float(args[17]);
    double ca = std::cos(ba), sa = std::sin(ba);
    double L = std::max(2.0, bs), W = std::max(2.0, L * 0.55);
    double side = (-sa * (lx - bx) + ca * (ly - by_b) > 0.0) ? 1.0 : -1.0;
    int rim_idx = lk > 0.6 ? 6 : (lk > 0.3 ? 5 : (lk > 0.08 ? 4 : 3));
    int32_t rim = pal[rim_idx];
    int32_t rim_back = pal[std::max(3, rim_idx - 1)];
    double E = L * 0.5 + 1.5;
    double ax = ptx + (bx - E) * pfx, bxx = ptx + (bx + E) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bxx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bxx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + by_b - E), poy);
    int sy1 = std::min((int)std::ceil(pty + by_b + E), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) return;
    constexpr int32_t WHITE = (int32_t)0xFFFFFFFFu;
    double al = fa * fd;
    bool opaque = !(al < 1.0);
    double halfL = L * 0.5;
    for (int sy = sy0; sy <= sy1; ++sy) {
        double dy = (double)sy + 0.5 - pty - by_b;
        int row = (sy - poy) * pw - pox;
        int by_m = (sy & 3) << 2;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double dx = ((double)sx + 0.5 - ptx) * pfx - bx;
            double u = dx * ca + dy * sa;
            if (u < -halfL - 0.4 || u > halfL + 0.4) continue;
            double v = (-dx * sa + dy * ca) * side;
            double half = ((W * 0.5) * (halfL - u)) / L + 0.4;
            if (std::fabs(v) > half) continue;
            int32_t col;
            if (u > halfL - 1.3 && lk > 0.3) col = WHITE;
            else if (v > half - 1.0) col = u > -L * 0.25 ? rim : rim_back;
            else if (v < -half + 1.0) col = pal[1];
            else col = pal[2];
            if (opaque || al > BAYER[by_m | (sx & 3)]) Cbuf[row + sx] = col;
        }
    }
}

// =========================================================================
// Kernel 54: sim_crystal(C, shades_i32, nS, w, h, ox, oy, ptx, pty, pfx, fd, x, base, ch, cw, lean, alpha, glint, white)
// =========================================================================
static void fn_sim_crystal(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 19) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *shades = arg_pi32_const(args[1]);
    int nS = (int)arg_int(args[2]);
    int pw = (int)arg_int(args[3]), ph = (int)arg_int(args[4]);
    int pox = (int)arg_int(args[5]), poy = (int)arg_int(args[6]);
    double ptx = arg_float(args[7]), pty = arg_float(args[8]), pfx = arg_float(args[9]), fd = arg_float(args[10]);
    double x = arg_float(args[11]), base = arg_float(args[12]), ch = arg_float(args[13]), cw = arg_float(args[14]);
    double lean = arg_float(args[15]), alpha = arg_float(args[16]), glint = arg_float(args[17]);
    bool white = arg_bool(args[18]);
    if (ch < 1.5 || nS <= 0 || !(alpha > 0.0)) return;
    auto shade_of = [&](int i) -> int32_t { return shades[std::max(0, nS - 1 - i)]; };
    int32_t sh1 = shade_of(1), sh2 = shade_of(2), sh3 = shade_of(3), sh4 = shade_of(4), sh5 = shade_of(5), sh6 = shade_of(std::min(nS - 2, 6));
    constexpr int32_t WHITE = (int32_t)0xFFFFFFFFu;
    double top = base - ch, ridge0 = x - cw * 0.14;
    auto inside = [&](int px, int py) -> bool {
        double u = (base - ((double)py + 0.5)) / ch;
        return u >= 0.0 && u <= 1.0 && std::fabs((double)px + 0.5 - (x + lean * u)) <= (cw * 0.5) * (1.0 - u) + 0.35;
    };
    int py0 = (int)std::floor(top) - 1, py1 = (int)std::ceil(base);
    int px0 = (int)std::floor(x - cw * 0.5 - std::fabs(lean) - 2.0);
    int px1 = (int)std::ceil(x + cw * 0.5 + std::fabs(lean) + 2.0);
    double al = alpha * fd;
    bool opaque = !(al < 1.0);
    for (int py = py0; py < py1; ++py) {
        int sy = (int)std::floor(pty + (double)py + 0.5);
        int ry = sy - poy;
        if (ry < 0 || ry >= ph) continue;
        int row = ry * pw;
        int by = (sy & 3) << 2;
        double u = (base - ((double)py + 0.5)) / ch;
        double rx_r = ridge0 + (x + lean - ridge0) * u;
        double axis = x + lean * u;
        double hw = (cw * 0.5) * (1.0 - u) + 0.35;
        bool above_base = ((double)py < base - 1.0);
        for (int px = px0; px <= px1; ++px) {
            int32_t col = 0;
            if (!inside(px, py)) {
                if (inside(px - 1, py) || inside(px + 1, py) || inside(px, py + 1) || (inside(px, py - 1) && above_base)) col = shades[0];
                else continue;
            } else if (white) {
                col = WHITE;
            } else {
                double fx = (double)px + 0.5;
                if (u > 0.9) col = WHITE;
                else if (std::fabs(fx - rx_r) < 0.55) col = sh1;
                else if (fx < rx_r) col = (fx - (axis - hw) < 1.0) ? sh1 : ((fx - (axis - hw)) / std::max(1.0, rx_r - (axis - hw)) > 0.55 ? sh2 : sh3);
                else col = (axis + hw - fx < 1.2) ? sh6 : ((fx - rx_r) / std::max(1.0, axis + hw - rx_r) > 0.5 ? sh5 : sh4);
                if (glint >= 0.0 && fx <= rx_r + 0.6) {
                    double g = std::fabs(u - glint);
                    if (g < 0.05) col = WHITE;
                    else if (g < 0.1) col = sh1;
                }
            }
            if (col == 0) continue;
            int sx = (int)std::floor(ptx + ((double)px + 0.5) * pfx);
            int rx = sx - pox;
            if (rx < 0 || rx >= pw) continue;
            if (opaque || al > BAYER[by | (sx & 3)]) Cbuf[row + rx] = col;
        }
    }
}

// =========================================================================
// Kernel 55: weather_storm_deck(C, L, lx0, lx1, fd_arr, ramp_i32, rx_a, rh_a, rrx_a, roff_i32, srcs_f64, n_srcs, pi32, pf64) -> 1 if lit
// pi32: [PW, PH, pox, poy, bx0, bx1, by0, v3]
// pf64: [ptx, pty, pfx, lk_s, drift, mo]
// =========================================================================
static void fn_weather_storm_deck(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 14) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *fd = arg_pf64_const(args[4]);
    const int32_t *ramp = arg_pi32_const(args[5]);
    const double *rx_a = arg_pf64_const(args[6]);
    const double *rh_a = arg_pf64_const(args[7]);
    const double *rrx_a = arg_pf64_const(args[8]);
    const int32_t *roff = arg_pi32_const(args[9]);
    const double *srcs = arg_pf64_const(args[10]);
    int n_srcs = (int)arg_int(args[11]);
    const int32_t *pi = arg_pi32_const(args[12]);
    const double *pf = arg_pf64_const(args[13]);

    int PW = pi[0], PH = pi[1], pox = pi[2], poy = pi[3];
    int bx0 = pi[4], bx1 = pi[5], by0 = pi[6];
    uint32_t v3 = (uint32_t)pi[7];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], lk_s = pf[3], drift = pf[4], mo = pf[5];
    double v3r = (double)(v3 & 255u), v3g = (double)((v3 >> 8) & 255u), v3b = (double)((v3 >> 16) & 255u);

    auto samp = [&](double fu, double fv) -> double {
        int fx0 = (int)std::floor(fu), fy0 = (int)std::floor(fv);
        double ffx = fu - (double)fx0, ffy = fv - (double)fy0;
        int ux0 = fx0 & 255, ux1 = (fx0 + 1) & 255;
        int uy0 = (fy0 & 127) << 8, uy1 = ((fy0 + 1) & 127) << 8;
        double a = fd[uy0 + ux0], b = fd[uy0 + ux1], c = fd[uy1 + ux0], e = fd[uy1 + ux1];
        return a + (b - a) * ffx + (c - a + (a - b - c + e) * ffx) * ffy;
    };

    static constexpr double RBASE[3] = {-161.0, -150.0, -140.0};
    static constexpr double RWOB[3] = {3.0, 3.0, 3.0};
    static constexpr int RTONE[3][4] = {{1, 2, 3, 4}, {1, 2, 3, 5}, {2, 2, 3, 5}};
    static constexpr int RTEX[3] = {1, 1, 0};

    bool any_lit = false;
    for (int x = bx0; x < bx1; ++x) {
        double cx = (double)x + 0.5;
        double low = -170.0;
        double bot[3], bulge[3];
        for (int j = 0; j < 3; ++j) {
            double und = (samp(cx * 0.55 + (double)j * 91.0, 3.0) * mo + samp(cx * 0.55 + (double)j * 91.0, 60.0) * (1.0 - mo) - 0.5) * 2.0;
            double dx40 = (cx - 40.0) / 95.0;
            double cc = RBASE[j] + (9.0 * std::exp(-(dx40 * dx40)) - 3.0) * (0.4 + (double)j * 0.3) + 7.0 * und + RWOB[j] * 2.0 * (samp(cx * 1.8 + (double)j * 61.0 - drift * (0.5 - (double)j * 0.1), 20.0 + (double)j * 17.0) - 0.5);
            double bump = 0.0;
            for (int bi = roff[j]; bi < roff[j + 1]; ++bi) {
                double dx = (cx - rx_a[bi]) / rrx_a[bi];
                if (dx * dx < 1.0) {
                    double bh = rh_a[bi] * std::sqrt(1.0 - dx * dx);
                    if (bh > bump) bump = bh;
                }
            }
            double y1 = cc + bump;
            bot[j] = y1;
            bulge[j] = bump;
            if (y1 > low) low = y1;
        }
        int sx = (int)std::floor(ptx + cx * pfx);
        int rx = sx - pox;
        if (rx < 0 || rx >= PW) continue;
        int prev = -1;
        double prev_bot = -999.0;
        int bx_m = x & 3;
        for (int y = by0; (double)y < low; ++y) {
            double cy = (double)y + 0.5;
            int j = 0;
            while (j < 3 && !(cy < bot[j])) j++;
            if (j >= 3) { prev = -1; continue; }
            if (j != prev) {
                if (prev >= 0 && prev < j) prev_bot = cy;
                prev = j;
            }
            double d = bot[j] - cy;
            const int *tone = RTONE[j];
            double th = BAYER[((y & 3) << 2) | bx_m];
            int ci;
            if (d < 1.0) ci = bulge[j] > 3.0 ? tone[3] : tone[3] - 1;
            else if (cy - prev_bot < 1.5 && j > 0) ci = std::max(0, tone[0] - 1);
            else if (d < 2.0 + bulge[j] * 0.25 + th * 2.0) ci = tone[2];
            else if (d < 6.0 + bulge[j] * 0.4 + th * 3.0) ci = tone[1];
            else {
                double nn = samp(cx * 0.9 + (double)j * 77.0 - drift * (0.6 - (double)j * 0.12), cy * 1.7 + (double)j * 31.0);
                ci = tone[0] + (RTEX[j] != 0 && nn > 0.6 ? 1 : 0);
            }
            double lk = 0.0;
            if (n_srcs > 0) {
                double acc = 0.0;
                for (int si = 0; si < n_srcs; ++si) {
                    double sdx = cx - srcs[si * 4 + 0];
                    double sdy = (cy - srcs[si * 4 + 1]) * 1.5;
                    double sd = std::sqrt(sdx * sdx + sdy * sdy) / srcs[si * 4 + 2];
                    if (sd < 1.0) {
                        double om = 1.0 - sd;
                        acc += srcs[si * 4 + 3] * om * om;
                    }
                }
                double lv = acc < 1.0 ? acc : 1.0;
                if (lv > 0.02) {
                    ci = std::min(8, ci + (int)std::floor(lv * (d < 1.0 ? 4.4 : (d < 4.0 ? 3.8 : 3.1)) + 0.5));
                    lk = lv;
                }
            }
            int ry = (int)std::floor(pty + cy) - poy;
            if (ry < 0 || ry >= PH) continue;
            int idx = ry * PW + rx;
            uint32_t col = (uint32_t)ramp[ci < 0 ? 0 : ci];
            if (j == 2 && lk == 0.0 && d >= 1.0) {
                int32_t emp = (int32_t)((191u << 24) | (col & 0xFFFFFFu));
                blend_px_inline(Cbuf, idx, col, (double)((col >> 16) & 255u), (double)((col >> 8) & 255u), (double)(col & 255u), 0.75, 0.25, emp);
            } else {
                Cbuf[idx] = (int32_t)col;
            }
            if (lk > 0.03) {
                double k2 = lk * (d < 3.0 ? 0.4 : 0.22) * lk_s;
                if (k2 > 0.004) {
                    add_light_px(Lbuf, idx, v3r, v3g, v3b, k2, false);
                    lx0[ry] = 0;
                    lx1[ry] = PW - 1;
                    any_lit = true;
                }
            }
        }
    }
    ret_int(r_ret, any_lit ? 1 : 0);
}

// =========================================================================
// Kernel 56: weather_storm_wet_floor(C, L, lx0, lx1, fd, md, Cc_i32, V_i32, pw, ph, pox, poy, ptx, pty, pfx, pfade, lk_s, wind, f, BX1) -> 1 if lit
// =========================================================================
static void fn_weather_storm_wet_floor(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 20) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *fd = arg_pf64_const(args[4]);
    const double *md = arg_pf64_const(args[5]);
    const int32_t *Cc = arg_pi32_const(args[6]);
    const int32_t *V = arg_pi32_const(args[7]);
    int PW = (int)arg_int(args[8]), PH = (int)arg_int(args[9]);
    int pox = (int)arg_int(args[10]), poy = (int)arg_int(args[11]);
    double ptx = arg_float(args[12]), pty = arg_float(args[13]), pfx = arg_float(args[14]);
    double pfade = arg_float(args[15]), lk_s = arg_float(args[16]);
    double wind = arg_float(args[17]), f = arg_float(args[18]), BX1 = arg_float(args[19]);

    auto samp = [](const double *arr, double fu, double fv) -> double {
        int fx0 = (int)std::floor(fu), fy0 = (int)std::floor(fv);
        double ffx = fu - (double)fx0, ffy = fv - (double)fy0;
        int ux0 = fx0 & 255, ux1 = (fx0 + 1) & 255;
        int uy0 = (fy0 & 127) << 8, uy1 = ((fy0 + 1) & 127) << 8;
        double a = arr[uy0 + ux0], b = arr[uy0 + ux1], c = arr[uy1 + ux0], e = arr[uy1 + ux1];
        return a + (b - a) * ffx + (c - a + (a - b - c + e) * ffx) * ffy;
    };

    double sxf0 = ptx + (-160.0 + 0.5) * pfx;
    uint32_t mist_c = f > 0.1 ? (uint32_t)color_mix((uint32_t)Cc[4], (uint32_t)V[3], f) : (uint32_t)Cc[4];
    double mr = (double)((mist_c >> 16) & 255u), mg = (double)((mist_c >> 8) & 255u), mb = (double)(mist_c & 255u);
    uint32_t mrgb = mist_c & 0xFFFFFFu;
    for (int yy = -14; yy <= 0; ++yy) {
        int sy = (int)std::floor(pty + (double)yy + 0.5);
        int ry = sy - poy;
        if (ry < 0 || ry >= PH) continue;
        int row = ry * PW;
        double y = (double)yy + 0.5;
        double y_scale = (1.0 + y / 14.0) * pfade;
        double sxf = sxf0;
        for (int xx = -160; xx < 160; ++xx) {
            int sx = (int)std::floor(sxf);
            sxf += pfx;
            int rx = sx - pox;
            if (rx < 0 || rx >= PW) continue;
            double m = samp(md, ((double)xx + 0.5) * 1.1 - wind, y * 4.0 + 9.0) - 0.4;
            if (m <= 0.0) continue;
            double aa = std::min(0.3, m * 0.9) * y_scale;
            if (aa > 0.004) {
                int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | mrgb);
                blend_px_inline(Cbuf, row + rx, mist_c, mr, mg, mb, aa, 1.0 - aa, emp);
            }
        }
    }

    uint32_t v3 = (uint32_t)V[3];
    double v3r = (double)(v3 & 255u), v3g = (double)((v3 >> 8) & 255u), v3b = (double)((v3 >> 16) & 255u);
    bool any_lit = false;
    for (int yy = 0; yy <= 9; ++yy) {
        int sy = (int)std::floor(pty + (double)yy + 0.5);
        int ry = sy - poy;
        if (ry < 0 || ry >= PH) continue;
        int row = ry * PW;
        int by = (sy & 3) << 2;
        double y = (double)yy + 0.5;
        double sxf = sxf0;
        int rmin = PW, rmax = -1;
        for (int xx = -160; xx < 160; ++xx) {
            int sx = (int)std::floor(sxf);
            sxf += pfx;
            int rx = sx - pox;
            if (rx < 0 || rx >= PW) continue;
            double x = (double)xx + 0.5;
            bool wet = samp(fd, x * 1.3 + 31.0, y * 9.0) > 0.6 - y * 0.006;
            bool lip = wet && !(samp(fd, x * 1.3 + 31.0, (y - 1.0) * 9.0) > 0.6 - (y - 1.0) * 0.006);
            int32_t oc = Cc[1];
            double oa = 0.5;
            int ob = 1;
            double ok = 0.0;
            if (y < 1.0) {
                oc = samp(fd, x * 2.0, 50.0) > 0.5 ? Cc[4] : Cc[3];
                oa = 1.0;
                ob = 0;
            } else if (wet) {
                double d = std::fabs(x - BX1) / 150.0;
                if (f > 0.06) {
                    oc = ((d < 0.25 && f > 0.5) || lip) ? V[4] : V[3];
                    oa = std::clamp(f * (1.35 - d) * (lip ? 1.4 : 1.0), 0.0, 1.0);
                    ob = 0;
                } else {
                    oc = lip ? Cc[5] : Cc[3];
                    oa = lip ? 1.0 : 0.7;
                }
                ok = f * 0.25 * std::max(0.0, 1.0 - d);
            }
            int j = row + rx;
            if (oc != 0) {
                double aa = oa * pfade;
                if (ob != 0) {
                    if (aa > 0.004) {
                        uint32_t cu = (uint32_t)oc;
                        int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (cu & 0xFFFFFFu));
                        blend_px_inline(Cbuf, j, cu, (double)((cu >> 16) & 255u), (double)((cu >> 8) & 255u), (double)(cu & 255u), aa, 1.0 - aa, emp);
                    }
                } else if (!(aa < 1.0) || aa > BAYER[by | (sx & 3)]) {
                    Cbuf[j] = oc;
                }
            }
            if (ok > 0.0) {
                double k2 = ok * lk_s;
                if (k2 > 0.004) {
                    add_light_px(Lbuf, j, v3r, v3g, v3b, k2, false);
                    if (rx < rmin) rmin = rx;
                    if (rx > rmax) rmax = rx;
                }
            }
        }
        if (rmin <= rmax) {
            if (rmin < lx0[ry]) lx0[ry] = rmin;
            if (rmax > lx1[ry]) lx1[ry] = rmax;
            any_lit = true;
        }
    }
    ret_int(r_ret, any_lit ? 1 : 0);
}

// =========================================================================
// Kernel 57: holy_resurrection_shaft(C, L, lx0, lx1, prof_f64, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, TOP, front, shaft_w, k, pal6, pal4) -> packed ly0|(ly1<<16) or -1
// =========================================================================
static void fn_holy_resurrection_shaft(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 20) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const float *prof = G.pf32_cidx(G.ptr_pf32((GDExtensionVariantPtr)args[4]), 0);
    int pw = (int)arg_int(args[5]), ph = (int)arg_int(args[6]);
    int pox = (int)arg_int(args[7]), poy = (int)arg_int(args[8]);
    double ptx = arg_float(args[9]), pty = arg_float(args[10]), pfx = arg_float(args[11]);
    double fd = arg_float(args[12]), lk = arg_float(args[13]);
    double TOP = arg_float(args[14]), front = arg_float(args[15]);
    double shaft_w = arg_float(args[16]), k = arg_float(args[17]);
    uint32_t pal6 = (uint32_t)arg_int(args[18]), pal4 = (uint32_t)arg_int(args[19]);

    double w0 = 25.0 * shaft_w * 1.3;
    double bx0 = -w0 - 1.0, bx1 = w0 + 1.0;
    double by0 = TOP, by1 = std::min(front, 0.5);
    double ax = ptx + bx0 * pfx, bx = ptx + bx1 * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + by0), poy);
    int sy1 = std::min((int)std::ceil(pty + by1), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) { ret_int(r_ret, -1); return; }

    double p6r = (double)((pal6 >> 16) & 255u), p6g = (double)((pal6 >> 8) & 255u), p6b = (double)(pal6 & 255u);
    uint32_t p6rgb = pal6 & 0xFFFFFFu;
    double p4r = (double)(pal4 & 255u), p4g = (double)((pal4 >> 8) & 255u), p4b = (double)((pal4 >> 16) & 255u);
    double inv_neg_top = 1.0 / (-TOP);
    int ly_min = ph, ly_max = -1;
    for (int sy = sy0; sy <= sy1; ++sy) {
        double y = (double)sy + 0.5 - pty;
        double hw = (8.0 + 17.0 * (y - TOP) * inv_neg_top) * shaft_w;
        double s1 = std::clamp((y - TOP) * inv_neg_top, 0.0, 1.0);
        double sm1 = s1 * s1 * (3.0 - 2.0 * s1);
        double s2 = std::clamp((y - front) / (-10.0), 0.0, 1.0);
        double sm2 = s2 * s2 * (3.0 - 2.0 * s2);
        double yk = k * (0.75 + 0.25 * sm1) * sm2;
        if (yk <= 0.0) continue;
        int ry = sy - poy;
        int row = ry * pw - pox;
        double inv_hw = 1.0 / hw;
        int rmin = pw, rmax = -1;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double x = ((double)sx + 0.5 - ptx) * pfx;
            double q = x * inv_hw;
            if (q < -1.5 || q > 1.5) continue;
            int idx_p = (int)jround(q * 40.0) + 60;
            double I = (double)prof[idx_p] * yk;
            if (I <= 0.01) continue;
            int j = row + sx;
            double aa = I * 0.24 * fd;
            if (aa > 0.004) {
                int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | p6rgb);
                blend_px_inline(Cbuf, j, pal6, p6r, p6g, p6b, aa, 1.0 - aa, emp);
            }
            double k2 = I * 0.3 * lk;
            if (k2 > 0.004) {
                add_light_px(Lbuf, j, p4r, p4g, p4b, k2, false);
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
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel 58: scifi_force_field_dome(C, L, lx0, lx1, xs, ys, Xs, Ys, Zs, lons, lats, e4s, rims, ffs, sils, flags, gt, pal_i32, pi32, pf64) -> packed ly0|(ly1<<16) or -1
// pi32: [n, pw, ph, pox, poy, active_n, near_flag]
// pf64: [ptx, pty, pfx, fd, lk, t, D, ph_tau, scan_lat, scan_k, s0_nx, s0_ny, s0_nz, s0_f, s0_k, s0_age, s0_hr, s0_hpow, s1_nx, s1_ny, s1_nz, s1_f, s1_k, s1_age, s1_hr, s1_hpow]
// =========================================================================
static void fn_scifi_force_field_dome(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 20) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *cbuf = arg_pi32(args[0]);
    int32_t *lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *xs = arg_pi32_const(args[4]);
    const int32_t *ys = arg_pi32_const(args[5]);
    const double *Xs = arg_pf64_const(args[6]);
    const double *Ys = arg_pf64_const(args[7]);
    const double *Zs = arg_pf64_const(args[8]);
    const double *lons = arg_pf64_const(args[9]);
    const double *lats = arg_pf64_const(args[10]);
    const double *e4s = arg_pf64_const(args[11]);
    const double *rims = arg_pf64_const(args[12]);
    const double *ffs = arg_pf64_const(args[13]);
    const double *sils = arg_pf64_const(args[14]);
    const uint8_t *flags = G.pba_cidx(G.ptr_pba((GDExtensionVariantPtr)args[15]), 0);
    const double *gt = arg_pf64_const(args[16]);
    const int32_t *PAL = arg_pi32_const(args[17]);
    const int32_t *pi = arg_pi32_const(args[18]);
    const double *pf = arg_pf64_const(args[19]);

    int n = pi[0], pw = pi[1], ph_h = pi[2], pox = pi[3], poy = pi[4], active_n = pi[5];
    bool near = pi[6] != 0;
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double t = pf[5], D = pf[6], ph_tau = pf[7], scan_lat = pf[8], scan_k = pf[9];
    bool has_scan = scan_k > 0.0;
    double s0_nx = pf[10], s0_ny = pf[11], s0_nz = pf[12], s0_f = pf[13], s0_k = pf[14], s0_age = pf[15], s0_hr = pf[16], s0_hpow = pf[17];
    double s1_nx = pf[18], s1_ny = pf[19], s1_nz = pf[20], s1_f = pf[21], s1_k = pf[22], s1_age = pf[23], s1_hr = pf[24], s1_hpow = pf[25];

    int32_t p2 = PAL[2], p3 = PAL[3], p4 = PAL[4], p5 = PAL[5], p6 = PAL[6];
    constexpr int32_t white = (int32_t)0xFFFFFFFFu;
    uint32_t p4u = (uint32_t)p4;
    double p4r = (double)(p4u & 255u), p4g = (double)((p4u >> 8) & 255u), p4b = (double)((p4u >> 16) & 255u);
    bool opaque = !(fd < 1.0);
    int ly_min = ph_h, ly_max = -1;

    for (int i = 0; i < n; ++i) {
        double ff = ffs[i];
        double rp = 0.0, hot = 0.0;
        if (active_n > 0) {
            double vx = Xs[i], vy = Ys[i], vz = Zs[i];
            double dot0 = std::clamp(vx * s0_nx + vy * s0_ny + vz * s0_nz, -1.0, 1.0);
            double d0 = std::acos(dot0);
            double u0 = (d0 - s0_f) / 0.15;
            rp = std::exp(-(u0 * u0)) * s0_k;
            if (d0 < s0_f) {
                double rp2 = 0.22 * s0_k * s0_k * (1.0 - d0 / s0_f);
                if (rp2 > rp) rp = rp2;
            }
            if (s0_age < 0.55 && d0 < s0_hr) {
                hot = (s0_age < 0.07 && d0 < s0_hr * 0.75) ? 2.0 : s0_hpow * (1.1 - (0.6 * d0) / s0_hr);
            }
            if (active_n > 1) {
                double dot1 = std::clamp(vx * s1_nx + vy * s1_ny + vz * s1_nz, -1.0, 1.0);
                double d1 = std::acos(dot1);
                double u1 = (d1 - s1_f) / 0.15;
                double rp3 = std::exp(-(u1 * u1)) * s1_k;
                if (rp3 > rp) rp = rp3;
                if (d1 < s1_f) {
                    double rp4 = 0.22 * s1_k * s1_k * (1.0 - d1 / s1_f);
                    if (rp4 > rp) rp = rp4;
                }
                if (s1_age < 0.55 && d1 < s1_hr) {
                    double h1 = (s1_age < 0.07 && d1 < s1_hr * 0.75) ? 2.0 : s1_hpow * (1.1 - (0.6 * d1) / s1_hr);
                    if (h1 > hot) hot = h1;
                }
            }
        }
        double gl = 0.0;
        double gtv = gt[i];
        if (gtv >= 0.0) {
            double ga = std::fmod(std::fmod(t - gtv, D) + D, D);
            if (ga < 0.45) gl = 1.0 - ga / 0.45;
        }
        double sc = 0.0;
        if (has_scan) {
            double su = (lats[i] - scan_lat) / 0.09;
            sc = scan_k * std::exp(-(su * su));
        }
        int sx = (int)std::floor(ptx + ((double)xs[i] + 0.5) * pfx);
        int sy = (int)std::floor(pty + (double)ys[i] + 0.5);
        int rx = sx - pox, ry = sy - poy;
        if (rx < 0 || ry < 0 || rx >= pw || ry >= ph_h) continue;
        int idx = ry * pw + rx;
        uint8_t fl = flags[i];
        bool is_seam = (fl & 1u) != 0u;
        if (!near) {
            uint32_t bc = (uint32_t)(is_seam ? (rp > 0.3 ? p5 : p3) : p2);
            double ba = (is_seam ? std::clamp(0.18 + 0.25 * ff + 0.6 * rp + 0.3 * sc, 0.0, 1.0) : (0.04 + 0.06 * ff + 0.15 * rp)) * fd;
            if (ba > 0.004) {
                int32_t emp = (int32_t)((((uint32_t)(int)(ba * 255.0) & 255u) << 24) | (bc & 0xFFFFFFu));
                blend_px_inline(cbuf, idx, bc, (double)((bc >> 16) & 255u), (double)((bc >> 8) & 255u), (double)(bc & 255u), ba, 1.0 - ba, emp);
            }
            continue;
        }
        double lk_v = 0.0;
        if (sils[i] < 1.15) {
            double lit = -Xs[i] * 0.55 + Ys[i] * 0.85;
            if (opaque || fd > BAYER[((sy & 3) << 2) | (sx & 3)]) {
                cbuf[idx] = (rp > 0.4 || lit > 0.8) ? white : (lit > 0.3 ? p6 : p5);
            }
            lk_v = 0.3 * lk;
        } else if (hot >= 2.0) {
            if (opaque || fd > BAYER[((sy & 3) << 2) | (sx & 3)]) {
                cbuf[idx] = is_seam ? p6 : white;
            }
        } else if (is_seam) {
            double I = 0.12 + 0.5 * ff + 0.08 * std::sin(lons[i] * 2.3 + lats[i] * 3.0 - ph_tau) + ((fl & 4u) != 0u ? 0.18 : 0.0) + 0.9 * gl + 0.7 * sc + 1.3 * rp + hot;
            int32_t c = (gl > 0.6 || rp > 0.55 || hot > 0.5) ? white : (I > 0.8 ? p6 : (I > 0.55 ? p5 : p4));
            if (I > 0.36) {
                if (opaque || fd > BAYER[((sy & 3) << 2) | (sx & 3)]) cbuf[idx] = c;
            } else {
                double ba2 = (0.3 + I) * fd;
                if (ba2 > 0.004) {
                    uint32_t cu = (uint32_t)c;
                    int32_t emp = (int32_t)((((uint32_t)(int)(ba2 * 255.0) & 255u) << 24) | (cu & 0xFFFFFFu));
                    blend_px_inline(cbuf, idx, cu, (double)((cu >> 16) & 255u), (double)((cu >> 8) & 255u), (double)(cu & 255u), ba2, 1.0 - ba2, emp);
                }
            }
            lk_v = (0.04 + 0.08 * I) * lk;
        } else {
            bool is_bevel = (fl & 2u) != 0u;
            double a = 0.05 + 0.34 * ff * rims[i] + 0.1 * e4s[i] + (is_bevel ? (0.12 + 0.2 * ff) : 0.0) + 0.35 * gl + 0.1 * sc + 0.3 * rp + 0.6 * hot;
            int32_t c = hot > 0.6 ? white : ((hot > 0.3 || gl > 0.5) ? p6 : ((rp > 0.4 || is_bevel) ? p5 : (ff > 0.5 ? p4 : p3)));
            double ba3 = std::clamp(a, 0.0, 1.0) * fd;
            if (ba3 > 0.004) {
                uint32_t cu = (uint32_t)c;
                int32_t emp = (int32_t)((((uint32_t)(int)(ba3 * 255.0) & 255u) << 24) | (cu & 0xFFFFFFu));
                blend_px_inline(cbuf, idx, cu, (double)((cu >> 16) & 255u), (double)((cu >> 8) & 255u), (double)(cu & 255u), ba3, 1.0 - ba3, emp);
            }
            if (rp > 0.1 || hot > 0.0 || gl > 0.0) lk_v = 0.06 * (rp + hot + gl) * lk;
        }
        if (lk_v > 0.004) {
            add_light_px(lbuf, idx, p4r, p4g, p4b, lk_v, false);
            if (rx < lx0[ry]) lx0[ry] = rx;
            if (rx > lx1[ry]) lx1[ry] = rx;
            if (ry < ly_min) ly_min = ry;
            if (ry > ly_max) ly_max = ry;
        }
    }
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel 59: shadow_black_hole(C, L, lx0, lx1, pal_i32, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, t, pulse, ice_col) -> packed ly0|(ly1<<16) or -1
// =========================================================================
static void fn_shadow_black_hole(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 17) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *pal = arg_pi32_const(args[4]);
    int pw = (int)arg_int(args[5]), ph = (int)arg_int(args[6]);
    int pox = (int)arg_int(args[7]), poy = (int)arg_int(args[8]);
    double ptx = arg_float(args[9]), pty = arg_float(args[10]), pfx = arg_float(args[11]);
    double fd = arg_float(args[12]), lk = arg_float(args[13]);
    double t = arg_float(args[14]), pulse = arg_float(args[15]);
    uint32_t ice = (uint32_t)arg_int(args[16]);

    constexpr double Y = -70.0, RS = 13.5, LENS = 17.5, SI = 0.25, SI_ARCH = 0.46, TILT = -0.14, D = 4.0, W = 62.0, H = 42.0;
    constexpr double TAU = 6.28318530717958647692;
    constexpr int32_t WHITE = (int32_t)0xFFFFFFFFu;
    int32_t RAMP[8] = {pal[1], pal[2], pal[3], pal[4], pal[5], pal[6], pal[7], WHITE};
    double ct = std::cos(TILT), st = std::sin(TILT);
    double ax = ptx - W * pfx, bx = ptx + W * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + Y - H), poy);
    int sy1 = std::min((int)std::ceil(pty + Y + H), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) { ret_int(r_ret, -1); return; }

    struct Band { double r0, r1, n, hot, k; };
    static constexpr Band BANDS[4] = {
        {18.0, 24.0, 5.0, 1.35, 0.3},
        {26.0, 34.0, 3.0, 0.92, 1.9},
        {35.5, 46.0, 2.0, 0.64, 3.7},
        {47.5, 60.0, 1.0, 0.42, 5.2},
    };
    auto eval_disk = [&](double X, double Z, double &out_I, double &out_dop) -> bool {
        double rho = std::sqrt(X * X + Z * Z);
        for (int bi = 0; bi < 4; ++bi) {
            const Band &b = BANDS[bi];
            if (rho < b.r0 || rho > b.r1) continue;
            double w = (rho - b.r0) / (b.r1 - b.r0);
            double ph_a = std::atan2(Z, X) - (TAU * b.n * t) / D;
            double streak = 0.62 + 0.22 * std::cos(7.0 * ph_a + rho * 0.8 + b.k) + 0.16 * std::cos(13.0 * ph_a - rho * 1.6 + b.k * 2.0);
            double lane = 0.72 + 0.28 * std::cos(rho * 2.3 + b.k);
            double e1 = std::clamp(w / 0.18, 0.0, 1.0);
            double e2 = std::clamp((w - 0.78) / 0.22, 0.0, 1.0);
            double edge = (e1 * e1 * (3.0 - 2.0 * e1)) * (1.0 - e2 * e2 * (3.0 - 2.0 * e2));
            out_I = b.hot * streak * lane * (0.35 + 0.65 * edge);
            out_dop = -X / rho;
            return true;
        }
        return false;
    };

    bool opaque = !(fd < 1.0);
    double ring_ph = (TAU * 2.0 * t) / D;
    double pulse_scale = 1.3 * (1.0 + 0.25 * pulse);
    int ly_min = ph, ly_max = -1;
    for (int sy = sy0; sy <= sy1; ++sy) {
        double y = (double)sy + 0.5 - pty;
        double dy = y - Y;
        int ry = sy - poy;
        int row = ry * pw - pox;
        int by = (sy & 3) << 2;
        int yb_i = ((int)std::floor(y) & 3) << 2;
        int rmin = pw, rmax = -1;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double x = ((double)sx + 0.5 - ptx) * pfx;
            double u = x * ct + dy * st;
            double v = -x * st + dy * ct;
            double r = std::sqrt(u * u + v * v);
            double sI = 0.0, sdop = 0.0;
            bool has_s = false;
            if (v > 0.0) has_s = eval_disk(u, -v / SI, sI, sdop);
            if (!has_s && r > RS) {
                double k = 1.0 - (LENS * LENS) / (r * r);
                double bu = u * k, bv = v * k;
                double si = k > 0.0 ? SI_ARCH : SI;
                if (-bv / si > 0.0) has_s = eval_disk(bu, -bv / si, sI, sdop);
            }
            int32_t col = 0;
            double ok = 0.0;
            if (!has_s || sI < 0.06) {
                if (r < RS - 0.4) {
                    col = pal[0];
                } else if (r < RS + 0.7) {
                    double a = std::atan2(v, u);
                    double f = 0.5 + 0.5 * std::cos(3.0 * a + ring_ph) + pulse * 0.4;
                    ok = 0.3;
                    col = f > 0.55 ? WHITE : pal[7];
                } else {
                    continue;
                }
            } else {
                double I = sI * pulse_scale * (1.0 + 0.55 * sdop);
                double f2 = std::clamp(I, 0.0, 1.0) * 7.0;
                int i = (int)std::floor(f2);
                double thr = BAYER[yb_i | ((int)std::floor(x) & 3)];
                if (f2 - (double)i > thr) i = std::min(7, i + 1);
                if (i == 0 && I < 0.12) continue;
                col = RAMP[i];
                if (sdop > 0.35 && i >= 5) col = color_mix((uint32_t)col, ice, std::min(1.0, (sdop - 0.35) * 2.0));
                if (sdop < -0.4 && i >= 2 && i < 6) col = color_mix((uint32_t)col, (uint32_t)pal[3], 0.35);
                if (i >= 4 && (((int)std::floor(x) + (int)std::floor(y)) & 1) == 0) ok = 0.3 * std::min(1.0, I - 0.35);
            }
            int idx = row + sx;
            if (col != 0 && (opaque || fd > BAYER[by | (sx & 3)])) Cbuf[idx] = col;
            if (ok > 0.0) {
                double kk = ok * lk;
                if (kk > 0.004) {
                    uint32_t lc = (uint32_t)col;
                    add_light_px(Lbuf, idx, (double)(lc & 255u), (double)((lc >> 8) & 255u), (double)((lc >> 16) & 255u), kk, false);
                    int rx = sx - pox;
                    if (rx < rmin) rmin = rx;
                    if (rx > rmax) rmax = rx;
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
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel 60: shadow_floor_pool(C, pal_i32, rip_x, rip_t0, rip_w, rip_life, n_rip, pw, ph, pox, poy, ptx, pty, pfx, fd, rx, t)
// =========================================================================
static void fn_shadow_floor_pool(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 17) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *pal = arg_pi32_const(args[1]);
    const double *rip_x = arg_pf64_const(args[2]);
    const double *rip_t0 = arg_pf64_const(args[3]);
    const double *rip_w = arg_pf64_const(args[4]);
    const double *rip_life = arg_pf64_const(args[5]);
    int n_rip = (int)arg_int(args[6]);
    int pw = (int)arg_int(args[7]), ph = (int)arg_int(args[8]);
    int pox = (int)arg_int(args[9]), poy = (int)arg_int(args[10]);
    double ptx = arg_float(args[11]), pty = arg_float(args[12]), pfx = arg_float(args[13]), fd = arg_float(args[14]);
    double rx = arg_float(args[15]), t = arg_float(args[16]);
    if (rx < 1.0 || pw <= 0 || ph <= 0) return;
    double ry = rx * 0.17 + 0.6;
    double bx0 = -rx - 3.0, bx1 = rx + 3.0, by0 = -ry - 2.0, by1 = ry + 2.0;
    double ax = ptx + bx0 * pfx, bx = ptx + bx1 * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + by0), poy);
    int sy1 = std::min((int)std::ceil(pty + by1), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) return;
    double inv_rx = 1.0 / rx, inv_ry = 1.0 / ry;
    bool opaque = !(fd < 1.0);
    for (int sy = sy0; sy <= sy1; ++sy) {
        double y = (double)sy + 0.5 - pty;
        double dy = (y - 0.5) * inv_ry;
        double dy2 = dy * dy;
        if (dy2 > 1.3924) continue;
        int row = (sy - poy) * pw - pox;
        int by = (sy & 3) << 2;
        double ey = (y - 0.5) / 0.17;
        double ey2 = ey * ey;
        double ey17_2 = (ey / 0.17) * (ey / 0.17);
        for (int sx = sx0; sx <= sx1; ++sx) {
            double x = ((double)sx + 0.5 - ptx) * pfx;
            double dx = x * inv_rx;
            double d2 = dx * dx + dy2;
            if (d2 > 1.3924) continue;
            double d = std::sqrt(d2);
            if (d > 1.18) continue;
            int32_t col = 0;
            if (d > 1.0) {
                if (dy < 0.0 && d < 1.09) col = std::fabs(dx) < 0.55 ? pal[6] : (std::fabs(dx) < 0.85 ? pal[5] : pal[4]);
                else if (dy >= 0.0 && d < 1.09) col = pal[2];
                else if (y > -0.5 && noise1(x * 0.7, 9) > 0.15) col = pal[1];
                else continue;
            } else {
                bool hit_rip = false;
                for (int ri = 0; ri < n_rip; ++ri) {
                    double age = t - rip_t0[ri];
                    if (age >= rip_life[ri]) continue;
                    double rr = age * 46.0 * rip_w[ri] + 1.0;
                    double ex = x - rip_x[ri];
                    double e = std::sqrt(ex * ex + ey2);
                    if (e == 0.0) e = 1.0;
                    double gv = std::sqrt(ex * ex + ey17_2) / e;
                    if (std::fabs(e - rr) < 0.55 * gv) {
                        col = age < rip_life[ri] * 0.5 ? pal[4] : pal[3];
                        hit_rip = true;
                        break;
                    }
                }
                if (!hit_rip) {
                    if (dy < -0.55 && dy > -0.85 && noise1(x * 0.25 + t * 1.3, 4) > 0.2) {
                        col = noise1(x * 0.6 - t * 2.0, 6) > 0.55 ? pal[5] : pal[2];
                    } else if (dy < -0.35 && d > 0.72) {
                        col = d > 0.9 ? pal[3] : pal[2];
                    } else {
                        col = d > 0.86 ? pal[1] : pal[0];
                    }
                }
            }
            if (col != 0 && (opaque || fd > BAYER[by | (sx & 3)])) Cbuf[row + sx] = col;
        }
    }
}

// =========================================================================
// Kernel 61: pickups_power_star_rays(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, y, sw, spin, rays_n, pal5, pal6) -> packed ly0|(ly1<<16) or -1
// =========================================================================
static void fn_pickups_power_star_rays(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 17) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Lbuf = arg_pi32(args[0]);
    int32_t *lx0 = arg_pi32(args[1]);
    int32_t *lx1 = arg_pi32(args[2]);
    int pw = (int)arg_int(args[3]), ph = (int)arg_int(args[4]);
    int pox = (int)arg_int(args[5]), poy = (int)arg_int(args[6]);
    double ptx = arg_float(args[7]), pty = arg_float(args[8]), pfx = arg_float(args[9]);
    double lk = arg_float(args[10]), y_pos = arg_float(args[11]), sw = arg_float(args[12]), spin = arg_float(args[13]);
    int rays_n = (int)arg_int(args[14]);
    uint32_t pal5 = (uint32_t)arg_int(args[15]), pal6 = (uint32_t)arg_int(args[16]);
    constexpr double TAU = 6.28318530717958647692;
    double p5r = (double)(pal5 & 255u), p5g = (double)((pal5 >> 8) & 255u), p5b = (double)((pal5 >> 16) & 255u);
    double p6r = (double)(pal6 & 255u), p6g = (double)((pal6 >> 8) & 255u), p6b = (double)((pal6 >> 16) & 255u);
    double k_base = (0.32 + 0.22 * sw) * lk;
    int ly_min = ph, ly_max = -1;
    for (int i = 0; i < rays_n; ++i) {
        double a = spin + ((double)i * TAU) / (double)rays_n;
        double ln = ((i & 1) ? 22.0 : 34.0) * (1.0 + 0.18 * sw);
        double ca = std::cos(a), sa = std::sin(a);
        double wv = (i & 1) ? 0.06 : 0.09;
        double ext = ln + 2.0;
        double ax = ptx - ext * pfx, bx = ptx + ext * pfx;
        int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
        int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
        int sy0 = std::max((int)std::floor(pty + y_pos - ext), poy);
        int sy1 = std::min((int)std::ceil(pty + y_pos + ext), poy + ph - 1);
        double inv_ln = 1.0 / ln;
        for (int sy = sy0; sy <= sy1; ++sy) {
            double ry_f = (double)sy + 0.5 - pty - y_pos;
            int ry = sy - poy;
            int row = ry * pw - pox;
            int rmin = pw, rmax = -1;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double rx_f = ((double)sx + 0.5 - ptx) * pfx;
                double d = rx_f * ca + ry_f * sa;
                if (d < 8.0 || d > ln) continue;
                double q = std::fabs(rx_f * sa - ry_f * ca);
                double hw = 0.5 + d * wv;
                if (q > hw + 1.5) continue;
                double kk = k_base * (q < hw ? 1.0 : 1.0 - (q - hw) / 1.5) * std::pow(1.0 - d * inv_ln, 1.2) * std::min(1.0, (d - 8.0) * 0.25);
                if (!(kk > 0.004)) continue;
                if (q < hw * 0.5) add_light_px(Lbuf, row + sx, p6r, p6g, p6b, kk, false);
                else add_light_px(Lbuf, row + sx, p5r, p5g, p5b, kk, false);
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
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel 62: ice_frost_breath_gust(C, L, lx0, lx1, g0, g1, col_i32, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, ph_t, sp, row0, row1) -> packed ly0|(ly1<<16) or -1
// =========================================================================
static void fn_ice_frost_breath_gust(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 20) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *g0 = arg_pf64_const(args[4]);
    const double *g1 = arg_pf64_const(args[5]);
    const int32_t *col = arg_pi32_const(args[6]);
    int pw = (int)arg_int(args[7]), ph = (int)arg_int(args[8]);
    int pox = (int)arg_int(args[9]), poy = (int)arg_int(args[10]);
    double ptx = arg_float(args[11]), pty = arg_float(args[12]), pfx = arg_float(args[13]);
    double fd = arg_float(args[14]), lk = arg_float(args[15]);
    double ph_t = arg_float(args[16]), sp = arg_float(args[17]);
    int row0 = (int)arg_int(args[18]), row1 = (int)arg_int(args[19]);

    double ax = ptx + 2.0 * pfx, bx = ptx + 170.0 * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty - 46.0), poy);
    int sy1 = std::min((int)std::ceil(pty + 46.0), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) { ret_int(r_ret, -1); return; }

    uint32_t c5 = (uint32_t)col[5], c6 = (uint32_t)col[6];
    double c5r = (double)(c5 & 255u), c5g = (double)((c5 >> 8) & 255u), c5b = (double)((c5 >> 16) & 255u);
    double c6r = (double)(c6 & 255u), c6g = (double)((c6 >> 8) & 255u), c6b = (double)((c6 >> 16) & 255u);
    int ly_min = ph, ly_max = -1;
    for (int sy = sy0; sy <= sy1; ++sy) {
        double y = (double)sy + 0.5 - pty;
        int ry = sy - poy;
        int row = ry * pw - pox;
        int rmin = pw, rmax = -1;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double x = ((double)sx + 0.5 - ptx) * pfx;
            double u = x / 170.0;
            if (u >= 1.0) continue;
            double hw = 2.5 + x * sp;
            double yc = 7.0 * u * u;
            double v = (y - yc) / hw;
            double v2 = v * v;
            if (v2 >= 1.0) continue;
            double xa = x * 0.055 - ph_t * 10.0;
            double ya = (y - yc) * 0.15 + 7.0;
            int xi0 = (int)std::floor(xa), yi0 = (int)std::floor(ya);
            double fx0 = xa - (double)xi0, fy0 = ya - (double)yi0;
            double ux0 = fx0 * fx0 * (3.0 - 2.0 * fx0), uy0 = fy0 * fy0 * (3.0 - 2.0 * fy0);
            int o0 = (yi0 - row0) * 10;
            int m00 = ((xi0 % 10) + 10) % 10;
            int m01 = (m00 + 1) % 10;
            double a0 = g0[o0 + m00], b0 = g0[o0 + m01], c0 = g0[o0 + 10 + m00], d0 = g0[o0 + 10 + m01];
            double p0 = a0 + (b0 - a0) * ux0, q0 = c0 + (d0 - c0) * ux0;
            double t0 = (p0 + (q0 - p0) * uy0) * 2.0 - 1.0;

            double xb = xa * 2.0, yb = ya * 2.0;
            int xi1 = (int)std::floor(xb), yi1 = (int)std::floor(yb);
            double fx1 = xb - (double)xi1, fy1 = yb - (double)yi1;
            double ux1 = fx1 * fx1 * (3.0 - 2.0 * fx1), uy1 = fy1 * fy1 * (3.0 - 2.0 * fy1);
            int o1 = (yi1 - row1) * 20;
            int m10 = ((xi1 % 20) + 20) % 20;
            int m11 = (m10 + 1) % 20;
            double a1 = g1[o1 + m10], b1 = g1[o1 + m11], c1 = g1[o1 + 20 + m10], d1 = g1[o1 + 20 + m11];
            double p1 = a1 + (b1 - a1) * ux1, q1 = c1 + (d1 - c1) * ux1;
            double t1 = (p1 + (q1 - p1) * uy1) * 2.0 - 1.0;

            double n = (t0 * 0.5 + t1 * 0.25) / 0.75;
            double omu = 1.0 - u;
            double edge = (1.0 - v2) * (u < 0.08 ? u / 0.08 : 1.0) * std::pow(omu, 0.8);
            double d = std::clamp(0.5 + n * 1.3 + (1.0 - std::fabs(v)) * 0.35 * std::pow(omu, 1.5), 0.0, 1.0) * edge;
            if (d < 0.08) continue;
            uint32_t cc = (uint32_t)(d > 0.72 ? col[7] : (d > 0.52 ? col[6] : (d > 0.32 ? col[5] : col[4])));
            double aa = std::min(0.78, d * 0.95) * std::clamp((d - 0.08) / 0.3, 0.0, 1.0) * fd;
            int j = row + sx;
            if (aa > 0.004) {
                int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (cc & 0xFFFFFFu));
                blend_px_inline(Cbuf, j, cc, (double)((cc >> 16) & 255u), (double)((cc >> 8) & 255u), (double)(cc & 255u), aa, 1.0 - aa, emp);
            }
            if (d > 0.3) {
                double k2 = 0.2 * d * lk;
                if (k2 > 0.004) {
                    if (d > 0.6) add_light_px(Lbuf, j, c6r, c6g, c6b, k2, false);
                    else add_light_px(Lbuf, j, c5r, c5g, c5b, k2, false);
                    int rx = sx - pox;
                    if (rx < rmin) rmin = rx;
                    if (rx > rmax) rmax = rx;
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
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel 63: melee_claw_smear(C, pal_i32, n_pal, pw, ph, pox, poy, ptx, pty, pfx, pcs, psn, fd, pf64)
// pf64: [cx, cy, R, sy, rot, a0, dir, k, lo, hi, w0, S, head, c_close, heat]
// =========================================================================
static void fn_melee_claw_smear(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 14) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *PAL = arg_pi32_const(args[1]);
    int n_pal = (int)arg_int(args[2]);
    int pw = (int)arg_int(args[3]), ph = (int)arg_int(args[4]);
    int pox = (int)arg_int(args[5]), poy = (int)arg_int(args[6]);
    double ptx = arg_float(args[7]), pty = arg_float(args[8]), pfx = arg_float(args[9]);
    double pcs = arg_float(args[10]), psn = arg_float(args[11]), fd = arg_float(args[12]);
    const double *pf = arg_pf64_const(args[13]);
    double scx = pf[0], scy = pf[1], sR = pf[2], ssy = pf[3], srot = pf[4];
    double sa0 = pf[5], sdir = pf[6], sk = pf[7];
    double lo = pf[8], hi = pf[9], w0 = pf[10], S = pf[11], head = pf[12], c_close = pf[13], heat = pf[14];
    if (hi - lo < 0.005 || n_pal <= 1 || pw <= 0 || ph <= 0) return;

    constexpr double PI_D = 3.14159265358979323846;
    constexpr double TAU = 6.28318530717958647692;
    double c = std::cos(srot), n = std::sin(srot);
    double A = sR + 3.0;
    double Bn = A * ssy + sk * (w0 + 2.0);
    double hx = std::sqrt(A * c * (A * c) + Bn * n * (Bn * n)) + 1.0;
    double hy = std::sqrt(A * n * (A * n) + Bn * c * (Bn * c)) + 1.0;
    double r_in = sR - w0 - 1.0, r_max = sR + 2.0;
    double bx0 = scx - hx, bx1 = scx + hx, by0 = scy - hy, by1 = scy + hy;

    bool unrot = (psn == 0.0 && pcs == 1.0);
    int sx0, sx1, sy0, sy1;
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
    if (sx0 > sx1 || sy0 > sy1) return;

    double inv_sy = 1.0 / ssy, inv_S = 1.0 / S;
    double qa = ssy * ssy - sk * sk;
    double inv_2qa = sk != 0.0 ? (1.0 / (2.0 * qa)) : 0.0;
    double w_mul = w0 * (1.0 - 0.55 * c_close);
    double r_mid = sR - w0 * 0.5;
    double heat_term = (1.0 - heat) * 5.2;
    bool head_lt = head < S;
    bool opaque = !(fd < 1.0);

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
            double uu = std::fmod(sdir * (a - sa0), TAU);
            if (uu < 0.0) uu += TAU;
            while (uu < lo) uu += TAU;
            if (uu > hi) continue;
            double v = uu * inv_S;
            double w = w_mul * std::pow(std::sin(PI_D * v), 1.15);
            if (w < 0.5) continue;
            double off = std::fabs(r - r_mid) / (w * 0.5 + 0.01);
            if (off > 1.0) continue;
            int ci = (int)jround(heat_term + off * 1.6 + (head_lt ? ((S - uu) * inv_S) : 0.0) * 0.5);
            if (ci < 0) ci = 0;
            else if (ci > n_pal - 2) ci = n_pal - 2;
            int32_t col = PAL[n_pal - 1 - ci];
            if (col != 0 && (opaque || fd > BAYER[by | (sx & 3)])) Cbuf[row + sx] = col;
        }
    }
}

// =========================================================================
// Kernel 64: melee_scythe_smear(C, ramp_i32, pw, ph, pox, poy, ptx, pty, pfx, pcs, psn, fd, pf64, half, dim_tip)
// pf64: [cx, cy, R, sy, rot, a0, dir, k, U, W, span, k_tear]
// =========================================================================
static void fn_melee_scythe_smear(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 15) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *ramp = arg_pi32_const(args[1]);
    int pw = (int)arg_int(args[2]), ph = (int)arg_int(args[3]);
    int pox = (int)arg_int(args[4]), poy = (int)arg_int(args[5]);
    double ptx = arg_float(args[6]), pty = arg_float(args[7]), pfx = arg_float(args[8]);
    double pcs = arg_float(args[9]), psn = arg_float(args[10]), fd = arg_float(args[11]);
    const double *pf = arg_pf64_const(args[12]);
    int half = (int)arg_int(args[13]);
    bool dim_tip = arg_bool(args[14]);
    double scx = pf[0], scy = pf[1], sR = pf[2], ssy = pf[3], srot = pf[4];
    double sa0 = pf[5], sdir = pf[6], sk = pf[7];
    double U = pf[8], W = pf[9], span = pf[10], k_tear = pf[11];
    if (U < 0.005 || pw <= 0 || ph <= 0) return;

    constexpr double PI_D = 3.14159265358979323846;
    constexpr double TAU = 6.28318530717958647692;
    double c = std::cos(srot), n = std::sin(srot);
    double A = sR + 2.0;
    double Bn = A * ssy + sk * (W + 2.0);
    double hx = std::sqrt(A * c * (A * c) + Bn * n * (Bn * n)) + 1.0;
    double hy = std::sqrt(A * n * (A * n) + Bn * c * (Bn * c)) + 1.0;
    double r_in = sR - W - 1.0, r_max = sR + 1.0;
    double over = std::fabs(n) * A + sk * (W + 2.0) + 2.0;
    double bx0 = scx - hx, bx1 = scx + hx;
    double by0 = half > 0 ? scy - over : scy - hy;
    double by1 = half < 0 ? scy + over : scy + hy;

    bool unrot = (psn == 0.0 && pcs == 1.0);
    int sx0, sx1, sy0, sy1;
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
    if (sx0 > sx1 || sy0 > sy1) return;

    double inv_U = 1.0 / U, inv_span = 1.0 / span, inv_sy = 1.0 / ssy;
    double qa = ssy * ssy - sk * sk;
    double inv_2qa = sk != 0.0 ? (1.0 / (2.0 * qa)) : 0.0;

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
            double u = std::fmod(sdir * (a - sa0), TAU);
            if (u < 0.0) u += TAU;
            if (u > U) continue;
            double v = u * inv_U;
            double w = W * std::pow(std::sin(PI_D * std::pow(v, 1.7)), 0.55);
            if (w < 0.5) continue;
            double q = (sR - r) / w;
            if (q < 0.0 || q > 1.0) continue;
            if (k_tear > 0.0) {
                double nn = h3((int64_t)std::floor(u * 40.0), (int64_t)std::floor(r), 7);
                if (u * inv_span < k_tear * 1.2 - nn * 0.2) continue;
            }
            int ci = q < 0.08 ? 7 : (q < 0.16 ? 6 : (q < 0.25 ? 5 : (q < 0.4 ? 4 : (q < 0.62 ? 3 : 2))));
            int32_t col = ramp[(dim_tip && q < 0.2) ? (ci - 1) : ci];
            if (col == 0) continue;
            double al = std::min(1.0, v * 4.0) * fd;
            if (!(al < 1.0) || al > BAYER[by | (sx & 3)]) Cbuf[row + sx] = col;
        }
    }
}

// =========================================================================
// Kernel 65: holy_heal_aoe_wash(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, fr, SY, t, SEED, ROLL, REACH, pal4) -> packed ly0|(ly1<<16) or -1
// =========================================================================
static void fn_holy_heal_aoe_wash(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 18) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Lbuf = arg_pi32(args[0]);
    int32_t *lx0 = arg_pi32(args[1]);
    int32_t *lx1 = arg_pi32(args[2]);
    int pw = (int)arg_int(args[3]), ph = (int)arg_int(args[4]);
    int pox = (int)arg_int(args[5]), poy = (int)arg_int(args[6]);
    double ptx = arg_float(args[7]), pty = arg_float(args[8]), pfx = arg_float(args[9]);
    double lk = arg_float(args[10]), fr = arg_float(args[11]), SY = arg_float(args[12]);
    double t = arg_float(args[13]), SEED = arg_float(args[14]), ROLL = arg_float(args[15]), REACH = arg_float(args[16]);
    uint32_t pal4 = (uint32_t)arg_int(args[17]);

    double t_sm = std::clamp((t - 1.4) / 0.5, 0.0, 1.0);
    double t_fade = 1.0 - t_sm * t_sm * (3.0 - 2.0 * t_sm);
    if (t_fade <= 0.0 || fr < 2.0) { ret_int(r_ret, -1); return; }
    double ry_ext = fr * SY;
    double ax = ptx - (fr + 1.0) * pfx, bx = ptx + (fr + 1.0) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty - ry_ext - 1.0), poy);
    int sy1 = std::min((int)std::ceil(pty + ry_ext + 1.0), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) { ret_int(r_ret, -1); return; }

    double p4r = (double)(pal4 & 255u), p4g = (double)((pal4 >> 8) & 255u), p4b = (double)((pal4 >> 16) & 255u);
    double inv_sy = 1.0 / SY, inv_reach = 1.0 / REACH, fr2 = fr * fr;
    int ly_min = ph, ly_max = -1;
    for (int sy = sy0; sy <= sy1; ++sy) {
        double yv = ((double)sy + 0.5 - pty) * inv_sy;
        double yv2 = yv * yv;
        if (yv2 > fr2) continue;
        int ry = sy - poy;
        int row = ry * pw - pox;
        int rmin = pw, rmax = -1;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double x = ((double)sx + 0.5 - ptx) * pfx;
            double d2 = x * x + yv2;
            if (d2 > fr2) continue;
            double d = std::sqrt(d2);
            double passed = SEED + ROLL * (1.0 - std::pow(1.0 - std::min(0.999, d * inv_reach), 1.0 / 3.0));
            double s_edge = std::clamp((d - fr) / (-6.0), 0.0, 1.0);
            double k = std::exp(-(t - passed) / 0.35) * (s_edge * s_edge * (3.0 - 2.0 * s_edge)) * t_fade;
            if (k < 0.04) continue;
            double kk = 0.32 * k * lk;
            if (!(kk > 0.004)) continue;
            add_light_px(Lbuf, row + sx, p4r, p4g, p4b, kk, false);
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
}

// =========================================================================
// Kernel 66: fire_flame_tongue(C, H_i32, lw_a, lh_a, ri_a, nL, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, h_f, w_f, sx_f, t, D, n_seed, jit, wob)
// =========================================================================
static void fn_fire_flame_tongue(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 24) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *H = arg_pi32_const(args[1]);
    const double *lw_a = arg_pf64_const(args[2]);
    const double *lh_a = arg_pf64_const(args[3]);
    const int32_t *ri_a = arg_pi32_const(args[4]);
    int nL = (int)arg_int(args[5]);
    int pw = (int)arg_int(args[6]), ph = (int)arg_int(args[7]);
    int pox = (int)arg_int(args[8]), poy = (int)arg_int(args[9]);
    double ptx = arg_float(args[10]), pty = arg_float(args[11]), pfx = arg_float(args[12]), fd = arg_float(args[13]);
    double x = arg_float(args[14]), y = arg_float(args[15]), h_f = arg_float(args[16]), w_f = arg_float(args[17]);
    double sx_f = arg_float(args[18]), t = arg_float(args[19]), D = arg_float(args[20]);
    int64_t n_seed = arg_int(args[21]);
    double jit = arg_float(args[22]), wob = arg_float(args[23]);
    if (h_f < 1.0 || nL <= 0 || pw <= 0 || ph <= 0) return;

    auto eval_N = [&](double rate, int64_t seed, double off) -> double {
        if (D == 0.0) return noise1(t * rate + off, seed);
        double P = std::max(1.0, jround(rate * D));
        double xv = (t / D) * P + off;
        double i = std::floor(xv);
        double f = xv - i;
        double u = f * f * (3.0 - 2.0 * f);
        double m0 = std::fmod(i, P);
        if (m0 < 0.0) m0 += P;
        double m1 = std::fmod(i + 1.0, P);
        if (m1 < 0.0) m1 += P;
        double a = h2((int64_t)m0, seed);
        double b = h2((int64_t)m1, seed);
        return (a + (b - a) * u) * 2.0 - 1.0;
    };

    bool opaque = !(fd < 1.0);
    for (int li = 0; li < nL; ++li) {
        double lw = lw_a[li], lh = lh_a[li];
        double L = h_f * lh;
        double inv_L = 1.0 / std::max(1.0, L);
        int32_t col = H[ri_a[li]];
        if (col == 0) continue;
        for (double r = 0.0; r <= L; r += 1.0) {
            double u = r * inv_L;
            double half = w_f * lw * std::pow(1.0 - u, 0.85) * std::min(1.0, (r + 1.5) / 3.5) + eval_N(9.0, n_seed, r * 0.45) * jit;
            if (half < 0.3) continue;
            double cx = x + sx_f * u * u * lh + eval_N(4.0, n_seed + 7, r * 0.2) * u * wob;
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
                if (opaque || fd > BAYER[by | (sx & 3)]) Cbuf[row + rx] = col;
            }
        }
    }
}

// =========================================================================
// Kernel 67: shadow_void_vortex(C, L, lx0, lx1, xs, ys, envs, hots, ph0s, fil0s, dash0s, cnt, pal_i32, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, wt, wft, wft75, gscale) -> packed ly0|(ly1<<16) or -1
// =========================================================================
static void fn_shadow_void_vortex(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 26) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *cbuf = arg_pi32(args[0]);
    int32_t *lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *xs = arg_pf64_const(args[4]);
    const double *ys = arg_pf64_const(args[5]);
    const double *envs = arg_pf64_const(args[6]);
    const double *hots = arg_pf64_const(args[7]);
    const double *ph0s = arg_pf64_const(args[8]);
    const double *fil0s = arg_pf64_const(args[9]);
    const double *dash0s = arg_pf64_const(args[10]);
    int cnt = (int)arg_int(args[11]);
    const int32_t *pal = arg_pi32_const(args[12]);
    int pw = (int)arg_int(args[13]), ph_h = (int)arg_int(args[14]);
    int pox = (int)arg_int(args[15]), poy = (int)arg_int(args[16]);
    double ptx = arg_float(args[17]), pty = arg_float(args[18]), pfx = arg_float(args[19]);
    double fd = arg_float(args[20]), lk = arg_float(args[21]);
    double wt = arg_float(args[22]), wft = arg_float(args[23]), wft75 = arg_float(args[24]), gscale = arg_float(args[25]);

    int32_t p2 = pal[2], p3 = pal[3], p4 = pal[4], p5 = pal[5], p6 = pal[6], p7 = pal[7];
    bool opaque = !(fd < 1.0);
    int ly_min = ph_h, ly_max = -1;
    for (int k = 0; k < cnt; ++k) {
        double ph = ph0s[k] + wt;
        double A = (0.5 + 0.5 * std::cos(ph)) * envs[k] * gscale;
        if (A < 0.16) continue;
        int sx = (int)std::floor(ptx + (std::floor(xs[k]) + 0.5) * pfx);
        int sy = (int)std::floor(pty + std::floor(ys[k]) + 0.5);
        int rx = sx - pox, ry = sy - poy;
        if (rx < 0 || ry < 0 || rx >= pw || ry >= ph_h) continue;
        int idx = ry * pw + rx;
        double hot = hots[k];
        double fil = std::cos(fil0s[k] + wft);
        double dash = std::cos(dash0s[k] + wft75);
        if (fil > 0.86 && A > 0.3 && dash > -0.55) {
            int32_t c = hot > 0.6 ? p7 : (((hot > 0.25 || fil > 0.97) && dash > 0.0) ? p6 : p5);
            if (opaque || fd > BAYER[((sy & 3) << 2) | (sx & 3)]) cbuf[idx] = c;
            double kv = (0.1 + 0.2 * hot) * lk;
            if (kv > 0.004) {
                uint32_t cu = (uint32_t)c;
                add_light_px(lbuf, idx, (double)(cu & 255u), (double)((cu >> 8) & 255u), (double)((cu >> 16) & 255u), kv, false);
                if (rx < lx0[ry]) lx0[ry] = rx;
                if (rx > lx1[ry]) lx1[ry] = rx;
                if (ry < ly_min) ly_min = ry;
                if (ry > ly_max) ly_max = ry;
            }
            continue;
        }
        if (A > 0.36 && A < 0.46 && std::sin(ph) > 0.0) {
            if (opaque || fd > BAYER[((sy & 3) << 2) | (sx & 3)]) cbuf[idx] = hot > 0.4 ? p6 : p4;
            continue;
        }
        uint32_t bc = (uint32_t)(A > 0.6 ? p3 : p2);
        double ba = std::min(0.75, (A - 0.16) * 1.4) * fd;
        if (ba > 0.004) {
            int32_t emp = (int32_t)((((uint32_t)(int)(ba * 255.0) & 255u) << 24) | (bc & 0xFFFFFFu));
            blend_px_inline(cbuf, idx, bc, (double)((bc >> 16) & 255u), (double)((bc >> 8) & 255u), (double)(bc & 255u), ba, 1.0 - ba, emp);
        }
    }
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel 68: shadow_void_orb(C, pal_i32, pw, ph, pox, poy, ptx, pty, pfx, fd, R, Y, D, t, g)
// =========================================================================
static void fn_shadow_void_orb(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 15) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *pal = arg_pi32_const(args[1]);
    int pw = (int)arg_int(args[2]), ph = (int)arg_int(args[3]);
    int pox = (int)arg_int(args[4]), poy = (int)arg_int(args[5]);
    double ptx = arg_float(args[6]), pty = arg_float(args[7]), pfx = arg_float(args[8]), fd = arg_float(args[9]);
    double R = arg_float(args[10]), Y = arg_float(args[11]), D = arg_float(args[12]), t = arg_float(args[13]), g = arg_float(args[14]);
    constexpr double TAU = 6.28318530717958647692;
    constexpr int32_t WHITE = (int32_t)0xFFFFFFFFu;
    double ax = ptx - (R + 1.0) * pfx, bx = ptx + (R + 1.0) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + Y - R - 1.0), poy);
    int sy1 = std::min((int)std::ceil(pty + Y + R + 1.0), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) return;
    double r_out2 = (R + 0.5) * (R + 0.5);
    double ph2 = (TAU * 2.0 * t) / D, ph3 = (TAU * 3.0 * t) / D, ph5 = (TAU * 5.0 * t) / D;
    bool opaque = !(fd < 1.0);
    for (int sy = sy0; sy <= sy1; ++sy) {
        double dy = (double)sy + 0.5 - pty - Y;
        double dy2 = dy * dy;
        if (dy2 > r_out2) continue;
        int row = (sy - poy) * pw - pox;
        int by = (sy & 3) << 2;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double dx = ((double)sx + 0.5 - ptx) * pfx;
            double d2 = dx * dx + dy2;
            if (d2 > r_out2) continue;
            double d = std::sqrt(d2);
            double a = std::atan2(dy, dx);
            int32_t col;
            if (d > R - 0.6) {
                double f = 0.5 * std::cos(3.0 * a - ph2) + 0.3 * std::cos(7.0 * a + ph3 + 1.0) + 0.25 * std::cos(13.0 * a - ph5 + 2.0) + g;
                col = f > 0.5 ? WHITE : (f > 0.05 ? pal[6] : (f > -0.4 ? pal[5] : pal[4]));
            } else if (R - d < 1.4 && std::cos(a - 0.8) > 0.6) {
                col = pal[2];
            } else if ((dx + R * 0.42) * (dx + R * 0.42) + (dy + R * 0.45) * (dy + R * 0.45) < 1.6) {
                col = pal[3];
            } else {
                col = pal[0];
            }
            if (opaque || fd > BAYER[by | (sx & 3)]) Cbuf[row + sx] = col;
        }
    }
}

// =========================================================================
// Kernel 69: sim_band(C, shades_i32, nS, pw, ph, pox, poy, ptx, pty, pfx, fd, cx, cy, r, sy, th, k, half_mode, hot)
// half_mode: 0 = all, -1 = sin(ang) < 0, 1 = sin(ang) >= 0
// =========================================================================
static void fn_sim_band(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 19) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *shades = arg_pi32_const(args[1]);
    int nS = (int)arg_int(args[2]);
    int pw = (int)arg_int(args[3]), ph = (int)arg_int(args[4]);
    int pox = (int)arg_int(args[5]), poy = (int)arg_int(args[6]);
    double ptx = arg_float(args[7]), pty = arg_float(args[8]), pfx = arg_float(args[9]), fd = arg_float(args[10]);
    double cx = arg_float(args[11]), cy = arg_float(args[12]), r = arg_float(args[13]);
    double sy_s = arg_float(args[14]), th = arg_float(args[15]), k = arg_float(args[16]);
    int half_mode = (int)arg_int(args[17]);
    bool hot = arg_bool(args[18]);
    if (r <= 0.0 || k <= 0.0 || nS < 4 || pw <= 0 || ph <= 0) return;
    constexpr double TAU = 6.28318530717958647692;
    constexpr int32_t WHITE = (int32_t)0xFFFFFFFFu;
    int32_t c0 = hot ? WHITE : shades[nS - 1];
    int32_t c1 = shades[nS - 2], c2 = shades[nS - 3], c3 = shades[nS - 4];
    int m = (int)std::ceil(r * TAU * 1.2);
    double inv_m_tau = TAU / (double)m;
    double inv_th = 1.0 / th;
    for (int j = 0; j < m; ++j) {
        double ang = (double)j * inv_m_tau;
        double sa = std::sin(ang);
        if (half_mode < 0 && !(sa < 0.0)) continue;
        if (half_mode > 0 && sa < 0.0) continue;
        double ca = std::cos(ang);
        for (double o = th; o >= 0.0; o -= 0.5) {
            double u = o * inv_th;
            int32_t col = u < 0.15 ? c0 : (u < 0.4 ? c1 : (u < 0.7 ? c2 : c3));
            double av = k * (u < 0.4 ? 1.2 : 1.15 - u);
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, cx + ca * (r - o), cy + sa * (r - o) * sy_s, col, av);
        }
    }
}

// =========================================================================
// Kernel 70: scifi_ghosts_at(born, k_a, x_a, y_a, vx_a, vy_a, life_a, col_a, sz_a, sd_a, flag_a, n_specs, out_i, out_f, max_out, pf64, has_box) -> out_count
// pf64: [t, D, g_val, bx0, by0, bx1, by1]
// out_i (stride 4): [k, col, flag, hops]
// out_f (stride 8): [x, y, vx, vy, life, max_life, sz, sd]
// =========================================================================
static void fn_scifi_ghosts_at(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 17) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const double *born_a = arg_pf64_const(args[0]);
    const int32_t *k_a = arg_pi32_const(args[1]);
    const double *x_a = arg_pf64_const(args[2]);
    const double *y_a = arg_pf64_const(args[3]);
    const double *vx_a = arg_pf64_const(args[4]);
    const double *vy_a = arg_pf64_const(args[5]);
    const double *life_a = arg_pf64_const(args[6]);
    const int32_t *col_a = arg_pi32_const(args[7]);
    const double *sz_a = arg_pf64_const(args[8]);
    const double *sd_a = arg_pf64_const(args[9]);
    const int32_t *flag_a = arg_pi32_const(args[10]);
    int n_specs = (int)arg_int(args[11]);
    int32_t *out_i = arg_pi32(args[12]);
    double *out_f = arg_pf64(args[13]);
    int max_out = (int)arg_int(args[14]);
    const double *pf = arg_pf64_const(args[15]);
    bool has_box = arg_bool(args[16]);

    double t = pf[0], D = pf[1], g_val = pf[2];
    double bx0 = pf[3], by0 = pf[4], bx1 = pf[5], by1 = pf[6];
    constexpr double STEP = 1.0 / 240.0;
    constexpr double GRAV = 950.0;
    int out_n = 0;

    for (int si = 0; si < n_specs; ++si) {
        int sk = k_a[si], sflag = flag_a[si];
        double slife = life_a[si];
        double span = (sk == 9 && (sflag & 1) != 0) ? (slife + 2.4) : slife;
        double age = std::fmod(std::fmod(t - born_a[si], D) + D, D);
        while (age < span) {
            int k = sk, col = col_a[si], flag = sflag, hops = 0;
            double x = x_a[si], y = y_a[si], vx = vx_a[si], vy = vy_a[si];
            double life = slife, max_life = slife, sz = sz_a[si], sd = sd_a[si];
            double a = 0.0;
            bool alive = true;
            while (a < age - 1e-9) {
                double dt = age - a;
                if (dt > STEP) dt = STEP;
                if (k == 9) {
                    vy -= 95.0 * dt;
                    vx += std::sin(a * 17.0 + sd) * 30.0 * dt;
                    vx -= vx * 5.0 * dt;
                    vy -= vy * 3.2 * dt;
                    x += vx * dt;
                    y += vy * dt;
                } else if (k == 8) {
                    bool big_s = (flag & 2) != 0;
                    vy -= (big_s ? 23.0 : 16.0) * dt;
                    vx += std::sin(a * 1.3 + sd) * 8.0 * dt;
                    vx -= vx * 1.6 * dt;
                    vy -= vy * 1.2 * dt;
                    x += vx * dt;
                    y += vy * dt;
                } else if (k == 0) {
                    vy += GRAV * 0.45 * dt;
                    vx -= vx * 2.2 * dt;
                    vy -= vy * 2.2 * dt;
                    double ns = y + vy * dt;
                    x += vx * dt;
                    if (vy > 0.0 && y <= g_val && ns >= g_val) {
                        vy = -vy * 0.45;
                        vx *= 0.7;
                        y = g_val - 0.25;
                    } else {
                        y = ns;
                    }
                } else if (k == 7) {
                    vy += (-30.0 + std::sin(a * 3.0 + sd) * 20.0) * dt;
                    vx += std::cos(a * 2.3 + sd) * 45.0 * dt;
                    vx -= vx * 1.6 * dt;
                    vy -= vy * 1.6 * dt;
                    x += vx * dt;
                    y += vy * dt;
                } else if (k == 1) {
                    vx -= vx * 0.6 * dt;
                    vy -= vy * 0.6 * dt;
                    x += vx * dt;
                    y += vy * dt;
                } else if (k == 2) {
                    vx += vx * 3.0 * dt;
                    vy += vy * 3.0 * dt;
                    x += vx * dt;
                    y += vy * dt;
                } else if (k == 3) {
                    vx -= vx * 2.2 * dt;
                    vy -= vy * 2.2 * dt - 35.0 * dt;
                    x += std::sin(a * 2.5 + sd) * 7.0 * dt;
                    x += vx * dt;
                    y += vy * dt;
                } else if (k == 11) {
                    vy += GRAV * dt;
                    vx -= vx * 0.8 * dt;
                    double ny = y + vy * dt;
                    x += vx * dt;
                    if (vy > 0.0 && y <= g_val && ny >= g_val) {
                        y = g_val - 0.25;
                        int h0 = hops++;
                        if (vy > 130.0 && h2((int64_t)(sd * 1000.0), h0) < 0.4) {
                            vy = -vy * 0.25;
                            vx = vx * 0.5;
                        } else {
                            vx = 0.0;
                            vy = 0.0;
                            if (life > 0.5) life = 0.5;
                        }
                    } else {
                        y = ny;
                    }
                } else {
                    double drag = (k == 4 || k == 5 || k == 8) ? 4.0 : 1.6;
                    vx -= vx * drag * dt;
                    vy -= vy * drag * dt + 5.0 * dt;
                    x += vx * dt;
                    y += vy * dt;
                }
                a += dt;
                life -= dt;
                if (life <= 0.0) {
                    if (k != 9 || (flag & 1) == 0) {
                        alive = false;
                        break;
                    }
                    bool big = (flag & 2) != 0;
                    double L = big ? (1.3 + h2((int64_t)(sd * 7.0), 1)) : (0.8 + h2((int64_t)(sd * 7.0), 1) * 0.6);
                    k = 8;
                    vx *= 0.6;
                    vy = vy * 0.6 - 6.0;
                    life = L;
                    max_life = L;
                    col = 0;
                    sz *= (big ? 0.85 : 0.7);
                    flag = big ? 2 : 0;
                }
            }
            if (alive && (!has_box || (x >= bx0 && x <= bx1 && y >= by0 && y <= by1)) && out_n < max_out) {
                int io = out_n * 4, fo = out_n * 8;
                out_i[io + 0] = k;
                out_i[io + 1] = col;
                out_i[io + 2] = flag;
                out_i[io + 3] = hops;
                out_f[fo + 0] = x;
                out_f[fo + 1] = y;
                out_f[fo + 2] = vx;
                out_f[fo + 3] = vy;
                out_f[fo + 4] = life;
                out_f[fo + 5] = max_life;
                out_f[fo + 6] = sz;
                out_f[fo + 7] = sd;
                out_n++;
            }
            age += D;
        }
    }
    ret_int(r_ret, out_n);
}

// =========================================================================
// Kernel 71: status_tongue(C, F_i32, lw_a, lh_a, ri_a, nL, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, h_f, w_f, sx_f, t, D, n_seed)
// =========================================================================
static void fn_status_tongue(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 22) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *F = arg_pi32_const(args[1]);
    const double *lw_a = arg_pf64_const(args[2]);
    const double *lh_a = arg_pf64_const(args[3]);
    const int32_t *ri_a = arg_pi32_const(args[4]);
    int nL = (int)arg_int(args[5]);
    int pw = (int)arg_int(args[6]), ph = (int)arg_int(args[7]);
    int pox = (int)arg_int(args[8]), poy = (int)arg_int(args[9]);
    double ptx = arg_float(args[10]), pty = arg_float(args[11]), pfx = arg_float(args[12]), fd = arg_float(args[13]);
    double x = arg_float(args[14]), y = arg_float(args[15]), h_f = arg_float(args[16]), w_f = arg_float(args[17]);
    double sx_f = arg_float(args[18]), t = arg_float(args[19]), D = arg_float(args[20]);
    int64_t n_seed = arg_int(args[21]);
    if (h_f < 1.0 || nL <= 0 || pw <= 0 || ph <= 0) return;

    auto tnoise = [&](double freq, int64_t seed, double off) -> double {
        double P = std::max(2.0, jround(freq * D));
        double xv = (t / D) * P + off;
        double i = std::floor(xv);
        double f = xv - i;
        double u = f * f * (3.0 - 2.0 * f);
        double m0 = std::fmod(std::fmod(i, P) + P, P);
        double m1 = std::fmod(std::fmod(i + 1.0, P) + P, P);
        double a = h2((int64_t)m0, seed);
        double b = h2((int64_t)m1, seed);
        return (a + (b - a) * u) * 2.0 - 1.0;
    };

    bool opaque = !(fd < 1.0);
    for (int li = 0; li < nL; ++li) {
        int ri = ri_a[li];
        if (ri == 0 && h_f < 4.0) continue;
        double lw = lw_a[li], lh = lh_a[li];
        double H = h_f * lh;
        double inv_H = 1.0 / std::max(1.0, H);
        int32_t col = F[ri];
        if (col == 0) continue;
        int rmax = (int)std::floor(H);
        for (int r = 0; r <= rmax; ++r) {
            double rf = (double)r;
            double u = rf * inv_H;
            double half = w_f * lw * std::pow(1.0 - u, 0.85) * std::min(1.0, (rf + 1.5) / 3.5) + tnoise(9.0, n_seed, rf * 0.45) * 0.5;
            if (half < 0.3) continue;
            double cx = x + sx_f * u * u * lh + tnoise(4.0, n_seed + 7, rf * 0.2) * u * 1.1;
            int Y = (int)jround(y - rf);
            int sy = (int)std::floor(pty + (double)Y + 0.5);
            int ry = sy - poy;
            if (ry < 0 || ry >= ph) continue;
            int row = ry * pw;
            int by = (sy & 3) << 2;
            int px0 = (int)jround(cx - half), px1 = (int)jround(cx + half);
            for (int px = px0; px <= px1; ++px) {
                int sx = (int)std::floor(ptx + ((double)px + 0.5) * pfx);
                int rx = sx - pox;
                if (rx < 0 || rx >= pw) continue;
                if (opaque || fd > BAYER[by | (sx & 3)]) Cbuf[row + rx] = col;
            }
        }
    }
}

// =========================================================================
// Kernel 72: nature_tornado_body(C, C_i32, Dst_i32, nz, cx_a, rad_a, pw, ph, pox, poy, ptx, pty, pfx, fd, FH, y0, ry0, t, dur, seed)
// =========================================================================
static void fn_nature_tornado_body(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 20) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *PAL = arg_pi32_const(args[1]);
    const int32_t *Dst = arg_pi32_const(args[2]);
    const double *nz = arg_pf64_const(args[3]);
    const double *cx_a = arg_pf64_const(args[4]);
    const double *rad_a = arg_pf64_const(args[5]);
    int pw = (int)arg_int(args[6]), ph = (int)arg_int(args[7]);
    int pox = (int)arg_int(args[8]), poy = (int)arg_int(args[9]);
    double ptx = arg_float(args[10]), pty = arg_float(args[11]), pfx = arg_float(args[12]), fd = arg_float(args[13]);
    double FH = arg_float(args[14]);
    int y0 = (int)arg_int(args[15]), ry0 = (int)arg_int(args[16]);
    double t = arg_float(args[17]), dur = arg_float(args[18]);
    int64_t seed = arg_int(args[19]);
    constexpr double TAU = 6.28318530717958647692;
    for (int y = y0; y <= 0; ++y) {
        int yi = y - y0;
        double u = -(double)y / FH;
        double cx = cx_a[yi], r = rad_a[yi];
        int K = 2 + (h2(y, seed) < 0.35 ? 1 : 0);
        double rot = (TAU * (double)K * t) / dur;
        double sm = std::clamp((u - 0.9) / 0.12, 0.0, 1.0);
        double fade = std::min(1.0, u * 8.0 + 0.25) * (1.0 - sm * sm * (3.0 - 2.0 * sm));
        double vy = (double)y * 0.34;
        int ly = (int)std::floor(vy);
        double fy = vy - (double)ly;
        double uy = fy * fy * (3.0 - 2.0 * fy);
        int oy = (ly - ry0) * 6;
        int ry = (int)std::floor(pty + (double)y + 0.5) - poy;
        if (ry < 0 || ry >= ph) continue;
        int row = ry * pw;
        int x0 = (int)std::floor(cx - r), x1 = (int)std::ceil(cx + r);
        double inv_r = 1.0 / r;
        for (int x = x0; x <= x1; ++x) {
            double c = ((double)x + 0.5 - cx) * inv_r;
            if (std::fabs(c) > 1.0) continue;
            int rx = (int)std::floor(ptx + ((double)x + 0.5) * pfx) - pox;
            if (rx < 0 || rx >= pw) continue;
            double sx_n = ((std::acos(c) + rot) * 6.0) / TAU;
            int jx = (int)std::floor(sx_n);
            double fx = sx_n - (double)jx;
            double ux = fx * fx * (3.0 - 2.0 * fx);
            int m0 = ((jx % 6) + 6) % 6;
            int m1 = (m0 + 1) % 6;
            double a0 = nz[oy + m0], a1 = nz[oy + m1], a2 = nz[oy + 6 + m0], a3 = nz[oy + 6 + m1];
            double e0 = a0 + (a1 - a0) * ux, e1 = a2 + (a3 - a2) * ux;
            double n = (e0 + (e1 - e0) * uy) * 2.0 - 1.0;
            double v = -c * 0.55 + 0.15 + n * 0.55;
            uint32_t col = (uint32_t)(v > 0.6 ? PAL[6] : (v > 0.28 ? PAL[5] : (v > -0.05 ? PAL[4] : (v > -0.4 ? PAL[3] : PAL[2]))));
            if (u < 0.3) {
                uint32_t dc = (uint32_t)(v > 0.3 ? Dst[3] : (v > -0.2 ? Dst[2] : Dst[1]));
                col = (uint32_t)color_mix(col, dc, 0.7 * (1.0 - u / 0.3));
            }
            double aa = (0.14 + 0.36 * std::sqrt(1.0 - c * c)) * fade * fd;
            if (aa > 0.004) {
                int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (col & 0xFFFFFFu));
                blend_px_inline(Cbuf, row + rx, col, (double)((col >> 16) & 255u), (double)((col >> 8) & 255u), (double)(col & 255u), aa, 1.0 - aa, emp);
            }
        }
    }
}

// =========================================================================
// Kernel 73: ellipse_blend(C, pw, ph, pox, poy, ptx, pty, pfx, cx, cy, rx, ry, col, aa)
// =========================================================================
static void fn_ellipse_blend(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 14) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int pw = (int)arg_int(args[1]), ph = (int)arg_int(args[2]);
    int pox = (int)arg_int(args[3]), poy = (int)arg_int(args[4]);
    double ptx = arg_float(args[5]), pty = arg_float(args[6]), pfx = arg_float(args[7]);
    double cx = arg_float(args[8]), cy = arg_float(args[9]), erx = arg_float(args[10]), ery = arg_float(args[11]);
    uint32_t col = (uint32_t)arg_int(args[12]);
    double aa = arg_float(args[13]);
    if (col == 0u || !(aa > 0.004) || erx <= 0.0 || ery <= 0.0) return;
    double sr = (double)((col >> 16) & 255u), sg = (double)((col >> 8) & 255u), sb = (double)(col & 255u);
    double oma = 1.0 - aa;
    int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (col & 0xFFFFFFu));
    int y0 = (int)std::floor(cy - ery), y1 = (int)std::ceil(cy + ery);
    int x0 = (int)std::floor(cx - erx), x1 = (int)std::ceil(cx + erx);
    double inv_rx = 1.0 / erx, inv_ry = 1.0 / ery;
    for (int y = y0; y <= y1; ++y) {
        double dy = ((double)y + 0.5 - cy) * inv_ry;
        double dy2 = dy * dy;
        if (dy2 > 1.0) continue;
        int ry = (int)std::floor(pty + (double)y + 0.5) - poy;
        if (ry < 0 || ry >= ph) continue;
        int row = ry * pw;
        for (int x = x0; x <= x1; ++x) {
            double dx = ((double)x + 0.5 - cx) * inv_rx;
            if (dx * dx + dy2 > 1.0) continue;
            int rx = (int)std::floor(ptx + ((double)x + 0.5) * pfx) - pox;
            if (rx >= 0 && rx < pw) blend_px_inline(Cbuf, row + rx, col, sr, sg, sb, aa, oma, emp);
        }
    }
}

// =========================================================================
// Kernel 74: lightning_storm_cloud(C, bx, by, br, bsq, bk, nB, gB, gF, gI, gL, ramp_i32, nK, nRamp, pi32, pf64)
// pi32: [pw, ph, pox, poy, GW, GH, W0, H0, r0F, r0I, r0L]
// pf64: [ptx, pty, pfx, fd, ph_t, TH, TOP, BASE]
// =========================================================================
static void fn_lightning_storm_cloud(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 16) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const double *bx = arg_pf64_const(args[1]);
    const double *by = arg_pf64_const(args[2]);
    const double *br = arg_pf64_const(args[3]);
    const double *bsq = arg_pf64_const(args[4]);
    const double *bk = arg_pf64_const(args[5]);
    int nB = (int)arg_int(args[6]);
    const double *gB = arg_pf64_const(args[7]);
    const double *gF = arg_pf64_const(args[8]);
    const double *gI = arg_pf64_const(args[9]);
    const double *gL = arg_pf64_const(args[10]);
    const int32_t *ramp = arg_pi32_const(args[11]);
    int nK = (int)arg_int(args[12]), nRamp = (int)arg_int(args[13]);
    const int32_t *pi = arg_pi32_const(args[14]);
    const double *pf = arg_pf64_const(args[15]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int GW = pi[4], GH = pi[5], W0 = pi[6], H0 = pi[7], r0F = pi[8], r0I = pi[9], r0L = pi[10];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], ph_t = pf[4], TH = pf[5], TOP = pf[6], BASE = pf[7];

    int total = GW * GH;
    static std::vector<float> FIELD, GX, GY, LIT;
    FIELD.assign(total, 0.0f);
    GX.assign(total, 0.0f);
    GY.assign(total, 0.0f);
    LIT.assign(total, 0.0f);
    for (int bi = 0; bi < nB; ++bi) {
        double x_b = bx[bi], y_b = by[bi], r_b = br[bi], sq_b = bsq[bi], k_b = bk[bi];
        double r2 = r_b * r_b, ry_b = r_b * sq_b;
        int y0 = std::max(0, (int)std::floor(y_b - ry_b - (double)H0));
        int y1 = std::min(GH, (int)std::ceil(y_b + ry_b - (double)H0));
        int x0 = std::max(0, (int)std::floor(x_b - r_b - (double)W0));
        int x1 = std::min(GW, (int)std::ceil(x_b + r_b - (double)W0));
        for (int yy = y0; yy < y1; ++yy) {
            double dy = ((double)(yy + H0) + 0.5 - y_b) / sq_b;
            int row = yy * GW;
            for (int xx = x0; xx < x1; ++xx) {
                double dx = (double)(xx + W0) + 0.5 - x_b;
                double d2 = (dx * dx + dy * dy) / r2;
                if (d2 >= 1.0) continue;
                int j = row + xx;
                double u = 1.0 - d2;
                double c = u * u;
                FIELD[j] += (float)c;
                GX[j] += (float)((-4.0 * u * dx) / r2);
                GY[j] += (float)((-4.0 * u * dy) / (r2 * sq_b));
                if (k_b != 0.0) LIT[j] += (float)(k_b * (0.25 + 0.75 * c));
            }
        }
    }

    bool opaque = !(fd < 1.0);
    for (int y = 0; y < GH; ++y) {
        double cy = (double)(y + H0) + 0.5;
        int sy = (int)std::floor(pty + std::floor(cy) + 0.5);
        int ry = sy - poy;
        if (ry < 0 || ry >= ph) continue;
        int crow = ry * pw;
        int by_m = (sy & 3) << 2;
        double vyf = cy * 0.21; int lyf = (int)std::floor(vyf); double fyf = vyf - (double)lyf; double uyf = fyf * fyf * (3.0 - 2.0 * fyf); int oyf = (lyf - r0F) * 18;
        double vyi = cy * 0.16; int lyi = (int)std::floor(vyi); double fyi = vyi - (double)lyi; double uyi = fyi * fyi * (3.0 - 2.0 * fyi); int oyi = (lyi - r0I) * 12;
        double vyl = cy * 0.2;  int lyl = (int)std::floor(vyl); double fyl = vyl - (double)lyl; double uyl = fyl * fyl * (3.0 - 2.0 * fyl); int oyl = (lyl - r0L) * 14;
        double h = 1.0 - 2.0 * std::clamp((cy - TOP) / (BASE - TOP), 0.0, 1.0);
        int row = y * GW;
        for (int x = 0; x < GW; ++x) {
            int j = row + x;
            if ((double)FIELD[j] < TH - 0.06) continue;
            double cx = (double)(x + W0) + 0.5;
            double ub = cx * 0.12 + 9.0 * ph_t; int jb = (int)std::floor(ub); double fb = ub - (double)jb; double xb = fb * fb * (3.0 - 2.0 * fb);
            int mb0 = ((jb % 9) + 9) % 9, mb1 = (mb0 + 1) % 9;
            double base = BASE + 1.5 * ((gB[mb0] + (gB[mb1] - gB[mb0]) * xb) * 2.0 - 1.0);

            double uf = cx * 0.21 + 18.0 * ph_t; int jf = (int)std::floor(uf); double ff = uf - (double)jf; double xf = ff * ff * (3.0 - 2.0 * ff);
            int mf0 = ((jf % 18) + 18) % 18, mf1 = (mf0 + 1) % 18;
            double rt0 = gF[oyf + mf0] + (gF[oyf + mf1] - gF[oyf + mf0]) * xf;
            double rt1 = gF[oyf + 18 + mf0] + (gF[oyf + 18 + mf1] - gF[oyf + 18 + mf0]) * xf;
            double sm_b = std::clamp((cy - (base - 3.0)) / 3.0, 0.0, 1.0);
            double F = (double)FIELD[j] * (1.0 - sm_b * sm_b * (3.0 - 2.0 * sm_b)) + 0.05 * ((rt0 + (rt1 - rt0) * uyf) * 2.0 - 1.0);
            if (F < TH) continue;

            double gxv = (double)GX[j], gyv = (double)GY[j];
            double gl = std::sqrt(gxv * gxv + gyv * gyv);
            if (gl == 0.0) gl = 1.0;
            double lam = -(gxv * 0.42 + gyv * 0.9) / gl;
            double edge = std::min(1.0, gl * 5.0) * (F < TH + 0.08 ? 1.0 : 0.55);

            double ui = cx * 0.16 + 12.0 * ph_t; int ji = (int)std::floor(ui); double fi = ui - (double)ji; double xi = fi * fi * (3.0 - 2.0 * fi);
            int mi0 = ((ji % 12) + 12) % 12, mi1 = (mi0 + 1) % 12;
            double st0 = gI[oyi + mi0] + (gI[oyi + mi1] - gI[oyi + mi0]) * xi;
            double st1 = gI[oyi + 12 + mi0] + (gI[oyi + 12 + mi1] - gI[oyi + 12 + mi0]) * xi;
            double iv = 2.7 + 2.2 * h + 1.3 * lam * edge + 0.4 * ((st0 + (st1 - st0) * uyi) * 2.0 - 1.0);
            if (F < TH + 0.05 && lam > 0.3 && h > -0.5) iv += 1.0;
            if (cy > base - 6.0) iv -= 1.0;
            int idx = (int)std::clamp(jround(iv), 0.0, (double)(nK - 1));

            double ul = cx * 0.2 - 14.0 * ph_t; int jl = (int)std::floor(ul); double fl = ul - (double)jl; double xl = fl * fl * (3.0 - 2.0 * fl);
            int ml0 = ((jl % 14) + 14) % 14, ml1 = (ml0 + 1) % 14;
            double tt0 = gL[oyl + ml0] + (gL[oyl + ml1] - gL[oyl + ml0]) * xl;
            double tt1 = gL[oyl + 14 + ml0] + (gL[oyl + 14 + ml1] - gL[oyl + 14 + ml0]) * xl;
            double Lv = (double)LIT[j] * (0.7 + 0.6 * ((tt0 + (tt1 - tt0) * uyl) * 2.0 - 1.0));
            if (Lv > 0.12) idx = std::min(nRamp - 1, idx + (int)jround(Lv * 5.5));

            int sx = (int)std::floor(ptx + (std::floor(cx) + 0.5) * pfx);
            int rx = sx - pox;
            if (rx < 0 || rx >= pw) continue;
            int32_t col = ramp[idx];
            if (col != 0 && (opaque || fd > BAYER[by_m | (sx & 3)])) Cbuf[crow + rx] = col;
        }
    }
}

// =========================================================================
// Kernel 75: lightning_storm_scud(C, gS, K2, K3, pi32, pf64)
// pi32: [pw, ph, pox, poy, y_start, y_end, x_start, x_end, ly, w_idx]
// pf64: [ptx, pty, pfx, fd, xc, y0, rx, ry, a, ph_t]
// =========================================================================
static void fn_lightning_storm_scud(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 6) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const double *gS = arg_pf64_const(args[1]);
    uint32_t K2 = (uint32_t)arg_int(args[2]), K3 = (uint32_t)arg_int(args[3]);
    const int32_t *pi = arg_pi32_const(args[4]);
    const double *pf = arg_pf64_const(args[5]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int y_start = pi[4], y_end = pi[5], x_start = pi[6], x_end = pi[7], ly = pi[8], w_idx = pi[9];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double xc = pf[4], y0 = pf[5], rx_s = pf[6], ry_s = pf[7], a = pf[8], ph_t = pf[9];
    double k2r = (double)((K2 >> 16) & 255u), k2g = (double)((K2 >> 8) & 255u), k2b = (double)(K2 & 255u);
    double k3r = (double)((K3 >> 16) & 255u), k3g = (double)((K3 >> 8) & 255u), k3b = (double)(K3 & 255u);
    double inv_rx = 1.0 / rx_s, inv_ry = 1.0 / ry_s;
    for (int y = y_start; y <= y_end; ++y) {
        int ry = (int)std::floor(pty + (double)y + 0.5) - poy;
        if (ry < 0 || ry >= ph) continue;
        int row = ry * pw;
        double dy = ((double)y + 0.5 - y0) * inv_ry;
        double dy2 = dy * dy;
        double vy = ((double)y + 0.5) * 0.5;
        int jy = (int)std::floor(vy);
        double fyy = vy - (double)jy;
        double uyy = fyy * fyy * (3.0 - 2.0 * fyy);
        int oy = (jy - ly) * 10;
        for (int x = x_start; x <= x_end; ++x) {
            double dx = ((double)x + 0.5 - xc) * inv_rx;
            double vx = ((double)x + 0.5) * 0.35 + 10.0 * ph_t + (double)w_idx * 7.0;
            int jx = (int)std::floor(vx);
            double fxx = vx - (double)jx;
            double uxx = fxx * fxx * (3.0 - 2.0 * fxx);
            int ms0 = ((jx % 10) + 10) % 10, ms1 = (ms0 + 1) % 10;
            double zt0 = gS[oy + ms0] + (gS[oy + ms1] - gS[oy + ms0]) * uxx;
            double zt1 = gS[oy + 10 + ms0] + (gS[oy + 10 + ms1] - gS[oy + 10 + ms0]) * uxx;
            double nz = (zt0 + (zt1 - zt0) * uyy) * 2.0 - 1.0;
            double v = (1.0 - dx * dx - dy2) * a + 0.6 * nz - 0.25;
            if (v <= 0.0) continue;
            int rx = (int)std::floor(ptx + ((double)x + 0.5) * pfx) - pox;
            if (rx < 0 || rx >= pw) continue;
            double aa = std::min(0.6, 0.2 + v * 0.7) * fd;
            if (aa > 0.004) {
                if (v > 0.4) {
                    int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (K2 & 0xFFFFFFu));
                    blend_px_inline(Cbuf, row + rx, K2, k2r, k2g, k2b, aa, 1.0 - aa, emp);
                } else {
                    int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (K3 & 0xFFFFFFu));
                    blend_px_inline(Cbuf, row + rx, K3, k3r, k3g, k3b, aa, 1.0 - aa, emp);
                }
            }
        }
    }
}

// =========================================================================
// Kernel 76: weather_falling_leaf(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, size, ang, flip, shape, face0, face1, face2, rim, vein, a)
// =========================================================================
static void fn_weather_falling_leaf(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 21) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int pw = (int)arg_int(args[1]), ph = (int)arg_int(args[2]);
    int pox = (int)arg_int(args[3]), poy = (int)arg_int(args[4]);
    double ptx = arg_float(args[5]), pty = arg_float(args[6]), pfx = arg_float(args[7]), fd = arg_float(args[8]);
    double x = arg_float(args[9]), y = arg_float(args[10]), size = arg_float(args[11]);
    double ang = arg_float(args[12]), flip = arg_float(args[13]);
    int shape = (int)arg_int(args[14]);
    int32_t face0 = (int32_t)arg_int(args[15]), face1 = (int32_t)arg_int(args[16]), face2 = (int32_t)arg_int(args[17]);
    int32_t rim = (int32_t)arg_int(args[18]), vein = (int32_t)arg_int(args[19]);
    double a = arg_float(args[20]);

    double al = a * fd;
    if (!(al > 0.0)) return;
    double fs = 0.35 + 0.65 * std::fabs(flip);
    double c_ = std::cos(ang), s_ = std::sin(ang);
    double Ln = size, Wd = size * 0.9, ext = Ln + 1.5;
    double wdfs = Wd * fs;
    double inv_Ln = 1.0 / Ln, inv_wdfs = 1.0 / wdfs;

    double ax = ptx + (x - ext) * pfx;
    double bx = ptx + (x + ext) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + y - ext), poy);
    int sy1 = std::min((int)std::ceil(pty + y + ext), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) return;

    bool opaque = al >= 1.0;
    for (int sy = sy0; sy <= sy1; ++sy) {
        int ry = sy - poy;
        int row = ry * pw - pox;
        int by_m = (sy & 3) << 2;
        double py = (double)sy + 0.5 - pty;
        double dy = py - y;
        double dy_s = dy * s_, dy_c = dy * c_;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double px = ((double)sx + 0.5 - ptx) * pfx;
            double dx = px - x;
            double lu = (dx * c_ + dy_s) * inv_Ln;
            if (lu < -1.25 || lu > 1.1) continue;
            double lv = (-dx * s_ + dy_c) * inv_wdfs;
            int32_t out_c = 0;
            if (lu < -0.92 && std::fabs(lv * wdfs) < 0.5) {
                out_c = rim;
            } else {
                double d;
                if (shape == 0) {
                    d = (std::fabs(lu) >= 1.0) ? 9.0 : (lv * lv) / (0.36 * (1.0 - lu * lu) * (1.15 - 0.3 * lu));
                } else if (shape == 1) {
                    double r = std::sqrt(lu * lu + lv * lv * 1.1 * 1.1);
                    double ang_s = std::atan2(lv, lu);
                    d = r / (0.62 + 0.38 * std::pow(std::fabs(std::cos(2.5 * ang_s)), 1.5));
                } else {
                    d = (std::fabs(lu) >= 1.0) ? 9.0 : (lv * lv) / (0.16 * (1.0 - lu * lu));
                }
                if (d > 1.32) continue;
                if (d > 1.0) out_c = rim;
                else if (std::fabs(lv * wdfs) < 0.45 && lu > -0.9 && lu < 0.75) out_c = vein;
                else out_c = (lv < -0.15) ? face2 : ((lv < 0.35) ? face1 : face0);
            }
            if (out_c != 0 && (opaque || al > BAYER[by_m | (sx & 3)])) Cbuf[row + sx] = out_c;
        }
    }
}

// =========================================================================
// Kernel 77: blit_dots_f64(C, xs, ys, cs, as_, n, pw, ph, pox, poy, ptx, pty, pfx, fd)
// =========================================================================
static void fn_blit_dots_f64(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 14) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const double *xs = arg_pf64_const(args[1]);
    const double *ys = arg_pf64_const(args[2]);
    const int32_t *cs = arg_pi32_const(args[3]);
    const double *as_ = arg_pf64_const(args[4]);
    int n = (int)arg_int(args[5]);
    int pw = (int)arg_int(args[6]), ph = (int)arg_int(args[7]);
    int pox = (int)arg_int(args[8]), poy = (int)arg_int(args[9]);
    double ptx = arg_float(args[10]), pty = arg_float(args[11]), pfx = arg_float(args[12]), fd = arg_float(args[13]);
    for (int i = 0; i < n; ++i) {
        double a = as_[i];
        int32_t c = cs[i];
        if (!(a > 0.0) || c == 0) continue;
        int sx = (int)std::floor(ptx + (std::floor(xs[i]) + 0.5) * pfx);
        int sy = (int)std::floor(pty + std::floor(ys[i]) + 0.5);
        double al = a * fd;
        if (al < 1.0 && al <= BAYER[((sy & 3) << 2) | (sx & 3)]) continue;
        int rx = sx - pox, ry = sy - poy;
        if (rx >= 0 && rx < pw && ry >= 0 && ry < ph) Cbuf[ry * pw + rx] = c;
    }
}

// =========================================================================
// Kernel 78: nature_poison_cloud_sheet(C, H_a, lg, PAL, pw, ph, pox, poy, ptx, pty, pfx, fd, X, fw, iy0, d, sh_a, ph_t)
// =========================================================================
static void fn_nature_poison_cloud_sheet(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 18) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const double *H_a = arg_pf64_const(args[1]);
    const double *lg = arg_pf64_const(args[2]);
    const int32_t *PAL = arg_pi32_const(args[3]);
    int pw = (int)arg_int(args[4]), ph = (int)arg_int(args[5]);
    int pox = (int)arg_int(args[6]), poy = (int)arg_int(args[7]);
    double ptx = arg_float(args[8]), pty = arg_float(args[9]), pfx = arg_float(args[10]), fd = arg_float(args[11]);
    int X = (int)arg_int(args[12]), fw = (int)arg_int(args[13]), iy0 = (int)arg_int(args[14]), d = (int)arg_int(args[15]);
    double sh_a = arg_float(args[16]), ph_t = arg_float(args[17]);

    uint32_t c_top = (uint32_t)PAL[std::max(1, 4 - d)];
    uint32_t c_lo0 = (uint32_t)PAL[6 - d];
    uint32_t c_lo1 = (uint32_t)PAL[5 - d];
    uint32_t c_lo2 = (uint32_t)PAL[4 - d];
    uint32_t c_lo3 = (uint32_t)PAL[std::max(1, 3 - d)];

    for (int x = -X; x <= X; ++x) {
        double H = H_a[x + X];
        if (H < 0.6) continue;
        int rx = (int)std::floor(ptx + ((double)x + 0.5) * pfx) - pox;
        if (rx < 0 || rx >= pw) continue;
        int top = -(int)jround(H);
        double sx_s = (x == 0) ? 1.0 : (x > 0 ? 1.0 : -1.0);
        double vx = (double)x * 0.05 - ph_t * (double)fw * sx_s;
        double jx = std::floor(vx);
        double fx_v = vx - jx;
        double ux = fx_v * fx_v * (3.0 - 2.0 * fx_v);
        int jxi = (int)jx;
        int m0 = ((jxi % fw) + fw) % fw;
        int m1 = (m0 + 1) % fw;
        double inv_H = 1.0 / H;
        for (int y = top; y <= 1; ++y) {
            int ry = (int)std::floor(pty + (double)y + 0.5) - poy;
            if (ry < 0 || ry >= ph) continue;
            double v = std::clamp(-(double)y * inv_H, 0.0, 1.0);
            double vy = (double)y * 0.55;
            double jy = std::floor(vy);
            double fy = vy - jy;
            double uy = fy * fy * (3.0 - 2.0 * fy);
            int ro = ((int)jy - iy0) * fw;
            double s0 = lg[ro + m0], s1 = lg[ro + m1], s2 = lg[ro + fw + m0], s3 = lg[ro + fw + m1];
            double t0 = s0 + (s1 - s0) * ux, t1 = s2 + (s3 - s2) * ux;
            double streak = 0.7 + 0.3 * ((t0 + (t1 - t0) * uy) * 2.0 - 1.0);
            double lv = v - (streak - 0.7) * 0.6;
            uint32_t col;
            if (y == top) col = c_top;
            else if (lv < 0.16) col = c_lo0;
            else if (lv < 0.42) col = c_lo1;
            else if (lv < 0.68) col = c_lo2;
            else col = c_lo3;
            double al = sh_a * (y == top ? 0.65 : (0.6 + 0.4 * (1.0 - v)) * streak) * fd;
            if (col != 0u && al > 0.004) {
                int32_t emp = (int32_t)((((uint32_t)(int)(al * 255.0) & 255u) << 24) | (col & 0xFFFFFFu));
                blend_px_inline(Cbuf, ry * pw + rx, col, (double)((col >> 16) & 255u), (double)((col >> 8) & 255u), (double)(col & 255u), al, 1.0 - al, emp);
            }
        }
    }
}

// =========================================================================
// Kernel 79: critters_fish_caustics(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, a, c4, c3) -> ly_packed
// =========================================================================
static void fn_critters_fish_caustics(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 14) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Lbuf = arg_pi32(args[0]);
    int32_t *lx0 = arg_pi32(args[1]);
    int32_t *lx1 = arg_pi32(args[2]);
    int pw = (int)arg_int(args[3]), ph = (int)arg_int(args[4]);
    int pox = (int)arg_int(args[5]), poy = (int)arg_int(args[6]);
    double ptx = arg_float(args[7]), pty = arg_float(args[8]), pfx = arg_float(args[9]), lk = arg_float(args[10]);
    double a = arg_float(args[11]);
    uint32_t c4 = (uint32_t)arg_int(args[12]), c3 = (uint32_t)arg_int(args[13]);

    double k4 = 0.3 * lk, k3 = 0.14 * lk;
    if (!(k4 > 0.004) && !(k3 > 0.004)) { ret_int(r_ret, -1); return; }
    double r4 = (double)(c4 & 255u), g4 = (double)((c4 >> 8) & 255u), b4 = (double)((c4 >> 16) & 255u);
    double r3 = (double)(c3 & 255u), g3 = (double)((c3 >> 8) & 255u), b3 = (double)((c3 >> 16) & 255u);
    bool u4 = k4 <= 1.0, u3 = k3 <= 1.0;

    int ly_min = ph, ly_max = -1;
    for (int y = -38; y < 38; ++y) {
        int ry = (int)std::floor(pty + (double)y + 0.5) - poy;
        if (ry < 0 || ry >= ph) continue;
        double y40 = (double)y / 40.0;
        double y40_2 = y40 * y40;
        double yfall = 0.6 + 0.4 * std::clamp(-y40 + 0.6, 0.0, 1.0);
        double sin_y = 1.9 * std::sin((double)y * 0.12 + a);
        double y19 = (double)y * 0.19;
        double y04 = -(double)y * 0.04 + 2.0 * a;
        int row = ry * pw;
        int rmin = pw, rmax = -1;
        for (int x = -66; x < 66; ++x) {
            double x64 = (double)x / 64.0;
            double fall = std::clamp(1.0 - (x64 * x64 + y40_2), 0.0, 1.0) * yfall;
            if (!(fall > 0.0)) continue;
            double u = (double)x * 0.16 + sin_y;
            double v = y19 + 1.9 * std::sin((double)x * 0.1 - a);
            double n1 = std::sin(u) + std::sin(v);
            double sh = 0.75 + 0.25 * std::sin((double)x * 0.05 + y04);
            double f = std::max(0.0, 1.0 - std::fabs(n1) * 5.0) * fall * sh;
            if (f > 0.55) {
                if (k4 > 0.004) {
                    int rx = (int)std::floor(ptx + ((double)x + 0.5) * pfx) - pox;
                    if (rx >= 0 && rx < pw) {
                        add_light_px(Lbuf, row + rx, r4, g4, b4, k4, u4);
                        if (rx < rmin) rmin = rx;
                        if (rx > rmax) rmax = rx;
                    }
                }
            } else if (f > 0.25) {
                if (k3 > 0.004) {
                    int rx = (int)std::floor(ptx + ((double)x + 0.5) * pfx) - pox;
                    if (rx >= 0 && rx < pw) {
                        add_light_px(Lbuf, row + rx, r3, g3, b3, k3, u3);
                        if (rx < rmin) rmin = rx;
                        if (rx > rmax) rmax = rx;
                    }
                }
            }
        }
        if (rmax >= 0) {
            if (rmin < lx0[ry]) lx0[ry] = rmin;
            if (rmax > lx1[ry]) lx1[ry] = rmax;
            if (ry < ly_min) ly_min = ry;
            if (ry > ly_max) ly_max = ry;
        }
    }
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel 80: water_waterfall_sheet(C, PAL, gD, gB, rd, wl_a, wr_a, fan_a, pi32, pf64)
// pi32: [pw, ph, pox, poy, X0, X1, g0, nxd, b0, nxb, y_start, white_c]
// pf64: [ptx, pty, pfx, fd, ph_t, H, W]
// =========================================================================
static void fn_water_waterfall_sheet(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 10) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *PAL = arg_pi32_const(args[1]);
    const double *gD = arg_pf64_const(args[2]);
    const double *gB = arg_pf64_const(args[3]);
    const double *rd = arg_pf64_const(args[4]);
    const double *wl_a = arg_pf64_const(args[5]);
    const double *wr_a = arg_pf64_const(args[6]);
    const double *fan_a = arg_pf64_const(args[7]);
    const int32_t *pi = arg_pi32_const(args[8]);
    const double *pf = arg_pf64_const(args[9]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int X0 = pi[4], X1 = pi[5], g0 = pi[6], nxd = pi[7], b0 = pi[8], nxb = pi[9], y_start = pi[10];
    int32_t white_c = pi[11];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], ph_t = pf[4], H = pf[5], W = pf[6];

    uint32_t p2 = (uint32_t)PAL[2], p3 = (uint32_t)PAL[3], p4 = (uint32_t)PAL[4];
    int32_t p5 = PAL[5], p6 = PAL[6];
    double p2r = (double)((p2 >> 16) & 255u), p2g = (double)((p2 >> 8) & 255u), p2b = (double)(p2 & 255u);
    double p3r = (double)((p3 >> 16) & 255u), p3g = (double)((p3 >> 8) & 255u), p3b = (double)(p3 & 255u);
    double p4r = (double)((p4 >> 16) & 255u), p4g = (double)((p4 >> 8) & 255u), p4b = (double)(p4 & 255u);
    double al80 = 0.8 * fd;
    int32_t emp80 = (int32_t)((((uint32_t)(int)(al80 * 255.0) & 255u) << 24) | (p3 & 0xFFFFFFu));
    bool opaque = !(fd < 1.0);

    for (int y = y_start; y < 0; ++y) {
        int sy = (int)std::floor(pty + (double)y + 0.5);
        int ry = sy - poy;
        if (ry < 0 || ry >= ph) continue;
        int row = ry * pw;
        int by_m = (sy & 3) << 2;
        int yi = y - y_start;
        double d = (double)y + 0.5 + H;
        double v = d / H;
        double s = std::sqrt(d + 3.0);
        double hw0 = W + 3.2 * std::pow(std::clamp(v, 0.0, 1.0), 1.6);
        double sm_sp = std::clamp((v - 0.56) / (0.95 - 0.56), 0.0, 1.0);
        double split = sm_sp * sm_sp * (3.0 - 2.0 * sm_sp);
        double sm_gl = std::clamp((d - 4.0) / 20.0, 0.0, 1.0);
        double glass = 1.0 - sm_gl * sm_gl * (3.0 - 2.0 * sm_gl);
        double wl = wl_a[yi], wr = wr_a[yi], fan = fan_a[yi];
        double sd = s * 1.5 - ph_t * 20.0;
        double sb = s * 0.45 - ph_t * 6.0;
        double yd = std::floor(sd), fd_v = sd - yd, uyd = fd_v * fd_v * (3.0 - 2.0 * fd_v);
        int ydi = (int)yd;
        int od0 = (((ydi % 20) + 20) % 20) * nxd;
        int od1 = ((((ydi + 1) % 20) + 20) % 20) * nxd;
        double yb = std::floor(sb), fb_v = sb - yb, uyb = fb_v * fb_v * (3.0 - 2.0 * fb_v);
        int ybi = (int)yb;
        int ob0 = (((ybi % 6) + 6) % 6) * nxb;
        int ob1 = ((((ybi + 1) % 6) + 6) % 6) * nxb;

        for (int X = X0; X <= X1; ++X) {
            double x = (double)X + 0.5;
            double hw = hw0 + (x < 0.0 ? wl : wr);
            double ax = std::fabs(x);
            if (ax > hw) continue;
            double e = ax / hw;
            bool edge = false;
            if (split > 0.0) {
                double f = std::fmod(std::fmod((x / (1.0 + 0.22 * split) + fan + 64.0) / 5.4, 1.0) + 1.0, 1.0);
                if (f > 1.0 - 0.46 * split) continue;
                edge = f < 0.2;
            }
            int sx = (int)std::floor(ptx + ((double)X + 0.5) * pfx);
            int rx = sx - pox;
            if (rx < 0 || rx >= pw) continue;

            double xd = (double)X * 1.618 + 0.31;
            double ixd = std::floor(xd), fxd = xd - ixd, uxd = fxd * fxd * (3.0 - 2.0 * fxd);
            int cd = (int)ixd - g0;
            double d0 = gD[od0 + cd] + (gD[od0 + cd + 1] - gD[od0 + cd]) * uxd;
            double d1 = gD[od1 + cd] + (gD[od1 + cd + 1] - gD[od1 + cd]) * uxd;
            double dash = (d0 + (d1 - d0) * uyd) * 2.0 - 1.0;

            if (rd[X - X0] < 0.48 && e < 0.86 && !edge) {
                double al = ((dash > 0.45) ? 0.7 : (0.42 + 0.15 * v)) * fd;
                if (al > 0.004) {
                    if (dash > 0.45) {
                        int32_t emp = (int32_t)((((uint32_t)(int)(al * 255.0) & 255u) << 24) | (p4 & 0xFFFFFFu));
                        blend_px_inline(Cbuf, row + rx, p4, p4r, p4g, p4b, al, 1.0 - al, emp);
                    } else if (glass > 0.5) {
                        int32_t emp = (int32_t)((((uint32_t)(int)(al * 255.0) & 255u) << 24) | (p3 & 0xFFFFFFu));
                        blend_px_inline(Cbuf, row + rx, p3, p3r, p3g, p3b, al, 1.0 - al, emp);
                    } else {
                        int32_t emp = (int32_t)((((uint32_t)(int)(al * 255.0) & 255u) << 24) | (p2 & 0xFFFFFFu));
                        blend_px_inline(Cbuf, row + rx, p2, p2r, p2g, p2b, al, 1.0 - al, emp);
                    }
                }
                continue;
            }

            double xb = std::floor((x + 40.0) / 3.0) * 2.7;
            double ixb = std::floor(xb), fxb = xb - ixb, uxb = fxb * fxb * (3.0 - 2.0 * fxb);
            int cb = (int)ixb - b0;
            double b_0 = gB[ob0 + cb] + (gB[ob0 + cb + 1] - gB[ob0 + cb]) * uxb;
            double b_1 = gB[ob1 + cb] + (gB[ob1 + cb + 1] - gB[ob1 + cb]) * uxb;
            double broad = (b_0 + (b_1 - b_0) * uyb) * 2.0 - 1.0;

            double sm_e = std::clamp((e - 0.7) / 0.3, 0.0, 1.0);
            double b = -0.34 + 0.46 * v + 0.3 * broad - glass * 0.5
                + 0.35 * (sm_e * sm_e * (3.0 - 2.0 * sm_e)) * (x < 0.0 ? 1.0 : 0.3)
                - (x > 0.0 ? 0.12 * e : 0.0)
                + (edge ? 0.3 : 0.0);
            if (dash > 0.2 - 0.22 * v) b += 0.36 + 0.7 * (dash - 0.2);

            if (b > -0.2) {
                int32_t col = (b > 0.62) ? white_c : (b > 0.34 ? p6 : (b > 0.08 ? p5 : (int32_t)p4));
                if (col != 0 && (opaque || fd > BAYER[by_m | (sx & 3)])) Cbuf[row + rx] = col;
            } else if (al80 > 0.004) {
                blend_px_inline(Cbuf, row + rx, p3, p3r, p3g, p3b, al80, 1.0 - al80, emp80);
            }
        }
    }
}

// =========================================================================
// Kernel 81: arcane_portal_rift(C, L, lx0, lx1, F, gN, pi32, pf64) -> ly_packed
// pi32: [pw, ph, pox, poy, white_c, on0, on1, nF]
// pf64: [ptx, pty, pfx, fd, lk, rx, ry, ph_t, CY, uny, spot0, spot1]
// =========================================================================
static void fn_arcane_portal_rift(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 8) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *F = arg_pi32_const(args[4]);
    const double *gN = arg_pf64_const(args[5]);
    const int32_t *pi = arg_pi32_const(args[6]);
    const double *pf = arg_pf64_const(args[7]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int32_t white_c = pi[4];
    int on0 = pi[5], on1 = pi[6], nF = pi[7];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double rx_p = pf[5], ry_p = pf[6], ph_t = pf[7], CY = pf[8], uny = pf[9], spot0 = pf[10], spot1 = pf[11];

    double ax = ptx + (-rx_p - 4.0) * pfx;
    double bx = ptx + (rx_p + 4.0) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + CY - ry_p - 4.0), poy);
    int sy1 = std::min((int)std::ceil(pty + CY + ry_p + 4.0), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) { ret_int(r_ret, -1); return; }

    constexpr double PI_V = 3.14159265358979323846;
    constexpr double TAU_V = 6.28318530717958647692;
    auto smooth_s = [](double a, double b, double x) -> double {
        double t = std::clamp((x - a) / (b - a), 0.0, 1.0);
        return t * t * (3.0 - 2.0 * t);
    };
    double inv_rx = 1.0 / rx_p, inv_ry = 1.0 / ry_p;
    double ph10 = ph_t * 10.0, ph_tau2 = ph_t * TAU_V * 2.0, ph_tau3 = TAU_V * 3.0 * ph_t, ph_tau5 = TAU_V * 5.0 * ph_t;
    int nm = nF - 1;
    int ly_min = ph, ly_max = -1;

    for (int sy = sy0; sy <= sy1; ++sy) {
        int ry = sy - poy;
        int row = ry * pw - pox;
        int by_m = (sy & 3) << 2;
        double y = (double)sy + 0.5 - pty;
        double v = (y - CY) * inv_ry;
        double qv = v * inv_ry;
        double v2 = v * v, qv2 = qv * qv;
        int by_loc = ((int)std::floor(y) & 3) << 2;
        int rmin = pw, rmax = -1;

        for (int sx = sx0; sx <= sx1; ++sx) {
            double x = ((double)sx + 0.5 - ptx) * pfx;
            double u = x * inv_rx;
            double r = std::sqrt(u * u + v2);
            if (r == 0.0) r = 1e-6;
            double th = std::atan2(v, u);

            double vx = (th / TAU_V) * 10.0 + ph10;
            double jx = std::floor(vx), fx_v = vx - jx, ux = fx_v * fx_v * (3.0 - 2.0 * fx_v);
            int jxi = (int)jx;
            int m0 = ((jxi % 10) + 10) % 10, m1 = (m0 + 1) % 10;
            double n0 = gN[on0 + m0], n1 = gN[on0 + m1], n2 = gN[on1 + m0], n3 = gN[on1 + m1];
            double t0 = n0 + (n1 - n0) * ux, t1 = n2 + (n3 - n2) * ux;
            double R0 = 1.0 + 0.05 * ((t0 + (t1 - t0) * uny) * 2.0 - 1.0) + 0.018 * std::sin(th * 3.0 - ph_tau2);

            double qu = u * inv_rx;
            double g = std::sqrt(qu * qu + qv2) / r;
            double e = (r - R0) / g;
            if (e > 2.5) continue;

            double d0 = th - spot0; d0 -= TAU_V * std::floor((d0 + PI_V) / TAU_V);
            double d1 = th - spot1; d1 -= TAU_V * std::floor((d1 + PI_V) / TAU_V);
            double h = std::max(std::exp(-(d0 * d0) / 0.12), 0.85 * std::exp(-(d1 * d1) / 0.08)) + 0.35 * std::max(0.0, std::cos(th + 2.3));

            int32_t out_c = 0;
            double out_a = 1.0, out_k = 0.0;
            if (e > 1.5) {
                if (h > 0.6) { out_c = F[3]; out_a = 0.5; }
            } else if (e > 0.5) {
                out_c = (h > 0.5) ? F[4] : F[2];
            } else if (e > -0.5) {
                out_c = (h > 0.42) ? white_c : F[6];
                out_k = 0.25 + 0.4 * h;
            } else {
                double d = r / R0;
                double z = -std::log(std::max(0.02, d));
                double phi = 3.0 * th + 6.5 * z - ph_tau3;
                double c1 = 0.5 + 0.5 * std::cos(phi);
                double c2 = 0.5 + 0.5 * std::cos(phi + PI_V + 0.6 * z);
                double lit = std::pow(d, 1.5);
                double sink = smooth_s(0.2, 0.62, d);
                double knot = std::pow(std::max(0.0, std::cos(4.0 * z - phi / 3.0 + ph_tau5)), 6.0);
                double st = smooth_s(0.4, 0.7, d) + 0.6 * smooth_s(0.8, 0.95, d);
                double crest = std::pow(c1, 16.0) * (0.6 + 5.6 * lit) * (1.0 + 0.5 * knot) * sink;
                st += crest + std::pow(c1, 5.0) * 1.1 * lit;
                st += std::pow(c2, 18.0) * (0.3 + 1.8 * lit) * sink;
                st += std::pow(0.5 + 0.5 * std::cos(TAU_V * (z * 1.5 - ph_t * 2.0)), 20.0) * 1.3 * sink * (1.0 - 0.5 * c1);
                st += std::pow(0.5 + 0.5 * std::cos(3.0 * phi + 2.0 * z + 1.3), 10.0) * 1.1 * lit * sink;
                double sm_r = smooth_s(0.8, 1.0, d);
                st += 2.2 * (sm_r * sm_r) * (0.75 + 0.45 * h);

                double b_loc = BAYER[by_loc | ((int)std::floor(x) & 3)];
                double fv = std::clamp(st / 7.0, 0.0, 1.0) * (double)nm;
                int idx = (int)std::floor(fv);
                double qv_t = std::clamp((fv - (double)idx - 0.5) / 0.35 + 0.5, 0.0, 1.0);
                if (qv_t > b_loc) idx = std::min(nm, idx + 1);
                out_c = F[idx];
                if (crest > 2.2) out_k = 0.12 + 0.05 * crest;
            }

            if (out_c != 0) {
                double al = out_a * fd;
                if (al >= 1.0 || al > BAYER[by_m | (sx & 3)]) Cbuf[row + sx] = out_c;
            }
            if (out_k > 0.0) {
                double kk = out_k * lk;
                if (kk > 0.004) {
                    uint32_t lc = (uint32_t)out_c;
                    add_light_px(Lbuf, row + sx, (double)(lc & 255u), (double)((lc >> 8) & 255u), (double)((lc >> 16) & 255u), kk, kk <= 1.0);
                    int rx = sx - pox;
                    if (rx < rmin) rmin = rx;
                    if (rx > rmax) rmax = rx;
                }
            }
        }
        if (rmax >= 0) {
            if (rmin < lx0[ry]) lx0[ry] = rmin;
            if (rmax > lx1[ry]) lx1[ry] = rmax;
            if (ry < ly_min) ly_min = ry;
            if (ry > ly_max) ly_max = ry;
        }
    }
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel 82: holy_blessing_cone(C, L, lx0, lx1, TE, pi32, pf64) -> ly_packed
// pi32: [pw, ph, pox, poy, TW, TX0, TY0, p6, p4]
// pf64: [ptx, pty, pfx, fd, lk, TOP, m0, m1, m2, m3]
// =========================================================================
static void fn_holy_blessing_cone(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *TE = arg_pf64_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int TW = pi[4], TX0 = pi[5], TY0 = pi[6];
    uint32_t p6 = (uint32_t)pi[7], p4 = (uint32_t)pi[8];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double TOP = pf[5], m0 = pf[6], m1 = pf[7], m2 = pf[8], m3 = pf[9];
    if (TW <= 0 || pw <= 0 || ph <= 0) { ret_int(r_ret, -1); return; }

    double ax = ptx + (-24.0) * pfx, bx = ptx + 24.0 * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + TOP), poy);
    int sy1 = std::min((int)std::ceil(pty + 0.5), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) { ret_int(r_ret, -1); return; }

    double p6r = (double)((p6 >> 16) & 255u), p6g = (double)((p6 >> 8) & 255u), p6b = (double)(p6 & 255u);
    uint32_t p6rgb = p6 & 0xFFFFFFu;
    double p4r = (double)(p4 & 255u), p4g = (double)((p4 >> 8) & 255u), p4b = (double)((p4 >> 16) & 255u);
    int ly_min = ph, ly_max = -1;

    for (int sy = sy0; sy <= sy1; ++sy) {
        int ry = sy - poy;
        int row = ry * pw - pox;
        int trow = (sy - TY0) * TW;
        int rmin = pw, rmax = -1;
        for (int sx = sx0; sx <= sx1; ++sx) {
            int i = (trow + (sx - TX0)) * 8;
            double I = TE[i];
            I += (TE[i + 3] * m0) * 0.6;
            I += (TE[i + 4] * m1) * 0.6;
            I += (TE[i + 5] * m2) * 0.6;
            I += (TE[i + 6] * m3) * 0.6;
            I = (I * TE[i + 1]) * TE[i + 2];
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
        if (rmax >= 0) {
            if (rmin < lx0[ry]) lx0[ry] = rmin;
            if (rmax > lx1[ry]) lx1[ry] = rmax;
            if (ry < ly_min) ly_min = ry;
            if (ry > ly_max) ly_max = ry;
        }
    }
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel 83: holy_divine_shield_film(C, pw, ph, pox, poy, ptx, pty, pfx, fd, r, CY, sw, p5, p6, back)
// =========================================================================
static void fn_holy_divine_shield_film(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 15) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int pw = (int)arg_int(args[1]), ph = (int)arg_int(args[2]);
    int pox = (int)arg_int(args[3]), poy = (int)arg_int(args[4]);
    double ptx = arg_float(args[5]), pty = arg_float(args[6]), pfx = arg_float(args[7]), fd = arg_float(args[8]);
    double r = arg_float(args[9]), CY = arg_float(args[10]), sw = arg_float(args[11]);
    uint32_t p5 = (uint32_t)arg_int(args[12]), p6 = (uint32_t)arg_int(args[13]);
    bool back = arg_bool(args[14]);

    double ax = ptx + (-r - 1.0) * pfx, bx = ptx + (r + 1.0) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + CY - r - 1.0), poy);
    int sy1 = std::min((int)std::ceil(pty + CY + r + 1.0), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) return;

    double p5r = (double)((p5 >> 16) & 255u), p5g = (double)((p5 >> 8) & 255u), p5b = (double)(p5 & 255u);
    double p6r = (double)((p6 >> 16) & 255u), p6g = (double)((p6 >> 8) & 255u), p6b = (double)(p6 & 255u);
    uint32_t p5rgb = p5 & 0xFFFFFFu, p6rgb = p6 & 0xFFFFFFu;
    double inv_r = 1.0 / r, inv_r1414 = 1.0 / (r * 1.414);
    double base_a = back ? 0.07 : 0.03;
    double hot_k = back ? 0.06 : 0.2;

    for (int sy = sy0; sy <= sy1; ++sy) {
        int ry = sy - poy;
        int row = ry * pw - pox;
        double y = (double)sy + 0.5 - pty;
        double dy = y - CY;
        double dy2 = dy * dy;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double x = ((double)sx + 0.5 - ptx) * pfx;
            double d = std::sqrt(x * x + dy2) * inv_r;
            if (d >= 1.0) continue;
            double q = (x - dy) * inv_r1414;
            double hot = std::max(0.0, 1.0 - std::fabs(q - sw) / 0.22);
            double d2 = d * d;
            double a = base_a + 0.26 * (d2 * d2 * d2) + hot_k * hot;
            double al = a * fd;
            if (al > 0.004) {
                if (hot > 0.5 && !back) {
                    int32_t emp = (int32_t)((((uint32_t)(int)(al * 255.0) & 255u) << 24) | p6rgb);
                    blend_px_inline(Cbuf, row + sx, p6, p6r, p6g, p6b, al, 1.0 - al, emp);
                } else {
                    int32_t emp = (int32_t)((((uint32_t)(int)(al * 255.0) & 255u) << 24) | p5rgb);
                    blend_px_inline(Cbuf, row + sx, p5, p5r, p5g, p5b, al, 1.0 - al, emp);
                }
            }
        }
    }
}

// =========================================================================
// Kernel 84: weather_shooting_stars_sky(C, L, lx0, lx1, st, pw, ph, pox, poy, ptx, pty, pfx, fd, lk, K2) -> ly_packed
// =========================================================================
static void fn_weather_shooting_stars_sky(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 15) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *st = arg_pf64_const(args[4]);
    int pw = (int)arg_int(args[5]), ph = (int)arg_int(args[6]);
    int pox = (int)arg_int(args[7]), poy = (int)arg_int(args[8]);
    double ptx = arg_float(args[9]), pty = arg_float(args[10]), pfx = arg_float(args[11]), fd = arg_float(args[12]), lk = arg_float(args[13]);
    uint32_t K2 = (uint32_t)arg_int(args[14]);

    double kr = (double)(K2 & 255u), kg = (double)((K2 >> 8) & 255u), kb = (double)((K2 >> 16) & 255u);
    double al70 = 0.7 * fd;
    bool op70 = !(al70 < 1.0);
    int ly_min = ph, ly_max = -1;

    for (int yi = -180; yi <= -1; ++yi) {
        int sy = (int)std::floor(pty + (double)yi + 0.5);
        int ry = sy - poy;
        if (ry < 0 || ry >= ph) continue;
        int row = ry * pw;
        int by_m = (sy & 3) << 2;
        int st_off = (yi + 180) * 320;
        double yf = (double)yi + 0.5 + 110.0;
        int rmin = pw, rmax = -1;
        for (int i = 0; i < 320; ++i) {
            double x = (double)(i - 160) + 0.5;
            double d = std::fabs(yf - (x * -0.32)) / 36.0;
            if (d >= 1.0) continue;
            int sx = (int)std::floor(ptx + x * pfx);
            int rx = sx - pox;
            if (rx < 0 || rx >= pw) continue;
            double k = (1.0 - d) * (1.0 - d);
            double kk = 0.1 * k * lk;
            if (kk > 0.004) {
                add_light_px(Lbuf, row + rx, kr, kg, kb, kk, kk <= 1.0);
                if (rx < rmin) rmin = rx;
                if (rx > rmax) rmax = rx;
            }
            if (st[st_off + i] < 0.05 * k) {
                if (K2 != 0u && (op70 || al70 > BAYER[by_m | (sx & 3)])) Cbuf[row + rx] = (int32_t)K2;
            }
        }
        if (rmax >= 0) {
            if (rmin < lx0[ry]) lx0[ry] = rmin;
            if (rmax > lx1[ry]) lx1[ry] = rmax;
            if (ry < ly_min) ly_min = ry;
            if (ry > ly_max) ly_max = ry;
        }
    }
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel 85: shadow_ring_fast(C, pi32, pf64)
// pi32: [pw, ph, pox, poy, mode, c0, c1, c2]
// pf64: [ptx, pty, pfx, fd, cx, cy, r, w_r, a_val, y_cut, has_y_cut]
// =========================================================================
static void fn_shadow_ring_fast(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 3) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *pi = arg_pi32_const(args[1]);
    const double *pf = arg_pf64_const(args[2]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], mode = pi[4];
    int32_t c0 = pi[5], c1 = pi[6], c2 = pi[7];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double cx = pf[4], cy = pf[5], r = pf[6], w_r = pf[7], a_val = pf[8], y_cut = pf[9];
    bool has_y_cut = pf[10] != 0.0;
    if (r <= 0.0 || !(a_val > 0.0)) return;

    double r0 = std::max(0.0, r - w_r);
    double r02 = r0 > 0.0 ? r0 * r0 : -1.0;
    double r12 = r * r;
    double inv_span = (r != r0) ? (1.0 / (r - r0)) : 1.0;
    double al = a_val * fd;
    bool opaque = !(al < 1.0);

    int py0 = (int)std::floor(cy - r), py1 = (int)std::ceil(cy + r);
    for (int py = py0; py <= py1; ++py) {
        double cy_p = (double)py + 0.5;
        double dy = cy_p - cy;
        double dy2 = dy * dy;
        if (dy2 >= r12) continue;
        int sy = (int)std::floor(pty + (double)py + 0.5);
        int ry = sy - poy;
        if (ry < 0 || ry >= ph) continue;
        int row = ry * pw;
        int by_m = (sy & 3) << 2;
        double xo = std::sqrt(r12 - dy2);
        int px0 = (int)std::floor(cx - xo), px1 = (int)std::ceil(cx + xo);
        for (int px = px0; px <= px1; ++px) {
            double cx_p = (double)px + 0.5;
            double dx = cx_p - cx;
            double d2 = dx * dx + dy2;
            if (d2 >= r12 || d2 < r02) continue;
            int sx = (int)std::floor(ptx + ((double)px + 0.5) * pfx);
            int rx = sx - pox;
            if (rx < 0 || rx >= pw) continue;
            if (mode == 0) {
                if (c0 != 0 && (opaque || al > BAYER[by_m | (sx & 3)])) Cbuf[row + rx] = c0;
            } else {
                double d = std::sqrt(d2);
                if (has_y_cut && cy + (dy / d) * r > y_cut) continue;
                double v = (d - r0) * inv_span;
                int32_t col = (mode == 1) ? (v > 0.6 ? c0 : (v > 0.3 ? c1 : c2)) : (v > 0.5 ? c0 : c1);
                if (col != 0 && (opaque || al > BAYER[by_m | (sx & 3)])) Cbuf[row + rx] = col;
            }
        }
    }
}

// =========================================================================
// Kernel 86: shadow_ring_light(L, lx0, lx1, pi32, pf64) -> ly_packed
// pi32: [pw, ph, pox, poy, col, has_y_cut]
// pf64: [ptx, pty, pfx, lk, cx, cy, R, w_r, k, y_cut]
// =========================================================================
static void fn_shadow_ring_light(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Lbuf = arg_pi32(args[0]);
    int32_t *lx0 = arg_pi32(args[1]);
    int32_t *lx1 = arg_pi32(args[2]);
    const int32_t *pi = arg_pi32_const(args[3]);
    const double *pf = arg_pf64_const(args[4]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    uint32_t col = (uint32_t)pi[4];
    bool has_y_cut = pi[5] != 0;
    double ptx = pf[0], pty = pf[1], pfx = pf[2], lk = pf[3];
    double cx = pf[4], cy = pf[5], R = pf[6], w_r = pf[7], k = pf[8], y_cut = pf[9];
    if (w_r < 1.0 || !(k * lk > 0.004)) { ret_int(r_ret, -1); return; }

    double r0 = std::max(0.0, R - w_r), r1 = R + w_r;
    double r02 = r0 > 0.0 ? r0 * r0 : -1.0;
    double r12 = r1 * r1;
    double inv_w = 1.0 / w_r;
    double cr = (double)(col & 255u), cg = (double)((col >> 8) & 255u), cb = (double)((col >> 16) & 255u);
    double klk = k * lk;

    int py0 = (int)std::floor(cy - r1), py1 = (int)std::ceil(cy + r1);
    int ly_min = ph, ly_max = -1;
    for (int py = py0; py <= py1; ++py) {
        double cy_p = (double)py + 0.5;
        if (has_y_cut && !(cy_p < y_cut)) continue;
        double dy = cy_p - cy;
        double dy2 = dy * dy;
        if (dy2 >= r12) continue;
        int sy = (int)std::floor(pty + (double)py + 0.5);
        int ry = sy - poy;
        if (ry < 0 || ry >= ph) continue;
        int row = ry * pw;
        double xo = std::sqrt(r12 - dy2);
        int px0 = (int)std::floor(cx - xo), px1 = (int)std::ceil(cx + xo);
        int rmin = pw, rmax = -1;
        for (int px = px0; px <= px1; ++px) {
            double dx = (double)px + 0.5 - cx;
            double d2 = dx * dx + dy2;
            if (d2 >= r12 || d2 < r02) continue;
            double d = std::sqrt(d2);
            double f = 1.0 - std::fabs(d - R) * inv_w;
            double kk = f * f * klk;
            if (!(kk > 0.004)) continue;
            int rx = (int)std::floor(ptx + ((double)px + 0.5) * pfx) - pox;
            if (rx < 0 || rx >= pw) continue;
            add_light_px(Lbuf, row + rx, cr, cg, cb, kk, kk <= 1.0);
            if (rx < rmin) rmin = rx;
            if (rx > rmax) rmax = rx;
        }
        if (rmax >= 0) {
            if (rmin < lx0[ry]) lx0[ry] = rmin;
            if (rmax > lx1[ry]) lx1[ry] = rmax;
            if (ry < ly_min) ly_min = ry;
            if (ry > ly_max) ly_max = ry;
        }
    }
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel 87: shadow_unlight_circle(L, pw, ph, pox, poy, ptx, pty, pfx, x0, y0, x1, y1, cx, cy, r2, keep)
// =========================================================================
static void fn_shadow_unlight_circle(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 16) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Lbuf = arg_pi32(args[0]);
    int pw = (int)arg_int(args[1]), ph = (int)arg_int(args[2]);
    int pox = (int)arg_int(args[3]), poy = (int)arg_int(args[4]);
    double ptx = arg_float(args[5]), pty = arg_float(args[6]), pfx = arg_float(args[7]);
    double x0 = arg_float(args[8]), y0 = arg_float(args[9]), x1 = arg_float(args[10]), y1 = arg_float(args[11]);
    double cx = arg_float(args[12]), cy = arg_float(args[13]), r2 = arg_float(args[14]), keep = arg_float(args[15]);

    double ax = ptx + x0 * pfx, bx = ptx + x1 * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + y0), poy);
    int sy1 = std::min((int)std::ceil(pty + y1), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) return;

    for (int sy = sy0; sy <= sy1; ++sy) {
        int ry = sy - poy;
        int row = ry * pw - pox;
        double dy = (double)sy + 0.5 - pty - cy;
        double dy2 = dy * dy;
        if (dy2 >= r2) continue;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double dx = ((double)sx + 0.5 - ptx) * pfx - cx;
            if (dx * dx + dy2 >= r2) continue;
            int idx = row + sx;
            int32_t d = Lbuf[idx];
            if (d == 0) continue;
            if (keep <= 0.0) {
                Lbuf[idx] = 0;
            } else {
                uint32_t du = (uint32_t)d;
                Lbuf[idx] = (int32_t)(0xFF000000u
                    | ((uint32_t)(int)((double)((du >> 16) & 255u) * keep) << 16)
                    | ((uint32_t)(int)((double)((du >> 8) & 255u) * keep) << 8)
                    | (uint32_t)(int)((double)(du & 255u) * keep));
            }
        }
    }
}

// =========================================================================
// Kernel 88: shadow_black_star_op(buf, data_pba, pi32, pf64)
// op=0 build: pi32=[0, R0, n], pf64=[cy, L, rot, short_f, q]
// op=1 draw:  pi32=[1, R0, n, pw, ph, pox, poy, col, rim], pf64=[ptx, pty, pfx, fd, cy, cut_cy, cut_r2]
// op=2 unlight: pi32=[2, R0, n, pw, ph, pox, poy], pf64=[ptx, pty, pfx, cy]
// =========================================================================
static void fn_shadow_black_star_op(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 4) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *buf = arg_pi32(args[0]);
    uint8_t *data = arg_pba(args[1]);
    const int32_t *pi = arg_pi32_const(args[2]);
    const double *pf = arg_pf64_const(args[3]);
    int op = pi[0], R0 = pi[1], n = pi[2];
    constexpr double PI_V = 3.14159265358979323846;

    if (op == 0) {
        double cy = pf[0], L = pf[1], rot = pf[2], short_f = pf[3], q = pf[4];
        double c1 = std::cos(rot), s1 = std::sin(rot);
        double rot2 = rot + PI_V * 0.25;
        double c2 = std::cos(rot2), s2 = std::sin(rot2);
        double L2 = L * short_f;
        double mlim = std::pow(0.5, 1.0 / q);
        auto in_star = [&](double dx, double dy, double Lv, double cv, double sv) -> bool {
            if (Lv <= 0.0) return false;
            double invL = 1.0 / Lv;
            double u = std::fabs(dx * cv + dy * sv) * invL;
            double v = std::fabs(-dx * sv + dy * cv) * invL;
            return u < 1.0 && v < 1.0 && std::min(u, v) <= mlim && std::pow(u, q) + std::pow(v, q) <= 1.0;
        };
        std::memset(data, 0, (size_t)(n * n));
        for (int j = 0; j < n; ++j) {
            double dy = (double)(j - R0) + 0.5;
            int row = j * n;
            for (int i = 0; i < n; ++i) {
                double dx = (double)(i - R0) + 0.5;
                if (in_star(dx, dy, L, c1, s1) || in_star(dx, dy, L2, c2, s2)) data[row + i] = 1;
            }
        }
        for (int a = 0; a < 4; ++a) {
            double ang = rot + (double)a * (PI_V * 0.5);
            double ca = std::cos(ang), sa = std::sin(ang);
            for (double d = 0.0; d < L - 1.0; d += 0.5) {
                int i = (int)std::floor(ca * d) + R0;
                int j = (int)std::floor(sa * d) + R0;
                if (i >= 0 && j >= 0 && i < n && j < n) data[j * n + i] = 1;
            }
        }
        (void)cy;
        return;
    }

    int pw = pi[3], ph = pi[4], pox = pi[5], poy = pi[6];
    double ptx = pf[0], pty = pf[1], pfx = pf[2];

    if (op == 1) {
        int32_t col = pi[7], rim = pi[8];
        double fd = pf[3], cy = pf[4], cut_cy = pf[5], cut_r2 = pf[6];
        bool opaque = !(fd < 1.0);
        for (int j = 0; j < n; ++j) {
            double y = cy + (double)(j - R0) + 0.5;
            int sy = (int)std::floor(pty + std::floor(y) + 0.5);
            int ry = sy - poy;
            if (ry < 0 || ry >= ph) continue;
            int row = ry * pw;
            int by_m = (sy & 3) << 2;
            double dcy = y - cut_cy;
            double dcy2 = dcy * dcy;
            int drow = j * n;
            for (int i = 0; i < n; ++i) {
                int32_t out_c = 0;
                if (data[drow + i] == 1) {
                    out_c = col;
                } else if (rim != 0) {
                    bool nb = (i > 0 && data[drow + i - 1] == 1)
                        || (i + 1 < n && data[drow + i + 1] == 1)
                        || (j > 0 && data[drow - n + i] == 1)
                        || (j + 1 < n && data[drow + n + i] == 1);
                    if (nb) {
                        double x = (double)(i - R0) + 0.5;
                        if (!(cut_r2 > 0.0 && (x * x + dcy2 < cut_r2))) out_c = rim;
                    }
                }
                if (out_c != 0) {
                    double x = (double)(i - R0) + 0.5;
                    int sx = (int)std::floor(ptx + (std::floor(x) + 0.5) * pfx);
                    int rx = sx - pox;
                    if (rx >= 0 && rx < pw && (opaque || fd > BAYER[by_m | (sx & 3)])) buf[row + rx] = out_c;
                }
            }
        }
        return;
    }

    if (op == 2) {
        double cy = pf[3];
        for (int j = 0; j < n; ++j) {
            double y = cy + (double)(j - R0) + 0.5;
            int sy = (int)std::floor(pty + std::floor(y) + 0.5) - poy;
            if (sy < 0 || sy >= ph) continue;
            int row = sy * pw;
            int drow = j * n;
            for (int i = 0; i < n; ++i) {
                if (data[drow + i] == 0) continue;
                double x = (double)(i - R0) + 0.5;
                int sx = (int)std::floor(ptx + (std::floor(x) + 0.5) * pfx) - pox;
                if (sx >= 0 && sx < pw) buf[row + sx] = 0;
            }
        }
    }
}

// =========================================================================
// Kernel 89: pickups_chest_ray(L, lx0, lx1, pi32, pf64) -> ly_packed
// pi32: [pw, ph, pox, poy, c6, c5]
// pf64: [ptx, pty, pfx, lk, ox_r, oy_r, dx_r, dy_r, ln, tw, k, x1_r, y1_r]
// =========================================================================
static void fn_pickups_chest_ray(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Lbuf = arg_pi32(args[0]);
    int32_t *lx0 = arg_pi32(args[1]);
    int32_t *lx1 = arg_pi32(args[2]);
    const int32_t *pi = arg_pi32_const(args[3]);
    const double *pf = arg_pf64_const(args[4]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    uint32_t c6 = (uint32_t)pi[4], c5 = (uint32_t)pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], lk = pf[3];
    double ox_r = pf[4], oy_r = pf[5], dx_r = pf[6], dy_r = pf[7], ln = pf[8], tw = pf[9], k = pf[10], x1_r = pf[11], y1_r = pf[12];

    double lx_a = std::min(ox_r, x1_r) - 8.0, lx_b = std::max(ox_r, x1_r) + 8.0;
    double ly_a = std::min(oy_r, y1_r) - 8.0, ly_b = std::max(oy_r, y1_r) + 8.0;
    double ax = ptx + lx_a * pfx, bx = ptx + lx_b * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + ly_a), poy);
    int sy1 = std::min((int)std::ceil(pty + ly_b), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) { ret_int(r_ret, -1); return; }

    double r6 = (double)(c6 & 255u), g6 = (double)((c6 >> 8) & 255u), b6 = (double)((c6 >> 16) & 255u);
    double r5 = (double)(c5 & 255u), g5 = (double)((c5 >> 8) & 255u), b5 = (double)((c5 >> 16) & 255u);
    double inv_ln = 1.0 / ln;
    double klk = k * 0.55 * lk;
    int ly_min = ph, ly_max = -1;

    for (int sy = sy0; sy <= sy1; ++sy) {
        int ry = sy - poy;
        int row = ry * pw - pox;
        double py = (double)sy + 0.5 - pty;
        double rry = py - oy_r;
        double rry_dy = rry * dy_r, rry_dx = rry * dx_r;
        int rmin = pw, rmax = -1;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double px = ((double)sx + 0.5 - ptx) * pfx;
            double rrx = px - ox_r;
            double d = rrx * dx_r + rry_dy;
            if (d < 0.0 || d > ln) continue;
            double q = std::fabs(rrx * dy_r - rry_dx);
            double hw = 0.6 + d * tw;
            double f = (q < hw) ? (1.0 - 0.35 * (q / hw)) : (0.65 * (1.0 - (q - hw) / 1.6));
            if (f <= 0.0) continue;
            double sm_t = std::clamp((d - 5.0) / 9.0, 0.0, 1.0);
            double sm = sm_t * sm_t * (3.0 - 2.0 * sm_t);
            double kk = klk * f * std::pow(1.0 - d * inv_ln, 1.4) * sm;
            if (!(kk > 0.004)) continue;
            if (q < hw * 0.45) add_light_px(Lbuf, row + sx, r6, g6, b6, kk, kk <= 1.0);
            else add_light_px(Lbuf, row + sx, r5, g5, b5, kk, kk <= 1.0);
            int rx = sx - pox;
            if (rx < rmin) rmin = rx;
            if (rx > rmax) rmax = rx;
        }
        if (rmax >= 0) {
            if (rmin < lx0[ry]) lx0[ry] = rmin;
            if (rmax > lx1[ry]) lx1[ry] = rmax;
            if (ry < ly_min) ly_min = ry;
            if (ry > ly_max) ly_max = ry;
        }
    }
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel 90: scifi_emp_dome(C, PAL, shifts, pi32, pf64)
// pi32: [pw, ph, pox, poy, y_start, y_end, x_start, x_end, F_col, white_c, near_i]
// pf64: [ptx, pty, pfx, fd, r, ry_d, roll]
// =========================================================================
static void fn_scifi_emp_dome(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *PAL = arg_pi32_const(args[1]);
    const int32_t *shifts = arg_pi32_const(args[2]);
    const int32_t *pi = arg_pi32_const(args[3]);
    const double *pf = arg_pf64_const(args[4]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int y_start = pi[4], y_end = pi[5], x_start = pi[6], x_end = pi[7];
    int32_t F_col = pi[8], white_c = pi[9];
    bool near = pi[10] != 0;
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], r = pf[4], ry_d = pf[5], roll = pf[6];

    uint32_t p3 = (uint32_t)PAL[3], p4 = (uint32_t)PAL[4], p5 = (uint32_t)PAL[5], p6 = (uint32_t)PAL[6];
    double inv_r = 1.0 / r, inv_ry = 1.0 / ry_d;
    bool opaque = !(fd < 1.0);
    auto jmod_d = [](double x, double m) -> double { return std::fmod(std::fmod(x, m) + m, m); };

    for (int y = y_start; y <= y_end; ++y) {
        int sy = (int)std::floor(pty + (double)y + 0.5);
        int ry = sy - poy;
        if (ry < 0 || ry >= ph) continue;
        int row = ry * pw;
        int by_m = (sy & 3) << 2;
        int shift = shifts[y - y_start];
        double yd = (y < 0) ? ((double)y + 0.5) : 0.0;
        double yd2 = yd * yd;
        bool line = jmod_d((double)y - roll, 4.0) < 1.0;
        bool band = jmod_d((double)y - roll * 0.5, 22.0) < 4.0;
        uint32_t bcol = (line && band) ? p6 : (line ? p5 : (band ? p4 : p3));
        double bcr = (double)((bcol >> 16) & 255u), bcg = (double)((bcol >> 8) & 255u), bcb = (double)(bcol & 255u);
        uint32_t bcrgb = bcol & 0xFFFFFFu;

        for (int x = x_start; x <= x_end; ++x) {
            double sx_f = (double)(x - shift);
            double x05 = sx_f + 0.5;
            double d = std::sqrt(x05 * x05 + yd2) * inv_r;
            if (d > 1.0) {
                if (near && y < 0 && d < 1.0 + 1.4 * inv_r && ((x + y) & 1) == 0) {
                    int sx = (int)std::floor(ptx + ((double)x + 0.5) * pfx);
                    int rx = sx - pox;
                    if (rx >= 0 && rx < pw && F_col != 0 && (opaque || fd > BAYER[by_m | (sx & 3)])) Cbuf[row + rx] = F_col;
                }
                continue;
            }
            if (y >= 0) {
                double ex = x05 * inv_r, ey = ((double)y + 0.5) * inv_ry;
                double e = std::sqrt(ex * ex + ey * ey);
                if (e > 1.0 || e < 0.92 || (y > 0) != near) continue;
                int sx = (int)std::floor(ptx + ((double)x + 0.5) * pfx);
                int rx = sx - pox;
                if (rx >= 0 && rx < pw && (opaque || fd > BAYER[by_m | (sx & 3)])) Cbuf[row + rx] = (int32_t)(e > 0.97 ? p6 : p4);
                continue;
            }
            if (!near) continue;
            int sx = (int)std::floor(ptx + ((double)x + 0.5) * pfx);
            int rx = sx - pox;
            if (rx < 0 || rx >= pw) continue;
            if (d > 0.965) {
                int32_t c = (shift != 0) ? white_c : ((-(double)y > r * 0.55 && sx_f < 0.0) ? white_c : (int32_t)p6);
                if (opaque || fd > BAYER[by_m | (sx & 3)]) Cbuf[row + rx] = c;
            } else if (d > 0.93) {
                if (opaque || fd > BAYER[by_m | (sx & 3)]) Cbuf[row + rx] = (int32_t)p4;
            } else if (shift != 0) {
                int32_t c = (std::fabs(sx_f) > r * 0.8) ? F_col : (((x & 1) != 0) ? (int32_t)p6 : (int32_t)p5);
                if (c != 0 && (opaque || fd > BAYER[by_m | (sx & 3)])) Cbuf[row + rx] = c;
            } else {
                double d2 = d * d;
                double rim = d2 * d2 * d2;
                double aa = (0.06 + 0.42 * rim + (line ? (0.14 + 0.24 * rim) : 0.0) + (band ? 0.16 : 0.0)) * fd;
                if (aa > 0.004) {
                    int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | bcrgb);
                    blend_px_inline(Cbuf, row + rx, bcol, bcr, bcg, bcb, aa, 1.0 - aa, emp);
                }
            }
        }
    }
}

// =========================================================================
// Kernel 91: transitions_burn_away_tongue(C, PAL, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, h_f, w_f, sway, tt, nn)
// =========================================================================
static void fn_transitions_burn_away_tongue(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 17) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *PAL = arg_pi32_const(args[1]);
    int pw = (int)arg_int(args[2]), ph = (int)arg_int(args[3]);
    int pox = (int)arg_int(args[4]), poy = (int)arg_int(args[5]);
    double ptx = arg_float(args[6]), pty = arg_float(args[7]), pfx = arg_float(args[8]), fd = arg_float(args[9]);
    double x = arg_float(args[10]), y = arg_float(args[11]), h_f = arg_float(args[12]), w_f = arg_float(args[13]);
    double sway = arg_float(args[14]), tt = arg_float(args[15]);
    int64_t nn = arg_int(args[16]);

    constexpr double LW[4] = {1.0, 0.76, 0.54, 0.3};
    constexpr double LH[4] = {1.0, 0.86, 0.68, 0.42};
    constexpr int RI[4] = {2, 4, 6, 8};
    bool opaque = !(fd < 1.0);

    for (int li = 0; li < 4; ++li) {
        double lw = LW[li], lh = LH[li];
        int32_t col = PAL[RI[li]];
        if (col == 0) continue;
        double ht = h_f * lh;
        double inv_ht = 1.0 / std::max(1.0, ht);
        int rmax = (int)std::floor(ht);
        for (int r = 0; r <= rmax; ++r) {
            double rf = (double)r;
            double u = rf * inv_ht;
            double half = w_f * lw * std::pow(1.0 - u, 0.85) * std::min(1.0, (rf + 1.5) / 3.5) + noise1(tt * 9.0 + rf * 0.45, nn) * 0.5;
            if (half < 0.3) continue;
            double cx = x + sway * u * u * lh + noise1(tt * 4.0 + rf * 0.2, nn + 7) * u * 1.1;
            int Y = (int)jround(y - rf);
            int sy = (int)std::floor(pty + (double)Y + 0.5);
            int ry = sy - poy;
            if (ry < 0 || ry >= ph) continue;
            int row = ry * pw;
            int by_m = (sy & 3) << 2;
            int px0 = (int)jround(cx - half), px1 = (int)jround(cx + half);
            for (int cxp = px0; cxp <= px1; ++cxp) {
                int sx = (int)std::floor(ptx + ((double)cxp + 0.5) * pfx);
                int rx = sx - pox;
                if (rx >= 0 && rx < pw && (opaque || fd > BAYER[by_m | (sx & 3)])) Cbuf[row + rx] = col;
            }
        }
    }
}

// =========================================================================
// Kernel 92: ui_crit_starburst(C, Cp, Vx, Vy, pi32, pf64)
// pi32: [pw, ph, pox, poy, n_tips, white_c]
// pf64: [ptx, pty, pfx, fd, cx, cy, R, rot, heat, alpha, SX]
// =========================================================================
static void fn_ui_crit_starburst(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 6) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *Cp = arg_pi32_const(args[1]);
    const double *Vx = arg_pf64_const(args[2]);
    const double *Vy = arg_pf64_const(args[3]);
    const int32_t *pi = arg_pi32_const(args[4]);
    const double *pf = arg_pf64_const(args[5]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], n = pi[4];
    int32_t white_c = pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double cx = pf[4], cy = pf[5], R = pf[6], rot = pf[7], heat = pf[8], alpha = pf[9], SX = pf[10];
    if (R < 2.0 || alpha <= 0.0 || n <= 0) return;

    double Mx = R * 1.15 + 2.0;
    double ax = ptx + (cx - Mx * SX) * pfx, bx = ptx + (cx + Mx * SX) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + cy - Mx), poy);
    int sy1 = std::min((int)std::ceil(pty + cy + Mx), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) return;

    constexpr double PI_V = 3.14159265358979323846;
    constexpr double TAU_V = 6.28318530717958647692;
    int vcnt = n * 2;
    double step = PI_V / (double)n;
    double inv_step = 1.0 / step, inv_SX = 1.0 / SX, tau_div_n = TAU_V / (double)n;
    double n_div_tau = (double)n / TAU_V;
    int32_t ramp6[6] = { white_c, Cp[6], Cp[5], Cp[4], Cp[3], Cp[2] };
    double al_hit = alpha * fd;
    bool opaque_hit = !(al_hit < 1.0);
    bool opaque_ctr = !(fd < 1.0);

    for (int sy = sy0; sy <= sy1; ++sy) {
        int ry = sy - poy;
        int row = ry * pw - pox;
        int by_m = (sy & 3) << 2;
        double y = (double)sy + 0.5 - pty;
        double dy = y - cy;
        double dy2 = dy * dy;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double x = ((double)sx + 0.5 - ptx) * pfx;
            double dx = (x - cx) * inv_SX;
            double d = std::sqrt(dx * dx + dy2);
            if (d < 0.01) {
                if (opaque_ctr || fd > BAYER[by_m | (sx & 3)]) Cbuf[row + sx] = white_c;
                continue;
            }
            double ux = dx / d, uy = dy / d;
            double an_raw = std::atan2(uy, ux) - rot;
            double an_w = an_raw - std::floor(an_raw / TAU_V) * TAU_V;
            int vi = std::min(vcnt - 1, (int)std::floor(an_w * inv_step));
            int vi1 = (vi + 1) % vcnt;
            double x0 = Vx[vi], y0 = Vy[vi], x1 = Vx[vi1], y1 = Vy[vi1];
            double ex = x1 - x0, ey = y1 - y0;
            double den = ux * ey - uy * ex;
            double Lg = (std::fabs(den) < 1e-9) ? std::sqrt(x0 * x0 + y0 * y0) : (x0 * ey - y0 * ex) / den;
            double gap = (Lg - d) * (1.0 + 0.3 * std::fabs(ux));
            if (gap < 0.0) continue;
            double q = d / Lg;
            int32_t out_c;
            if (heat > 0.85) {
                out_c = (gap < 1.0) ? Cp[6] : white_c;
            } else if (gap < 1.0) {
                out_c = Cp[1];
            } else if (gap < 2.2) {
                out_c = (heat > 0.3) ? white_c : Cp[6];
            } else if (gap < 3.4) {
                out_c = (heat > 0.3) ? Cp[6] : Cp[5];
            } else if (gap >= 6.0 && gap < 7.0) {
                out_c = (heat > 0.5) ? white_c : Cp[4];
            } else {
                double an2 = std::atan2(dy, dx) - rot;
                double sp = std::fabs(std::fmod(an2 * n_div_tau + 0.5, 1.0) - 0.5) * tau_div_n * d;
                if (sp < 0.6 && q > 0.25) {
                    out_c = (heat > 0.5) ? white_c : (q > 0.6 ? Cp[5] : Cp[4]);
                } else {
                    int idx = (int)jround((q > 0.72 ? 3.0 : (q > 0.45 ? 4.0 : 5.0)) - heat * 5.0);
                    out_c = (idx <= 0) ? white_c : ramp6[std::min(5, idx)];
                }
            }
            if (out_c != 0 && (opaque_hit || al_hit > BAYER[by_m | (sx & 3)])) Cbuf[row + sx] = out_c;
        }
    }
}

// =========================================================================
// Kernel 93: weather_snow_drift(C, L, lx0, lx1, bank_t, Cc, pi32, pf64) -> ly_packed
// pi32: [pw, ph, pox, poy, bx0, bx1, n_bank, white_c]
// pf64: [ptx, pty, pfx, fd, lk]
// =========================================================================
static void fn_weather_snow_drift(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 8) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *bank_t = arg_pf64_const(args[4]);
    const int32_t *Cc = arg_pi32_const(args[5]);
    const int32_t *pi = arg_pi32_const(args[6]);
    const double *pf = arg_pf64_const(args[7]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int bx0 = pi[4], bx1 = pi[5], n_bank = pi[6];
    int32_t white_c = pi[7];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];

    uint32_t c6 = (uint32_t)Cc[6];
    double r6 = (double)(c6 & 255u), g6 = (double)((c6 >> 8) & 255u), b6 = (double)((c6 >> 16) & 255u);
    double k12 = 0.12 * lk;
    bool u12 = k12 <= 1.0;
    bool opaque = !(fd < 1.0);
    int ly_min = ph, ly_max = -1;

    for (int yi = -7; yi <= 9; ++yi) {
        int sy = (int)std::floor(pty + (double)yi + 0.5);
        int ry = sy - poy;
        if (ry < 0 || ry >= ph) continue;
        int row = ry * pw;
        int by_m = (sy & 3) << 2;
        double yf = (double)yi + 0.5;
        int rmin = pw, rmax = -1;
        for (int xi = bx0; xi < bx1; ++xi) {
            int bi = std::clamp(xi - bx0, 0, n_bank - 1);
            double d = yf - bank_t[bi];
            if (d < 0.0) continue;
            int sx = (int)std::floor(ptx + ((double)xi + 0.5) * pfx);
            int rx = sx - pox;
            if (rx < 0 || rx >= pw) continue;
            int32_t col = (d < 1.0) ? white_c : (d < 2.0 ? Cc[7] : (d < 3.5 ? Cc[6] : (d < 6.0 ? Cc[5] : Cc[4])));
            if (col != 0 && (opaque || fd > BAYER[by_m | (sx & 3)])) Cbuf[row + rx] = col;
            if (d < 1.0 && k12 > 0.004) {
                add_light_px(Lbuf, row + rx, r6, g6, b6, k12, u12);
                if (rx < rmin) rmin = rx;
                if (rx > rmax) rmax = rx;
            }
        }
        if (rmax >= 0) {
            if (rmin < lx0[ry]) lx0[ry] = rmin;
            if (rmax > lx1[ry]) lx1[ry] = rmax;
            if (ry < ly_min) ly_min = ry;
            if (ry > ly_max) ly_max = ry;
        }
    }
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel 94: weather_rain_wet_floor(C, L, lx0, lx1, Cc, px0, px1, py_a, pi32, pf64) -> ly_packed
// pi32: [pw, ph, pox, poy, bx0, bx1, nP]
// pf64: [ptx, pty, pfx, fd, lk]
// =========================================================================
static void fn_weather_rain_wet_floor(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 10) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *Cc = arg_pi32_const(args[4]);
    const double *px0_a = arg_pf64_const(args[5]);
    const double *px1_a = arg_pf64_const(args[6]);
    const double *py_a = arg_pf64_const(args[7]);
    const int32_t *pi = arg_pi32_const(args[8]);
    const double *pf = arg_pf64_const(args[9]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int bx0 = pi[4], bx1 = pi[5], nP = pi[6];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];

    uint32_t c0 = (uint32_t)Cc[0], c5 = (uint32_t)Cc[5];
    double c0r = (double)((c0 >> 16) & 255u), c0g = (double)((c0 >> 8) & 255u), c0b = (double)(c0 & 255u);
    double al55 = 0.55 * fd;
    int32_t emp55 = (int32_t)((((uint32_t)(int)(al55 * 255.0) & 255u) << 24) | (c0 & 0xFFFFFFu));
    double r5 = (double)(c5 & 255u), g5 = (double)((c5 >> 8) & 255u), b5 = (double)((c5 >> 16) & 255u);
    double k08 = 0.08 * lk, k06 = 0.06 * lk;
    bool opaque = !(fd < 1.0);
    int ly_min = ph, ly_max = -1;

    for (int yi = 0; yi <= 9; ++yi) {
        int sy = (int)std::floor(pty + (double)yi + 0.5);
        int ry = sy - poy;
        if (ry < 0 || ry >= ph) continue;
        int row = ry * pw;
        int by_m = (sy & 3) << 2;
        int rmin = pw, rmax = -1;
        for (int xi = bx0; xi < bx1; ++xi) {
            int sx = (int)std::floor(ptx + ((double)xi + 0.5) * pfx);
            int rx = sx - pox;
            if (rx < 0 || rx >= pw) continue;
            if (yi == 0) {
                if (opaque || fd > BAYER[by_m | (sx & 3)]) Cbuf[row + rx] = Cc[4];
                if (k08 > 0.004) {
                    add_light_px(Lbuf, row + rx, r5, g5, b5, k08, k08 <= 1.0);
                    if (rx < rmin) rmin = rx;
                    if (rx > rmax) rmax = rx;
                }
            } else if (yi == 1) {
                if (opaque || fd > BAYER[by_m | (sx & 3)]) Cbuf[row + rx] = Cc[1];
            } else {
                double xf = (double)xi + 0.5;
                int hit = -1;
                for (int pi_i = 0; pi_i < nP; ++pi_i) {
                    if (xf >= px0_a[pi_i] && xf < px1_a[pi_i] && (double)yi == py_a[pi_i]) hit = pi_i;
                }
                if (hit >= 0) {
                    bool edge = xf < px0_a[hit] + 2.0 || xf >= px1_a[hit] - 2.0;
                    if (opaque || fd > BAYER[by_m | (sx & 3)]) Cbuf[row + rx] = edge ? Cc[3] : Cc[4];
                    if (k06 > 0.004) {
                        add_light_px(Lbuf, row + rx, r5, g5, b5, k06, k06 <= 1.0);
                        if (rx < rmin) rmin = rx;
                        if (rx > rmax) rmax = rx;
                    }
                } else if (al55 > 0.004) {
                    blend_px_inline(Cbuf, row + rx, c0, c0r, c0g, c0b, al55, 1.0 - al55, emp55);
                }
            }
        }
        if (rmax >= 0) {
            if (rmin < lx0[ry]) lx0[ry] = rmin;
            if (rmax > lx1[ry]) lx1[ry] = rmax;
            if (ry < ly_min) ly_min = ry;
            if (ry > ly_max) ly_max = ry;
        }
    }
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel 95: weather_cherry_petal(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, len, ang, flip, f0, f1, f2, tip, a)
// =========================================================================
static void fn_weather_cherry_petal(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 19) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int pw = (int)arg_int(args[1]), ph = (int)arg_int(args[2]);
    int pox = (int)arg_int(args[3]), poy = (int)arg_int(args[4]);
    double ptx = arg_float(args[5]), pty = arg_float(args[6]), pfx = arg_float(args[7]), fd = arg_float(args[8]);
    double x = arg_float(args[9]), y = arg_float(args[10]), len = arg_float(args[11]);
    double ang = arg_float(args[12]), flip = arg_float(args[13]);
    int32_t f0 = (int32_t)arg_int(args[14]), f1 = (int32_t)arg_int(args[15]), f2 = (int32_t)arg_int(args[16]), tip = (int32_t)arg_int(args[17]);
    double a = arg_float(args[18]);

    double al = a * fd;
    if (!(al > 0.0)) return;
    double fs = 0.3 + 0.7 * std::fabs(flip);
    double c_ = std::cos(ang), s_ = std::sin(ang);
    double e = len + 1.0;
    double inv_len = 1.0 / len, inv_lenfs = 1.0 / (len * fs);

    double ax = ptx + (x - e) * pfx, bx = ptx + (x + e) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + y - e), poy);
    int sy1 = std::min((int)std::ceil(pty + y + e), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) return;

    bool opaque = al >= 1.0;
    for (int sy = sy0; sy <= sy1; ++sy) {
        int ry = sy - poy;
        int row = ry * pw - pox;
        int by_m = (sy & 3) << 2;
        double dy = (double)sy + 0.5 - pty - y;
        double dy_s = dy * s_, dy_c = dy * c_;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double dx = ((double)sx + 0.5 - ptx) * pfx - x;
            double u = (dx * c_ + dy_s) * inv_len;
            if (u < -1.0 || u > 1.0) continue;
            double v = (-dx * s_ + dy_c) * inv_lenfs;
            double hw = 0.55 * std::sqrt(1.0 - u * u) * (1.0 + 0.35 * u);
            if (std::fabs(v) > hw || (u > 0.7 && std::fabs(v) < 0.12)) continue;
            int32_t col = (u > 0.45 && v < 0.1) ? tip : (u < -0.45 ? f0 : (v < 0.0 ? f2 : f1));
            if (col != 0 && (opaque || al > BAYER[by_m | (sx & 3)])) Cbuf[row + sx] = col;
        }
    }
}

// =========================================================================
// Kernel 96: weather_clouds_cloud(C, L, lx0, lx1, Cc, tone, pfx_a, pfy_a, pfr_a, pi32, pf64) -> ly_packed
// pi32: [pw, ph, pox, poy, x_start, x_end, n_puffs, cloud_i]
// pf64: [ptx, pty, pfx, fd, lk, x1, x2, H, base, layer_alpha, grow, MX, MY]
// =========================================================================
static void fn_weather_clouds_cloud(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 11) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *Cc = arg_pi32_const(args[4]);
    const int32_t *tone = arg_pi32_const(args[5]);
    const double *pfx_a = arg_pf64_const(args[6]);
    const double *pfy_a = arg_pf64_const(args[7]);
    const double *pfr_a = arg_pf64_const(args[8]);
    const int32_t *pi = arg_pi32_const(args[9]);
    const double *pf = arg_pf64_const(args[10]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int x_start = pi[4], x_end = pi[5], n_puffs = pi[6], cloud_i = pi[7];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double x1 = pf[5], x2 = pf[6], H = pf[7], base = pf[8], layer_alpha = pf[9], grow = pf[10], MX = pf[11], MY = pf[12];

    double a = layer_alpha * std::min(1.0, grow * 1.5);
    bool use_px = a >= 1.0;
    double al_b = a * fd;
    bool opaque_px = !(fd < 1.0);
    uint32_t c6 = (uint32_t)Cc[6];
    double r6 = (double)(c6 & 255u), g6 = (double)((c6 >> 8) & 255u), b6 = (double)((c6 >> 16) & 255u);
    int t0 = tone[0], t1 = tone[1], t2 = tone[2], t3 = tone[3];
    int ly_min = ph, ly_max = -1;

    for (int x = x_start; x <= x_end; ++x) {
        int sx = (int)std::floor(ptx + ((double)x + 0.5) * pfx);
        int rx = sx - pox;
        if (rx < 0 || rx >= pw) continue;
        double cx = (double)x + 0.5;
        double top = 1e30, top2 = 1e30;
        for (int pi_i = 0; pi_i < n_puffs; ++pi_i) {
            double dx = cx - pfx_a[pi_i];
            double rr = pfr_a[pi_i];
            double d2 = dx * dx, rr2 = rr * rr;
            if (d2 >= rr2) continue;
            double yy = pfy_a[pi_i] - std::sqrt(rr2 - d2);
            if (yy < top) { top2 = top; top = yy; }
            else if (yy < top2) { top2 = yy; }
        }
        if (top > 1e29) continue;
        double end = std::min(cx - x1, x2 - cx) / H;
        double bot = base + 1.5 + std::sin(cx * 0.21 + (double)cloud_i) * 0.8 - (end < 1.0 ? (1.0 - end) * 4.0 : 0.0);
        if (bot <= top) continue;
        double h = bot - top;
        double inv_h = 1.0 / h;
        int inner = (top2 - top > 2.5 && top2 < bot - 2.0) ? (int)std::floor(top2) : -999;
        double mdx = cx - MX, mdx2 = mdx * mdx;
        int y = (int)std::floor(top);
        while ((double)y < bot) {
            int sy = (int)std::floor(pty + (double)y + 0.5);
            int ry = sy - poy;
            if (ry >= 0 && ry < ph) {
                double d = (double)y + 0.5 - top;
                double v = d * inv_h;
                double th = BAYER[((y & 3) << 2) | (x & 3)] * 0.12;
                double mdy = (double)y - MY;
                double md = std::sqrt(mdx2 + mdy * mdy);
                int ci = (d < 1.0) ? t3 : (v < 0.25 + th ? t2 : (v < 0.62 + th ? t1 : t0));
                if (y == inner) ci = std::max(ci, t2);
                if (bot - (double)y - 0.5 < 1.0 && v > 0.5) ci = std::max(0, t0 - 1);
                if (md < 46.0 && (d < 2.0 || y == inner || v < 0.3)) ci = std::min(7, ci + (md < 24.0 ? 2 : 1));
                uint32_t col = (uint32_t)Cc[ci];
                int idx = ry * pw + rx;
                if (use_px) {
                    if (col != 0u && (opaque_px || fd > BAYER[((sy & 3) << 2) | (sx & 3)])) Cbuf[idx] = (int32_t)col;
                } else if (col != 0u && al_b > 0.004) {
                    int32_t emp = (int32_t)((((uint32_t)(int)(al_b * 255.0) & 255u) << 24) | (col & 0xFFFFFFu));
                    blend_px_inline(Cbuf, idx, col, (double)((col >> 16) & 255u), (double)((col >> 8) & 255u), (double)(col & 255u), al_b, 1.0 - al_b, emp);
                }
                if (d < 1.0 && md < 46.0) {
                    double kk = 0.35 * (1.0 - md / 46.0) * lk;
                    if (kk > 0.004) {
                        add_light_px(Lbuf, idx, r6, g6, b6, kk, kk <= 1.0);
                        if (rx < lx0[ry]) lx0[ry] = rx;
                        if (rx > lx1[ry]) lx1[ry] = rx;
                        if (ry < ly_min) ly_min = ry;
                        if (ry > ly_max) ly_max = ry;
                    }
                }
            }
            ++y;
        }
    }
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel 97: ice_blizzard_vortex_body(C, L, lx0, lx1, col, pi32, pf64) -> ly_packed
// pi32: [pw, ph, pox, poy]
// pf64: [ptx, pty, pfx, fd, lk, ph_t, H]
// =========================================================================
static void fn_ice_blizzard_vortex_body(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *col = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4], ph_t = pf[5], H = pf[6];

    double ax = ptx + (-44.0) * pfx, bx = ptx + 44.0 * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty - H - 6.0), poy);
    int sy1 = std::min((int)std::ceil(pty + 2.0), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) { ret_int(r_ret, -1); return; }

    constexpr double TAU_V = 6.28318530717958647692;
    uint32_t c4 = (uint32_t)col[4], c5 = (uint32_t)col[5], c6 = (uint32_t)col[6];
    double c4r = (double)((c4 >> 16) & 255u), c4g = (double)((c4 >> 8) & 255u), c4b = (double)(c4 & 255u);
    double c5r = (double)((c5 >> 16) & 255u), c5g = (double)((c5 >> 8) & 255u), c5b = (double)(c5 & 255u);
    double c6r = (double)((c6 >> 16) & 255u), c6g = (double)((c6 >> 8) & 255u), c6b = (double)(c6 & 255u);
    double l5r = (double)(c5 & 255u), l5g = (double)((c5 >> 8) & 255u), l5b = (double)((c5 >> 16) & 255u);
    double tau_ph = TAU_V * ph_t, tau_ph2 = TAU_V * ph_t * 2.0;
    double inv_H = 1.0 / H;
    int ly_min = ph, ly_max = -1;

    for (int sy = sy0; sy <= sy1; ++sy) {
        double y = (double)sy + 0.5 - pty;
        double h = -y;
        if (h < 0.0 || h > H + 4.0) continue;
        double k = h * inv_H;
        double R = 4.0 + 28.0 * std::pow(std::clamp(k, 0.0, 1.0), 1.35);
        double inv_R = 1.0 / R;
        double axis = (5.0 * std::sin(tau_ph + h * 0.05) + 1.5 * std::sin(tau_ph2 - h * 0.11)) * k - 2.0 * k;
        double hfade = (k > 0.7 ? std::max(0.0, (1.0 - k) / 0.3) : 1.0) * (h < 4.0 ? h * 0.25 : 1.0);
        double sw_base = -tau_ph2 + h * 0.2;
        double lk_row = 0.16 * (1.0 - k * 0.5) * lk;
        int ry = sy - poy;
        int row = ry * pw - pox;
        int rmin = pw, rmax = -1;

        for (int sx = sx0; sx <= sx1; ++sx) {
            double x = ((double)sx + 0.5 - ptx) * pfx;
            double u = (x - axis) * inv_R;
            if (u * u >= 1.0) continue;
            double au = std::fabs(u);
            double rim = au * au * au;
            double swirl = std::sin(std::asin(u) * 3.0 + sw_base) * 0.5 + 0.5;
            double a = (0.07 + 0.24 * rim + 0.12 * swirl) * std::clamp((1.0 - au) / 0.18, 0.0, 1.0) * hfade;
            if (a < 0.03) continue;
            double al = a * fd;
            if (al > 0.004) {
                if (rim > 0.5) {
                    int32_t emp = (int32_t)((((uint32_t)(int)(al * 255.0) & 255u) << 24) | (c6 & 0xFFFFFFu));
                    blend_px_inline(Cbuf, row + sx, c6, c6r, c6g, c6b, al, 1.0 - al, emp);
                } else if (swirl > 0.6) {
                    int32_t emp = (int32_t)((((uint32_t)(int)(al * 255.0) & 255u) << 24) | (c5 & 0xFFFFFFu));
                    blend_px_inline(Cbuf, row + sx, c5, c5r, c5g, c5b, al, 1.0 - al, emp);
                } else {
                    int32_t emp = (int32_t)((((uint32_t)(int)(al * 255.0) & 255u) << 24) | (c4 & 0xFFFFFFu));
                    blend_px_inline(Cbuf, row + sx, c4, c4r, c4g, c4b, al, 1.0 - al, emp);
                }
            }
            if (rim > 0.3 || swirl > 0.75) {
                double kk = lk_row * std::max(rim, swirl - 0.5);
                if (kk > 0.004) {
                    add_light_px(Lbuf, row + sx, l5r, l5g, l5b, kk, kk <= 1.0);
                    int rx = sx - pox;
                    if (rx < rmin) rmin = rx;
                    if (rx > rmax) rmax = rx;
                }
            }
        }
        if (rmax >= 0) {
            if (rmin < lx0[ry]) lx0[ry] = rmin;
            if (rmax > lx1[ry]) lx1[ry] = rmax;
            if (ry < ly_min) ly_min = ry;
            if (ry > ly_max) ly_max = ry;
        }
    }
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel 98: nature_tornado_bands(C, PAL, cx_a, r_a, y0_a, head_a, span_a, lvl_a, pi32, pf64)
// pi32: [pw, ph, pox, poy, n_bands, back_i]
// pf64: [ptx, pty, pfx, fd, SY]
// =========================================================================
static void fn_nature_tornado_bands(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 10) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *PAL = arg_pi32_const(args[1]);
    const double *cx_a = arg_pf64_const(args[2]);
    const double *r_a = arg_pf64_const(args[3]);
    const double *y0_a = arg_pf64_const(args[4]);
    const double *head_a = arg_pf64_const(args[5]);
    const double *span_a = arg_pf64_const(args[6]);
    const double *lvl_a = arg_pf64_const(args[7]);
    const int32_t *pi = arg_pi32_const(args[8]);
    const double *pf = arg_pf64_const(args[9]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], n_bands = pi[4];
    bool back = pi[5] != 0;
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], SY = pf[4];
    bool opaque = !(fd < 1.0);

    for (int bi = 0; bi < n_bands; ++bi) {
        double cx = cx_a[bi], r = r_a[bi], y0 = y0_a[bi], head = head_a[bi], span = span_a[bi], lvl = lvl_a[bi];
        double ds = 0.5 / std::max(2.0, r);
        double inv_span = 1.0 / span;
        double r_sy = r * SY;
        for (double s = 0.0; s <= span; s += ds) {
            double th = head - s;
            double sn = std::sin(th);
            if ((sn > 0.0) == back) continue;
            double k = s * inv_span;
            double cs = std::cos(th);
            double x = cx + r * cs;
            double y = y0 + r_sy * sn;
            bool lit = cs < 0.2;
            int idx;
            if (lvl < 0.18) idx = 2;
            else if (k < 0.15 && lvl > 0.55) idx = 7;
            else if (k < 0.45) idx = lit ? 6 : 5;
            else idx = lit ? 5 : 4;
            if (back) idx = std::max(1, idx - 2);
            uint32_t col = (uint32_t)PAL[idx];
            if (col == 0u) continue;
            int sx = (int)std::floor(ptx + (std::floor(x) + 0.5) * pfx);
            int sy = (int)std::floor(pty + std::floor(y) + 0.5);
            int rx = sx - pox, ry = sy - poy;
            if (rx < 0 || rx >= pw || ry < 0 || ry >= ph) continue;
            if (k < 0.5) {
                if (opaque || fd > BAYER[((sy & 3) << 2) | (sx & 3)]) Cbuf[ry * pw + rx] = (int32_t)col;
            } else {
                double aa = 2.0 * (1.0 - k) * fd;
                if (aa > 0.004) {
                    int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (col & 0xFFFFFFu));
                    blend_px_inline(Cbuf, ry * pw + rx, col, (double)((col >> 16) & 255u), (double)((col >> 8) & 255u), (double)(col & 255u), aa, 1.0 - aa, emp);
                }
            }
        }
    }
}

// =========================================================================
// Kernel 99: water_fountain_basin_pool(C, L, lx0, lx1, PAL, pi32, pf64) -> ly_packed
// pi32: [pw, ph, pox, poy, mode, half] (mode=0: basin, mode=1: pool)
// pf64: [ptx, pty, pfx, fd, lk, RX, IN, BY, RIM, LEVEL, SY, ph_t]
// =========================================================================
static void fn_water_fountain_basin_pool(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *PAL = arg_pi32_const(args[4]);
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3], mode = pi[4], half = pi[5];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double RX = pf[5], IN = pf[6], BY = pf[7], RIM = pf[8], LEVEL = pf[9], SY = pf[10], ph_t = pf[11];

    if (mode == 0) {
        double cy = BY - RIM;
        double ry_b = RX * SY;
        double ax = ptx + (-RX - 1.0) * pfx, bx = ptx + (RX + 1.0) * pfx;
        int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
        int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
        int sy0 = std::max((int)std::floor(pty + cy - ry_b - 1.0), poy);
        int sy1 = std::min((int)std::ceil(pty + 1.0), poy + ph - 1);
        if (sx0 > sx1 || sy0 > sy1) { ret_int(r_ret, -1); return; }
        auto in_ell = [&](double x, double y, double rx_e) -> bool {
            double dx = x / rx_e, dy = (y - cy) / (rx_e * SY);
            return dx * dx + dy * dy <= 1.0;
        };
        bool opaque = !(fd < 1.0);
        for (int sy = sy0; sy <= sy1; ++sy) {
            int ry = sy - poy;
            int row = ry * pw - pox;
            int by_m = (sy & 3) << 2;
            double y = (double)sy + 0.5 - pty;
            for (int sx = sx0; sx <= sx1; ++sx) {
                double x = ((double)sx + 0.5 - ptx) * pfx;
                int32_t out_c = 0;
                if (in_ell(x, y, RX)) {
                    if (in_ell(x, y, IN)) continue;
                    bool near = y > cy;
                    if (near != (half > 0)) continue;
                    bool outer = !in_ell(x, y - 1.0, RX) || !in_ell(x, y + 1.0, RX) || !in_ell(x - 1.0, y, RX) || !in_ell(x + 1.0, y, RX);
                    bool inner = in_ell(x, y - 1.0, IN) || in_ell(x, y + 1.0, IN) || in_ell(x - 1.0, y, IN) || in_ell(x + 1.0, y, IN);
                    double a = std::atan2((y - cy) / ry_b, x / RX);
                    double lit = -std::cos(a) * 0.65 - std::sin(a) * 0.45;
                    out_c = outer ? PAL[0] : (inner ? (y < cy ? PAL[2] : PAL[1]) : (lit > 0.4 ? PAL[5] : (lit > -0.05 ? PAL[4] : (lit > -0.45 ? PAL[3] : PAL[2]))));
                } else {
                    if (half < 0 || std::fabs(x) >= RX) continue;
                    double dx = x / RX;
                    double top = cy + std::sqrt(1.0 - dx * dx) * ry_b;
                    double base = top + RIM;
                    if (y < top || y > base) continue;
                    double u = std::asin(std::clamp(dx, 0.0, 1.0)) * RX * 0.62;
                    double rrow = y - top;
                    int course = rrow > RIM * 0.5 ? 1 : 0;
                    bool joint = std::fmod(std::fmod((u + 40.0 + (double)course * 4.5) / 9.0, 1.0) + 1.0, 1.0) < 0.1;
                    out_c = (y > base - 1.0 || std::fabs(x) > RX - 1.0 || rrow < 1.0) ? PAL[0]
                        : ((joint || std::fabs(rrow - RIM * 0.5) < 0.5) ? PAL[1]
                        : (dx < -0.4 ? PAL[4] : (dx < 0.3 ? PAL[3] : PAL[2])));
                    if (rrow >= 1.0 && rrow < 2.0 && !joint) out_c = (dx < 0.0) ? PAL[2] : PAL[1];
                }
                if (out_c != 0 && (opaque || fd > BAYER[by_m | (sx & 3)])) Cbuf[row + sx] = out_c;
            }
        }
        ret_int(r_ret, -1);
        return;
    }

    constexpr double TAU_V = 6.28318530717958647692;
    double rx_p = IN, ry_p = rx_p * SY, cy_p = BY - LEVEL, T = ph_t * TAU_V;
    double inv_rx = 1.0 / rx_p, inv_ry = 1.0 / ry_p;
    uint32_t p1 = (uint32_t)PAL[1], p3 = (uint32_t)PAL[3], p5 = (uint32_t)PAL[5];
    double p1r = (double)((p1 >> 16) & 255u), p1g = (double)((p1 >> 8) & 255u), p1b = (double)(p1 & 255u);
    double p3r = (double)((p3 >> 16) & 255u), p3g = (double)((p3 >> 8) & 255u), p3b = (double)(p3 & 255u);
    double al80 = 0.8 * fd, al85 = 0.85 * fd;
    int32_t emp80 = (int32_t)((((uint32_t)(int)(al80 * 255.0) & 255u) << 24) | (p3 & 0xFFFFFFu));
    int32_t emp85 = (int32_t)((((uint32_t)(int)(al85 * 255.0) & 255u) << 24) | (p1 & 0xFFFFFFu));
    double r5 = (double)(p5 & 255u), g5 = (double)((p5 >> 8) & 255u), b5 = (double)((p5 >> 16) & 255u);

    int Y0 = (int)std::floor(cy_p - ry_p), Y1 = (int)std::ceil(cy_p + ry_p);
    int X0 = -(int)std::ceil(rx_p), X1 = (int)rx_p;
    int ly_min = ph, ly_max = -1;
    for (int Y = Y0; Y < Y1; ++Y) {
        double y = (double)Y + 0.5;
        double dy = (y - cy_p) * inv_ry;
        double dy2 = dy * dy;
        if (dy2 > 1.0) continue;
        int ry = (int)std::floor(pty + (double)Y + 0.5) - poy;
        if (ry < 0 || ry >= ph) continue;
        int row = ry * pw;
        bool top_band = dy < -0.55;
        double sin_y = 1.6 * std::sin(y * 0.6 + T);
        double y07 = y * 0.7;
        int rmin = pw, rmax = -1;
        for (int X = X0; X < X1; ++X) {
            double x = (double)X + 0.5;
            double dx = x * inv_rx;
            double d = dx * dx + dy2;
            if (d > 1.0) continue;
            int rx = (int)std::floor(ptx + ((double)X + 0.5) * pfx) - pox;
            if (rx < 0 || rx >= pw) continue;
            if (top_band) {
                if (al80 > 0.004) blend_px_inline(Cbuf, row + rx, p3, p3r, p3g, p3b, al80, 1.0 - al80, emp80);
            } else {
                if (al85 > 0.004) blend_px_inline(Cbuf, row + rx, p1, p1r, p1g, p1b, al85, 1.0 - al85, emp85);
            }
            double u = x * 0.25 + sin_y;
            double w = y07 + 1.6 * std::sin(x * 0.14 - T * 2.0);
            double f = std::max(0.0, 1.0 - std::fabs(std::sin(u) + std::sin(w)) * 2.6) * (1.0 - d);
            if (f > 0.35) {
                double kk = 0.3 * f * lk;
                if (kk > 0.004) {
                    add_light_px(Lbuf, row + rx, r5, g5, b5, kk, kk <= 1.0);
                    if (rx < rmin) rmin = rx;
                    if (rx > rmax) rmax = rx;
                }
            }
        }
        if (rmax >= 0) {
            if (rmin < lx0[ry]) lx0[ry] = rmin;
            if (rmax > lx1[ry]) lx1[ry] = rmax;
            if (ry < ly_min) ly_min = ry;
            if (ry > ly_max) ly_max = ry;
        }
    }
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel 100: lightning_tesla_torus(C, z_f32, nn_f32, St, PAL, pi32, pf64)
// pi32: [op, pw, ph, pox, poy, tw, th, tx0, ty0, m_st]
// pf64: [ptx, pty, pfx, fd, RR, TR, TY, SY, lit0, lit1]
// =========================================================================
static void fn_lightning_tesla_torus(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 7) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *pi = arg_pi32_const(args[5]);
    const double *pf = arg_pf64_const(args[6]);
    int op = pi[0], tw = pi[5], th = pi[6], tx0 = pi[7], ty0 = pi[8];
    double RR = pf[4], TR = pf[5], TY = pf[6], SY = pf[7];
    double sa = SY, ca = std::sqrt(1.0 - SY * SY);

    if (op == 0) {
        float *z = G.pf32_idx(G.ptr_pf32((GDExtensionVariantPtr)args[1]), 0);
        float *nn = G.pf32_idx(G.ptr_pf32((GDExtensionVariantPtr)args[2]), 0);
        int total = tw * th;
        for (int i = 0; i < total; ++i) z[i] = -1e9f;
        constexpr double TAU_V = 6.28318530717958647692;
        for (int i = 0; i < 480; ++i) {
            double phi = ((double)i / 480.0) * TAU_V;
            double cp = std::cos(phi), sp = std::sin(phi);
            for (int j = 0; j < 96; ++j) {
                double psi = ((double)j / 96.0) * TAU_V;
                double cs = std::cos(psi), ss = std::sin(psi);
                double rr = RR + TR * cs;
                double X = rr * cp, Y = TR * ss, Z = rr * sp;
                int px = (int)std::floor(X) - tx0;
                int py = (int)std::floor(TY - Y * ca + Z * sa) - ty0;
                if (px < 0 || py < 0 || px >= tw || py >= th) continue;
                float d = (float)(Z * ca + Y * sa);
                int k = py * tw + px;
                if (d > z[k]) {
                    z[k] = d;
                    nn[k * 3] = (float)(cs * cp);
                    nn[k * 3 + 1] = (float)ss;
                    nn[k * 3 + 2] = (float)(cs * sp);
                }
            }
        }
        return;
    }

    int32_t *Cbuf = arg_pi32(args[0]);
    const float *z = G.pf32_cidx(G.ptr_pf32((GDExtensionVariantPtr)args[1]), 0);
    const float *nn = G.pf32_cidx(G.ptr_pf32((GDExtensionVariantPtr)args[2]), 0);
    const int32_t *St = arg_pi32_const(args[3]);
    const int32_t *PAL = arg_pi32_const(args[4]);
    int pw = pi[1], ph = pi[2], pox = pi[3], poy = pi[4], m = pi[9];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lit0 = pf[8], lit1 = pf[9];

    double kl = std::sqrt(0.55 * 0.55 + 0.75 * 0.75 + 0.45 * 0.45);
    double kx = -0.55 / kl, ky = 0.75 / kl, kz = 0.45 / kl;
    double hy = ky + sa, hz = kz + ca;
    double hl = std::sqrt(kx * kx + hy * hy + hz * hz);
    double hx = kx / hl, hhy = hy / hl, hhz = hz / hl;
    double l0 = std::min(1.0, lit0), l1 = std::min(1.0, lit1);
    uint32_t p4 = (uint32_t)PAL[4], p5 = (uint32_t)PAL[5], p6 = (uint32_t)PAL[6];
    bool opaque = !(fd < 1.0);

    for (int y = 0; y < th; ++y) {
        int wy = y + ty0;
        int sy = (int)std::floor(pty + (double)wy + 0.5);
        int ry = sy - poy;
        if (ry < 0 || ry >= ph) continue;
        int row = ry * pw;
        int by_m = (sy & 3) << 2;
        int zrow = y * tw;
        for (int x = 0; x < tw; ++x) {
            int k = zrow + x;
            if (z[k] < -1e8f) continue;
            int wx_i = x + tx0;
            int sx = (int)std::floor(ptx + ((double)wx_i + 0.5) * pfx);
            int rx = sx - pox;
            if (rx < 0 || rx >= pw) continue;
            double nx = (double)nn[k * 3], ny = (double)nn[k * 3 + 1], nz = (double)nn[k * 3 + 2];
            double dif = std::max(0.0, nx * kx + ny * ky + nz * kz);
            double spec = std::pow(std::max(0.0, nx * hx + ny * hhy + nz * hhz), 28.0);
            double wx = (double)wx_i + 0.5;
            double inner = (nx * wx < 0.0 && std::fabs(wx) < RR) ? 0.75 : 1.0;
            uint32_t c;
            if (spec > 0.55) {
                c = (uint32_t)St[m - 1];
            } else {
                int si = std::clamp((int)std::floor((0.12 + 0.8 * dif * inner + spec) * ((double)m - 1.01)), 0, m - 2);
                c = (uint32_t)St[si];
            }
            for (int ei = 0; ei < 2; ++ei) {
                double sgn = (ei == 0) ? -1.0 : 1.0;
                double lv = (ei == 0) ? l0 : l1;
                double rr = std::max(0.0, sgn * nx * 0.85 + ny * 0.25 + nz * 0.45) * lv;
                if (rr > 0.88) c = p6;
                else if (rr > 0.62) c = (uint32_t)color_mix(c, p5, 0.6);
                else if (rr > 0.38) c = (uint32_t)color_mix(c, p4, 0.3);
            }
            bool below = (y + 1 < th) && (z[(y + 1) * tw + x] > -1e8f);
            if (!below && ny < 0.3) c = (uint32_t)St[0];
            if (c != 0u && (opaque || fd > BAYER[by_m | (sx & 3)])) Cbuf[row + rx] = (int32_t)c;
        }
    }
}

// =========================================================================
// Kernel 101: weather_shooting_stars_table(tb_f64, S)
// =========================================================================
static void fn_weather_shooting_stars_table(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 2) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    double *tb = arg_pf64(args[0]);
    int64_t S = arg_int(args[1]);
    int n = 0;
    for (int yi = -180; yi < 0; ++yi) {
        for (int i = 0; i < 320; ++i) {
            tb[n++] = h4(i, yi, S, 5);
        }
    }
}

// =========================================================================
// Kernel 102: holy_pillar_fan(C, L, lx0, lx1, s_ca, s_ta, s_fr, s_sp, s_b, s_pd, pi32, pf64) -> ly_packed
// pi32: [pw, ph, pox, poy, sn, y_start, y_end, pulse_on, p4, p6, white_c]
// pf64: [ptx, pty, pfx, fd, lk, PY, lift, w_scale]
// =========================================================================
static void fn_holy_pillar_fan(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 12) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int32_t *Lbuf = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const double *s_ca = arg_pf64_const(args[4]);
    const double *s_ta = arg_pf64_const(args[5]);
    const double *s_fr = arg_pf64_const(args[6]);
    const double *s_sp = arg_pf64_const(args[7]);
    const double *s_b = arg_pf64_const(args[8]);
    const double *s_pd = arg_pf64_const(args[9]);
    const int32_t *pi = arg_pi32_const(args[10]);
    const double *pf = arg_pf64_const(args[11]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int sn = pi[4], y_start = pi[5], y_end = pi[6];
    bool pulse_on = pi[7] != 0;
    uint32_t p4 = (uint32_t)pi[8], p6 = (uint32_t)pi[9];
    int32_t white_c = pi[10];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4];
    double PY = pf[5], lift = pf[6], w_scale = pf[7];

    double p6_16 = (double)((p6 >> 16) & 255u), p6_8 = (double)((p6 >> 8) & 255u), p6_0 = (double)(p6 & 255u);
    uint32_t p6_rgb = p6 & 0xFFFFFFu;
    double p4r = (double)(p4 & 255u), p4g = (double)((p4 >> 8) & 255u), p4b = (double)((p4 >> 16) & 255u);
    int sx0_i = (int)std::floor(ptx + (-96.0 + 0.5) * pfx);
    int step_x = pfx > 0.0 ? 1 : -1;
    int ly_min = ph, ly_max = -1;
    float row_b[192];
    uint8_t core_b[192];

    for (int y = y_start; y < y_end; ++y) {
        double dy = PY - ((double)y + 0.5);
        std::memset(row_b, 0, sizeof(row_b));
        std::memset(core_b, 0, sizeof(core_b));
        bool any = false;
        int i_lo = 192, i_hi = -1;
        for (int si = 0; si < sn; ++si) {
            double ca = s_ca[si];
            double d = dy / ca;
            double front = s_fr[si];
            if (d < lift || d < front - 6.0) continue;
            double xc = s_ta[si] * dy;
            double hw = ((1.4 + d * s_sp[si]) * w_scale) * 0.5 / ca;
            double sf1 = std::clamp((d - (front - 6.0)) * 0.1, 0.0, 1.0);
            double sf2 = std::clamp((d - lift) / 6.0, 0.0, 1.0);
            double soft = (sf1 * sf1 * (3.0 - 2.0 * sf1)) * (sf2 * sf2 * (3.0 - 2.0 * sf2));
            double pl = 1.0;
            if (pulse_on) {
                double du = (d - s_pd[si]) / 12.0;
                pl = 1.0 + 0.9 * std::exp(-(du * du));
            }
            double I0 = s_b[si] * pl * soft;
            int x0_i = std::max(-96, (int)std::floor(xc - hw));
            int x1_i = std::min(95, (int)std::ceil(xc + hw));
            double inv_hw = 1.0 / hw;
            for (int x = x0_i; x <= x1_i; ++x) {
                double v = ((double)x + 0.5 - xc) * inv_hw;
                double v2 = v * v;
                if (v2 >= 1.0) continue;
                int i = x + 96;
                row_b[i] += (float)(I0 * std::pow(1.0 - v2, 1.3));
                if (i < i_lo) i_lo = i;
                if (i > i_hi) i_hi = i;
                any = true;
            }
            int ci = (int)std::floor(xc) + 96;
            if (ci >= 0 && ci < 192) {
                int cv = (int)std::min(255.0, I0 * 200.0);
                if (cv > (int)core_b[ci]) core_b[ci] = (uint8_t)cv;
                if (ci < i_lo) i_lo = ci;
                if (ci > i_hi) i_hi = ci;
            }
        }
        if (!any) continue;
        int sy = (int)std::floor(pty + (double)y + 0.5);
        int ry = sy - poy;
        if (ry < 0 || ry >= ph) continue;
        int rbase = ry * pw;
        int by_m = (sy & 3) << 2;
        int rmin = pw, rmax = -1;
        for (int i = i_lo; i <= i_hi; ++i) {
            double Iv = (double)row_b[i];
            if (Iv < 0.02) continue;
            int sx = sx0_i + i * step_x;
            int rx = sx - pox;
            if (rx < 0 || rx >= pw) continue;
            int idx = rbase + rx;
            double ba = std::min(0.6, Iv * 0.38) * fd;
            if (ba > 0.004) {
                int32_t emp = (int32_t)((((uint32_t)(int)(ba * 255.0) & 255u) << 24) | p6_rgb);
                blend_px_inline(Cbuf, idx, p6, p6_16, p6_8, p6_0, ba, 1.0 - ba, emp);
            }
            double kv = std::min(0.9, Iv * 0.32) * lk;
            if (kv > 0.004) {
                add_light_px(Lbuf, idx, p4r, p4g, p4b, kv, kv <= 1.0);
                if (rx < rmin) rmin = rx;
                if (rx > rmax) rmax = rx;
            }
            int cv2 = (int)core_b[i];
            if (cv2 != 0) {
                double al = std::min(1.0, (double)cv2 / 180.0) * fd;
                if (al >= 1.0 || al > BAYER[by_m | (sx & 3)]) Cbuf[idx] = cv2 > 150 ? white_c : (int32_t)p6;
            }
        }
        if (rmax >= 0) {
            if (rmin < lx0[ry]) lx0[ry] = rmin;
            if (rmax > lx1[ry]) lx1[ry] = rmax;
            if (ry < ly_min) ly_min = ry;
            if (ry > ly_max) ly_max = ry;
        }
    }
    ret_int(r_ret, ly_min <= ly_max ? ((int64_t)ly_min | ((int64_t)ly_max << 16)) : -1);
}

// =========================================================================
// Kernel 103: explosions_cartoon_pow_burst(C, PAL, rad, pi32, pf64)
// pi32: [pw, ph, pox, poy, sx_i, sy_i, MM, INK]
// pf64: [ptx, pty, pfx, fd, outer, rot]
// =========================================================================
static void fn_explosions_cartoon_pow_burst(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *PAL = arg_pi32_const(args[1]);
    const double *rad = arg_pf64_const(args[2]);
    const int32_t *pi = arg_pi32_const(args[3]);
    const double *pf = arg_pf64_const(args[4]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int sx_i = pi[4], sy_i = pi[5], MM = pi[6];
    int32_t INK = pi[7];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], outer = pf[4], rot = pf[5];

    double ax = ptx + ((double)sx_i - outer - 4.0) * pfx, bx = ptx + ((double)sx_i + outer + 4.0) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + (double)sy_i - outer - 4.0), poy);
    int sy1 = std::min((int)std::ceil(pty + (double)sy_i + outer + 4.0), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) return;

    constexpr double TAU_V = 6.28318530717958647692;
    double inv_tau = 1.0 / TAU_V, inv_082 = 1.0 / 0.82;
    double o66 = outer * 0.66, o66_2 = o66 + 2.0, o44 = outer * 0.44, o25 = outer * 0.25, o_lim = outer + 2.5;
    int32_t p3 = PAL[3], p4 = PAL[4], p5 = PAL[5];
    bool opaque = !(fd < 1.0);

    for (int sy = sy0; sy <= sy1; ++sy) {
        int ry = sy - poy;
        int row = ry * pw - pox;
        int by_m = (sy & 3) << 2;
        double y = (double)sy + 0.5 - pty;
        double dy = (y - (double)sy_i) * inv_082;
        double dy2 = dy * dy;
        int fy = (int)std::floor(y);
        bool fy_even = (fy % 2) == 0;
        for (int sx = sx0; sx <= sx1; ++sx) {
            double x = ((double)sx + 0.5 - ptx) * pfx;
            double dx = x - (double)sx_i;
            double d = std::sqrt(dx * dx + dy2);
            double ang = (std::atan2(dy, dx) - rot) * inv_tau;
            double ang_p = ang - std::floor(ang);
            double u = ang_p * (double)MM;
            int idx = ((int)std::floor(u)) % MM;
            double f = u - std::floor(u);
            double r = rad[idx] + (rad[(idx + 1) % MM] - rad[idx]) * f;
            double e = d / r;
            if (e > o_lim) continue;
            int32_t col;
            if (e > outer) col = INK;
            else if (e > o66_2) {
                if (dx * 0.6 + dy * 0.8 > o25 && fy_even && (((int)std::floor(x) + fy * 2) % 4) == 0) col = p4;
                else col = p5;
            } else if (e > o66) col = INK;
            else col = (e > o44) ? p3 : p4;
            if (col != 0 && (opaque || fd > BAYER[by_m | (sx & 3)])) Cbuf[row + sx] = col;
        }
    }
}

// =========================================================================
// Kernel 104: lightning_strike_dark(C, pw, ph, pox, poy, ptx, pty, pfx, fd, W_f, dark, night_c)
// =========================================================================
static void fn_lightning_strike_dark(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 12) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    int pw = (int)arg_int(args[1]), ph = (int)arg_int(args[2]);
    int pox = (int)arg_int(args[3]), poy = (int)arg_int(args[4]);
    double ptx = arg_float(args[5]), pty = arg_float(args[6]), pfx = arg_float(args[7]), fd = arg_float(args[8]);
    double W_f = arg_float(args[9]), dark = arg_float(args[10]);
    uint32_t night = (uint32_t)arg_int(args[11]);

    int wi = (int)W_f;
    double inv_W = 1.0 / W_f, inv_132 = 1.0 / 132.0;
    double nr = (double)((night >> 16) & 255u), ng = (double)((night >> 8) & 255u), nb = (double)(night & 255u);
    uint32_t nrgb = night & 0xFFFFFFu;

    for (int y = -228; y < 36; ++y) {
        double yn = ((double)y + 96.0) * inv_132;
        double yn2 = yn * yn;
        if (yn2 >= 1.0) continue;
        int ry = (int)std::floor(pty + (double)y + 0.5) - poy;
        if (ry < 0 || ry >= ph) continue;
        int row = ry * pw;
        for (int x = -wi; x < wi; ++x) {
            double xn = (double)x * inv_W;
            double d = std::sqrt(xn * xn + yn2);
            if (d >= 1.0) continue;
            double sm_t = std::clamp((d - 0.55) / 0.45, 0.0, 1.0);
            double a = dark * (1.0 - sm_t * sm_t * (3.0 - 2.0 * sm_t));
            if (!(a > 0.01)) continue;
            double al = a * fd;
            if (!(al > 0.004)) continue;
            int rx = (int)std::floor(ptx + ((double)x + 0.5) * pfx) - pox;
            if (rx < 0 || rx >= pw) continue;
            int32_t emp = (int32_t)((((uint32_t)(int)(al * 255.0) & 255u) << 24) | nrgb);
            blend_px_inline(Cbuf, row + rx, night, nr, ng, nb, al, 1.0 - al, emp);
        }
    }
}

// =========================================================================
// Kernel 105: critters_grid_draw(C, gc, ga, pi32, pf64)
// pi32: [pw, ph, pox, poy, gw, gh, X, Y]
// pf64: [ptx, pty, pfx, fd, fade]
// =========================================================================
static void fn_critters_grid_draw(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 5) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *gc = arg_pi32_const(args[1]);
    const float *ga = G.pf32_cidx(G.ptr_pf32((GDExtensionVariantPtr)args[2]), 0);
    const int32_t *pi = arg_pi32_const(args[3]);
    const double *pf = arg_pf64_const(args[4]);

    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int gw = pi[4], gh = pi[5], X = pi[6], Y = pi[7];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], fade = pf[4];
    double dot_al = fade * fd;
    bool dot_op = !(dot_al < 1.0);

    for (int y = 0; y < gh; ++y) {
        int sy = (int)std::floor(pty + (double)(Y + y) + 0.5);
        int ry = sy - poy;
        if (ry < 0 || ry >= ph) continue;
        int row = ry * pw;
        int by_m = (sy & 3) << 2;
        int grow = y * gw;
        for (int x = 0; x < gw; ++x) {
            int i = grow + x;
            int32_t cc = gc[i];
            if (cc == 0) continue;
            int sx = (int)std::floor(ptx + ((double)(X + x) + 0.5) * pfx);
            int rx = sx - pox;
            if (rx < 0 || rx >= pw) continue;
            double al = (double)ga[i];
            if (al >= 0.999) {
                if (fade > 0.0 && (dot_op || dot_al > BAYER[by_m | (sx & 3)])) Cbuf[row + rx] = cc;
            } else {
                double aa = al * fade * fd;
                if (aa > 0.004) {
                    uint32_t cu = (uint32_t)cc;
                    int32_t emp = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (cu & 0xFFFFFFu));
                    blend_px_inline(Cbuf, row + rx, cu, (double)((cu >> 16) & 255u), (double)((cu >> 8) & 255u), (double)(cu & 255u), aa, 1.0 - aa, emp);
                }
            }
        }
    }
}

// =========================================================================
// Kernel 106: critters_grid_outline_depths(gc, ga, gtag, gdd, pi32, al)
// pi32: [op, gw, gh, arg0, arg1, arg2]
// op=0: depths(dmax=arg0) into gdd
// op=1: outline const(col=arg0, al)
// op=2: outline ny-split(c_pos=arg0 if ny>0 else c_neg=arg1, al)
// =========================================================================
static void fn_critters_grid_outline_depths(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 6) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *gc = arg_pi32(args[0]);
    float *ga = G.pf32_idx(G.ptr_pf32((GDExtensionVariantPtr)args[1]), 0);
    uint8_t *gtag = arg_pba(args[2]);
    uint8_t *gdd = arg_pba(args[3]);
    const int32_t *pi = arg_pi32_const(args[4]);
    float al = (float)arg_float(args[5]);
    int op = pi[0], w = pi[1], h = pi[2];
    int total = w * h;

    if (op == 0) {
        int dmax = pi[3];
        std::memset(gdd, 0, (size_t)total);
        static std::vector<int> q;
        q.clear();
        q.reserve((size_t)total);
        for (int i = 0; i < total; ++i) {
            if (gc[i] == 0) continue;
            int x = i % w, y = i / w;
            if (x == 0 || y == 0 || x == w - 1 || y == h - 1 || gc[i - 1] == 0 || gc[i + 1] == 0 || gc[i - w] == 0 || gc[i + w] == 0) {
                gdd[i] = 1;
                q.push_back(i);
            }
        }
        size_t k = 0;
        while (k < q.size()) {
            int i = q[k++];
            int v = gdd[i];
            if (v >= dmax) continue;
            int nb[4] = { i - 1, i + 1, i - w, i + w };
            for (int nbi = 0; nbi < 4; ++nbi) {
                int j = nb[nbi];
                if (j >= 0 && j < total && gc[j] != 0 && gdd[j] == 0) {
                    gdd[j] = (uint8_t)(v + 1);
                    q.push_back(j);
                }
            }
        }
        for (int i = 0; i < total; ++i) {
            if (gc[i] != 0 && gdd[i] == 0) gdd[i] = (uint8_t)dmax;
        }
        return;
    }

    static std::vector<int32_t> src;
    src.assign(gc, gc + total);
    int32_t c0 = pi[3], c1 = pi[4];
    for (int y = 0; y < h; ++y) {
        int row = y * w;
        for (int x = 0; x < w; ++x) {
            int i = row + x;
            if (src[i] != 0) continue;
            bool l = x > 0 && src[i - 1] != 0;
            bool r = x < w - 1 && src[i + 1] != 0;
            bool u = y > 0 && src[i - w] != 0;
            bool dn = y < h - 1 && src[i + w] != 0;
            if (!(l || r || u || dn)) continue;
            int32_t cc = (op == 1) ? c0 : (((u ? 1 : 0) - (dn ? 1 : 0)) > 0 ? c0 : c1);
            if (cc != 0) {
                gc[i] = cc;
                ga[i] = al;
                gtag[i] = 255;
            }
        }
    }
}

// =========================================================================
// Kernel 107: critters_tongue(C, heat, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, h_f, w_f, sx_f, t, D, n_f, only)
// =========================================================================
static void fn_critters_tongue(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 19) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *heat = arg_pi32_const(args[1]);
    int pw = (int)arg_int(args[2]), ph = (int)arg_int(args[3]);
    int pox = (int)arg_int(args[4]), poy = (int)arg_int(args[5]);
    double ptx = arg_float(args[6]), pty = arg_float(args[7]), pfx = arg_float(args[8]), fd = arg_float(args[9]);
    double x = arg_float(args[10]), y = arg_float(args[11]), h_f = arg_float(args[12]), w_f = arg_float(args[13]);
    double sx_f = arg_float(args[14]), t = arg_float(args[15]), D = arg_float(args[16]), n_f = arg_float(args[17]);
    int only = (int)arg_int(args[18]);
    if (h_f < 1.0) return;

    double F1 = std::max(1.0, jround(9.0 * D));
    double F2 = std::max(1.0, jround(4.0 * D));
    int iF1 = (int)F1, iF2 = (int)F2;
    int64_t s1 = (int64_t)n_f, s2 = (int64_t)(n_f + 7.0);
    auto lnoise = [&](double F, int iF, double off, int64_t sd) -> double {
        double xv = (t / D) * F + off;
        int ix = (int)std::floor(xv);
        double fx = xv - (double)ix;
        double ux = fx * fx * (3.0 - 2.0 * fx);
        int x0 = ((ix % iF) + iF) % iF;
        int x1 = (x0 + 1) % iF;
        double a0 = h3(x0, 0, sd), b0 = h3(x1, 0, sd);
        double a1 = h3(x0, 1, sd), b1 = h3(x1, 1, sd);
        double ab = a0 + (b0 - a0) * ux;
        double cd = a1 + (b1 - a1) * ux;
        return (ab + (cd - ab) * 0.5) * 2.0 - 1.0;
    };

    constexpr double LW[4] = {1.0, 0.76, 0.54, 0.3};
    constexpr double LH[4] = {1.0, 0.86, 0.68, 0.42};
    constexpr int RI[4] = {6, 4, 2, 0};
    bool opaque = !(fd < 1.0);

    for (int li = 0; li < 4; ++li) {
        if (only >= 0 && li != only) continue;
        double lw = LW[li], lh = LH[li];
        int32_t col = heat[RI[li]];
        if (col == 0) continue;
        double H = h_f * lh;
        double inv_H = 1.0 / std::max(1.0, H);
        int rmax = (int)std::floor(H);
        for (int r = 0; r <= rmax; ++r) {
            double rf = (double)r;
            double u = rf * inv_H;
            double half = w_f * lw * std::pow(1.0 - u, 0.85) * std::min(1.0, (rf + 1.5) / 3.5) + lnoise(F1, iF1, rf * 0.45, s1) * 0.5;
            if (half < 0.3) continue;
            double cx = x + sx_f * u * u * lh + lnoise(F2, iF2, rf * 0.2, s2) * u * 1.1;
            int Y = (int)jround(y - rf);
            int sy = (int)std::floor(pty + (double)Y + 0.5);
            int ry = sy - poy;
            if (ry < 0 || ry >= ph) continue;
            int row = ry * pw;
            int by_m = (sy & 3) << 2;
            int px0 = (int)jround(cx - half), px1 = (int)jround(cx + half);
            for (int px = px0; px <= px1; ++px) {
                int sx = (int)std::floor(ptx + ((double)px + 0.5) * pfx);
                int rx = sx - pox;
                if (rx >= 0 && rx < pw && (opaque || fd > BAYER[by_m | (sx & 3)])) Cbuf[row + rx] = col;
            }
        }
    }
}

// =========================================================================
// Kernel 108: shadow_void_orb_tables(vx, vy, venv, vhot, vph0, vfil0, vdash0, n, pf64) -> cnt
// pf64: [VR, GAP, Y, ARMS, K]
// =========================================================================
static void fn_shadow_void_orb_tables(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 9) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    double *vx = arg_pf64(args[0]);
    double *vy = arg_pf64(args[1]);
    double *venv = arg_pf64(args[2]);
    double *vhot = arg_pf64(args[3]);
    double *vph0 = arg_pf64(args[4]);
    double *vfil0 = arg_pf64(args[5]);
    double *vdash0 = arg_pf64(args[6]);
    int n = (int)arg_int(args[7]);
    const double *pf = arg_pf64_const(args[8]);
    double VR = pf[0], GAP = pf[1], Y = pf[2], ARMS = pf[3], K = pf[4];

    auto smooth_s = [](double a, double b, double x) -> double {
        double t = std::clamp((x - a) / (b - a), 0.0, 1.0);
        return t * t * (3.0 - 2.0 * t);
    };
    auto fbm3 = [](double x, double y, int64_t seed) -> double {
        double s = noise2(x, y, seed) * 0.5;
        x *= 2.03; y *= 2.03;
        s += noise2(x, y, seed + 101) * 0.25;
        x *= 2.03; y *= 2.03;
        s += noise2(x, y, seed + 202) * 0.125;
        return s / 0.875;
    };

    int cnt = 0;
    for (int j = 0; j < n; ++j) {
        double y = (double)j - VR + 0.5;
        double y2 = y * y;
        for (int i = 0; i < n; ++i) {
            double x = (double)i - VR + 0.5;
            double d = std::sqrt(x * x + y2);
            if (d < GAP || d > VR) continue;
            double a = std::atan2(y, x);
            double l = std::log(std::max(1.0, d));
            double nz = fbm3(std::cos(a) * 2.5 + l * 2.4, std::sin(a) * 2.5 + l * 2.4, 17);
            vx[cnt] = x;
            vy[cnt] = Y + y;
            venv[cnt] = smooth_s(VR, VR * 0.42, d) * smooth_s(GAP, GAP + 4.0, d);
            vhot[cnt] = 1.0 - smooth_s(GAP, GAP + 16.0, d);
            vph0[cnt] = ARMS * a + K * l + nz * 2.6;
            vfil0[cnt] = 12.0 * a + 28.0 * l + nz * 1.6;
            vdash0[cnt] = 9.0 * l * 2.2 + 2.2 * a;
            ++cnt;
        }
    }
    ret_int(r_ret, cnt);
}

// =========================================================================
// Kernel 109: water_waterfall_rock_map(id_out, lit_out, lumps_f, n_lumps, w, pf64)
// pf64: [hgt, x0, y0, Lx, Ly, Lz, S]
// =========================================================================
static void fn_water_waterfall_rock_map(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 6) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *id_out = arg_pi32(args[0]);
    double *lit_out = arg_pf64(args[1]);
    const double *lumps = arg_pf64_const(args[2]);
    int n_lumps = (int)arg_int(args[3]), w = (int)arg_int(args[4]);
    const double *pf = arg_pf64_const(args[5]);
    int hgt = (int)pf[0];
    double x0 = pf[1], y0 = pf[2], Lx = pf[3], Ly = pf[4], Lz = pf[5];
    int64_t seed = (int64_t)(pf[6] + 70.0);

    for (int j = 0; j < hgt; ++j) {
        double y = y0 + (double)j + 0.5;
        int row = j * w;
        for (int i = 0; i < w; ++i) {
            double x = x0 + (double)i + 0.5;
            int best = -1;
            double z = -1e9, l = 0.0;
            for (int k = 0; k < n_lumps; ++k) {
                const double *lp = lumps + k * 4;
                double nx = (x - lp[0]) / lp[2];
                double ny = (y - lp[1]) / lp[3];
                double r2 = nx * nx + ny * ny;
                if (r2 >= 1.0) continue;
                double nz = std::sqrt(1.0 - r2);
                double depth = nz * lp[3] + (k == 5 ? -6.0 : (k == 2 ? -3.0 : (k > 2 ? -1.0 : 0.0)));
                if (depth > z) {
                    z = depth;
                    best = k;
                    l = nx * Lx + ny * Ly + nz * Lz;
                }
            }
            id_out[row + i] = best;
            lit_out[row + i] = l + 0.2 * noise2(x * 0.32, y * 0.32, seed);
        }
    }
}

// =========================================================================
// Kernel 110: scifi_force_field_shell(xs, ys, Xs, Ys, Zs, lons, lats, qs, rs, e4s, rims, ffs, sils, flags, side, pf64) -> cnt
// pf64: [R, CA, SA, G, KY]
// =========================================================================
static void fn_scifi_force_field_shell(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 16) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *xs = arg_pi32(args[0]);
    int32_t *ys = arg_pi32(args[1]);
    double *Xs = arg_pf64(args[2]);
    double *Ys = arg_pf64(args[3]);
    double *Zs = arg_pf64(args[4]);
    double *lons = arg_pf64(args[5]);
    double *lats = arg_pf64(args[6]);
    int32_t *qs = arg_pi32(args[7]);
    int32_t *rs = arg_pi32(args[8]);
    double *e4s = arg_pf64(args[9]);
    double *rims = arg_pf64(args[10]);
    double *ffs = arg_pf64(args[11]);
    double *sils = arg_pf64(args[12]);
    uint8_t *flags = arg_pba(args[13]);
    int side = (int)arg_int(args[14]);
    const double *pf = arg_pf64_const(args[15]);
    double R = pf[0], CA = pf[1], SA = pf[2], G_val = pf[3], KY = pf[4];

    constexpr double S3 = 1.7320508075688772;
    constexpr double PI_V = 3.14159265358979323846;
    double inv_R = 1.0 / R;
    int N = (int)std::ceil(R) + 1;
    int W = 2 * N + 1;
    int y_max = (int)std::ceil(R * SA) + 1;
    int H_grid = y_max + N + 2;
    constexpr int32_t EMPTY_ID = 0x7FFFFFFF;
    static std::vector<int32_t> id_grid;
    id_grid.assign((size_t)(W * H_grid), EMPTY_ID);

    double s_f = (double)side;
    int cnt = 0;
    for (int y = -N; y <= y_max; ++y) {
        double vy = -((double)y + 0.5) * inv_R;
        double vy2 = vy * vy;
        for (int x = -N; x <= N; ++x) {
            double u = ((double)x + 0.5) * inv_R;
            double qv = u * u + vy2;
            if (qv > 1.0) continue;
            double vz = std::sqrt(1.0 - qv);
            double Y = vy * CA + s_f * vz * SA;
            double Z = -vy * SA + s_f * vz * CA;
            if (Y < 0.0) continue;
            double lon = std::atan2(u, Z);
            double lat = std::asin(std::min(1.0, Y));
            double gx = lon * G_val, gy = lat * G_val * KY;
            double fq = (S3 / 3.0) * gx - gy / 3.0;
            double fr = (2.0 / 3.0) * gy;
            double fs = -fq - fr;
            int cq = (int)jround(fq), cr = (int)jround(fr), cs = (int)jround(fs);
            double dq = std::fabs((double)cq - fq), dr = std::fabs((double)cr - fr), ds = std::fabs((double)cs - fs);
            if (dq > dr && dq > ds) cq = -cr - cs;
            else if (dr > ds) cr = -cq - cs;
            double hx = S3 * ((double)cq + (double)cr * 0.5);
            double hy = 1.5 * (double)cr;
            double dx = gx - hx, dy = gy - hy;
            double ax = std::fabs(dx);
            double e = std::max(ax, std::max(std::fabs(ax * 0.5 + (dy * S3) * 0.5), std::fabs(ax * 0.5 - (dy * S3) * 0.5))) / (S3 * 0.5);
            int k = (int)jround((std::atan2(dy, dx) - PI_V / 6.0) / (PI_V / 3.0));
            double ca_k = PI_V / 6.0 + (double)k * (PI_V / 3.0);
            double dcx = dx - std::cos(ca_k), dcy = dy - std::sin(ca_k);
            double corner = std::sqrt(dcx * dcx + dcy * dcy);
            int32_t eid = cq * 1000 + cr;
            double rm = 1.0 - vz;
            double e2 = e * e;
            xs[cnt] = x;
            ys[cnt] = y;
            Xs[cnt] = u;
            Ys[cnt] = Y;
            Zs[cnt] = Z;
            lons[cnt] = lon;
            lats[cnt] = lat;
            qs[cnt] = cq;
            rs[cnt] = cr;
            e4s[cnt] = e2 * e2;
            rims[cnt] = rm;
            ffs[cnt] = rm * rm;
            sils[cnt] = (1.0 - std::sqrt(qv)) * R;
            flags[cnt] = (corner < 0.32) ? 4 : 0;
            id_grid[(y + N) * W + (x + N)] = eid;
            ++cnt;
        }
    }
    for (int i = 0; i < cnt; ++i) {
        int gx = xs[i] + N, gy = ys[i] + N;
        int32_t eid = qs[i] * 1000 + rs[i];
        int32_t rr = (gx + 1 < W) ? id_grid[gy * W + gx + 1] : EMPTY_ID;
        int32_t dd = (gy + 1 < H_grid) ? id_grid[(gy + 1) * W + gx] : EMPTY_ID;
        int32_t ll = (gx > 0) ? id_grid[gy * W + gx - 1] : EMPTY_ID;
        int32_t uu = (gy > 0) ? id_grid[(gy - 1) * W + gx] : EMPTY_ID;
        bool seam = (rr != EMPTY_ID && rr != eid) || (dd != EMPTY_ID && dd != eid);
        bool bevel = !seam && ((ll != EMPTY_ID && ll != eid) || (uu != EMPTY_ID && uu != eid));
        uint8_t fl = flags[i];
        if (seam) fl |= 1;
        if (bevel) fl |= 2;
        flags[i] = fl;
    }
    ret_int(r_ret, cnt);
}

// =========================================================================
// Kernel 111: transitions_glint(C, pi32, pf64)
// pi32: [pw, ph, pox, poy, c1, c2, white_c]
// pf64: [ptx, pty, pfx, fd, x, y, L, ang, a]
// =========================================================================
static void fn_transitions_glint(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 3) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *Cbuf = arg_pi32(args[0]);
    const int32_t *pi = arg_pi32_const(args[1]);
    const double *pf = arg_pf64_const(args[2]);
    int pw = pi[0], ph = pi[1], pox = pi[2], poy = pi[3];
    int32_t c1 = pi[4], c2 = pi[5], white_c = pi[6];
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3];
    double x = pf[4], y = pf[5], L = pf[6], ang = pf[7], a = pf[8];
    if (L < 0.8 || a <= 0.0) return;

    constexpr double TAU_V = 6.28318530717958647692;
    for (int i = 0; i < 8; ++i) {
        bool diag = (i & 1) == 1;
        double an = ang + ((double)i * TAU_V) / 8.0;
        double ln = diag ? (L * 0.42) : L;
        double ca = std::cos(an), sa = std::sin(an);
        for (double d = 0.0; d <= ln; d += 0.5) {
            double u = d / ln;
            int32_t c = diag ? (u < 0.5 ? c1 : c2) : (u < 0.3 ? white_c : (u < 0.65 ? c1 : c2));
            double px = x + ca * d, py = y + sa * d;
            double da = a * (u < 0.7 ? 1.0 : (1.0 - (u - 0.7) / 0.35));
            put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, px, py, c, da);
            if (!diag && u < 0.22 && L > 4.0) {
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, px - sa, py + ca, c1, a);
                put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, px + sa, py - ca, c1, a);
            }
        }
    }
    put_px_unrot(Cbuf, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, white_c, a);
}

// =========================================================================
// Kernel 112: fbm_pts(out_v, xs, ys, n, seed, octaves)
// =========================================================================
static void fn_fbm_pts(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 6) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    double *out_v = arg_pf64(args[0]);
    const double *xs = arg_pf64_const(args[1]);
    const double *ys = arg_pf64_const(args[2]);
    int n = (int)arg_int(args[3]);
    int64_t seed = arg_int(args[4]);
    int octaves = (int)arg_int(args[5]);
    for (int i = 0; i < n; ++i) {
        double x = xs[i], y = ys[i];
        double s = 0.0, a = 0.5, norm = 0.0;
        for (int o = 0; o < octaves; ++o) {
            s += noise2(x, y, seed + (int64_t)o * 101) * a;
            norm += a;
            x *= 2.03;
            y *= 2.03;
            a *= 0.5;
        }
        out_v[i] = s / norm;
    }
}

// =========================================================================
// Kernel 113: sim_particles_update(k, x, y, vx, vy, life, mx, col, sz, sd, delay, flag, state_i32, pf64)
// state_i32 IN/OUT: [n, cap, rng_s_u32]
// pf64: [t_new, dt, g_val]
// =========================================================================
static inline double sp_rng_next(uint32_t &s) {
    s += 0x6d2b79f5u;
    uint32_t t = (s ^ (s >> 15)) * (s | 1u);
    t ^= t + (t ^ (t >> 7)) * (t | 61u);
    return (double)(t ^ (t >> 14)) / 4294967296.0;
}

static inline double sp_rng_range(uint32_t &s, double a, double b) {
    return a + (b - a) * sp_rng_next(s);
}

static void fn_sim_particles_update(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 14) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *state = arg_pi32(args[12]);
    int n = state[0];
    int cap = state[1];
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
    uint32_t rs = (uint32_t)state[2];
    const double *pf = arg_pf64_const(args[13]);
    double t = pf[0], dt = pf[1], g_val = pf[2];
    constexpr double GRAVITY = 950.0;

    int n_cur = n;
    bool any_dead = false;
    for (int i = n - 1; i >= 0; --i) {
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
                    continue;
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
}

// =========================================================================
// Kernel 114: sim_particles_draw(C, L, lx0, lx1, k, x, y, vx, vy, life, mx, col, sz, sd, delay, flag, sparks_i32, fire_i32, smoke_i32, hot_i32, pi32, pf64) -> span
// pi32: [n, pw, ph, pox, poy, layer_mode, fire_order, haze_col, n_sparks, n_fire, n_smoke, white_c]
// pf64: [ptx, pty, pfx, fd, lk, t_cur]
// =========================================================================
static inline int32_t sp_color_scale(uint32_t c, double k) {
    uint32_t rr = (uint32_t)(int)std::min(255.0, (double)(c & 255u) * k) & 255u;
    uint32_t gg = (uint32_t)(int)std::min(255.0, (double)((c >> 8) & 255u) * k) & 255u;
    uint32_t bb = (uint32_t)(int)std::min(255.0, (double)((c >> 16) & 255u) * k) & 255u;
    return (int32_t)(0xFF000000u | (bb << 16) | (gg << 8) | rr);
}

static inline void sp_blend_unrot(int32_t *C, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double fd, double x, double y, int32_t col, double a) {
    double al = a * fd;
    if (col == 0 || !(al > 0.004)) return;
    int rx = (int)std::floor(ptx + (std::floor(x) + 0.5) * pfx) - pox;
    int ry = (int)std::floor(pty + std::floor(y) + 0.5) - poy;
    if (rx < 0 || ry < 0 || rx >= pw || ry >= ph) return;
    uint32_t cu = (uint32_t)col;
    int32_t empty_px = (int32_t)((((uint32_t)(int)(al * 255.0) & 255u) << 24) | (cu & 0xFFFFFFu));
    blend_px_inline(C, ry * pw + rx, cu, (double)((cu >> 16) & 255u), (double)((cu >> 8) & 255u), (double)(cu & 255u), al, 1.0 - al, empty_px);
}

static inline void sp_disc_unrot(int32_t *C, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double fd, double cx, double cy, double r, int32_t col, double a) {
    if (r < 0.5) {
        sp_blend_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, cx, cy, col, a);
        return;
    }
    double aa = a * fd;
    if (col == 0 || !(aa > 0.004)) return;
    double rr = r * r;
    double scx = ptx + cx * pfx;
    double ax = ptx + (cx - r) * pfx;
    double bx = ptx + (cx + r) * pfx;
    int sx0 = std::max((int)std::floor(std::min(ax, bx)), pox);
    int sx1 = std::min((int)std::ceil(std::max(ax, bx)), pox + pw - 1);
    int sy0 = std::max((int)std::floor(pty + cy - r), poy);
    int sy1 = std::min((int)std::ceil(pty + cy + r), poy + ph - 1);
    if (sx0 > sx1 || sy0 > sy1) return;
    uint32_t cu = (uint32_t)col;
    int32_t empty_px = (int32_t)((((uint32_t)(int)(aa * 255.0) & 255u) << 24) | (cu & 0xFFFFFFu));
    double sr = (double)((cu >> 16) & 255u);
    double sg = (double)((cu >> 8) & 255u);
    double sb = (double)(cu & 255u);
    double oma = 1.0 - aa;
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
            if (dx * dx + dy2 > rr) continue;
            blend_px_inline(C, row + sx, cu, sr, sg, sb, aa, oma, empty_px);
        }
    }
}

static inline void sp_circle_unrot(int32_t *C, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double fd, double cx, double cy, double r, int32_t col, double a) {
    if (r < 0.6) {
        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, cx, cy, col, a);
        return;
    }
    if (col == 0) return;
    double al = a * fd;
    double rr = r * r;
    double scx = ptx + cx * pfx;
    double ax = ptx + (cx - r) * pfx;
    double bx = ptx + (cx + r) * pfx;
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
        if (opaque) {
            for (int sx = ex0; sx <= ex1; ++sx) {
                double dx = ((double)sx + 0.5 - ptx) * pfx - cx;
                if (dx * dx + dy2 <= rr) C[row + sx] = col;
            }
        } else {
            int by = (sy & 3) << 2;
            for (int sx = ex0; sx <= ex1; ++sx) {
                double dx = ((double)sx + 0.5 - ptx) * pfx - cx;
                if (dx * dx + dy2 <= rr && al > BAYER[by | (sx & 3)]) C[row + sx] = col;
            }
        }
    }
}

static inline void sp_line_unrot(int32_t *C, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double fd, double x0, double y0, double x1, double y1, int32_t col, double a) {
    if (col == 0) return;
    double al = a * fd;
    int sx = (int)std::floor(ptx + (std::floor(x0) + 0.5) * pfx);
    int sy = (int)std::floor(pty + std::floor(y0) + 0.5);
    int ex = (int)std::floor(ptx + (std::floor(x1) + 0.5) * pfx);
    int ey = (int)std::floor(pty + std::floor(y1) + 0.5);
    int dx = std::abs(ex - sx);
    int dy = -std::abs(ey - sy);
    int stepx = sx < ex ? 1 : -1;
    int stepy = sy < ey ? 1 : -1;
    int err = dx + dy;
    if (!(al < 1.0)) {
        for (;;) {
            int px0 = sx - pox, py0 = sy - poy;
            if (px0 >= 0 && py0 >= 0 && px0 < pw && py0 < ph) C[py0 * pw + px0] = col;
            if (sx == ex && sy == ey) break;
            int e2 = 2 * err;
            if (e2 >= dy) { err += dy; sx += stepx; }
            if (e2 <= dx) { err += dx; sy += stepy; }
        }
    } else {
        for (;;) {
            if (al > BAYER[((sy & 3) << 2) | (sx & 3)]) {
                int px0 = sx - pox, py0 = sy - poy;
                if (px0 >= 0 && py0 >= 0 && px0 < pw && py0 < ph) C[py0 * pw + px0] = col;
            }
            if (sx == ex && sy == ey) break;
            int e2 = 2 * err;
            if (e2 >= dy) { err += dy; sx += stepx; }
            if (e2 <= dx) { err += dx; sy += stepy; }
        }
    }
}

static inline void sp_glow_unrot(int32_t *L, int32_t *lx0, int32_t *lx1, int pw, int ph, int pox, int poy, double ptx, double pty, double pfx, double lk, double x, double y, double r, int32_t col, double k, int &ly_min, int &ly_max) {
    double kfk = k * lk;
    if (r < 1.0 || !(k > 0.004) || !(kfk > 0.004)) return;
    double cx = ptx + x * pfx;
    double cy = pty + y;
    double d_lim = std::min(1.0, 1.0 - std::sqrt(0.004 / kfk) + 1e-5);
    double r_lim = r * d_lim;
    int x0 = std::max((int)std::floor(cx - r_lim), pox);
    int x1 = std::min((int)std::ceil(cx + r_lim), pox + pw - 1);
    int y0 = std::max((int)std::floor(cy - r_lim), poy);
    int y1 = std::min((int)std::ceil(cy + r_lim), poy + ph - 1);
    if (x0 > x1 || y0 > y1) return;
    uint32_t cu = (uint32_t)col;
    double cr = (double)(cu & 255u);
    double cg = (double)((cu >> 8) & 255u);
    double cb = (double)((cu >> 16) & 255u);
    double r_lim2 = r_lim * r_lim;
    double d_lim2 = d_lim * d_lim;
    double inv_r = 1.0 / r;
    bool unit_k = kfk <= 1.0;
    for (int py = y0; py <= y1; ++py) {
        double dy = (double)py + 0.5 - cy;
        double dy2 = dy * dy;
        if (dy2 >= r_lim2) continue;
        double hw = std::sqrt(r_lim2 - dy2);
        int ex0 = std::max(x0, (int)std::floor(cx - hw - 1.0));
        int ex1 = std::min(x1, (int)std::ceil(cx + hw + 1.0));
        double dyn = dy * inv_r;
        double dyn2 = dyn * dyn;
        int ry = py - poy;
        int row = ry * pw - pox;
        int rmin = pw, rmax = -1;
        for (int px = ex0; px <= ex1; ++px) {
            double dxn = ((double)px + 0.5 - cx) * inv_r;
            double d2 = dxn * dxn + dyn2;
            if (d2 >= d_lim2) continue;
            double f = 1.0 - std::sqrt(d2);
            double kk = (f * f * k) * lk;
            if (!(kk > 0.004)) continue;
            add_light_px(L, row + px, cr, cg, cb, kk, unit_k);
            int rx = px - pox;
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

static inline int32_t sp_ramp_at(const int32_t *r, int n, double t) {
    int idx = (int)std::floor(t * (double)n);
    if (idx < 0) idx = 0;
    else if (idx >= n) idx = n - 1;
    return r[idx];
}

static void fn_sim_particles_draw(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr r_ret, GDExtensionCallError *err) {
    if (argc < 22) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    const int32_t *pi = arg_pi32_const(args[20]);
    int n = pi[0], pw = pi[1], ph = pi[2], pox = pi[3], poy = pi[4];
    int layer_mode = pi[5], fire_order = pi[6];
    int32_t haze_col = pi[7];
    int n_sparks = pi[8], n_fire = pi[9], n_smoke = pi[10];
    int32_t white_c = pi[11];
    if (n <= 0 || pw <= 0 || ph <= 0) { ret_int(r_ret, -1); return; }

    int32_t *C = arg_pi32(args[0]);
    int32_t *L = arg_pi32(args[1]);
    int32_t *lx0 = arg_pi32(args[2]);
    int32_t *lx1 = arg_pi32(args[3]);
    const int32_t *ka = arg_pi32_const(args[4]);
    const double *xa = arg_pf64_const(args[5]);
    const double *ya = arg_pf64_const(args[6]);
    const double *vxa = arg_pf64_const(args[7]);
    const double *vya = arg_pf64_const(args[8]);
    const double *lifea = arg_pf64_const(args[9]);
    const double *maxa = arg_pf64_const(args[10]);
    const int32_t *cola = arg_pi32_const(args[11]);
    const double *sza = arg_pf64_const(args[12]);
    const double *sda = arg_pf64_const(args[13]);
    const double *delaya = arg_pf64_const(args[14]);
    const int32_t *flaga = arg_pi32_const(args[15]);
    const int32_t *sparks = arg_pi32_const(args[16]);
    const int32_t *fire_r = arg_pi32_const(args[17]);
    const int32_t *smoke_r = arg_pi32_const(args[18]);
    const int32_t *hot_r = arg_pi32_const(args[19]);
    const double *pf = arg_pf64_const(args[21]);
    double ptx = pf[0], pty = pf[1], pfx = pf[2], fd = pf[3], lk = pf[4], t_cur = pf[5];

    int ly_min = ph, ly_max = -1;

    auto draw_fire = [&](int i) {
        double k = lifea[i] / maxa[i];
        double x = xa[i], y = ya[i];
        double age = 1.0 - k;
        double heat = std::min(0.999, std::pow(age, 0.62) + std::fmod(sda[i], 1.0) * 0.1);
        int idx = std::min(n_fire - 2, (int)std::floor(heat * (double)(n_fire - 1)));
        if (idx < 0) idx = 0;
        double r = sza[i] * (0.55 + 0.45 * std::min(1.0, age * 7.0)) * (1.0 - age * 0.55);
        int32_t c = fire_r[idx];
        if (idx >= n_fire - 2) {
            sp_disc_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, r, c, std::min(1.0, k * 3.0) * 0.85);
        } else {
            int off = (fire_order == 1 && idx <= 2) ? 3 : 2;
            sp_circle_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, r, fire_r[std::min(n_fire - 1, idx + off)], 1.0);
            sp_circle_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x - r * 0.16, y - r * 0.22, r * 0.78, c, 1.0);
            if (r > 1.6) sp_circle_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y - r * 0.9, r * 0.42, c, 1.0);
            if (idx <= 3 && r > 1.8) sp_circle_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x - r * 0.28, y - r * 0.34, r * 0.36, fire_r[std::max(0, idx - 1)], 1.0);
            if (idx < 6) sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, r * 2.4 + 2.0, c, 0.18 * k, ly_min, ly_max);
        }
    };

    auto draw_non_fire = [&](int i) {
        int32_t pk = ka[i];
        double k = lifea[i] / maxa[i];
        double x = xa[i], y = ya[i];
        int32_t col = cola[i];
        double sz = sza[i];
        switch (pk) {
            case 0: { // SPARK
                double vx = vxa[i], vy = vya[i];
                double sp = std::sqrt(vx * vx + vy * vy);
                if (sp == 0.0) sp = 1.0;
                double ux = vx / sp, uy = vy / sp;
                int32_t head = k > 0.6 ? sparks[0] : (k > 0.3 ? sparks[std::min(1, n_sparks - 1)] : sparks[std::min(2, n_sparks - 1)]);
                double length = std::min(9.0, 1.0 + sp * 0.022);
                sp_line_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x - ux * length, y - uy * length, x - ux * length * 0.4, y - uy * length * 0.4, k > 0.5 ? head : sparks[n_sparks - 1], 1.0);
                sp_line_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x - ux * length * 0.45, y - uy * length * 0.45, x, y, head, 1.0);
                sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 3.0, head, 0.45 * k, ly_min, ly_max);
                break;
            }
            case 1: { // MOTE
                double vx = vxa[i], vy = vya[i];
                double sp = std::sqrt(vx * vx + vy * vy);
                if (sp == 0.0) sp = 1.0;
                double ux = vx / sp, uy = vy / sp;
                double length = std::min(16.0, 0.5 + sp * 0.026) * sz;
                double a = (k < 0.35) ? (k / 0.35) : 1.0;
                sp_line_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x - ux * length, y - uy * length, x - ux * length * 0.35, y - uy * length * 0.35, sp_color_scale((uint32_t)col, 0.55), a);
                sp_line_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x - ux * length * 0.4, y - uy * length * 0.4, x, y, col, a);
                sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 2.5 + sz, col, 0.4 * k, ly_min, ly_max);
                break;
            }
            case 2: { // STREAK
                double vx = vxa[i], vy = vya[i];
                double sp = std::sqrt(vx * vx + vy * vy);
                if (sp == 0.0) sp = 1.0;
                double ux = vx / sp, uy = vy / sp;
                double Llen = std::clamp(sp / 30.0, 1.0, 7.0);
                int32_t sc = sp_color_scale((uint32_t)col, 0.6);
                for (double d = Llen; d >= 0.0; d -= 0.5) {
                    int32_t dc = (d < 1.0) ? white_c : (d < Llen * 0.5 ? col : sc);
                    double da = (d < Llen * 0.5) ? 1.0 : (1.2 - d / Llen);
                    put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x - ux * d, y - uy * d, dc, da);
                }
                sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 4.0, col, 0.4, ly_min, ly_max);
                break;
            }
            case 3: { // FLAKE
                double a = std::min(1.0, k * 3.0);
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, col, a);
                if (sz > 1.3) {
                    int32_t sc = sp_color_scale((uint32_t)col, 0.8);
                    double a8 = a * 0.8;
                    put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x + 1.0, y, sc, a8);
                    put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x - 1.0, y, sc, a8);
                    put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y + 1.0, sc, a8);
                    put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y - 1.0, sc, a8);
                }
                break;
            }
            case 4: { // VAPOUR
                double r = sz * (0.6 + (1.0 - k) * 0.9);
                sp_disc_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, r, col, std::pow(k, 1.3) * 0.45);
                if (haze_col != 0) sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, r * 1.8, haze_col, 0.16 * k, ly_min, ly_max);
                break;
            }
            case 5: { // DUST
                sp_disc_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, sz * (0.6 + (1.0 - k) * 0.9), col, std::pow(k, 1.3) * 0.7);
                break;
            }
            case 8: { // SMOKE
                double age = 1.0 - k;
                bool big = (flaga[i] & 2) != 0;
                double r = sz * (0.65 + std::min(1.0, age * 2.5) * 0.45 + age * (big ? 0.5 : 0.4));
                double a = std::min(1.0, age * 12.0) * std::min(1.0, k * 2.4) * (big ? 0.7 : 0.58);
                int32_t c = (col != 0) ? color_mix((uint32_t)col, (uint32_t)sp_ramp_at(smoke_r, n_smoke, age), age) : sp_ramp_at(smoke_r, n_smoke, age * 1.05);
                sp_disc_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, r, c, a * 0.45);
                sp_disc_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x + r * 0.05, y + r * 0.06, r * 0.74, c, a * 0.62);
                if (age < 0.5) sp_disc_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x - r * 0.22, y - r * 0.3, r * 0.5, color_mix((uint32_t)c, (uint32_t)white_c, 0.12), a * 0.4 * (1.0 - age * 2.0));
                break;
            }
            case 10: { // BRAND
                sp_circle_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, 1.6, hot_r[3], 1.0);
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, std::sin(t_cur * 40.0 + sda[i]) > 0.0 ? hot_r[0] : hot_r[1], 1.0);
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x + 1.0, y, hot_r[1], 1.0);
                sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 7.0, hot_r[2], 0.45, ly_min, ly_max);
                break;
            }
            case 11: { // GRIT
                if (k > 0.25 || k * 4.0 > 0.5) {
                    put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, col, 1.0);
                    if (sz >= 2.0) {
                        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x + 1.0, y, col, 1.0);
                        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y + 1.0, sp_color_scale((uint32_t)col, 0.8), 1.0);
                        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x + 1.0, y + 1.0, sp_color_scale((uint32_t)col, 0.7), 1.0);
                    }
                }
                break;
            }
            case 7: { // EMBER
                int32_t c = k > 0.6 ? sparks[0] : (k > 0.3 ? sparks[std::min(1, n_sparks - 1)] : sparks[std::min(2, n_sparks - 1)]);
                if (k < 0.25 && std::sin(t_cur * 40.0 + sda[i]) < 0.0) break;
                put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, c, 1.0);
                if (sz > 1.5) put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y + 1.0, sparks[n_sparks - 1], 1.0);
                sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 3.0 + sz, c, 0.35 * k, ly_min, ly_max);
                break;
            }
            default: { // STAR
                double sd = sda[i];
                double tw = 0.6 + 0.4 * std::sin(t_cur * (8.0 + std::fmod(sd, 5.0)) + sd);
                if (sz < 1.0) {
                    if (tw * k > 0.25) put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, x, y, tw > 0.8 ? white_c : col, 1.0);
                    sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 3.0, col, 0.4 * k * tw, ly_min, ly_max);
                } else {
                    double arm = sz * tw * std::min(1.0, k * 3.0);
                    int an = (int)jround(arm);
                    if (an >= 1) {
                        double X = std::floor(x), Y = std::floor(y);
                        int32_t tip = sp_color_scale((uint32_t)col, 0.75);
                        for (int d = 1; d <= an; ++d) {
                            int32_t cc = ((double)d > (double)an * 0.6) ? tip : col;
                            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X + d, Y, cc, 1.0);
                            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X - d, Y, cc, 1.0);
                            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X, Y + d, cc, 1.0);
                            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X, Y - d, cc, 1.0);
                        }
                        if (an >= 3) {
                            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X + 1.0, Y + 1.0, col, 1.0);
                            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X + 1.0, Y - 1.0, col, 1.0);
                            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X - 1.0, Y + 1.0, col, 1.0);
                            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X - 1.0, Y - 1.0, col, 1.0);
                        }
                        if (an >= 6) {
                            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X + 2.0, Y + 2.0, tip, 1.0);
                            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X + 2.0, Y - 2.0, tip, 1.0);
                            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X - 2.0, Y + 2.0, tip, 1.0);
                            put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X - 2.0, Y - 2.0, tip, 1.0);
                        }
                        put_px_unrot(C, pw, ph, pox, poy, ptx, pty, pfx, fd, X, Y, white_c, 1.0);
                        sp_glow_unrot(L, lx0, lx1, pw, ph, pox, poy, ptx, pty, pfx, lk, x, y, 4.0 + (double)an * 2.0, col, 0.5 * k * tw, ly_min, ly_max);
                    }
                }
                break;
            }
        }
    };

    auto match_layer = [&](int i) -> bool {
        if (layer_mode == 0) return true;
        int32_t pk = ka[i];
        bool behind = (pk == 4 || pk == 5 || pk == 8) || ((flaga[i] & 4) != 0);
        return (layer_mode == 1) ? behind : !behind;
    };

    if (fire_order == 0) {
        for (int i = 0; i < n; ++i) {
            if (delaya[i] > 0.0 || !match_layer(i)) continue;
            if (ka[i] == 9) draw_fire(i);
            else draw_non_fire(i);
        }
    } else if (fire_order == 2) {
        for (int i = 0; i < n; ++i) {
            if (ka[i] == 9 || delaya[i] > 0.0 || !match_layer(i)) continue;
            draw_non_fire(i);
        }
    } else if (fire_order == 3) {
        for (int i = 0; i < n; ++i) {
            if (ka[i] == 11 || delaya[i] > 0.0 || !match_layer(i)) continue;
            if (ka[i] == 9) draw_fire(i);
            else draw_non_fire(i);
        }
    } else if (layer_mode != 1) {
        for (int i = 0; i < n; ++i) {
            if (ka[i] == 9 && delaya[i] <= 0.0 && (flaga[i] & 4) == 0) draw_fire(i);
        }
        for (int i = 0; i < n; ++i) {
            if (ka[i] == 9 || delaya[i] > 0.0 || !match_layer(i)) continue;
            draw_non_fire(i);
        }
    } else {
        for (int i = 0; i < n; ++i) {
            if (ka[i] == 9 || delaya[i] > 0.0 || !match_layer(i)) continue;
            draw_non_fire(i);
        }
        for (int i = 0; i < n; ++i) {
            if (ka[i] == 9 && delaya[i] <= 0.0 && (flaga[i] & 4) != 0) draw_fire(i);
        }
    }

    if (ly_min <= ly_max) ret_int(r_ret, ((int64_t)ly_max << 16) | (int64_t)ly_min);
    else ret_int(r_ret, -1);
}

// =========================================================================
// Kernel 115: sim_particles_op(k, x, y, vx, vy, life, mx, col, sz, sd, delay, flag, state_i32, pf64)
// state_i32 IN/OUT: [n, op] (op 0=draft, 1=cull, 2=fade_edges)
// =========================================================================
static void fn_sim_particles_op(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args, GDExtensionInt argc, GDExtensionVariantPtr, GDExtensionCallError *err) {
    if (argc < 14) { err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int32_t *state = arg_pi32(args[12]);
    int n = state[0];
    int op = state[1];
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

    if (op == 0) {
        double ox = pf[0], top = pf[1], w = pf[2], up = pf[3], squeeze = pf[4];
        double pull = pf[5], low = pf[6], reach = pf[7], k = pf[8], dt = pf[9];
        if (k <= 0.0) return;
        double inv_w = 1.0 / w;
        double w04 = w * 0.4;
        double inv_reach = 1.0 / reach;
        for (int i = 0; i < n; ++i) {
            if (delaya[i] > 0.0) continue;
            int32_t pk = ka[i];
            if (!(pk == 8 || pk == 5 || pk == 9 || pk == 7 || pk == 4)) continue;
            double y = ya[i];
            if (y < top) continue;
            double dx = xa[i] - ox;
            double ax = std::fabs(dx);
            double u = ax * inv_w;
            if (u < 1.0) {
                double f = (1.0 - u * u) * k;
                vya[i] -= up * f * dt;
                vxa[i] -= dx * squeeze * f * dt;
            }
            if (pull != 0.0 && y > -low && ax > w04 && ax < reach) {
                double sg = (dx > 0.0) ? 1.0 : ((dx < 0.0) ? -1.0 : 0.0);
                vxa[i] -= sg * pull * k * (1.0 - ax * inv_reach) * dt;
            }
        }
        return;
    }

    int dst = 0;
    if (op == 1) {
        double x0 = pf[0], y0 = pf[1], x1 = pf[2], y1 = pf[3];
        for (int i = 0; i < n; ++i) {
            double x = xa[i], y = ya[i];
            if (x < x0 || x > x1 || y < y0 || y > y1) continue;
            if (dst != i) {
                ka[dst] = ka[i]; xa[dst] = x; ya[dst] = y;
                vxa[dst] = vxa[i]; vya[dst] = vya[i];
                lifea[dst] = lifea[i]; maxa[dst] = maxa[i];
                cola[dst] = cola[i]; sza[dst] = sza[i];
                sda[dst] = sda[i]; delaya[dst] = delaya[i];
                flaga[dst] = flaga[i];
            }
            ++dst;
        }
        state[0] = dst;
        return;
    }

    if (op == 2) {
        double x0 = pf[0], x1 = pf[1], w = pf[2], y1 = pf[3];
        for (int i = 0; i < n; ++i) {
            int32_t pk = ka[i];
            if (pk == 8 || pk == 5 || pk == 4) {
                double r = sza[i] * 1.65;
                double e = std::min((std::min(xa[i] - x0, x1 - xa[i]) - r) / w, (y1 - ya[i] - r) / 6.0);
                if (e <= 0.0) continue;
                if (e < 1.0) lifea[i] = std::min(lifea[i], maxa[i] * 0.42 * e);
            }
            if (dst != i) {
                ka[dst] = ka[i]; xa[dst] = xa[i]; ya[dst] = ya[i];
                vxa[dst] = vxa[i]; vya[dst] = vya[i];
                lifea[dst] = lifea[i]; maxa[dst] = maxa[i];
                cola[dst] = cola[i]; sza[dst] = sza[i];
                sda[dst] = sda[i]; delaya[dst] = delaya[i];
                flaga[dst] = flaga[i];
            }
            ++dst;
        }
        state[0] = dst;
    }
}

// =========================================================================
// Class registration boilerplate
// =========================================================================
struct PixelfxNativeInstance {};

static GDExtensionObjectPtr create_instance(void *, GDExtensionBool) {
    StringNameBuf parent = make_sn("RefCounted");
    StringNameBuf cls = make_sn("PixelfxNative");
    GDExtensionObjectPtr obj = G.construct_object2(&parent);
    auto *inst = new PixelfxNativeInstance();
    G.object_set_instance(obj, &cls, inst);
    return obj;
}

static void free_instance(void *, GDExtensionClassInstancePtr p_inst) {
    delete static_cast<PixelfxNativeInstance *>(p_inst);
}

static void reg_method(const StringNameBuf &cls, const char *name, GDExtensionClassMethodCall fn, uint32_t argc, const GDExtensionVariantType *arg_types, bool has_ret, GDExtensionVariantType ret_type) {
    StringNameBuf mname = make_sn(name);
    StringNameBuf empty_sn = make_sn("");
    StringBuf empty_str = make_str("");
    std::vector<GDExtensionPropertyInfo> arg_info(argc);
    std::vector<GDExtensionClassMethodArgumentMetadata> arg_meta(argc, GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE);
    std::vector<StringNameBuf> arg_names(argc);
    for (uint32_t i = 0; i < argc; ++i) {
        char buf[16];
        buf[0] = 'a';
        if (i < 10) { buf[1] = (char)('0' + i); buf[2] = 0; }
        else { buf[1] = (char)('0' + (i / 10)); buf[2] = (char)('0' + (i % 10)); buf[3] = 0; }
        arg_names[i] = make_sn(buf);
        arg_info[i] = { arg_types[i], &arg_names[i], &empty_sn, 0, &empty_str, 0 };
    }
    GDExtensionPropertyInfo ret_info = { ret_type, &empty_sn, &empty_sn, 0, &empty_str, 0 };
    GDExtensionClassMethodInfo mi = {};
    mi.name = &mname;
    mi.call_func = fn;
    mi.method_flags = GDEXTENSION_METHOD_FLAG_NORMAL;
    mi.has_return_value = has_ret ? 1 : 0;
    mi.return_value_info = has_ret ? &ret_info : nullptr;
    mi.return_value_metadata = GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE;
    mi.argument_count = argc;
    mi.arguments_info = argc ? arg_info.data() : nullptr;
    mi.arguments_metadata = argc ? arg_meta.data() : nullptr;
    G.register_method(G.library, &cls, &mi);
}

using VT = GDExtensionVariantType;
constexpr VT T_I = GDEXTENSION_VARIANT_TYPE_INT;
constexpr VT T_F = GDEXTENSION_VARIANT_TYPE_FLOAT;
constexpr VT T_B = GDEXTENSION_VARIANT_TYPE_BOOL;
constexpr VT T_PI32 = GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY;
constexpr VT T_PBA = GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY;
constexpr VT T_PF32 = GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY;
constexpr VT T_PF64 = GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT64_ARRAY;

// === SWARM_INCLUDES ===
#if !defined(SWARM_ONLY_ONE) || defined(SWARM_ONLY_CORE_EXP)
#include "kernels_core_exp.inc"
#endif
#if !defined(SWARM_ONLY_ONE) || defined(SWARM_ONLY_MELEE_LIGHTNING)
#include "kernels_melee_lightning.inc"
#endif
#if !defined(SWARM_ONLY_ONE) || defined(SWARM_ONLY_FIRE_ARCANE)
#include "kernels_fire_arcane.inc"
#endif
#if !defined(SWARM_ONLY_ONE) || defined(SWARM_ONLY_WATER_NATURE)
#include "kernels_water_nature.inc"
#endif
#if !defined(SWARM_ONLY_ONE) || defined(SWARM_ONLY_PICKUPS_CRITTERS)
#include "kernels_pickups_critters.inc"
#endif
#if !defined(SWARM_ONLY_ONE) || defined(SWARM_ONLY_HOLY_SHADOW_SCIFI)
#include "kernels_holy_shadow_scifi.inc"
#endif

static void initialize(void *, GDExtensionInitializationLevel level) {
    if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
    init_div_lut();
    StringNameBuf cls = make_sn("PixelfxNative");
    StringNameBuf parent = make_sn("RefCounted");
    GDExtensionClassCreationInfo4 info = {};
    info.is_exposed = 1;
    info.create_instance_func = create_instance;
    info.free_instance_func = free_instance;
    G.register_class4(G.library, &cls, &parent, &info);

    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PBA, T_I, T_I, T_I, T_I, T_F, T_B};
      reg_method(cls, "composite_transparent", fn_composite_transparent, 11, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_I, T_F, T_F};
      reg_method(cls, "glow", fn_glow, 13, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_I, T_F, T_F};
      reg_method(cls, "glow_line", fn_glow_line, 15, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_I, T_F, T_F};
      reg_method(cls, "glow_ring", fn_glow_ring, 14, a, true, T_I); }
    { const VT a[] = {T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_F};
      reg_method(cls, "disc_const", fn_disc_const, 13, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_F};
      reg_method(cls, "circle_const", fn_circle_const, 13, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_F};
      reg_method(cls, "ellipse_const", fn_ellipse_const, 14, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_F};
      reg_method(cls, "ring_const", fn_ring_const, 14, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_I, T_I, T_I, T_I, T_I, T_F};
      reg_method(cls, "rect_const", fn_rect_const, 14, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_F};
      reg_method(cls, "beam_const", fn_beam_const, 15, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PF64, T_I, T_I, T_PI32, T_I, T_I};
      reg_method(cls, "weather_field", fn_weather_field, 6, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PF64, T_F, T_F, T_I, T_F, T_I, T_I};
      reg_method(cls, "fbm_row", fn_fbm_row, 7, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PF64, T_F, T_F, T_I, T_F, T_I, T_I, T_I, T_I};
      reg_method(cls, "tile_fbm_row", fn_tile_fbm_row, 9, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF64, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_I};
      reg_method(cls, "weather_storm_veil", fn_weather_storm_veil, 16, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F};
      reg_method(cls, "weather_god_rays", fn_weather_god_rays, 19, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F};
      reg_method(cls, "weather_fog_bank", fn_weather_fog_bank, 18, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_I};
      reg_method(cls, "weather_fog_streaks", fn_weather_fog_streaks, 20, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_B, T_I, T_F, T_F, T_F, T_I, T_I, T_I};
      reg_method(cls, "weather_blizzard_sheets", fn_weather_blizzard_sheets, 24, a, true, T_I); }
    { const VT a[] = {T_PF64, T_PF64, T_PF64, T_I, T_I, T_I};
      reg_method(cls, "weather_aurora_blur", fn_weather_aurora_blur, 6, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_PI32, T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_I};
      reg_method(cls, "weather_aurora_draw", fn_weather_aurora_draw, 20, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_I, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_F, T_F, T_F};
      reg_method(cls, "explosions_puff", fn_explosions_puff, 26, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_F, T_F};
      reg_method(cls, "explosions_pool", fn_explosions_pool, 17, a, true, T_I); }
    { const VT a[] = {T_PI32, T_I, T_I, T_I, T_I, T_I, T_I, T_I, T_I, T_I, T_F};
      reg_method(cls, "line_const", fn_line_const, 11, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF64, T_PF64, T_I, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_I, T_I, T_I, T_I, T_I, T_F};
      reg_method(cls, "poly_const", fn_poly_const, 17, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_I};
      reg_method(cls, "weather_aurora_curtain", fn_weather_aurora_curtain, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PF64, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_I, T_I};
      reg_method(cls, "weather_rain_haze", fn_weather_rain_haze, 12, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_I, T_I};
      reg_method(cls, "weather_rain_mist", fn_weather_rain_mist, 19, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I};
      reg_method(cls, "transitions_diamond_one", fn_transitions_diamond_one, 19, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PI32, T_PF64, T_I, T_I, T_I, T_I, T_I, T_I, T_I, T_I, T_F, T_F};
      reg_method(cls, "weather_row_commit", fn_weather_row_commit, 19, a, true, T_I); }
    { const VT a[] = {T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_F, T_F, T_F};
      reg_method(cls, "disc_step", fn_disc_step, 15, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_F, T_F};
      reg_method(cls, "shadow_halo", fn_shadow_halo, 17, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PBA, T_PI32, T_I, T_PF64, T_PF64, T_PF64, T_PF64, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_I, T_I, T_I, T_I, T_I, T_I, T_I, T_I, T_I, T_I, T_B, T_F, T_F};
      reg_method(cls, "ui_draw_word_emit", fn_ui_draw_word_emit, 30, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PBA, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_I, T_I, T_I, T_I, T_I, T_I};
      reg_method(cls, "blit_mask3", fn_blit_mask3, 16, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_I};
      reg_method(cls, "water_bubbles_bg", fn_water_bubbles_bg, 16, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_I, T_I, T_I};
      reg_method(cls, "water_whirlpool_draw", fn_water_whirlpool_draw, 20, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF32, T_PF32, T_PF32, T_PI32, T_PF32, T_PF32, T_PF32, T_PF32, T_PF32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "transitions_burn_away_fs", fn_transitions_burn_away_fs, 19, a, true, T_I); }
    { const VT a[] = {T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_I, T_F};
      reg_method(cls, "fire_solid", fn_fire_solid, 10, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_I, T_F};
      reg_method(cls, "fire_soft", fn_fire_soft, 10, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_F, T_I, T_I};
      reg_method(cls, "fire_ring_scorch", fn_fire_ring_scorch, 24, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_I, T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F};
      reg_method(cls, "projectiles_cloud", fn_projectiles_cloud, 22, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_PF64, T_I, T_B};
      reg_method(cls, "melee_slash_smear", fn_melee_slash_smear, 16, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_F, T_I, T_B, T_F, T_F};
      reg_method(cls, "water_ring", fn_water_ring, 25, a, true, T_I); }
    { const VT a[] = {T_PI32, T_I, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F};
      reg_method(cls, "water_lace", fn_water_lace, 17, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_I, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F};
      reg_method(cls, "water_rain_splash_puddle", fn_water_rain_splash_puddle, 21, a, true, T_I); }
    { const VT a[] = {T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_F, T_I};
      reg_method(cls, "disc_falloff", fn_disc_falloff, 14, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_F, T_I, T_I};
      reg_method(cls, "holy_feather", fn_holy_feather, 22, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_I, T_PF64, T_PI32, T_PF64, T_I, T_PF64, T_I, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_PF64, T_PI32};
      reg_method(cls, "nature_draw_spike", fn_nature_draw_spike, 19, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF64, T_PF64, T_I, T_PI32, T_I, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_B};
      reg_method(cls, "nature_draw_rock", fn_nature_draw_rock, 20, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F};
      reg_method(cls, "nature_draw_leaf", fn_nature_draw_leaf, 17, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_F, T_F, T_B};
      reg_method(cls, "ice_blade", fn_ice_blade, 23, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF64, T_PF64, T_I, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_I, T_F};
      reg_method(cls, "poly_blend", fn_poly_blend, 13, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF64, T_PF64, T_I, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_I, T_I, T_F};
      reg_method(cls, "poly_ridge", fn_poly_ridge, 20, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F};
      reg_method(cls, "shadow_sphere", fn_shadow_sphere, 18, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F};
      reg_method(cls, "shadow_shard", fn_shadow_shard, 18, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_B};
      reg_method(cls, "sim_crystal", fn_sim_crystal, 19, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PF64, T_PF64, T_PF64, T_PI32, T_PF64, T_I, T_PI32, T_PF64};
      reg_method(cls, "weather_storm_deck", fn_weather_storm_deck, 14, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F};
      reg_method(cls, "weather_storm_wet_floor", fn_weather_storm_wet_floor, 20, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_I};
      reg_method(cls, "holy_resurrection_shaft", fn_holy_resurrection_shaft, 20, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PBA, T_PF64, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "scifi_force_field_dome", fn_scifi_force_field_dome, 20, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I};
      reg_method(cls, "shadow_black_hole", fn_shadow_black_hole, 17, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_I, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F};
      reg_method(cls, "shadow_floor_pool", fn_shadow_floor_pool, 17, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_I, T_I};
      reg_method(cls, "pickups_power_star_rays", fn_pickups_power_star_rays, 17, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_I};
      reg_method(cls, "ice_frost_breath_gust", fn_ice_frost_breath_gust, 20, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_PF64};
      reg_method(cls, "melee_claw_smear", fn_melee_claw_smear, 14, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_PF64, T_I, T_B};
      reg_method(cls, "melee_scythe_smear", fn_melee_scythe_smear, 16, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I};
      reg_method(cls, "holy_heal_aoe_wash", fn_holy_heal_aoe_wash, 18, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64, T_PF64, T_PI32, T_I, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_F, T_F};
      reg_method(cls, "fire_flame_tongue", fn_fire_flame_tongue, 24, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_I, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F};
      reg_method(cls, "shadow_void_vortex", fn_shadow_void_vortex, 26, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F};
      reg_method(cls, "shadow_void_orb", fn_shadow_void_orb, 15, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_B};
      reg_method(cls, "sim_band", fn_sim_band, 19, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PF64, T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PI32, T_PF64, T_PF64, T_PI32, T_I, T_PI32, T_PF64, T_I, T_PF64, T_B};
      reg_method(cls, "scifi_ghosts_at", fn_scifi_ghosts_at, 17, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64, T_PF64, T_PI32, T_I, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I};
      reg_method(cls, "status_tongue", fn_status_tongue, 22, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_I, T_I, T_F, T_F, T_I};
      reg_method(cls, "nature_tornado_body", fn_nature_tornado_body, 20, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_F};
      reg_method(cls, "ellipse_blend", fn_ellipse_blend, 14, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_I, T_PF64, T_PF64, T_PF64, T_PF64, T_PI32, T_I, T_I, T_PI32, T_PF64};
      reg_method(cls, "lightning_storm_cloud", fn_lightning_storm_cloud, 16, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF64, T_I, T_I, T_PI32, T_PF64};
      reg_method(cls, "lightning_storm_scud", fn_lightning_storm_scud, 6, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_I, T_I, T_I, T_I, T_I, T_F};
      reg_method(cls, "weather_falling_leaf", fn_weather_falling_leaf, 21, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF64, T_PF64, T_PI32, T_PF64, T_I, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F};
      reg_method(cls, "blit_dots_f64", fn_blit_dots_f64, 14, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF64, T_PF64, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_I, T_I, T_I, T_I, T_F, T_F};
      reg_method(cls, "nature_poison_cloud_sheet", fn_nature_poison_cloud_sheet, 18, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_I, T_I};
      reg_method(cls, "critters_fish_caustics", fn_critters_fish_caustics, 14, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "water_waterfall_sheet", fn_water_waterfall_sheet, 10, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "arcane_portal_rift", fn_arcane_portal_rift, 8, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "holy_blessing_cone", fn_holy_blessing_cone, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_I, T_B};
      reg_method(cls, "holy_divine_shield_film", fn_holy_divine_shield_film, 15, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_I};
      reg_method(cls, "weather_shooting_stars_sky", fn_weather_shooting_stars_sky, 15, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64};
      reg_method(cls, "shadow_ring_fast", fn_shadow_ring_fast, 3, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "shadow_ring_light", fn_shadow_ring_light, 5, a, true, T_I); }
    { const VT a[] = {T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F};
      reg_method(cls, "shadow_unlight_circle", fn_shadow_unlight_circle, 16, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PBA, T_PI32, T_PF64};
      reg_method(cls, "shadow_black_star_op", fn_shadow_black_star_op, 4, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "pickups_chest_ray", fn_pickups_chest_ray, 5, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "scifi_emp_dome", fn_scifi_emp_dome, 5, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I};
      reg_method(cls, "transitions_burn_away_tongue", fn_transitions_burn_away_tongue, 17, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "ui_crit_starburst", fn_ui_crit_starburst, 6, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "weather_snow_drift", fn_weather_snow_drift, 8, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "weather_rain_wet_floor", fn_weather_rain_wet_floor, 10, a, true, T_I); }
    { const VT a[] = {T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I, T_I, T_I, T_I, T_F};
      reg_method(cls, "weather_cherry_petal", fn_weather_cherry_petal, 19, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "weather_clouds_cloud", fn_weather_clouds_cloud, 11, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "ice_blizzard_vortex_body", fn_ice_blizzard_vortex_body, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "nature_tornado_bands", fn_nature_tornado_bands, 10, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "water_fountain_basin_pool", fn_water_fountain_basin_pool, 7, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PF32, T_PF32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "lightning_tesla_torus", fn_lightning_tesla_torus, 7, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PF64, T_I};
      reg_method(cls, "weather_shooting_stars_table", fn_weather_shooting_stars_table, 2, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "holy_pillar_fan", fn_holy_pillar_fan, 12, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64, T_PI32, T_PF64};
      reg_method(cls, "explosions_cartoon_pow_burst", fn_explosions_cartoon_pow_burst, 5, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_I};
      reg_method(cls, "lightning_strike_dark", fn_lightning_strike_dark, 12, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PF32, T_PI32, T_PF64};
      reg_method(cls, "critters_grid_draw", fn_critters_grid_draw, 5, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF32, T_PBA, T_PBA, T_PI32, T_F};
      reg_method(cls, "critters_grid_outline_depths", fn_critters_grid_outline_depths, 6, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_I, T_I, T_I, T_I, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_F, T_I};
      reg_method(cls, "critters_tongue", fn_critters_tongue, 19, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_I, T_PF64};
      reg_method(cls, "shadow_void_orb_tables", fn_shadow_void_orb_tables, 9, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PF64, T_PF64, T_I, T_I, T_PF64};
      reg_method(cls, "water_waterfall_rock_map", fn_water_waterfall_rock_map, 6, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PBA, T_I, T_PF64};
      reg_method(cls, "scifi_force_field_shell", fn_scifi_force_field_shell, 16, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PI32, T_PF64};
      reg_method(cls, "transitions_glint", fn_transitions_glint, 3, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PF64, T_PF64, T_PF64, T_I, T_I, T_I};
      reg_method(cls, "fbm_pts", fn_fbm_pts, 6, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PI32, T_PF64, T_PF64, T_PF64, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "sim_particles_update", fn_sim_particles_update, 14, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    { const VT a[] = {T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PI32, T_PF64, T_PF64, T_PF64, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "sim_particles_draw", fn_sim_particles_draw, 22, a, true, T_I); }
    { const VT a[] = {T_PI32, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PF64, T_PI32, T_PF64, T_PF64, T_PF64, T_PI32, T_PI32, T_PF64};
      reg_method(cls, "sim_particles_op", fn_sim_particles_op, 14, a, false, GDEXTENSION_VARIANT_TYPE_NIL); }
    // === SWARM_REGISTERS ===
#if !defined(SWARM_ONLY_ONE) || defined(SWARM_ONLY_CORE_EXP)
    register_kernels_core_exp(cls);
#endif
#if !defined(SWARM_ONLY_ONE) || defined(SWARM_ONLY_MELEE_LIGHTNING)
    register_kernels_melee_lightning(cls);
#endif
#if !defined(SWARM_ONLY_ONE) || defined(SWARM_ONLY_FIRE_ARCANE)
    register_kernels_fire_arcane(cls);
#endif
#if !defined(SWARM_ONLY_ONE) || defined(SWARM_ONLY_WATER_NATURE)
    register_kernels_water_nature(cls);
#endif
#if !defined(SWARM_ONLY_ONE) || defined(SWARM_ONLY_PICKUPS_CRITTERS)
    register_kernels_pickups_critters(cls);
#endif
#if !defined(SWARM_ONLY_ONE) || defined(SWARM_ONLY_HOLY_SHADOW_SCIFI)
    register_kernels_holy_shadow_scifi(cls);
#endif
}

static void deinitialize(void *, GDExtensionInitializationLevel) {}

} // namespace

extern "C" GDExtensionBool pixelfx_native_init(
    GDExtensionInterfaceGetProcAddress p_get_proc_address,
    GDExtensionClassLibraryPtr p_library,
    GDExtensionInitialization *r_initialization) {
    G.library = p_library;
    auto load = [&](const char *name) { return p_get_proc_address(name); };
    G.register_class4 = reinterpret_cast<GDExtensionInterfaceClassdbRegisterExtensionClass4>(load("classdb_register_extension_class4"));
    G.register_method = reinterpret_cast<GDExtensionInterfaceClassdbRegisterExtensionClassMethod>(load("classdb_register_extension_class_method"));
    G.construct_object2 = reinterpret_cast<GDExtensionInterfaceClassdbConstructObject2>(load("classdb_construct_object2"));
    G.object_set_instance = reinterpret_cast<GDExtensionInterfaceObjectSetInstance>(load("object_set_instance"));
    G.string_name_new = reinterpret_cast<GDExtensionInterfaceStringNameNewWithLatin1Chars>(load("string_name_new_with_latin1_chars"));
    G.string_new = reinterpret_cast<GDExtensionInterfaceStringNewWithLatin1Chars>(load("string_new_with_latin1_chars"));
    G.variant_get_type = reinterpret_cast<GDExtensionInterfaceVariantGetType>(load("variant_get_type"));
    G.variant_from_type = reinterpret_cast<GDExtensionInterfaceGetVariantFromTypeConstructor>(load("get_variant_from_type_constructor"));
    G.variant_to_type = reinterpret_cast<GDExtensionInterfaceGetVariantToTypeConstructor>(load("get_variant_to_type_constructor"));
    G.variant_internal_ptr = reinterpret_cast<GDExtensionInterfaceGetVariantGetInternalPtrFunc>(load("variant_get_ptr_internal_getter"));
    G.variant_destructor = reinterpret_cast<GDExtensionInterfaceVariantGetPtrDestructor>(load("variant_get_ptr_destructor"));
    G.pi32_idx = reinterpret_cast<GDExtensionInterfacePackedInt32ArrayOperatorIndex>(load("packed_int32_array_operator_index"));
    G.pi32_cidx = reinterpret_cast<GDExtensionInterfacePackedInt32ArrayOperatorIndexConst>(load("packed_int32_array_operator_index_const"));
    G.pba_idx = reinterpret_cast<GDExtensionInterfacePackedByteArrayOperatorIndex>(load("packed_byte_array_operator_index"));
    G.pba_cidx = reinterpret_cast<GDExtensionInterfacePackedByteArrayOperatorIndexConst>(load("packed_byte_array_operator_index_const"));
    G.pf64_idx = reinterpret_cast<GDExtensionInterfacePackedFloat64ArrayOperatorIndex>(load("packed_float64_array_operator_index"));
    G.pf64_cidx = reinterpret_cast<GDExtensionInterfacePackedFloat64ArrayOperatorIndexConst>(load("packed_float64_array_operator_index_const"));
    G.pf32_idx = reinterpret_cast<GDExtensionInterfacePackedFloat32ArrayOperatorIndex>(load("packed_float32_array_operator_index"));
    G.pf32_cidx = reinterpret_cast<GDExtensionInterfacePackedFloat32ArrayOperatorIndexConst>(load("packed_float32_array_operator_index_const"));

    G.from_int = G.variant_from_type(GDEXTENSION_VARIANT_TYPE_INT);
    G.from_bool = G.variant_from_type(GDEXTENSION_VARIANT_TYPE_BOOL);
    G.to_int = G.variant_to_type(GDEXTENSION_VARIANT_TYPE_INT);
    G.to_float = G.variant_to_type(GDEXTENSION_VARIANT_TYPE_FLOAT);
    G.to_bool = G.variant_to_type(GDEXTENSION_VARIANT_TYPE_BOOL);
    G.ptr_pi32 = G.variant_internal_ptr(GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY);
    G.ptr_pba = G.variant_internal_ptr(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY);
    G.ptr_pf64 = G.variant_internal_ptr(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT64_ARRAY);
    G.ptr_pf32 = G.variant_internal_ptr(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY);

    r_initialization->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
    r_initialization->initialize = initialize;
    r_initialization->deinitialize = deinitialize;
    return 1;
}
