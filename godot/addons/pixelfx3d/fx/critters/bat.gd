extends RefCounted

const S = preload("res://addons/pixelfx3d/core/schema.gd")

const META := {
	"id": "critters/bat",
	"category": "critters",
	"theme": "Nokron Crypt Spectral Bats",
	"duration": 2.4,
	"loop": true,
	"scale": 1.0,
	"hit_time": -1.0,
	"shake": 0.0,
	"origin_y": 0.0,
	"flags": S.FLAG_DARK_CORE,
}


static func spec() -> Dictionary:
	return {
		"palette": ["#09040E", "#3B1248", "#A84CE6", "#FFE2FF"],
		"layers": [
			# Orbiting faceted obsidian-violet spectral bat silhouettes
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 6, "seed_off": 11,
				"pos0": [0.0, 1.78, 0.0], "pos1": [0.0, 1.94, 0.0],
				"scale0": [0.38, 0.12, 0.24], "scale1": [0.34, 0.14, 0.22],
				"rot0": [0.16, 0.0, 0.24], "rot1": [0.16, 6.283, -0.24],
				"c0": 1, "c1": 2, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 2.8, "style": S.SOLID_BLADE, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.52, "speed": 3.6, "swirl": 3.8, "turbulence": 0.72,
				"dark_core": 0.9, "ease": S.EASE_LINEAR,
			}),
			# Upper counter-circling vanguard bats diving across the crypt ceiling
			S.solid({
				"t0": 0.0, "t1": 1.0, "count": 3, "seed_off": 19,
				"pos0": [0.0, 2.38, 0.0], "pos1": [0.0, 2.24, 0.0],
				"scale0": [0.32, 0.10, 0.20], "scale1": [0.28, 0.12, 0.18],
				"rot0": [-0.14, 3.14, -0.20], "rot1": [-0.14, -3.14, 0.20],
				"c0": 2, "c1": 1, "alpha_in": 0.02, "alpha_out": 0.02,
				"hdr": 2.4, "style": S.SOLID_BLADE, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.12, "speed": 4.0, "swirl": -4.2, "turbulence": 0.65,
				"dark_core": 0.85, "ease": S.EASE_LINEAR,
			}),
			# Calligraphic dark-cored wing-sweep arc wakes circling through the crypt air
			S.ribbon({
				"t0": 0.0, "t1": 1.0, "count": 3, "seed_off": 29,
				"pos0": [0.0, 1.88, 0.0], "pos1": [0.0, 1.92, 0.0],
				"scale0": [1.56, 0.34, 1.56], "scale1": [1.64, 0.38, 1.64],
				"rot0": [0.30, 0.0, 0.24], "rot1": [0.30, 6.283, -0.24],
				"c0": 2, "c1": 3, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.4, "stretch": 0.56, "turbulence": 0.42,
				"dark_core": 1.0, "ease": S.EASE_LINEAR,
			}),
			# Razor nocturnal air-shear streaks slicing behind banking wings
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 18, "seed_off": 43,
				"pos0": [0.0, 1.84, 0.0], "pos1": [0.0, 1.96, 0.0],
				"scale0": [0.09, 0.09, 0.09], "scale1": [0.02, 0.02, 0.02],
				"c0": 3, "c1": 2, "alpha_in": 0.08, "alpha_out": 0.46,
				"hdr": 4.4, "style": S.PARTICLE_STREAK, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.48, "speed": 3.8, "gravity": 0.0, "drag": 0.65,
				"swirl": 3.8, "stretch": 2.6, "life_min": 0.30, "life_max": 0.72,
			}),
			# Piercing nocturnal violet eye glints flashing out of the gloom
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 10, "seed_off": 59,
				"pos0": [0.0, 1.88, 0.0], "pos1": [0.0, 1.96, 0.0],
				"scale0": [0.22, 0.22, 0.22], "scale1": [0.03, 0.03, 0.03],
				"c0": 3, "c1": 2, "alpha_in": 0.10, "alpha_out": 0.44,
				"hdr": 5.6, "style": S.PARTICLE_FLARE, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.44, "speed": 3.4, "gravity": 0.0, "drag": 0.55,
				"swirl": 3.8, "turbulence": 0.62, "stretch": 1.0,
				"life_min": 0.35, "life_max": 0.78,
			}),
			# Fluttering obsidian wing-ash embers drifting down from the flock
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 26, "seed_off": 73,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.86, 0.0], "pos1": [0.0, 1.35, 0.0],
				"scale0": [0.18, 0.18, 0.18], "scale1": [0.05, 0.05, 0.05],
				"c0": 2, "c1": 0, "alpha_in": 0.12, "alpha_out": 0.48,
				"hdr": 0.85, "style": S.PARTICLE_ASH, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.54, "speed": 2.4, "gravity": -0.32, "drag": 0.80,
				"swirl": 3.2, "turbulence": 0.82, "stretch": 1.0,
				"life_min": 0.42, "life_max": 0.88,
			}),
			# Billowing nocturnal crypt mist curling around the swarm path
			S.stream({
				"t0": 0.0, "t1": 1.0, "count": 16, "seed_off": 89,
				"batch_mode": S.MODE_ALPHA,
				"pos0": [0.0, 1.65, 0.0], "pos1": [0.0, 2.25, 0.0],
				"scale0": [0.46, 0.46, 0.46], "scale1": [1.05, 1.05, 1.05],
				"color": "#140A1E", "alpha_in": 0.16, "alpha_out": 0.54,
				"hdr": 0.42, "style": S.PARTICLE_SMOKE, "emit_mode": S.EMIT_ORBIT,
				"spread": 1.38, "speed": 1.4, "gravity": 0.35, "drag": 0.90,
				"swirl": 2.4, "turbulence": 0.58, "stretch": 1.0,
				"life_min": 0.48, "life_max": 0.94,
			}),
			# Abyssal nocturnal shadow ring pulsing on the stone floor beneath
			S.decal({
				"t0": 0.0, "t1": 1.0, "seed_off": 107,
				"pos0": [0.0, 0.025, 0.0], "pos1": [0.0, 0.025, 0.0],
				"scale0": [1.95, 1.0, 1.95], "scale1": [2.35, 1.0, 2.35],
				"rot0": [0.0, 0.0, 0.0], "rot1": [0.0, 3.14, 0.0],
				"c0": 1, "c1": 2, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 2.1, "style": S.DECAL_ABYSS, "ease": S.EASE_PULSE,
			}),
			# Nocturnal amethyst crypt light
			S.light({
				"t0": 0.0, "t1": 1.0, "seed_off": 127,
				"pos0": [0.0, 1.88, 0.0], "pos1": [0.0, 1.88, 0.0],
				"c0": 2, "c1": 1, "alpha_in": 0.04, "alpha_out": 0.04,
				"hdr": 3.0, "light_range": 7.6, "turbulence": 0.24,
				"ease": S.EASE_PULSE,
			}),
		],
	}
