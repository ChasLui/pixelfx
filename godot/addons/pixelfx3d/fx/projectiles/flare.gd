extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "projectiles/flare",
	"category": "projectiles",
	"theme": "Bloodflame Mohgwyn Signal Beacon",
	"duration": 4.0,
	"loop": false,
	"scale": 1.0,
	"hit_time": 1.55,
	"shake": 0.16,
	"origin_y": 0.0,
	"flags": 0,
}


static func spec() -> Dictionary:
	return {
		"palette": S.PAL["bloodflame"],
		"layers": [
			# Phase 1: ground launch ignition ring & ascending bloodflame column
			S.decal({
				"t0": 0.0, "t1": 0.30, "count": 1, "seed_off": 11,
				"pos0": [0.0, 0.028, 0.0], "pos1": [0.0, 0.028, 0.0],
				"scale0": [0.45, 1.0, 0.45], "scale1": [2.15, 1.0, 2.15],
				"c0": 3, "c1": 1, "hdr": 3.8, "style": S.DECAL_RING,
				"alpha_in": 0.06, "alpha_out": 0.65, "ease": S.EASE_OUT_QUAD,
			}),
			S.beam({
				"t0": 0.0, "t1": 0.28, "count": 1, "seed_off": 29,
				"pos0": [0.0, 0.06, 0.0], "pos1": [0.10, 4.45, 0.0],
				"scale0": [0.18, 1.0, 0.18], "scale1": [0.055, 1.0, 0.055],
				"c0": 3, "c1": 2, "hdr": 5.4, "style": S.BEAM_FLAME,
				"speed": 8.5, "swirl": 2.2, "turbulence": 0.26,
				"alpha_in": 0.05, "alpha_out": 0.62, "ease": S.EASE_OUT_QUAD,
			}),
			# Phase 2: apex ignition cross-flare, expanding crimson star & halo ribbon
			S.burst({
				"t0": 0.21, "t1": 0.38, "count": 4, "seed_off": 37,
				"pos0": [0.10, 4.45, 0.0], "pos1": [0.10, 4.45, 0.0],
				"scale0": [2.45, 0.90, 1.0], "scale1": [0.24, 0.12, 0.24],
				"c0": 3, "c1": 2, "hdr": 7.4, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.16, "speed": 0.5,
				"stretch": 1.0, "ease": S.EASE_POP, "life_min": 0.55, "life_max": 1.0,
			}),
			S.shell({
				"t0": 0.21, "t1": 0.40, "count": 1, "seed_off": 47,
				"pos0": [0.10, 4.45, 0.0], "pos1": [0.10, 4.45, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [1.55, 1.55, 1.55],
				"c0": 3, "c1": 2, "hdr": 6.8, "turbulence": 0.42,
				"alpha_in": 0.06, "alpha_out": 0.64, "ease": S.EASE_OUT_CUBIC,
			}),
			S.ribbon({
				"t0": 0.22, "t1": 0.56, "count": 2, "seed_off": 59,
				"pos0": [0.10, 4.45, 0.0], "pos1": [0.20, 3.95, 0.04],
				"scale0": [0.55, 0.26, 0.55], "scale1": [2.25, 0.40, 2.25],
				"rot0": [0.32, 0.0, -0.20], "rot1": [0.32, 3.6, -0.20],
				"c0": 3, "c1": 1, "hdr": 4.6, "stretch": 0.58,
				"ease": S.EASE_OUT_CUBIC,
			}),
			# Apex crimson starburst streaks flaring outward when beacon ignites
			S.burst({
				"t0": 0.22, "t1": 0.62, "count": 26, "seed_off": 65,
				"pos0": [0.10, 4.45, 0.0], "pos1": [0.22, 3.95, 0.05],
				"scale0": [0.14, 0.14, 0.14], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "hdr": 5.6, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.22, "speed": 4.6,
				"gravity": -3.6, "drag": 1.8, "stretch": 3.0,
				"life_min": 0.45, "life_max": 0.92,
			}),
			# Phase 3: hanging pulsing bloodflame star slowly descending as it burns
			S.shell({
				"t0": 0.22, "t1": 0.96, "count": 1, "seed_off": 71,
				"pos0": [0.10, 4.45, 0.0], "pos1": [0.35, 2.80, 0.10],
				"scale0": [0.38, 0.38, 0.38], "scale1": [0.18, 0.18, 0.18],
				"c0": 3, "c1": 2, "hdr": 6.6, "turbulence": 0.38,
				"alpha_in": 0.05, "alpha_out": 0.35, "ease": S.EASE_LINEAR,
			}),
			S.stream({
				"t0": 0.22, "t1": 0.94, "count": 10, "seed_off": 97,
				"pos0": [0.10, 4.45, 0.0], "pos1": [0.35, 2.90, 0.10],
				"scale0": [0.76, 0.76, 0.76], "scale1": [0.18, 0.18, 0.18],
				"c0": 3, "c1": 2, "hdr": 6.4, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_LINE, "spread": 0.14, "speed": 0.4,
				"gravity": -0.3, "stretch": 1.0, "life_min": 0.20, "life_max": 0.45,
			}),
			# Dripping incandescent crimson spark curtains falling beneath the beacon
			S.stream({
				"t0": 0.22, "t1": 0.96, "count": 46, "seed_off": 131,
				"pos0": [0.10, 4.38, 0.0], "pos1": [0.35, 2.85, 0.10],
				"scale0": [0.15, 0.15, 0.15], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 1, "hdr": 5.2, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_LINE, "spread": 0.28, "speed": 1.5,
				"gravity": -4.2, "drag": 1.1, "turbulence": 0.42,
				"stretch": 2.8, "life_min": 0.30, "life_max": 0.75,
			}),
			# Crimson-lit dark smoke canopy pooling above the hanging beacon
			S.stream({
				"t0": 0.22, "t1": 1.0, "count": 26, "seed_off": 163,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.10, 4.55, 0.0], "pos1": [0.40, 3.20, 0.10],
				"scale0": [0.34, 0.34, 0.34], "scale1": [1.32, 1.32, 1.32],
				"color": "#4A202A", "c1": 0, "hdr": 0.52,
				"style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_LINE,
				"spread": 0.38, "speed": 0.95, "gravity": 0.78, "drag": 1.6,
				"swirl": 0.75, "turbulence": 0.46, "stretch": 1.0,
				"life_min": 0.45, "life_max": 0.95,
			}),
			# Bright crimson beacon light bathing the stone arena below
			S.light({
				"t0": 0.20, "t1": 0.98, "seed_off": 197,
				"pos0": [0.10, 4.45, 0.0], "pos1": [0.35, 2.80, 0.10],
				"c0": 2, "c1": 1, "hdr": 6.4, "light_range": 13.5,
				"alpha_in": 0.05, "alpha_out": 0.30, "ease": S.EASE_PULSE,
			}),
		],
	}
