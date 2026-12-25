# M9: cara jalan
Tes lokal (laptop/VPS, HP satu jaringan):

    cd server
    NODE_IP=IP_KOMPUTER docker compose up -d

Lalu ganti HOST di scripts/net/net_manager.gd dengan IP yang sama.

GitHub Actions menghasilkan 2 APK:
- JalanPulang-stabil: 32+64 bit, suara lewat relay Nakama (3D).
- JalanPulang-livekit: 64 bit saja, suara WebRTC. EKSPERIMEN, belum pernah dites di HP.
Kalau ada satu pemain tanpa LiveKit di room, semua otomatis pakai relay.

# Sebelum rilis
1. scripts/net/net_manager.gd: HOST = domain, PORT = 443, USE_SSL = true, SERVER_KEY sama dengan .env.
2. .env: tambahkan VOICE_DOMAIN, LIVEKIT_KEY, LIVEKIT_SECRET (min 32 karakter). Buka 7881/tcp dan 7882/udp.
3. Tes di minimal 2 HP (satu low-end): FPS, panas, memori (Menu > Statistik) selama 30 menit.
4. Tes beda jaringan: Wi-Fi lawan data seluler, matikan lalu nyalakan data.
5. Tes 8 pemain dalam satu room.
6. Buat keystore rilis sendiri, jangan pakai debug, dan jangan commit ke GitHub.

## Soal key
SERVER_KEY memang ikut tertanam di APK (begitu cara client Nakama). Anggap bisa diketahui orang.
Yang tidak boleh masuk APK: LIVEKIT_SECRET, DB_PASSWORD, SESSION_KEY, REFRESH_KEY, HTTP_KEY, CONSOLE_PASSWORD.
