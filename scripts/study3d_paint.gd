class_name Study3DPaint
extends RefCounted
## Shared deterministic, low-cost paint grain for actual 3D materials.
## Matte gouache variation is texture mapped onto mesh UVs, never a flat
## illustration pretending to be room geometry.
static var _grain: Texture2D

static func make_material(pigment: Color, metal: float = 0.0) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = pigment
    material.albedo_texture = grain_texture()
    material.roughness = .97 if metal < .1 else .69
    material.metallic = metal
    material.texture_repeat = true
    material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    return material

static func grain_texture() -> Texture2D:
    if _grain != null:
        return _grain
    var noise := FastNoiseLite.new()
    noise.seed = 1348
    noise.frequency = .08
    noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
    var width := 128
    var img := Image.create(width, width, false, Image.FORMAT_RGBA8)
    for y in range(width):
        for x in range(width):
            var fx := float(x)
            var fy := float(y)
            var slow: float = noise.get_noise_2d(fx, fy) * .13
            var fibres: float = sin(fy * .28 + noise.get_noise_2d(fx * .52, fy * .31) * 4.0) * .031
            var small: float = sin(fx * 1.18 + fy * .61) * .013
            var brush: float = clampf(.96 + slow + fibres + small, .76, 1.0)
            img.set_pixel(x, y, Color(brush, brush * .987, brush * .970, 1.0))
    img.generate_mipmaps()
    _grain = ImageTexture.create_from_image(img)
    return _grain
