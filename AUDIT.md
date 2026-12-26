# Audit Phase 1 (K-P7)

## Temuan
- [ ] **Dunia belum open world.** Petak tetap 12x12 + 4x4 (225 m), semua dibangun, tidak pernah dibuang. Ada tembok tak terlihat: radius 1150 m + koridor utara (`controls.gd` blocked_at). → Phase 2
- [ ] **Benda melayang di pinggir jalan.** Dari 1657 titik sampel (6–12 m dari as jalan, radius dunia inti), 860 punya tanah visual >25 cm di bawah tinggi fisik (maks 40 cm). Dihitung ulang dari rumus mesh, bukan dibaca dari mesh. → Phase 2
- [ ] `solid()` memeriksa 586 `round_blocks` satu per satu di tiap panggilan. → Phase 10
- [ ] Memori statis 262 MB dan 6601 node saat awal (headless, PC). → Phase 10
- [ ] Satu hari = 6 x 75 detik = 7,5 menit (target 45–60). → Phase 4
- [ ] Mesin motor belum bisa dimatikan. → Phase 8
- [ ] Suara ambien: satu loop per jenis, terdengar berulang. → Phase 7
- [ ] Tabrakan pohon: satu pohon per petak 4 m yang tercatat. → Phase 2

## Diperbaiki sekarang
- [x] Motor tidak bisa lagi memanjat tebing di luar jalan.
- [x] Tiang listrik tidak bisa ditembus.
- [x] Suara danau di Ateh/Bawah dan suara kampung di Nagari Gadang.

## Status tes
Lolos: perf, cuaca, ranau, fisika, nav, audio. Tidak dijalankan: e2e (butuh server), bench (draw call).

## Belum diaudit mendalam
Kamera jalan kaki, warga, rumah, destinasi, flora, HUD, peta, jaringan, shader, kompatibilitas Android, suara (didengar), tampilan visual.
