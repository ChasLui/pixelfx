extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "nature/thorns",
	"category": "nature",
	"theme": "Briars of Sin Blood-Thorn Surge",
	"duration": 2.4,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.65,
	"shake": 0.28,
	"origin_y": 0.0,
	"flags": S.FLAG_DIRECTIONAL | S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["bloodflame"],
		"layers": [
			# Racing crimson-cracked earth seam tearing forward along +X
			S.decal({
				"t0": 0.0, "t1": 0.88,
				"pos0": [0.55, 0.03, 0.0], "pos1": [2.45, 0.03, 0.0],
				"scale0": [1.1, 1.0, 0.75], "scale1": [5.1, 1.0, 1.65],
				"c0": 1, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.35,
				"hdr": 3.6, "style": S.DECAL_CRACKS, "ease": S.EASE_OUT_QUAD,
			}),
			# Wave 1: initial hooked obsidian-crimson briar thorns punching upward
			S.solid({
				"t0": 0.06, "t1": 0.78, "count": 4, "seed_off": 23,
				"pos0": [0.8, -0.15, 0.0], "pos1": [0.85, 0.04, 0.0],
				"scale0": [0.14, 0.15, 0.14], "scale1": [0.22, 1.05, 0.22],
				"rot0": [0.0, 0.0, -0.32], "rot1": [0.0, 0.0, -0.38],
				"c0": 1, "c1": 2, "dark_core": 1.0,
				"alpha_in": 0.06, "alpha_out": 0.18,
				"hdr": 3.4, "style": S.SOLID_BLADE,
				"emit_mode": S.EMIT_RING, "spread": 0.28, "speed": 0.0,
				"ease": S.EASE_POP,
			}),
			# Wave 2: larger mid-row hooked blood-thorns surging higher
			S.solid({
				"t0": 0.14, "t1": 0.82, "count": 5, "seed_off": 53,
				"pos0": [1.95, -0.15, 0.0], "pos1": [2.0, 0.05, 0.0],
				"scale0": [0.16, 0.18, 0.16], "scale1": [0.28, 1.55, 0.28],
				"rot0": [0.0, 0.2, -0.28], "rot1": [0.0, 0.2, -0.34],
				"c0": 1, "c1": 2, "dark_core": 1.0,
				"alpha_in": 0.06, "alpha_out": 0.18,
				"hdr": 3.6, "style": S.SOLID_BLADE,
				"emit_mode": S.EMIT_RING, "spread": 0.36, "speed": 0.0,
				"ease": S.EASE_POP,
			}),
			# Wave 3: culminating colossal briar crown punching skyward
			S.solid({
				"t0": 0.22, "t1": 0.86, "count": 6, "seed_off": 89,
				"pos0": [3.25, -0.2, 0.0], "pos1": [3.3, 0.06, 0.0],
				"scale0": [0.2, 0.2, 0.2], "scale1": [0.36, 2.15, 0.36],
				"rot0": [0.0, 0.4, -0.24], "rot1": [0.0, 0.4, -0.3],
				"c0": 1, "c1": 3, "dark_core": 1.0,
				"alpha_in": 0.06, "alpha_out": 0.2,
				"hdr": 4.0, "style": S.SOLID_BLADE,
				"emit_mode": S.EMIT_RING, "spread": 0.45, "speed": 0.0,
				"ease": S.EASE_POP,
			}),
			# Dark-core Briars of Sin bloodflame crescent sweeping over the thorn wave
			S.ribbon({
				"t0": 0.12, "t1": 0.62, "count": 2, "seed_off": 97,
				"pos0": [0.75, 0.65, 0.0], "pos1": [3.35, 1.25, 0.0],
				"scale0": [0.95, 0.38, 0.95], "scale1": [2.25, 0.52, 1.85],
				"rot0": [0.25, -0.6, 0.15], "rot1": [-0.15, 1.2, -0.2],
				"c0": 2, "c1": 3, "dark_core": 1.0,
				"alpha_in": 0.08, "alpha_out": 0.42,
				"hdr": 4.2, "arc_span": 0.9, "stretch": 0.55,
				"turbulence": 0.35, "ease": S.EASE_OUT_CUBIC,
			}),
			# Glossy arterial blood-briar splatters spraying off each eruption
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.08, "t1": 0.72, "count": 28, "seed_off": 113,
				"pos0": [0.7, 0.25, 0.0], "pos1": [3.4, 0.65, 0.0],
				"scale0": [0.20, 0.20, 0.20], "scale1": [0.08, 0.08, 0.08],
				"c0": 2, "c1": 1, "alpha_in": 0.06, "alpha_out": 0.42,
				"hdr": 1.8, "style": S.PARTICLE_BLOOD,
				"emit_mode": S.EMIT_LINE, "spread": 0.55, "speed": 4.4,
				"gravity": -10.5, "drag": 0.9, "life_min": 0.4, "life_max": 0.9,
			}),
			# Erupting dark dirt & ash mist rolling out along the briar seam
			S.burst({
				"batch_mode": S.MODE_ALPHA,
				"t0": 0.06, "t1": 0.94, "count": 26, "seed_off": 151,
				"pos0": [0.6, 0.2, 0.0], "pos1": [3.5, 0.45, 0.0],
				"scale0": [0.42, 0.42, 0.42], "scale1": [1.3, 1.3, 1.3],
				"c0": 0, "c1": 1, "alpha_in": 0.08, "alpha_out": 0.55,
				"hdr": 0.45, "style": S.PARTICLE_SMOKE,
				"emit_mode": S.EMIT_LINE, "spread": 0.6, "speed": 2.4,
				"gravity": -0.4, "drag": 1.8, "turbulence": 0.45,
				"life_min": 0.5, "life_max": 1.0,
			}),
			# Crimson thorn glints & sparks racing up the spikes
			S.burst({
				"batch_mode": S.MODE_ADD,
				"t0": 0.1, "t1": 0.68, "count": 22, "seed_off": 181,
				"pos0": [0.75, 0.45, 0.0], "pos1": [3.4, 1.5, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.45,
				"hdr": 4.4, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_LINE, "spread": 0.5, "speed": 4.2,
				"gravity": -4.0, "drag": 1.4, "stretch": 2.5,
				"life_min": 0.35, "life_max": 0.85,
			}),
			# Bloodflame briar surge light travelling forward
			S.light({
				"t0": 0.06, "t1": 0.82,
				"pos0": [0.8, 0.75, 0.0], "pos1": [3.3, 1.25, 0.0],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.45,
				"hdr": 4.2, "turbulence": 0.22, "light_range": 8.0,
				"ease": S.EASE_OUT_QUAD,
			}),
		],
	}
