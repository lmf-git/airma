//! What the world has been made to do to the land: the levelled town
//! platforms, the aerodromes, and the made roads.
//!
//! Everything that asks how high the ground is asks here, and it has to answer
//! the same way for the terrain mesh, the landing gear and the road survey --
//! so all three layers live on this side of the boundary rather than being
//! finished off in script afterwards.

use crate::field::{lerp, natural, smoothstep};
use crate::sphere::{self, Chart};
use crate::index::key;
use std::collections::HashMap;
use std::sync::atomic::{AtomicPtr, Ordering};
use rayon::prelude::*;
use std::sync::Mutex;

// ------------------------------------------------------------- what is built

#[derive(Clone, Copy)]
pub struct Pad {
    pub x: f32,
    pub z: f32,
    pub r: f32,
    pub y: f32,
}

/// An aerodrome: where it is, which way the runway points, and the elevation
/// its pavement was laid at.
#[derive(Clone, Copy)]
pub struct Airfield {
    pub x: f32,
    pub z: f32,
    pub yaw: f32,
    pub elev: f32,
}

#[derive(Default)]
pub struct World {
    pub pads: Vec<Pad>,
    pub fields: Vec<Airfield>,
}

/// Set once while the world is built, then read from every thread for the rest
/// of the run. Behind a lock this was two atomic read-modify-writes per height
/// query on one shared cache line, and with eight workers scattering trees that
/// contention cost more than the arithmetic did -- a call that measures at a
/// quarter of a microsecond on its own took seventeen times that in the crowd.
/// The data is leaked deliberately: it lives as long as the process, so a
/// reader only has to load a pointer.
static WORLD_P: AtomicPtr<World> = AtomicPtr::new(std::ptr::null_mut());

pub fn world() -> &'static World {
    static EMPTY: std::sync::OnceLock<World> = std::sync::OnceLock::new();
    let p = WORLD_P.load(Ordering::Acquire);
    if p.is_null() {
        return EMPTY.get_or_init(World::default);
    }
    // Sound: the pointee is leaked at publication and never mutated or freed.
    unsafe { &*p }
}

pub fn publish_world(w: World) {
    WORLD_P.store(Box::into_raw(Box::new(w)), Ordering::Release);
}

// ------------------------------------------------------------- the aerodrome

pub const RUNWAY_LEN: f32 = 3000.0;
pub const RUNWAY_HALF_W: f32 = 23.0;
/// Half the levelled apron, plus the margin the terrain mesh needs to be able
/// to draw it: a strip narrower than a cell is smaller than one triangle and
/// the flattening is invisible. `Terrain.BASE_CELL` is 15 m, and the pad is two
/// and a half cells.
const FIELD_HALF_X: f32 = 950.0 + 37.5;
const FIELD_HALF_Z: f32 = 1950.0 + 37.5;
const FIELD_FADE: f32 = 2600.0;

/// How much of one aerodrome applies at a point: 1 on the apron, easing to 0
/// out in open country.
#[inline]
pub fn field_factor(f: &Airfield, x: f32, z: f32) -> f32 {
    let dx = x - f.x;
    let dz = z - f.z;
    let c = (-f.yaw).cos();
    let s = (-f.yaw).sin();
    let lx = dx * c - dz * s;
    let lz = dx * s + dz * c;
    let ox = (lx.abs() - FIELD_HALF_X).max(0.0);
    let oz = (lz.abs() - FIELD_HALF_Z).max(0.0);
    1.0 - smoothstep(0.0, FIELD_FADE, (ox * ox + oz * oz).sqrt())
}

pub fn on_runway(w: &World, x: f32, z: f32) -> bool {
    for f in &w.fields {
        let dx = x - f.x;
        let dz = z - f.z;
        let c = (-f.yaw).cos();
        let s = (-f.yaw).sin();
        let lx = dx * c - dz * s;
        let ly = dx * s + dz * c;
        if lx.abs() <= RUNWAY_HALF_W && ly.abs() <= RUNWAY_LEN * 0.5 {
            return true;
        }
    }
    false
}

// ------------------------------------------------------------- the corridor
//
// The made road, and the ground it was cut from. Every height query in the
// game asks whether it is on a road, so this has to answer without walking the
// network: the legs are stamped into a coarse grid once and the query looks at
// one cell.

pub const ROAD_HALF: f32 = 7.5;
/// How far either side of a road's or a street's centreline is paved, for a
/// wheel's grip (`Ground::grip`).
pub const PAVED_HALF: f32 = 7.5;
/// The verge past it, over which the grip falls to the field's.
pub const VERGE_W: f32 = 4.0;
pub const FIELD_GRIP: f32 = 0.45;
pub const ROAD_SHOULDER: f32 = 24.0;
pub const ROAD_FILL_MAX: f32 = 22.0;
/// How far an embankment's side is graded out, per metre of fill. A fixed 24 m
/// shoulder put a 22 m bank's side at better than one in one -- and in a town,
/// where the platform switched the grading off altogether, at three in one:
/// a wall along every approach to a bridge, which nothing could drive up and
/// the terrain mesh drew as a jagged ridge. Three to one is a bank you can
/// drive a vehicle up and walk up -- four and a half, because the blend is
/// steepest in the middle of the bank, half again the average.
const FILL_BATTER: f32 = 4.5;
/// The widest shoulder an embankment is graded over.
const SHOULDER_MAX: f32 = 100.0;
/// How far from a leg the corridor index has to reach for that.
const CORR_REACH: f32 = ROAD_HALF + SHOULDER_MAX;
pub const ROAD_CUT_MAX: f32 = 34.0;
const CORR_CELL: f32 = 64.0;
/// How far apart in height two stretches of road may be and still be treated as
/// one carriageway.
const AGREE: f32 = 6.0;

#[derive(Clone, Copy)]
pub struct Leg {
    pub ax: f32,
    pub az: f32,
    pub bx: f32,
    pub bz: f32,
    pub ya: f32,
    pub yb: f32,
    pub na: f32,
    pub nb: f32,
    /// Which ends are an abutment: 1 for `a`, 2 for `b`. Past one of those is
    /// the first span of a bridge, not more road. 4: this is not a road of the
    /// network at all but a street's approach, graded up to meet one where it
    /// crosses it raised (see `street_crossings`).
    pub ends: u8,
    /// Half the carriageway, which is what the bank's top is carried out from.
    pub half: f32,
}

/// `Leg::ends` for a street's approach to a raised road.
pub const LEG_APPROACH: u8 = 4;

#[derive(Default)]
pub struct Corridor {
    pub legs: Vec<Leg>,
    pub grid: HashMap<i64, Vec<u32>>,
    /// Every bridge abutment, for the terrain tree: see `Ground::abutment_in`.
    pub abutments: Vec<(f32, f32)>,
    /// Every deck end: where, which way the deck leaves it, and its height.
    pub abuts: Vec<Abut>,
    /// The deck ends again, by cell, out to `ABUT_REACH`.
    pub abut_grid: HashMap<i64, Vec<u32>>,
}

/// One end of a bridge's deck: the abutment's station, the direction the deck
/// runs from it (unit, in plan), and the design height there. The bank at a
/// bridge end is shaped from this -- the deck's line and the deck's height --
/// not from the leg of road that happens to arrive there, which may come in at
/// an angle or belong to another road altogether.
#[derive(Clone, Copy)]
pub struct Abut {
    pub x: f32,
    pub z: f32,
    pub ux: f32,
    pub uz: f32,
    pub y: f32,
}

/// How far from a deck end its seat, head and spill are worked out: out as far
/// as a broad bank's shoulders reach.
const ABUT_REACH: f32 = CORR_REACH + 4.0;

/// Same reasoning as `WORLD_P`.
static CORR_P: AtomicPtr<Corridor> = AtomicPtr::new(std::ptr::null_mut());

pub fn corridor() -> &'static Corridor {
    static EMPTY: std::sync::OnceLock<Corridor> = std::sync::OnceLock::new();
    let p = CORR_P.load(Ordering::Acquire);
    if p.is_null() {
        return EMPTY.get_or_init(Corridor::default);
    }
    unsafe { &*p }
}

/// Build the lookup grid over a set of legs and the deck ends, and publish
/// them.
pub fn publish_corridor(legs: Vec<Leg>, abuts: Vec<Abut>) {
    let abutments: Vec<(f32, f32)> = abuts.iter().map(|a| (a.x, a.z)).collect();
    let mut abut_grid: HashMap<i64, Vec<u32>> = HashMap::new();
    for (i, a) in abuts.iter().enumerate() {
        let i0 = ((a.x - ABUT_REACH) / CORR_CELL).floor() as i32;
        let i1 = ((a.x + ABUT_REACH) / CORR_CELL).floor() as i32;
        let j0 = ((a.z - ABUT_REACH) / CORR_CELL).floor() as i32;
        let j1 = ((a.z + ABUT_REACH) / CORR_CELL).floor() as i32;
        for ci in i0..=i1 {
            for cj in j0..=j1 {
                abut_grid.entry(key(ci, cj)).or_default().push(i as u32);
            }
        }
    }
    let mut c = Corridor {
        legs,
        grid: HashMap::new(),
        abutments,
        abuts,
        abut_grid,
    };
    let pad = CORR_REACH;
    // cells enough to cover `pad` either side of every point on the leg
    let span = ((2.0 * pad) / CORR_CELL).ceil() as i32 + 1;
    for (idx, l) in c.legs.iter().enumerate() {
        let dx = l.bx - l.ax;
        let dz = l.bz - l.az;
        let len = (dx * dx + dz * dz).sqrt();
        let steps = ((len / (CORR_CELL * 0.5)) as i32).max(1);
        for k in 0..=steps {
            let t = k as f32 / steps as f32;
            let qx = l.ax + dx * t;
            let qz = l.az + dz * t;
            let ci = ((qx - pad) / CORR_CELL).floor() as i32;
            let cj = ((qz - pad) / CORR_CELL).floor() as i32;
            for oi in 0..=span {
                for oj in 0..=span {
                    let e = c.grid.entry(key(ci + oi, cj + oj)).or_default();
                    if e.last() != Some(&(idx as u32)) {
                        e.push(idx as u32);
                    }
                }
            }
        }
    }
    CORR_P.store(Box::into_raw(Box::new(c)), Ordering::Release);
}

/// Where a point falls on a leg: the distance to it and how far along it.
#[inline]
fn foot(l: &Leg, x: f32, z: f32) -> (f32, f32) {
    let (d, t, _) = foot_past(l, x, z);
    (d, t)
}

/// `foot`, and how many metres past an abutment end of the leg the point lies
/// along it -- zero unless it is beyond an end flagged in `Leg::ends`.
#[inline]
fn foot_past(l: &Leg, x: f32, z: f32) -> (f32, f32, f32) {
    let abx = l.bx - l.ax;
    let abz = l.bz - l.az;
    let len2 = (abx * abx + abz * abz).max(0.001);
    let raw = ((x - l.ax) * abx + (z - l.az) * abz) / len2;
    let t = raw.clamp(0.0, 1.0);
    let dx = x - (l.ax + abx * t);
    let dz = z - (l.az + abz * t);
    let past = if raw > 1.0 && l.ends & 2 != 0 {
        (raw - 1.0) * len2.sqrt()
    } else if raw < 0.0 && l.ends & 1 != 0 {
        -raw * len2.sqrt()
    } else {
        0.0
    };
    ((dx * dx + dz * dz).sqrt(), t, past)
}

/// The made surface at a point: its height, how much of it applies here, and
/// the ground it was cut from. Zero weight means the land is left as it was.
pub fn road_surface(c: &Corridor, x: f32, z: f32) -> (f32, f32, f32) {
    road_surface_in(c, x, z, 0.0)
}

/// In a town the bank is graded out more steeply than in the country. Spread
/// over the made ground at four and a half to one, a bridge approach in the
/// middle of a town buried its streets and the buildings beside them under a
/// hundred metres of slope. Two and a half to one is still a bank a man can
/// walk up -- it used to be a retaining wall a metre outside the footway,
/// which drawn as terrain on a fifteen metre mesh looked like a gentle bank
/// and was a cliff he went straight up. (Measured from the natural ground,
/// which a town may have levelled lower, so it gets a few metres whatever the
/// fill says.) `town` is how much town platform applies at the point, 0 to 1.
const TOWN_BATTER: f32 = 2.5;
const TOWN_SHOULDER_MIN: f32 = 4.0;
const TOWN_SHOULDER_MAX: f32 = 8.0;
/// ...and the top is carried flat out past the kerbs before it drops, so the
/// bank starts at the back of the footway rather than at the carriageway edge.
const TOWN_TOP: f32 = 1.6;
// Out to the foot of a ramp's side slope at its widest, from the centreline,
// is ROAD_HALF * TOWN_TOP + TOWN_SHOULDER_MAX = 20 m: `Sim.RAMP_HALF`, which
// keeps streets and props off it.
/// Under the first span the bank does not round off at the level of the road,
/// which buried the deck's girder in it for twenty metres: it falls away from
/// below the girder, as a spill slope.
const DECK_DEPTH: f32 = 2.3;
const SPILL: f32 = 0.6;
/// ...but not until it has carried on under the deck for one mesh cell: the
/// seat the girder rests on. The ground met the deck exactly at the abutment's
/// line, and then fell away at once -- which the terrain mesh, a height every
/// fifteen metres drawn flat between, could not draw. The vertex on the far
/// side of the line was down the spill slope, the triangle between the two cut
/// the corner, and the drawn ramp ended a metre or three under the deck: the
/// road was lifted off it for the last few metres, on skirts, with daylight
/// under it from the side. Held at the deck for as far as one cell reaches
/// along the bridge -- fifteen metres square on, the diagonal of a cell at
/// forty-five degrees -- every triangle that touches the abutment's line has
/// all its corners up at the deck, so the mesh is at the deck there whatever
/// way the bridge lies on the grid. A girder buried in its own bank for the
/// width of one cell is what a bridge seat is; for twenty metres at full
/// width, as it was, it was not.
const SEAT_PAD: f32 = 1.0;
/// How far the seat stands under the deck's running surface, so the two are
/// not drawn in the same plane and fight for the pixels. Eased in from the
/// abutment's line, where the ramp is at the deck.
const SEAT_SINK: f32 = 0.2;
/// The same is true across the deck. The bank's top was carried flat a little
/// past the kerbs and then fell away down its side, and the vertex beside the
/// deck's edge was out on that slope: the drawn ramp sagged under the corners
/// of the deck, a half metre and more, the end panel open over it. So the top
/// of the bank widens over its last cell to the deck's half width and one cell
/// more each side -- the head of the bank, square across under the deck end
/// -- and only falls away beyond that.
///
/// How far across from a bridge's line its head can reach, for finding it.
const HEAD_REACH: f32 = 60.0;
/// Half the deck's width: `Scenery.DECK_HALF`.
const DECK_HALF: f32 = 8.5;
/// Everything the corridor says about a point.
#[derive(Clone, Copy, Default)]
pub struct Made {
    /// The made height.
    pub y: f32,
    /// How much of it applies, 1 on the carriageway falling to 0.
    pub w: f32,
    /// The ground it was cut from.
    pub g: f32,
    /// How much of this is a ramp up to a bridge through a town: raised on
    /// fill over ground the town has levelled. 0 for a road at street level.
    pub walled: f32,
    /// Past an abutment, under the first span: how far the bank there may
    /// only fill and never cut -- 1 under the deck, 0 off to the side of it.
    pub spill: f32,
}

pub fn road_surface_in(c: &Corridor, x: f32, z: f32, town: f32) -> (f32, f32, f32) {
    let m = road_made(c, x, z, town);
    (m.y, m.w, m.g)
}

pub fn road_made(c: &Corridor, x: f32, z: f32, town: f32) -> Made {
    let none = Made::default();
    if c.legs.is_empty() {
        return none;
    }
    let k = key((x / CORR_CELL).floor() as i32, (z / CORR_CELL).floor() as i32);
    let bucket = match c.grid.get(&k) {
        Some(b) => b,
        None => return none,
    };
    // Nearest first, then blend what agrees with it.
    //
    // Blending everything within reach by distance alone is right for two
    // routes running a few metres apart -- without it the carriageway snaps to
    // one of them and leaves a step down the middle of the road. It is wrong
    // for a hairpin, where the two limbs are a few metres apart in plan and
    // tens of metres apart in height: the blend smears the upper limb into the
    // lower one and tips the carriageway sideways. Measured, an 18% cross fall.
    let mut best = 1e9f32;
    let mut near_y = 0.0f32;
    let mut near_g = 0.0f32;
    let mut near_half = ROAD_HALF;
    for idx in bucket {
        let l = &c.legs[*idx as usize];
        let (d, t) = foot(l, x, z);
        if d < best {
            best = d;
            near_y = lerp(l.ya, l.yb, t);
            near_g = lerp(l.na, l.nb, t);
            near_half = l.half;
        }
    }
    // The nearest deck end at this road's height, if one is within reach:
    // along the deck's line from it (positive under the deck), across it, and
    // how far a mesh cell reaches along that line, for the seat.
    let mut ab: Option<(f32, f32, f32, f32)> = None;
    if let Some(cands) = c.abut_grid.get(&k) {
        let mut ab_d = ABUT_REACH;
        for &ai in cands {
            let a = &c.abuts[ai as usize];
            if (a.y - near_y).abs() > AGREE {
                continue;              // another road's bridge, over or under
            }
            let (rx, rz) = (x - a.x, z - a.z);
            let dist = (rx * rx + rz * rz).sqrt();
            if dist >= ab_d {
                continue;
            }
            ab_d = dist;
            let s = rx * a.ux + rz * a.uz;
            let lat = (rx * a.uz - rz * a.ux).abs();
            let cell = crate::chunk::BASE_CELL * (a.ux.abs() + a.uz.abs());
            ab = Some((s, lat, cell, a.y));
        }
    }
    // How near the head of a bank this is: 1 from a cell short of the
    // abutment's line onwards, easing to 0 a cell further back. See `HEAD`.
    let mut head = 0.0f32;
    let mut head_cell = crate::chunk::BASE_CELL;
    // and how far past the deck end, under the deck
    let mut past = 0.0f32;
    let mut past_lat = 0.0f32;
    let mut cell_along = crate::chunk::BASE_CELL;
    if let Some((s, lat, cell, ay)) = ab {
        if lat < HEAD_REACH {
            head = 1.0 - smoothstep(cell + SEAT_PAD, 2.0 * cell + SEAT_PAD, -s);
            head_cell = cell;
        }
        if s > 0.05 {
            past = s;
            past_lat = lat;
            cell_along = cell;
            // under the deck the bank is carried from the deck end's own height
            near_y = ay;
        }
    }
    // The shoulder is as wide as the bank is high, four and a half times: a road
    // on the ground keeps the old 24 m, one on a 22 m fill grades out over 99.
    let fill = (near_y - near_g).max(0.0);
    let open = (fill * FILL_BATTER).clamp(ROAD_SHOULDER, SHOULDER_MAX);
    // only a raised road closes in: one at the town's own level keeps its
    // shoulder, which the town platform overrides anyway
    let walled = town.clamp(0.0, 1.0) * smoothstep(1.0, 3.0, fill);
    let inner = lerp(near_half, near_half * TOWN_TOP, walled);
    let head_half = DECK_HALF + head_cell + SEAT_PAD;
    let inner = lerp(inner, inner.max(head_half), head);
    let town_side = (fill * TOWN_BATTER).clamp(TOWN_SHOULDER_MIN, TOWN_SHOULDER_MAX);
    let reach = inner + lerp(open, town_side, walled);
    // Beyond the abutment the bank spills out under the first span from below
    // the deck rather than carrying on at the level of it -- under the deck
    // only, and only once it is past the seat (see `SEAT_PAD`). Off to the
    // side it rounds off as it always did: cut along the abutment's line, a
    // broad bank's shoulders got a step a hundred metres long. A ramp through
    // a town does the same; it used to end square on a shelf and drop sheer to
    // the street, which the fifteen metre mesh drew as a slope that whatever
    // walked onto it fell through.
    //
    // (a few centimetres of tolerance, so a point on the abutment's own line
    // does not flicker between the two sides of it)
    let mut under = 0.0f32;
    let mut spill_run = 0.0f32;
    let mut d = best;
    if past > 0.05 {
        let lat = past_lat;
        under = 1.0 - smoothstep(head_half, head_half + 23.0, lat);
        if under > 0.0 {
            // Over the seat the bank is the ramp's own cross-section carried
            // on, so it is measured from the side of the road and not from
            // its end; after it, from where the seat stops.
            spill_run = (past - (cell_along + SEAT_PAD) * under).max(0.0);
            d = (lat * lat + spill_run * spill_run).sqrt();
        }
    }
    if d > reach {
        return none;
    }
    let w = 1.0 - smoothstep(inner, reach, d);
    if under > 0.0 {
        return Made {
            // eased in over the first few metres rather than a step at the end
            // of the seat: this is ground people stand on
            y: near_y - (SEAT_SINK * smoothstep(0.0, 3.0, past)
                + DECK_DEPTH * smoothstep(0.0, 6.0, spill_run)
                + spill_run * SPILL) * under,
            w,
            g: near_g,
            walled,
            spill: under,
        };
    }
    let mut ysum = 0.0;
    let mut gsum = 0.0;
    let mut wsum = 0.0;
    for idx in bucket {
        let l = &c.legs[*idx as usize];
        let (d, t) = foot(l, x, z);
        if d >= reach {
            continue;
        }
        let y = lerp(l.ya, l.yb, t);
        if (y - near_y).abs() > AGREE {
            continue;                  // a different road, passing over or under
        }
        let wt = 1.0 / (d * d + 1.5);
        ysum += y * wt;
        gsum += lerp(l.na, l.nb, t) * wt;
        wsum += wt;
    }
    if wsum <= 0.0 {
        return Made { y: near_y, w, g: near_g, walled, spill: 0.0 };
    }
    Made { y: ysum / wsum, w, g: gsum / wsum, walled, spill: 0.0 }
}

// ------------------------------------------------------------ street junctions

/// How far a point is from the nearest road of the network -- the trunk roads,
/// not the streets' approaches -- out to `reach`, beyond which it answers
/// `reach`.
pub fn trunk_distance(c: &Corridor, x: f32, z: f32, reach: f32) -> f32 {
    let k = key((x / CORR_CELL).floor() as i32, (z / CORR_CELL).floor() as i32);
    let mut best = reach;
    if let Some(bucket) = c.grid.get(&k) {
        for idx in bucket {
            let l = &c.legs[*idx as usize];
            if l.ends & LEG_APPROACH != 0 {
                continue;
            }
            let (d, _) = foot(l, x, z);
            best = best.min(d);
        }
    }
    best
}

/// Where each street meets a road of the network: crossing it, or ending on
/// it. `streets` is a flat run of ax, az, bx, bz; what comes back is a flat
/// run of eight for every meeting: which street, how far along it (0 to 1),
/// where, the road's made height there, the made ground of the town under it,
/// and the road's direction.
///
/// What a street does at one depends on the difference: at a road on the
/// town's own level it is a crossroads; at one a little up on its bank it
/// climbs to meet it; at a ramp to a bridge it ends at the foot of the bank.
pub fn street_crossings(streets: &[f32]) -> Vec<f32> {
    let c = corridor();
    let w = world();
    let mut out = Vec::new();
    for (si, q) in streets.chunks_exact(4).enumerate() {
        let (ax, az, bx, bz) = (q[0], q[1], q[2], q[3]);
        let (dx, dz) = (bx - ax, bz - az);
        let len = (dx * dx + dz * dz).sqrt();
        if len < 1.0 {
            continue;
        }
        // every leg within reach of the street, once
        let mut seen: Vec<u32> = Vec::new();
        let steps = (len / (CORR_CELL * 0.5)).ceil() as i32;
        for k in 0..=steps {
            let t = k as f32 / steps.max(1) as f32;
            let (px, pz) = (ax + dx * t, az + dz * t);
            if let Some(b) = c.grid.get(&key((px / CORR_CELL).floor() as i32,
                    (pz / CORR_CELL).floor() as i32)) {
                for &i in b {
                    if !seen.contains(&i) {
                        seen.push(i);
                    }
                }
            }
        }
        let mut found: Vec<(f32, f32, f32, &Leg, f32)> = Vec::new();
        for &i in &seen {
            let l = &c.legs[i as usize];
            if l.ends & LEG_APPROACH != 0 {
                continue;
            }
            let (ex, ez) = (l.bx - l.ax, l.bz - l.az);
            let den = dx * ez - dz * ex;
            let hit = if den.abs() > 1e-6 {
                let fx = l.ax - ax;
                let fz = l.az - az;
                let t = (fx * ez - fz * ex) / den;
                let u = (fx * dz - fz * dx) / den;
                if (0.0..=1.0).contains(&t) && (0.0..=1.0).contains(&u) {
                    Some((t, u))
                } else {
                    None
                }
            } else {
                None
            };
            let (t, u) = match hit {
                Some(h) => h,
                None => {
                    // ...or ending on it, short of the centreline or over it
                    let mut end = None;
                    for (te, px, pz) in [(0.0f32, ax, az), (1.0f32, bx, bz)] {
                        let (d, u) = foot(l, px, pz);
                        if d < ROAD_HALF * 1.55 {
                            end = Some((te, u));
                        }
                    }
                    match end {
                        Some(e) => e,
                        None => continue,
                    }
                }
            };
            let (px, pz) = (l.ax + ex * u, l.az + ez * u);
            if found.iter().any(|f| (f.1 - px).hypot(f.2 - pz) < 3.0) {
                continue;
            }
            found.push((t, px, pz, l, u));
        }
        for (t, px, pz, l, u) in found {
            let el = ((l.bx - l.ax).powi(2) + (l.bz - l.az).powi(2)).sqrt().max(1e-3);
            out.extend_from_slice(&[
                si as f32,
                t,
                px,
                pz,
                lerp(l.ya, l.yb, u),
                carve_built(w, base(px, pz), px, pz, G_ALL).0,
                (l.bx - l.ax) / el,
                (l.bz - l.az) / el,
            ]);
        }
    }
    out
}

// ------------------------------------------------------------------ decks
//
// The one part of the world that moves. Everything else here is published once
// and read for the rest of the run; a carrier carries her flight deck with her,
// so the decks are pushed over before the work that reads them.

/// A landable platform standing over the ground: a carrier's flight deck.
///
/// The one part of the world the extension does not hold permanently, because
/// it moves -- so it is pushed in before each batch of chunks goes out rather
/// than published once with the roads and the aerodromes.
#[derive(Clone, Copy)]
pub struct Deck {
    ox: f32,
    oz: f32,
    cs: f32,
    sn: f32,
    hx: f32,
    hz: f32,
    y: f32,
}

static DECKS: Mutex<Vec<Deck>> = Mutex::new(Vec::new());

/// Flat runs of origin x, origin z, cos(-yaw), sin(-yaw), half x, half z, deck
/// height -- the same seven numbers `Sim.register_deck` keeps.
pub fn set_decks(data: &[f32]) {
    let mut v = Vec::with_capacity(data.len() / 7);
    for q in data.chunks_exact(7) {
        v.push(Deck {
            ox: q[0],
            oz: q[1],
            cs: q[2],
            sn: q[3],
            hx: q[4],
            hz: q[5],
            y: q[6],
        });
    }
    *DECKS.lock().unwrap() = v;
}

/// The deck over a point, or nothing. Mirrors `Sim.deck_height`.
#[inline]
fn deck_height(decks: &[Deck], x: f32, z: f32) -> Option<f32> {
    for d in decks {
        let dx = x - d.ox;
        let dz = z - d.oz;
        let lx = dx * d.cs - dz * d.sn;
        let lz = dx * d.sn + dz * d.cs;
        if lx.abs() <= d.hx && lz.abs() <= d.hz {
            return Some(d.y);
        }
    }
    None
}

// ------------------------------------------------------------- the ground

/// The ground as the game measures it, with the answer's ingredients gathered
/// once.
///
/// Everything that asks for a lot of ground at once wants the same three
/// things settled before it starts: whether this world is round, where the
/// chart is, and what has been built. Read per sample they are three atomic
/// loads and a `Vec` clone for every height in a nine hundred point chunk;
/// gathered here they are read once and the loop is arithmetic.
pub struct Ground {
    globe: bool,
    chart: Chart,
    /// Empty when the caller does not want the moving platforms.
    decks: Vec<Deck>,
    world: &'static World,
    corr: &'static Corridor,
    /// What is asked for: `G_ALL`, or with `G_DRAWN` for what draws it.
    flags: u32,
}

impl Ground {
    /// Is a bridge abutment within `pad` of this square?
    ///
    /// The terrain tree asks, so that the ground at the end of every bridge is
    /// drawn at the finest cell there is. Its own measure of how far a node is
    /// off the field samples one point in every two cells, and a town's ground
    /// is levelled flat: a ramp seventeen metres wide that ended between two
    /// samples read as no error at all, and the end of the bridge was drawn on
    /// thirty and sixty metre cells -- which cannot hold the seat under the
    /// deck (see `SEAT_PAD`), so the drawn ramp ended metres under it.
    pub fn abutment_in(&self, x0: f32, z0: f32, span: f32, pad: f32) -> bool {
        self.corr.abutments.iter().any(|&(x, z)| {
            x >= x0 - pad && x <= x0 + span + pad && z >= z0 - pad && z <= z0 + span + pad
        })
    }

    /// The same ground, as the terrain mesh draws it: see `G_DRAWN`. Everything
    /// that builds or measures the mesh asks this one, so the mesh, the
    /// quadtree's idea of how far the mesh is off, and `surfaces_at` agree.
    pub fn drawn(mut self) -> Ground {
        self.flags |= G_DRAWN;
        self
    }

    /// The ground as anything standing on the world measures it -- the land,
    /// the works, and whatever is floating on it right now. This is what
    /// `Sim.height_at` answers.
    pub fn now() -> Ground {
        Ground {
            decks: DECKS.lock().unwrap().clone(),
            ..Ground::land()
        }
    }

    /// The same without the moving platforms.
    ///
    /// The quadtree measures the *land*: a carrier under way is not a reason to
    /// subdivide the sea under her, and a node whose error moved with a ship
    /// would be re-measured every time she sailed across it.
    pub fn land() -> Ground {
        Ground {
            globe: is_globe(),
            chart: sphere::chart(),
            decks: Vec::new(),
            world: world(),
            corr: corridor(),
            flags: G_ALL,
        }
    }

    #[inline]
    pub fn at(&self, x: f32, z: f32) -> f32 {
        let h = if self.globe {
            sphere::ground_world_y(&self.chart, x, z, self.flags)
        } else {
            ground_at(self.world, self.corr, x, z, self.flags)
        };
        if self.decks.is_empty() {
            return h;
        }
        match deck_height(&self.decks, x, z) {
            // A deck is registered in the flat frame. On the planet the field
            // already carries the curve, so the deck has to be dropped onto it
            // here -- the same correction `Sim._deck_top` makes.
            Some(d) if self.globe => h.max(d - self.drop(x, z)),
            Some(d) => h.max(d),
            None => h,
        }
    }

    /// The same in the frame the game above measures heights in.
    ///
    /// `at` answers in the frame the *terrain mesh* is built in, and the two
    /// worlds differ there: the planetary field already carries the curve, so a
    /// planetary height is a height on a round world; the flat field is a plane
    /// and the ground shader bends it, so a flat height has the drop taken off
    /// afterwards. `Sim.height_at` is this one, and anything comparing itself
    /// against what the game says the ground is wants it.
    #[inline]
    pub fn world_y(&self, x: f32, z: f32) -> f32 {
        let h = self.at(x, z);
        if self.globe {
            h
        } else {
            h - self.drop(x, z)
        }
    }

    /// How far the planet's surface has fallen away by here. Mirrors
    /// `Sim.planet_drop`, including which world gets which form: exact on the
    /// planet, where this is asked at any range, and the parabola that is its
    /// first term on the flat world, which is what the flat world was written
    /// against and holds to thirty metres over the theatre.
    #[inline]
    pub fn drop(&self, x: f32, z: f32) -> f32 {
        let r = self.chart.radius;
        let s2 = x * x + z * z;
        if self.globe {
            // not 1 - cos in single precision: see `sphere::fall`
            sphere::fall(&self.chart, x, z)
        } else {
            s2 / (2.0 * r)
        }
    }

    /// Sea level here, in the same frame `world_y` answers in. Mirrors
    /// `Sim.sea_at`.
    #[inline]
    pub fn sea(&self, x: f32, z: f32) -> f32 {
        crate::field::WATER_LEVEL - self.drop(x, z)
    }

    /// Sea level here, in the frame `at` answers in: the frame the mesh is
    /// built in, which on the planet carries the curve and on the flat world
    /// does not.
    #[inline]
    pub fn sea_drawn(&self, x: f32, z: f32) -> f32 {
        if self.globe {
            self.sea(x, z)
        } else {
            crate::field::WATER_LEVEL
        }
    }

    /// `world_y` worked out in the width the game above works it out in.
    ///
    /// `Sim.height_at` hands back a GDScript float, which is a double: the
    /// field comes off this side as a single, the deck is maxed in against it
    /// and the drop is taken off in double. Anything *standing* on the ground
    /// wants this rather than `world_y` -- it is the number the script would
    /// have arrived at, so a wheel answered here rests where it rested when it
    /// asked for itself.
    #[inline]
    pub fn height(&self, x: f32, z: f32) -> f64 {
        let h = if self.globe {
            sphere::ground_world_y(&self.chart, x, z, self.flags) as f64
        } else {
            ground_at(self.world, self.corr, x, z, self.flags) as f64
        };
        let h = match deck_height(&self.decks, x, z) {
            Some(d) if self.globe => h.max(d as f64 - self.fall(x, z)),
            Some(d) => h.max(d as f64),
            None => h,
        };
        if self.globe {
            h
        } else {
            h - self.fall(x, z)
        }
    }

    /// `drop` in double, which is the width `Sim.planet_drop` works in.
    #[inline]
    fn fall(&self, x: f32, z: f32) -> f64 {
        let r = self.chart.radius as f64;
        let (x, z) = (x as f64, z as f64);
        let s2 = x * x + z * z;
        if self.globe {
            r * (1.0 - (s2.sqrt() / r).cos())
        } else {
            s2 / (2.0 * r)
        }
    }

    /// How well a wheel grips here. Mirrors `Sim.surface_grip`: a flight deck,
    /// an aerodrome's pavement and the roads and streets hold, and everything
    /// else is a field.
    ///
    /// The roads were left out, so every road in the country gripped like a
    /// ploughed field: a car on one slid at half the grip it had on the apron
    /// and was held to two thirds of its speed, which is the off-road figure.
    ///
    /// The script asks the runway of every aerodrome and then the taxiway loop
    /// of every aerodrome; one pass over them answers the same, because any
    /// hit at all is the same answer.
    pub fn grip(&self, x: f32, z: f32) -> f32 {
        if deck_height(&self.decks, x, z).is_some() {
            return 1.0;
        }
        for f in &self.world.fields {
            let dx = x - f.x;
            let dz = z - f.z;
            let c = (-f.yaw).cos();
            let s = (-f.yaw).sin();
            let lx = (dx * c - dz * s).abs();
            let lz = (dx * s + dz * c).abs();
            if lx <= RUNWAY_HALF_W && lz <= RUNWAY_LEN * 0.5 {
                return 1.0;                      // the runway
            }
            if lx >= 60.0 && lx <= 92.0 && lz <= RUNWAY_LEN * 0.5 {
                return 1.0;                      // the taxiways either side
            }
            if lz <= 1560.0 && lx <= 95.0 {
                return 1.0;                      // the apron between them
            }
        }
        // the carriageway of any road or street, to its edge, and then the
        // verge: losing the grip over a few metres rather than at a line,
        // since a wheel put off the edge at speed halving the grip on that
        // side in one step was a spin waiting to happen
        if let Some(sg) = crate::index::segments() {
            let d = sg.distance(x, z, PAVED_HALF + VERGE_W + 1.0);
            if d <= PAVED_HALF {
                return 1.0;
            }
            if d < PAVED_HALF + VERGE_W {
                return 1.0 - (1.0 - FIELD_GRIP) * (d - PAVED_HALF) / VERGE_W;
            }
        }
        FIELD_GRIP
    }
}

/// How rough the ground is over a disc: the mean of `1 - normal.y` over a
/// seven by seven grid of stations inside the circle.
///
/// This is what a settlement is sited by -- people build on the valley floor,
/// not up the side of a mountain -- and it mirrors `Sim.site_roughness` and
/// `Sim.normal_at` exactly, including which parts are worked out in single and
/// which in double. It has to: the answer chooses *where a town goes*, and a
/// different rounding puts it somewhere else.
pub fn roughness(g: &Ground, c: [f32; 2], r: f64) -> f64 {
    const E: f32 = 3.0;
    // The station spacing in double and the position in single, because that is
    // what the script did: a radius is a `float` and a `Vector2` holds singles,
    // so the product is worked out in double and narrowed once. Worked out in
    // single throughout, `1100 * 0.30` comes to 330.00003 rather than 330, the
    // stations land three hundredths of a millimetre off, and a candidate that
    // wins by less than that wins somewhere else. This picks where a town goes.
    let step = (r * 0.30) as f32;
    let mut total = 0.0f64;
    let mut n = 0u32;
    for i in 0..7 {
        for j in 0..7 {
            let qx = c[0] + (i as f32 - 3.0) * step;
            let qz = c[1] + (j as f32 - 3.0) * step;
            let (dx, dz) = (qx - c[0], qz - c[1]);
            if (dx * dx + dz * dz).sqrt() as f64 > r {
                continue;
            }
            // `normal_at`: the field's gradient over six metres, normalised as
            // a single-precision vector because that is what a `Vector3` is.
            let hx = g.world_y(qx - E, qz) - g.world_y(qx + E, qz);
            let hz = g.world_y(qx, qz - E) - g.world_y(qx, qz + E);
            let len = (hx * hx + (2.0 * E) * (2.0 * E) + hz * hz).sqrt();
            let up = if len > 0.0 { (2.0 * E) / len } else { 1.0 };
            total += 1.0 - up as f64;
            n += 1;
        }
    }
    total / n.max(1) as f64
}

/// Which ground is the ground the aerodrome stands on.
///
/// A town across a strait is a town the trunk network has to swim to, so before
/// anything is sited the world is asked which of it is reachable by land. The
/// grid is thresholded against the sea *under each point* -- which is not one
/// height on a round world -- and then flood filled from the middle.
///
/// One call, because it was a quarter of a million cells thresholded in script
/// and then a flood fill over the same quarter million that built a fresh array
/// of the four neighbour offsets for every cell it visited. Measured, 334 ms of
/// a four second cold start, and every bit of it arithmetic.
pub fn landmass(half: f32, n: usize) -> Vec<u8> {
    // The land, not what is floating on it: this is asked once while the world
    // is being laid out, before anything has been put to sea.
    let g = Ground::land();
    let n = n.max(1);
    let cell = half * 2.0 / n as f32;
    let mut wet = vec![0u8; n * n];
    wet.par_chunks_mut(n).enumerate().for_each(|(j, row)| {
        let z = -half + j as f32 * cell;
        for (i, v) in row.iter_mut().enumerate() {
            let x = -half + i as f32 * cell;
            *v = (g.world_y(x, z) > g.sea(x, z)) as u8;
        }
    });
    let mut mask = vec![0u8; n * n];
    let mid = n / 2;
    let start = mid * n + mid;
    if wet[start] == 0 {
        // The airfield is not on land, which should not happen. An empty mask
        // means "no answer", and everything that asks takes that as "anywhere",
        // rather than refusing every site in the world for want of one.
        return mask;
    }
    mask[start] = 1;
    let mut queue: Vec<u32> = Vec::with_capacity(n * n / 4);
    queue.push(start as u32);
    let mut head = 0usize;
    while head < queue.len() {
        let c = queue[head] as usize;
        head += 1;
        let (ci, cj) = (c % n, c / n);
        for (di, dj) in [(1i32, 0i32), (-1, 0), (0, 1), (0, -1)] {
            let ni = ci as i32 + di;
            let nj = cj as i32 + dj;
            if ni < 0 || nj < 0 || ni >= n as i32 || nj >= n as i32 {
                continue;
            }
            let k = nj as usize * n + ni as usize;
            if mask[k] == 1 || wet[k] == 0 {
                continue;
            }
            mask[k] = 1;
            queue.push(k as u32);
        }
    }
    mask
}

/// Is there ground in the way between two points?
///
/// Marched along the line at 180 m a step, up to forty-eight of them, against
/// the ground as the game measures it. Mirrors `Sim.line_of_sight` exactly --
/// which parts are single and which double included, because the answer decides
/// whether a radar paints a contact and whether a missile will take the shot.
///
/// `skip` is how much of the near end to ignore: a launcher does not mask its
/// own missile.
pub fn line_of_sight(g: &Ground, from: [f32; 3], to: [f32; 3], skip: f64) -> bool {
    let d = [to[0] - from[0], to[1] - from[1], to[2] - from[2]];
    let span = (d[0] * d[0] + d[1] * d[1] + d[2] * d[2]).sqrt() as f64;
    if span < 1.0 {
        return true;
    }
    let t0 = (skip / span).clamp(0.0, 0.9);
    let steps = ((span / 180.0) as i32).clamp(6, 48);
    for i in 1..steps {
        let f = i as f64 / steps as f64;
        if f < t0 {
            continue;
        }
        let ff = f as f32;
        let qx = from[0] + (to[0] - from[0]) * ff;
        let qy = from[1] + (to[1] - from[1]) * ff;
        let qz = from[2] + (to[2] - from[2]) * ff;
        let h = g.world_y(qx, qz) as f64;
        // Ground under the sea masks nothing. Everything afloat sits at the
        // water line, so a sight line between two ships runs *below* it -- and
        // the seabed is terrain, so a shoal a few metres proud of the ray
        // blocked two ships looking at each other across open water.
        if h <= crate::field::WATER_LEVEL as f64 {
            continue;
        }
        if (qy as f64) < h - 2.0 {
            return false;
        }
    }
    true
}

// ------------------------------------------------------------ finished ground

/// What a height query is asking to have applied. The town platforms are
/// always in -- they are part of the land as soon as a town is sited.
pub const G_ROADS: u32 = 1;
/// The aerodromes, which win over everything else. Off only while a field is
/// being sited, so it reads the height of its own ground rather than of the
/// pavement it is about to lay.
pub const G_FIELDS: u32 = 2;
/// Everything: what `Sim.height_at` asks for.
pub const G_ALL: u32 = G_ROADS | G_FIELDS;
/// The ground as the terrain mesh draws it rather than as anything stands on
/// it. These no longer differ anywhere: a walled ramp up to a town bridge used
/// to be left out of the mesh and drawn as walls on the town's ground, which
/// put an enclosure at the foot of every one with the road surface out of
/// sight. Kept so the callers that ask for it still say what they mean.
pub const G_DRAWN: u32 = 4;

/// The ground as the world has left it. The carrier decks are the one thing
/// still applied on the far side of the boundary: they move every frame, and
/// there are two of them.
pub fn ground_at(w: &World, c: &Corridor, x: f32, z: f32, flags: u32) -> f32 {
    carve(w, c, base(x, z), x, z, flags)
}

/// The ground before anything was built on it, whichever world this is.
///
/// This is the one place that decides, and it has to be one place. The router
/// costs its edges against it, the survey draws its profile against it and the
/// settlements are sited on it -- so a planet whose roads were laid out against
/// the *flat* field is a planet with a trunk network surveyed for terrain that
/// is not there: cuttings through nothing, embankments across hills, and a
/// coast road under water.
static GLOBE: std::sync::atomic::AtomicBool =
    std::sync::atomic::AtomicBool::new(false);

/// Whether the world is the planet or the old flat one.
pub fn is_globe() -> bool {
    GLOBE.load(std::sync::atomic::Ordering::Relaxed)
}

pub fn set_globe(on: bool) {
    GLOBE.store(on, std::sync::atomic::Ordering::Relaxed);
}

/// The water's surface at a chart point, in the flat frame `base` answers in:
/// the sea's level, or a lake's above it. What a road has to bridge and what
/// the router prices as wet -- the sea was the only water there was, so a road
/// would have been laid across a lake bed under thirty metres of it.
#[inline]
pub fn water(x: f32, z: f32) -> f32 {
    if GLOBE.load(std::sync::atomic::Ordering::Relaxed) {
        let c = crate::sphere::chart();
        let lv = crate::sphere::lake_level(crate::sphere::dir_from_chart(&c, x, z), false);
        if lv > 0.0 {
            return crate::field::WATER_LEVEL + lv;
        }
    }
    crate::field::WATER_LEVEL
}

#[inline]
pub fn base(x: f32, z: f32) -> f32 {
    if GLOBE.load(std::sync::atomic::Ordering::Relaxed) {
        let c = crate::sphere::chart();
        return crate::field::WATER_LEVEL
            + crate::sphere::generated(crate::sphere::dir_from_chart(&c, x, z));
    }
    natural(x, z)
}

/// The carving, over whatever ground is underneath it.
///
/// Split out from `ground_at` so the planet can have it. The town platforms,
/// the aerodromes and the road earthworks are not part of the *terrain*: they
/// are what is done to terrain once people are living on it, and they apply to
/// a planetary height field exactly as they applied to a flat one. Only the
/// base underneath them changed.
pub fn carve(w: &World, c: &Corridor, base: f32, x: f32, z: f32, flags: u32)
        -> f32 {
    let (h, pad_w) = carve_built(w, base, x, z, flags);
    if flags & G_ROADS != 0 {
        // The road last, because the road was surveyed against the ground with
        // the aerodrome already in it -- that is what lets a road run onto an
        // airfield's apron instead of ending at a cliff beside it.
        //
        // Applied the other way round, the survey believed it was cutting five
        // metres where the corridor was in fact carving ninety-five: the design
        // was drawn against the levelled apron and then imposed on the hillside
        // underneath it. Nothing is at risk on the runway itself -- the router
        // charges four thousand times the going rate to cross one.
        return road_over_with(&road_made(c, x, z, pad_w), h, pad_w);
    }
    h
}


/// What has been built here, before any road: the town platforms and the
/// aerodromes, and how much town platform applies -- which the road needs,
/// because a road through a town runs on the made ground rather than in a
/// cutting of its own.
#[inline]
pub fn carve_built(w: &World, base: f32, x: f32, z: f32, flags: u32) -> (f32, f32) {
    let mut h = base;
    let mut pad_w = 0.0f32;
    for p in &w.pads {
        let dx = x - p.x;
        let dz = z - p.z;
        let d = (dx * dx + dz * dz).sqrt();
        if d < p.r * 1.60 {
            let t = 1.0 - smoothstep(p.r * 1.06, p.r * 1.60, d);
            h = lerp(h, p.y, t);
            if t > pad_w {
                pad_w = t;
            }
        }
    }
    if flags & G_FIELDS != 0 {
        // The aerodrome beats the town platforms, and it beats them outright: a
        // town levelled itself on top of the runway and the pavement ended up
        // fifty-seven metres under the ground it was supposed to be lying on.
        for f in &w.fields {
            let ff = field_factor(f, x, z);
            if ff > 0.0 {
                h = lerp(h, f.elev, ff);
            }
        }
    }
    (h, pad_w)
}

/// The earthworks: what the corridor does to the ground it passes over, with
/// the made surface already in hand.
fn road_over_with(m: &Made, h: f32, pad_w: f32) -> f32 {
    let (ry, rw) = (m.y, m.w);
    if rw <= 0.0 {
        return h;
    }
    // A walled ramp in a town is drawn as terrain too, the same as it is
    // walked on. It was left out of the mesh and drawn as a structure on the
    // town's own ground, which never matched what a wheel stood on.
    // Eased out rather than switched off: a hard cut-off left a step down one
    // side of the carriageway wherever the earthworks reached their limit.
    let mut carry = 1.0 - smoothstep(ROAD_FILL_MAX, ROAD_FILL_MAX * 2.2, ry - h);
    carry *= 1.0 - smoothstep(ROAD_CUT_MAX, ROAD_CUT_MAX * 2.4, h - ry);
    // a town has already been levelled; a road through it runs on the made
    // ground rather than in a cutting of its own -- but only a road that is
    // near the level of it. One carried up on a bank to a bridge still has to
    // be graded down to the town, or it stands in the streets as a wall.
    //
    // A ramp up to a bridge through a town is graded out like one in the
    // country, though, however low: kept to its carriageway it fell straight to
    // the street on both sides, and a man walking onto the side of one went up
    // a cliff the mesh drew as a gentle bank. Only a ramp -- every other street
    // keeps to the town's ground, or the buildings stand clear of it.
    let raised = smoothstep(2.0, 6.0, ry - h).max(m.walled);
    carry *= 1.0 - pad_w * (1.0 - raised);
    // The carriageway itself is always levelled; only the grading out to
    // either side of it eases off.
    let core = ((rw - 0.82) / 0.18).clamp(0.0, 1.0);
    let ww = (rw * carry).max(core);
    if ww > 0.0 {
        // Straight onto the design surface, with no bound of its own.
        //
        // This used to clamp the target against the untouched ground at the
        // centreline, as a guard on a profile that could ask for anything. The
        // survey now solves the earthworks limit and the gradient together, so
        // the design is inside what can be built by construction -- and the
        // guard was doing real harm: wherever it bit, the finished road stood
        // several metres off its own surface, which tipped the carriageway
        // sideways and put a cliff along the centreline. Measured, an 18% cross
        // fall and a 174% gradient in the finished ground.
        let made = lerp(h, ry, ww);
        // under a span the spill only ever adds to the valley side
        return lerp(made, made.max(h), m.spill);
    }
    h
}

/// The ground the surveyor sees: the field and the town platforms, with no
/// road on it. The aerodrome is not blended in -- it is kept out by penalty in
/// the router, which is what actually steers a road around it.
#[inline]
pub fn road_height(w: &World, x: f32, z: f32) -> f32 {
    let mut h = base(x, z);
    for p in &w.pads {
        let dx = x - p.x;
        let dz = z - p.z;
        let d = (dx * dx + dz * dz).sqrt();
        if d < p.r * 1.60 {
            let t = 1.0 - smoothstep(p.r * 1.06, p.r * 1.60, d);
            h = lerp(h, p.y, t);
        }
    }
    // The aerodromes too, in the same order `carve` applies them.
    //
    // `carve` says the road is laid last "because the road was surveyed against
    // the ground with the aerodrome already in it -- that is what lets a road
    // run onto an airfield's apron instead of ending at a cliff beside it".
    // That was the intent and this is where it has to happen; without it the
    // surveyor read the raw ground *under* the pavement. It did not matter
    // while the ground under an aerodrome was much the same height as the
    // aerodrome. Once rivers were cut into the planet one ran under a strip,
    // the survey followed the river bed, and the road carve then dug the
    // apron out from under the runway to meet it -- a hundred and thirty
    // metres down, on a field the flattening had correctly levelled.
    for f in &w.fields {
        let ff = field_factor(f, x, z);
        if ff > 0.0 {
            h = lerp(h, f.elev, ff);
        }
    }
    h
}
