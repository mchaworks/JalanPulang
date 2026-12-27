# Phase 10 (tahap 1) - BELUM DIUJI (tidak ada Godot; script dan shader belum di-compile)

## File
Diubah: scripts/world.gd. Baru: scripts/env/warna_medan.gd. Patch: phase10.diff.

## Perubahan dan alasan artistik
- Medan: bercak warna lebar hangat/teduh (~70 m), batu di lereng curam, puncak kebiruan untuk lapisan jarak.
  Warna vertex saja; tinggi, tabrakan, sambungan petak tidak berubah.
- Jalan: variasi aspal halus, bahu dan lereng kerikil menyatu bertahap dengan rumput. Geometri tidak berubah.
- Rumput: rumpun 5 bilah lebar (dari 7), ukuran bervariasi, hijau berbeda per area. Angin lama dipakai.
- Pohon: tajuk bergradasi (bawah teduh, atas hangat), tinggi bervariasi, hutan punya rongga, luar hutan berumpun.
- Air: riak dan kilau dikurangi supaya tenang.
- Cahaya, kabut, god ray, AO, grading (Phase 9): tidak diubah.

## Dipertahankan
Motor, fisika, kamera, kontrol, tabrakan jalan, streaming medan dan thread, multiplayer, voice, angin.

## Belum dikerjakan (file tidak diunggah)
- Medan bersegi dan material tanah: scripts/env/tanah.gd, scripts/env/klipmap.gd.
- Bentuk tajuk/spesies pohon dan semak: script yang berisi pine(), broad(), build_undergrowth().
- Desa, jembatan, props: nostalgia.gd, sumbar_props.gd, ranah_wisata.gd (rumah/batu di scenery.gd belum diubah).

## Keterbatasan
- Posisi dan jumlah pohon berubah (termasuk tabrakannya); tetap >= 11 m dari jalan. Semua pemain room
  sebaiknya pakai versi yang sama. Jumlah pohon belum diukur; cek FPS di hutan.
- Pewarnaan medan menambah sedikit waktu per petak (belum diukur); perhatikan PERF darurat.
- LowPoly.AKTIF = false mematikan warna medan dan jalan, tetapi tidak rumput, pohon, dan air.

## Yang perlu dicek
1. Logcat: SCRIPT ERROR / SHADER ERROR.
2. Jalan dekat spawn: bahu, rumput, garis marka.
3. Hutan lebat dan lahan terbuka: kerapatan pohon, warna tajuk.
4. Tepi danau saat golden hour: air, garis pantai.
5. Pegunungan jauh: batu dan puncak, tidak ada garis di sambungan petak (terutama sekitar z = 900).
6. Wilayah utara (Sumbar) dan pantai: warna tidak rusak.
