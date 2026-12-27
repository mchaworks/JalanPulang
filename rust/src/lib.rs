// Hitungan tanah dan jalan. Harus sama persis dengan scripts/terrain_math.gd:
// ubah satu, ubah dua-duanya, lalu jalankan tes/rust.gd.
use godot::prelude::*;
use std::collections::HashMap;
use std::f64::consts::PI;

struct JpExtension;

#[gdextension]
unsafe impl ExtensionLibrary for JpExtension {}

const LAKE: (f32, f32) = (-170.0, 90.0);
const SPOKES: [f64; 4] = [0.45, 1.75, 3.45, 5.15];
const HILLS: [(f32, f32, f64, f64); 3] =
    [(-470.0, -120.0, 60.0, 150.0), (-420.0, 330.0, 45.0, 130.0), (330.0, -330.0, 35.0, 120.0)];
// x, z, tinggi, radius datar, radius lereng
const ZONES: [(f32, f32, f64, f64, f64); 4] = [
    (100.0, -200.0, 52.0, 22.0, 150.0),
    (60.0, 360.0, 21.0, 18.0, 100.0),
    (-230.0, -230.0, 8.0, 16.0, 55.0),
    (230.0, 230.0, 4.0, 80.0, 150.0),
];

struct Seg {
    a: Vector2,
    b: Vector2,
    ha: f64,
    hb: f64,
}

fn lerp(a: f64, b: f64, t: f64) -> f64 { a + (b - a) * t }
fn smooth(from: f64, to: f64, x: f64) -> f64 {
    let s = ((x - from) / (to - from)).clamp(0.0, 1.0);
    s * s * (3.0 - 2.0 * s)
}
fn wrap_pi(v: f64) -> f64 { v - 2.0 * PI * ((v + PI) / (2.0 * PI)).floor() }
fn hash2(a: f64, b: f64) -> f64 {
    let v = (a * 127.1 + b * 311.7).sin() * 43758.5453;
    v - v.floor()
}
fn noise(x: f64, z: f64) -> f64 {
    let (i, j) = (x.floor(), z.floor());
    let (u, v) = (smooth(0.0, 1.0, x - i), smooth(0.0, 1.0, z - j));
    lerp(
        lerp(hash2(i, j), hash2(i + 1.0, j), u),
        lerp(hash2(i, j + 1.0), hash2(i + 1.0, j + 1.0), u),
        v,
    )
}
fn rr(a: f64) -> f64 { 600.0 + 140.0 * (3.0 * a).sin() + 60.0 * (5.0 * a).sin() }
fn r2(a: f64) -> f64 { 920.0 + 40.0 * (4.0 * a + 1.0).sin() }
fn ry(a: f64) -> f64 { 4.0 * (2.0 * a).sin() + 3.0 }
fn lake_d(p: Vector2) -> f64 {
    let qx = (p.x - LAKE.0) as f64;
    let qz = (p.y - LAKE.1) as f64;
    Vector2::new((qx / 2.2) as f32, (qz / 3.6) as f32).length() as f64
}
fn closest(p: Vector2, a: Vector2, b: Vector2) -> Vector2 {
    let d = b - a;
    let l = d.x * d.x + d.y * d.y;
    if l < 1e-20 {
        return a;
    }
    let t = (((p.x - a.x) * d.x + (p.y - a.y) * d.y) / l).clamp(0.0, 1.0);
    Vector2::new(a.x + d.x * t, a.y + d.y * t)
}

#[derive(GodotClass)]
#[class(init, base=RefCounted)]
struct JpTerrain {
    grid: HashMap<(i32, i32), Vec<Seg>>,
}

impl JpTerrain {
    fn road(&self, x: f64, z: f64) -> (f64, f64) {
        let p = Vector2::new(x as f32, z as f32);
        let r = p.length() as f64;
        let a = z.atan2(x);
        let (inner, outer) = (rr(a), r2(a));
        let (mut k1, mut k2) = (0.0, 0.0);
        if r >= 300.0 {
            k1 = (420.0 * (3.0 * a).cos() + 300.0 * (5.0 * a).cos()) / r;
            k2 = 160.0 * (4.0 * a + 1.0).cos() / r;
        }
        let mut d = ((r - inner).abs() / (1.0 + k1 * k1).sqrt())
            .min((r - outer).abs() / (1.0 + k2 * k2).sqrt());
        if r > inner && r < outer {
            for s in SPOKES {
                d = d.min(wrap_pi(a - s).abs() * r);
            }
        }
        let mut h = ry(a);
        let dl = (lake_d(p) - 82.0).abs() * 2.4;
        if dl < d {
            d = dl;
            h = 1.2;
        }
        let (main_d, main_h) = (d, h);
        let key = ((x / 64.0).floor() as i32, (z / 64.0).floor() as i32);
        if let Some(list) = self.grid.get(&key) {
            for s in list {
                let q = closest(p, s.a, s.b);
                let bd = p.distance_to(q) as f64;
                if bd < d {
                    d = bd;
                    let t = q.distance_to(s.a) as f64 / (s.a.distance_to(s.b) as f64).max(0.01);
                    h = lerp(main_h, lerp(s.ha, s.hb, t), smooth(6.0, 70.0, main_d));
                }
            }
        }
        (d, h)
    }

    fn raw(&self, x: f64, z: f64) -> f64 {
        let p = Vector2::new(x as f32, z as f32);
        let r = p.length() as f64;
        let a = z.atan2(x);
        let mut h = noise(x / 130.0, z / 130.0) * 3.0 + noise(x / 23.0, z / 23.0) * 0.6 - 0.5
            + smooth(1040.0, 1330.0, r) * (130.0 + noise(x / 170.0, z / 170.0) * 260.0);
        let ld = lake_d(p);
        h = lerp(0.8, h, smooth(90.0, 180.0, ld));
        for (hx, hz, high, rad) in HILLS {
            let d = p.distance_to(Vector2::new(hx, hz)) as f64;
            h += high * (1.0 - smooth(0.15, 1.0, d / rad)) * (0.8 + noise(x / 40.0, z / 40.0) * 0.4);
        }
        for (zx, zz, high, r0, r1) in ZONES {
            h = lerp(high, h, smooth(r0, r1, p.distance_to(Vector2::new(zx, zz)) as f64));
        }
        let road = self.road(x, z);
        // road_info di GDScript mengembalikan Vector2 (32 bit)
        let (road_d, road_h) = (road.0 as f32 as f64, road.1 as f32 as f64);
        h = lerp(road_h, h, smooth(18.0, 75.0, road_d));
        let qx = (p.x - LAKE.0) as f64;
        let qz = (p.y - LAKE.1) as f64;
        let west = smooth(0.7, 0.95, -((qz / 3.6).atan2(qx / 2.2)).cos());
        h += 18.0 * west * smooth(88.0, 100.0, ld) * (1.0 - smooth(112.0, 145.0, ld))
            * smooth(10.0, 22.0, road_d);
        let river = wrap_pi(a - 2.2).abs() * r;
        let bank = smooth(10.0, 22.0, river).max(smooth(60.0, 95.0, (r - rr(a)).abs()));
        h = lerp(ry(a) - 5.0, h, bank);
        let t = ((z - LAKE.1 as f64) / 3.6).atan2((x - LAKE.0 as f64) / 2.2);
        let w = 6.0 * (3.0 * t).sin() + 4.0 * (7.0 * t + 1.0).sin() + 2.5 * (13.0 * t + 2.0).sin();
        let eff = ld + lerp(w, -4.0, 1.0 - smooth(0.15, 0.4, t.abs()));
        let flat = 1.0 - smooth(0.15, 0.3, t.abs());
        h = lerp(h, 1.2, flat * (1.0 - smooth(82.0, 95.0, eff)));
        h = lerp(-4.0, h, smooth(lerp(38.0, 46.0, flat), lerp(70.0, 60.0, flat), eff));
        let sea = 1.0 - smooth(0.35, 0.5, wrap_pi(a - 5.15).abs());
        if sea > 0.0 {
            let edge = r - r2(a);
            h = lerp(h, -14.0 + 1.3, smooth(10.0, 48.0, edge) * sea);
            h = lerp(h, -14.0 - 6.0, smooth(85.0, 120.0, edge) * sea);
        }
        h
    }
}

// Warna "rrggbb" seperti Color("...") di GDScript
fn hex(v: u32) -> Color {
    let c = |shift: u32| ((v >> shift) & 0xff) as f32 / 255.0;
    Color::from_rgb(c(16), c(8), c(0))
}
fn mix(a: Color, b: Color, t: f64) -> Color {
    let t = t as f32;
    let f = |x: f32, y: f32| x + (y - x) * t;
    Color::from_rgba(f(a.r, b.r), f(a.g, b.g), f(a.b, b.b), f(a.a, b.a))
}
fn darken(c: Color, amount: f64) -> Color {
    let k = 1.0 - amount as f32;
    Color::from_rgba(c.r * k, c.g * k, c.b * k, c.a)
}
fn forest(x: f64, z: f64) -> bool {
    let p = Vector2::new(x as f32, z as f32);
    if (p.distance_to(Vector2::new(230.0, 230.0)) as f64) < 140.0 {
        return false;
    }
    (x < -40.0 && z < 0.0)
        || (p.distance_to(Vector2::new(-230.0, -230.0)) as f64) < 130.0
        || noise(x / 90.0 + 7.0, z / 90.0) > 0.72
}

impl JpTerrain {
    // Sama dengan warna per titik di chunk_arrays (world.gd). road_d cukup dihitung sekali.
    fn color(&self, x: f64, z: f64, y: f64, ny: f64, road_d: f64) -> Color {
        let p = Vector2::new(x as f32, z as f32);
        let mut c = hex(if y > 140.0 {
            0x5d7370
        } else if y > 65.0 {
            0x49664a
        } else if forest(x, z) {
            0x4c6136
        } else {
            0x71893c
        });
        if y < 65.0 && ny < 0.86 {
            c = mix(c, hex(0x72543d), ((0.86 - ny) * 5.0).clamp(0.0, 0.85));
        } else if y < 65.0 && noise(x / 55.0 + 3.0, z / 55.0) > 0.66 {
            c = mix(c, hex(0xb4a16b), 0.5);
        }
        if y < 65.0 && road_d < 11.0 {
            c = mix(c, hex(0x8a7350), 0.55);
        } else if y < 65.0 && (p.distance_to(Vector2::new(230.0, 230.0)) as f64) < 140.0 {
            c = hex(0x8ba63a);
        } else if y < 65.0 && !forest(x, z) && noise(x / 120.0 + 9.0, z / 120.0 + 4.0) > 0.55 {
            c = mix(c, hex(0x7f9a3c), 0.7);
        }
        if y < 2.0 && lake_d(p) < 80.0 {
            c = if y > -0.5 {
                hex(0x5f7a36)
            } else if y > -1.2 {
                hex(0x6e5638)
            } else if y > -1.8 {
                mix(hex(0xb4a16b), hex(0x5f7a36), smooth(0.55, 0.35, noise(x / 18.0, z / 18.0)))
            } else if y > -2.4 {
                hex(0x7d6c48)
            } else {
                hex(0x514438)
            };
        }
        let coast = 1.0 - smooth(0.35, 0.5, wrap_pi(z.atan2(x) - 5.15).abs());
        if coast > 0.3 && p.length() as f64 > r2(z.atan2(x)) + 20.0 {
            c = hex(0xe8d5a4);
        }
        darken(c, noise(x / 11.0, z / 11.0) * 0.16)
    }
}

#[godot_api]
impl JpTerrain {
    #[func]
    fn add_segment(&mut self, cell: Vector2i, a: Vector2, b: Vector2, ha: f64, hb: f64) {
        self.grid.entry((cell.x, cell.y)).or_default().push(Seg { a, b, ha, hb });
    }

    #[func]
    fn road_info(&self, x: f64, z: f64) -> Vector2 {
        let (d, h) = self.road(x, z);
        Vector2::new(d as f32, h as f32)
    }

    #[func]
    fn hgt_raw(&self, x: f64, z: f64) -> f64 {
        self.raw(x, z)
    }

    // 33 x 33 titik untuk satu petak tanah, sekali panggil
    #[func]
    fn chunk_heights(&self, x0: f64, z0: f64) -> PackedFloat32Array {
        let mut out = Vec::with_capacity(33 * 33);
        for i in 0..33 {
            for j in 0..33 {
                out.push(self.raw(x0 + (i - 1) as f64 * 7.5, z0 + (j - 1) as f64 * 7.5) as f32);
            }
        }
        PackedFloat32Array::from(out.as_slice())
    }

    // Mesh satu petak: [titik, normal, warna, indeks]. s = 1 dekat, 2 jauh.
    #[func]
    fn chunk_arrays(&self, h: PackedFloat32Array, x0: f64, z0: f64, s: i64, drop: f64) -> VarArray {
        let h = h.as_slice();
        let s = s as usize;
        let n = 30 / s + 1;
        let total = n * n + 8 * (n - 1);
        let mut v: Vec<Vector3> = Vec::with_capacity(total);
        let mut nm: Vec<Vector3> = Vec::with_capacity(total);
        let mut col: Vec<Color> = Vec::with_capacity(total);
        let mut idx: Vec<i32> = Vec::with_capacity((n - 1) * (n - 1) * 6 + 24 * (n - 1));
        for i in 0..n {
            for j in 0..n {
                let (gi, gj) = (i * s + 1, j * s + 1);
                let x = x0 + (i * s) as f64 * 7.5;
                let z = z0 + (j * s) as f64 * 7.5;
                let at = |a: usize, b: usize| h[a * 33 + b] as f64;
                let mut y = at(gi, gj);
                let normal = Vector3::new(
                    (at(gi - 1, gj) - at(gi + 1, gj)) as f32,
                    15.0,
                    (at(gi, gj - 1) - at(gi, gj + 1)) as f32,
                )
                .normalized();
                let road_d = self.road(x, z).0 as f32 as f64;
                let c = self.color(x, z, y, normal.y as f64, road_d);
                if s == 1 && road_d < 12.0 {
                    y -= 0.12;
                }
                if s > 1 && road_d < 22.0 {
                    y -= 1.0;
                }
                v.push(Vector3::new(x as f32, y as f32, z as f32));
                nm.push(normal);
                col.push(c);
            }
        }
        for i in 0..n - 1 {
            for j in 0..n - 1 {
                let a = (i * n + j) as i32;
                let b = a + n as i32;
                idx.extend_from_slice(&[a, b, a + 1, b, b + 1, a + 1]);
            }
        }
        // rok tepi menutup celah antar tingkat detail
        for e in 0..4 {
            for k in 0..n - 1 {
                let p = match e {
                    0 => k,
                    1 => (n - 1) * n + k,
                    2 => k * n,
                    _ => k * n + n - 1,
                };
                let q = p + if e < 2 { 1 } else { n };
                let base = v.len() as i32;
                for o in [p, q] {
                    let low = Vector3::new(v[o].x, v[o].y - drop as f32, v[o].z);
                    v.push(low);
                    nm.push(nm[o]);
                    col.push(col[o]);
                }
                let (p, q) = (p as i32, q as i32);
                idx.extend_from_slice(&[p, q, base, q, base + 1, base]);
            }
        }
        varray![
            &PackedVector3Array::from(v.as_slice()),
            &PackedVector3Array::from(nm.as_slice()),
            &PackedColorArray::from(col.as_slice()),
            &PackedInt32Array::from(idx.as_slice())
        ]
    }
}
