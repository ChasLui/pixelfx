extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "transitions/diamond-wipe",
	"category": "transitions",
	"theme": "Obsidian-Gold Faceted Rhombus Portal",
	"duration": 2.0,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.98,
	"shake": 0.24,
	"origin_y": 0.0,
	"flags": S.FLAG_SCREEN | S.FLAG_DARK_CORE,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#09070F", "#382914", "#D9A83E", "#FFF8DC"],
		"layers": [
			# Central obsidian-gold faceted rhombus expanding to fill the frame
			S.solid({
				"t0": 0.0, "t1": 0.58, "count": 1, "seed_off": 11,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.22, 0.34, 0.22], "scale1": [3.2, 3.8, 2.2],
				"rot0": [0.0, 0.0, 0.7854], "rot1": [0.0, 1.5708, 0.7854],
				"c0": 2, "c1": 3, "hdr": 4.2, "style": S.SOLID_DARK_CORE,
				"dark_core": 1.0, "alpha_in": 0.08, "alpha_out": 0.25,
				"ease": S.EASE_OUT_CUBIC,
			}),
			# Twin tilted calligraphic golden bevel ribbons framing the diamond edges
			S.ribbon({
				"t0": 0.06, "t1": 0.92, "count": 2, "seed_off": 29,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.65, 0.24, 0.65], "scale1": [3.6, 0.28, 3.6],
				"rot0": [0.7854, 0.0, 0.7854], "rot1": [0.7854, 3.1416, 0.7854],
				"c0": 3, "c1": 2, "hdr": 5.4, "spread": 0.35, "stretch": 0.62,
				"dark_core": 0.85, "alpha_in": 0.08, "alpha_out": 0.45,
				"ease": S.EASE_OUT_CUBIC,
			}),
			# Mid-wipe faceted Fresnel crystal flash shell
			S.shell({
				"t0": 0.36, "t1": 0.74, "count": 1, "seed_off": 47,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.85, 1.05, 0.85], "scale1": [3.8, 3.0, 3.8],
				"c0": 3, "c1": 2, "hdr": 5.0, "style": 1, "turbulence": 0.32,
				"alpha_in": 0.06, "alpha_out": 0.58, "ease": S.EASE_OUT_CUBIC,
			}),
			# Hero mid-wipe anamorphic diamond-facet flare
			S.burst({
				"t0": 0.38, "t1": 0.68, "count": 4, "seed_off": 61,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [2.8, 0.54, 1.0], "scale1": [3.9, 0.14, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.6, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.08, "speed": 0.16,
				"stretch": 1.0, "alpha_in": 0.05, "alpha_out": 0.58,
				"life_min": 0.65, "life_max": 1.0,
			}),
			# Bursting ring of 3D faceted golden diamond shards opening the portal
			S.solid({
				"t0": 0.42, "t1": 0.98, "count": 16, "seed_off": 83,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.22, 0.36, 0.14], "scale1": [0.08, 0.14, 0.06],
				"c0": 2, "c1": 3, "hdr": 4.2, "style": S.SOLID_CRYSTAL,
				"dark_core": 0.65, "emit_mode": S.EMIT_RING, "spread": 0.85,
				"speed": 5.8, "drag": 1.4, "swirl": 1.4,
				"life_min": 0.55, "life_max": 1.0,
			}),
			# Sharp golden facet-edge sparks spraying radially
			S.burst({
				"t0": 0.40, "t1": 0.94, "count": 30, "seed_off": 113,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 5.6, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_RING, "spread": 0.95, "speed": 6.2,
				"drag": 1.7, "stretch": 3.0, "life_min": 0.35, "life_max": 0.88,
			}),
			# Swirling royal golden runes trailing the receding portal
			S.stream({
				"t0": 0.14, "t1": 0.98, "count": 20, "seed_off": 149,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "hdr": 4.6, "style": S.PARTICLE_RUNE,
				"emit_mode": S.EMIT_ORBIT, "spread": 1.85, "speed": 2.0,
				"swirl": 2.4, "turbulence": 0.22, "stretch": 1.0,
				"life_min": 0.4, "life_max": 0.88,
			}),
			# Royal obsidian-gold transition light
			S.light({
				"t0": 0.04, "t1": 0.95, "seed_off": 197,
				"pos0": [0.0, 1.45, 0.0], "pos1": [0.0, 1.45, 0.0],
				"c0": 2, "c1": 3, "hdr": 5.6, "light_range": 11.0,
				"ease": S.EASE_PULSE,
			}),
		],
	}
