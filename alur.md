# Alur aplikasi Android JAGARA

**JAGARA** — Jaga Kesehatan dan Kebugaran Raga  
*Jaga raga. Jaga warga. Siap saat darurat.*

Dokumen ini menjelaskan **alur layar dan langkah aplikasi Android**, dipetakan ke API repo ini (`/api/v1`).  
Repo ini hanya backend. Kode Android tidak ada di sini.

Kontrak payload lengkap: [`docs/API.md`](docs/API.md) · ringkasan endpoint: [`README.md`](README.md)

Base URL: `{APP_URL}/api/v1`

Header wajib:

| Header | Nilai |
|--------|-------|
| `Accept` | `application/json` |
| `Content-Type` | `application/json` |
| `Authorization` | `Bearer {token}` pada endpoint privat |

App **hanya** memanggil API JAGARA. Data gempa BMKG, kualitas udara, dan faskes diambil lewat backend.

---

## 1. Gambaran besar

```mermaid
flowchart TD
    start[Buka app] --> token{Token tersimpan?}
    token -->|Tidak| splash[Layar masuk]
    token -->|Ya| me[GET /auth/me]
    me -->|200| home[Beranda]
    me -->|401/403| splash
    splash --> login[Login]
    splash --> daftar[Daftar mandiri]
    splash --> komunitas[Daftar via kode komunitas]
    login --> otpWait{HP belum OTP?}
    otpWait -->|Ya 403| otp[Layar OTP]
    otpWait -->|Tidak| afterAuth
    daftar --> otp
    komunitas --> acc{NIK di roster?}
    acc -->|Ya| otp
    acc -->|Tidak 202| tunggu[Tunggu ACC pengelola]
    tunggu --> login
    otp --> afterAuth[Simpan token]
    afterAuth --> setup[FCM + lokasi + kontak darurat]
    setup --> home
```

Setelah login, app menjaga tiga hal tetap hidup:

1. **Token** Sanctum di penyimpanan aman
2. **Token FCM** terdaftar di server
3. **Lokasi terkini** dikirim berkala (matching gempa mengabaikan lokasi lebih lama dari 24 jam)

---

## 2. Mulai aplikasi

1. Baca token dari penyimpanan aman.
2. Jika ada token: `GET /auth/me`.
   - **200** → lanjut ke setup perangkat, lalu beranda.
   - **401** → hapus token, tampilkan layar masuk.
   - **403** akun nonaktif / HP belum OTP → arahkan ke verifikasi OTP atau pesan akun nonaktif.
3. Jika tidak ada token: layar masuk (Login / Daftar / Gabung komunitas).

Akun demo setelah seed: `081222220002` / `Password123!`  
Kode komunitas demo: `ID-261218-JAGARA-RT01`

---

## 3. Daftar mandiri

Login/register memakai **nomor HP**, tanpa email. OTP dikirim WhatsApp.

```mermaid
sequenceDiagram
    participant U as Pengguna
    participant A as App Android
    participant S as API
    U->>A: Isi nama, HP, password
    A->>S: POST /auth/register
    S-->>A: 201 token null, otp_sent
    S->>U: OTP WhatsApp
    U->>A: Masukkan 6 digit
    A->>S: POST /auth/otp/verify purpose=register
    S-->>A: access_token
    A->>A: Simpan token
```

Langkah di app:

1. Form: `name`, `phone`, `password`, `password_confirmation` (min. 8 karakter).
2. `POST /auth/register`.
3. Jika `otp_required=true` (default): `token` masih `null`. Buka layar OTP.
4. Jika `otp_sent=false`: akun sudah dibuat; minta ulang lewat `POST /auth/otp/send` `{ phone, purpose: "register" }`.
5. Verifikasi: `POST /auth/otp/verify` `{ phone, code, purpose: "register" }` → simpan `access_token`.
6. Resend OTP: cooldown default **60 detik**. Kode berlaku **5 menit**. Maks. **5** percobaan.

Login sebelum OTP selesai mengembalikan **403** dengan `otp_required`, `phone`, `purpose=register`. App harus membuka layar OTP, bukan pesan “password salah”.

---

## 4. Login

1. Form: `phone`, `password`, `device_name` (contoh `Pixel 8`).
2. `POST /auth/login`.
3. **200** → simpan `data.token`, lalu setup perangkat.
4. **422** → nomor/password salah.
5. **403** + `otp_required` → layar OTP (`purpose=register`).
6. **403** akun tidak aktif → tampilkan pesan, hentikan.
7. **429** → rate limit login (5/menit). Tunggu lalu coba lagi.

Ganti password: `PUT /auth/password` (wajib password lama). Token perangkat lain dicabut; sesi yang sedang dipakai tetap aktif.

---

## 5. Gabung komunitas

Dua pintu: **warga baru** (belum punya akun) dan **akun yang sudah login**.

### 5.1 Warga baru via kode

```mermaid
flowchart TD
    kode[Isi kode komunitas + NIK] --> preview[POST /communities/preview-join]
    preview -->|404| salah[Kode tidak ditemukan]
    preview -->|nik_listed true| form[Form nama HP password]
    preview -->|nik_listed false| form
    form --> reg[POST /communities/register]
    reg -->|201 + NIK listed| otp[OTP register]
    reg -->|202 pending_approval| wait[Layar menunggu ACC]
    otp --> home[Beranda]
    wait --> cobaLogin[Coba login setelah ACC]
    cobaLogin -->|403 OTP| otp
    cobaLogin -->|berhasil| home
```

1. Minta kode undangan + NIK 16 digit.
2. `POST /communities/preview-join` `{ code, nik }` → tampilkan nama komunitas dan apakah NIK ada di roster.
3. Form: `code`, `nik`, `name`, `phone`, `password`, `password_confirmation`.
4. `POST /communities/register`.
   - **201** NIK listed → lanjut OTP seperti daftar mandiri (`purpose=register`).
   - **202** NIK tidak listed → tampilkan “menunggu persetujuan pengelola”. Belum bisa login.
5. Setelah pengelola ACC, server mencoba kirim OTP. Warga buka app → minta OTP jika perlu → verifikasi → masuk.

### 5.2 Akun sudah login

1. Dari menu komunitas: `POST /communities/join` `{ code, nik }`.
2. **200** `joined` → refresh `GET /communities/mine`.
3. **202** `pending_approval` → tampilkan status menunggu. Akun tetap bisa memakai fitur pribadi.
4. Duplikat pengajuan → **422** dengan pesan sudah menunggu.

---

## 6. Setup setelah login (wajib)

Urutan yang disarankan di app:

| Urutan | Aksi Android | API |
|--------|----------------|-----|
| 1 | Minta izin notifikasi | — |
| 2 | Ambil token FCM | `POST /device-tokens` `{ token, platform: "android", device_name, app_version }` |
| 3 | Minta izin lokasi | — |
| 4 | Kirim lokasi pertama | `POST /locations` `{ latitude, longitude, accuracy_m, recorded_at }` |
| 5 | Cek kontak darurat | `GET /emergency-contacts` |
| 6 | Jika kosong, ajak isi minimal 1 kontak | lihat bagian 9 |
| 7 | Cek check-in pending | `GET /check-ins/pending` |
| 8 | Muat beranda | gempa terbaru, komunitas, ringkasan aktivitas |

Kirim ulang lokasi saat app aktif / pindah jauh. Lokasi > 24 jam tidak dipakai matching gempa.

Saat token FCM refresh, kirim ulang `POST /device-tokens`. Satu token aktif per perangkat.

---

## 7. Beranda dan navigasi

Saran struktur layar (boleh disesuaikan UI):

| Menu | Isi | API utama |
|------|-----|-----------|
| Beranda | Gempa terbaru, status aman, cuaca/udara, pintasan Darurat | `GET /earthquakes/latest`, `GET /air-quality`, `GET /check-ins/pending` |
| Gempa | Riwayat + detail + shakemap | `GET /earthquakes`, `GET /earthquakes/{id}` |
| Pantau | Check-in harian YA/TIDAK + saklar | `GET/PUT /check-ins/settings`, `POST /check-ins/{id}/respond` |
| Darurat | Tombol SOS + riwayat | `POST /sos`, `GET /sos`, `GET /sos/{id}` |
| Sehat | Kualitas udara + faskes terdekat | `GET /air-quality`, `GET /faskes/nearby` |
| Gerak | Lari/jalan, ringkasan, share ke family | `POST /activities`, `GET /activities`, `GET /activities/summary` |
| Komunitas | Daftar komunitas, papan, (pengelola) roster & ACC | `GET /communities/mine`, board, join |
| Akun | Profil, kontak darurat, ganti password, logout | `GET /auth/me`, kontak, `PUT /auth/password` |

Attribution yang wajib tampil di UI:

- Gempa: **BMKG / InaTEWS**
- Udara: **Open-Meteo**
- Faskes: **Kemenkes/SIRS** (+ catatan jarak lurus, bukan rute jalan)

---

## 8. Alert gempa dan konfirmasi aman

Backend yang poll BMKG, cocokkan lokasi, lalu kirim FCM. App hanya menerima push dan menampilkan konfirmasi.

```mermaid
sequenceDiagram
    participant BMKG as BMKG
    participant S as API JAGARA
    participant A as App Android
    participant U as Pengguna
    BMKG->>S: Feed gempa (scheduler)
    S->>S: Matching lokasi user
    S->>A: FCM type=earthquake_alert
    A->>U: Layar konfirmasi AMAN / BUTUH_BANTUAN
    U->>A: Pilih status
    A->>S: POST /safety-confirmations
    alt BUTUH_BANTUAN
        S->>S: WA kontak darurat + pengelola komunitas
    end
```

### Channel FCM Android

| Channel ID | Dipakai untuk |
|------------|----------------|
| `selamet_earthquake_v6` | Alert gempa |
| `selamet_check_in_v1` | Pantau kondisi |
| `selamet_default_v1` | Fallback |

Payload gempa (`data.type = earthquake_alert`):

- `earthquake_event_id`, `magnitude`, `region`, `datetime`
- `match_type`: `felt_region` atau `epicenter_proximity`
- `distance_km`
- `safety_timeout_hours` (default 6)
- `safety_timeout_note`

Teks UI: `epicenter_proximity` adalah **estimasi kedekatan**, bukan kepastian bahaya.

### Layar konfirmasi

1. Buka dari notifikasi atau dari beranda jika ada event relevan.
2. `GET /safety-confirmations?earthquake_event_id={id}` untuk status saat ini.
3. Tombol **AMAN** atau **BUTUH_BANTUAN**.
4. `POST /safety-confirmations` + koordinat opsional.
5. `BELUM_MERESPONS` adalah status default sistem, **bukan** bukti kecelakaan. Tampilkan catatan timeout 6 jam.
6. Jika tetap `BELUM_MERESPONS` lewat timeout, server mengirim WA ke kontak darurat.

`BUTUH_BANTUAN` memicu WA. App boleh lanjut menawarkan tombol Darurat (`trigger_type=safety_need_help`).

Uji tanpa gempa sungguhan (hanya lokal, `DEMO_MODE_ENABLED=true`):

1. Pastikan lokasi sudah terkirim.
2. `GET /demo/status`
3. `POST /demo/earthquakes` `{ mode: "near_me" }` → FCM hanya ke user pemanggil.

---

## 9. Kontak darurat

Kontak menerima WhatsApp saat SOS, `BUTUH_BANTUAN`, check-in `TIDAK`, atau absen lama.

Alur tambah kontak (OTP kontak wajib secara default):

1. Form: nama, HP kontak, hubungan, `is_primary`, `notify_on_sos`, `notify_on_need_help`.
2. `POST /auth/otp/send` `{ phone: nomor_kontak, purpose: "emergency_contact" }`.
3. Pemilik nomor kontak memasukkan kode → `POST /auth/otp/verify` `purpose=emergency_contact`.
4. Ambil `verification_token` (berlaku 15 menit).
5. `POST /emergency-contacts` + `verification_token`.

Ubah/hapus: `PUT` / `DELETE /emergency-contacts/{id}`.  
Nomor unik per user. Tanpa kontak, SOS tetap tersimpan tetapi WA tidak punya penerima.

---

## 10. Pantau kondisi (check-in harian)

Scheduler membuat check-in sekitar **08:00 WIB**. Pertanyaan default: *Apakah kondisi Anda baik hari ini?*

```mermaid
flowchart TD
    fcm[FCM check_in_prompt] --> jawab[Layar YA / TIDAK]
    buka[Buka app] --> pending[GET /check-ins/pending]
    pending -->|ada| jawab
    pending -->|null| beranda[Lanjut]
    jawab -->|YA| simpanYa[POST respond YA]
    jawab -->|TIDAK| simpanTidak[POST respond TIDAK]
    simpanTidak --> wa[Server WA kontak darurat]
    pending -->|36 jam belum jawab| warn[FCM check_in_warning]
    warn -->|masih kosong +6 jam| wa
```

Langkah app:

1. Saat start / resume: `GET /check-ins/pending`. Jika `data` tidak null, tampilkan pertanyaan.
2. Dari FCM: `type` = `check_in_prompt` atau `check_in_warning`, buka layar yang sama memakai `check_in_id`.
3. Jawab `POST /check-ins/{id}/respond` `{ answer: "YA"|"TIDAK", latitude, longitude }`.
4. `TIDAK` → server langsung WA kontak. Tampilkan konfirmasi ke user.
5. Saklar: `GET /check-ins/settings` dan `PUT /check-ins/settings` `{ enabled: false }`. Field juga ada di `GET /auth/me` → `check_in_enabled`.
6. `enabled=false` → check-in pending jadi `SKIPPED`; FCM/WA absen untuk akun itu berhenti.

Tidak menjawab **bukan** bukti kecelakaan. Bahasa UI ke user dan keluarga dibuat sederhana.

---

## 11. Darurat (SOS)

Label UX: **Darurat**. Rate limit ketat (5/menit).

1. Minta konfirmasi singkat (cegah ketukan tidak sengaja).
2. Ambil GPS terkini.
3. `POST /sos`:

```json
{
  "trigger_type": "manual",
  "latitude": -6.2,
  "longitude": 106.8166667,
  "location_accuracy_m": 15,
  "location_updated_at": "2026-12-18T11:05:00+00:00",
  "earthquake_event_id": null,
  "message": "Terjebak di dalam gedung"
}
```

`trigger_type`: `manual` | `safety_need_help` | `auto`  
Jika tidak terkait gempa, kirim `earthquake_event_id: null` (jangan `0`).

4. **201** status awal biasanya `notifying`. Tampilkan “laporan diterima, kontak sedang dihubungi”.
5. Poll `GET /sos/{id}` sampai `notified` / `failed` / `closed`.
6. Riwayat: `GET /sos`.

Status laporan: `received` | `notifying` | `notified` | `failed` | `closed`.

Server mengirim WA ke kontak darurat, dan ke pengelola komunitas jika `COMMUNITY_NOTIFY_MANAGERS_ON_ALERT=true`. Nomor yang sama hanya dikirimi sekali.

---

## 12. Modul sehat

### Kualitas udara

1. Pakai lokasi terkini (query atau fallback `last_known_*`).
2. `GET /air-quality?latitude=&longitude=`
3. Tampilkan `aqi_us`, `category`, `color`, `advice`, PM2.5, PM10, `disclaimer`.
4. Belum ada lokasi → **422**. Upstream gagal → **502**.

### Faskes terdekat

1. `GET /faskes/nearby?latitude=&longitude=&radius_m=5000&type=`
2. `type` opsional: `hospital` | `clinic` | `puskesmas` | `dentist` | `other`
3. Tampilkan daftar: nama, jarak lurus (`distance_km`), telepon, alamat, `location_accuracy`.
4. `approximate` = koordinat perkiraan CSV; `osm_enriched` = sudah dicocokkan OSM.
5. Overpass down tetap **200** dari DB rumah sakit.
6. Bukan jaminan IGD buka / kapasitas realtime.

---

## 13. Aktivitas lari / jalan

GPS start–stop dikerjakan di **HP**. Server hanya menerima hasil sesi.

1. User mulai sesi di app, ukur jarak & durasi di perangkat.
2. Setelah selesai: `POST /activities` `{ type: "run"|"walk", distance_m, duration_seconds, started_at, ended_at }`.
3. Beranda gerak: `GET /activities/summary` (hari ini / minggu / total) + `GET /activities`.
4. Default berbagi ke komunitas **mati**. User menyalakan: `PUT /activities/share-settings` `{ enabled: true }`.
5. Papan family: `GET /communities/{id}/activity-board?period=today|week|all`  
   Hanya komunitas `type=family`. Anggota yang tidak share muncul tanpa angka jarak.

---

## 14. Peran komunitas

`GET /communities/mine` mengembalikan `role`: `owner` | `admin` | `member`.

### Anggota

- Lihat detail: `GET /communities/{id}`
- Family: papan gerak `activity-board`
- Gabung komunitas lain: `POST /communities/join`

### Pengelola (`owner` / `admin`)

```mermaid
flowchart TD
    buat[POST /communities] --> kode[Tampilkan kode undangan]
    kode --> roster[Import roster NIK]
    roster --> bagikan[Bagikan kode ke warga]
    bagikan --> antre[GET join-requests]
    antre --> acc{Keputusan}
    acc -->|Setujui| approve[POST approve]
    acc -->|Tolak| reject[POST reject]
    gempa[Setelah alert] --> board[GET safety-board]
```

Langkah pengelola di app:

1. Buat komunitas: `POST /communities`.
   - `rt` wajib isi `rt` + kecamatan/desa
   - `rw` wajib isi `rw` + kecamatan/desa
   - `family` / alias `keluarga`: RT/RW dan wilayah opsional
2. Tampilkan `code` untuk dibagikan.
3. Import roster: `POST /communities/{id}/roster` JSON atau file CSV/TXT/XLSX/XLS/PDF (NIK 16 digit).
4. Lihat roster: `GET /communities/{id}/roster`.
5. Antrean ACC: `GET /communities/{id}/join-requests`.
6. Setujui / tolak: `POST .../approve` atau `POST .../reject` `{ reason? }`.
7. Setelah gempa: `GET /communities/{id}/safety-board?earthquake_event_id=`  
   Urutan tampil: `BUTUH_BANTUAN` dulu, lalu `BELUM_MERESPONS`, lalu `AMAN`.  
   `BELUM_MERESPONS` bukan bukti warga celaka.

---

## 15. Penanganan FCM di Android

App harus membaca **data message**, termasuk saat foreground/background.

| `data.type` | Aksi app |
|-------------|----------|
| `earthquake_alert` | Buka detail gempa + layar AMAN / BUTUH_BANTUAN |
| `check_in_prompt` | Buka layar Pantau dengan `check_in_id` |
| `check_in_warning` | Buka layar Pantau + teks pengingat timeout |

Notifikasi sistem boleh tampil, tetapi navigasi mengikuti `type` di `data`.

---

## 16. Logout

1. `DELETE /device-tokens` `{ token }` agar HP ini berhenti menerima push.
2. `POST /auth/logout` untuk mencabut token sesi.
3. Hapus token lokal.
4. Kembali ke layar masuk.

---

## 17. Kode HTTP yang harus ditangani app

| HTTP | Artinya di UI |
|------|----------------|
| 200 / 201 | Sukses |
| 202 | Join komunitas menunggu ACC |
| 401 | Sesi habis → layar login |
| 403 | Akun nonaktif, HP belum OTP, atau bukan pengelola |
| 404 | Data tidak ada |
| 422 | Validasi; tampilkan `errors` per field |
| 429 | Terlalu sering; SOS/login/OTP/demo |
| 500 / 502 | Gangguan server atau udara; coba lagi |

Envelope error: `{ "success": false, "message": "...", "errors": { ... } }`

---

## 18. Izin Android yang dibutuhkan

| Izin | Untuk |
|------|--------|
| Internet | Semua API |
| Lokasi (saat dipakai, plus background jika matching gempa harus tetap jalan) | `POST /locations`, SOS, faskes, udara |
| Notifikasi | FCM gempa dan pantau |
| (Opsional) telepon/SMS | Tidak dipakai; OTP lewat WhatsApp di server |

---

## 19. Checklist implementasi Android

- [ ] Simpan token Sanctum di EncryptedSharedPreferences / Keystore
- [ ] Interceptor: `Authorization`, `Accept`, tangani 401/403
- [ ] Alur register → OTP → token
- [ ] Alur komunitas: preview → register/join → pending 202
- [ ] Daftarkan FCM `platform=android` + channel sesuai ID di atas
- [ ] Kirim lokasi berkala
- [ ] Layar AMAN / BUTUH_BANTUAN dari push gempa
- [ ] Layar Pantau YA / TIDAK + saklar
- [ ] Tombol Darurat + status pengiriman WA
- [ ] Kontak darurat + OTP `emergency_contact`
- [ ] Udara, faskes, aktivitas, papan komunitas
- [ ] Attribution BMKG, Open-Meteo, Kemenkes
- [ ] Mode demo hanya jika `GET /demo/status` → `enabled=true`

---

## 20. Yang tidak dikerjakan di app lewat API ini

- Resep, obat, telemedicine, diagnosis, profil medis
- Tracking GPS lari/jalan yang disimpan titik-per-titik di server
- Memanggil BMKG / Open-Meteo / Overpass langsung dari HP
- Monitoring internal BMKG
