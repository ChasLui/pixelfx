extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "weather/aurora",
	"category": "weather",
	"theme": "siofra-celestial-aurora",
	"duration": 12.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": ["#0D243B", "#1E9E7A", "#68E8FF", "#F0FFF8"],
		"layers": [
			# Primary high-altitude undulating celestial aurora ribbon
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 11,
				"pos0": [0.0, 7.6, -2.8], "pos1": [0.0, 8.1, -2.4],
				"scale0": [8.6, 2.2, 8.6], "scale1": [9.4, 2.5, 9.4],
				"rot0": [0.18, -0.55, 0.10], "rot1": [0.18, 0.55, -0.10],
				"c0": 2, "c1": 3, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 3.8, "stretch": 0.85, "turbulence": 0.65,
				"ease": S.EASE_IN_OUT,
			}),
			# Secondary deeper emerald-gold aurora curtain sweeping behind
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 23,
				"pos0": [0.8, 8.8, -4.2], "pos1": [-0.8, 8.3, -3.8],
				"scale0": [10.2, 2.6, 10.2], "scale1": [9.2, 2.2, 9.2],
				"rot0": [0.22, 0.65, -0.12], "rot1": [0.22, -0.65, 0.12],
				"c0": 1, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 3.0, "stretch": 0.85, "turbulence": 0.72,
				"ease": S.EASE_IN_OUT,
			}),
			# Lower shimmering ribbon edge pulsing in pale glintstone cyan
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 37,
				"pos0": [-0.6, 6.4, -1.8], "pos1": [0.6, 6.9, -2.0],
				"scale0": [7.2, 1.5, 7.2], "scale1": [7.8, 1.8, 7.8],
				"rot0": [0.12, -0.4, -0.08], "rot1": [0.12, 0.4, 0.08],
				"c0": 3, "c1": 1, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 3.4, "stretch": 0.75, "turbulence": 0.58,
				"ease": S.EASE_PULSE,
			}),
			# Celestial iridescent violet-teal upper veil sweeping behind
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "seed_off": 43,
				"pos0": [0.4, 9.2, -4.8], "pos1": [-0.4, 8.8, -4.4],
				"scale0": [10.6, 2.2, 10.6], "scale1": [9.8, 2.0, 9.8],
				"rot0": [0.24, -0.35, 0.14], "rot1": [0.24, 0.35, -0.14],
				"color": "#7B68EE", "alpha_in": 0.08, "alpha_out": 0.08,
				"hdr": 2.4, "stretch": 0.88, "turbulence": 0.78,
				"ease": S.EASE_IN_OUT,
			}),
			# Vertical celestial light-curtain strands descending from the ribbons
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 7, "seed_off": 53,
				"pos0": [0.0, 5.2, -3.0], "pos1": [0.0, 10.4, -3.0],
				"scale0": [0.65, 1.0, 0.65], "scale1": [0.82, 1.0, 0.82],
				"c0": 1, "c1": 2, "alpha_in": 0.06, "alpha_out": 0.06,
				"hdr": 2.5, "style": S.BEAM_PILLAR, "spread": 6.0,
				"swirl": 0.65, "turbulence": 0.42, "ease": S.EASE_PULSE,
			}),
			# High-altitude drifting stardust glints across the night sky
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 36, "seed_off": 71,
				"pos0": [0.0, 7.8, -1.0], "pos1": [0.0, 5.8, -1.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 2, "alpha_in": 0.14, "alpha_out": 0.45,
				"hdr": 4.6, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_BOX_RAIN,
				"spread": 10.0, "speed": 0.35, "gravity": -0.12, "drag": 0.8,
				"swirl": 0.45, "turbulence": 0.6, "life_min": 0.45, "life_max": 0.95,
			}),
			# Celestial emerald-cyan skylight bathing the boss arena
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 89,
				"pos0": [0.0, 6.8, -1.5], "pos1": [0.0, 6.8, -1.5],
				"c0": 2, "c1": 1, "alpha_in": 0.05, "alpha_out": 0.05,
				"hdr": 2.8, "light_range": 20.0, "turbulence": 0.18,
				"ease": S.EASE_PULSE,
			}),
		],
	}
