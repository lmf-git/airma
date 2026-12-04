class_name CloudShell
extends Node3D
## The cloud layer, as a shell round the planet.
##
## Cloud used to be drawn twice and neither half could do the job. A volumetric
## slab followed the camera and reached eight kilometres, which is the cloud you
## can fly into; everything beyond that was raymarched in the *sky* shader,
## which is background only — it can never appear in front of anything solid. So
## between eight kilometres and the horizon there was no cloud at all in front
## of the terrain, and what you saw was a clear sky with weather piled up at the
## far edge of it. That is exactly what it looked like.
##
## This is one layer, geometry rather than background, wrapped round the planet
## rather than round the camera. Being geometry it composites with the ground at
## any range; being a shell about the planet's centre it is in the same place for
## everyone and does not slide when the camera moves — which is what made the
## old one swim when you turned.
##
## The density is a function of the direction from the planet's centre and the
## height within the slab, so it is the same kind of field the ground is: one
## rule, no seams, and cloud over the whole world rather than over your head.

## Where the layer sits, above sea level.
const BASE := 2200.0
const TOP := 3600.0
## Segments and rings of the sphere the layer is drawn on. That sphere is not
## the layer -- see `follow` -- it only decides which pixels get to ask, and the
## camera is inside it, so it needs no more than enough to be closed.
const SEGS := 32
const RINGS := 16
## How big a weather system is: the shape channel is tiled this many times to
## the radian, so a tile is the planet's radius over this -- 354 km -- and the
## octaves baked into it run from a quarter of that down to a sixty-fourth.
## Eighty-eight kilometres of system down to five and a half, which is where the
## detail channel picks the scale up.
##
## Eighteen, not nine. At nine a tile was 708 km and the finest thing the shape
## field could say was eleven, so whether a patch of sky had any cloud in it at
## all was decided in eleven kilometre lumps -- and the sky over one aerodrome
## was then all cloud or none of it. The detail channel cannot help there: it
## erodes cloud the shape field has already put somewhere.
const NOISE_SCALE := 18.0
## Cells across the volume at the shape channel's coarsest and finest baked
## octaves. Mirror `SHAPE_F` and `SHAPE_F * 2^(SHAPE_OCT - 1)` in `cloud.rs`;
## a tile over the coarsest is the size of a weather system, and over the finest
## is the smallest patch of sky that can be cloudy while its neighbour is clear.
const SHAPE_COARSE := 4.0
const SHAPE_CELLS := 64.0
## How big one cloud within a system is: the detail channel is tiled this many
## times to the radian, so a tile is the planet's radius over this -- 77 km --
## and the octaves baked into it run from a quarter of that down to a
## sixty-fourth.
##
## Eighty-three, not two hundred and sixty.
##
## At 260 a tile was 24.5 km, and with 64 texels across it the field's own
## lattice was 383 m and its finest octave 47 m. The march's *first* step is
## 571 m and its last is kilometres, so none of that detail was ever sampled --
## it was aliased, and it moved with the camera rather than with the sky. That
## is what a fizzing grey sheet with no shape in it is. Here the finest thing in
## the layer is `FINEST_M`, which the march can see, and a tile is wider than
## the march is long so the sky does not repeat within one view of it.
const DETAIL_SCALE := 83.0
## Cells across the volume at the detail channel's finest baked octave. Written
## down because `FINEST_M` is worked out from it.
const DETAIL_CELLS := 64.0
## How far the shape field drags the detail lookup about.
##
## This was 0.7 -- most of a whole tile -- so how the detail was read depended
## far more on the gradient of the weather system than on where in the sky it
## was, and the clouds within a system came out smeared along it. Enough to stop
## the two fields lining up and no more; they are different lattices with
## different seeds and do not need help beyond that.
const DETAIL_WARP := 0.05
## How hard that detail cuts into the weather system. At zero the layer is an
## unbroken sheet again.
const ERODE := 0.35
## How far the noise is stretched before it is thresholded.
##
## The raw field clusters hard about its own mean, and `coverage` is a threshold
## on it: unstretched, a hundredth either way is the difference between an
## unbroken overcast and no cloud at all, and this layer has been both.
## Stretched to fill 0..1, half cover means half the sky.
##
## Applied at the bake now rather than in the shader, so it costs nothing per
## sample and the stored byte has its whole range to work in. The number lives
## in `cloud.rs` as `OUT_SPREAD`, which is this divided into the raw field'"'"'s own
## spread; it is written down here because it is the layer'"'"'s constant, not the
## rasteriser'"'"'s.
const SPREAD_K := 0.30
## How fast cloud puts out the light behind it, per metre.
## How many samples the march takes.
##
## Thirty-two. It was twenty-eight, cut to twenty because the layer was the
## largest single item in the frame at 2.30 ms; both of those were paying eight
## texture fetches a step, because `fbm` summed four octaves for the shape and
## four more for the detail at every sample. The octaves are baked into the
## volume now and a step fetches twice, so thirty-two steps cost less than
## twenty did and the banding a coarse march leaves goes with them.
const STEPS := 32
## ...and from orbit, where a ray only crosses the slab: see `follow`.
const STEPS_HIGH := 12
var _steps_now := -1
## Texels across the noise volume. Big enough that the finest octave baked into
## it still has two texels to itself, which is what stops the volume being its
## own aliasing source.
const VOL_N := 128
const EXTINCTION := 0.0045
## What a full-strength cloud is worth. See `density_k`.
const DENSITY_K := 6.5
## The finest thing in the layer, in metres. Written down because it is what
## the white-out was: it has to stay a size you can fly between -- and, since
## the march is what has to see it, no smaller than a step.
const FINEST_M := 6371000.0 / (DETAIL_SCALE * DETAIL_CELLS)
## The wind that carries it, in metres a second. A brisk day.
const WIND := 14.0
const WIND_DIR := Vector3(1.0, 0.0, 0.38)

const SHADER := """
shader_type spatial;
// Never occludes and never writes depth: it is weather, and the ground behind
// it has already been drawn. Cull disabled because you can be under it, in it
// or above it, and all three have to work.
//
// depth_test_disabled, because the mesh is not where the cloud is. It is a
// small sphere carried by the camera, and the layer is found analytically
// along each ray; what hides cloud is the scene depth, read below, and not the
// depth of a triangle that only stands for "this pixel".
render_mode blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, unshaded;

uniform vec3 centre = vec3(0.0);
// From the world's frame into the planet's own. The world is the tangent frame
// at the middle of the chart, and the chart is moved to stay under whatever
// the view is on -- so a direction in the world's frame is a direction
// *relative to the viewer*, and a field looked up by it is welded to him. From
// an aeroplane the chart moves every hundred and fifty kilometres and nobody
// saw it. From orbit it moves every minute, and the whole deck stood still
// under the spacecraft and jumped back each time. The weather is looked up by
// where it is on the planet.
uniform mat3 to_planet = mat3(1.0);
uniform float r_base = 6373200.0;
uniform float r_top = 6374600.0;
// The ground, as a sphere: sea level. A ray that goes into it has no cloud
// beyond it, whatever the far side of the planet holds.
uniform float r_ground = 6371000.0;
// The camera's height over each of the three spheres, and which way is up
// from the planet's centre where it is: worked on the CPU in double. In
// single precision a ray against a sphere the size of the planet is |oc|^2 -
// r^2, two numbers of 4e13 taken from each other, and what came out of it
// near the horizon moved by kilometres from one frame to the next: the cloud
// along the horizon shook as the camera moved.
uniform float h_base = -2200.0;
uniform float h_top = -3600.0;
uniform float h_ground = 0.0;
uniform vec3 eye_up = vec3(0.0, 1.0, 0.0);
uniform float eye_r = 6371000.0;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float coverage = 0.48;
uniform float density_mul = 1.0;
uniform float wind_time = 0.0;
// How big a cloud is, as a fraction of the planet, and how fast the layer
// drifts across it.
//
// The drift is worked out from a wind in metres a second rather than written
// down in texture units, because the two are related by the noise scale and the
// planet's radius and nobody can eyeball that. Written down directly it was
// 0.0018 -- which on a 6374 km shell sampled at nine units to the radius is an
// angular rate of 2e-4 a second, and clouds crossing the sky at **1275 m/s**.
uniform float noise_scale = 9.0;
// ...and how big one cloud in it is. See `density`.
uniform float detail_scale = 260.0;
uniform float erode = 0.62;
// How far the shape field drags the detail lookup about. See `density`.
uniform float detail_warp = 0.05;
// How fast cloud puts out the light behind it, per metre of it.
//
// The layer is fourteen hundred metres thick, so at the 0.0016 this had, a
// sample of solid cloud could not reach opacity even through the whole of it:
// the densest ray up through the layer came out about half clear, and the sky
// read as haze. This is the number that makes a cloud a cloud, and the gaps
// stay gaps either way -- nothing times anything is nothing.
uniform float extinction = 0.0045;
// What a full-strength cloud is worth. `shape` is bounded by `coverage`, so
// half cover can never produce more than a half of this however dense the
// weather is -- and at the 3.4 this had, a solid cloud came to about half
// opacity through the whole depth of the layer, which is haze rather than
// cloud.
uniform float density_k = 6.5;
// How much of the column over a sample its own density is taken to stand for,
// when working out how much sun reaches it. See the march.
uniform float shadow_k = 0.5;
uniform vec3 wind_uv = vec3(0.0);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 tint : source_color = vec3(0.92, 0.94, 0.97);
uniform vec3 shade : source_color = vec3(0.48, 0.52, 0.60);
// What the light falling on the layer is: white by day, warm at sunset and
// next to nothing at night. The shader is unshaded, so without this the cloud
// was as bright at midnight as at noon.
uniform vec3 light_col = vec3(1.0);
uniform int steps = 20;
// The angle one pixel covers, so a sample knows how much sky it stands for.
uniform float px_ang = 0.001;

varying vec3 wpos;

// Noise out of a texture, not out of arithmetic -- and the octaves out of the
// texture too.
//
// Written as a hash this cost the frame rate half of itself, so it became a
// volume sampled with linear filtering, which is value noise the hardware
// interpolates for free. But the volume held *random bytes*, so its lattice was
// one texel and every octave was that same one-texel lattice read at a
// different rate: four fetches for the shape and four for the detail, eight a
// step, and the finest of them 47 m of sky against a march that steps 571 m.
// None of that detail was ever sampled -- it was aliased, and it moved with the
// camera instead of with the weather.
//
// So the octaves are summed once, in the extension, into a volume whose finest
// content is about a kilometre: red is the weather system, green the clouds
// within it. A step fetches twice instead of eight times, which is what pays
// for the march being thirty-two steps again rather than twenty.
//
// Both channels arrive already stretched to fill 0..1 about a half, which is
// what `spread` in here used to do to a field that clustered hard about its
// mean -- done at the bake it costs nothing and the byte has its whole range to
// say it in. `coverage` and `erode` mean what they always meant.
uniform sampler3D vol : filter_linear, repeat_enable;

// How much cloud there is at a point, from the direction it lies in and how far
// it is up the slab. A direction has no edges, so the field wraps the planet
// with nothing to seam and nothing to repeat.
//
// `column` comes back as what this column of sky would hold at the fullest
// part of the profile. The field is a function of direction alone and the
// profile only shapes it in height, so that one number is the whole of the
// cloud standing over a sample, and the march lights with it.
float density(vec3 p, out float column, float foot) {
	column = 0.0;
	vec3 up = normalize(p - centre);
	float r = length(p - centre);
	float h = clamp((r - r_base) / max(r_top - r_base, 1.0), 0.0, 1.0);
	// flat-bottomed and billowed on top, which is what a cumulus layer is
	float profile = smoothstep(0.0, 0.16, h) * (1.0 - smoothstep(0.42, 1.0, h));
	// The weather system: a few hundred kilometres of it, which is what
	// `noise_scale` is for.
	vec3 pu = to_planet * up;
	vec3 q = pu * noise_scale + wind_uv * wind_time;
	float sv = texture(vol, q).r;
	// Wider than a few kilometres to the pixel, the weather's finest lumps are
	// smaller than one: read once a pixel they came out as specks, a sky of
	// small clouds from orbit that crawled as it turned. Four reads across the
	// pixel instead, which is their average.
	if (foot > 2500.0) {
		vec3 ta = normalize(cross(pu, abs(pu.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
		vec3 tb = cross(pu, ta);
		float o = foot / max(r_ground, 1.0) * noise_scale * 0.7;
		sv = (texture(vol, q + ta * o).r + texture(vol, q - ta * o).r
			+ texture(vol, q + tb * o).r + texture(vol, q - tb * o).r) * 0.25;
	}
	float shape = sv * profile - (1.0 - coverage);
	if (shape <= 0.0) {
		return 0.0;
	}
	// ...and the clouds in it, which this had none of.
	//
	// The shape field is the weather: hundreds of kilometres down to about
	// eleven. On its own that is an overcast rather than cloud -- fly into one
	// and you are inside it for as long as you care to fly, and a ray marched
	// sideways through the layer never leaves it. Every windscreen was white,
	// and so was every seeker looking through one.
	//
	// This erodes the system into cloud a few kilometres across, which is a
	// size an aeroplane can fly between. The lookup is nudged by the shape
	// field so the two do not line up; only nudged, because at the whole tile
	// this used the detail was read by the *gradient of the weather* rather
	// than by where in the sky it was, and came out smeared along it.
	vec3 qd = pu * detail_scale + vec3(shape * detail_warp)
		+ wind_uv * wind_time * 3.0;
	// Only as fine as the pixel can show. From orbit a pixel is kilometres of
	// sky and the detail is clouds a few kilometres across: read anyway it
	// came out as speckle that crawled as the view moved, and every read
	// landed somewhere new in the volume, which is what the GPU paid for.
	// Past it, the detail's average.
	//
	// Gone by the time it is a pixel across, not long after: its finest is a
	// kilometre, and read from 1.5 to 6 km a pixel it was all speckle.
	float dw = 1.0 - smoothstep(250.0, 1100.0, foot);
	float detail = dw > 0.0 ? mix(0.46, texture(vol, qd).g, dw) : 0.46;
	float cut = (1.0 - detail) * erode;
	// `shape` is the same field with the profile taken off it again.
	column = max(shape + (1.0 - profile) * (shape + 1.0 - coverage)
		/ max(profile, 0.05) - cut, 0.0) * density_mul * density_k;
	return max(shape - cut, 0.0) * density_mul * density_k;
}

// The same from the eye, `h` its height over the sphere (see `h_base`).
vec2 eye_hit(vec3 d, float r, float h) {
	float b = eye_r * dot(eye_up, d);
	float c = h * (h + 2.0 * r);
	float disc = b * b - c;
	if (disc < 0.0) {
		return vec2(1.0, -1.0);
	}
	float s = sqrt(disc);
	return vec2(-b - s, -b + s);
}

// Where a ray crosses a sphere about the planet's centre; x is the near root and
// y the far one, and x > y means it misses.
vec2 shell_hit(vec3 o, vec3 d, float r) {
	vec3 oc = o - centre;
	float b = dot(oc, d);
	float c = dot(oc, oc) - r * r;
	float disc = b * b - c;
	if (disc < 0.0) {
		return vec2(1.0, -1.0);
	}
	float s = sqrt(disc);
	return vec2(-b - s, -b + s);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 eye = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 dir = normalize(wpos - eye);
	vec2 inner = eye_hit(dir, r_base, h_base);
	vec2 outer = eye_hit(dir, r_top, h_top);
	if (outer.x > outer.y) {
		discard;
	}
	// The slab is the outer sphere minus the inner one. Looking up from below
	// that is inner.y to outer.y; from inside it, the eye to whichever comes
	// first; from above, outer.x to inner.x. Taking the overlap of the outer
	// span with everything in front of the eye, and then cutting out the part
	// inside the inner sphere, covers all three without branching on where the
	// camera happens to be.
	float t0 = max(outer.x, 0.0);
	float t1 = outer.y;
	if (inner.x < inner.y) {
		if (t0 < inner.x) {
			t1 = min(t1, inner.x);
		} else {
			t0 = max(t0, inner.y);
		}
	}
	// Nothing through the planet. From under the base a ray that looks down
	// leaves the inner sphere on the far side of the world, and the "slab" it
	// then finds is the cloud over the antipodes.
	vec2 ground = eye_hit(dir, r_ground, h_ground);
	if (ground.x < ground.y && ground.x > 0.0) {
		t1 = min(t1, ground.x);
	}
	// ...and nothing behind anything solid. The layer is not depth tested as
	// geometry, so this is the whole of what puts a hill or an aeroplane in
	// front of the cloud behind it -- and leaves the cloud between you and it
	// in front. Sky reads as zero and is left alone: unprojected it would be
	// the far plane, which is nearer than the march reaches.
	float sd = texture(depth_tex, SCREEN_UV).r;
	if (sd > 0.0) {
		vec4 sview = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, sd, 1.0);
		t1 = min(t1, length(sview.xyz / sview.w));
	}
	if (t1 <= t0) {
		discard;
	}
	// Bounded, or looking along the layer marches to the horizon and costs the
	// whole screen. Beyond this the sky's own gradient takes over.
	//
	// Further when the ray comes in from over the top or under the base. Just
	// over the tops and looking out level, a ray falls into the layer only as
	// fast as the planet curves away under it -- two hundred metres in fifty
	// kilometres -- and the top of the slab, where the profile has thinned to
	// nothing, was all it ever reached: climbing out of the deck, the deck
	// vanished from the view ahead.
	t1 = min(t1, t0 + (t0 > 1.0 ? 170000.0 : 52000.0));
	// A march that is fine where you are and coarse where you are looking.
	//
	// Spread evenly, twenty steps over fifty kilometres is two and a half
	// kilometres a step, which cannot see a three kilometre cloud at all: from
	// inside the layer the gaps between the clouds fell between the samples and
	// the whole thing read as solid. Growing the step geometrically puts the
	// first few hundred metres of the ray -- the part being flown through -- at
	// a couple of hundred metres a sample, and still reaches the horizon.
	float span = t1 - t0;
	// Geometric only where it buys something.
	//
	// Growing the step is right for a ray along the layer, where the near few
	// hundred metres are what you are flying through and the far forty
	// kilometres are background. It is wrong for a ray straight up through
	// fourteen hundred metres of slab: it crowds the samples into the bottom of
	// the layer, where the profile is zero and there is no cloud, and leaves the
	// band in the middle that holds all of it to three or four samples. Looking
	// up, that read as haze.
	//
	// And eased from one to the other, not switched. The switch was a line in
	// the sky: every ray longer than seven kilometres started with a 15 m step
	// and every shorter one with 220 m, and from inside the layer the place
	// where they met was an arc six degrees either side of the horizon.
	float even = float(steps) * 220.0;
	float g = 1.0 + 0.14 * smoothstep(even, even * 4.0, span);
	float dt = g > 1.001
		? span * (g - 1.0) / (pow(g, float(steps)) - 1.0)
		: span / float(steps);
	// Where in its own step each sample is taken, per pixel.
	//
	// Taken at the middle of every step, the samples of neighbouring pixels lie
	// on the same shells about the eye, and a march this coarse then draws those
	// shells: concentric bands across the sky that slide as you move. Offsetting
	// the sample within its step by a per-pixel amount turns the band into
	// grain, which is what the eye forgives. Interleaved gradient noise rather
	// than a hash, because it is designed to look even in a small neighbourhood
	// instead of merely random.
	float jitter = fract(52.9829189
		* fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float t = t0;
	float alpha = 0.0;
	float lit = 0.0;
	for (int i = 0; i < steps; i++) {
		if (alpha > 0.985) {
			break;
		}
		vec3 p = eye + dir * (t + dt * jitter);
		float step_len = dt;
		t += dt;
		dt *= g;
		float column;
		float d = density(p, column, (t - dt / g) * px_ang);
		if (d <= 0.0) {
			continue;
		}
		// Shading from where the sample sits in the slab rather than from a
		// second march toward the sun. A cloud is bright on top and grey
		// underneath because the light comes from above and is absorbed on the
		// way down, and how far down a sample is is already known -- it cost a
		// whole second density evaluation to rediscover it.
		float up_r = length(p - centre);
		float hgt = clamp((up_r - r_base) / max(r_top - r_base, 1.0), 0.0, 1.0);
		float face = clamp(dot(normalize(p - centre), sun_dir) * 0.5 + 0.72,
			0.0, 1.0);
		float a = 1.0 - exp(-d * step_len * extinction);
		// How much of the sun gets down to this sample: Beer's law over the
		// cloud standing above it.
		//
		// This was a ramp on height alone, so every sample at the bottom of the
		// layer was the same grey whatever was over it, and from underneath the
		// deck was one flat sheet with holes in it. Light does not care how
		// high a sample is, it cares how much cloud it came through: the core
		// of a cloud is dark underneath, its thin edges are lit through, and
		// that difference is the whole of what gives a base its relief.
		//
		// It costs no second march, because the field does not vary with
		// height: what is overhead is this column's strength times however
		// much of the profile is left above -- which is about six tenths of
		// the slab from the base, falling away to nothing at the top.
		float over = 0.63 * (1.0 - smoothstep(0.05, 0.95, hgt));
		float tau = column * over * (r_top - r_base) * extinction * shadow_k;
		float sun_in = mix(0.08, 1.0, exp(-tau));
		lit = mix(lit, sun_in * face, a * (1.0 - alpha));
		alpha += a * (1.0 - alpha);
	}
	if (alpha < 0.004) {
		discard;
	}
	ALBEDO = mix(shade, tint, clamp(lit, 0.0, 1.0)) * light_col;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
"""

var _mi: MeshInstance3D
var _mat: ShaderMaterial
var _t := 0.0

func build() -> void:
	position = Vector3.ZERO
	_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	_mat.shader = sh
	_mat.set_shader_parameter("centre", Sim.planet_centre)
	_mat.set_shader_parameter("r_base", Sim.PLANET_R + BASE)
	_mat.set_shader_parameter("r_top", Sim.PLANET_R + TOP)
	_mat.set_shader_parameter("r_ground", Sim.PLANET_R)
	_mat.set_shader_parameter("vol", _noise_volume())
	_mat.set_shader_parameter("noise_scale", NOISE_SCALE)
	_mat.set_shader_parameter("detail_scale", DETAIL_SCALE)
	_mat.set_shader_parameter("erode", ERODE)
	_mat.set_shader_parameter("detail_warp", DETAIL_WARP)
	_mat.set_shader_parameter("extinction", EXTINCTION)
	_mat.set_shader_parameter("density_k", DENSITY_K)
	_mat.set_shader_parameter("steps", STEPS)
	# metres a second -> radians a second -> the texture space the noise is in
	_mat.set_shader_parameter("wind_uv",
		WIND_DIR.normalized() * (WIND / (Sim.PLANET_R + TOP) * NOISE_SCALE))
	_mi = MeshInstance3D.new()
	_mi.name = "CloudShell"
	_mi.mesh = _shell()
	_mi.material_override = _mat
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# It wraps the camera's own planet, so no culling volume the engine works
	# out for it can be right in a useful direction.
	_mi.extra_cull_margin = 16384.0
	# Between the two halves of the atmosphere: the air under the deck is drawn
	# at 0, the deck at 1, the air above it at 2. Order by priority rather than
	# by distance, because all three are transparent shells about the same
	# centre and their distances are meaningless against each other.
	_mat.render_priority = 1
	_mi.sorting_offset = -64.0
	add_child(_mi)

## Keep the sphere the layer is drawn on round the camera.
##
## The layer used to be drawn on a sphere of its own radius: 128 segments round
## 6374 km, so every face was a flat plate three hundred kilometres across, and
## the middle of a plate sagged **1.9 km** under the sphere its corners stood
## on -- lower than the layer's own base. The march in the shader is analytic
## and never cared, but a pixel only marches if a triangle covers it, and the
## triangle was depth tested. So climbing through a plate the cloud overhead
## had no geometry left to be drawn on and vanished, while the cloud below was
## cut off flat along the plate; near a corner it went the other way, the plate
## was above you and behind the ground looking down, and the cloud under you
## went instead. Which of the two you got changed as you flew, and it flickered.
##
## The same cure as the atmosphere's: the mesh is a small sphere carried by the
## camera, every pixel is covered whatever the altitude, and the cloud is still
## a function of where it is round the planet -- nothing about the field moves.
func follow(cam: Camera3D) -> void:
	if _mi == null or cam == null or not is_instance_valid(cam):
		return
	_mi.global_position = cam.global_position
	_mi.scale = Vector3.ONE * clampf(cam.far * 0.2, cam.near * 12.0, 2.0e6)
	_mat.set_shader_parameter("to_planet",
		Basis(Sim.chart_east, Sim.chart_origin, Sim.chart_south))
	# with the planet, when the planet is being drawn small
	var k: float = Sim.view_scale
	_mat.set_shader_parameter("r_base", (Sim.PLANET_R + BASE) * k)
	_mat.set_shader_parameter("r_top", (Sim.PLANET_R + TOP) * k)
	_mat.set_shader_parameter("r_ground", Sim.PLANET_R * k)
	# the camera against them, in double (see `h_base` in the shader)
	# component by component: a Vector3 is single precision, and this is the
	# subtraction that has to be done in double
	var cp: Vector3 = cam.global_position
	var pc: Vector3 = Sim.planet_centre
	var ox: float = float(cp.x) - float(pc.x)
	var oy: float = float(cp.y) - float(pc.y)
	var oz: float = float(cp.z) - float(pc.z)
	var er: float = sqrt(ox * ox + oy * oy + oz * oz)
	_mat.set_shader_parameter("eye_r", er)
	_mat.set_shader_parameter("eye_up", Vector3(ox, oy, oz) / maxf(er, 1e-6))
	_mat.set_shader_parameter("h_base", er - (Sim.PLANET_R + BASE) * k)
	_mat.set_shader_parameter("h_top", er - (Sim.PLANET_R + TOP) * k)
	_mat.set_shader_parameter("h_ground", er - Sim.PLANET_R * k)
	# From well above the layer a ray only crosses it -- a few kilometres of
	# slab, not fifty along it -- and a dozen samples see what thirty-two did.
	var alt: float = cam.global_position.distance_to(Sim.planet_centre) / maxf(k, 1e-6) - Sim.PLANET_R
	var n: int = int(round(lerpf(float(STEPS), float(STEPS_HIGH),
		smoothstep(30000.0, 400000.0, alt))))
	if n != _steps_now:
		_steps_now = n
		_mat.set_shader_parameter("steps", n)
	var vh: float = maxf(cam.get_viewport().get_visible_rect().size.y, 1.0)
	_mat.set_shader_parameter("px_ang", deg_to_rad(cam.fov) / vh)

func _shell() -> ArrayMesh:
	return MeshKit.globe(MeshKit.even_rings(RINGS), SEGS, 1.0, false).commit()

## Cloud at night: a dim blue-grey, enough to see a deck against the stars.
const NIGHT_LIGHT := Vector3(0.045, 0.05, 0.07)
## The sunset cast at its strongest, with the sun on the horizon.
const DUSK_CAST := Vector3(1.0, 0.72, 0.55)

## The weather sets how much cloud there is; the sun says which way is up,
## and `daylight`/`twilight` (see `Weather`) how much light there is on it.
func apply(cover: float, density: float, sun: Node3D, daylight := 1.0, twilight := 0.0) -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter("coverage", cover)
	_mat.set_shader_parameter("density_mul", density)
	# eased, so the deck goes grey through the evening rather than all at once
	var day: float = smoothstep(0.0, 1.0, clampf(daylight, 0.0, 1.0))
	var lc: Vector3 = NIGHT_LIGHT.lerp(Vector3.ONE, day)
	# warm only while there is still sun on it
	lc *= Vector3.ONE.lerp(DUSK_CAST, clampf(twilight, 0.0, 1.0) * day)
	_mat.set_shader_parameter("light_col", lc)
	if sun != null and is_instance_valid(sun):
		_mat.set_shader_parameter("sun_dir", -sun.global_transform.basis.z)

func _process(delta: float) -> void:
	if _mat == null:
		return
	_t += delta
	_mat.set_shader_parameter("wind_time", _t)

## The layer'"'"'s noise, baked in the extension: red is the weather system, green
## the clouds within it, with the octaves already summed into each.
##
## This used to be a cube of random bytes, and the four-octave sum was done per
## sample in the shader. Trilinear filtering of uncorrelated bytes is value
## noise whose lattice is one texel, so the octaves were that same one-texel
## lattice read at four rates -- and at the detail scale the finest of them was
## 47 m of sky, against a march whose first step is 571 m. It could not be
## sampled and it was not: it aliased, and it moved with the camera instead of
## with the weather. Summed at the bake, over a proper lattice, the finest thing
## in the volume is `FINEST_M` and the shader fetches once instead of four times.
##
## Two million voxels of gradient and cellular noise is not a GDScript loop.
func _noise_volume() -> ImageTexture3D:
	# Two million voxels of gradient and cellular noise is a fifth of a second,
	# and it is the same fifth of a second every launch: the layer's noise is a
	# function of the code and of nothing else. It keeps with the rest of the
	# bake.
	var want := VOL_N * VOL_N * VOL_N * 2
	var buf: PackedByteArray
	var cached: Variant = WorldBake.get_baked("cloud_vol")
	if cached is PackedByteArray and (cached as PackedByteArray).size() == want:
		buf = cached
	else:
		buf = Sim.native.cloud_volume(VOL_N)
		WorldBake.put("cloud_vol", buf)
	var slices: Array[Image] = []
	var plane := VOL_N * VOL_N * 2
	for z in VOL_N:
		slices.append(Image.create_from_data(VOL_N, VOL_N, false,
			Image.FORMAT_RG8, buf.slice(z * plane, (z + 1) * plane)))
	var t := ImageTexture3D.new()
	t.create(Image.FORMAT_RG8, VOL_N, VOL_N, VOL_N, false, slices)
	return t
