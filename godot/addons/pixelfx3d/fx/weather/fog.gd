extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "weather/fog",
	"category": "weather",
	"theme": "Haunted Liurnia Lake Ground Mist",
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
		"palette": ["#12171F", "#384759", "#8298AD", "#D6E4F0"],
		"layers": [
			# Dense low-hugging Liurnia ground mist rolling across the flagstones
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 32, "seed_off": 11,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [-5.2, 0.42, 0.0], "pos1": [5.2, 0.55, 0.0],
				"scale0": [1.45, 1.45, 1.45], "scale1": [2.85, 2.85, 2.85],
				"color": "#506378", "alpha_in": 0.22, "alpha_out": 0.42,
				"hdr": 0.55, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_LINE,
				"spread": 4.4, "speed": 0.58, "gravity": 0.04, "drag": 0.7,
				"turbulence": 0.36, "stretch": 1.0,
				"life_min": 0.52, "life_max": 0.94,
			}),
			# Mid-height haunted spectral fog veils weaving around waist level
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 29,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [-4.8, 1.25, -0.8], "pos1": [4.8, 1.45, 0.8],
				"scale0": [1.25, 1.25, 1.25], "scale1": [2.45, 2.45, 2.45],
				"color": "#7B92A8", "alpha_in": 0.24, "alpha_out": 0.44,
				"hdr": 0.62, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_LINE,
				"spread": 4.2, "speed": 0.72, "gravity": 0.06, "drag": 0.75,
				"swirl": 0.35, "turbulence": 0.42, "stretch": 1.0,
				"life_min": 0.48, "life_max": 0.9,
			}),
			# Thin moonlit upper haze drifting slowly above head height
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 47,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [-4.5, 2.55, 0.0], "pos1": [4.5, 2.75, 0.0],
				"scale0": [1.35, 1.35, 1.35], "scale1": [2.6, 2.6, 2.6],
				"color": "#9DB2C7", "alpha_in": 0.25, "alpha_out": 0.45,
				"hdr": 0.56, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_LINE,
				"spread": 4.6, "speed": 0.62, "gravity": 0.05, "drag": 0.8,
				"turbulence": 0.38, "stretch": 1.0,
				"life_min": 0.5, "life_max": 0.92,
			}),
			# Pale suspended moonlight mist droplets glistening in the damp air
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 24, "seed_off": 71,
				"pos0": [0.0, 2.4, 0.0], "pos1": [0.0, 0.35, 0.0],
				"scale0": [0.10, 0.10, 0.10], "scale1": [0.025, 0.025, 0.025],
				"c0": 3, "c1": 2, "hdr": 3.4, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_BOX_RAIN, "spread": 8.8, "speed": 0.42,
				"gravity": -0.06, "drag": 1.2, "swirl": 0.45, "turbulence": 0.65,
				"stretch": 1.0, "alpha_in": 0.18, "alpha_out": 0.42,
				"life_min": 0.42, "life_max": 0.88,
			}),
			# Haunted moonlit mist reflection pooling across the damp arena floor
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 103,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [7.5, 1.0, 7.5], "scale1": [8.4, 1.0, 8.4],
				"c0": 1, "c1": 2, "hdr": 1.35, "style": S.DECAL_GLOW,
				"alpha_in": 0.05, "alpha_out": 0.05, "ease": S.EASE_PULSE,
			}),
			# Subtle misty lakeside water-edge shimmer ripple on the stone
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 127,
				"pos0": [0.0, 0.032, 0.0], "pos1": [0.0, 0.032, 0.0],
				"scale0": [3.4, 1.0, 3.4], "scale1": [5.8, 1.0, 5.8],
				"c0": 2, "c1": 3, "hdr": 1.2, "style": S.DECAL_RIPPLE,
				"alpha_in": 0.12, "alpha_out": 0.48, "ease": S.EASE_OUT_QUAD,
			}),
			# Ghostly Liurnia moonlit mist ambience light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 197,
				"pos0": [0.0, 2.4, 0.0], "pos1": [0.0, 2.4, 0.0],
				"c0": 2, "c1": 3, "hdr": 2.4, "light_range": 19.0,
				"turbulence": 0.12, "ease": S.EASE_PULSE,
				"alpha_in": 0.05, "alpha_out": 0.05,
			}),
		],
	}
