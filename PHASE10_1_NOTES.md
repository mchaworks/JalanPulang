# Phase 10.1 - BELUM DIUJI (tidak ada Godot di lingkungan pembuat; script dan shader belum di-compile)

## Dasar
Repo fase-k-wisata + source 9.2 dan 10 yang lebih baru (main.gd, scripts/). Kalau di komputermu ada
perubahan lain yang belum di-push, gabungkan dulu sebelum menimpa.

## Diubah pada 10.1
| File | Isi |
|---|---|
| scripts/env/lowpoly.gd | RATA = false: butiran aspal, genteng, peta basah kembali dipakai |
| scripts/env/tanah.gd | lapisan batu, variasi hijau, bidang bersegi hanya di batuan (memudar 150-350 m) |
| scripts/flora.gd | cemara bergerigi berlapis, pohon daun dengan gumpalan tak beraturan, semak baru, batu berlumut, singkapan berlapis, dahan jatuh, angin untuk tanaman bawah, kerikil bahu, patok reflektor di tikungan |
| scripts/world.gd | kulit kayu bergaris; 3 jenis pohon: pegunungan tinggi, tepi jalan, tepi danau |
| scripts/scenery.gd | jalan basah kembali ke nilai bertekstur |

## Dipertahankan
Motor, fisika, kamera, kontrol, geometri dan tabrakan jalan/medan, streaming chunk, cuaca, waktu,
audio, multiplayer. Cahaya Phase 9 tidak diubah.

## Belum dikerjakan
- Rumah, warung, jembatan, props desa: bentuknya tidak diubah (hanya tekstur genteng kembali).
- Shader air: tidak diubah sejak Phase 10.
- Tebing geometri sungguhan, akar, daun gugur, culvert, barrier baru.
- Screenshot sebelum/sesudah: tidak bisa dibuat di sini.

## Keterbatasan
- Patok dan kerikil tidak punya tabrakan.
- Jumlah segitiga dan draw call belum diukur. Cek FPS di hutan dan tikungan.
- Waktu muat bertambah sedikit (mesh dan penempatan baru), belum diukur.
- LowPoly.RATA = true mengembalikan tampilan rata Phase 9.2.

## Cek
1. Push, lalu lihat GitHub Actions "Cek" dan "Tes".
2. Logcat: SCRIPT ERROR / SHADER ERROR.
3. Hutan, pegunungan (batu bersegi), tepi danau, tikungan tajam (patok), bahu jalan (kerikil),
   atap desa, jalan saat hujan.
