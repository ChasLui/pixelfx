extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "spawn/poof",
	"category": "spawn",
	"theme": "spirit_vanish_poof",
	"duration": 1.5,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.08,
	"shake": 0.12,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["spirit_ash"],
		"layers": [
			# Instantaneous crisp white pop flash
			S.shell({
				"t0": 0.0, "t1": 0.22, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 1.0, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [1.35, 1.35, 1.35],
				"c0": 3, "c1": 2, "hdr": 6.0, "turbulence": 0.35,
				"alpha_in": 0.06, "alpha_out": 0.65, "ease": S.EASE_OUT_CUBIC,
			}),
			# Soft volumetric ring of billowing pale smoke balls bursting outward
			S.burst({
				"t0": 0.02, "t1": 1.0, "count": 24, "seed_off": 29,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 1.35, 0.0],
				"scale0": [0.34, 0.34, 0.34], "scale1": [1.18, 1.18, 1.18],
				"color": "#B8C4D4", "c1": 0, "hdr": 0.5,
				"style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.35, "speed": 3.4, "gravity": 1.1, "drag": 2.8,
				"swirl": 0.8, "turbulence": 0.45, "life_min": 0.55, "life_max": 1.0,
			}),
			# Crisp radial speed-line streaks snapping out between the smoke balls
			S.burst({
				"t0": 0.01, "t1": 0.42, "count": 20, "seed_off": 47,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 0.95, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 5.2, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.45, "speed": 6.4,
				"gravity": 0.0, "drag": 2.4, "stretch": 3.8,
				"life_min": 0.35, "life_max": 0.85,
			}),
			# Little golden twinkle stars spinning off from the vanish cloud
			S.burst({
				"t0": 0.04, "t1": 0.85, "count": 14, "seed_off": 71,
				"pos0": [0.0, 0.95, 0.0], "pos1": [0.0, 1.25, 0.0],
				"scale0": [0.28, 0.28, 0.28], "scale1": [0.04, 0.04, 0.04],
				"color": "#FFE066", "c1": 3, "hdr": 5.6,
				"style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.4, "speed": 4.2, "gravity": -1.8, "drag": 1.9,
				"swirl": 1.8, "life_min": 0.45, "life_max": 0.95,
			}),
			# Ground vanish air-puff shockwave ring
			S.decal({
				"t0": 0.02, "t1": 0.55, "count": 1, "seed_off": 97,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.5, 1.0, 0.5], "scale1": [2.6, 1.0, 2.6],
				"c0": 3, "c1": 2, "hdr": 2.8, "style": S.DECAL_RING,
				"alpha_in": 0.08, "alpha_out": 0.65, "ease": S.EASE_OUT_CUBIC,
			}),
			# Quick pop light flash
			S.light({
				"t0": 0.0, "t1": 0.38, "seed_off": 131,
				"pos0": [0.0, 1.0, 0.0], "pos1": [0.0, 1.2, 0.0],
				"c0": 3, "c1": 2, "hdr": 4.6, "light_range": 6.8,
				"alpha_in": 0.06, "alpha_out": 0.72, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
