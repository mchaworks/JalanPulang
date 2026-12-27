# Phase 6: uji renderer (BELUM DIJALANKAN; belum ada angka dari HP)

GitHub Actions kini juga membuat JalanPulang-mobile.apk ("JP Mobile", renderer Mobile/Vulkan).
APK stabil tetap Compatibility.

## Cara membandingkan
1. Pasang kedua APK. Preset kualitas sama, Menu > Statistik menyala. Cek nama renderer di layar
   (kalau Vulkan gagal, Godot kembali ke gl_compatibility).
2. Lokasi, sudut kamera, jam, dan cuaca sama. Diam 1 menit, lalu melaju di rute sama 2 menit,
   lalu main 20-30 menit untuk melihat efek panas.
3. adb logcat -s godot | grep PERF
4. Bandingkan fps, p95, draw, segitiga, memori, dan "skala" (resolusi dinamis):
   fps sama dengan skala lebih rendah berarti lebih lambat.
5. Bandingkan tampilan: langit, kabut, rumput, pantai, air, gunung, lampu malam, speedometer, AO.

Belum diubah: preset kualitas per jenis HP (menunggu angka).
Batalkan (hanya Phase 6): patch -R -p1 < phase6.patch
