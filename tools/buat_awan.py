# Melukis scripts/env/awan.png. R = terang (0 bayangan, 0.5 tengah, 1 kena matahari), A = tutupan.
# Lebar = keliling langit, tinggi = 0..50 derajat di atas cakrawala.
import numpy as np
from PIL import Image
W, H, EL = 2048, 512, 50.0
rng = np.random.default_rng(11)

def noise(cx, cy):
    g = rng.random((cy + 1, cx)).astype(np.float32)
    return np.array(Image.fromarray(np.concatenate([g, g[:, :1]], 1), "F").resize((W + W // cx, H + H // cy), Image.BICUBIC))[:H, :W] - 0.5

az = (np.arange(W) + 0.5) / W * 360.0
el = EL * (1 - (np.arange(H) + 0.5) / H)
AZ, ELV = np.meshgrid(az, el)
# goyangan tepi supaya seperti sapuan kuas, bukan lingkaran mulus
AZ = AZ + noise(96, 24) * 0.8 + noise(384, 96) * 0.35
ELV = ELV + noise(80, 20) * 0.7 + noise(360, 90) * 0.35
tone = np.zeros((H, W), np.float32)
alpha = np.zeros((H, W), np.float32)

def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

def puff(x, y, r, base, top):
    # hanya hitung kotak di sekitar gumpalan (kolomnya boleh melingkar)
    m = r * 1.05 + 4.0
    rows = np.nonzero((el > y - m) & (el < y + m))[0]
    if not len(rows): return
    cols = np.arange(int((x - m) / 360 * W), int((x + m) / 360 * W) + 1) % W
    ix = np.ix_(rows, cols)
    e = ELV[ix]
    dx = (AZ[ix] - x + 180) % 360 - 180
    dy = e - y
    d = np.sqrt(dx * dx + dy * dy) / r
    a = (1 - step(0.93, 1.03, d)) * step(base - 1.2, base + 0.8, e)
    up = np.clip((e - base) / max(top - base, 1), 0, 1)
    # sapuan datar: sabit terang di kiri atas, sabit bayangan di kanan bawah
    crest = step(0.78, 0.94, np.hypot(dx - 0.24 * r, dy + 0.34 * r) / r)
    belly = step(0.80, 1.10, np.hypot(dx + 0.32 * r, dy - 0.42 * r) / r)
    t = 0.42 + (up - 0.4) * 0.60
    t = t + (1.0 - t) * crest * (0.35 + 0.65 * step(0.1, 0.8, up))
    t = t * (1 - belly * 0.85 * (1 - crest))
    t = np.clip(t + grain[ix] * 0.06, 0, 1)
    tone[ix] = tone[ix] * (1 - a) + t * a
    alpha[ix] = a + alpha[ix] * (1 - a)

grain = noise(160, 40)

def tower(cx, base, width, height):
    puffs = []
    size = np.clip(height / 18, 0.7, 1.2)
    for k in range(int(width * 0.8) + 10):
        h = k / (int(width * 0.8) + 9)
        h = h ** 1.4
        spread = width * 0.5 * (1 - h * 0.70)
        r = (2.4 + 2.4 * rng.random()) * (1 - h * 0.30) * size
        puffs.append((cx + rng.uniform(-0.8, 0.8) * spread + np.sin(h * 3.5 + cx) * width * 0.10, base + h * height, r))
    for k in range(int(height / 3) + 2):  # inti, supaya tidak bolong
        h = k / (int(height / 3) + 2)
        puffs.append((cx + np.sin(h * 3.5 + cx) * width * 0.10, base + h * height * 0.85, width * 0.20 * (1 - h * 0.55)))
    for x, y, r in sorted(puffs, key=lambda p: -p[1]):
        for _ in range(3):  # gumpalan kecil digambar dulu: hanya jadi gerigi tepi
            ang = rng.uniform(0.6, 2.6)
            puff(x + np.cos(ang) * r * 0.85, y + np.sin(ang) * r * 0.85, r * rng.uniform(0.32, 0.45), base, base + height)
        puff(x, y, r, base, base + height)

for cx, width, height in [(12, 34, 24), (58, 16, 17), (100, 40, 28), (152, 14, 12), (192, 30, 22), (240, 18, 25), (288, 44, 20), (335, 15, 16)]:
    tower(cx, 4.0, width, height)
for i in range(16):  # awan rendah penyambung
    tower(i * 22.5 + rng.uniform(-6, 6), 2.0, rng.uniform(18, 28), rng.uniform(4, 8))

alpha *= step(0.5, 4.0, el)[:, None]
out = np.zeros((H, W, 4), np.uint8)
out[..., 0] = out[..., 1] = out[..., 2] = np.round(tone * 63) * 4
out[..., 3] = np.round(alpha * 63) * 4
Image.fromarray(out, "RGBA").save("scripts/env/awan.png", optimize=True)
