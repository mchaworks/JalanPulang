# Phase 9.1 - BELUM DIUJI (tidak ada Godot/Android di lingkungan saya)

## Perbaikan
1. A/B: tiap frame kembali ke keadaan dasar lalu mematikan satu hal; semua dipulihkan saat statistik
   dimatikan / ke menu; preset diganti = mulai ulang; skala dan batas fps dikunci.
   God ray memakai `sinar_aktif` terpisah. `tanpa_ao` kini hanya AO; `tanpa_pass` = seluruh pass.
2. God ray: sampel depth dilewati bila kontribusi < ~1/255; tidak lagi muncul dari "bulan" di malam hari;
   diredupkan kabut pagi. Penghematan diperkirakan kecil, belum diukur.
3. Angin: scripts/env/angin.gd (arah, kuat, hembusan, frekuensi, variasi) untuk rumput dan tree_mats().
4. Medan: `DARURAT` (menggantikan `STREAM_ASINKRON`). Petak di bawah pemain belum jadi -> tunggu job,
   bangun di thread utama (ada jeda, tercatat di darurat_max). Petak jauh tetap bisa muncul belakangan.

## Setengah / seperempat resolusi: tidak dibuat
Pass ini membaca depth layar utama. Di Compatibility tidak ada jalan murah untuk mengopernya ke
SubViewport kecil tanpa menggambar ulang scene. Pertimbangkan lagi hanya bila tanpa_sinar menunjukkan biaya besar.

## Thread safety: BELUM TERBUKTI
Diperiksa (world.gd): chunk_data, tinggi_klipmap, penghalang, chunk_arrays hanya membuat array lokal;
commit_chunk di thread utama; maksimal satu job medan.
Tidak bisa diperiksa (file/implementasi tidak diunggah): native.chunk_heights, native.chunk_arrays,
erosi_delta, hgt_raw, road_dist, forest, noise, lake_d, at_sea, Sumbar.color, ZONES.
Risiko: thread utama dan job rumput bisa memanggil fungsi yang sama bersamaan (mis. road_dist).
Aman hanya bila tidak ada cache/variabel bersama yang ditulis.

## Benchmark
UJI_AB = true di perf_log.gd, export, nyalakan statistik, `adb logcat -s godot | grep -E "PERF|ERROR"`.
Satu putaran 9 fase = sekitar 2 menit. PERF4 menyebut fasenya.
Skenario: diam, jalan normal, ngebut, hutan lebat, gunung, tepi danau, sesi 20+ menit.
Pakai rute, jam, cuaca, preset, dan kamera yang sama; ulangi minimal 3 putaran (berkendara tidak pernah identik).
Fase spion harus di kamera orang pertama. Kembalikan UJI_AB = false sesudahnya.

## Perlu diuji di Android
- Shader rumput, pohon, AO compile tanpa SHADER ERROR.
- Arah berkas sejajar matahari; tidak berkedip/banding; tidak ada di malam, hujan, mendung, kabut.
- Angin rumput dan pohon searah dan halus.
- Teleport/spawn jauh: tidak ada lubang; catat darurat_max.
- Setelah benchmark, grafis kembali normal.
