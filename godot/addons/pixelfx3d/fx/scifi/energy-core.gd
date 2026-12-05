extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "scifi/energy-core",
	"category": "scifi",
	"theme": "astral_reactor_core",
	"duration": 2.4,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.06,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#18061F", "#7A1D8C", "#EB4CE6", "#FFE6FF"],
		"layers": [
			# Hexagonal reactor containment pad glowing on floor
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [2.4, 1.0, 2.4], "scale1": [2.4, 1.0, 2.4],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.5708, 0.0],
				"c0": 1, "c1": 2, "hdr": 3.2, "style": S.DECAL_HEX,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Beating plasma heart sphere suspended at y=1.35
			S.shell({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 29,
				"pos0": [0.0, 1.35, 0.0], "pos1": [0.0, 1.35, 0.0],
				"scale0": [0.46, 0.46, 0.46], "scale1": [0.68, 0.68, 0.68],
				"rot0": [0.0, 0.0, 0.0], "rot1": [1.5, 6.2832, 0.0],
				"c0": 3, "c1": 2, "hdr": 6.2, "turbulence": 0.65,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_PULSE,
			}),
			# Periodic expanding pulse wave shell thrown on each reactor beat
			S.shell({
				"t0": 0.08, "t1": 0.72, "count": 1, "seed_off": 47,
				"pos0": [0.0, 1.35, 0.0], "pos1": [0.0, 1.35, 0.0],
				"scale0": [0.55, 0.55, 0.55], "scale1": [1.95, 1.95, 1.95],
				"c0": 2, "c1": 1, "hdr": 3.6, "turbulence": 0.35,
				"alpha_in": 0.1, "alpha_out": 0.65, "ease": S.EASE_OUT_CUBIC,
			}),
			# Obsidian dark-iron containment pylons ringing the core
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 6, "seed_off": 71,
				"pos0": [0.0, 1.25, 0.0], "pos1": [0.0, 1.25, 0.0],
				"scale0": [0.14, 0.88, 0.14], "scale1": [0.14, 0.88, 0.14],
				"c0": 2, "c1": 1, "hdr": 2.4, "style": S.SOLID_DARK_CORE,
				"dark_core": 1.0, "emit_mode": S.EMIT_RING, "spread": 1.15,
				"speed": 0.0, "swirl": 0.6, "alpha_in": 0.02, "alpha_out": 0.02,
			}),
			# Twin tilted gyroscopic plasma rings counter-orbiting the core
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 97,
				"pos0": [0.0, 1.35, 0.0], "pos1": [0.0, 1.35, 0.0],
				"scale0": [1.18, 0.24, 1.18], "scale1": [1.18, 0.24, 1.18],
				"rot0": [0.65, 0.0, 0.3], "rot1": [0.65, 6.2832, 0.3],
				"c0": 3, "c1": 2, "hdr": 4.8, "stretch": 0.6, "turbulence": 0.18,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 131,
				"pos0": [0.0, 1.35, 0.0], "pos1": [0.0, 1.35, 0.0],
				"scale0": [1.02, 0.22, 1.02], "scale1": [1.02, 0.22, 1.02],
				"rot0": [-0.7, 6.2832, -0.35], "rot1": [-0.7, 0.0, -0.35],
				"c0": 2, "c1": 1, "hdr": 4.2, "stretch": 0.55, "turbulence": 0.2,
				"alpha_in": 0.02, "alpha_out": 0.02, "ease": S.EASE_LINEAR,
			}),
			# Arcs jumping from core out to the obsidian containment bars
			S.bolts({
				"t0": 0.0, "t1": 1.0, "count": 8, "seed_off": 163,
				"pos0": [0.0, 1.35, 0.0], "pos1": [1.05, 1.35, 0.3],
				"scale0": [0.07, 1.0, 0.07], "scale1": [0.03, 1.0, 0.03],
				"c0": 3, "c1": 2, "hdr": 5.6, "spread": 0.45, "speed": 16.0,
				"turbulence": 0.7, "alpha_in": 0.02, "alpha_out": 0.02,
				"ease": S.EASE_PULSE,
			}),
			# Orbiting energized plasma sparks around the containment field
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 197,
				"pos0": [0.0, 1.35, 0.0], "pos1": [0.0, 1.35, 0.0],
				"scale0": [0.13, 0.13, 0.13], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 4.6, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_ORBIT, "spread": 1.05, "speed": 1.8,
				"swirl": 3.5, "turbulence": 0.3, "life_min": 0.4, "life_max": 0.9,
			}),
			# Pulsing magenta-violet reactor light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 229,
				"pos0": [0.0, 1.4, 0.0], "pos1": [0.0, 1.4, 0.0],
				"c0": 2, "c1": 3, "hdr": 5.2, "light_range": 8.5,
				"ease": S.EASE_PULSE, "alpha_in": 0.02, "alpha_out": 0.02,
			}),
		],
	}
