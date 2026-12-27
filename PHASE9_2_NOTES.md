# Phase 9.2 - BELUM DIUJI (tidak ada Godot di lingkungan saya; shader dan script belum pernah di-compile)

## Perbaikan
- Darurat medan: memeriksa petak yang benar-benar sudah di-commit (`jadi`), bukan isi antrean; jalan tiap
  frame walau antrean kosong (teleport/respawn); tidak membangun petak dua kali; gagal dicoba maks 2x;
  tiap kejadian dicetak `PERF darurat`, ada jumlah dan total waktunya.
- Tabrakan: commit_chunk() hanya membuat occluder dan data klipmap, tidak membuat collision.
- Benchmark: dasar = nilai preset; spion dimatikan lewat `spion_mati` di spion.gd; resolusi dinamis
  dibekukan; ganti preset / jeda / aplikasi di-resume = jendela dibuang; 3 dtk pertama tiap fase dibuang;
  log `UJI MULAI` (berisi keadaan nyata) dan `UJI SELESAI`; saat keluar, preset diterapkan ulang.
- GPU yang tidak terukur ditulis `tidak_tersedia`.
- God ray dan angin tidak diubah. Perhitungan faktor per waktu (cuaca cerah): pagi .17, siang .12,
  sore .18, golden .28, senja .08, malam 0.

## Low poly (lowpoly.gd, AKTIF = false untuk kembali)
- Dibuang: butiran jalan, genteng, peta basah, tekstur noise lain; material tanah diratakan bila
  teksturnya berasal dari berkas/noise. Daun dan batang pohon (tree_mats) jadi bersegi.
- Motor dan spion tidak disentuh.
- Tetap: noise riak air (data gerak), gradasi bercak lampu (efek cahaya), layar spion.
- BELUM: medan bersegi dan pola prosedural di tanah.gd (berkas tidak ada); rumah/batu tetap seperti
  bentuk aslinya; tekstur lain hanya dilaporkan `LOWPOLY belum dihapus`.

## Audit thread safety: TIDAK TERBUKTI AMAN
| Fungsi | Dipanggil dari | Status |
|---|---|---|
| native.chunk_heights / chunk_arrays | job medan, darurat | implementasi tidak diunggah |
| erosi_delta, hgt_raw | job medan, darurat | definisi tidak diunggah |
| road_dist, lake_d, at_sea | job medan, job rumput, thread utama | definisi tidak diunggah |
| forest, noise, Sumbar.color | job medan, thread utama (sebagian) | definisi tidak diunggah |

Diisolasi: chunk_data dan grass_list memakai satu Mutex, jadi kedua worker tidak tumpang tindih.
Belum diisolasi: panggilan dari thread utama (mis. hgt di kamera). Bila crash acak, coba
THREAD_MEDAN = false (rumput tetap di thread).
Efek samping mutex: rumput bisa terlambat muncul selama medan masih streaming.

## Cara memvalidasi benchmark
1. UJI_AB = true, export, nyalakan statistik.
2. `adb logcat -s godot | grep -E "PERF|UJI|LOWPOLY|ERROR"`
3. Di tiap `UJI MULAI`, pastikan hanya nilai fase itu yang beda dari `dasar` (tanpa_pass sengaja
   mematikan AO+kabut+god ray).
4. Abaikan putaran 1. Ambil putaran 2-4 (9 fase x ~13 dtk = ~2 menit per putaran). Kamera orang pertama.
5. Matikan statistik: grafis harus normal lagi. Kembalikan UJI_AB = false.

## Tes Android wajib sebelum Phase 10
1. Game terbuka tanpa SCRIPT ERROR / SHADER ERROR; kirim semua baris LOWPOLY.
2. Screenshot jalan, desa (atap), hutan, danau, golden hour, malam. Motor harus sama seperti dulu.
3. Ngebut ke arah petak baru segera setelah mulai; teleport/respawn bila ada: tidak ada lubang,
   catat PERF darurat.
4. 20+ menit tanpa crash; memori dan node yatim tidak terus naik.
5. Ganti preset dan jeda saat UJI_AB menyala.
6. Benchmark diam, normal, ngebut, hutan, gunung, danau; renderer Compatibility.

## Batasan lain
- Petak jauh masih bisa muncul belakangan saat awal permainan.
- Belum ada angka FPS apa pun.
