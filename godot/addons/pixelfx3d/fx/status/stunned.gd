extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "status/stunned",
	"category": "status",
	"theme": "Stance-Break Golden Stagger Stars",
	"duration": 2.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.02,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["gold_lightning"],
		"layers": [
			# Subtle golden stagger shock ring echoing beneath unsteady feet
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.8, 1.0, 1.8], "scale1": [2.4, 1.0, 2.4],
				"c0": 1, "c1": 2, "hdr": 2.8, "style": S.DECAL_RING,
				"alpha_in": 0.05, "alpha_out": 0.48, "ease": S.EASE_PULSE,
			}),
			# Spinning dual golden stance-break concussion ribbons around the helm
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 23,
				"pos0": [0.0, 2.08, 0.0], "pos1": [0.0, 2.12, 0.0],
				"scale0": [0.72, 0.12, 0.72], "scale1": [0.76, 0.12, 0.76],
				"rot0": [0.22, 0.0, 0.12], "rot1": [0.22, 6.2832, 0.12],
				"c0": 3, "c1": 2, "hdr": 5.2, "spread": 0.18, "stretch": 0.58,
				"turbulence": 0.14, "alpha_in": 0.02, "alpha_out": 0.02,
				"ease": S.EASE_LINEAR,
			}),
			# Five faceted 3D golden stagger stars orbiting crisply above the brow
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 5, "seed_off": 37,
				"pos0": [0.0, 2.12, 0.0], "pos1": [0.0, 2.12, 0.0],
				"scale0": [0.14, 0.18, 0.14], "scale1": [0.14, 0.18, 0.14],
				"c0": 3, "c1": 2, "hdr": 5.0, "style": S.SOLID_CRYSTAL,
				"emit_mode": S.EMIT_ORBIT, "spread": 0.68, "speed": 2.4,
				"swirl": 3.4, "alpha_in": 0.04, "alpha_out": 0.04,
				"life_min": 0.9, "life_max": 1.0,
			}),
			# Dazed Fresnel concussion shimmer ringing around the crown
			S.shell({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 53,
				"pos0": [0.0, 2.02, 0.0], "pos1": [0.0, 2.02, 0.0],
				"scale0": [0.46, 0.42, 0.46], "scale1": [0.64, 0.56, 0.64],
				"c0": 3, "c1": 2, "hdr": 3.2, "turbulence": 0.34,
				"alpha_in": 0.06, "alpha_out": 0.48, "ease": S.EASE_PULSE,
			}),
			# Sparkling orbiting starlight flares twinkling along the stagger ring
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 71,
				"pos0": [0.0, 2.10, 0.0], "pos1": [0.0, 2.16, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 5.6, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_ORBIT, "spread": 0.72, "speed": 2.2,
				"swirl": 3.6, "turbulence": 0.22, "stretch": 1.0,
				"life_min": 0.35, "life_max": 0.8,
			}),
			# Golden concussion spark streaks snapping off the stagger orbit
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 101,
				"pos0": [0.0, 2.08, 0.0], "pos1": [0.0, 2.15, 0.0],
				"scale0": [0.12, 0.12, 0.12], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "hdr": 5.4, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_ORBIT, "spread": 0.66, "speed": 3.2,
				"gravity": -1.8, "drag": 1.4, "swirl": 3.4, "stretch": 2.8,
				"life_min": 0.28, "life_max": 0.68,
			}),
			# Warm golden stance-break light above the head
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 197,
				"pos0": [0.0, 2.12, 0.0], "pos1": [0.0, 2.12, 0.0],
				"c0": 3, "c1": 2, "hdr": 4.4, "light_range": 7.2,
				"turbulence": 0.18, "ease": S.EASE_PULSE,
				"alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
