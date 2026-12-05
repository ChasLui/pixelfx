extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "weather/clouds",
	"category": "weather",
	"theme": "Leyndell Twilight Low-Hanging Cloud Banks",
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
		"palette": ["#101524", "#2E3C5C", "#7C92B8", "#DCE6F7"],
		"layers": [
			# Upper billowing twilight storm-cloud canopy drifting slowly across sky
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 28, "seed_off": 11,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [-7.5, 7.2, 0.0], "pos1": [7.5, 7.4, 0.0],
				"scale0": [2.2, 2.2, 2.2], "scale1": [3.8, 3.8, 3.8],
				"color": "#26334F", "alpha_in": 0.22, "alpha_out": 0.35,
				"hdr": 0.58, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_LINE,
				"spread": 4.2, "speed": 0.55, "gravity": 0.04, "drag": 0.6,
				"turbulence": 0.32, "stretch": 1.0,
				"life_min": 0.55, "life_max": 0.95,
			}),
			# Mid-altitude silver-rimmed Leyndell cloud strata catching twilight glow
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 29,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [-6.8, 5.6, -1.2], "pos1": [6.8, 5.8, 1.2],
				"scale0": [1.85, 1.85, 1.85], "scale1": [3.2, 3.2, 3.2],
				"color": "#5D7399", "alpha_in": 0.22, "alpha_out": 0.38,
				"hdr": 0.66, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_LINE,
				"spread": 3.8, "speed": 0.68, "gravity": 0.02, "drag": 0.6,
				"turbulence": 0.38, "stretch": 1.0,
				"life_min": 0.5, "life_max": 0.92,
			}),
			# Low-hanging mountain-ridge vapour wisps skimming beneath the deck
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 47,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [-6.0, 4.1, 0.4], "pos1": [6.0, 4.3, -0.4],
				"scale0": [1.35, 1.35, 1.35], "scale1": [2.45, 2.45, 2.45],
				"color": "#8CA3C4", "alpha_in": 0.24, "alpha_out": 0.42,
				"hdr": 0.62, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_LINE,
				"spread": 3.5, "speed": 0.78, "gravity": -0.02, "drag": 0.7,
				"turbulence": 0.42, "stretch": 1.0,
				"life_min": 0.48, "life_max": 0.9,
			}),
			# Subtle silver moonlight canopy rim-glow filtering above the clouds
			S.shell({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 67,
				"pos0": [0.0, 7.6, -1.8], "pos1": [0.0, 7.6, -1.8],
				"scale0": [6.2, 1.4, 5.2], "scale1": [6.8, 1.55, 5.6],
				"c0": 2, "c1": 3, "hdr": 0.95, "turbulence": 0.32,
				"alpha_in": 0.05, "alpha_out": 0.05, "ease": S.EASE_PULSE,
			}),
			# Soft crepuscular moonlight shafts piercing breaks in the cloud cover
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 89,
				"pos0": [-0.8, 0.0, 0.6], "pos1": [2.8, 9.5, -2.0],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 0.25, 0.0],
				"scale0": [0.72, 1.0, 0.72], "scale1": [1.05, 1.0, 1.05],
				"c0": 2, "c1": 3, "hdr": 0.78, "style": S.BEAM_PILLAR,
				"spread": 3.2, "swirl": 0.22, "turbulence": 0.18,
				"alpha_in": 0.05, "alpha_out": 0.05, "ease": S.EASE_PULSE,
			}),
			# Faint silver dappled cloud-break glow across the arena stone
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 127,
				"pos0": [-0.5, 0.025, 0.4], "pos1": [0.5, 0.025, 0.2],
				"scale0": [6.5, 1.0, 6.5], "scale1": [7.5, 1.0, 7.5],
				"c0": 1, "c1": 2, "hdr": 1.1, "style": S.DECAL_GLOW,
				"alpha_in": 0.05, "alpha_out": 0.05, "ease": S.EASE_PULSE,
			}),
			# Cool twilight overcast sky illumination
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 197,
				"pos0": [0.0, 6.4, 0.0], "pos1": [0.0, 6.4, 0.0],
				"c0": 2, "c1": 3, "hdr": 2.4, "light_range": 20.0,
				"turbulence": 0.14, "ease": S.EASE_PULSE,
				"alpha_in": 0.05, "alpha_out": 0.05,
			}),
		],
	}
