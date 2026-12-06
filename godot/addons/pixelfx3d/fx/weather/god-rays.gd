extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "weather/god-rays",
	"category": "weather",
	"theme": "Sweeping Golden Erdtree Cathedral God-Rays",
	"duration": 10.0,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": 0,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["grace"],
		"layers": [
			# Primary sweeping golden Erdtree cathedral sunbeam bundle melting softly into floor
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 3, "seed_off": 11,
				"pos0": [-0.6, 0.0, 0.5], "pos1": [3.6, 9.5, -2.2],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 0.45, 0.0],
				"scale0": [0.62, 1.0, 0.62], "scale1": [0.92, 1.0, 0.92],
				"c0": 2, "c1": 3, "hdr": 1.18, "style": S.BEAM_PILLAR,
				"spread": 2.35, "swirl": 0.42, "turbulence": 0.20,
				"alpha_in": 0.05, "alpha_out": 0.05, "ease": S.EASE_PULSE,
			}),
			# Warm brilliant golden inner core filament inside the central cathedral shaft
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 23,
				"pos0": [-0.6, 0.0, 0.5], "pos1": [3.6, 9.5, -2.2],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, -0.35, 0.0],
				"scale0": [0.30, 1.0, 0.30], "scale1": [0.46, 1.0, 0.46],
				"c0": 3, "c1": 2, "hdr": 1.38, "style": S.BEAM_PILLAR,
				"swirl": 0.55, "turbulence": 0.14,
				"alpha_in": 0.05, "alpha_out": 0.05, "ease": S.EASE_PULSE,
			}),
			# Flanking sweeping canopy shafts cutting across the far arena stone
			S.beam({
				"t0": 0.0, "t1": 1.0, "count": 2, "seed_off": 41,
				"pos0": [1.8, 0.0, 1.9], "pos1": [5.8, 9.5, -0.9],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 0.32, 0.0],
				"scale0": [0.46, 1.0, 0.46], "scale1": [0.70, 1.0, 0.70],
				"c0": 1, "c1": 2, "hdr": 0.92, "style": S.BEAM_PILLAR,
				"spread": 2.6, "swirl": -0.32, "turbulence": 0.22,
				"alpha_in": 0.05, "alpha_out": 0.05, "ease": S.EASE_IN_OUT,
			}),
			# Sunbeam-illuminated golden dust motes tumbling lazily through the shafts
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 42, "seed_off": 71,
				"pos0": [0.6, 5.6, 0.0], "pos1": [-0.4, 0.45, 0.4],
				"scale0": [0.12, 0.12, 0.12], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 4.2, "style": S.PARTICLE_ORB,
				"emit_mode": S.EMIT_BOX_RAIN, "spread": 7.6, "speed": 0.52,
				"gravity": -0.15, "drag": 1.1, "swirl": 0.48, "turbulence": 0.82,
				"stretch": 1.0, "alpha_in": 0.14, "alpha_out": 0.46,
				"life_min": 0.45, "life_max": 0.94,
			}),
			# Subtle golden Erdtree pollen flecks drifting slowly across the light
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 20, "seed_off": 97,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.4, 6.2, -0.4], "pos1": [-0.4, 0.35, 0.5],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.14, 0.14, 0.14],
				"c0": 2, "c1": 1, "hdr": 2.2, "style": S.PARTICLE_ASH,
				"emit_mode": S.EMIT_BOX_RAIN, "spread": 7.8, "speed": 0.85,
				"gravity": -0.42, "drag": 1.3, "swirl": 0.95, "turbulence": 0.95,
				"stretch": 1.0, "alpha_in": 0.14, "alpha_out": 0.42,
				"life_min": 0.4, "life_max": 0.82,
			}),
			# Bright sunlit golden pool where the main Erdtree ray warms the stone floor
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 127,
				"pos0": [-0.6, 0.025, 0.5], "pos1": [-0.6, 0.025, 0.5],
				"scale0": [5.2, 1.0, 5.2], "scale1": [6.2, 1.0, 6.2],
				"c0": 2, "c1": 3, "hdr": 2.6, "style": S.DECAL_GLOW,
				"alpha_in": 0.05, "alpha_out": 0.05, "ease": S.EASE_PULSE,
			}),
			# Faint sacred Erdtree rune halo softly visible within the sunlit pool
			S.decal({
				"t0": 0.0, "t1": 1.0, "count": 1, "seed_off": 149,
				"pos0": [-0.6, 0.032, 0.5], "pos1": [-0.6, 0.032, 0.5],
				"scale0": [3.0, 1.0, 3.0], "scale1": [3.2, 1.0, 3.2],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 0.7854, 0.0],
				"c0": 1, "c1": 2, "hdr": 1.6, "style": S.DECAL_RUNE,
				"alpha_in": 0.05, "alpha_out": 0.05, "ease": S.EASE_PULSE,
			}),
			# Warm golden Erdtree cathedral ambient light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 197,
				"pos0": [0.5, 4.4, 0.0], "pos1": [0.5, 4.4, 0.0],
				"c0": 2, "c1": 3, "hdr": 3.6, "light_range": 21.0,
				"turbulence": 0.12, "ease": S.EASE_PULSE,
				"alpha_in": 0.05, "alpha_out": 0.05,
			}),
		],
	}
