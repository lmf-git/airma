class_name PropSkin
extends RefCounted
## What the things in a town's streets are made of, drawn on them.
##
## They were flat colours: a crate was a brown box, a barrier a grey one, a
## garden wall one shade of stone. One shader does all of them, each a
## pattern of its own -- planks, concrete, sacking, ribbed steel, brick, leaves,
## paint, cloth, bark, stone, straw -- worked out from where on the prop a pixel
## is, in the prop's own frame, so the pattern goes with it when it is turned,
## knocked over or thrown about in pieces. Laid on each face from the side it
## faces (triplanar), so a box needs no UVs. And dirt: darker toward the
## ground and in blotches, which is what makes a thing look as if it has been
## standing in a street.

enum { CONCRETE, PLANKS, SACKING, RIBBED, BRICK, LEAVES, PAINT, CLOTH, BARK, STONE, STRAW }

static var _cache := {}
static var _shader: Shader

## `vcol`: the colour is the mesh's own, per vertex (sRGB), and `base` tints it.
static func mat(pattern: int, base: Color, rough := 0.9, metal := 0.0, scale := 1.0,
		vcol := false) -> ShaderMaterial:
	var key := "%d|%s|%.2f|%.2f|%.2f|%s" % [pattern, base.to_html(false), rough, metal, scale, vcol]
	if _cache.has(key):
		return _cache[key]
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("base", base)
	m.set_shader_parameter("pattern", pattern)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("scale", scale)
	m.set_shader_parameter("vcol", vcol)
	_cache[key] = m
	return m

const CODE := """
shader_type spatial;
render_mode cull_back;

uniform vec3 base : source_color = vec3(0.5);
uniform int pattern = 0;
uniform float rough = 0.9;
uniform float metal = 0.0;
uniform float scale = 1.0;
uniform bool vcol = false;

varying vec3 lp;
varying vec3 ln;

void vertex() {
	lp = VERTEX * scale;
	ln = NORMAL;
}

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x),
		mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		s += a * vn(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return s;
}
// a line `w` wide every `pitch`, 1 on the line and 0 off it -- averaged over
// a pixel `px` metres across, so that once the lines are finer than the
// pixels they go to their share of the face rather than flickering
float lines(float x, float pitch, float w, float px) {
	float f = fract(x / pitch);
	float d = min(f, 1.0 - f) * pitch;
	float sharp = 1.0 - smoothstep(w * 0.5, w * 0.5 + max(0.004, px), d);
	return mix(sharp, w / pitch, smoothstep(w, w * 4.0, px));
}
// how much of a pattern of `size` metres still shows at `px` metres a pixel
float keep(float size, float px) {
	return 1.0 - smoothstep(size * 0.35, size, px);
}

// One face's worth: `uv` across it in metres, u along and v up where the face
// stands, or across a top. `top` is 1 on a face looking up.
vec3 face(vec2 uv, float top, float px, inout float r) {
	vec3 c = base;
	if (pattern == 0) {
		// concrete: cloudy, pitted, the formwork's joints in it
		float n = fbm(uv * 2.5);
		float pit = mix(vn(uv * 55.0), 0.5, 1.0 - keep(0.02, px));
		c *= 0.80 + 0.30 * n + 0.10 * (pit - 0.5);
		c *= 1.0 - 0.14 * lines(uv.y, 0.6, 0.012, px) * (1.0 - top);
		c *= 1.0 - 0.10 * lines(uv.x, 1.2, 0.01, px);
	} else if (pattern == 1) {
		// boards: run along u, a board every 15 cm, each its own shade, grain
		// along it and a dark gap between
		float pv = uv.y / 0.15;
		float id = floor(pv);
		float g = vn(vec2(uv.x * 1.3 + id * 7.1, fract(pv) * 14.0 + id * 3.0));
		float knot = smoothstep(0.86, 0.95, vn(vec2(uv.x * 3.0 + id * 2.3, id)));
		float tone = 0.95 + 0.34 * (h21(vec2(id, 1.7)) - 0.5) * keep(0.15, px);
		float gap = lines(uv.y, 0.15, 0.010, px);
		c *= tone * (0.82 + 0.30 * g) * (1.0 - 0.35 * knot);
		c *= 1.0 - 0.6 * gap;
		r = clamp(r + 0.05 * (g - 0.5), 0.0, 1.0);
	} else if (pattern == 2) {
		// sacking: a coarse weave, and the bags' seams
		float wv = 0.5 + 0.5 * sin(uv.x * 420.0) * sin(uv.y * 420.0) * keep(0.015, px);
		float bag = lines(uv.y, 0.27, 0.03, px) + lines(uv.x + floor(uv.y / 0.27) * 0.25, 0.5, 0.025, px);
		c *= (0.86 + 0.12 * wv) * (0.85 + 0.25 * fbm(uv * 4.0));
		c *= 1.0 - 0.35 * clamp(bag, 0.0, 1.0);
	} else if (pattern == 3) {
		// ribbed steel: the corrugation, the paint gone at the ridges, rust
		// run down it from the top
		float rib = sin(uv.x * 6.2832 * 3.6);
		c *= 0.80 + 0.18 * rib;
		float rust = smoothstep(0.55, 0.85, fbm(vec2(uv.x * 3.0, uv.y * 0.45)));
		c = mix(c, vec3(0.36, 0.17, 0.08), rust * 0.75);
		r = mix(r, 0.95, rust);
	} else if (pattern == 4) {
		// brick, stretcher bond, with mortar between
		float row = floor(uv.y / 0.075);
		float bx = uv.x / 0.225 + row * 0.5;
		float id = floor(bx);
		float mort = max(lines(uv.y, 0.075, 0.010, px), lines(bx * 0.225, 0.225, 0.010, px));
		float tone = 0.95 + 0.30 * (h21(vec2(id, row)) - 0.5) * keep(0.075, px);
		c *= tone * (0.975 + 0.15 * (vn(uv * 30.0) - 0.5) * keep(0.033, px));
		c = mix(c, vec3(0.62, 0.60, 0.55), mort * 0.85);
	} else if (pattern == 5) {
		// leaves: clumped, light and dark, with holes of shadow
		float n = fbm(uv * 6.0);
		float l = mix(vn(uv * 26.0), 0.5, 1.0 - keep(0.04, px));
		c *= 0.55 + 0.75 * n * (0.7 + 0.5 * l);
		c *= mix(1.0, 0.45, smoothstep(0.62, 0.8, vn(uv * 9.0 + 3.0)));
	} else if (pattern == 6) {
		// painted metal: even, scuffed, a little rust where it is knocked
		float n = fbm(uv * 3.0);
		float scuff = smoothstep(0.72, 0.9, vn(vec2(uv.x * 2.0, uv.y * 14.0)));
		c *= 0.90 + 0.14 * n;
		c = mix(c, c * 1.35 + 0.05, scuff * 0.35);
		float rust = smoothstep(0.74, 0.9, fbm(uv * 5.0 + 11.0));
		c = mix(c, vec3(0.33, 0.16, 0.08), rust * 0.6);
	} else if (pattern == 7) {
		// cloth: a fine weave, and it hangs in folds
		float wv = 0.5 + 0.5 * sin(uv.x * 700.0) * sin(uv.y * 700.0) * keep(0.009, px);
		float fold = 0.5 + 0.5 * sin(uv.x * 9.0 + sin(uv.y * 3.0));
		c *= (0.88 + 0.08 * wv) * (0.82 + 0.22 * fold);
		c *= 1.0 - 0.15 * lines(uv.x, 0.5, 0.02, px);
	} else if (pattern == 8) {
		// bark: furrows up the trunk
		float f = mix(vn(vec2(uv.x * 22.0, uv.y * 3.0)), 0.5, 1.0 - keep(0.045, px));
		c *= 0.60 + 0.65 * f * (0.8 + 0.4 * vn(uv * 9.0));
	} else if (pattern == 9) {
		// rubble stone, laid in rough courses
		float row = floor(uv.y / 0.22);
		float sx = uv.x / 0.34 + h21(vec2(row, 3.0)) * 3.0;
		float id = floor(sx);
		vec2 cellf = vec2(fract(sx), fract(uv.y / 0.22));
		float edge = min(min(cellf.x, 1.0 - cellf.x) * 0.34, min(cellf.y, 1.0 - cellf.y) * 0.22);
		float tone = 0.72 + 0.4 * h21(vec2(id, row));
		c *= tone * (0.85 + 0.25 * fbm(uv * 8.0));
		c = mix(vec3(0.42, 0.40, 0.36) * base * 1.4, c, smoothstep(0.004, 0.018, edge));
	} else {
		// straw: fibres every which way, and the twine round a bale
		float f = mix(vn(vec2(uv.x * 60.0, uv.y * 8.0)) * vn(vec2(uv.x * 9.0, uv.y * 55.0)), 0.25,
			1.0 - keep(0.017, px));
		c *= 0.72 + 0.6 * f;
		c *= 1.0 - 0.35 * (lines(uv.x, 0.55, 0.03, px) * (1.0 - top));
	}
	return c;
}

void fragment() {
	vec3 n = normalize(ln);
	// metres a pixel, taken before any branch
	float px = max(length(fwidth(lp)), 1e-4);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	float r = rough;
	vec3 c = vec3(0.0);
	if (w.x > 0.01) {
		float rx = r;
		c += face(vec2(lp.z, lp.y), 0.0, px, rx) * w.x;
	}
	if (w.y > 0.01) {
		float ry = r;
		c += face(vec2(lp.x, lp.z), step(0.0, n.y), px, ry) * w.y;
	}
	if (w.z > 0.01) {
		float rz = r;
		c += face(vec2(lp.x, lp.y), 0.0, px, rz) * w.z;
		r = mix(r, rz, w.z);
	}
	// standing in a street: dirtier toward the ground, and in blotches
	float grime = mix(0.70, 1.0, smoothstep(-0.05, 0.7, lp.y));
	grime *= 0.86 + 0.18 * fbm(lp.xz * 0.6 + lp.y * 0.3);
	if (vcol) {
		// sRGB to linear, as a material with `vertex_color_is_srgb` does
		vec3 vc = COLOR.rgb;
		c *= mix(vc / 12.92, pow((vc + 0.055) / 1.055, vec3(2.4)), step(0.04045, vc));
	}
	ALBEDO = clamp(c * grime, vec3(0.0), vec3(1.0));
	ROUGHNESS = r;
	METALLIC = metal;
}
"""
