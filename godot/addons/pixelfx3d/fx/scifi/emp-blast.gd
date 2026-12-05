extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "scifi/emp-blast",
	"category": "scifi",
	"theme": "nokron_emp_pulse",
	"duration": 3.0,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.45,
	"shake": 0.42,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["scifi_gold"],
		"layers": [
			# Phase 1: Ticking astral disc charge sitting on the floor before pop
			S.solid({
				"t0": 0.0, "t1": 0.17, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.25, 0.0], "pos1": [0.0, 0.35, 0.0],
				"scale0": [0.28, 0.18, 0.28], "scale1": [0.36, 0.24, 0.36],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 6.2832, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.2, "style": S.SOLID_DARK_CORE,
				"dark_core": 1.0, "alpha_in": 0.08, "alpha_out": 0.15,
				"ease": S.EASE_PULSE,
			}),
			# Imploding charge sparks sucked into the EMP core right before detonation
			S.burst({
				"t0": 0.0, "t1": 0.17, "count": 24, "seed_off": 29,
				"pos0": [0.0, 0.4, 0.0], "pos1": [0.0, 0.4, 0.0],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 5.0, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_IMPLODE, "spread": 1.6, "speed": 4.8,
				"swirl": 2.4, "life_min": 0.65, "life_max": 1.0,
			}),
			# Phase 2: Blinding white core pop
			S.shell({
				"t0": 0.15, "t1": 0.32, "count": 1, "seed_off": 47,
				"pos0": [0.0, 0.55, 0.0], "pos1": [0.0, 0.65, 0.0],
				"scale0": [0.25, 0.25, 0.25], "scale1": [1.85, 1.85, 1.85],
				"c0": 3, "c1": 2, "hdr": 6.8, "turbulence": 0.3,
				"alpha_in": 0.06, "alpha_out": 0.65, "ease": S.EASE_OUT_CUBIC,
			}),
			# Massive iridescent Fresnel contact-lit hex EMP shockwave dome swelling across the arena
			S.shell({
				"t0": 0.16, "t1": 0.72, "count": 1, "seed_off": 71,
				"pos0": [0.0, 0.2, 0.0], "pos1": [0.0, 0.2, 0.0],
				"scale0": [0.45, 0.45, 0.45], "scale1": [4.6, 3.8, 4.6],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.2, 0.0],
				"c0": 2, "c1": 1, "hdr": 4.8, "style": 1, "turbulence": 0.55,
				"alpha_in": 0.06, "alpha_out": 0.55, "ease": S.EASE_OUT_CUBIC,
			}),
			# Cyan-gold anamorphic EMP detonation cross-flare
			S.burst({
				"t0": 0.15, "t1": 0.56, "count": 5, "seed_off": 83,
				"pos0": [0.0, 0.75, 0.0], "pos1": [0.0, 0.85, 0.0],
				"scale0": [3.2, 0.85, 1.0], "scale1": [4.6, 0.22, 1.0],
				"c0": 3, "c1": 2, "hdr": 7.4, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.1, "speed": 0.15,
				"alpha_in": 0.05, "alpha_out": 0.6, "life_min": 0.65, "life_max": 1.0,
			}),
			# Expanding Nokron astrolabe hex-grid shock pulse along the stone floor
			S.decal({
				"t0": 0.16, "t1": 0.85, "count": 1, "seed_off": 97,
				"pos0": [0.0, 0.03, 0.0], "pos1": [0.0, 0.03, 0.0],
				"scale0": [0.6, 1.0, 0.6], "scale1": [6.8, 1.0, 6.8],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 1.2, 0.0],
				"c0": 2, "c1": 3, "hdr": 4.8, "style": S.DECAL_HEX,
				"alpha_in": 0.06, "alpha_out": 0.55, "ease": S.EASE_OUT_CUBIC,
			}),
			# Magenta-fringed chromatic shockwave ribbon expanding horizontally
			S.ribbon({
				"t0": 0.17, "t1": 0.68, "count": 2, "seed_off": 131,
				"pos0": [0.0, 0.65, 0.0], "pos1": [0.0, 0.85, 0.0],
				"scale0": [0.6, 0.35, 0.6], "scale1": [4.4, 0.18, 4.4],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 5.2, 0.0],
				"color": "#FF5AD8", "c1": 2, "hdr": 4.4, "stretch": 0.5,
				"turbulence": 0.45, "alpha_in": 0.08, "alpha_out": 0.6,
				"ease": S.EASE_OUT_CUBIC,
			}),
			# Crawling electric arcs snapping across the EMP dome perimeter
			S.bolts({
				"t0": 0.18, "t1": 0.78, "count": 12, "seed_off": 163,
				"pos0": [-2.2, 1.4, -0.6], "pos1": [2.2, 0.8, 0.6],
				"scale0": [0.09, 1.0, 0.09], "scale1": [0.03, 1.0, 0.03],
				"c0": 3, "c1": 2, "hdr": 5.8, "spread": 1.15, "speed": 22.0,
				"turbulence": 0.85, "alpha_in": 0.05, "alpha_out": 0.5,
				"ease": S.EASE_PULSE,
			}),
			# Phase 3: Shorted-out dead pixel runes & glowing ash drifting down
			S.burst({
				"t0": 0.45, "t1": 1.0, "count": 36, "seed_off": 197,
				"pos0": [0.0, 1.8, 0.0], "pos1": [0.0, 0.2, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 2, "c1": 1, "hdr": 4.0, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_SPHERE, "spread": 2.4, "speed": 2.2,
				"gravity": -3.2, "drag": 1.6, "turbulence": 0.55,
				"life_min": 0.45, "life_max": 1.0,
			}),
			# High-energy cyan EMP discharge light
			S.light({
				"t0": 0.15, "t1": 0.82, "seed_off": 229,
				"pos0": [0.0, 1.4, 0.0], "pos1": [0.0, 1.4, 0.0],
				"c0": 3, "c1": 2, "hdr": 6.6, "light_range": 12.0,
				"alpha_in": 0.05, "alpha_out": 0.65, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
