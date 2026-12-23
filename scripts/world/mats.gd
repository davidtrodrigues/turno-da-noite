class_name Mats
extends RefCounted
## Materiais procedurais low-poly: texturas 64x64 com filtro "nearest" e UV triplanar em mundo.

static var _cache: Dictionary = {}

static func get_mat(kind: String, base: Color, tiling: float = 0.5, rough: float = 0.9) -> StandardMaterial3D:
	var key := "%s_%s_%s_%s" % [kind, base.to_html(), tiling, rough]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = _make_tex(kind, base)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * tiling
	m.roughness = rough
	if kind == "metal":
		m.metallic = 0.5
		m.roughness = 0.45
	_cache[key] = m
	return m

## Material liso com emissão (candeeiros, ecrãs).
static func emissive(color: Color, energy: float = 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m

static func plain(color: Color, rough: float = 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m

static func _make_tex(kind: String, base: Color) -> ImageTexture:
	const N := 64
	var img := Image.create(N, N, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var blotch := FastNoiseLite.new()
	blotch.seed = hash(kind) + 7
	blotch.frequency = 0.06
	for y in N:
		for x in N:
			var c := base
			var n := rng.randf_range(-0.04, 0.04)
			match kind:
				"wallpaper":
					if ((x >> 3) % 2) == 0:
						c = c.darkened(0.14)
					if x % 8 == 0:
						c = c.darkened(0.12)
					n += blotch.get_noise_2d(x, y) * 0.08
				"plaster":
					n += blotch.get_noise_2d(x, y) * 0.12
				"tile":
					if x % 16 == 0 or y % 16 == 0:
						c = c.darkened(0.5)
					elif (((x >> 4) + (y >> 4)) % 2) == 0:
						c = c.lightened(0.08)
				"wood":
					n += sin(y * 0.9 + blotch.get_noise_2d(x * 0.3, y) * 6.0) * 0.05
					if y % 16 == 0:
						c = c.darkened(0.35)
				"carpet":
					n = rng.randf_range(-0.09, 0.09)
				"concrete":
					n += blotch.get_noise_2d(x, y) * 0.2
				"metal":
					n += (0.04 if y % 2 == 0 else -0.03)
					if x % 32 == 0:
						c = c.darkened(0.3)
				"paper":
					n *= 0.4
				"blind":
					if y % 4 < 2:
						c = c.darkened(0.3)
				_:
					pass
			img.set_pixel(x, y, Color(clampf(c.r + n, 0, 1), clampf(c.g + n, 0, 1), clampf(c.b + n, 0, 1)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
