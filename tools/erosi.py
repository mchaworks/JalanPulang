#!/usr/bin/env python3
"""Erosi hidraulik (simulasi tetes air) di atas peta yang sudah ada.
Hasilnya selisih tinggi (cm, int16) di grid mesh 7,5 m: data/erosi.bin.
Urutan: bentuk gunung (punggungan bercabang), erosi air skala besar lalu halus, longsoran,
terakhir dibatasi menurut jarak ke jalan (tools/jalan.txt) supaya aspal dan lerengnya tetap mulus.
Butuh numpy dan scipy.
Pakai: python3 tools/erosi.py [pratinjau.png]"""
import sys
import numpy as np
from scipy import ndimage

STEP, X0, NX, NZ = 7.5, -1350.0, 361, 481
TAU = 2*np.pi
LAKE = (-170.0, 90.0)


def ss(a, b, x):
    s = np.clip((x-a)/(b-a), 0, 1)
    return s*s*(3-2*s)


def lerp(a, b, t):
    return a+(b-a)*t


def hsh(a, b):
    v = np.sin(a*127.1+b*311.7)*43758.5453
    return v-np.floor(v)


def noise(x, z):
    i, j = np.floor(x), np.floor(z)
    u, v = ss(0, 1, x-i), ss(0, 1, z-j)
    return lerp(lerp(hsh(i, j), hsh(i+1, j), u), lerp(hsh(i, j+1), hsh(i+1, j+1), u), v)


def wrap(a):
    return a-TAU*np.floor((a+np.pi)/TAU)


x, z = np.meshgrid(X0+np.arange(NX)*STEP, X0+np.arange(NZ)*STEP, indexing="ij")
r, a = np.hypot(x, z), np.arctan2(z, x)
rr = 600+140*np.sin(3*a)+60*np.sin(5*a)
r2 = 920+40*np.sin(4*a+1)
ry = 4*np.sin(2*a)+3
ld = np.hypot((x-LAKE[0])/2.2, (z-LAKE[1])/3.6)
river = np.abs(wrap(a-2.2))*r
coast = 1-ss(0.35, 0.5, np.abs(wrap(a-5.15)))
ZONES = [(100, -200, 52, 22, 150), (60, 360, 21, 18, 100), (-230, -230, 8, 16, 55), (230, 230, 4, 80, 150)]


def road():  # jalan lingkar saja; cukup untuk bentuk dasar
    k1 = np.where(r < 300, 0, (420*np.cos(3*a)+300*np.cos(5*a))/np.maximum(r, 1))
    k2 = np.where(r < 300, 0, 160*np.cos(4*a+1)/np.maximum(r, 1))
    d = np.minimum(np.abs(r-rr)/np.sqrt(1+k1*k1), np.abs(r-r2)/np.sqrt(1+k2*k2))
    for s in (0.45, 1.75, 3.45, 5.15):
        d = np.where((r > rr) & (r < r2), np.minimum(d, np.abs(wrap(a-s))*r), d)
    dl = np.abs(ld-82)*2.4
    return np.minimum(d, dl), np.where(dl < d, 1.2, ry)


def core():
    h = noise(x/130, z/130)*3+noise(x/23, z/23)*0.6-0.5+ss(1040, 1330, r)*(130+noise(x/170, z/170)*260)
    h = lerp(0.8, h, ss(90, 180, ld))
    for hx, hz, high, rad in [(-470, -120, 60, 150), (-420, 330, 45, 130), (330, -330, 35, 120)]:
        h += high*(1-ss(0.15, 1, np.hypot(x-hx, z-hz)/rad))*(0.8+noise(x/40, z/40)*0.4)
    for zx, zz, high, r0, r1 in ZONES:
        h = lerp(high, h, ss(r0, r1, np.hypot(x-zx, z-zz)))
    rd, rh = road()
    h = lerp(rh, h, ss(18, 75, rd))
    west = ss(0.7, 0.95, -np.cos(np.arctan2((z-LAKE[1])/3.6, (x-LAKE[0])/2.2)))
    h += 18*west*ss(88, 100, ld)*(1-ss(112, 145, ld))*ss(10, 22, rd)
    bank = np.maximum(ss(10, 22, river), ss(60, 95, np.abs(r-rr)))
    h = lerp(ry-5, h, bank)
    t = np.arctan2((z-LAKE[1])/3.6, (x-LAKE[0])/2.2)
    w = 6*np.sin(3*t)+4*np.sin(7*t+1)+2.5*np.sin(13*t+2)
    eff = ld+lerp(w, -4, 1-ss(0.15, 0.4, np.abs(t)))
    flat = 1-ss(0.15, 0.3, np.abs(t))
    h = lerp(h, 1.2, flat*(1-ss(82, 95, eff)))
    h = lerp(-4, h, ss(lerp(38, 46, flat), lerp(70, 60, flat), eff))
    edge = r-r2
    h = lerp(h, -12.7, ss(10, 48, edge)*coast)
    return lerp(h, -20.0, ss(85, 120, edge)*coast)


# Ranah Minang (scripts/world/sumbar.gd)
TOP = 90.0
LAKES = [((-190, 2040), 120.0, 86.0), ((190, 2090), 95.0, 74.0)]
rz = 1700+55*np.sin(x/95)+22*np.sin(x/37)
canyon = (1-ss(38, 72, np.abs(z-rz)))*(1-ss(40, 130, x))


def lake_sumbar(n):
    (cx, cz), rad, _ = LAKES[n]
    ang = np.arctan2(z-cz, x-cx)
    warp = 1+0.07*np.sin(3*ang+n*2)+0.035*np.sin(5*ang+1.3+n)+0.02*np.sin(9*ang)
    return np.hypot(x-cx, z-cz)/warp


def sumbar(base):
    h = TOP+noise(x/140, z/140)*16+noise(x/31, z/31)*2-9
    h += ss(330, 500, np.abs(x))*(50+noise(x/90, z/90)*60)
    floor = 12-3*(1-ss(5, 11, np.abs(z-rz)))
    h = lerp(h, floor+noise(x/7, z/19)*np.where(canyon < 0.97, 9, 0.4), canyon)
    for n, (_, rad, water) in enumerate(LAKES):
        h = lerp(water-9, h, ss(rad*0.7, rad*1.25, lake_sumbar(n)))
    h = lerp(base, h, ss(960, 1150, z)*(1-ss(430, 520, np.abs(x))))
    pad = 1-ss(16, 32, np.hypot(x-105, z-1900))
    pad = np.maximum(pad, 1-ss(58, 76, np.hypot(x+85, z-1526)))
    h = lerp(h, TOP, pad)
    return np.where((z > 960) & (np.abs(x) < 520), h, base)


def mask():  # 0 = tidak boleh berubah: air, lantai datar, pantai, tepi peta
    m = ss(92, 125, ld)
    m *= 1-coast*ss(-30, 0, r-r2)
    m *= 1-(1-ss(25, 55, river))*(1-ss(80, 120, np.abs(r-rr)))
    for zx, zz, _, r0, _ in ZONES:
        m *= ss(r0+5, r0+40, np.hypot(x-zx, z-zz))
    for n, (_, rad, _) in enumerate(LAKES):
        m *= ss(rad*1.25, rad*1.55, lake_sumbar(n))
    m *= ss(34, 50, np.abs(z-rz))+ss(40, 130, x)*(1-ss(34, 50, np.abs(z-rz)))  # dasar ngarai
    m *= ss(30, 55, np.hypot(x-105, z-1900))*ss(70, 100, np.hypot(x+85, z-1526))
    edge = np.minimum(np.minimum(x-X0, X0+(NX-1)*STEP-x), np.minimum(z-X0, X0+(NZ-1)*STEP-z))
    return m*ss(0, 45, edge)


def erode(h0, step=STEP, batches=900, n=300, life=48, seed=11):
    NX, NZ = h0.shape
    rng = np.random.default_rng(seed)
    h = h0/step  # satuan sel supaya kemiringan tanpa dimensi
    h = h.ravel().copy()
    gx, gz = np.gradient(h0/step)
    w = (np.minimum(np.hypot(gx, gz), 1.5)+0.01)[:-1, :-1].ravel()
    w /= w.sum()  # tetes lebih banyak di lereng
    brush = [(i, j, 1.6-np.hypot(i, j)) for i in range(-1, 2) for j in range(-1, 2) if np.hypot(i, j) < 1.6]
    total = sum(b[2] for b in brush)
    for _ in range(batches):
        c = rng.choice(w.size, n, p=w)
        px = c//(NZ-1)+rng.random(n)
        pz = c % (NZ-1)+rng.random(n)
        dx, dz = np.zeros(n), np.zeros(n)
        speed, water, sed = np.ones(n), np.ones(n), np.zeros(n)
        for _ in range(life):
            i, j = px.astype(int), pz.astype(int)
            u, v = px-i, pz-j
            k = i*NZ+j
            a00, a10, a01, a11 = h[k], h[k+NZ], h[k+1], h[k+NZ+1]
            old = a00*(1-u)*(1-v)+a10*u*(1-v)+a01*(1-u)*v+a11*u*v
            sx = (a10-a00)*(1-v)+(a11-a01)*v
            sz = (a01-a00)*(1-u)+(a11-a10)*u
            dx, dz = dx*0.35-sx*0.65, dz*0.35-sz*0.65
            norm = np.hypot(dx, dz)
            moving = norm > 1e-9
            dx = np.where(moving, dx/np.maximum(norm, 1e-9), 0)
            dz = np.where(moving, dz/np.maximum(norm, 1e-9), 0)
            qx, qz = px+dx, pz+dz
            live = moving & (qx >= 2) & (qz >= 2) & (qx < NX-3) & (qz < NZ-3) & (water > 0.05)
            qx, qz = np.where(live, qx, px), np.where(live, qz, pz)
            qi, qj = qx.astype(int), qz.astype(int)
            qu, qv = qx-qi, qz-qj
            q = qi*NZ+qj
            new = h[q]*(1-qu)*(1-qv)+h[q+NZ]*qu*(1-qv)+h[q+1]*(1-qu)*qv+h[q+NZ+1]*qu*qv
            dh = new-old
            cap = np.clip(-dh, 0.01, 0.5)*np.minimum(speed, 2.0)*water*1.6
            drop = np.where(dh > 0, np.minimum(dh, sed), np.maximum(sed-cap, 0)*0.12)
            drop = np.where(live, drop, 0)
            take = np.where(live & (dh <= 0) & (sed < cap), np.minimum(np.minimum((cap-sed)*0.15, -dh), 0.04), 0)
            for off, wt in ((0, (1-u)*(1-v)), (NZ, u*(1-v)), (1, (1-u)*v), (NZ+1, u*v)):
                np.add.at(h, k+off, drop*wt)
            for bi, bj, bw in brush:
                np.add.at(h, np.clip(i+bi, 0, NX-1)*NZ+np.clip(j+bj, 0, NZ-1), -take*bw/total)
            sed = sed-drop+take
            speed = np.sqrt(np.maximum(speed*speed-dh*4.0, 0))
            water = np.where(live, water*0.975, 0)
            px, pz = qx, qz
    return h.reshape(NX, NZ)*step


def blur(d):
    p = np.pad(d, 1, mode="edge")
    p = (p[:-2]+2*p[1:-1]+p[2:])/4
    return (p[:, :-2]+2*p[:, 1:-1]+p[:, 2:])/4


def fbm_ridge(px, pz, wave=300.0, octaves=4):
    """Noise punggungan: 0 di dasar lembah, 1 di garis puncak; cabang kecil hanya tumbuh di punggungan."""
    total, amp, norm, gate = 0.0, 1.0, 0.0, 1.0
    for o in range(octaves):
        c, sn = np.cos(o*1.9+0.5), np.sin(o*1.9+0.5)  # tiap oktaf diputar: tidak kotak-kotak
        n = noise((px*c-pz*sn)/wave+o*17.3, (px*sn+pz*c)/wave+o*5.1)
        v = (1-np.abs(2*n-1))**2
        total = total+v*amp*gate
        norm += amp
        gate = np.clip(v*1.8, 0, 1)
        amp *= 0.5
        wave *= 0.5
    return total/norm


def bentuk(h):
    """Ganti gumpalan membulat di daerah pegunungan dengan puncak, punggungan, dan lembah."""
    north = ss(930, 1010, z)*(1-ss(430, 520, np.abs(x)))
    w = ss(1040, 1260, r)*(1-north)+ss(340, 520, np.abs(x))*ss(960, 1150, z)*north
    wx = x+(noise(x/210+3, z/210)-0.5)*170  # domain warp: punggungan berkelok
    wz = z+(noise(x/210, z/210+8)-0.5)*170
    ridge = fbm_ridge(wx, wz)
    massif = noise(x/520+11, z/520+2)  # ada puncak utama dan pelana, tidak sama tinggi
    halus = ndimage.gaussian_filter(h, 9)
    h = lerp(h, halus, 0.7*w)+w*(ridge-0.38)*(70+110*massif)
    for hx, hz, high, rad in [(-470, -120, 60, 150), (-420, 330, 45, 130), (330, -330, 35, 120)]:
        d = np.hypot(wx-hx, wz-hz)/rad
        h += (1-ss(0.2, 1.1, d))*(fbm_ridge(wx, wz, 110.0, 3)-0.45)*high*0.7
    return h


def longsor(h, weight, talus=0.95, iters=60):
    """Erosi termal: lereng lebih curam dari sudut jatuh runtuh ke bawah, tidak ada paku tajam."""
    h = h.copy()
    limit = talus*STEP
    for _ in range(iters):
        for axis in (0, 1):
            d = np.diff(h, axis=axis)
            move = np.sign(d)*np.maximum(np.abs(d)-limit, 0)*0.22
            lo = [slice(None)]*2
            hi = [slice(None)]*2
            lo[axis], hi[axis] = slice(None, -1), slice(1, None)
            h[tuple(lo)] += move*weight[tuple(lo)]
            h[tuple(hi)] -= move*weight[tuple(hi)]
    return h


def jarak_jalan():
    d = road()[0]
    for ax, az, bx, bz in np.loadtxt("tools/jalan.txt", delimiter=","):
        i0, i1 = [int(np.clip((v-X0)/STEP, 0, NX)) for v in (min(ax, bx)-330, max(ax, bx)+330)]
        j0, j1 = [int(np.clip((v-X0)/STEP, 0, NZ)) for v in (min(az, bz)-330, max(az, bz)+330)]
        px, pz = x[i0:i1, j0:j1]-ax, z[i0:i1, j0:j1]-az
        t = np.clip((px*(bx-ax)+pz*(bz-az))/max((bx-ax)**2+(bz-az)**2, 1e-6), 0, 1)
        d[i0:i1, j0:j1] = np.minimum(d[i0:i1, j0:j1], np.hypot(px-t*(bx-ax), pz-t*(bz-az)))
    return d


before = sumbar(core())
m = mask()
m *= 1-(1-ss(45, 75, np.abs(z-rz)))*(ss(20, 45, x)*(1-ss(150, 190, x)))  # air terjun
dist = jarak_jalan()
shaped = bentuk(before)
def lereng(h):  # 0 di dataran (sawah, kebun, lembah jalan), 1 di lereng gunung
    gx, gz = np.gradient(ndimage.gaussian_filter(h, 4), STEP)
    return ss(0.07, 0.3, np.hypot(gx, gz))


sl = lereng(shaped)
# skala besar di grid 15 m: lembah utama dan anak sungainya
coarse = shaped[::2, ::2]
big = erode(coarse, step=2*STEP, batches=500, life=64, seed=5)-coarse
big = ndimage.map_coordinates(
    big, np.mgrid[0:NX, 0:NZ]/2.0, order=1)
shaped = shaped+np.clip(big, -30, 8)*1.3*sl
# skala halus: alur di lereng, lalu buang penurunan menyeluruh
fine = erode(shaped, batches=1100)-shaped
fine = blur(fine-0.85*ndimage.gaussian_filter(fine, 5))
fine = np.where(fine > 0, 2.0*np.tanh(fine/2.5), -9*np.tanh(-fine/7))
target = longsor(shaped+fine*sl, ss(30, 60, dist)*m)
# batas: perubahan boleh membesar hanya sebanding jarak dari jalan dan dari daerah yang dikunci
bebas = ndimage.distance_transform_edt(m > 0.02)*STEP
batas = np.minimum(np.clip((dist-24)*0.38, 0, 110), 0.7*bebas)
batas = ndimage.gaussian_filter(batas, 1.5)*(dist > 24)
delta = np.where(batas > 0.05, batas*np.tanh((target-before)/np.maximum(batas, 0.05)), 0)
delta = blur(delta)*m*(dist > 20)
delta = np.maximum(delta, np.minimum(0.5-before, 0))  # tidak membuat genangan baru
delta[np.abs(delta) < 0.05] = 0
np.round(delta*100).astype("<i2").tofile("data/erosi.bin")
print("selisih: min %.1f m, max %.1f m, berubah >0,5 m: %.0f%%" % (delta.min(), delta.max(), 100*np.mean(np.abs(delta) > 0.5)))

if len(sys.argv) > 1:
    from PIL import Image, ImageDraw

    def shade(h):
        gx, gz = np.gradient(h, STEP)
        n = np.dstack([-gx, np.ones_like(h), -gz])
        n /= np.linalg.norm(n, axis=2, keepdims=True)
        sun = np.array([-0.6, 0.55, -0.55])
        lit = np.clip(n@(sun/np.linalg.norm(sun)), 0, 1)
        col = np.where((n[..., 1] < 0.86)[..., None], [145, 112, 80], [120, 150, 75])
        col = np.where((n[..., 1] < 0.72)[..., None], [135, 128, 118], col)
        col = np.where((h < -1.5)[..., None], [60, 110, 150], col)
        return Image.fromarray(np.clip(col*(0.35+0.85*lit[..., None]), 0, 255).astype(np.uint8).transpose(1, 0, 2))

    out = Image.new("RGB", (NX*2*2+12, NZ*2), "white")
    for k, (name, h) in enumerate([("SEBELUM", before), ("SESUDAH", before+delta)]):
        im = shade(h).resize((NX*2, NZ*2), Image.BICUBIC)
        ImageDraw.Draw(im).text((12, 10), name, fill="white")
        out.paste(im, (k*(NX*2+12), 0))
    out.save(sys.argv[1])
