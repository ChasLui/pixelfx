extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "projectiles/cannonball",
	"category": "projectiles",
	"theme": "jar_cannon",
	"duration": 3.0,
	"loop": false,
	"scale": 1.0,
	"hit_time": 0.24,
	"shake": 0.45,
	"origin_y": 0.0,
	"flags": S.FLAG_DIRECTIONAL,
}

static func spec() -> Dictionary:
	return {
		"palette": S.PAL["giants_flame"],
		"layers": [
			# Blinding white-gold muzzle ignition flash
			S.shell({
				"t0": 0.0, "t1": 0.14, "count": 1, "seed_off": 11,
				"pos0": [0.15, 1.05, 0.0], "pos1": [0.65, 1.05, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [1.15, 0.78, 0.78],
				"c0": 3, "c1": 2, "hdr": 6.5, "turbulence": 0.5,
				"alpha_in": 0.08, "alpha_out": 0.65, "ease": S.EASE_OUT_CUBIC,
			}),
			# Anamorphic muzzle flash cross-flare
			S.burst({
				"t0": 0.0, "t1": 0.22, "count": 4, "seed_off": 19,
				"pos0": [0.25, 1.05, 0.0], "pos1": [0.55, 1.05, 0.0],
				"scale0": [2.1, 0.68, 1.0], "scale1": [2.8, 0.2, 1.0],
				"c0": 3, "c1": 2, "hdr": 6.8, "style": S.PARTICLE_FLARE,
				"emit_mode": S.EMIT_SPHERE, "spread": 0.08, "speed": 0.2,
				"alpha_in": 0.05, "alpha_out": 0.6, "life_min": 0.6, "life_max": 1.0,
			}),
			# Roaring cannon muzzle flame tongue shooting along +X
			S.beam({
				"t0": 0.0, "t1": 0.24, "count": 1, "seed_off": 29,
				"pos0": [0.0, 1.05, 0.0], "pos1": [2.4, 1.08, 0.0],
				"scale0": [0.55, 1.0, 0.55], "scale1": [0.18, 1.0, 0.18],
				"c0": 3, "c1": 1, "hdr": 5.2, "style": S.BEAM_FLAME,
				"speed": 6.5, "swirl": 2.2, "turbulence": 0.45,
				"alpha_in": 0.08, "alpha_out": 0.6, "ease": S.EASE_OUT_QUAD,
			}),
			# Heavy black-iron cannonball arcing away from muzzle
			S.solid({
				"t0": 0.02, "t1": 0.62, "count": 1, "seed_off": 47,
				"pos0": [0.2, 1.08, 0.0], "pos1": [6.4, 0.72, 0.0],
				"scale0": [0.32, 0.32, 0.32], "scale1": [0.30, 0.30, 0.30],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 0.0, -9.5],
				"c0": 2, "c1": 1, "hdr": 2.6, "style": S.SOLID_DARK_CORE,
				"dark_core": 1.0, "alpha_in": 0.04, "alpha_out": 0.22,
				"ease": S.EASE_OUT_QUAD,
			}),
			# Glowing ember streak trail left in the ball's wake
			S.stream({
				"t0": 0.02, "t1": 0.62, "count": 32, "seed_off": 71,
				"pos0": [0.25, 1.08, 0.0], "pos1": [5.8, 0.78, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.04, 0.04, 0.04],
				"c0": 3, "c1": 1, "hdr": 4.4, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_LINE, "spread": 0.26, "speed": 2.6,
				"gravity": -2.4, "drag": 1.4, "turbulence": 0.4,
				"stretch": 2.8, "life_min": 0.35, "life_max": 0.8,
			}),
			# Violent hot muzzle spark shower
			S.burst({
				"t0": 0.01, "t1": 0.55, "count": 34, "seed_off": 97,
				"pos0": [0.1, 1.05, 0.0], "pos1": [2.2, 1.15, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 1, "hdr": 5.0, "style": S.PARTICLE_STREAK,
				"emit_mode": S.EMIT_CONE, "spread": 0.52, "speed": 7.8,
				"gravity": -6.5, "drag": 2.2, "turbulence": 0.4,
				"stretch": 3.2, "life_min": 0.3, "life_max": 0.85,
			}),
			# Massive rolling self-shadowed charcoal gunsmoke cloud billowing from muzzle
			S.burst({
				"t0": 0.04, "t1": 1.0, "count": 28, "seed_off": 131,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.3, 1.05, 0.0], "pos1": [2.4, 1.4, 0.0],
				"scale0": [0.38, 0.38, 0.38], "scale1": [1.4, 1.4, 1.4],
				"color": "#1C171B", "c1": 0, "hdr": 0.34,
				"style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_CONE,
				"spread": 0.65, "speed": 3.4, "gravity": 0.75, "drag": 2.6,
				"swirl": 0.9, "turbulence": 0.55, "life_min": 0.65, "life_max": 1.0,
			}),
			# Curled glowing black-powder ash embers tumbling in the gunsmoke
			S.burst({
				"t0": 0.04, "t1": 0.92, "count": 20, "seed_off": 149,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.25, 1.05, 0.0], "pos1": [2.2, 1.25, 0.0],
				"scale0": [0.16, 0.16, 0.16], "scale1": [0.05, 0.05, 0.05],
				"c0": 2, "c1": 1, "hdr": 3.2,
				"style": S.PARTICLE_ASH, "emit_mode": S.EMIT_CONE,
				"spread": 0.7, "speed": 4.2, "gravity": 0.45, "drag": 2.0,
				"swirl": 1.6, "turbulence": 0.65, "life_min": 0.55, "life_max": 0.95,
			}),
			# Ground muzzle-blast Voronoi molten scorch under cannon barrel
			S.decal({
				"t0": 0.02, "t1": 0.72, "count": 1, "seed_off": 157,
				"pos0": [0.6, 0.025, 0.0], "pos1": [0.6, 0.025, 0.0],
				"scale0": [0.7, 1.0, 0.7], "scale1": [2.4, 1.0, 2.4],
				"c0": 1, "c1": 0, "hdr": 3.4, "style": S.DECAL_CRACKS,
				"alpha_in": 0.06, "alpha_out": 0.62, "ease": S.EASE_OUT_QUAD,
			}),
			# Ground muzzle-blast shockwave ring
			S.decal({
				"t0": 0.02, "t1": 0.45, "count": 1, "seed_off": 163,
				"pos0": [0.8, 0.03, 0.0], "pos1": [0.8, 0.03, 0.0],
				"scale0": [0.6, 1.0, 0.6], "scale1": [3.4, 1.0, 3.4],
				"c0": 2, "c1": 1, "hdr": 3.2, "style": S.DECAL_RING,
				"alpha_in": 0.08, "alpha_out": 0.7, "ease": S.EASE_OUT_CUBIC,
			}),
			# Booming orange muzzle light impulse
			S.light({
				"t0": 0.0, "t1": 0.42, "seed_off": 197,
				"pos0": [0.6, 1.1, 0.0], "pos1": [1.4, 1.1, 0.0],
				"c0": 3, "c1": 1, "hdr": 6.0, "light_range": 9.5,
				"alpha_in": 0.06, "alpha_out": 0.75, "ease": S.EASE_OUT_QUAD,
			}),
		],
	}
