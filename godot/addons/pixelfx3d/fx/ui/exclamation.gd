extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "ui/exclamation",
	"category": "ui",
	"theme": "Tarnished Target-Alert Golden Sigil Spike",
	"duration": 1.4,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.22,
	"shake": 0.18,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["gold_lightning"],
		"layers": [
			# Crisp vertical golden alert exclamation spike hovering above helm
			S.beam({
				"t0": 0.0, "t1": 0.88, "count": 1, "seed_off": 11,
				"pos0": [0.0, 2.34, 0.0], "pos1": [0.0, 3.22, 0.0],
				"scale0": [0.16, 1.0, 0.16], "scale1": [0.06, 1.0, 0.06],
				"c0": 3, "c1": 2, "hdr": 6.2, "style": S.BEAM_LASER,
				"speed": 10.0, "turbulence": 0.08,
				"alpha_in": 0.04, "alpha_out": 0.42, "ease": S.EASE_POP,
			}),
			# Glowing 3D faceted golden dot anchored below the alert spike
			S.solid({
				"t0": 0.0, "t1": 0.90, "count": 1, "seed_off": 23,
				"pos0": [0.0, 2.08, 0.0], "pos1": [0.0, 2.12, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.11, 0.11, 0.11],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 4.7124, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.6, "style": S.SOLID_CRYSTAL,
				"alpha_in": 0.04, "alpha_out": 0.45, "ease": S.EASE_POP,
			}),
			# Expanding golden danger-alert halo ribbon ringing the spike
			S.ribbon({
				"t0": 0.02, "t1": 0.62, "count": 2, "seed_off": 37,
				"pos0": [0.0, 2.65, 0.0], "pos1": [0.0, 2.65, 0.0],
				"scale0": [0.35, 0.14, 0.35], "scale1": [1.55, 0.09, 1.55],
				"rot0": [1.5708, 0.0, 0.0], "rot1": [1.5708, 3.1416, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.4, "spread": 0.22, "stretch": 0.58,
				"alpha_in": 0.04, "alpha_out": 0.54, "ease": S.EASE_OUT_CUBIC,
			}),
			# Immediate anamorphic target-spotted flash star
			S.burst({
				"t0": 0.0, "t1": 0.42, "count": 4, "seed_off": 53,
				"pos0": [0.0, 2.68, 0.0], "pos1": [0.0, 2.68, 0.0],
				"scale0": [2.2, 0.44, 1.0], "scale1": [3.0, 0.10, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.6, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.06, "speed": 0.12,
				"stretch": 1.0, "alpha_in": 0.03, "alpha_out": 0.56,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Sharp radial alert spark streaks snapping off the exclamation mark
			S.burst({
				"t0": 0.02, "t1": 0.72, "count": 28, "seed_off": 71,
				"pos0": [0.0, 2.62, 0.0], "pos1": [0.0, 2.75, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "hdr": 5.8, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.35, "speed": 5.4,
				"gravity": -1.8, "drag": 1.8, "stretch": 3.2,
				"life_min": 0.3, "life_max": 0.85,
			}),
			# Subtle golden warning runes drifting outward from the alert sigil
			S.burst({
				"t0": 0.06, "t1": 0.94, "count": 14, "seed_off": 103,
				"pos0": [0.0, 2.58, 0.0], "pos1": [0.0, 2.95, 0.0],
				"scale0": [0.17, 0.17, 0.17], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 4.6, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_RING, "spread": 0.75, "speed": 1.8,
				"gravity": 0.85, "drag": 1.4, "stretch": 1.0,
				"life_min": 0.4, "life_max": 0.92,
			}),
			# Sharp golden alert light above head
			S.light({
				"t0": 0.0, "t1": 0.84, "seed_off": 197,
				"pos0": [0.0, 2.65, 0.0], "pos1": [0.0, 2.65, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.6, "light_range": 8.4,
				"alpha_in": 0.04, "alpha_out": 0.62, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
