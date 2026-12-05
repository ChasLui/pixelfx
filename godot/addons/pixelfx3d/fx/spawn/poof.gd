extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "spawn/poof",
	"category": "spawn",
	"theme": "Spirit Ash Summon Vanish Poof",
	"duration": 1.5,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.18,
	"shake": 0.14,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["spirit_ash"],
		"layers": [
			# Crisp silver-cyan implosion/pop shock shell
			S.shell({
				"t0": 0.0, "t1": 0.26, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.98, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [1.52, 1.52, 1.52],
				"c0": 3, "c1": 2, "hdr": 5.8, "turbulence": 0.36,
				"alpha_in": 0.04, "alpha_out": 0.62, "ease": S.EASE_OUT_CUBIC,
			}),
			# Hero anamorphic spirit-bell vanish glint
			S.burst({
				"t0": 0.0, "t1": 0.30, "count": 4, "seed_off": 23,
				"pos0": [0.0, 1.02, 0.0], "pos1": [0.0, 1.08, 0.0],
				"scale0": [2.0, 0.44, 1.0], "scale1": [2.8, 0.12, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.4, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.08, "speed": 0.16,
				"stretch": 1.0, "alpha_in": 0.04, "alpha_out": 0.56,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Calligraphic curling wind-ribbon ring dissipating outward
			S.ribbon({
				"t0": 0.02, "t1": 0.48, "count": 2, "seed_off": 37,
				"pos0": [0.0, 0.92, 0.0], "pos1": [0.0, 1.25, 0.0],
				"scale0": [0.45, 0.22, 0.45], "scale1": [1.85, 0.16, 1.85],
				"rot0": [0.15, 0.0, 0.0], "rot1": [0.15, 3.8, 0.0],
				"c0": 3, "c1": 2, "hdr": 4.2, "spread": 0.28, "stretch": 0.55,
				"turbulence": 0.24, "alpha_in": 0.05, "alpha_out": 0.56,
				"ease": S.EASE_OUT_CUBIC,
			}),
			# Lush billowing self-shadowed spirit-ash puff
			S.burst({
				"t0": 0.01, "t1": 1.0, "count": 28, "seed_off": 53,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.96, 0.0], "pos1": [0.0, 1.48, 0.0],
				"scale0": [0.36, 0.36, 0.36], "scale1": [1.32, 1.32, 1.32],
				"color": "#94B2BC", "alpha_in": 0.06, "alpha_out": 0.62,
				"hdr": 0.52, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_SPHERE,
				"spread": 0.52, "speed": 2.9, "gravity": 0.85, "drag": 2.4,
				"turbulence": 0.48, "stretch": 1.0,
				"life_min": 0.52, "life_max": 1.0,
			}),
			# Crisp radial spirit-ash streak wisps snapping away
			S.burst({
				"t0": 0.01, "t1": 0.46, "count": 24, "seed_off": 71,
				"pos0": [0.0, 0.98, 0.0], "pos1": [0.0, 1.05, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "hdr": 5.4, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.32, "speed": 5.6,
				"gravity": 0.0, "drag": 2.4, "stretch": 3.4,
				"life_min": 0.32, "life_max": 0.85,
			}),
			# Lingering pale ash flakes & spirit runes drifting gently up
			S.burst({
				"t0": 0.04, "t1": 0.96, "count": 16, "seed_off": 97,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 0.92, 0.0], "pos1": [0.0, 1.85, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.06, 0.06, 0.06],
				"c0": 3, "c1": 2, "hdr": 2.0, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.65, "speed": 2.2,
				"gravity": 0.95, "drag": 1.8, "swirl": 1.6, "turbulence": 0.58,
				"stretch": 1.0, "life_min": 0.48, "life_max": 1.0,
			}),
			# Floor pressure ring echoing the spirit vanish
			S.decal({
				"t0": 0.02, "t1": 0.62, "count": 1, "seed_off": 131,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [0.55, 1.0, 0.55], "scale1": [2.9, 1.0, 2.9],
				"c0": 3, "c1": 2, "hdr": 3.2, "style": S.DECAL_RING,
				"alpha_in": 0.05, "alpha_out": 0.58, "ease": S.EASE_OUT_CUBIC,
			}),
			# Cool ethereal vanish light
			S.light({
				"t0": 0.0, "t1": 0.58, "seed_off": 157,
				"pos0": [0.0, 1.08, 0.0], "pos1": [0.0, 1.18, 0.0],
				"c0": 3, "c1": 2, "hdr": 4.8, "light_range": 7.8,
				"alpha_in": 0.04, "alpha_out": 0.65, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
