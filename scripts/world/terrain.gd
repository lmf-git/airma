class_name Terrain
extends Node3D
## Modular chunked terrain, as a quadtree over the whole world.
##
## This was concentric rings around the eye, and rings turn out to be a quadtree
## with the tree left implicit: forty-eight chunks per ring is what a distance
## rule with K = 2 produces anyway. What the rings could not do is notice that
## most of a six hundred kilometre map is flat sea, and they had to be dragged
## along behind the aeroplane -- so every chunk boundary moved when you did, and
## chunks kept the edge stitching they were built with for a centre they were no
## longer at.
##
## The tree is anchored to the world origin instead. A node's identity is its
## depth and grid index, which never change, so flying does not shift a single
## boundary; a node is rebuilt only when the detail it deserves changes. Nodes
## split on measured error against the height field, so open water and plains
## stop early and ridge lines keep going. All of them sample the same analytic
## height and biome fields, so neighbouring chunks line up exactly and the
## biome bands run continuously across chunk borders.

const CELLS := 16                     # cells per chunk edge, every ring
## Cells across a chunk at the level above, which is what the morph target is
## interpolated on.
const HALF_CELLS := 8
## Innermost cell size. This is the finest detail the ground can hold, and it is
## also the finest anything *painted into* the ground can hold — a road stain
## narrower than a cell has no vertices to land on and flickers with the grid.
## Halved from 30 m, with a level added so the outermost ring still reaches the
## same distance: 15 x 2^7 is the same 1920 m cell the old outer ring used.
const BASE_CELL := 15.0
## The world is one square, halved and halved again wherever the ground is
## worth more triangles than it is getting. A leaf at depth d has a span of
## ROOT_SPAN / 2^d and always CELLS cells across it, so depth is cell size.
## Thirteen halvings of 1966 km land on a 240 m leaf drawn at BASE_CELL.
const MAX_DEPTH := 13
## 15 x 16 x 8192. Root covers +-983 km, which is the +-600 km world with room
## to spare, and every grid at every depth is a whole number of BASE_CELL steps
## from the world origin -- which is what lets a fine edge land exactly on a
## coarse one without any snapping.
const ROOT_SPAN := BASE_CELL * float(CELLS) * 8192.0

## A node stops splitting once the eye is further away than this many of its own
## spans. This alone is the old ring scheme: rings of 48 chunks are exactly what
## a quadtree with K = 2 produces, which is why swapping one for the other buys
## nothing on its own. The saving is in the error test below.
const SPLIT_K := 2.0
## How far the drawn surface has to stand off the real one, in metres, before
## subdividing it is worth the triangles. Ground flatter than this stops early
## however close you get -- there is nothing there for the extra vertices to
## describe.
##
## An absolute height, not a fraction of the node's span. Scaled by span, the
## root -- 983 km across, over a world whose entire relief is two kilometres --
## could never clear its own threshold, so the tree never subdivided at all and
## the whole world came out as four chunks.
const ERR_ABS := 0.4

## How much less a node that is entirely under water is worth subdividing. The
## error metric measures the seabed as faithfully as it measures a mountain
## range, and spent the same triangles on it -- for relief that is under a
## couple of hundred metres of water and, from a submarine, in the dark.
##
## Read by the extension, which is where the tree is walked; here so that the
## rule is written down once, next to the other constants that shape it.
const SEABED_DETAIL := 0.12

## Every ground material, so the season can be pushed to all of them. The
## chunks are built as the tree splits, so there is no single material to hold.
var _ground_mats: Array = []

static func span_at(depth: int) -> float:
	return ROOT_SPAN / float(1 << depth)

## The highest ground in a node, measured if nobody has asked yet.
static func node_top(depth: int, ix: int, iz: int) -> float:
	return Sim.native.terrain_node_top(depth, ix, iz)

## A node that is already subdivided has to be got clearly further away before
## it merges again, and one that is not has to be got clearly closer before it
## splits.
##
## One, now: no hysteresis at all.
##
## It was added to stop the tree re-deciding on the same threshold and churning,
## and it did. But it is fundamentally at odds with the blend. A node hands over
## to its children at SPLIT_K spans, which is exactly where the children's blend
## reads 1 and they are shaped like it -- seamless. Take it back at 1.45 times
## that and the coarser chunk reappears 45% of the way through its *own* blend,
## partly morphed toward its parent, while the children it replaced were fully
## morphed to its unmorphed shape. That mismatch is a pop every time you fly
## away from something. Splitting and merging on the same distance makes both
## directions exact, and the shelf of built chunks -- which is what actually
## fixed the churn -- absorbs the crossing for nothing.
const HYST := 1.0
## Asking for chunks before they are needed was tried and made it worse.
##
## A chunk hands over invisibly only if it appears at the far end of its own
## blend, still drawn in its parent's shape, and 86 of 1222 were arriving half
## unfolded. The obvious fix is to order them sooner -- but the wanted set grows
## with the cube of the radius, so asking a quarter early put 715 chunks in the
## world instead of 505 and the longer queue swallowed the head start whole:
## 191 of 1518 arrived mid-blend, more than twice as many. The limit is the
## queue's throughput, not when it is asked.

## A node's identity as one integer.
##
## This was a formatted string, and every split test built three of them -- one
## for the hysteresis set, one for the error table, one for the water table.
## Walking the tree touches about ninety thousand of those, and one look at the
## whole tree therefore cost 29 ms: a visible hitch every time the ground was
## reconsidered. Depth needs four bits and the index twenty-seven each, which
## fits an int with room to spare.
##
## The walk is in the extension now and keys its own tables the same way; this
## is what the harness checks it against.
static func _node_key(depth: int, ix: int, iz: int) -> int:
	return (depth << 54) | ((ix & 0x7FFFFFF) << 27) | (iz & 0x7FFFFFF)

var _mat: ShaderMaterial
var mask_img: Image = null
var stats := {"chunks": 0, "tris": 0, "seam": 0.0}

const GROUND_SHADER := """
shader_type spatial;
// Radius of the planet the ground is drawn as a piece of. Zero draws it flat.
uniform float curve_radius = 6371000.0;
// Drawn from underneath as well. Terrain faces up, so with back faces culled
// every triangle of the seabed is a back face when you are below it: from a
// submarine you looked straight through the ground at the sky.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

// How far out the fine grain is worth drawing. Beyond this the ground goes back
// to flat biome colour, which is all you can resolve anyway and costs nothing.
uniform float detail_fade = 1100.0;

// Crossfade against the planet body: 1 draws the ground, 0 leaves it to the
// sphere. Done by dropping pixels on an interleaved gradient rather than by
// turning the ground transparent -- the ground would then have to be sorted
// against itself, and a quadtree of chunks has no sort order worth the name.
// Dithered it stays opaque, keeps writing depth, and simply thins out.
uniform float ground_fade = 1.0;

// Roads and made ground, baked once into a mask and sampled per fragment.
//
// These used to be painted into the vertex colours, which meant the sharpest a
// road could ever be was one terrain cell. The rings are centred on the
// airfield, so a town four kilometres out is drawn with 120 m cells and one ten
// kilometres out with 240 m — against a street grid of 128 m. Northgate had
// roughly one vertex every two blocks to say "street" with. No cell size fixes
// that: 15 m cells out at ten kilometres is three and a half million triangles
// for a single ring. In the mask it is one texture fetch and the geometry stops
// mattering.
uniform sampler2D ground_mask : filter_linear_mipmap, source_color;
uniform float mask_half = 18000.0;
// Where that box is. It used to be nailed to the world origin, which was fine
// while everything anyone had built stood around one airfield; with settlements
// three hundred kilometres away it follows whichever part of the world you are
// actually in.
uniform vec2 mask_centre = vec2(0.0, 0.0);
uniform vec3 tarmac : source_color = vec3(0.135, 0.133, 0.140);
// The roads themselves, painted sharp round the eye (`Terrain.follow_roads`):
// red the asphalt, green the kerb, blue the markings, each as a distance to its
// edge with the edge at 0.5 (`road_paint` in raster.rs). Two squares, the near one
// fine enough for the lines and the far one only for the asphalt and kerbs;
// past both, the coarse mask above. `_on` is how much of each to take (0 is
// off): `Terrain.follow_roads` fades it in when a square is first painted and
// out as the eye climbs past the height it is good for, so nothing snaps.
uniform sampler2D road_near : filter_linear_mipmap, repeat_disable;
uniform vec2 road_near_centre = vec2(0.0);
uniform float road_near_half = 256.0;
uniform float road_near_on = 0.0;
uniform sampler2D road_mid : filter_linear_mipmap, repeat_disable;
uniform vec2 road_mid_centre = vec2(0.0);
uniform float road_mid_half = 1024.0;
uniform float road_mid_on = 0.0;
// The widest, at four metres a texel: only the asphalt, but sharp streets out
// to a few kilometres instead of the coarse mask's smear.
uniform sampler2D road_far : filter_linear_mipmap, repeat_disable;
uniform vec2 road_far_centre = vec2(0.0);
uniform float road_far_half = 4096.0;
uniform float road_far_on = 0.0;
uniform vec3 kerb_col : source_color = vec3(0.46, 0.45, 0.43);
uniform vec3 paint_col : source_color = vec3(0.86, 0.85, 0.80);
// Concrete and hardstanding, not wet earth. At 0.335 this was darker than the
// grass it replaced, so every town read as a stain on the map rather than as a
// built-up place.
uniform vec3 made_ground : source_color = vec3(0.56, 0.55, 0.53);
// how far from the eye a town's paving, the stone in its roads and the rest
// are drawn; past it the same tones, averaged, and nothing worked out
uniform float town_lod = 160.0;

// The climate field, baked once for the whole world: red is temperature noise,
// green is moisture, both already mapped to 0..1. The biome rule is otherwise
// closed-form arithmetic, so with these two numbers available per fragment the
// ground colour can be evaluated where it is drawn instead of at the corners of
// a cell.
uniform sampler2D climate : filter_linear;
uniform float world_half = 600000.0;
// The planet's frame, for working out where a fragment is on it.
uniform float round_world = 0.0;
uniform float planet_r = 6371000.0;
uniform float climate_squeeze = 7.5;
uniform float season = 0.0;
uniform float season_amp = 0.12;
uniform vec3 chart_origin = vec3(0.0, 1.0, 0.0);
uniform vec3 chart_east = vec3(1.0, 0.0, 0.0);
uniform vec3 chart_south = vec3(0.0, 0.0, 1.0);
uniform vec3 planet_north = vec3(0.0, 0.0, -1.0);
uniform float water_level = -35.0;

// Craters (`Craters`): each is drawn as a patch of its own, finer than any
// chunk, and the chunks leave a hole for it -- x, z and the hole's radius
// squared, nearest the eye first. `crater_box` bounds them all, so ground
// nowhere near one asks nothing. A patch is this same material with
// `crater_patch` set: it is not cut, and it is turned earth (COLOR.r of it)
// with no road or made ground painted on it.
uniform vec4 craters[48];
uniform int crater_n = 0;
uniform vec4 crater_box = vec4(0.0);
instance uniform float crater_patch = 0.0;
const vec3 C_EARTH = vec3(0.42, 0.34, 0.25);
const vec3 C_CLAY = vec3(0.50, 0.41, 0.30);
const vec3 C_SCORCH = vec3(0.17, 0.15, 0.13);

varying vec3 wpos;
varying vec3 wnrm;

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), u.x),
			   mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), u.x), u.y);
}

// The palette, and the biome rule itself, transcribed from Sim.biomes.weights.
// It lives here as well as there because the two need to agree exactly: the
// scatter asks the CPU which biome a point is in to choose a species, and the
// ground under those trees is painted by this.
const vec3 C_SNOW   = vec3(0.93, 0.95, 0.98);
const vec3 C_ROCK   = vec3(0.31, 0.28, 0.26);
const vec3 C_FOREST = vec3(0.13, 0.24, 0.12);
const vec3 C_GRASS  = vec3(0.22, 0.33, 0.15);
const vec3 C_STEPPE = vec3(0.44, 0.41, 0.23);
const vec3 C_SAND   = vec3(0.60, 0.55, 0.38);
const vec3 C_MARSH  = vec3(0.19, 0.28, 0.20);

// `upness` is the normal's y: 1 is flat ground, 0 is a wall. `cl` is the
// climate sample. Returns the colour in sRGB, as the palette is authored.
vec3 biome_at(vec2 xz, float y_in, float upness, vec2 cl) {
	// Height above the sea under this point, not the world `y`.
	//
	// The two are the same on a flat world and are not on a planet: the ground
	// falls away from the middle of the chart, so a place's height -- and with
	// it its snow line, its treeline and its beaches -- depended on where the
	// chart happened to be centred. `Sim.biomes.weights` makes the same
	// correction, and the two have to agree or the ground is not the colour the
	// game thinks it is.
	float y = y_in;
	if (round_world > 0.5) {
		float rr = length(xz);
		y += planet_r * (1.0 - cos(rr / planet_r));
	}
	// Where this is on the planet, not where it is on the chart. See
	// `Sim.climate_lat`: the flat world reads the pair's `z`, which makes a
	// place's climate depend on where the chart happens to be centred.
	float lat;
	if (round_world > 0.5) {
		float s = max(length(xz), 1.0);
		float ang = s / planet_r;
		vec3 d = chart_origin * cos(ang)
			+ (chart_east * (xz.x / s) + chart_south * (xz.y / s)) * sin(ang);
		lat = clamp(abs(dot(normalize(d), planet_north)) * climate_squeeze,
			0.0, 1.0);
	} else {
		lat = clamp(abs(xz.y) / (world_half * 0.85), 0.0, 1.0);
	}
	// What the season is worth here. Nothing at the equator, most at the poles,
	// and opposite signs either side of the line -- which is the difference
	// between one hemisphere having winter and both of them having it at once.
	// `slat` is the signed latitude; `lat` above is it folded.
	float warmth = 0.0;
	if (round_world > 0.5) {
		float s2 = max(length(xz), 1.0);
		float ang2 = s2 / planet_r;
		vec3 d2 = chart_origin * cos(ang2)
			+ (chart_east * (xz.x / s2) + chart_south * (xz.y / s2)) * sin(ang2);
		warmth = season * dot(normalize(d2), planet_north) * season_amp;
	}
	float band = 1.0 - lat * 1.25;
	float belt = clamp(1.0 - abs(lat - 0.32) * 3.0, 0.0, 1.0);
	float temp = clamp(band * 0.70 + cl.r * 0.42
		- clamp((y - 300.0) / 2200.0, 0.0, 1.0) * 0.85
		+ warmth, 0.0, 1.0);
	float moist = clamp(cl.g
		+ clamp(1.0 - abs(y - water_level) / 900.0, 0.0, 1.0) * 0.25
		- belt * 0.66, 0.0, 1.0);
	float steep = clamp((0.90 - upness) / 0.34, 0.0, 1.0);
	float w_snow = clamp((y - 1500.0) / 700.0, 0.0, 1.0) * (1.0 - steep * 0.7)
			* clamp(1.0 - temp * 1.4, 0.0, 1.0)
		+ clamp((y - 2400.0) / 500.0, 0.0, 1.0)
		+ clamp((0.18 - temp) / 0.18, 0.0, 1.0) * 1.6;
	float w_rock = steep + clamp((y - 1100.0) / 1400.0, 0.0, 1.0) * 0.5;
	float w_forest = clamp(moist * 1.5 - 0.35, 0.0, 1.0)
		* clamp(temp * 1.6, 0.0, 1.0)
		* clamp(1.0 - (y - 200.0) / 1500.0, 0.0, 1.0);
	float w_grass = clamp(1.0 - abs(moist - 0.55) * 3.2, 0.0, 1.0) * 0.85
		* clamp(1.0 - (y - 400.0) / 1600.0, 0.0, 1.0);
	float w_steppe = clamp(0.62 - moist, 0.0, 1.0) * 1.7
		* clamp(temp * 1.3, 0.0, 1.0);
	float w_sand = clamp(1.0 - abs(y - water_level) / 26.0, 0.0, 1.0) * 1.4
		+ clamp(0.40 - moist, 0.0, 1.0) * clamp(temp - 0.30, 0.0, 1.0) * 7.0;
	float w_marsh = clamp(moist - 0.72, 0.0, 1.0) * 2.2
		* clamp(1.0 - abs(y - water_level) / 140.0, 0.0, 1.0);
	float total = w_snow + w_rock + w_forest + w_grass + w_steppe
		+ w_sand + w_marsh;
	vec3 c = C_GRASS;
	if (total >= 0.001) {
		c = (C_SNOW * w_snow + C_ROCK * w_rock + C_FOREST * w_forest
			+ C_GRASS * w_grass + C_STEPPE * w_steppe + C_SAND * w_sand
			+ C_MARSH * w_marsh) / total;
	}
	// the seabed, which the biome field knows nothing about
	if (y < water_level) {
		float deep = clamp((water_level - y) / 150.0, 0.0, 1.0);
		vec3 bed = mix(vec3(0.46, 0.42, 0.33), vec3(0.17, 0.18, 0.19), deep);
		c = mix(c, bed, clamp((water_level - y) / 10.0, 0.0, 1.0));
	}
	return c;
}

// Which detail level draws a chunk is decided by how far it is from the eye,
// and the change from one level to the next is a visible jump in the ground
// unless the finer one arrives already shaped like the coarser one. UV2.x
// carries, per vertex, the difference between this chunk's own height there and
// the height its parent level draws; blending that in across the band where the
// switch happens makes the two identical at the moment of the change, and then
// unfolds the detail as you close on it.
//
// The blend is worked out per vertex from that vertex's own distance rather
// than once per chunk, so two chunks meeting along an edge agree on it exactly
// and the morph cannot tear a seam open. SPLIT_K matches the constant the
// quadtree splits on.
// The chunk's own width rides in UV2.y rather than coming down as a per
// instance uniform, so the mesh carries everything the morph needs and there is
// no second channel to get out of step with it.
const float SPLIT_K = 2.0;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float lo = SPLIT_K * UV2.y;
	float hi = 2.0 * lo;
	// In three dimensions, matching the test that decides which level draws
	// this chunk at all. Measured flat they disagree the moment you gain any
	// height, and the blend then no longer lines up with the hand-over.
	float m = clamp((distance(wp, CAMERA_POSITION_WORLD) - lo)
		/ max(hi - lo, 1.0), 0.0, 1.0);
	VERTEX.y += m * UV2.x;
	// ...and the normal goes with it. The vertex carries the normal of the
	// triangle it was built with; the morph then moves the vertex, so through a
	// hand-over the shading belonged to a shape the ground no longer had, and
	// slope-dependent rock came and went across whole hillsides. TANGENT holds
	// the normal the level above draws there, and the same blend takes one to
	// the other.
	//
	// Done here and not from screen-space derivatives in the fragment stage:
	// derivatives are computed per two-by-two pixel quad, so every quad
	// straddling a triangle edge gets a normal belonging to neither -- which
	// speckles the whole surface and is worse than the fault it fixed.
	NORMAL = normalize(mix(NORMAL, TANGENT, m));
	// Planet curvature, applied to the drawn surface only.
	//
	// The simulation is a height field on a plane and everything in it — every
	// road wheel's contact, every missile's ground test, the router, the
	// survey, the water plane — is written against that. What curvature does is
	// bend the ground AWAY from the viewer with distance, which is what a
	// planet looks like: the horizon drops, and something far off goes below it
	// feet first instead of shrinking to a dot on a flat plate.
	//
	// Falling away as d^2 / 2R is the exact sagitta of a sphere of radius R for
	// small angles, so with R set to the Earth's this is not an approximation of
	// the curve, it IS the curve — it is only the physics that stays flat.
	// About the WORLD ORIGIN, not the camera. Curving away from the viewer is
	// the cheap trick that keeps whoever is looking permanently on top of the
	// hill — it looks right and is a lie, and worse, it cannot agree with the
	// physics, because `Sim.height_at` has to answer the same question without
	// knowing where anyone is standing. Both now drop by exactly d^2/2R from
	// the same fixed point, so the ground you see and the ground you land on
	// are the same surface.
	if (curve_radius > 0.0) {
		vec3 wv = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		VERTEX.y -= (wv.x * wv.x + wv.z * wv.z) / (2.0 * curve_radius);
	}
	// The colour needs no morph of its own any more. It used to be carried per
	// vertex and blended toward the parent level's colour through a hand-over;
	// now the fragment stage works it out from this position and this normal,
	// both of which are already morphed, so it follows them continuously and
	// there is nothing left to step.
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// How much of a painted square to take at `ruv`: all of it in the middle,
// thinning out to nothing at its edge. The edge is a rounded square, not the
// square itself, so where the sharp roads give way to the coarser ones is a
// soft band and not a straight line with corners.
float road_w(vec2 ruv, float inner, float on) {
	vec2 q = abs(ruv - vec2(0.5)) * 2.0;
	q *= q;
	float edge = sqrt(sqrt(q.x * q.x + q.y * q.y));
	return on * (1.0 - smoothstep(inner, 1.0, edge));
}

// Each channel is a distance to its edge, which is at 0.5: cut it there, as
// soft as a pixel on the screen and no softer.
vec4 road_cut(vec4 r) {
	vec4 fw = max(fwidth(r), vec4(0.004)) * 0.75;
	return smoothstep(vec4(0.5) - fw, vec4(0.5) + fw, r);
}

void fragment() {
	if (ground_fade < 0.999) {
		float ign = fract(52.9829189 * fract(dot(FRAGCOORD.xy,
			vec2(0.06711056, 0.00583715))));
		if (ground_fade <= ign) {
			discard;
		}
	}
	if (crater_patch < 0.5 && crater_n > 0
			&& wpos.x > crater_box.x && wpos.z > crater_box.y
			&& wpos.x < crater_box.z && wpos.z < crater_box.w) {
		for (int i = 0; i < crater_n; i++) {
			vec2 dd = wpos.xz - craters[i].xy;
			if (dot(dd, dd) < craters[i].z) {
				discard;
			}
		}
	}
	// underside: the surface faces up, so light it with the normal turned round
	// rather than as though the sun were shining up through it
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 gn = wnrm;
	// The biome colour, worked out here rather than at the corners of the cell.
	// Baked per vertex it was interpolated across the two triangles a cell is
	// drawn as, and linear interpolation over a split quad is not bilinear: it
	// creases along the diagonal wherever the four corners are not coplanar in
	// colour, which is most of the time. Every cell in the world showed its own
	// triangulation. Evaluated against the fragment's own position it is a
	// continuous function of the ground and there is no diagonal to see -- and
	// because it reads the morphed height and the morphed normal, it also stays
	// continuous through a level change instead of stepping as the vertices are
	// rebuilt.
	vec2 cuv = clamp((wpos.xz + vec2(world_half)) / (world_half * 2.0),
		vec2(0.0), vec2(1.0));
	vec3 base = pow(biome_at(wpos.xz, wpos.y, gn.y,
		texture(climate, cuv).rg), vec3(2.2));
	float d = length(wpos - CAMERA_POSITION_WORLD);
	float near = 1.0 - smoothstep(0.0, detail_fade, d);
	float grain = vnoise(wpos.xz * 0.42) * 0.6 + vnoise(wpos.xz * 1.7) * 0.4;
	float patch = vnoise(wpos.xz * 0.031);
	// large scale mottling everywhere, fine grain only where it can be resolved
	base *= 0.90 + 0.20 * patch;
	base *= mix(1.0, 0.80 + 0.40 * grain, near * 0.85);
	// Anything steep enough sheds its cover and shows rock -- but a chunk skirt
	// is a vertical wall dropped at the tile edge to hide the T-junction, and
	// treating it as a cliff painted a dark band down every seam in the map.
	// Fade the rock back out as the face approaches vertical, which real ground
	// never is and a skirt always is.
	float slope = 1.0 - clamp(gn.y, 0.0, 1.0);
	float rock_amt = smoothstep(0.38, 0.72, slope) * (1.0 - smoothstep(0.88, 0.99, slope));
	vec3 rock = vec3(0.20, 0.19, 0.18) * (0.75 + 0.5 * grain);
	base = mix(base, rock, rock_amt * 0.7);
	// Built-up ground first, then the roads over it, so a street reads as a
	// dark line on pavement rather than as a dark line on grass.
	vec2 muv = (wpos.xz - mask_centre) / (mask_half * 2.0) + vec2(0.5);
	float road_amt = 0.0;
	float town_amt = 0.0;
	if (muv.x > 0.0 && muv.x < 1.0 && muv.y > 0.0 && muv.y < 1.0) {
		vec2 mk = texture(ground_mask, muv).rg;
		road_amt = mk.r;
		town_amt = mk.g;
	}
	// The painted roads, where there are any: they take over from the coarse
	// mask's smear, which was a road's worth of stain thirty metres wide.
	float kerb_amt = 0.0;
	float paint_amt = 0.0;
	float cam_d = length(VERTEX);
	if (road_far_on > 0.001) {
		vec2 ruv = (wpos.xz - road_far_centre) / (road_far_half * 2.0) + vec2(0.5);
		float w = road_w(ruv, 0.55, road_far_on);
		if (w > 0.0) {
			vec4 cv = road_cut(texture(road_far, ruv));
			road_amt = mix(road_amt, cv.r, w);
			kerb_amt = mix(kerb_amt, cv.g, w);
		}
	}
	if (road_mid_on > 0.001) {
		vec2 ruv = (wpos.xz - road_mid_centre) / (road_mid_half * 2.0) + vec2(0.5);
		float w = road_w(ruv, 0.65, road_mid_on);
		if (w > 0.0) {
			vec4 cv = road_cut(texture(road_mid, ruv));
			road_amt = mix(road_amt, cv.r, w);
			kerb_amt = mix(kerb_amt, cv.g, w);
		}
	}
	if (road_near_on > 0.001) {
		vec2 ruv = (wpos.xz - road_near_centre) / (road_near_half * 2.0) + vec2(0.5);
		float w = road_w(ruv, 0.7, road_near_on);
		if (w > 0.0) {
			vec4 cv = road_cut(texture(road_near, ruv));
			road_amt = mix(road_amt, cv.r, w);
			kerb_amt = mix(kerb_amt, cv.g, w);
			// the lines only as near as they can be made out
			paint_amt = cv.b * w * (1.0 - smoothstep(160.0, 300.0, cam_d));
		}
	}
	float grit = (grain - 0.5) * 0.09;
	if (crater_patch > 0.5) {
		// nothing built survives in a hole: no road, no kerb, no paving --
		// fading back in across the thrown earth to the patch's edge, where it
		// is the ground round it exactly and no ring shows
		float keep = 1.0 - COLOR.r;
		road_amt *= keep;
		kerb_amt *= keep;
		paint_amt *= keep;
		town_amt *= keep;
		// loose earth thrown about the slopes and the lip, in clods, and the
		// middle blackened where it went off
		float clod = vnoise(wpos.xz * 2.3) * 0.55 + vnoise(wpos.xz * 6.1) * 0.45;
		vec3 earth = mix(C_EARTH, C_CLAY, clod) * (0.82 + 0.3 * grain);
		earth = mix(earth, C_SCORCH * (0.8 + 0.4 * clod), smoothstep(0.35, 0.9, COLOR.g));
		base = mix(base, pow(earth, vec3(2.2)), COLOR.r);
	}
	// What a town is made of, close to: paving slabs on the made ground, the
	// stones in the asphalt, its patches, cracks and oil, the blocks of the
	// kerb. It was one flat colour for each, and a street looked like a
	// painted floor. Only near the eye (`town_lod`): past it the same tones
	// averaged, so nothing changes as it fades and nothing far off is worked
	// out at all; and each pattern goes as its lines get finer than a pixel
	// (`mpp`), which is what kept the joints from crawling into moire.
	vec3 made_c = pow(made_ground, vec3(2.2)) * (1.0 + grit);
	vec3 tar_c = tarmac * (1.0 + grit * 0.5);
	vec3 kerb_c = kerb_col * (1.0 + grit);
	float wet = 0.0;
	float mpp = length(fwidth(wpos.xz));
	float lod = 1.0 - smoothstep(town_lod * 0.6, town_lod, cam_d);
	if (lod > 0.0 && town_amt + road_amt + kerb_amt > 0.02) {
		vec2 p = wpos.xz;
		float sharp = 1.0 - smoothstep(0.008, 0.035, mpp);
		float speck = 1.0 - smoothstep(0.004, 0.02, mpp);
		// paving: 60 cm slabs, every other row half a slab along, each laid
		// a shade apart, worn and stained where people walk
		float row = floor(p.y / 0.6);
		float sx = p.x / 0.6 + row * 0.5;
		vec2 sf = vec2(fract(sx), fract(p.y / 0.6));
		float jd = min(min(sf.x, 1.0 - sf.x), min(sf.y, 1.0 - sf.y)) * 0.6;
		float joint = (1.0 - smoothstep(0.006, 0.014, jd)) * sharp;
		float slab = h21(vec2(floor(sx), row));
		float stain = smoothstep(0.55, 0.85, vnoise(p * 0.45)) * 0.22;
		float pave = (0.975 + 0.16 * (slab - 0.5) * sharp + 0.08 * (vnoise(p * 9.0) - 0.5) * speck)
			* (1.0 - stain) * (1.0 - 0.38 * joint);
		made_c *= mix(1.0, pave, lod);
		// asphalt: the stone in it, light and dark; patches cut out and laid
		// again, darker and newer; cracks that wander; oil where cars stand
		float stone = vnoise(p * 38.0) * 0.6 + vnoise(p * 91.0) * 0.4;
		vec2 pc = floor(p / 3.5);
		vec2 pf = abs(fract(p / 3.5) - 0.5) * 3.5;
		float is_patch = step(0.86, h21(pc + 17.0))
			* (1.0 - smoothstep(1.15, 1.25, max(pf.x, pf.y * (0.6 + h21(pc) * 0.8))));
		float crack_n = abs(vnoise(p * 0.9) - 0.5) + abs(vnoise(p * 3.7 + 4.0) - 0.5) * 0.35;
		float crack = (1.0 - smoothstep(0.006, 0.02, crack_n)) * sharp
			* smoothstep(0.45, 0.6, vnoise(p * 0.13 + 9.0));
		float oil = smoothstep(0.62, 0.82, vnoise(p * 0.55 + 3.0)) * smoothstep(0.4, 0.7, vnoise(p * 0.07));
		float asph = (1.0 + 0.34 * (stone - 0.5) * speck)
			* (1.0 - 0.22 * is_patch) * (1.0 - 0.5 * crack) * (1.0 - 0.35 * oil) * 1.045;
		tar_c *= mix(1.0, asph, lod);
		wet = oil * lod * road_amt;
		// kerb: dressed stone, a metre a block, chipped
		float kb = h21(floor(p * 1.0) + 5.0);
		kerb_c *= mix(1.0, (0.9 + 0.18 * (kb - 0.5)) * (0.94 + 0.12 * (stone - 0.5) * speck), lod);
	}
	base = mix(base, made_c, town_amt * 0.78);
	// (A `source_color` uniform is already linear: raised to 2.2 again, as
	// the tarmac was, a road came out all but black, and the deck's road --
	// the same colour, given once -- did not match the one it ran on from.)
	base = mix(base, tar_c, road_amt * 0.94);
	base = mix(base, kerb_c, kerb_amt * 0.9);
	// worn: a little of the road through the paint
	base = mix(base, paint_col, paint_amt * (0.75 + 0.25 * grain));
	ALBEDO = base;
	float earthy = crater_patch > 0.5 ? COLOR.r : 0.0;
	ROUGHNESS = mix(0.95 - 0.12 * grain - 0.35 * wet, 1.0, earthy);
	SPECULAR = mix(0.5, 0.15, earthy);
	METALLIC = 0.0;
}
"""

## Ground material: biome colour from the vertices, texture from a couple of
## octaves of value noise in world space. Flat vertex colour reads as a painted
## backdrop at low level, and gives a fast jet nothing to sweep past.
func _ground_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = GROUND_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("mask_half", MASK_HALF)
	m.set_shader_parameter("mask_centre", mask_centre)
	m.set_shader_parameter("ground_mask", _bake_ground_mask())
	m.set_shader_parameter("climate", _bake_climate())
	m.set_shader_parameter("world_half", Sim.WORLD_HALF)
	m.set_shader_parameter("water_level", Sim.WATER_LEVEL)
	# Who bends the ground onto the planet.
	#
	# On the flat world the field is a plane and the shader curves it. On the
	# planet the field is already a function of a direction, so the heights come
	# back curved and the shader must leave them alone -- bending them a second
	# time drops the horizon twice as fast as it should and the ground closes
	# over your head at a hundred kilometres.
	m.set_shader_parameter("curve_radius", 0.0 if Sim.globe else Sim.PLANET_R)
	_climate_frame(m)
	return m

## Tell the ground where it is on the planet, so its climate can be a fact about
## the place rather than about the chart. Called again whenever the chart moves.
func _climate_frame(m: ShaderMaterial) -> void:
	m.set_shader_parameter("round_world", 1.0 if Sim.globe else 0.0)
	m.set_shader_parameter("planet_r", Sim.PLANET_R)
	m.set_shader_parameter("climate_squeeze", Sim.CLIMATE_SQUEEZE)
	m.set_shader_parameter("season_amp", Sim.SEASON_AMP)
	m.set_shader_parameter("season", Sim.season)
	_ground_mats.append(m)
	m.set_shader_parameter("chart_origin", Sim.chart_origin)
	m.set_shader_parameter("chart_east", Sim.chart_east)
	m.set_shader_parameter("chart_south", Sim.chart_south)
	m.set_shader_parameter("planet_north", Sim.PLANET_NORTH)

## The chart has moved: the ground's idea of where it is has moved with it.
## Asked for and not yet arrived, and whether the chart moved again meanwhile.
var _clim_want := false
var _clim_again := false

func rechart() -> void:
	if _mat == null:
		return
	_climate_frame(_mat)
	# and the climate picture itself, which is drawn over the ground the chart
	# is on rather than over a fixed square of world
	#
	# Asked for, not waited on. A million texels of two noise fields is a
	# twentieth of a second on its own and half a second while the map sheet is
	# being drawn beside it, and both used to land on the frame the chart moved.
	# The ground keeps the climate it has until this arrives, which is a few
	# frames of colour drawn for the country next door.
	if Sim.globe and not _ask_climate():
		_clim_again = true

func _ask_climate() -> bool:
	if not Sim.native.climate_request(CLIMATE_N, Sim.WORLD_HALF):
		return false
	_clim_want = true
	_clim_again = false
	return true

## Take a finished climate picture, if there is one. Pumped every frame by the
## world.
func pump_climate() -> void:
	if _clim_want and Sim.native.climate_ready():
		var buf: PackedByteArray = Sim.native.climate_take()
		if buf.size() == CLIMATE_N * CLIMATE_N * 4 and _mat != null:
			var img := Image.create_from_data(CLIMATE_N, CLIMATE_N, false,
				Image.FORMAT_RGH, buf)
			if OS.has_feature("headless") or OS.is_debug_build():
				climate_img = img.duplicate()   # for the harness to sample
			_mat.set_shader_parameter("climate",
				ImageTexture.create_from_image(img))
		_clim_want = false
	if _clim_again and not _clim_want:
		_ask_climate()

## How much of the ground to draw, against the planet body fading in behind it.
## Both surfaces are told, or the sea stays behind after the land has gone.
func set_ground_fade(f: float) -> void:
	if _mat != null:
		_mat.set_shader_parameter("ground_fade", f)
	if _sea_mat != null:
		_sea_mat.set_shader_parameter("ground_fade", f)
	# Gone means not drawn. Faded to nothing the disc still wrote its depth,
	# and anything behind it that came later failed against it.
	if is_instance_valid(_sea_mi):
		_sea_mi.visible = f > 0.002

const CLIMATE_N := 1024               # texels across the whole world

## Temperature and moisture, rasterised once over the world.
##
## Both are low-frequency climate fields -- the shortest wavelength in either is
## about thirty kilometres -- so at 1.2 km to a texel a linear fetch reproduces
## them to well under the width of the bands they draw. Sampling them per
## fragment is what lets the biome rule run where the ground is drawn instead of
## at the corners of a cell.
func _bake_climate() -> ImageTexture:
	var n := CLIMATE_N
	var t0 := Time.get_ticks_msec()
	var buf: PackedByteArray
	# On the planet this is a picture of the country under the chart, and the
	# chart moves -- so it is neither the same picture as last time nor worth
	# keeping on disk.
	if Sim.globe:
		buf = Sim.native.climate_map_globe(n, Sim.WORLD_HALF)
	else:
		var cached: Variant = WorldBake.get_baked("climate_%d" % n)
		if cached is PackedByteArray \
				and (cached as PackedByteArray).size() == n * n * 4:
			buf = cached
		else:
			buf = Sim.native.climate_map(n, Sim.WORLD_HALF)
			WorldBake.put("climate_%d" % n, buf)
	stats["climate_ms"] = Time.get_ticks_msec() - t0
	var img := Image.create_from_data(n, n, false, Image.FORMAT_RGH, buf)
	if OS.has_feature("headless") or OS.is_debug_build():
		climate_img = img.duplicate()   # for the harness to sample
	return ImageTexture.create_from_image(img)

## The climate texture as an image, kept only where something will measure it.
var climate_img: Image = null

const MASK_N := 4096                  # texels across the inhabited box
const MASK_HALF := 18000.0            # and how far that box reaches

## Rasterise the road network and the town footprints into one mask: red is
## tarmac, green is made ground.
##
## Stamped segment by segment rather than sampled point by point. Asking the
## distance field for every one of sixteen million texels would take minutes;
## drawing 164 capsules into a byte array takes a moment, and it is the same
## picture. The resolution works out at 8.8 m to a texel, which is what a ten
## metre street needs to read as a line rather than as a suggestion.
## Which part of the world the mask currently covers.
var mask_centre := Vector2.ZERO

func _bake_ground_mask() -> ImageTexture:
	var t0 := Time.get_ticks_msec()
	var shapes: Array = _mask_shapes(mask_centre)
	var img: Image = _mask_image(mask_centre, shapes)
	return _mask_texture(img, t0)

## The towns and roads that reach into the box round `c`, for the rasteriser.
## Read on the main thread (they are the road network's), cheap next to the
## sixteen million texels they become.
func _mask_shapes(c: Vector2) -> Array:
	var discs := PackedFloat32Array()      # x, z, solid, fade, channel
	for pad in Sim.roads.town_pads:
		var pc: Vector2 = pad["c"]
		var pr: float = pad["r"]
		if not _in_box_of(c, pc, pr * 1.4):
			continue
		discs.append_array(PackedFloat32Array([pc.x, pc.y, pr * 1.02, pr * 1.32, 1.0]))
	var caps := PackedFloat32Array()       # ax, az, bx, bz, solid, fade, channel
	# the network: trunk roads wide, streets narrow
	for src in [[Sim.roads.ROADS, 9.0, 30.0, 40.0], [Sim.roads.segments, 5.0, 13.0, 20.0]]:
		var solid: float = src[1]
		var fade: float = src[2]
		var reach: float = src[3]
		for r in (src[0] as Array):
			var a: Vector2 = r[0]
			var b: Vector2 = r[1]
			if not _in_box_of(c, a, reach) and not _in_box_of(c, b, reach):
				continue
			caps.append_array(PackedFloat32Array([a.x, a.y, b.x, b.y,
				solid, fade, 0.0]))
	return [discs, caps]

## The mask round `c`, mipmapped, off the disk if it has been made before and
## rasterised (and kept) if not. Safe on a worker. Kept as a file of its own
## per centre rather than in the world bake, which is read whole into memory:
## every region's thirty-odd megabytes were being carried for the session.
const MASK_CACHE := "user://mask_cache"
static var _mask_sig := ""

static func mask_path(c: Vector2) -> String:
	if _mask_sig == "":
		_mask_sig = WorldBake.signature().substr(0, 16)
	return "%s/%s_%d_%d_%d.bin" % [MASK_CACHE, _mask_sig, MASK_N, int(c.x), int(c.y)]

func _mask_image(c: Vector2, shapes: Array) -> Image:
	var n := MASK_N
	var path := mask_path(c)
	var buf := PackedByteArray()
	if FileAccess.file_exists(path):
		var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
		if f != null:
			var sz: int = f.get_32()
			buf = f.get_buffer(sz)
			f.close()
	if buf.size() != n * n * 2:
		var made: Array = Sim.native.ground_mask(shapes[0], shapes[1], n, MASK_HALF, c)
		buf = made[0]
		var cover: Vector2 = made[1]
		stats["mask_road_px"] = int(cover.x)
		stats["mask_town_px"] = int(cover.y)
		DirAccess.make_dir_recursive_absolute(MASK_CACHE)
		var w := FileAccess.open_compressed(path + ".part", FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
		if w != null:
			w.store_32(buf.size())
			w.store_buffer(buf)
			w.close()
			DirAccess.rename_absolute(path + ".part", path)
	stats["mask_m_per_texel"] = snappedf(MASK_HALF * 2.0 / float(n), 0.01)
	var img := Image.create_from_data(n, n, false, Image.FORMAT_RG8, buf)
	return img

## Made (or read back) ahead of time, for the loading screen: the box round
## `c` is on disk afterwards, so moving the painted ground there is a read.
func mask_on_disk(c: Vector2) -> bool:
	return FileAccess.file_exists(mask_path(c))

func prepare_mask(c: Vector2) -> void:
	if not mask_on_disk(c):
		_mask_image(c, _mask_shapes(c))

func _mask_texture(img: Image, t0: int) -> ImageTexture:
	# A second 33 MB copy is only worth carrying when something is going to
	# measure it; in a normal session the GPU has the only copy it needs.
	if OS.has_feature("headless") or OS.is_debug_build():
		mask_img = img.duplicate()      # un-mipmapped, for the harness
	if not img.has_mipmaps():
		img.generate_mipmaps()
	stats["mask_ms"] = Time.get_ticks_msec() - t0
	return ImageTexture.create_from_image(img)

## Move the painted box to another part of the world. Read (or rasterised) and
## mipmapped on a worker, and swapped in -- picture and centre together -- once
## it is ready: done in line it was a second and more of frozen screen, four
## the first time, every time the view went to another region.
var _mask_task := -1
var _mask_want := Vector2.INF
var _mask_ready: Image = null
var _mask_t0 := 0

func set_mask_centre(c: Vector2) -> void:
	if _mat == null:
		return
	if mask_centre.distance_to(c) < 1.0 and _mask_task < 0:
		return
	if _mask_task >= 0:
		return            # one at a time; asked again next frame if still wanted
	if _mask_want.distance_to(c) < 1.0 and _mask_ready != null:
		return
	_mask_want = c
	_mask_t0 = Time.get_ticks_msec()
	var shapes: Array = _mask_shapes(c)
	_mask_task = WorkerThreadPool.add_task(func() -> void:
		var img: Image = _mask_image(c, shapes)
		img.generate_mipmaps()
		_mask_ready = img, true, "ground mask")

## Swap a finished mask in. Called every frame.
func pump_mask() -> void:
	if _mask_task < 0 or not WorkerThreadPool.is_task_completed(_mask_task):
		return
	WorkerThreadPool.wait_for_task_completion(_mask_task)
	_mask_task = -1
	var img: Image = _mask_ready
	_mask_ready = null
	if img == null or _mat == null:
		return
	mask_centre = _mask_want
	_mat.set_shader_parameter("mask_centre", mask_centre)
	_mat.set_shader_parameter("ground_mask", _mask_texture(img, _mask_t0))
	print("[mask] the painted ground moved to %s: %d ms, off the main thread" % [
		str(mask_centre.round()), Time.get_ticks_msec() - _mask_t0])

## What the ground actually shows at a world point: red tarmac, green made
## ground, straight out of the baked mask.
func mask_at(x: float, z: float) -> Vector2:
	if mask_img == null:
		return Vector2.ZERO
	var tpm: float = float(MASK_N) / (MASK_HALF * 2.0)
	var i := clampi(int((x - mask_centre.x + MASK_HALF) * tpm), 0, MASK_N - 1)
	var j := clampi(int((z - mask_centre.y + MASK_HALF) * tpm), 0, MASK_N - 1)
	var c := mask_img.get_pixel(i, j)
	return Vector2(c.r, c.g)

## Is any of this worth stamping, or is it in a different part of the world?
## Clamping put every distant town and road on the edge texels of the box, as a
## smear down one side of the map.
func _in_box(c: Vector2, r: float) -> bool:
	return _in_box_of(mask_centre, c, r)

func _in_box_of(box: Vector2, c: Vector2, r: float) -> bool:
	return absf(c.x - box.x) < MASK_HALF + r \
		and absf(c.y - box.y) < MASK_HALF + r

## Live leaves, keyed by depth and grid index plus the depths of the four
## neighbours -- because those decide how the edges are conformed, and a node
## whose neighbour has changed detail needs rebuilding even though its own
## detail has not.
var _live: Dictionary = {}
var _centre := Vector3(1e12, 0.0, 1e12)
var _pending: Array = []
var _retire: Dictionary = {}
## The batch currently out with the worker pool: the jobs, a slot per job for
## what comes back, and the group id to poll.
var _batch: Array = []
var _batch_out: Array = []
var _batch_id := -1
var _batch_done := false
## Set by the churn harness: base key -> how many times it has been built.
var debug_builds: Dictionary = {}
var debug_count := false
var debug_pop: Array = []
var debug_seen: Dictionary = {}
var debug_nb_bad := 0

## Chunks that were live and are not any more, kept built and hidden rather than
## thrown away.
##
## A viewer that crosses a detail threshold and crosses back -- a helicopter
## orbiting a point, a circuit round the field, anything that is not flying in a
## straight line -- asks for exactly the same geometry it just discarded.
## Rebuilding it is 289 height samples and a mesh, and doing that continuously
## is what "the terrain reloads while I am looking at it" is. Coming back is now
## free: the mesh is still there, it is just hidden.
## Sized from the working set rather than guessed: a lap of a tight orbit
## touches about 760 distinct chunks, and a shelf smaller than that evicts the
## far side of the circle before you come round to it again.
const CACHE_MAX := 1200

var _cache: Dictionary = {}
var _cache_age: Array = []
var _retire_key: Dictionary = {}
## What the last look at the tree asked for, so a chunk that finishes building
## after the viewer has moved on is not hung in the tree anyway.
var _want_keys: Dictionary = {}
## Whether the world has been brought fully up to date at least once. Until it
## has, a chunk arriving is the world being built rather than a hand-over.
var _settled := false

func build() -> void:
	prepare()
	flush_pending()

## Everything that has to happen before a single chunk can be built, and the
## queue filled -- but nothing built. The loading screen pumps `flush_pending`
## from there so the window keeps painting; `build` is the same thing in one
## blocking go, for the harnesses.
func prepare() -> void:
	# What the tree has measured is a property of the height field and of
	# nothing else, so it survives between runs. It keeps growing as you fly
	# somewhere the tree has not had to think about before, and whatever it has
	# learned by the end of the session goes back to disk.
	#
	# Error and high point together, sixteen bytes a node. They used to be two
	# tables and only the errors were written: a run off a bake found the error
	# already known, never filled the high point in, and read every node's high
	# ground as zero. Nothing in the world is seabed on that reading, and the
	# eye's height above a mountain is measured from the sea -- so a warm start
	# and a cold one built the country at different levels of detail, which is
	# not a failure anything was looking for.
	var cached: Variant = WorldBake.get_baked("node_stats")
	if cached is PackedByteArray and not (cached as PackedByteArray).is_empty():
		Sim.native.terrain_stats_put(cached)
	_mat = _ground_material()
	recentre(Vector3.ZERO)
	_water()

## How much of the queue is done, 0 to 1.
func build_progress() -> float:
	var left := _pending.size() + _batch.size()
	var done := _live.size()
	return float(done) / maxf(float(done + left), 1.0)

## The depth of the leaf covering a point. Used to ask what the neighbour across
## an edge is drawn at, which is the only thing an edge needs to know.
## Is this point covered by the tree at all? The root is one square and the
## outermost leaves have nothing on the far side of them.
static func in_root(x: float, z: float) -> bool:
	var h := ROOT_SPAN * 0.5
	return absf(x) < h and absf(z) < h

## What depth the tree draws a point at, by descent from the root. Zero when the
## point is outside the root entirely. The harness's second opinion about every
## neighbour lookup the walk makes.
## The ground where it is drawn, at a point, for a viewer at `eye`: the terrain
## mesh's own triangle there, at whatever detail the mesh has there now.
##
## `Sim.height_at` is the ground everything is computed from, and the mesh is
## that ground sampled every so many metres and drawn flat between. Where the
## ground bends between two samples -- the bank of a bridge ramp, a cutting --
## the two part company, and a man stood on the true ground sank into the
## grass he could see, or hung over it. Whoever is seen standing on the
## ground stands on this.
static func drawn_ground(x: float, z: float, eye: Vector3) -> float:
	# a carrier's deck is not terrain: on one, the deck
	#
	# The planet too. It is drawn by the same tree of flat chunks -- the field
	# already carries the curve there, so nothing bends them afterwards -- and
	# left out, a man in a town on the globe stood on the true ground while the
	# fifteen or thirty metre mesh was drawn over it: by the bank of a bridge
	# ramp, a metre or two of grass closed over his boots and he was seen to
	# fall through ground he was walking on.
	if not in_root(x, z) or (not Sim.decks.is_empty() and Sim.deck_height(x, z) > -1e8):
		return Sim.height_at(x, z)
	var depth: int = Sim.native.terrain_depth_at(x, z, eye)
	if depth <= 0:
		return Sim.height_at(x, z)
	var cell: float = ROOT_SPAN / (pow(2.0, float(depth)) * float(CELLS))
	var got: PackedFloat32Array = Sim.native.surfaces_at(PackedVector2Array([Vector2(x, z)]), cell)
	# and in a crater, its bowl, as its patch draws it (`Craters`)
	return got[0] + Craters.dip(x, z) if got.size() > 0 else Sim.height_at(x, z)

## What a foot comes down on at (x, z), for a body whose feet are at `y`: the
## drawn ground, and above it anything solid whose top is within a step of the
## feet -- a crate, a roof, a bridge deck (see `Obstacles.floor_under`). The
## walker stands on this and his legs reach for it, so the two agree.
static func foot_ground(x: float, z: float, y: float, eye: Vector3) -> float:
	return maxf(drawn_ground(x, z, eye), Obstacles.floor_under(x, z, y))

# ------------------------------------------------------------- painted roads
## The roads are painted into the ground's material (`road_paint` in raster.rs)
## in two squares round the eye: a near one at a quarter of a metre a texel
## with the markings, and a far one at a metre with the asphalt and the kerbs.
## Each is painted again, on a worker, once the eye has gone a quarter of the
## way to its edge, and swapped in when it is ready -- the old one stays up
## meanwhile, so falling behind costs sharpness and never a hole. Too high off
## the ground to see one, it is not painted at all.
##
## None of them is switched on or off in a frame. A square fades in when it is
## first painted (or painted somewhere the last one did not reach), and fades
## out over the top of its height band rather than at a line. A third, coarse
## square was added so the streets stay streets out to a few kilometres
## instead of turning into the mask's smear at one.
const ROAD_LEVELS := [
	# texels, half width, markings, how high the eye may be, its uniform prefix
	[2048, 256.0, true, 1400.0, "road_near"],
	[2048, 1024.0, false, 7000.0, "road_mid"],
	[2048, 4096.0, false, 16000.0, "road_far"],
]
## Seconds a freshly painted square takes to fade in.
const ROAD_FADE_IN := 0.7
## The fraction of a level's height limit at which it starts fading out.
const ROAD_FADE_FROM := 0.65
var _road_lv: Array = []
## Painted at least once since the roads were last handed over -- for the
## harness, and to know the near square is worth sampling.
var roads_painted := 0
## The last near square painted, un-mipmapped, for the harness.
var road_near_img: Image = null

func roads_changed() -> void:
	for lv in _road_lv:
		lv["centre"] = Vector2.INF
		# what is up is of roads that are not there now, or numbered in a
		# chart that has moved: out at once, and the repaint fades in
		lv["ramp"] = 0.0
		_set_road_on(lv)

func follow_roads(eye: Vector3) -> void:
	if _mat == null:
		return
	if _road_lv.is_empty():
		for spec in ROAD_LEVELS:
			_road_lv.append({"n": spec[0], "half": spec[1], "lines": spec[2],
				"ceiling": spec[3], "u": spec[4], "centre": Vector2.INF,
				"task": -1, "want": Vector2.INF, "img": null, "tex": null,
				"ramp": 0.0, "on": -1.0, "agl_w": 1.0})
	var agl: float = eye.y - Sim.height_at(eye.x, eye.z)
	var now: int = Time.get_ticks_msec()
	var dt: float = clampf(float(now - _road_ms) * 0.001, 0.0, 0.1) if _road_ms > 0 else 0.0
	_road_ms = now
	for lv in _road_lv:
		_collect_paint(lv)
		# in once painted, and out over the top of its height band
		var ceil_m: float = lv["ceiling"]
		lv["agl_w"] = 1.0 - smoothstep(ceil_m * ROAD_FADE_FROM, ceil_m, agl)
		if lv["tex"] != null and float(lv["ramp"]) < 1.0:
			lv["ramp"] = minf(float(lv["ramp"]) + dt / ROAD_FADE_IN, 1.0)
		_set_road_on(lv)
		if agl > float(lv["ceiling"]) or int(lv["task"]) >= 0:
			continue
		var half: float = lv["half"]
		# snapped to whole texels' worth of ground, so a repaint draws the
		# same road in the same texels and nothing crawls
		var snap: float = half / 16.0
		var c := Vector2(snappedf(eye.x, snap), snappedf(eye.z, snap))
		var at: Vector2 = lv["centre"]
		if at.x != INF and at.distance_to(c) < half * 0.25:
			continue
		_paint_roads(lv, c)

var _road_ms := 0

## How much of a square the ground takes, handed to the shader when it changes.
func _set_road_on(lv: Dictionary) -> void:
	if _mat == null:
		return
	var r: float = clampf(float(lv.get("ramp", 0.0)), 0.0, 1.0)
	var on: float = r * r * (3.0 - 2.0 * r) * float(lv.get("agl_w", 1.0))
	if lv["tex"] == null:
		on = 0.0
	if absf(on - float(lv.get("on", -1.0))) < 0.002:
		return
	lv["on"] = on
	_mat.set_shader_parameter(String(lv["u"]) + "_on", on)

## Paint one square on a worker.
func _paint_roads(lv: Dictionary, c: Vector2) -> void:
	var nat = Sim.native
	var n: int = lv["n"]
	var half: float = lv["half"]
	var lines: bool = lv["lines"]
	lv["want"] = c
	lv["task"] = WorkerThreadPool.add_task(func() -> void:
		var buf: PackedByteArray = nat.road_paint(n, half, c, lines)
		var img := Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, buf)
		var raw: Image = img.duplicate() if lines else null
		img.generate_mipmaps()
		lv["img"] = img
		lv["raw"] = raw, true, "road paint")

## Swap a finished square in.
func _collect_paint(lv: Dictionary) -> void:
	var task: int = lv["task"]
	if task < 0 or not WorkerThreadPool.is_task_completed(task):
		return
	WorkerThreadPool.wait_for_task_completion(task)
	lv["task"] = -1
	_finish_paint(lv)

func _finish_paint(lv: Dictionary) -> void:
	var img: Image = lv["img"]
	if img == null:
		return
	var _pp := Sim.prof_at()
	lv["img"] = null
	if lv["tex"] == null:
		lv["tex"] = ImageTexture.create_from_image(img)
	else:
		(lv["tex"] as ImageTexture).update(img)
	# Somewhere the last square did not reach (or the first one): it fades in.
	# Following the eye, the new square paints the same roads over what the
	# old one had, so it simply replaces it.
	var was: Vector2 = lv["centre"]
	if was.x == INF or was.distance_to(lv["want"]) > float(lv["half"]):
		lv["ramp"] = 0.0
	lv["centre"] = lv["want"]
	var u: String = lv["u"]
	_mat.set_shader_parameter(u, lv["tex"])
	_mat.set_shader_parameter(u + "_centre", lv["centre"])
	_mat.set_shader_parameter(u + "_half", lv["half"])
	_set_road_on(lv)
	if lv["lines"]:
		road_near_img = lv.get("raw")
		roads_painted += 1
	Sim.prof_end(&"roads.upload", _pp)

## Paint every square now, for `eye`, and wait for it: for the harness.
func paint_roads_now(eye: Vector3) -> void:
	follow_roads(eye)
	for lv in _road_lv:
		if int(lv["task"]) >= 0:
			WorkerThreadPool.wait_for_task_completion(int(lv["task"]))
			lv["task"] = -1
		var snap: float = float(lv["half"]) / 16.0
		_paint_roads(lv, Vector2(snappedf(eye.x, snap), snappedf(eye.z, snap)))
		WorkerThreadPool.wait_for_task_completion(int(lv["task"]))
		lv["task"] = -1
		_finish_paint(lv)

func depth_at(x: float, z: float, eye: Vector3) -> int:
	return Sim.native.terrain_depth_at(x, z, eye)

## The leaves that should exist for this eye position.
##
## The descent, the error measure and the neighbour lookups are all in the
## extension. It walks about ninety thousand nodes and every leaf then probes
## its four neighbours, and in script that was 4.1 ms every time the eye moved
## 120 m -- a dropped frame twice a second at cruise, which is the kind of
## stutter no frame-rate average shows. Worse, a node the tree had not seen
## before paid 353 height samples for its error one node at a time, on the
## thread walking the tree, so flying into new country cost more than flying
## over old. Over there a whole level of new nodes is measured in one pass
## across every core.
##
## What comes back is twelve numbers a leaf: depth, the two grid indices, what
## each of the four edges meets, which edges face a finer neighbour, and the
## four unclamped lookups the harness checks. Turning them into keys is all
## that is left here, and there are only a few hundred.
func _wanted(eye: Vector3) -> Dictionary:
	var flat: PackedInt32Array = Sim.native.terrain_tree(eye)
	var out: Dictionary = {}
	var leaves: Dictionary = {}
	if debug_count:
		for i in range(0, flat.size(), 12):
			leaves[_node_key(flat[i], flat[i + 1], flat[i + 2])] = flat[i]
	for i in range(0, flat.size(), 12):
		var d2: int = flat[i]
		var ix2: int = flat[i + 1]
		var iz2: int = flat[i + 2]
		var nb: Array = [flat[i + 3], flat[i + 4], flat[i + 5], flat[i + 6]]
		var fine: int = flat[i + 7]
		if debug_count:
			_check_leaf(d2, ix2, iz2, flat, i, leaves, eye)
		out["%d:%d:%d:%d,%d,%d,%d:%d" % [d2, ix2, iz2, nb[0], nb[1], nb[2],
			nb[3], fine]] = [d2, ix2, iz2, nb, fine]
	return out

## Both halves of what `--lodtest` gates on, for one leaf.
##
## A leaf may not contain another leaf: if one does, the descent has both split
## a node and kept it, and everything downstream of that -- seams, conforming,
## the lot -- is measuring a shape that cannot exist. And every neighbour lookup
## has to agree with a full descent from the root, which is the slow answer to
## the same question.
func _check_leaf(cd: int, cx: int, cz: int, flat: PackedInt32Array, at: int,
		leaves: Dictionary, eye: Vector3) -> void:
	var ax := cx
	var az := cz
	for up in range(cd - 1, 0, -1):
		ax = ax >> 1 if ax >= 0 else -((-ax + 1) >> 1)
		az = az >> 1 if az >= 0 else -((-az + 1) >> 1)
		if leaves.has(_node_key(up, ax, az)):
			debug_nb_bad += 1
			if debug_nb_bad <= 3:
				print("[nb] leaf d%d %d,%d sits inside leaf d%d %d,%d" % [
					cd, cx, cz, up, ax, az])
			break
	var span := span_at(cd)
	var x0 := float(cx) * span
	var z0 := float(cz) * span
	var half := span * 0.5
	var step := span / float(CELLS) * 0.5
	var probes := [
		Vector2(x0 - step, z0 + half),
		Vector2(x0 + span + step, z0 + half),
		Vector2(x0 + half, z0 - step),
		Vector2(x0 + half, z0 + span + step),
	]
	for ci in 4:
		var pv: Vector2 = probes[ci]
		# A probe off the edge of the world has no neighbour to disagree about,
		# and both sides say so in their own way.
		if not in_root(pv.x, pv.y):
			continue
		var descent := depth_at(pv.x, pv.y, eye)
		if descent != flat[at + 8 + ci]:
			debug_nb_bad += 1
			if debug_nb_bad <= 4:
				print("[nb] leaf d%d at %d,%d side %d: lookup says %d, descent says %d" % [
					cd, cx, cz, ci, flat[at + 8 + ci], descent])

## Throw away every chunk there is: live, standing in for a replacement, on
## the shelf, queued or out with the pool. For when the chart has moved.
##
## A chunk is keyed by where it is on the chart, and its heights are those of
## whatever ground was under that spot when it was built. Move the chart and
## the same key is somewhere else on the planet -- but nothing said so, and a
## chart move only rebuilt the keys it no longer wanted. Moving the chart from
## the field to a ship two hundred kilometres out put her at the middle of the
## chart, where the field had been, so the same keys were wanted and the
## field's snowfields and hills were left standing over her sea with the hull
## under them. Anything taken back off the shelf after a move was the same.
func forget() -> void:
	if _batch_id != -1:
		if not _batch_done:
			WorkerThreadPool.wait_for_group_task_completion(_batch_id)
		_batch_id = -1
		_batch_done = false
	_batch = []
	_batch_out = []
	for d in [_live, _retire, _cache]:
		for n in (d as Dictionary).values():
			if is_instance_valid(n):
				(n as MeshInstance3D).visible = false
				(n as Node).queue_free()
		(d as Dictionary).clear()
	_retire_key.clear()
	_cache_age.clear()
	_pending.clear()
	_want_keys = {}
	_centre = Vector3(1e12, 0.0, 1e12)

## Move the viewer. Cheap when nothing has changed: the wanted set is compared
## against what is live and only the difference is touched. Because the tree is
## anchored to the world and not to the eye, "nothing has changed" is the
## overwhelmingly common case -- flying a straight line across open sea rebuilds
## nothing at all.
func recentre(eye: Vector3, immediate := false) -> void:
	# Thirty metres, not three hundred.
	#
	# The blend a chunk arrives with is set by how far away it is when it is
	# built, and the finest level's whole blend runs from 480 m to 960 m. Only
	# reconsidering the tree every 300 m meant a hand-over could be spotted 300 m
	# late, and the chunk then appeared a third of the way through its blend
	# instead of at the start of it: measured over a 22 km run, the mean blend at
	# appearance was 0.73 and half of every chunk built arrived under 0.9. That
	# is the ground visibly changing shape in front of you, and it is the thing
	# no seam or churn test was looking at.
	# A hundred and twenty metres. Thirty was chosen to make hand-overs prompt,
	# and measurement said prompt hardly mattered -- the blend at appearance
	# barely moved between 300 m and 30 m. What thirty did cost was a full look
	# at the tree eight times a second, nine milliseconds each, which is a
	# stutter every eighth of a second while you fly. The lead the world adds
	# along the flight path is what actually gets chunks built early.
	if not immediate and _centre.distance_squared_to(eye) < 14400.0:
		return
	# A jump is not a hand-over. `immediate` is how the world is told the eye
	# has been put somewhere rather than flown there -- a teleport, a respawn, a
	# harness setting up -- and everything that arrives afterwards is the world
	# being built at the new place, from nothing, with nothing to pop from. Left
	# counted, a single teleport contributed 87 "pops" to a 22 km run that had
	# not started yet.
	if immediate:
		_settled = false
	var _pw := Sim.prof_at()
	var want := _wanted(eye)
	Sim.prof_end(&"terrain.tree", _pw)
	# Retired, not freed. Rebuilds are metered at a few a frame, so dropping a
	# chunk the instant it falls out of the wanted set left a hole in the ground
	# for however many frames it took to get to its replacement -- terrain
	# visibly reloading in front of you. The old one stays up until the new one
	# is standing.
	var drop: Array = []
	for k in _live:
		if not want.has(k):
			drop.append(k)
	for k in drop:
		var n: Node = _live[k]
		if is_instance_valid(n):
			# Hand the name back before the replacement asks for it. Godot does
			# not uniquify a colliding child name -- it throws the requested one
			# away and assigns `@MeshInstance3D@507` instead -- so a chunk
			# rebuilt while its predecessor was still standing lost its identity
			# entirely, and every harness that finds leaves by name went blind
			# to it.
			n.name = "X%d" % n.get_instance_id()
			_retire[_base_key(k)] = n
			_retire_key[_base_key(k)] = k
		_live.erase(k)
	# keep anything already queued that is still wanted
	var keep: Array = []
	for job in _pending:
		if want.has(job[0]) and not _live.has(job[0]):
			keep.append(job)
	_pending = keep
	var queued: Dictionary = {}
	for job2 in _pending:
		queued[job2[0]] = true
	# and whatever is out with the pool right now, or it gets queued a second
	# time and the second commit orphans the first chunk in the tree
	for job3 in _batch:
		queued[job3[0]] = true
	for k2 in want:
		if queued.has(k2) or _live.has(k2):
			continue
		# Built once already and only hidden: take it straight back.
		var kept := _revive(k2)
		if kept != null:
			_live[k2] = kept
			# The one it supersedes steps down *now*. Coming off the shelf is
			# not a build, so nothing was ever queued for this key and
			# `_collect` -- which is where a replaced chunk was being hidden --
			# never ran. The predecessor stayed up, visible, drawing the same
			# ground at a different detail: two surfaces fighting for the same
			# pixels, which is exactly what the flickering was.
			var b3 := _base_key(k2)
			if _retire.has(b3):
				_stash(b3)
			continue
		_pending.append([k2, want[k2]])
	# nearest first: the ground you are about to fly over matters more than the
	# ground on the horizon, and a metered queue makes the order visible
	_want_keys = want
	_pending.sort_custom(func(p: Array, q: Array) -> bool:
		return _job_dist(p[1], eye) < _job_dist(q[1], eye))
	_centre = eye
	if immediate:
		flush_pending()

## Nothing may outlive the node the workers are calling back into. Godot frees
## the tree while a batch is still in the pool otherwise, and the tasks land on
## a freed object -- "Nonexistent function '_tint' in base 'previously freed'".
func _exit_tree() -> void:
	if _batch_id != -1:
		WorkerThreadPool.wait_for_group_task_completion(_batch_id)
		_batch_id = -1
		_batch = []
		_batch_out = []

func _job_dist(a: Array, eye: Vector3) -> float:
	var span := span_at(int(a[0]))
	var cx := (float(int(a[1])) + 0.5) * span
	var cz := (float(int(a[2])) + 0.5) * span
	return Vector2(cx - eye.x, cz - eye.z).length_squared()

## Build queued chunks.
##
## The work of a chunk is 289 height samples and the vertex assembly -- the
## three thousand biome colours it used to bake per chunk went with the vertex
## colours, now that the ground shader works its colour out per fragment -- and
## none of it touches the scene tree -- so it goes to the worker
## pool a batch at a time and comes back as plain arrays. Only turning those
## arrays into a mesh and hanging it in the tree happens here. At load that is
## the difference between a three second freeze and a progress bar that moves;
## in flight it is why crossing a detail boundary at five hundred knots does not
## drop a frame.
##
## With a budget, the batch is dispatched and collected across frames and this
## never blocks. Without one -- at load, and in the harnesses -- it runs the
## queue to the end before returning, still on the pool.
func flush_pending(budget := -1) -> int:
	var _pf := Sim.prof_at()
	var made := _flush_inner(budget)
	Sim.prof_end(&"terrain.build", _pf)
	return made

func _flush_inner(budget: int) -> int:
	var made := _collect()
	if budget < 0:
		# Everything, now, in one call -- see `build_queued`. Anything already
		# out with the pool is taken back first, or it would land on top of what
		# this builds.
		if _batch_id != -1:
			WorkerThreadPool.wait_for_group_task_completion(_batch_id)
			_batch_done = true
			made += _collect()
		made += build_queued(_pending.size())
		stats["chunks"] = _live.size()
		# The world is now standing: everything wanted is up. Anything that
		# arrives after this is replacing something, which is the only kind of
		# arrival that can be seen to happen.
		_settled = true
		return made
	if _batch_id == -1:
		_dispatch(budget)
	stats["chunks"] = _live.size()
	return made

## Build everything queued, here and now, in one call.
##
## The engine's worker pool gave nothing on this. Measured, three hundred and
## forty chunks cost 95 ms built one after another on a single thread and about
## 120 ms of wall clock spread over eight of the pool's -- no parallelism at all,
## plus a four frame round trip a batch to dispatch and collect. The work is
## pure arithmetic in the extension, where the cores are already used; what has
## to happen on this thread is turning the arrays into meshes, and that is the
## same however the arrays arrived.
##
## Used where blocking is the right answer: the loading screen, and a harness.
## In flight the queue is still metered a few chunks at a time.
func build_queued(n: int) -> int:
	if _pending.is_empty() or n <= 0:
		return 0
	Sim.push_decks()
	var take := mini(n, _pending.size())
	var jobs := PackedInt32Array()
	jobs.resize(take * 8)
	var batch: Array = []
	var w := 0
	for i in take:
		var job: Array = _pending.pop_front()
		batch.append(job)
		var a: Array = job[1]
		var nb: Array = a[3]
		jobs[w] = int(a[0])
		jobs[w + 1] = int(a[1])
		jobs[w + 2] = int(a[2])
		jobs[w + 3] = int(nb[0])
		jobs[w + 4] = int(nb[1])
		jobs[w + 5] = int(nb[2])
		jobs[w + 6] = int(nb[3])
		jobs[w + 7] = int(a[4])
		w += 8
	var out: Array = Sim.native.chunk_build_many(jobs)
	var made := 0
	for i in batch.size():
		var key: String = (batch[i] as Array)[0]
		made += 1
		if not _want_keys.has(key):
			continue
		var mi := _commit(batch[i], [out[i * 5], out[i * 5 + 1],
			out[i * 5 + 2], out[i * 5 + 3], out[i * 5 + 4]])
		if mi != null:
			_live[key] = mi
			var b := _base_key(key)
			if _retire.has(b):
				_stash(b)
	stats["chunks"] = _live.size()
	return made

## Hand the next few jobs to the pool. One task per chunk, each writing only its
## own slot of a pre-sized array.
func _dispatch(n: int) -> void:
	if _pending.is_empty() or n <= 0:
		return
	_batch = []
	for i in mini(n, _pending.size()):
		_batch.append(_pending.pop_front())
	_batch_out = []
	_batch_out.resize(_batch.size())
	_batch_done = false
	# The decks, as they are right now. A carrier under way carries her deck
	# with her, so this is the one part of the world the extension cannot hold
	# once and forget; it is handed over here, on the main thread, before the
	# batch that will read it goes out.
	Sim.push_decks()
	_batch_id = WorkerThreadPool.add_group_task(_build_one, _batch.size(), -1,
		false, "terrain chunks")

## Runs on a worker. Pure computation against the height and biome fields.
func _build_one(i: int) -> void:
	var a: Array = (_batch[i] as Array)[1]
	_batch_out[i] = _chunk_arrays(int(a[0]), int(a[1]), int(a[2]), a[3], int(a[4]))

## Take whatever the pool has finished and hang it in the tree.
func _collect() -> int:
	var made := 0
	if _batch_id != -1 and (_batch_done
			or WorkerThreadPool.is_group_task_completed(_batch_id)):
		made = _take_batch()
	# Anything still standing in for a chunk that is never coming -- the queue
	# is empty and nothing is out with the pool -- has gone out of view rather
	# than been replaced, so it can step down. This used to sit behind the early
	# return above and only ran on a frame that happened to finish a batch.
	if _pending.is_empty() and _batch_id == -1 and not _retire.is_empty():
		for b2 in _retire.keys():
			_stash(b2)
	return made

func _take_batch() -> int:
	# Waited on exactly once.
	#
	# A group task may be waited on once and once only -- the wait is what frees
	# it -- and `_flush_inner` waits itself when it runs the queue to the end.
	# Waiting again here is the "Invalid Group ID" the console has printed on
	# every launch: harmless, and exactly the kind of noise that hides a real
	# error the next time one turns up.
	if not _batch_done:
		WorkerThreadPool.wait_for_group_task_completion(_batch_id)
	_batch_id = -1
	_batch_done = false
	var made := 0
	for i in _batch.size():
		var key: String = (_batch[i] as Array)[0]
		# Still wanted?
		#
		# `recentre` filters the queue, but a batch already out with the worker
		# pool cannot be recalled -- and its chunks were committed into the live
		# set regardless of whether the viewer had moved on. That put leaves
		# from an old viewpoint back on top of the current ones: measured, 24
		# pairs of overlapping leaves, a depth 12 chunk sitting inside a depth 7
		# one, both drawing the same ground at different detail. It is the
		# partition breaking, and every seam and blend number downstream of it
		# was measuring a shape that cannot exist.
		if not _want_keys.has(key):
			made += 1
			continue
		var mi := _commit(_batch[i], _batch_out[i])
		if mi != null:
			_live[key] = mi
			# the one it replaces steps down now, and not before
			var b := _base_key(key)
			if _retire.has(b):
				_stash(b)
		made += 1
	_batch = []
	_batch_out = []
	return made

## Put a retired chunk away hidden, and throw out the oldest if the shelf is
## full. Freeing is the last resort, not the first.
func _stash(base: String) -> void:
	var n: Node = _retire.get(base)
	var k: String = String(_retire_key.get(base, ""))
	_retire.erase(base)
	_retire_key.erase(base)
	if not is_instance_valid(n):
		return
	# Hidden before it is freed, always. `queue_free` does not take effect until
	# the end of the frame, so a chunk freed while its replacement was already
	# up drew the same ground twice for that frame -- one frame of two surfaces
	# fighting for the same pixels, every time a chunk went away.
	(n as MeshInstance3D).visible = false
	if k == "" or _cache.has(k):
		n.queue_free()
		return
	_cache[k] = n
	_cache_age.append(k)
	while _cache_age.size() > CACHE_MAX:
		var old_k: String = _cache_age.pop_front()
		var old_n: Node = _cache.get(old_k)
		_cache.erase(old_k)
		if is_instance_valid(old_n):
			(old_n as MeshInstance3D).visible = false
			old_n.queue_free()

## Take a chunk back off the shelf, named and visible again, or null.
func _revive(k: String) -> MeshInstance3D:
	if not _cache.has(k):
		return null
	var mi: Node = _cache[k]
	_cache.erase(k)
	_cache_age.erase(k)
	if not is_instance_valid(mi):
		return null
	var bits := k.split(":")
	(mi as MeshInstance3D).name = "C%s_%s_%s" % [bits[0], bits[1], bits[2]]
	(mi as MeshInstance3D).visible = true
	return mi as MeshInstance3D

func _commit(job: Array, built: Variant) -> MeshInstance3D:
	if built == null:
		return null
	var out: Array = built
	var a: Array = job[1]
	var depth: int = int(a[0])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = out[0]
	arr[Mesh.ARRAY_NORMAL] = out[1]
	arr[Mesh.ARRAY_TEX_UV2] = out[3]
	arr[Mesh.ARRAY_TANGENT] = out[4]
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, _mat)
	# Depth and index, which are the node's real name and unique by
	# construction. The rings used to name chunks by their metre coordinates,
	# and once two of them could want the same corner Godot quietly renamed the
	# second one out from under the harness that was counting them.
	var mi := MeshKit.mi(am, "C%d_%d_%d" % [depth, int(a[1]), int(a[2])])
	if debug_count:
		var bk := "%d:%d:%d" % [depth, int(a[1]), int(a[2])]
		var times: int = int(debug_builds.get(bk, 0)) + 1
		debug_builds[bk] = times
		# Ever, not since the counter was last reset. `debug_builds` gets
		# cleared between phases of a test, and clearing it made every chunk
		# built before look brand new the next time a neighbour changed level --
		# so ordinary variant rebuilds, at whatever distance they happened, were
		# counted as hand-overs.
		var first_ever: bool = not debug_seen.has(bk)
		debug_seen[bk] = true
		# And how far through its blend this chunk is at the instant it appears.
		# One means it arrives shaped exactly like the level above and the
		# hand-over cannot be seen; anything less is a step, and it is measured
		# at the corner nearest the eye because that is where it shows.
		var sp := span_at(depth)
		var bx := float(int(a[1])) * sp
		var bz := float(int(a[2])) * sp
		var ddx: float = maxf(maxf(bx - _centre.x, _centre.x - (bx + sp)), 0.0)
		var ddz: float = maxf(maxf(bz - _centre.z, _centre.z - (bz + sp)), 0.0)
		var lo := SPLIT_K * sp
		# Only the first time this piece of ground appears at this detail. A
		# chunk is also rebuilt when a neighbour changes level, and that comes
		# back as the same surface with a differently conformed edge -- nothing
		# moves, nothing pops, and counting those as appearances buried the real
		# number under twice as many non-events.
		# ...and only once the world is standing.
		#
		# A pop is a *visible change*, and that needs a before as well as an
		# after. At load the whole world is built at once from nothing with the
		# eye standing still: hundreds of chunks arrive at whatever blend their
		# distance happens to imply, about a half on average, and not one of
		# them pops, because there was nothing there to pop from. Counted as
		# appearances they were most of the failure and they hid whatever the
		# real number was.
		if first_ever and _settled:
			var ddy: float = maxf(_centre.y - node_top(depth, int(a[1]),
				int(a[2])), 0.0)
			var dd := sqrt(ddx * ddx + ddz * ddz + ddy * ddy)
			debug_pop.append([clampf((dd - lo) / maxf(lo, 1.0), 0.0, 1.0),
				depth, dd, lo, bx, bz])
	# Only the two finest levels -- a 960 m leaf and smaller. A shadow map
	# spends its resolution on whatever is in it, and a node the size of a
	# county in there costs every close shadow its definition.
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON \
		if depth >= MAX_DEPTH - 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	stats["seam"] = maxf(float(stats.get("seam", 0.0)), float(out[2]))
	stats["tris"] += CELLS * CELLS * 2
	return mi

func pending_count() -> int:
	return _pending.size() + _batch.size()

## Everything a chunk is, as plain arrays: vertices, normals, the seam the
## stitching left, the morph and the coarse normal.
##
## The whole of it is in the extension. It was four hundred lines here -- the
## grid, the conformed edges, the parent surface, two sets of vertex normals,
## the faces and the skirt -- walking packed arrays a Vector3 at a time on a
## worker thread, and it was the largest single item in world generation. What
## is left on this side is turning the arrays into a mesh, which is the part
## that has to happen on the main thread anyway.
##
## Called on a worker, so it may read the height field and nothing else.
func _chunk_arrays(depth: int, ix: int, iz: int, nb: Array, fine: int) -> Array:
	return Sim.native.chunk_build(depth, ix, iz,
		PackedInt32Array([int(nb[0]), int(nb[1]), int(nb[2]), int(nb[3])]), fine)

## A leaf's identity without its neighbour state, so a rebuild triggered only by
## a change next door can be matched to the chunk it supersedes.
func _base_key(k: String) -> String:
	var bits := k.split(":")
	return "%s:%s:%s" % [bits[0], bits[1], bits[2]] if bits.size() >= 4 else k

## Where a conformed edge vertex sits, and which of the chunk's grid points it
## is. Written once and read by the probe, the stitching and the residual, so
## the three cannot walk the border in different orders.
## The sea.
##
## Drawn on a disc that rides under whichever camera is looking at it, built
## fine in the middle and coarse at the rim, and laid onto the planet in the
## vertex shader. Every vertex is placed exactly at sea level -- the same
## `Sim.sea_at` the hulls float on -- so the only error anywhere is the sag of
## a chord between two neighbours, and the neighbours are close together
## wherever anyone could see the difference.
##
## It used to be one sphere, 120 segments round, which is three degrees -- 333
## km -- to a facet. A flat facet that size sags 2.2 km under the curve it is
## standing in for: half a kilometre under the carrier, which is to say under
## the seabed, so from above there was no sea at all and the ships floated on
## nothing.
const SEA_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, specular_schlick_ggx;

uniform float swell_a = 1.25;
uniform float swell_b = 0.75;
uniform float swell_c = 0.42;
uniform vec2 ka = vec2(0.0121, 0.0067);
uniform vec2 kb = vec2(-0.0074, 0.0138);
uniform vec2 kc = vec2(0.062, 0.065);
uniform float wa = 0.368;
uniform float wb = 0.392;
uniform float wc = 0.939;
// Handed in rather than taken from TIME: the hulls advance their own clock and
// the two must not drift.
uniform float sea_time = 0.0;
// Fades with the ground it belongs to; already transparent, so no dither.
uniform float ground_fade = 1.0;
// Which drop the ground uses: the exact one on the planet, the parabola on the
// flat world. Both are `Sim.planet_drop`.
uniform float round_world = 0.0;
uniform float planet_r = 6371000.0;
uniform float sea_level = -35.0;
// Half the side of the square the ground is drawn over. There is no land drawn
// past it, so there is no coast to stop at and no sea either.
uniform float root_half = 1.0e9;
// The disc's spoke angle and innermost ring spacing, which between them say how
// far apart its vertices are at any distance from the middle.
uniform float spoke_ang = 0.0327;
uniform float inner_step = 3.0;

varying vec3 wpos;

// How far the surface has fallen below the tangent plane, written so a float
// keeps it: 1 - cos of a small angle throws every digit away, 2 sin^2 of half
// of it keeps them all.
float drop(vec2 p) {
	float s = length(p);
	if (round_world > 0.5) {
		float h = sin(s / (2.0 * planet_r));
		return 2.0 * planet_r * h * h;
	}
	return s * s / (2.0 * planet_r);
}

// What each component is worth where the sampling is `sp` apart: whole while
// it is drawn with eight points a wave or better, gone by four. A swell drawn
// with fewer points than that swims as the disc moves with the eye.
vec3 keep(float sp, float lo, float hi) {
	return vec3(
		1.0 - smoothstep(lo * 6.28318 / length(ka), hi * 6.28318 / length(ka), sp),
		1.0 - smoothstep(lo * 6.28318 / length(kb), hi * 6.28318 / length(kb), sp),
		1.0 - smoothstep(lo * 6.28318 / length(kc), hi * 6.28318 / length(kc), sp));
}

void vertex() {
	// The mesh is built about its own middle and the instance never moves, so
	// VERTEX is an offset from the eye and the eye is where it goes. Each view
	// -- the cockpit, a sensor head, the weapon camera -- gets its own disc.
	vec2 off = VERTEX.xz;
	vec2 p = CAMERA_POSITION_WORLD.xz + off;
	vec3 f = keep(max(inner_step, length(off) * spoke_ang), 0.125, 0.25);
	// The identical expression Sim.wave_at uses, wherever the mesh can carry
	// it. If the two ever disagree near a hull, ships float above or sink into
	// a sea that looks nothing like what they are on.
	float lift = f.x * swell_a * sin(dot(ka, p) + sea_time * wa)
		+ f.y * swell_b * sin(dot(kb, p) + sea_time * wb)
		+ f.z * swell_c * sin(dot(kc, p) + sea_time * wc);
	VERTEX = vec3(p.x, sea_level - drop(p) + lift, p.y);
	wpos = VERTEX;
}

void fragment() {
	// Dithered out with the ground it lies over, the same pixels on the same
	// pattern, not faded. Faded, it went thin over the seabed through the whole
	// hand-over to the planet body and the sand showed through it -- pale tiles
	// with straight edges wherever the ground under the sea had been built, and
	// the body's dark ocean wherever it had not.
	if (ground_fade < 0.999) {
		float ign = fract(52.9829189 * fract(dot(FRAGCOORD.xy,
			vec2(0.06711056, 0.00583715))));
		if (ground_fade <= ign) {
			discard;
		}
	}
	if (abs(wpos.x) > root_half || abs(wpos.z) > root_half) {
		discard;
	}
	vec2 p = wpos.xz;
	// The slope of the swell, per pixel rather than per vertex, so the light
	// runs along the crests however coarse the mesh is out there -- and each
	// wave let go once a pixel covers too much of it to show anything but
	// sparkle.
	float fp = max(length(dFdx(p)), length(dFdy(p)));
	vec3 f = keep(fp, 0.25, 0.5);
	vec2 grad = f.x * swell_a * cos(dot(ka, p) + sea_time * wa) * ka
		+ f.y * swell_b * cos(dot(kb, p) + sea_time * wb) * kb
		+ f.z * swell_c * cos(dot(kc, p) + sea_time * wc) * kc;
	// small chop on top of the swell, in the normal only
	vec2 rip = vec2(
		sin(p.x * 0.42 + sea_time * 1.9) + sin(p.y * 0.61 + sea_time * 1.1),
		sin(p.y * 0.37 + sea_time * 2.1) + sin(p.x * 0.55 + sea_time * 0.9))
		* 0.05 * (1.0 - smoothstep(2.0, 6.0, fp));
	vec3 n = normalize(vec3(rip.x - grad.x, 1.0, rip.y - grad.y));
	// Worked out about a flat up and carried onto the surface's own, which
	// leans away from the world's by the angle subtended at the centre.
	float s = length(p);
	vec2 dir = s > 1.0e-3 ? p / s : vec2(0.0);
	float tilt = s / planet_r;
	vec3 up = vec3(dir.x * sin(tilt), cos(tilt), dir.y * sin(tilt));
	vec3 nw = normalize(up * n.y + vec3(n.x, 0.0, n.z));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ALBEDO = vec3(0.07, 0.19, 0.28);
	ROUGHNESS = 0.06;
	METALLIC = 0.45;
	RIM = 0.7;
	// clearer looking down into it, a mirror at a glance
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	ALPHA = mix(0.84, 0.98, fres);
}
"""

var _sea_mat: ShaderMaterial = null
var _sea_mi: MeshInstance3D = null

## The sea has its own clock, advanced by Sim, and the shader is handed it every
## frame so the drawn swell and the swell the hulls ride stay in step.
func _process(_dt: float) -> void:
	if _sea_mat != null:
		_sea_mat.set_shader_parameter("sea_time", Sim.sea_time)

## The disc: this many spokes, rings this far apart out to `SEA_INNER_R`, then
## rings spaced as far apart as the spokes are, out to `SEA_REACH`. So a cell is
## about square everywhere, three metres across under the eye and growing in
## proportion to the distance -- which is how far apart the vertices can be
## before anyone looking from the middle could tell.
const SEA_SPOKES := 192
const SEA_INNER := 3.0
const SEA_INNER_R := 90.0
## Further than the ground is ever drawn from anywhere on it: past this the
## planet body has the view.
const SEA_REACH := 1_500_000.0

func _water() -> void:
	var sh := Shader.new()
	sh.code = SEA_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	_sea_mat = m
	# The sea sorts before every other transparent thing. It is a single mesh
	# the width of the world, so its sort origin is nowhere near the piece of
	# water you are actually looking at, and without this it happily draws over
	# splashes, explosions and anything else at the surface.
	m.render_priority = -8
	# The constants and the clock come from Sim, which is the same pair the
	# ships read -- a sea drawn by one formula and floated on by another is
	# worse than a flat one.
	m.set_shader_parameter("swell_a", Sim.SWELL_A)
	m.set_shader_parameter("swell_b", Sim.SWELL_B)
	m.set_shader_parameter("swell_c", Sim.SWELL_C)
	m.set_shader_parameter("ka", Sim.SWELL_KA)
	m.set_shader_parameter("kb", Sim.SWELL_KB)
	m.set_shader_parameter("kc", Sim.SWELL_KC)
	m.set_shader_parameter("wa", Sim.SWELL_WA)
	m.set_shader_parameter("wb", Sim.SWELL_WB)
	m.set_shader_parameter("wc", Sim.SWELL_WC)
	m.set_shader_parameter("round_world", 1.0 if Sim.globe else 0.0)
	m.set_shader_parameter("planet_r", Sim.PLANET_R)
	m.set_shader_parameter("sea_level", Sim.WATER_LEVEL)
	m.set_shader_parameter("root_half", ROOT_SPAN * 0.5)
	m.set_shader_parameter("spoke_ang", TAU / float(SEA_SPOKES))
	m.set_shader_parameter("inner_step", SEA_INNER)
	var mi := MeshKit.mi(_sea_disc(), "Water")
	_sea_mi = mi
	mi.material_override = m
	# At the origin and left there: the shader reads VERTEX as an offset from
	# the eye, which only holds while the instance has no transform of its own.
	mi.transform = Transform3D.IDENTITY
	# Wherever the eye is, the disc is under it, so the box it could be in is
	# the whole theatre and everything the drop takes it down to.
	mi.custom_aabb = AABB(Vector3(-3.0e6, -3.0e5, -3.0e6), Vector3(6.0e6, 3.1e5, 6.0e6))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _sea_disc() -> ArrayMesh:
	var radii := PackedFloat32Array([0.0])
	var r := SEA_INNER
	while r < SEA_INNER_R:
		radii.append(r)
		r += SEA_INNER
	var q: float = 1.0 + TAU / float(SEA_SPOKES)
	while r < SEA_REACH:
		radii.append(r)
		r *= q
	radii.append(SEA_REACH)
	var segs := SEA_SPOKES
	var cs := PackedFloat32Array()
	var sn := PackedFloat32Array()
	for i in segs + 1:
		var a: float = TAU * float(i) / float(segs)
		cs.append(cos(a))
		sn.append(sin(a))
	var verts := PackedVector3Array()
	verts.resize(radii.size() * (segs + 1))
	var k := 0
	for rr in radii:
		for i in segs + 1:
			verts[k] = Vector3(rr * cs[i], 0.0, rr * sn[i])
			k += 1
	var idx := PackedInt32Array()
	idx.resize((radii.size() - 1) * segs * 6)
	k = 0
	for j in radii.size() - 1:
		for i in segs:
			var a: int = j * (segs + 1) + i
			var b: int = a + 1
			var c: int = a + segs + 1
			var d: int = c + 1
			# clockwise seen from above, which is Godot's front face
			idx[k] = a
			idx[k + 1] = c
			idx[k + 2] = b
			idx[k + 3] = b
			idx[k + 4] = c
			idx[k + 5] = d
			k += 6
	var norms := PackedVector3Array()
	norms.resize(verts.size())
	norms.fill(Vector3.UP)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am

## The height of the ground as it is actually *drawn* at a point.
##
## Anything standing on the ground has to be placed on this rather than on the
## raw field, or it stands above the drawn surface with daylight under it: from
## above that reads as a slight sink, from below as a wood floating in mid-air.
##
## Read at the finest detail the tree can reach, because that is what the ground
## is drawn at whenever the eye is near enough for the difference to be visible.
## Further out the leaves are coarser and this is an approximation -- but the
## error test that chose those leaves is exactly the measure of how coarse an
## approximation, and it only lets them be coarse where the surface barely moves.
static func surface_height(x: float, z: float) -> float:
	var cell := BASE_CELL
	var x0: float = floor(x / cell) * cell
	var z0: float = floor(z / cell) * cell
	var tx: float = (x - x0) / cell
	var tz: float = (z - z0) / cell
	var h00 := Sim.height_at(x0, z0)
	var h10 := Sim.height_at(x0 + cell, z0)
	var h11 := Sim.height_at(x0 + cell, z0 + cell)
	var h01 := Sim.height_at(x0, z0 + cell)
	# the chunk splits each cell as (a,b,c) then (a,c,d): a=(0,0) b=(1,0)
	# c=(1,1) d=(0,1), so the diagonal runs from (0,0) to (1,1)
	if tz <= tx:
		return h00 + (h10 - h00) * tx + (h11 - h10) * tz
	return h00 + (h11 - h01) * tx + (h01 - h00) * tz

## The cell size the ground can be drawn at here. Anything that needs the mesh
## to be able to *represent* a feature has to know how big a triangle is: a two
## kilometre runway cannot be flattened into a grid whose cells are four
## kilometres across, however carefully the height field is levelled.
##
## One number now, where the rings made it a function of distance from the
## airfield at the world origin. That was never really about the terrain -- it
## was about the rings being nailed there, so a second airfield four hundred
## kilometres away was told its runway had to be four kilometres wide to show up.
## Under the quadtree any point reaches BASE_CELL once you are standing on it,
## so every field is levelled to the same tolerance as the home one. It also
## takes a ring walk out of `Sim.height_at`, which is the hottest call in the
## map bake.
static func cell_at(_x: float, _z: float) -> float:
	return BASE_CELL


## The year has turned: the snow line and the treeline move with it.
func set_season(s: float) -> void:
	for m in _ground_mats:
		if is_instance_valid(m):
			(m as ShaderMaterial).set_shader_parameter("season", s)
