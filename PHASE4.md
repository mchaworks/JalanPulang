# Phase 4: grafis (BELUM DIJALANKAN ATAU DIBENCHMARK)

- Tanah: tekstur detail hanya dibaca di piksel yang memakainya. Normal halus memudar di 80-160 m.
- Air: noise dari tekstur 256x256 (pola riak berbeda dari sebelumnya), pantulan matahari dihitung sekali.
- AO: 4 sampel di dua preset terendah (dulu 8). Cek bintik di kolong motor dan dinding.
- Bayangan: preset kedua memakai peta 1024 (dulu 2048). Tepi bayangan sedikit lebih lunak.
- Langit/pantulan diperbarui tiap 2 detik saat cuaca tenang (dulu 1).
- Material mesh gabungan dipakai bersama.
- Tidak diubah: kabut, tonemap, color grading, glow, lampu.
- Belum dikerjakan: baking lighting (dunia dibangun saat runtime, LightmapGI tidak bisa langsung dipakai), overdraw partikel.
- Batalkan (hanya Phase 4): patch -R -p1 < phase4.patch
