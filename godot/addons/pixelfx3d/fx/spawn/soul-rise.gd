extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "spawn/soul-rise",
	"category": "spawn",
	"theme": "Pale Tarnished Soul Ascension",
	"duration": 3.2,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.55,
	"shake": 0.08,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["spirit_ash"],
		"layers": [
			# Phase 1: Pale funerary rune circle etched around the fallen vessel
			S.decal({
				"t0": 0.0, "t1": 0.88, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.0, 1.0, 1.0], "scale1": [2.9, 1.0, 2.9],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.8, 0.0],
				"c0": 2, "c1": 1, "hdr": 3.4, "style": S.DECAL_RUNE,
				"alpha_in": 0.10, "alpha_out": 0.50, "ease": S.EASE_OUT_CUBIC,
			}),
			# Condensing luminous spirit core gathering at chest before unbinding
			S.shell({
				"t0": 0.0, "t1": 0.36, "count": 1, "seed_off": 23,
				"pos0": [0.0, 0.96, 0.0], "pos1": [0.0, 1.12, 0.0],
				"scale0": [0.56, 1.10, 0.56], "scale1": [0.80, 1.38, 0.80],
				"c0": 3, "c1": 2, "hdr": 4.8, "turbulence": 0.38,
				"alpha_in": 0.14, "alpha_out": 0.35, "ease": S.EASE_OUT_QUAD,
			}),
			# Phase 2: Elongated ascending phantom soul silhouette drifting heavenward
			S.shell({
				"t0": 0.22, "t1": 0.96, "count": 1, "seed_off": 37,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 4.45, 0.0],
				"scale0": [0.60, 1.28, 0.60], "scale1": [0.18, 2.15, 0.18],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 2.6, 0.0],
				"c0": 3, "c1": 2, "hdr": 4.8, "turbulence": 0.58,
				"alpha_in": 0.10, "alpha_out": 0.55, "ease": S.EASE_IN_OUT,
			}),
			# Hero unbinding glint flare as the spirit breaks free
			S.burst({
				"t0": 0.24, "t1": 0.60, "count": 4, "seed_off": 53,
				"pos0": [0.0, 1.35, 0.0], "pos1": [0.0, 2.25, 0.0],
				"scale0": [1.95, 0.42, 1.0], "scale1": [2.75, 0.12, 1.0],
				"c0": 3, "c1": 2, "hdr": 5.8, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.08, "speed": 0.15,
				"stretch": 1.0, "alpha_in": 0.08, "alpha_out": 0.55,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Sinuous ethereal spectral flame tail trailing beneath the rising soul
			S.beam({
				"t0": 0.20, "t1": 0.94, "count": 1, "seed_off": 67,
				"pos0": [0.0, 0.15, 0.0], "pos1": [0.0, 4.15, 0.0],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.2, 0.0],
				"scale0": [0.48, 1.0, 0.48], "scale1": [0.10, 1.0, 0.10],
				"c0": 2, "c1": 1, "hdr": 3.4, "style": S.BEAM_FLAME,
				"speed": 3.8, "swirl": 2.4, "turbulence": 0.42,
				"alpha_in": 0.12, "alpha_out": 0.56, "ease": S.EASE_OUT_QUAD,
			}),
			# Twin ascending calligraphic soul-veil ribbons winding around the ascension
			S.ribbon({
				"t0": 0.22, "t1": 0.92, "count": 2, "seed_off": 83,
				"pos0": [0.0, 0.55, 0.0], "pos1": [0.0, 3.85, 0.0],
				"scale0": [0.72, 0.36, 0.72], "scale1": [1.18, 0.22, 1.18],
				"rot0": [0.15, 0.0, 0.0], "rot1": [0.15, 5.4, 0.0],
				"c0": 3, "c1": 2, "hdr": 4.2, "spread": 0.42, "stretch": 0.62,
				"turbulence": 0.28, "alpha_in": 0.10, "alpha_out": 0.52,
				"ease": S.EASE_OUT_QUAD,
			}),
			# Helical stream of luminous spirit orbs rising in mourning wake
			S.stream({
				"t0": 0.16, "t1": 0.98, "count": 32, "seed_off": 101,
				"pos0": [0.0, 0.45, 0.0], "pos1": [0.0, 4.35, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 5.0, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_HELIX, "spread": 0.88, "speed": 1.6,
				"gravity": 1.65, "drag": 0.65, "swirl": 2.4, "turbulence": 0.35,
				"stretch": 1.0, "life_min": 0.45, "life_max": 0.92,
			}),
			# Faint spirit runes ascending with the soul
			S.stream({
				"t0": 0.20, "t1": 0.94, "count": 18, "seed_off": 131,
				"pos0": [0.0, 0.6, 0.0], "pos1": [0.0, 4.0, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 4.2, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_HELIX, "spread": 1.05, "speed": 1.25,
				"gravity": 1.35, "drag": 0.7, "swirl": -1.8, "turbulence": 0.24,
				"stretch": 1.0, "life_min": 0.48, "life_max": 0.92,
			}),
			# Soft curling pale ectoplasm mist trailing the ascension
			S.stream({
				"t0": 0.22, "t1": 1.0, "count": 22, "seed_off": 163,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.55, 0.0], "pos1": [0.0, 3.6, 0.0],
				"scale0": [0.34, 0.34, 0.34], "scale1": [1.18, 1.18, 1.18],
				"color": "#5C848D", "alpha_in": 0.14, "alpha_out": 0.60,
				"hdr": 0.46, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CYLINDER,
				"spread": 0.62, "speed": 1.25, "gravity": 1.15, "drag": 1.2,
				"swirl": 1.4, "turbulence": 0.42, "stretch": 1.0,
				"life_min": 0.48, "life_max": 0.94,
			}),
			# Serene spectral light climbing with the soul
			S.light({
				"t0": 0.04, "t1": 0.95, "seed_off": 197,
				"pos0": [0.0, 1.05, 0.0], "pos1": [0.0, 3.85, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.8, "light_range": 9.8,
				"alpha_in": 0.14, "alpha_out": 0.58, "ease": S.EASE_IN_OUT,
			}),
		],
	}
