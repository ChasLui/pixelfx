extends RefCounted

const HEADER_FLOATS := 8
const PALETTE_FLOATS := 16
const LAYER_STRIDE := 48
const INSTANCE_STRIDE := 20
const MAX_LIGHTS := 8
const LIGHT_STRIDE := 8

const KIND_RIBBON := 0
const KIND_SHELL := 1
const KIND_SOLID := 2
const KIND_BEAM := 3
const KIND_DECAL := 4
const KIND_BURST := 5
const KIND_STREAM := 6
const KIND_BOLTS := 7
const KIND_LIGHT := 8

const BATCH_PARTICLE_ADD := 0
const BATCH_PARTICLE_ALPHA := 1
const BATCH_SLASH_RIBBON := 2
const BATCH_SHELL_ADD := 3
const BATCH_SHELL_SOLID := 4
const BATCH_BEAM_CYL := 5
const BATCH_GROUND_DECAL := 6
const BATCH_COUNT := 7

const MODE_ADD := 0
const MODE_ALPHA := 1
const MODE_SOLID := 2

const EASE_LINEAR := 0
const EASE_OUT_QUAD := 1
const EASE_OUT_CUBIC := 2
const EASE_IN_QUAD := 3
const EASE_IN_OUT := 4
const EASE_PULSE := 5
const EASE_POP := 6

const EMIT_SPHERE := 0
const EMIT_CONE := 1
const EMIT_RING := 2
const EMIT_CYLINDER := 3
const EMIT_HELIX := 4
const EMIT_BOX_RAIN := 5
const EMIT_LINE := 6
const EMIT_ORBIT := 7
const EMIT_IMPLODE := 8

const PARTICLE_ORB := 0
const PARTICLE_STREAK := 1
const PARTICLE_FLARE := 2
const PARTICLE_RUNE := 3
const PARTICLE_SMOKE := 4
const PARTICLE_ASH := 5
const PARTICLE_BLOOD := 6
const PARTICLE_FROST := 7
const PARTICLE_SPORE := 8

const DECAL_GLOW := 0
const DECAL_RUNE := 1
const DECAL_RING := 2
const DECAL_CRACKS := 3
const DECAL_FROST := 4
const DECAL_RIPPLE := 5
const DECAL_ABYSS := 6
const DECAL_HEX := 7
const DECAL_MYCELIUM := 8
const DECAL_FROST_RIME := 9

const BEAM_PILLAR := 0
const BEAM_FLAME := 1
const BEAM_TORNADO := 2
const BEAM_LIGHTNING := 3
const BEAM_WATER := 4
const BEAM_LASER := 5

const SOLID_CRYSTAL := 0
const SOLID_DARK_CORE := 1
const SOLID_BLADE := 2
const SOLID_ROCK := 3
const SOLID_SHARD := 4
const SOLID_FUNGAL := 5
const SOLID_ICE_SPIRE := 6

const FLAG_DIRECTIONAL := 1
const FLAG_SCREEN := 2
const FLAG_DARK_CORE := 4

const PAL := {
	"grace": ["#5A3E12", "#C89B3C", "#FFE28A", "#FFFBE6"],
	"destined_death": ["#09040A", "#6E0B1A", "#E62238", "#FFD8CC"],
	"blackflame": ["#0A080C", "#2A242D", "#BDB4A8", "#FFF9F0"],
	"giants_flame": ["#2A0E08", "#B8360F", "#FF7B24", "#FFF0B8"],
	"messmer": ["#1A060A", "#8F141B", "#F24C1E", "#FFDF9E"],
	"glintstone": ["#0E1D45", "#1E66B8", "#58C8FF", "#E8F9FF"],
	"carian": ["#13163B", "#3952B8", "#7FB4FF", "#F0F6FF"],
	"ancient_lightning": ["#33080C", "#B81D24", "#FF5247", "#FFE6D4"],
	"gold_lightning": ["#3B2B0A", "#C49729", "#FFE066", "#FFFFEC"],
	"frostbite": ["#142A3D", "#4A8CB8", "#A8E2FF", "#F5FCFF"],
	"glacier_spire": ["#07193D", "#1558B0", "#5CE2FF", "#F5FDFF"],
	"bloodflame": ["#1F0409", "#8A0E1B", "#E02834", "#FFC4A8"],
	"scarlet_rot": ["#2B0C14", "#8C2232", "#D95D4E", "#F7C59F"],
	"poison": ["#142412", "#3B6E28", "#82B842", "#DCF2A6"],
	"earth": ["#1F1A17", "#59483B", "#A6896B", "#E8D5B7"],
	"water": ["#0D2638", "#1E6A8F", "#66C2E0", "#E6FAFF"],
	"steel": ["#1C2026", "#6A7582", "#C8D4E0", "#FFFFFF"],
	"spirit_ash": ["#152126", "#46707A", "#98CED4", "#EFFCFC"],
	"void_gravity": ["#0B0714", "#46237A", "#9A66E8", "#F0E0FF"],
	"frenzied": ["#2E1605", "#C46B0E", "#FFBA24", "#FFF9CC"],
	"nature_gold": ["#1C2B18", "#4F8A42", "#A8D66E", "#F5FFD6"],
	"spore_bloom": ["#07242C", "#166E6A", "#42DEB4", "#E8FFF5"],
	"scifi_gold": ["#121D2E", "#2C7DA0", "#76E0F5", "#F0FCFF"],
}

static func parse_color(v) -> Color:
	if v is Color:
		return v
	if v is String:
		return Color.from_string(v, Color.WHITE)
	if v is Array and v.size() >= 3:
		return Color(float(v[0]), float(v[1]), float(v[2]), float(v[3]) if v.size() > 3 else 1.0)
	return Color.WHITE

static func ribbon(opts: Dictionary = {}) -> Dictionary:
	var d := {
		"kind": KIND_RIBBON,
		"batch_mode": MODE_ADD,
		"t0": 0.0,
		"t1": 1.0,
		"count": 1,
		"seed_off": 11,
		"pos0": [0.0, 0.0, 0.0],
		"pos1": [0.0, 0.0, 0.0],
		"scale0": [1.6, 1.0, 1.6],
		"scale1": [2.1, 1.0, 2.1],
		"rot0": [0.0, -0.8, 0.0],
		"rot1": [0.0, 0.8, 0.0],
		"c0": 2,
		"c1": 3,
		"alpha_in": 0.12,
		"alpha_out": 0.45,
		"hdr": 3.5,
		"style": 0,
		"spread": 0.0,
		"speed": 1.0,
		"gravity": 0.0,
		"drag": 0.0,
		"swirl": 0.0,
		"turbulence": 0.2,
		"arc_span": 1.0,
		"ease": EASE_OUT_CUBIC,
		"stretch": 0.35,
		"dark_core": 0.0,
	}
	d.merge(opts, true)
	return d

static func shell(opts: Dictionary = {}) -> Dictionary:
	var d := {
		"kind": KIND_SHELL,
		"batch_mode": MODE_ADD,
		"t0": 0.0,
		"t1": 1.0,
		"count": 1,
		"seed_off": 23,
		"pos0": [0.0, 0.0, 0.0],
		"pos1": [0.0, 0.0, 0.0],
		"scale0": [0.3, 0.3, 0.3],
		"scale1": [1.8, 1.8, 1.8],
		"rot0": [0.0, 0.0, 0.0],
		"rot1": [0.0, 1.5, 0.0],
		"c0": 2,
		"c1": 1,
		"alpha_in": 0.1,
		"alpha_out": 0.55,
		"hdr": 3.2,
		"style": 0,
		"spread": 0.0,
		"speed": 1.0,
		"gravity": 0.0,
		"drag": 0.0,
		"swirl": 0.0,
		"turbulence": 0.25,
		"arc_span": 1.0,
		"ease": EASE_OUT_QUAD,
		"stretch": 0.0,
		"dark_core": 0.0,
	}
	d.merge(opts, true)
	return d

static func solid(opts: Dictionary = {}) -> Dictionary:
	var d := {
		"kind": KIND_SOLID,
		"batch_mode": MODE_SOLID,
		"t0": 0.0,
		"t1": 1.0,
		"count": 1,
		"seed_off": 37,
		"pos0": [0.0, 0.0, 0.0],
		"pos1": [0.0, 0.0, 0.0],
		"scale0": [0.35, 0.9, 0.35],
		"scale1": [0.25, 0.8, 0.25],
		"rot0": [0.0, 0.0, 0.0],
		"rot1": [0.0, 0.0, 0.0],
		"c0": 1,
		"c1": 2,
		"alpha_in": 0.1,
		"alpha_out": 0.35,
		"hdr": 2.2,
		"style": SOLID_CRYSTAL,
		"spread": 0.0,
		"speed": 0.0,
		"gravity": 0.0,
		"drag": 0.5,
		"swirl": 0.0,
		"turbulence": 0.0,
		"arc_span": 0.0,
		"ease": EASE_OUT_CUBIC,
		"stretch": 0.0,
		"dark_core": 0.0,
		"emit_mode": EMIT_RING,
		"life_min": 0.7,
		"life_max": 1.0,
	}
	d.merge(opts, true)
	return d

static func beam(opts: Dictionary = {}) -> Dictionary:
	var d := {
		"kind": KIND_BEAM,
		"batch_mode": MODE_ADD,
		"t0": 0.0,
		"t1": 1.0,
		"count": 1,
		"seed_off": 53,
		"pos0": [0.0, 0.0, 0.0],
		"pos1": [0.0, 4.5, 0.0],
		"scale0": [0.5, 1.0, 0.5],
		"scale1": [0.9, 1.0, 0.9],
		"rot0": [0.0, 0.0, 0.0],
		"rot1": [0.0, 2.0, 0.0],
		"c0": 2,
		"c1": 3,
		"alpha_in": 0.1,
		"alpha_out": 0.45,
		"hdr": 4.0,
		"style": BEAM_PILLAR,
		"spread": 0.0,
		"speed": 2.5,
		"gravity": 0.0,
		"drag": 0.0,
		"swirl": 1.5,
		"turbulence": 0.25,
		"arc_span": 1.0,
		"ease": EASE_OUT_QUAD,
		"stretch": 0.0,
		"dark_core": 0.0,
	}
	d.merge(opts, true)
	return d

static func decal(opts: Dictionary = {}) -> Dictionary:
	var d := {
		"kind": KIND_DECAL,
		"batch_mode": MODE_ADD,
		"t0": 0.0,
		"t1": 1.0,
		"count": 1,
		"seed_off": 71,
		"pos0": [0.0, 0.02, 0.0],
		"pos1": [0.0, 0.02, 0.0],
		"scale0": [0.8, 1.0, 0.8],
		"scale1": [2.6, 1.0, 2.6],
		"rot0": [0.0, 0.0, 0.0],
		"rot1": [0.0, 0.8, 0.0],
		"c0": 1,
		"c1": 2,
		"alpha_in": 0.1,
		"alpha_out": 0.5,
		"hdr": 2.8,
		"style": DECAL_RUNE,
		"spread": 0.0,
		"speed": 1.0,
		"gravity": 0.0,
		"drag": 0.0,
		"swirl": 0.0,
		"turbulence": 0.0,
		"arc_span": 1.0,
		"ease": EASE_OUT_QUAD,
		"stretch": 0.0,
		"dark_core": 0.0,
	}
	d.merge(opts, true)
	return d

static func burst(opts: Dictionary = {}) -> Dictionary:
	var d := {
		"kind": KIND_BURST,
		"batch_mode": MODE_ADD,
		"t0": 0.0,
		"t1": 1.0,
		"count": 18,
		"seed_off": 89,
		"pos0": [0.0, 0.0, 0.0],
		"pos1": [0.0, 1.0, 0.0],
		"scale0": [0.16, 0.16, 0.16],
		"scale1": [0.03, 0.03, 0.03],
		"rot0": [0.0, 0.0, 0.0],
		"rot1": [0.0, 0.0, 0.0],
		"c0": 3,
		"c1": 1,
		"alpha_in": 0.05,
		"alpha_out": 0.45,
		"hdr": 3.8,
		"style": PARTICLE_STREAK,
		"spread": 0.4,
		"speed": 4.2,
		"gravity": -6.0,
		"drag": 1.8,
		"swirl": 0.0,
		"turbulence": 0.35,
		"arc_span": 0.5,
		"ease": EASE_OUT_QUAD,
		"stretch": 2.4,
		"dark_core": 0.0,
		"emit_mode": EMIT_SPHERE,
		"life_min": 0.45,
		"life_max": 1.0,
	}
	d.merge(opts, true)
	if not opts.has("stretch") and int(d.get("style", PARTICLE_STREAK)) != PARTICLE_STREAK:
		d["stretch"] = 1.0
	return d

static func stream(opts: Dictionary = {}) -> Dictionary:
	var d := {
		"kind": KIND_STREAM,
		"batch_mode": MODE_ADD,
		"t0": 0.0,
		"t1": 1.0,
		"count": 20,
		"seed_off": 107,
		"pos0": [0.0, 0.0, 0.0],
		"pos1": [0.0, 1.0, 0.0],
		"scale0": [0.18, 0.18, 0.18],
		"scale1": [0.04, 0.04, 0.04],
		"rot0": [0.0, 0.0, 0.0],
		"rot1": [0.0, 0.0, 0.0],
		"c0": 2,
		"c1": 0,
		"alpha_in": 0.15,
		"alpha_out": 0.5,
		"hdr": 2.6,
		"style": PARTICLE_ORB,
		"spread": 0.5,
		"speed": 2.2,
		"gravity": 1.4,
		"drag": 0.8,
		"swirl": 1.2,
		"turbulence": 0.4,
		"arc_span": 0.7,
		"ease": EASE_LINEAR,
		"stretch": 1.0,
		"dark_core": 0.0,
		"emit_mode": EMIT_CYLINDER,
		"life_min": 0.35,
		"life_max": 0.85,
	}
	d.merge(opts, true)
	return d

static func bolts(opts: Dictionary = {}) -> Dictionary:
	var d := {
		"kind": KIND_BOLTS,
		"batch_mode": MODE_ADD,
		"t0": 0.0,
		"t1": 0.8,
		"count": 10,
		"seed_off": 131,
		"pos0": [0.0, 4.5, 0.0],
		"pos1": [0.0, 0.0, 0.0],
		"scale0": [0.12, 1.0, 0.12],
		"scale1": [0.04, 1.0, 0.04],
		"rot0": [0.0, 0.0, 0.0],
		"rot1": [0.0, 0.0, 0.0],
		"c0": 3,
		"c1": 2,
		"alpha_in": 0.05,
		"alpha_out": 0.45,
		"hdr": 5.5,
		"style": BEAM_LIGHTNING,
		"spread": 0.65,
		"speed": 18.0,
		"gravity": 0.0,
		"drag": 0.0,
		"swirl": 0.0,
		"turbulence": 0.75,
		"arc_span": 0.5,
		"ease": EASE_PULSE,
		"stretch": 1.0,
		"dark_core": 0.0,
	}
	d.merge(opts, true)
	return d

static func light(opts: Dictionary = {}) -> Dictionary:
	var d := {
		"kind": KIND_LIGHT,
		"batch_mode": MODE_ADD,
		"t0": 0.0,
		"t1": 1.0,
		"count": 1,
		"seed_off": 149,
		"pos0": [0.0, 0.9, 0.0],
		"pos1": [0.0, 0.9, 0.0],
		"scale0": [1.0, 1.0, 1.0],
		"scale1": [1.0, 1.0, 1.0],
		"rot0": [0.0, 0.0, 0.0],
		"rot1": [0.0, 0.0, 0.0],
		"c0": 2,
		"c1": 1,
		"alpha_in": 0.08,
		"alpha_out": 0.6,
		"hdr": 3.5,
		"style": 0,
		"spread": 0.0,
		"speed": 0.0,
		"gravity": 0.0,
		"drag": 0.0,
		"swirl": 0.0,
		"turbulence": 0.15,
		"arc_span": 0.0,
		"ease": EASE_PULSE,
		"stretch": 0.0,
		"dark_core": 0.0,
		"light_range": 6.5,
	}
	d.merge(opts, true)
	return d

static func _vec3(d: Dictionary, key: String, fallback: Array) -> Array:
	var v = d.get(key, fallback)
	if v is Vector3:
		return [v.x, v.y, v.z]
	if v is Array and v.size() >= 3:
		return [float(v[0]), float(v[1]), float(v[2])]
	return fallback

static func compile(meta: Dictionary, sp: Dictionary) -> PackedFloat32Array:
	var layers: Array = sp.get("layers", [])
	var n := layers.size()
	var buf := PackedFloat32Array()
	buf.resize(HEADER_FLOATS + PALETTE_FLOATS + n * LAYER_STRIDE)

	buf[0] = maxf(0.05, float(meta.get("duration", 1.0)))
	buf[1] = 1.0 if bool(meta.get("loop", false)) else 0.0
	buf[2] = maxf(0.05, float(meta.get("scale", 1.0)))
	buf[3] = float(meta.get("origin_y", 0.0))
	buf[4] = float(meta.get("hit_time", -1.0))
	buf[5] = float(meta.get("shake", 0.0))
	buf[6] = float(n)
	buf[7] = float(int(meta.get("flags", 0)))

	var pal_src = sp.get("palette", PAL["grace"])
	if pal_src is String:
		pal_src = PAL.get(pal_src, PAL["grace"])
	var pal: Array = pal_src if pal_src is Array else PAL["grace"]
	for i in 4:
		var col: Color = parse_color(pal[mini(i, pal.size() - 1)]) if not pal.is_empty() else Color.WHITE
		var po := HEADER_FLOATS + i * 4
		buf[po] = col.r
		buf[po + 1] = col.g
		buf[po + 2] = col.b
		buf[po + 3] = col.a

	for li in n:
		var L: Dictionary = layers[li]
		var b := HEADER_FLOATS + PALETTE_FLOATS + li * LAYER_STRIDE
		buf[b + 0] = float(int(L.get("kind", KIND_BURST)))
		buf[b + 1] = float(int(L.get("batch_mode", MODE_ADD)))
		buf[b + 2] = clampf(float(L.get("t0", 0.0)), 0.0, 0.999)
		buf[b + 3] = clampf(float(L.get("t1", 1.0)), buf[b + 2] + 0.001, 1.0)
		buf[b + 4] = float(clampi(int(L.get("count", 1)), 1, 128))
		buf[b + 5] = float(int(L.get("seed_off", li * 31 + 7)))

		var p0 := _vec3(L, "pos0", [0.0, 0.0, 0.0])
		var p1 := _vec3(L, "pos1", p0)
		var s0 := _vec3(L, "scale0", [1.0, 1.0, 1.0])
		var s1 := _vec3(L, "scale1", s0)
		var r0 := _vec3(L, "rot0", [0.0, 0.0, 0.0])
		var r1 := _vec3(L, "rot1", r0)
		buf[b + 6] = p0[0]; buf[b + 7] = p0[1]; buf[b + 8] = p0[2]
		buf[b + 9] = p1[0]; buf[b + 10] = p1[1]; buf[b + 11] = p1[2]
		buf[b + 12] = s0[0]; buf[b + 13] = s0[1]; buf[b + 14] = s0[2]
		buf[b + 15] = s1[0]; buf[b + 16] = s1[1]; buf[b + 17] = s1[2]
		buf[b + 18] = r0[0]; buf[b + 19] = r0[1]; buf[b + 20] = r0[2]
		buf[b + 21] = r1[0]; buf[b + 22] = r1[1]; buf[b + 23] = r1[2]

		buf[b + 24] = float(int(L.get("c0", 2)))
		buf[b + 25] = float(int(L.get("c1", 1)))
		buf[b + 26] = clampf(float(L.get("alpha_in", 0.1)), 0.001, 0.99)
		buf[b + 27] = clampf(float(L.get("alpha_out", 0.45)), 0.001, 0.99)
		buf[b + 28] = maxf(0.0, float(L.get("hdr", 2.5)))
		buf[b + 29] = float(int(L.get("style", 0)))
		buf[b + 30] = float(L.get("spread", 0.0))
		buf[b + 31] = float(L.get("speed", 0.0))
		buf[b + 32] = float(L.get("gravity", 0.0))
		buf[b + 33] = maxf(0.0, float(L.get("drag", 0.0)))
		buf[b + 34] = float(L.get("swirl", 0.0))
		buf[b + 35] = float(L.get("turbulence", 0.0))
		buf[b + 36] = float(L.get("arc_span", 1.0))
		buf[b + 37] = float(int(L.get("ease", EASE_OUT_QUAD)))
		buf[b + 38] = float(L.get("stretch", 0.0))
		buf[b + 39] = float(L.get("dark_core", 0.0))
		buf[b + 40] = maxf(0.5, float(L.get("light_range", 6.0)))
		buf[b + 41] = float(int(L.get("emit_mode", EMIT_SPHERE)))
		buf[b + 42] = clampf(float(L.get("life_min", 0.4)), 0.05, 1.0)
		buf[b + 43] = clampf(float(L.get("life_max", 1.0)), buf[b + 42], 1.0)

		if L.has("color"):
			var oc := parse_color(L["color"])
			buf[b + 24] = -1.0
			buf[b + 44] = oc.r
			buf[b + 45] = oc.g
			buf[b + 46] = oc.b
			buf[b + 47] = oc.a
		else:
			buf[b + 44] = 0.0
			buf[b + 45] = 0.0
			buf[b + 46] = 0.0
			buf[b + 47] = 1.0

	return buf

static func validate_spec(id: String, meta: Dictionary, sp: Dictionary) -> Array[String]:
	var errs: Array[String] = []
	if str(meta.get("id", "")) != id:
		errs.append("META.id mismatch: got %s, expected %s" % [str(meta.get("id", "")), id])
	var dur := float(meta.get("duration", 0.0))
	if dur <= 0.0:
		errs.append("META.duration must be > 0")
	var is_loop := bool(meta.get("loop", false))
	var hit_time := float(meta.get("hit_time", -1.0))
	if dur > 0.0:
		if not is_loop:
			if not (hit_time > 0.0 and hit_time < dur):
				errs.append("one-shot META.hit_time (%.3f) must be in (0, duration=%.3f)" % [hit_time, dur])
		elif hit_time != -1.0 and not (hit_time > 0.0 and hit_time < dur):
			errs.append("loop META.hit_time (%.3f) must be -1.0 or in (0, duration=%.3f)" % [hit_time, dur])
	var layers = sp.get("layers", [])
	if not (layers is Array) or layers.is_empty():
		errs.append("spec().layers must be non-empty Array")
	else:
		if layers.size() > 20:
			errs.append("spec().layers count %d exceeds 20-layer budget" % layers.size())
		for i in layers.size():
			if not (layers[i] is Dictionary):
				errs.append("layer %d is not Dictionary" % i)
			else:
				var L: Dictionary = layers[i]
				var k := int(L.get("kind", -1))
				if k < 0 or k > KIND_LIGHT:
					errs.append("layer %d invalid kind %d" % [i, k])
				var t0 := float(L.get("t0", 0.0))
				var t1 := float(L.get("t1", 1.0))
				if t0 < 0.0 or t1 > 1.0 or t0 >= t1:
					errs.append("layer %d invalid timing t0=%.3f t1=%.3f (require 0 <= t0 < t1 <= 1)" % [i, t0, t1])
				if k == KIND_DECAL:
					var p0 := _vec3(L, "pos0", [0.0, 0.02, 0.0])
					var p1 := _vec3(L, "pos1", [0.0, 0.02, 0.0])
					if float(p0[1]) < 0.015 or float(p1[1]) < 0.015:
						errs.append("layer %d decal pos Y (%.4f, %.4f) must be >= 0.015 to avoid Z-fighting" % [i, float(p0[1]), float(p1[1])])
				if (k == KIND_BURST or k == KIND_STREAM) and int(L.get("style", 0)) == PARTICLE_SMOKE:
					if int(L.get("batch_mode", MODE_ADD)) != MODE_ALPHA:
						errs.append("layer %d PARTICLE_SMOKE must use batch_mode = S.MODE_ALPHA" % i)
					if absf(float(L.get("stretch", 1.0)) - 1.0) > 1e-4:
						errs.append("layer %d PARTICLE_SMOKE must use stretch = 1.0" % i)
					var s0 := _vec3(L, "scale0", [0.2, 0.2, 0.2])
					var s1 := _vec3(L, "scale1", [0.2, 0.2, 0.2])
					if absf(float(s0[0]) - float(s0[1])) > 1e-4 or absf(float(s0[1]) - float(s0[2])) > 1e-4:
						errs.append("layer %d PARTICLE_SMOKE scale0 must be isotropic" % i)
					if absf(float(s1[0]) - float(s1[1])) > 1e-4 or absf(float(s1[1]) - float(s1[2])) > 1e-4:
						errs.append("layer %d PARTICLE_SMOKE scale1 must be isotropic" % i)
	return errs
