# Phase 3: LOD dan HLOD (BELUM DIJALANKAN ATAU DIBENCHMARK)

- Pohon: LOD dihitung per pohon di shader (ambang acak +-12 m), bukan satu petak 150 m sekaligus.
- Jarak pohon detail per preset: 90 / 115 / 200 / 260 m (dulu 160 / 180 / 280 / 340, per petak).
  Kalau pergantian terlihat, naikkan kolom ke-6 QUALITY di scripts/settings.gd.
- Petak pohon dekat 100 m (dulu 150 m). Draw call pohon dekat bisa naik.
- Bangunan: bagian mungil masuk grup "rinci", jangkauannya 45% dari grup "detail".
- Tidak diubah: rumput (sudah memudar), terrain/gunung (klipmap), batu dan semak.
- Batalkan: patch -R -p1 < phase3.patch

Cek di HP: warna/bentuk pohon, pergantian di kejauhan, fps, draw call, segitiga (Menu > Statistik).
