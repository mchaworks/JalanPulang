#!/usr/bin/env python3
"""Empat tekstur detail tanah yang bisa diubin, dikemas satu RGBA 256x256:
R rumput, G tanah berkerikil, B batu berlapis, A pasir. Keluaran: data/splat.bin."""
import numpy as np

N = 256
rng = np.random.default_rng(5)
fy, fx = np.meshgrid(np.fft.fftfreq(N)*N, np.fft.fftfreq(N)*N, indexing="ij")


def noise(lo, hi, sx=1.0, sy=1.0):  # derau pita frekuensi, otomatis menyambung di tepi
    f = np.hypot(fx*sx, fy*sy)
    band = np.exp(-((f-(lo+hi)/2)/((hi-lo)/2+1e-6))**2)
    a = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N)))*band).real
    return a/(a.std()+1e-9)


def norm(a, contrast):  # rata-rata 0,5 supaya terang tanah tidak berubah antar lapisan
    a = (a-a.mean())/(a.std()+1e-9)
    return np.clip(0.5+a*contrast, 0, 1)


grass = noise(20, 70, 1.0, 0.35)*0.7+noise(6, 14)*0.6+noise(60, 110)*0.4
soil = noise(3, 10)*0.8+np.maximum(noise(20, 40), 0.9)*1.3+noise(70, 120)*0.35
ridge = 1-np.abs(noise(4, 12, 0.5, 1.6))
rock = ridge*1.6+noise(2, 6, 0.3, 2.2)*0.8+noise(30, 90)*0.35
sand = noise(70, 127)*0.8+noise(8, 16, 0.4, 1.5)*0.45
tex = np.dstack([norm(grass, 0.19), norm(soil, 0.18), norm(rock, 0.17), norm(sand, 0.11)])
np.round(tex*255).astype(np.uint8).tofile("data/splat.bin")


# Peta normal: kemiringan (d/du, d/dv) tiap lapisan, dihitung melingkar supaya tetap bisa diubin.
def slope(a):
    a = (a-a.mean())/(a.std()+1e-9)
    for axis in (0, 1):  # haluskan sedikit supaya pantulan cahaya tidak berbintik
        a = (np.roll(a, 1, axis)+2*a+np.roll(a, -1, axis))/4
    return [np.clip(0.5+(np.roll(a, -1, axis)-np.roll(a, 1, axis))*0.5, 0, 1) for axis in (1, 0)]


# gambar A: rumput (RG), tanah (BA); gambar B: batu (RG), pasir (BA)
nm = [np.dstack(slope(p)+slope(q)) for p, q in ((grass, soil), (rock, sand))]
np.round(np.stack(nm)*255).astype(np.uint8).tofile("data/splat_n.bin")
