//! Routes across the whole map, for men, vehicles and aircraft.
//!
//! The street fight had its own grids, two hundred and sixty metres on a side
//! round its crossroads; outside them a tank drove straight at its goal and
//! looked a few metres ahead, a man walked straight at his, and an aeroplane
//! flew at a point a set height over the ground *there*, whatever stood in
//! between.
//!
//! Ground routes are found on a cost grid of `FINE` metre cells -- slope,
//! water, the roads, the bridge decks and every box in the obstacle field --
//! built a tile at a time, only where a route goes, and kept. A long route is
//! found first on a coarse grid (`COARSE` metre cells, a cheap summary of the
//! same things), and then on the fine grid inside a corridor round the coarse
//! one, which is what keeps a twenty kilometre search to a few hundred
//! thousand cells. Air routes go round the threat circles they are given on a
//! coarse grid of their own and are then given a height profile that climbs
//! before a ridge rather than at it.
//!
//! Everything runs on the worker pool: a request is queued and its answer is
//! collected a frame or two later. Nothing here ever blocks a frame.

use crate::index::FxHasher;
use crate::sphere;
use crate::world::Ground;
use rayon::prelude::*;
use std::collections::{BinaryHeap, HashMap};
use std::hash::BuildHasherDefault;
use std::sync::{Arc, Mutex, RwLock};
use std::cmp::Ordering;

type Fx<K, V> = HashMap<K, V, BuildHasherDefault<FxHasher>>;

pub const FINE: f32 = 4.0;
/// Fine cells to a tile's side.
const TILE: i32 = 128;
pub const COARSE: f32 = 64.0;
/// Fine cells to a coarse cell's side.
const SUB: i32 = (COARSE / FINE) as i32;
/// Coarse cells to a coarse tile's side.
const CTILE: i32 = 64;

/// Who is going: a man on foot or something on wheels or tracks.
#[allow(dead_code)]
pub const FOOT: usize = 0;
pub const WHEELS: usize = 1;

/// Cost of a cell to cross, in tenths of plain open ground; 0 cannot be.
const OPEN: u8 = 10;
const BLOCKED: u8 = 0;

// ------------------------------------------------------------ what it knows

/// The obstacle field, as `Obstacles._ent` lays it out: x, ybase, z, hx,
/// height, hz, cos, -sin, eight floats a box; and whether each is standing.
struct Boxes {
    ent: Vec<f32>,
    #[allow(dead_code)]
    live: Vec<bool>,
    /// box ids by 32 m cell
    hash: Fx<(i32, i32), Vec<u32>>,
}

const BOX_CELL: f32 = 32.0;

impl Boxes {
    fn empty() -> Boxes {
        Boxes { ent: Vec::new(), live: Vec::new(), hash: Fx::default() }
    }

    fn build(ent: Vec<f32>, dead: &[u8]) -> Boxes {
        let n = ent.len() / 8;
        let mut live = vec![false; n];
        let mut hash: Fx<(i32, i32), Vec<u32>> = Fx::default();
        for i in 0..n {
            // LIVE only: a soft entry stops rounds and nothing else
            live[i] = dead.get(i).copied().unwrap_or(0) == 0;
            if !live[i] {
                continue;
            }
            let b = i * 8;
            let r = (ent[b + 3] * ent[b + 3] + ent[b + 5] * ent[b + 5]).sqrt() + 2.0;
            let (x, z) = (ent[b], ent[b + 2]);
            for j in ((z - r) / BOX_CELL).floor() as i32..=((z + r) / BOX_CELL).floor() as i32 {
                for k in ((x - r) / BOX_CELL).floor() as i32..=((x + r) / BOX_CELL).floor() as i32 {
                    hash.entry((k, j)).or_default().push(i as u32);
                }
            }
        }
        Boxes { ent, live, hash }
    }

    /// The tallest standing box over (x, z), grown by `pad` all round, as its
    /// height above its own base; 0 where there is none.
    fn tallest(&self, x: f32, z: f32, pad: f32) -> f32 {
        let key = ((x / BOX_CELL).floor() as i32, (z / BOX_CELL).floor() as i32);
        let Some(ids) = self.hash.get(&key) else { return 0.0 };
        let mut best = 0.0f32;
        for &id in ids {
            let b = id as usize * 8;
            let e = &self.ent;
            let (dx, dz) = (x - e[b], z - e[b + 2]);
            let (c, s) = (e[b + 6], e[b + 7]);
            let lx = dx * c + dz * s;
            let lz = -dx * s + dz * c;
            if lx.abs() <= e[b + 3] + pad && lz.abs() <= e[b + 5] + pad {
                best = best.max(e[b + 4]);
            }
        }
        best
    }
}

/// A road bridge's deck as a polyline, with the segments that have come down.
#[derive(Clone)]
struct Deck {
    pts: Vec<[f32; 2]>,
    cut: Vec<bool>,
    /// x0, z0, x1, z1 round it, the deck's width out
    bbox: [f32; 4],
}

const DECK_HALF: f32 = 7.5;

struct Known {
    boxes: Boxes,
    decks: Vec<Deck>,
}

static KNOWN: RwLock<Option<Known>> = RwLock::new(None);

/// The tiles built so far, fine and coarse, keyed by tile; and a count that
/// any change bumps, so a tile built from old knowledge is not kept.
struct Tiles {
    fine: Fx<(i32, i32), Arc<Tile>>,
    coarse: Fx<(i32, i32), Arc<Tile>>,
    gen: u64,
}

static TILES: Mutex<Option<Tiles>> = Mutex::new(None);

/// A square of cells, a cost per cell for each of FOOT and WHEELS.
struct Tile {
    cost: [Vec<u8>; 2],
}

/// The most fine tiles kept: a tile is two cost bytes a cell, 32 KB.
const KEEP_FINE: usize = 3000;

fn with_tiles<R>(f: impl FnOnce(&mut Tiles) -> R) -> R {
    let mut g = TILES.lock().unwrap();
    let t = g.get_or_insert_with(|| Tiles { fine: Fx::default(), coarse: Fx::default(), gen: 0 });
    f(t)
}

/// Forget every tile: the chart moved, or the world was built again.
pub fn reset() {
    with_tiles(|t| {
        t.fine.clear();
        t.coarse.clear();
        t.gen += 1;
    });
}

/// The obstacle field, whole. `rects` are where it changed (x0, z0, x1, z1
/// each); empty with `all` true means everything is to be looked at again.
pub fn set_boxes(ent: Vec<f32>, dead: &[u8], rects: &[f32], all: bool) {
    // hashed on the pool: a town's worth of boxes is tens of milliseconds
    let dead = dead.to_vec();
    let rects = rects.to_vec();
    rayon::spawn(move || set_boxes_now(ent, &dead, &rects, all));
}

fn set_boxes_now(ent: Vec<f32>, dead: &[u8], rects: &[f32], all: bool) {
    let boxes = Boxes::build(ent, dead);
    {
        let mut k = KNOWN.write().unwrap();
        match k.as_mut() {
            Some(kn) => kn.boxes = boxes,
            None => *k = Some(Known { boxes, decks: Vec::new() }),
        }
    }
    if all {
        reset();
    } else {
        forget(rects);
    }
}

/// The bridge decks: one polyline each, and a flag per segment that is down.
pub fn set_decks(lines: Vec<Vec<[f32; 2]>>, cuts: Vec<Vec<bool>>) {
    let decks: Vec<Deck> = lines.into_iter().zip(cuts).map(|(pts, cut)| {
        let mut bbox = [f32::INFINITY, f32::INFINITY, f32::NEG_INFINITY, f32::NEG_INFINITY];
        for p in &pts {
            bbox = [bbox[0].min(p[0] - DECK_HALF), bbox[1].min(p[1] - DECK_HALF),
                bbox[2].max(p[0] + DECK_HALF), bbox[3].max(p[1] + DECK_HALF)];
        }
        Deck { pts, cut, bbox }
    }).collect();
    let mut rects = Vec::new();
    for d in &decks {
        for p in &d.pts {
            rects.extend_from_slice(&[p[0] - 40.0, p[1] - 40.0, p[0] + 40.0, p[1] + 40.0]);
        }
    }
    {
        let mut k = KNOWN.write().unwrap();
        match k.as_mut() {
            Some(kn) => kn.decks = decks,
            None => *k = Some(Known { boxes: Boxes::empty(), decks }),
        }
    }
    forget(&rects);
}

/// Drop the tiles under these rectangles, fine and coarse.
fn forget(rects: &[f32]) {
    if rects.is_empty() {
        return;
    }
    with_tiles(|t| {
        t.gen += 1;
        for r in rects.chunks_exact(4) {
            let span = FINE * TILE as f32;
            for j in (r[1] / span).floor() as i32..=(r[3] / span).floor() as i32 {
                for i in (r[0] / span).floor() as i32..=(r[2] / span).floor() as i32 {
                    t.fine.remove(&(i, j));
                }
            }
            let cspan = COARSE * CTILE as f32;
            for j in (r[1] / cspan).floor() as i32..=(r[3] / cspan).floor() as i32 {
                for i in (r[0] / cspan).floor() as i32..=(r[2] / cspan).floor() as i32 {
                    t.coarse.remove(&(i, j));
                }
            }
        }
    });
}

// ------------------------------------------------------------- what it costs

/// Grade limits: steeper than this is a wall to it.
const FOOT_GRADE: f32 = 1.0;
const WHEEL_GRADE: f32 = 0.62;
/// A box taller than this stops a man (he vaults what is lower, slowly).
const VAULT: f32 = 1.1;
/// ...and taller than this stops a vehicle.
const KERB: f32 = 0.7;
/// How near a road's middle counts as on it.
const ROAD_HALF: f32 = 6.0;

fn deck_near(decks: &[Deck], x: f32, z: f32) -> Option<bool> {
    // Some(true): on a standing deck; Some(false): on one that has come down
    // a span down anywhere near wins over a standing one beside it: at the
    // joint the cells are both, and the way across the gap began there
    let mut down = false;
    let mut up = false;
    for d in decks {
        if x < d.bbox[0] || z < d.bbox[1] || x > d.bbox[2] || z > d.bbox[3] {
            continue;
        }
        for s in 0..d.pts.len().saturating_sub(1) {
            let (a, b) = (d.pts[s], d.pts[s + 1]);
            let (abx, abz) = (b[0] - a[0], b[1] - a[1]);
            let l2 = (abx * abx + abz * abz).max(1e-3);
            let t = (((x - a[0]) * abx + (z - a[1]) * abz) / l2).clamp(0.0, 1.0);
            let (px, pz) = (a[0] + abx * t - x, a[1] + abz * t - z);
            if px * px + pz * pz < DECK_HALF * DECK_HALF {
                if d.cut.get(s).copied().unwrap_or(false) {
                    down = true;
                } else {
                    up = true;
                }
            }
        }
    }
    if down { Some(false) } else if up { Some(true) } else { None }
}

/// The costs of one cell `size` across with its corner at (x0, z0), sampled at
/// `n` by `n` points: [foot, wheels].
fn cell_cost(g: &Ground, kn: &Known, x0: f32, z0: f32, size: f32, n: usize, chart: &sphere::Chart,
        heights: &[f32], stride: usize, hi: usize, hj: usize) -> [u8; 2] {
    let cx = x0 + size * 0.5;
    let cz = z0 + size * 0.5;
    // a bridge deck decides it outright: road, or a gap where one came down
    match deck_near(&kn.decks, cx, cz) {
        Some(true) => return [8, 4],
        Some(false) => return [BLOCKED, BLOCKED],
        None => {}
    }
    // slope from the corner heights
    let h00 = heights[hj * stride + hi];
    let h10 = heights[hj * stride + hi + 1];
    let h01 = heights[(hj + 1) * stride + hi];
    let h11 = heights[(hj + 1) * stride + hi + 1];
    let lo = h00.min(h10).min(h01).min(h11);
    let hi_h = h00.max(h10).max(h01).max(h11);
    let grade = (hi_h - lo) / size;
    // water: the middle and most of the corners under it
    let sea = sphere::sea_at(chart, cx, cz);
    let wet = [h00, h10, h01, h11].iter().filter(|h| **h < sea + 0.3).count();
    if wet >= 3 {
        return [BLOCKED, BLOCKED];
    }
    let road = crate::index::segments()
        .map(|s| s.distance(cx, cz, ROAD_HALF * 4.0) < ROAD_HALF + size * 0.35)
        .unwrap_or(false);
    let mut foot: f32 = if grade > FOOT_GRADE { 0.0 } else { 10.0 + grade * 30.0 };
    let mut wheel: f32 = if grade > WHEEL_GRADE { 0.0 } else { 10.0 + grade * 70.0 };
    if road {
        if foot > 0.0 { foot = foot.min(8.0); }
        if wheel > 0.0 { wheel = wheel.min(4.0 + grade * 10.0); }
    }
    // what stands on it
    let mut built = 0usize;
    let mut low = 0usize;
    let mut tall_wheel = 0usize;
    let step = size / n as f32;
    for j in 0..n {
        for i in 0..n {
            let px = x0 + (i as f32 + 0.5) * step;
            let pz = z0 + (j as f32 + 0.5) * step;
            let t_foot = kn.boxes.tallest(px, pz, 0.35);
            if t_foot > VAULT {
                built += 1;
            } else if t_foot > 0.3 {
                low += 1;
            }
            if kn.boxes.tallest(px, pz, 1.6) > KERB {
                tall_wheel += 1;
            }
        }
    }
    let samples = (n * n) as f32;
    let _ = g;
    if n == 1 {
        if built > 0 { foot = 0.0; } else if low > 0 { foot *= 3.0; }
        if tall_wheel > 0 { wheel = 0.0; }
    } else {
        // a coarse cell: built over, it is dear, not shut -- a street runs
        // through most blocks, and the fine search finds it
        let fb = built as f32 / samples;
        let fw = tall_wheel as f32 / samples;
        if foot > 0.0 { foot *= 1.0 + fb * 3.0 + low as f32 / samples; }
        if wheel > 0.0 { wheel *= 1.0 + fw * 4.0; }
        if fb > 0.97 { foot = 0.0; }
        if fw > 0.97 { wheel = 0.0; }
    }
    let q = |v: f32| -> u8 { if v <= 0.0 { BLOCKED } else { v.round().clamp(1.0, 255.0) as u8 } };
    [q(foot), q(wheel)]
}

/// Build the tile (ti, tj) of cells `size` across, `side` to a side, each
/// sampled `n` by `n` for boxes.
fn build_tile(ti: i32, tj: i32, size: f32, side: i32, n: usize) -> Tile {
    let g = Ground::land();
    let chart = sphere::chart();
    let k = KNOWN.read().unwrap();
    let empty = Known { boxes: Boxes::empty(), decks: Vec::new() };
    let kn: &Known = k.as_ref().unwrap_or(&empty);
    let s = side as usize;
    let x0 = ti as f32 * side as f32 * size;
    let z0 = tj as f32 * side as f32 * size;
    let stride = s + 1;
    // the corner heights, shared between neighbouring cells
    let mut heights = vec![0f32; stride * stride];
    heights.par_chunks_mut(stride).enumerate().for_each(|(j, row)| {
        for (i, h) in row.iter_mut().enumerate() {
            *h = g.world_y(x0 + i as f32 * size, z0 + j as f32 * size);
        }
    });
    let rows: Vec<Vec<[u8; 2]>> = (0..s).into_par_iter().map(|j| {
        (0..s).map(|i| {
            cell_cost(&g, kn, x0 + i as f32 * size, z0 + j as f32 * size, size, n, &chart,
                &heights, stride, i, j)
        }).collect()
    }).collect();
    let mut foot = Vec::with_capacity(s * s);
    let mut wheel = Vec::with_capacity(s * s);
    for r in rows {
        for c in r {
            foot.push(c[0]);
            wheel.push(c[1]);
        }
    }
    Tile { cost: [foot, wheel] }
}

/// The fine tiles these keys need, built across the pool where missing.
fn fine_tiles(keys: &[(i32, i32)]) -> Fx<(i32, i32), Arc<Tile>> {
    let (mut have, gen) = with_tiles(|t| {
        let mut have: Fx<(i32, i32), Arc<Tile>> = Fx::default();
        for k in keys {
            if let Some(a) = t.fine.get(k) {
                have.insert(*k, a.clone());
            }
        }
        (have, t.gen)
    });
    let missing: Vec<(i32, i32)> = keys.iter().filter(|k| !have.contains_key(k)).copied().collect();
    let built: Vec<((i32, i32), Arc<Tile>)> = missing
        .par_iter()
        .map(|&(i, j)| ((i, j), Arc::new(build_tile(i, j, FINE, TILE, 1))))
        .collect();
    with_tiles(|t| {
        if t.gen == gen {
            if t.fine.len() + built.len() > KEEP_FINE {
                t.fine.clear();
            }
            for (k, a) in &built {
                t.fine.insert(*k, a.clone());
            }
        }
    });
    for (k, a) in built {
        have.insert(k, a);
    }
    have
}

fn coarse_tiles(keys: &[(i32, i32)]) -> Fx<(i32, i32), Arc<Tile>> {
    let (mut have, gen) = with_tiles(|t| {
        let mut have: Fx<(i32, i32), Arc<Tile>> = Fx::default();
        for k in keys {
            if let Some(a) = t.coarse.get(k) {
                have.insert(*k, a.clone());
            }
        }
        (have, t.gen)
    });
    let missing: Vec<(i32, i32)> = keys.iter().filter(|k| !have.contains_key(k)).copied().collect();
    let built: Vec<((i32, i32), Arc<Tile>)> = missing
        .par_iter()
        .map(|&(i, j)| ((i, j), Arc::new(build_tile(i, j, COARSE, CTILE, 4))))
        .collect();
    with_tiles(|t| {
        if t.gen == gen {
            for (k, a) in &built {
                t.coarse.insert(*k, a.clone());
            }
        }
    });
    for (k, a) in built {
        have.insert(k, a);
    }
    have
}

// --------------------------------------------------------------------- search

#[derive(Copy, Clone, PartialEq)]
struct Open {
    f: f32,
    node: u32,
}
impl Eq for Open {}
impl Ord for Open {
    fn cmp(&self, o: &Self) -> Ordering {
        o.f.partial_cmp(&self.f).unwrap_or(Ordering::Equal)
    }
}
impl PartialOrd for Open {
    fn partial_cmp(&self, o: &Self) -> Option<Ordering> {
        Some(self.cmp(o))
    }
}

const DIRS: [(i32, i32, f32); 8] = [
    (1, 0, 1.0), (-1, 0, 1.0), (0, 1, 1.0), (0, -1, 1.0),
    (1, 1, std::f32::consts::SQRT_2), (1, -1, std::f32::consts::SQRT_2),
    (-1, 1, std::f32::consts::SQRT_2), (-1, -1, std::f32::consts::SQRT_2),
];

/// A* over cells in a set of allowed blocks: `allowed` maps a block (cells
/// `block` to a side) to its slot; `cost` answers a cell's cost. From `a` to
/// `b` (cell coordinates); the cells of the way, or the way to wherever it got
/// nearest `b` if it could not get there.
fn astar(a: (i32, i32), b: (i32, i32), block: i32, allowed: &Fx<(i32, i32), u32>,
        cost: &dyn Fn(i32, i32) -> u8, min_cost: f32, weight: f32, max_nodes: usize)
        -> (Vec<(i32, i32)>, bool) {
    let per = (block * block) as usize;
    let slots = allowed.len();
    let mut g = vec![f32::INFINITY; slots * per];
    let mut parent = vec![u32::MAX; slots * per];
    let idx = |c: (i32, i32)| -> Option<u32> {
        let bk = (c.0.div_euclid(block), c.1.div_euclid(block));
        let s = *allowed.get(&bk)?;
        let lx = c.0.rem_euclid(block);
        let lz = c.1.rem_euclid(block);
        Some(s * per as u32 + (lz * block + lx) as u32)
    };
    let mut cell_of: Vec<(i32, i32)> = vec![(0, 0); slots * per];
    for (bk, s) in allowed {
        for lz in 0..block {
            for lx in 0..block {
                cell_of[*s as usize * per + (lz * block + lx) as usize] =
                    (bk.0 * block + lx, bk.1 * block + lz);
            }
        }
    }
    let h = |c: (i32, i32)| -> f32 {
        let dx = (c.0 - b.0).abs() as f32;
        let dz = (c.1 - b.1).abs() as f32;
        (dx.max(dz) + (std::f32::consts::SQRT_2 - 1.0) * dx.min(dz)) * min_cost * weight
    };
    let (Some(ia), Some(_)) = (idx(a), idx(b)) else { return (Vec::new(), false) };
    let mut open = BinaryHeap::new();
    g[ia as usize] = 0.0;
    open.push(Open { f: h(a), node: ia });
    let mut best = ia;
    let mut best_h = h(a);
    let mut seen = 0usize;
    let mut reached = false;
    while let Some(Open { f, node }) = open.pop() {
        let c = cell_of[node as usize];
        let gc = g[node as usize];
        if f - h(c) > gc + 1e-3 {
            continue; // stale
        }
        if c == b {
            best = node;
            reached = true;
            break;
        }
        let hc = h(c);
        if hc < best_h {
            best_h = hc;
            best = node;
        }
        seen += 1;
        if seen > max_nodes {
            break;
        }
        let here = cost(c.0, c.1).max(1) as f32;
        for &(dx, dz, len) in &DIRS {
            let nc = (c.0 + dx, c.1 + dz);
            let Some(ni) = idx(nc) else { continue };
            let cn = cost(nc.0, nc.1);
            if cn == BLOCKED {
                continue;
            }
            // no cutting a blocked corner
            if dx != 0 && dz != 0 && (cost(c.0 + dx, c.1) == BLOCKED || cost(c.0, c.1 + dz) == BLOCKED) {
                continue;
            }
            let step = len * 0.5 * (here + cn as f32);
            let ng = gc + step;
            if ng < g[ni as usize] {
                g[ni as usize] = ng;
                parent[ni as usize] = node;
                open.push(Open { f: ng + h(nc), node: ni });
            }
        }
    }
    let mut out = Vec::new();
    let mut n = best;
    while n != u32::MAX {
        out.push(cell_of[n as usize]);
        if n == ia {
            break;
        }
        n = parent[n as usize];
    }
    out.reverse();
    (out, reached)
}

/// Every cell a straight line from `a` to `b` crosses (cell coordinates).
fn line_cells(a: (i32, i32), b: (i32, i32), mut f: impl FnMut(i32, i32) -> bool) -> bool {
    let (mut x, mut z) = a;
    let dx = (b.0 - a.0).abs();
    let dz = (b.1 - a.1).abs();
    let sx = if b.0 > a.0 { 1 } else { -1 };
    let sz = if b.1 > a.1 { 1 } else { -1 };
    let mut err = dx - dz;
    loop {
        if !f(x, z) {
            return false;
        }
        if x == b.0 && z == b.1 {
            return true;
        }
        let e2 = 2 * err;
        // both neighbours of a diagonal step, so a line cannot squeeze
        // between two blocked cells that meet at a corner
        if e2 > -dz && e2 < dx {
            if !f(x + sx, z) || !f(x, z + sz) {
                return false;
            }
        }
        if e2 > -dz {
            err -= dz;
            x += sx;
        }
        if e2 < dx {
            err += dx;
            z += sz;
        }
    }
}

/// Pull the string: from each kept point, on to the furthest later point it
/// can see without crossing anything dearer than the way it would skip.
fn smooth(cells: &[(i32, i32)], cost: &dyn Fn(i32, i32) -> u8) -> Vec<(i32, i32)> {
    if cells.len() < 3 {
        return cells.to_vec();
    }
    let mut out = vec![cells[0]];
    let mut i = 0;
    while i < cells.len() - 1 {
        let mut far = i + 1;
        let mut worst = cost(cells[i].0, cells[i].1);
        let lim = (i + 80).min(cells.len() - 1);
        for j in i + 1..=lim {
            worst = worst.max(cost(cells[j].0, cells[j].1));
            let w = worst;
            if line_cells(cells[i], cells[j], |x, z| {
                let c = cost(x, z);
                c != BLOCKED && c <= w
            }) {
                far = j;
            }
        }
        out.push(cells[far]);
        i = far;
    }
    out
}

/// A ground route from (ax, az) to (bx, bz) for `who`. Points in x, z; and
/// whether it reaches the goal (false: as near as it could get).
pub fn ground_route(who: usize, ax: f32, az: f32, bx: f32, bz: f32) -> (Vec<[f32; 2]>, bool) {
    let who = who.min(1);
    // --- coarse: the corridor
    let ca = ((ax / COARSE).floor() as i32, (az / COARSE).floor() as i32);
    let cb = ((bx / COARSE).floor() as i32, (bz / COARSE).floor() as i32);
    let margin = 6 + ((ca.0 - cb.0).abs().max((ca.1 - cb.1).abs()) / 3).min(40);
    let lo = (ca.0.min(cb.0) - margin, ca.1.min(cb.1) - margin);
    let hi = (ca.0.max(cb.0) + margin, ca.1.max(cb.1) + margin);
    let mut ckeys = Vec::new();
    for j in lo.1.div_euclid(CTILE)..=hi.1.div_euclid(CTILE) {
        for i in lo.0.div_euclid(CTILE)..=hi.0.div_euclid(CTILE) {
            ckeys.push((i, j));
        }
    }
    let ctiles = coarse_tiles(&ckeys);
    let ccost = |x: i32, z: i32| -> u8 {
        if x < lo.0 || z < lo.1 || x > hi.0 || z > hi.1 {
            return BLOCKED;
        }
        let k = (x.div_euclid(CTILE), z.div_euclid(CTILE));
        match ctiles.get(&k) {
            Some(t) => t.cost[who][(z.rem_euclid(CTILE) * CTILE + x.rem_euclid(CTILE)) as usize],
            None => BLOCKED,
        }
    };
    // the coarse search's blocks are 8 coarse cells across
    let mut callowed: Fx<(i32, i32), u32> = Fx::default();
    for j in lo.1.div_euclid(8)..=hi.1.div_euclid(8) {
        for i in lo.0.div_euclid(8)..=hi.0.div_euclid(8) {
            let n = callowed.len() as u32;
            callowed.insert((i, j), n);
        }
    }
    let road_min: f32 = if who == WHEELS { 4.0 } else { 8.0 };
    // the start and the end are let in whatever their cell is
    let ccost2 = |x: i32, z: i32| -> u8 {
        if (x, z) == ca || (x, z) == cb { ccost(x, z).max(10) } else { ccost(x, z) }
    };
    let (coarse, _) = astar(ca, cb, 8, &callowed, &ccost2, road_min, 1.0, 400_000);
    // --- fine: inside the corridor round it, grown until it is found
    let fa = ((ax / FINE).floor() as i32, (az / FINE).floor() as i32);
    let fb = ((bx / FINE).floor() as i32, (bz / FINE).floor() as i32);
    let mut result: (Vec<(i32, i32)>, bool) = (Vec::new(), false);
    let mut fcost_keep: Option<Fx<(i32, i32), Arc<Tile>>> = None;
    for grow in [2i32, 5] {
        let mut allowed: Fx<(i32, i32), u32> = Fx::default();
        let add = |c: (i32, i32), allowed: &mut Fx<(i32, i32), u32>| {
            for dj in -grow..=grow {
                for di in -grow..=grow {
                    let k = (c.0 + di, c.1 + dj);
                    if !allowed.contains_key(&k) {
                        let n = allowed.len() as u32;
                        allowed.insert(k, n);
                    }
                }
            }
        };
        if coarse.is_empty() {
            add(ca, &mut allowed);
            add(cb, &mut allowed);
        }
        for c in &coarse {
            add(*c, &mut allowed);
        }
        // the start and goal blocks are always in
        add((fa.0.div_euclid(SUB), fa.1.div_euclid(SUB)), &mut allowed);
        add((fb.0.div_euclid(SUB), fb.1.div_euclid(SUB)), &mut allowed);
        let mut tkeys: Vec<(i32, i32)> = allowed
            .keys()
            .map(|k| ((k.0 * SUB).div_euclid(TILE), (k.1 * SUB).div_euclid(TILE)))
            .collect();
        tkeys.sort();
        tkeys.dedup();
        let tiles = fine_tiles(&tkeys);
        let fcost = |x: i32, z: i32| -> u8 {
            let k = (x.div_euclid(TILE), z.div_euclid(TILE));
            match tiles.get(&k) {
                Some(t) => {
                    let c = t.cost[who][(z.rem_euclid(TILE) * TILE + x.rem_euclid(TILE)) as usize];
                    // wherever he is standing, and where he is going, he can be
                    if c == BLOCKED && ((x, z) == fa || (x, z) == fb) { OPEN } else { c }
                }
                None => BLOCKED,
            }
        };
        let r = astar(fa, fb, SUB, &allowed, &fcost, road_min, 1.15, 2_500_000);
        let done = r.1;
        result = (smooth(&r.0, &fcost), r.1);
        fcost_keep = Some(tiles);
        if done {
            break;
        }
    }
    let _ = fcost_keep;
    let pts = result
        .0
        .iter()
        .map(|c| [(c.0 as f32 + 0.5) * FINE, (c.1 as f32 + 0.5) * FINE])
        .collect();
    (pts, result.1)
}

/// An air route: round the threat circles (x, z, radius each) on a coarse
/// grid, then a height for each point that keeps `agl` over the ground ahead
/// of it and climbs no steeper than `climb` (rise over run) to do it.
pub fn air_route(ax: f32, az: f32, bx: f32, bz: f32, agl: f32, climb: f32,
        threats: &[f32]) -> Vec<[f32; 3]> {
    let g = Ground::land();
    const AC: f32 = 400.0;
    let ca = ((ax / AC).floor() as i32, (az / AC).floor() as i32);
    let cb = ((bx / AC).floor() as i32, (bz / AC).floor() as i32);
    let m = 12;
    let lo = (ca.0.min(cb.0) - m, ca.1.min(cb.1) - m);
    let hi = (ca.0.max(cb.0) + m, ca.1.max(cb.1) + m);
    let w = (hi.0 - lo.0 + 1) as usize;
    let hgt = (hi.1 - lo.1 + 1) as usize;
    // ground under each cell, and the cost of flying over it: dear in a
    // threat's reach (and dearer the deeper in), a little dearer over high
    // ground, which puts the route down the valleys where it can
    let cells: Vec<(f32, u8)> = (0..w * hgt).into_par_iter().map(|k| {
        let x = (lo.0 + (k % w) as i32) as f32 * AC + AC * 0.5;
        let z = (lo.1 + (k / w) as i32) as f32 * AC + AC * 0.5;
        let gy = g.world_y(x, z).max(g.sea(x, z));
        let mut c = 10.0f32;
        for t in threats.chunks_exact(3) {
            let d = ((x - t[0]).powi(2) + (z - t[1]).powi(2)).sqrt();
            if d < t[2] {
                c += 120.0 * (1.0 - d / t[2]) + 40.0;
            }
        }
        (gy, c.min(255.0) as u8)
    }).collect();
    let gmin = cells.iter().map(|c| c.0).fold(f32::INFINITY, f32::min);
    let cost_of: Vec<u8> = cells.iter().map(|c| {
        let lift = ((c.0 - gmin) / 300.0).clamp(0.0, 6.0);
        (c.1 as f32 + lift).min(255.0) as u8
    }).collect();
    let cost = |x: i32, z: i32| -> u8 {
        if x < lo.0 || z < lo.1 || x > hi.0 || z > hi.1 {
            return BLOCKED;
        }
        cost_of[((z - lo.1) as usize) * w + (x - lo.0) as usize]
    };
    let mut allowed: Fx<(i32, i32), u32> = Fx::default();
    for j in lo.1.div_euclid(8)..=hi.1.div_euclid(8) {
        for i in lo.0.div_euclid(8)..=hi.0.div_euclid(8) {
            let n = allowed.len() as u32;
            allowed.insert((i, j), n);
        }
    }
    let (path, _) = astar(ca, cb, 8, &allowed, &cost, 10.0, 1.0, 600_000);
    let path = smooth(&path, &cost);
    let mut flat: Vec<[f32; 2]> = vec![[ax, az]];
    for c in path.iter().skip(1) {
        flat.push([(c.0 as f32 + 0.5) * AC, (c.1 as f32 + 0.5) * AC]);
    }
    if flat.len() > 1 {
        flat.pop();
    }
    flat.push([bx, bz]);
    // resample every 250 m and lay the height profile along it
    let step = 250.0f32;
    let mut pts: Vec<[f32; 2]> = Vec::new();
    for s in 0..flat.len() - 1 {
        let (p, q) = (flat[s], flat[s + 1]);
        let len = ((q[0] - p[0]).powi(2) + (q[1] - p[1]).powi(2)).sqrt();
        let n = (len / step).ceil().max(1.0) as usize;
        for k in 0..n {
            let t = k as f32 / n as f32;
            pts.push([p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t]);
        }
    }
    pts.push(flat[flat.len() - 1]);
    // the highest ground within 300 m either side of the track at each point
    let floor: Vec<f32> = pts.par_iter().enumerate().map(|(k, p)| {
        let nb = if k + 1 < pts.len() { pts[k + 1] } else { *p };
        let (dx, dz) = (nb[0] - p[0], nb[1] - p[1]);
        let l = (dx * dx + dz * dz).sqrt().max(1e-3);
        let (sx, sz) = (-dz / l, dx / l);
        let mut top = f32::NEG_INFINITY;
        for off in [-300.0f32, -150.0, 0.0, 150.0, 300.0] {
            for a in [0.0f32, 0.5] {
                let x = p[0] + sx * off + dx * a;
                let z = p[1] + sz * off + dz * a;
                top = top.max(g.world_y(x, z).max(g.sea(x, z)));
            }
        }
        top + agl
    }).collect();
    let mut alt = floor.clone();
    // climb no steeper than `climb`: back from each ridge, so the climb
    // starts before it; and down no steeper either, after it
    for k in (0..alt.len().saturating_sub(1)).rev() {
        alt[k] = alt[k].max(alt[k + 1] - climb * step);
    }
    for k in 1..alt.len() {
        alt[k] = alt[k].max(alt[k - 1] - climb * step);
    }
    pts.iter().zip(alt).map(|(p, y)| [p[0], y, p[1]]).collect()
}

// ------------------------------------------------------------- the job queue

pub struct Done {
    pub id: i64,
    pub pts: Vec<[f32; 3]>,
    pub reached: bool,
    pub ms: f32,
}

static DONE: Mutex<Vec<Done>> = Mutex::new(Vec::new());

/// Find a ground route on the pool; collected later with `take`.
pub fn request_ground(id: i64, who: usize, ax: f32, az: f32, bx: f32, bz: f32) {
    rayon::spawn(move || {
        let t0 = std::time::Instant::now();
        let (pts, reached) = ground_route(who, ax, az, bx, bz);
        let g = Ground::now();
        let pts3 = pts.iter().map(|p| [p[0], g.world_y(p[0], p[1]), p[1]]).collect();
        DONE.lock().unwrap().push(Done { id, pts: pts3, reached,
            ms: t0.elapsed().as_secs_f32() * 1000.0 });
    });
}

pub fn request_air(id: i64, ax: f32, az: f32, bx: f32, bz: f32, agl: f32, climb: f32,
        threats: Vec<f32>) {
    rayon::spawn(move || {
        let t0 = std::time::Instant::now();
        let pts = air_route(ax, az, bx, bz, agl, climb, &threats);
        DONE.lock().unwrap().push(Done { id, pts, reached: true,
            ms: t0.elapsed().as_secs_f32() * 1000.0 });
    });
}

pub fn take() -> Vec<Done> {
    std::mem::take(&mut *DONE.lock().unwrap())
}
