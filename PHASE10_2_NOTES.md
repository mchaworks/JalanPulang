# Phase 10.2 - BELUM DIUJI (tidak ada Godot di lingkungan pembuat; belum di-compile atau dilihat)

## File
Baru: scripts/world/detail_dunia.gd. Diubah: scripts/houses.gd, scripts/scenery.gd.

## Isi
- Kaca jendela terpisah dari lampu (biru keabuan siang, hangat malam) pada rumah jalan utama.
- Rumah: lisplang atap pelana, papan talang, ambang jendela, kaki dinding kusam, kayu bakar; tong di warung.
- Tebing dan tajuk Pantai Senja: bidang bersegi berlapis, diputar acak (dulu bola halus).
- Beringin: akar papan, dahan, tajuk bergumpal.
- Jembatan: gelagar, balok melintang, penopang, kepala jembatan, noda air. Lantai tidak diubah.
- Tepi jalan menurut medan: pagar rel di jurang, dinding penahan, batu alam di tebing (bertabrakan bila besar),
  rambu tikungan di sisi kiri.
- Saung dengan bangku dan tong (bertabrakan) di titik datar dan tepi danau.
- Batu dan dahan di garis air.

## Belum dikerjakan
Gorong-gorong, rambu petunjuk arah baru, balkon, variasi denah rumah baru, dermaga kayu,
shader air, material aspal/beton baru, rumah di area Ranau/destinasi/Sumbar.

## Dipertahankan
Fisika motor, kamera, geometri dan tabrakan jalan/medan, cuaca, waktu, audio, Phase 10.1.

## Cek
1. GitHub Actions "Cek" dan "Tes".
2. Logcat: SCRIPT ERROR.
3. Lihat: desa (jendela siang/malam, lisplang), Pantai Senja, beringin, jembatan sungai, tikungan (arah panah
   rambu), jurang (pagar), tebing (batu tidak menembus jalan atau rumah), saung, tepi danau.
4. FPS dan waktu muat belum diukur.
