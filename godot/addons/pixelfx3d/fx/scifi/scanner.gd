extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "scifi/scanner",
	"category": "scifi",
	"theme": "Astral Astrolabe Target Telemetry",
	"duration": 3.2,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#051C10", "#147A3C", "#42E87A", "#DCFFE4"],
		"layers": [
			# Expanding floor hex-telemetry radar disc
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.0, 1.0, 1.0], "scale1": [3.6, 1.0, 3.6],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.5708, 0.0],
				"c0": 1, "c1": 2, "hdr": 3.4, "style": S.DECAL_HEX,
				"alpha_in": 0.06, "alpha_out": 0.45, "ease": S.EASE_OUT_CUBIC,
			}),
			# Crisp floor lock-on perimeter ring
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 19,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [2.2, 1.0, 2.2], "scale1": [2.2, 1.0, 2.2],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -3.1416, 0.0],
				"c0": 2, "c1": 3, "hdr": 3.8, "style": S.DECAL_RUNE,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Primary tomographic laser sweep ring rising from boots to crown
			S.ribbon({
				"t0": 0.0, "t1": 0.56, "count": 1, "seed_off": 29,
				"pos0": [0.0, 0.08, 0.0], "pos1": [0.0, 2.25, 0.0],
				"scale0": [1.18, 0.14, 1.18], "scale1": [1.02, 0.12, 1.02],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 4.7124, 0.0],
				"c0": 3, "c1": 2, "hdr": 5.6, "stretch": 0.55, "turbulence": 0.1,
				"alpha_in": 0.08, "alpha_out": 0.25, "ease": S.EASE_IN_OUT,
			}),
			# Secondary return sweep descending head-to-toe to confirm lock
			S.ribbon({
				"t0": 0.48, "t1": 0.96, "count": 1, "seed_off": 47,
				"pos0": [0.0, 2.25, 0.0], "pos1": [0.0, 0.12, 0.0],
				"scale0": [1.02, 0.12, 1.02], "scale1": [1.22, 0.14, 1.22],
				"rot0": [0.0, 4.7124, 0.0], "rot1": [0.0, 0.0, 0.0],
				"c0": 2, "c1": 3, "hdr": 5.2, "stretch": 0.55, "turbulence": 0.1,
				"alpha_in": 0.08, "alpha_out": 0.28, "ease": S.EASE_IN_OUT,
			}),
			# Tilted rotating outer astrolabe caliper ring
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 67,
				"pos0": [0.0, 1.18, 0.0], "pos1": [0.0, 1.18, 0.0],
				"scale0": [1.55, 0.12, 1.55], "scale1": [1.55, 0.12, 1.55],
				"rot0": [0.35, 0.0, 0.2], "rot1": [0.35, -6.2832, 0.2],
				"c0": 2, "c1": 1, "hdr": 3.4, "stretch": 0.45, "turbulence": 0.08,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Translucent hex wireframe contour illuminating scanned target
			S.shell({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 83,
				"pos0": [0.0, 1.08, 0.0], "pos1": [0.0, 1.08, 0.0],
				"scale0": [0.84, 1.24, 0.84], "scale1": [0.90, 1.30, 0.90],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.2, 0.0],
				"c0": 1, "c1": 2, "hdr": 2.2, "style": 1, "turbulence": 0.22,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Anamorphic target-acquired lens glint at chest apex
			S.burst({
				"t0": 0.44, "t1": 0.72, "count": 4, "seed_off": 101,
				"pos0": [0.0, 1.35, 0.0], "pos1": [0.0, 1.35, 0.0],
				"scale0": [1.85, 0.34, 1.0], "scale1": [2.45, 0.10, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.0, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.08, "speed": 0.1,
				"stretch": 1.0, "alpha_in": 0.06, "alpha_out": 0.58,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Orbiting emerald telemetry rune glyphs
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 131,
				"pos0": [0.0, 1.15, 0.0], "pos1": [0.0, 1.15, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 4.2, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_ORBIT, "spread": 1.32, "speed": 1.1,
				"swirl": 2.0, "turbulence": 0.15, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.9,
			}),
			# Rising biometric scan motes drifting along scan volume
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 157,
				"pos0": [0.0, 0.2, 0.0], "pos1": [0.0, 2.2, 0.0],
				"scale0": [0.11, 0.11, 0.11], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "hdr": 4.4, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_CYLINDER, "spread": 0.95, "speed": 0.85,
				"gravity": 0.65, "drag": 0.6, "swirl": 1.2, "turbulence": 0.18,
				"stretch": 1.0, "life_min": 0.4, "life_max": 0.85,
			}),
			# Crisp emerald-jade telemetry light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 197,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.0, 1.25, 0.0],
				"c0": 2, "c1": 3, "hdr": 3.8, "light_range": 7.6,
				"turbulence": 0.12, "ease": S.EASE_PULSE,
				"alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
