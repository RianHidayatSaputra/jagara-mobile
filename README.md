# JAGARA API

**Ja**ga Kesehatan dan Kebugaran **Ra**ga  
*Jaga raga. Jaga warga. Siap saat darurat.*

Backend REST **Laravel 10 + Sanctum** untuk **JAGARA** — base `{APP_URL}/api/v1`.  
Mulai: **17 Desember 2026**.  
Scope repo ini: **API saja** (bukan app Android).

Swagger UI: `{APP_URL}/api/v1/docs`  
OpenAPI JSON: `{APP_URL}/api/v1/docs/openapi.json`  
Detail tambahan / contoh payload panjang: [`docs/API.md`](docs/API.md)

---

## Setup singkat

```bash
composer install
cp .env.example .env
php artisan key:generate
# set DB_*, FONNTE_TOKEN, FCM_*, DEMO_MODE_ENABLED bila perlu
php artisan migrate
php artisan db:seed --class=DemoDataSeeder   # opsional
php artisan serve
php artisan queue:work                       # QUEUE_CONNECTION=database
# cron: * * * * * php artisan schedule:run
```

**Akun demo (setelah seed):** `081222220002` / `Password123!`  
**Kode komunitas demo:** `ID-261218-JAGARA-RT01` (format tanggal `YYMMDD`)

Secret (Fonnte, FCM) hanya di `.env`, tidak di git.

---

## Konvensi API

### Base URL

```
{APP_URL}/api/v1
```

### Header

| Header | Nilai |
|--------|-------|
| `Accept` | `application/json` |
| `Content-Type` | `application/json` |
| `Authorization` | `Bearer {token}` (endpoint privat) |

### Envelope

**Sukses**

```json
{ "success": true, "message": "OK", "data": {} }
```

**Error**

```json
{ "success": false, "message": "Pesan singkat", "errors": { "field": ["Detail"] } }
```

Validasi gagal: `message` = `"Data tidak valid."` · HTTP **422**.

| HTTP | Arti |
|------|------|
| 200 | Sukses |
| 201 | Resource dibuat |
| 202 | Diterima / pending (mis. join komunitas menunggu ACC) |
| 401 | Belum login / token invalid |
| 403 | Tidak berhak / akun nonaktif / HP belum verifikasi OTP |
| 404 | Tidak ditemukan |
| 422 | Validasi gagal |
| 429 | Rate limit |
| 500 / 502 | Error server / upstream udara gagal (faskes RS dari DB, jarang 502) |

### Auth & middleware

- Login/register **hanya nomor HP** (tanpa email).
- Privat: `auth:sanctum` + `active` (`is_active`, dan OTP register wajib bila `phone_verified_at` null → 403).
- Client (app) **tidak** hit BMKG / Open-Meteo / Overpass langsung — hanya via API ini.

### Rate limit

| Nama | Limit | Dipakai di |
|------|-------|------------|
| `api` | 60/menit | semua route API |
| `login` | 5/menit | login, ganti password |
| `register` | 5/menit | register, preview/register komunitas |
| `otp` | 5/menit | kirim & verifikasi OTP |
| `sos` | 5/menit | kirim Darurat/SOS |
| `emergency_notify` | 10/menit | safety confirm, jawab check-in |
| `demo` | 3/menit | simulasi gempa demo |

---

## Ringkasan cepat semua endpoint

| Method | Path | Auth | Fungsi singkat |
|--------|------|------|----------------|
| GET | `/docs` | Tidak | Swagger UI |
| GET | `/docs/openapi.json` | Tidak | Spec OpenAPI |
| POST | `/auth/otp/send` | Tidak | Kirim/resend OTP WA |
| POST | `/auth/otp/verify` | Tidak | Verifikasi OTP |
| POST | `/auth/register` | Tidak | Buat akun + kirim OTP |
| POST | `/auth/login` | Tidak | Login HP + password → token |
| GET | `/auth/me` | Ya | Profil user |
| POST | `/auth/logout` | Ya | Cabut token saat ini |
| PUT | `/auth/password` | Ya | Ganti password |
| POST | `/communities/preview-join` | Tidak | Cek kode + NIK di roster |
| POST | `/communities/register` | Tidak | Daftar warga via kode komunitas |
| POST | `/locations` | Ya | Update lokasi (untuk matching gempa) |
| GET | `/locations/latest` | Ya | Lokasi terakhir |
| GET | `/earthquakes/latest` | Ya | Gempa terbaru relevan |
| GET | `/earthquakes` | Ya | Riwayat gempa (paginasi) |
| GET | `/earthquakes/{id}` | Ya | Detail gempa |
| POST | `/device-tokens` | Ya | Daftar/update token FCM |
| DELETE | `/device-tokens` | Ya | Hapus/nonaktifkan token FCM |
| GET | `/emergency-contacts` | Ya | Daftar kontak darurat |
| POST | `/emergency-contacts` | Ya | Tambah kontak darurat |
| PUT | `/emergency-contacts/{id}` | Ya | Ubah kontak |
| DELETE | `/emergency-contacts/{id}` | Ya | Hapus kontak |
| POST | `/safety-confirmations` | Ya | Konfirmasi AMAN / BUTUH_BANTUAN |
| GET | `/safety-confirmations` | Ya | Status konfirmasi untuk event gempa |
| GET | `/check-ins/settings` | Ya | Saklar pantau kondisi |
| PUT | `/check-ins/settings` | Ya | Aktif/nonaktif pantau |
| GET | `/check-ins/pending` | Ya | Check-in menunggu jawaban |
| POST | `/check-ins/{id}/respond` | Ya | Jawab YA / TIDAK |
| POST | `/sos` | Ya | Kirim laporan Darurat |
| GET | `/sos` | Ya | Riwayat SOS user |
| GET | `/sos/{id}` | Ya | Detail SOS |
| POST | `/communities` | Ya | Buat komunitas (pengelola) |
| GET | `/communities/mine` | Ya | Komunitas saya |
| POST | `/communities/join` | Ya | Gabung komunitas (sudah login) |
| GET | `/communities/{id}` | Ya | Detail komunitas |
| GET | `/communities/{id}/roster` | Ya* | Lihat roster NIK |
| POST | `/communities/{id}/roster` | Ya* | Import roster |
| GET | `/communities/{id}/join-requests` | Ya* | Antrean ACC |
| POST | `/communities/{id}/join-requests/{requestId}/approve` | Ya* | Setujui join |
| POST | `/communities/{id}/join-requests/{requestId}/reject` | Ya* | Tolak join |
| GET | `/communities/{id}/safety-board` | Ya* | Papan AMAN/BUTUH_BANTUAN/BELUM_MERESPONS |
| GET | `/air-quality` | Ya | Kualitas udara |
| GET | `/faskes/nearby` | Ya | RS terdekat (DB Kemenkes; Overpass opsional) |
| GET | `/demo/status` | Ya | Status mode demo gempa |
| POST | `/demo/earthquakes` | Ya | Simulasi gempa dekat user |
| POST | `/activities` | Ya | Simpan lari/jalan selesai (jarak client) |
| GET | `/activities` | Ya | Riwayat aktivitas |
| GET | `/activities/summary` | Ya | Ringkas hari ini / minggu / total |
| PUT | `/activities/share-settings` | Ya | Saklar berbagi ke family |
| GET | `/communities/{id}/activity-board` | Ya | Papan km family (anggota) |

\* Pengelola (owner/admin) komunitas.

---

## 1. Dokumentasi

### `GET /docs`

| | |
|--|--|
| **Auth** | Tidak |
| **Fungsi** | Menampilkan Swagger UI interaktif untuk mencoba API. |

### `GET /docs/openapi.json`

| | |
|--|--|
| **Auth** | Tidak |
| **Fungsi** | Mengembalikan spesifikasi OpenAPI 3 (JSON) yang selaras dengan route. |

---

## 2. Auth & OTP

Auth memakai **nomor HP** saja. OTP dikirim WhatsApp via **Fonnte**.

### Alur register

1. `POST /auth/register` → akun dibuat + OTP WA (biasanya **belum** ada token)
2. `POST /auth/otp/verify` → `phone_verified_at` + `access_token`
3. Simpan token di secure storage client

### `POST /auth/otp/send`

| | |
|--|--|
| **Auth** | Tidak · throttle `otp` |
| **Fungsi** | Kirim atau resend kode OTP ke WA. |

**Body**

```json
{ "phone": "081234567890", "purpose": "register" }
```

`purpose`: `register` | `emergency_contact` | `login`

### `POST /auth/otp/verify`

| | |
|--|--|
| **Auth** | Tidak · throttle `otp` |
| **Fungsi** | Verifikasi kode OTP. `purpose=register` → aktifkan akun + kembalikan `access_token`. `purpose=emergency_contact` → `verification_token` untuk simpan kontak. |

**Body**

```json
{ "phone": "081234567890", "code": "123456", "purpose": "register" }
```

### `POST /auth/register`

| | |
|--|--|
| **Auth** | Tidak · throttle `register` |
| **Fungsi** | Membuat akun baru (nama, HP, password). Jika OTP wajib: kirim OTP, `token` masih `null`. |

**Body**

```json
{
  "name": "Budi Santoso",
  "phone": "081234567890",
  "password": "Password123!",
  "password_confirmation": "Password123!"
}
```

### `POST /auth/login`

| | |
|--|--|
| **Auth** | Tidak · throttle `login` |
| **Fungsi** | Login dengan HP + password → Sanctum Bearer token. |

**Body**

```json
{
  "phone": "081234567890",
  "password": "Password123!",
  "device_name": "Pixel 8"
}
```

### `GET /auth/me`

| | |
|--|--|
| **Auth** | Bearer + active |
| **Fungsi** | Profil user login (termasuk lokasi terakhir, `check_in_enabled`, status verifikasi HP). |

### `POST /auth/logout`

| | |
|--|--|
| **Auth** | Bearer + active |
| **Fungsi** | Mencabut token perangkat yang sedang dipakai. |

### `PUT /auth/password`

| | |
|--|--|
| **Auth** | Bearer + active · throttle `login` |
| **Fungsi** | Ganti password (wajib password lama). Token perangkat lain dicabut; token request ini tetap aktif. |

**Body**

```json
{
  "current_password": "passwordlama",
  "password": "passwordbaru123",
  "password_confirmation": "passwordbaru123"
}
```

---

## 3. Lokasi

Lokasi dipakai untuk matching radius gempa. User dengan lokasi lebih lama dari `LOCATION_MAX_AGE_HOURS` (default 24 jam) **tidak** di-match.

### `POST /locations`

| | |
|--|--|
| **Auth** | Bearer + active |
| **Fungsi** | Menyimpan lokasi terkini user (riwayat + `last_known_*`) dan memicu matching gempa bila relevan. |

**Body**

```json
{
  "latitude": -6.2,
  "longitude": 106.8166667,
  "accuracy_m": 12.5,
  "recorded_at": "2026-12-18T10:05:00+00:00"
}
```

### `GET /locations/latest`

| | |
|--|--|
| **Auth** | Bearer + active |
| **Fungsi** | Mengambil lokasi terakhir yang tersimpan untuk user. |

---

## 4. Gempa (BMKG / InaTEWS)

Sumber dipoll scheduler backend. Attribution BMKG wajib di app & docs.  
Mobile **tidak** memanggil feed BMKG langsung.

### `GET /earthquakes/latest`

| | |
|--|--|
| **Auth** | Bearer + active |
| **Fungsi** | Gempa terbaru yang relevan untuk user. `data` bisa `null` jika belum ada. |

### `GET /earthquakes`

| | |
|--|--|
| **Auth** | Bearer + active |
| **Fungsi** | Riwayat gempa dengan paginasi dan filter magnitudo. |

**Query:** `page`, `per_page` (max 50), `min_magnitude` (opsional)

### `GET /earthquakes/{id}`

| | |
|--|--|
| **Auth** | Bearer + active |
| **Fungsi** | Detail satu kejadian gempa (koordinat, magnitudo, kedalaman, wilayah, potency, shakemap, attribution). |

---

## 5. Device token (FCM)

### `POST /device-tokens`

| | |
|--|--|
| **Auth** | Bearer + active |
| **Fungsi** | Mendaftarkan atau memperbarui token FCM perangkat untuk push alert gempa / check-in. |

**Body**

```json
{
  "token": "fcm_registration_token",
  "platform": "android",
  "device_name": "Pixel 8",
  "app_version": "1.0.0"
}
```

`platform`: `android` | `ios`

### `DELETE /device-tokens`

| | |
|--|--|
| **Auth** | Bearer + active |
| **Fungsi** | Menonaktifkan token FCM (mis. saat logout perangkat). |

**Body**

```json
{ "token": "fcm_registration_token" }
```

---

## 6. Kontak darurat

Kontak menerima WA (Fonnte) saat SOS, BUTUH_BANTUAN, eskalasi BELUM_MERESPONS, atau check-in TIDAK / absen lama.

### `GET /emergency-contacts`

| | |
|--|--|
| **Auth** | Bearer + active |
| **Fungsi** | Daftar kontak darurat milik user. |

### `POST /emergency-contacts`

| | |
|--|--|
| **Auth** | Bearer + active |
| **Fungsi** | Menambah kontak. Jika OTP kontak wajib: verifikasi OTP ke nomor kontak dulu, lalu kirim `verification_token`. Unique `(user_id, phone)`. |

**Body**

```json
{
  "name": "Ibu Sari",
  "phone": "081298765432",
  "relationship": "ibu",
  "is_primary": true,
  "notify_on_sos": true,
  "notify_on_need_help": true,
  "verification_token": "dari_otp_verify"
}
```

### `PUT /emergency-contacts/{id}`

| | |
|--|--|
| **Auth** | Bearer + active (pemilik) |
| **Fungsi** | Mengubah data kontak darurat. |

### `DELETE /emergency-contacts/{id}`

| | |
|--|--|
| **Auth** | Bearer + active (pemilik) |
| **Fungsi** | Menghapus kontak darurat. |

---

## 7. Konfirmasi keselamatan (setelah alert gempa)

| Status | Arti |
|--------|------|
| `BELUM_MERESPONS` | Default sistem — **bukan** bukti kecelakaan |
| `AMAN` | User mengonfirmasi aman |
| `BUTUH_BANTUAN` | Picu WA ke kontak darurat (+ pengelola komunitas jika aktif) |

Setelah alert, jika tetap BELUM_MERESPONS selama `SAFETY_NO_RESPONSE_HOURS` (default **6 jam**), backend otomatis WA kontak darurat.

### `POST /safety-confirmations`

| | |
|--|--|
| **Auth** | Bearer + active · throttle `emergency_notify` |
| **Fungsi** | Menyimpan konfirmasi `AMAN` atau `BUTUH_BANTUAN` untuk suatu event gempa. |

**Body**

```json
{
  "earthquake_event_id": 42,
  "status": "AMAN",
  "latitude": -6.2,
  "longitude": 106.8166667,
  "note": null
}
```

### `GET /safety-confirmations`

| | |
|--|--|
| **Auth** | Bearer + active |
| **Fungsi** | Status konfirmasi user untuk event gempa tertentu. |

**Query:** `earthquake_event_id` (wajib)

---

## 8. Pantau kondisi (check-in harian)

UX app: **Pantau**. Scheduler membuat check-in harian (default **08:00 WIB**).

Alur absen:
1. Belum jawab **36 jam** → pengingat FCM  
2. Masih kosong **6 jam** setelah pengingat → WA kontak darurat  
3. Jawab `TIDAK` → langsung WA kontak darurat  

`enabled=false` → skip FCM/WA absen untuk user itu; pending ditandai `SKIPPED`.

### `GET /check-ins/settings`

| | |
|--|--|
| **Auth** | Bearer + active |
| **Fungsi** | Status saklar pantau per user + jadwal global. |

### `PUT /check-ins/settings`

| | |
|--|--|
| **Auth** | Bearer + active |
| **Fungsi** | Mengaktifkan/menonaktifkan pantau kondisi untuk akun ini. |

**Body:** `{ "enabled": false }`

### `GET /check-ins/pending`

| | |
|--|--|
| **Auth** | Bearer + active |
| **Fungsi** | Mengambil check-in hari ini yang masih menunggu jawaban (`data` null jika tidak ada). |

### `POST /check-ins/{id}/respond`

| | |
|--|--|
| **Auth** | Bearer + active · throttle `emergency_notify` |
| **Fungsi** | Menjawab check-in dengan `YA` atau `TIDAK` (opsional sertakan koordinat). |

**Body**

```json
{ "answer": "YA", "latitude": -6.2, "longitude": 106.8166667 }
```

---

## 9. Darurat (SOS)

UX app: label **Darurat**. Rate limit ketat. Setelah diterima, antrian WA ke kontak darurat (+ pengelola komunitas jika aktif).

### `POST /sos`

| | |
|--|--|
| **Auth** | Bearer + active · throttle `sos` |
| **Fungsi** | Membuat laporan darurat, update lokasi user, dispatch notifikasi Fonnte. |

**Body**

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
Jangan isi `earthquake_event_id` dengan `0` — biarkan `null` jika tidak terkait gempa.

**Response 201** — status awal biasanya `notifying`.

### `GET /sos`

| | |
|--|--|
| **Auth** | Bearer + active |
| **Fungsi** | Riwayat laporan SOS milik user login. |

### `GET /sos/{id}`

| | |
|--|--|
| **Auth** | Bearer + active (hanya pemilik) |
| **Fungsi** | Detail laporan + status pengiriman notifikasi ke kontak. |

Status laporan: `received` | `notifying` | `notified` | `failed` | `closed`

---

## 10. Komunitas (RT / desa / instansi)

Pengelola buat komunitas + import roster NIK. Warga join via kode.  
NIK tidak di roster → `pending_approval` (**202**) sampai di-ACC.

### Publik

#### `POST /communities/preview-join`

| | |
|--|--|
| **Auth** | Tidak · throttle `register` |
| **Fungsi** | Mengecek kode komunitas + apakah NIK ada di roster (`nik_listed` true/false). |

**Body:** `{ "code": "ID-261218-JAGARA-RT01", "nik": "3174010201900002" }`

#### `POST /communities/register`

| | |
|--|--|
| **Auth** | Tidak · throttle `register` |
| **Fungsi** | Registrasi warga baru via kode komunitas (buat akun). Listed → 201; tidak listed → 202 pending. |

**Body:** `code`, `nik`, `name`, `phone`, `password`, `password_confirmation`

### Privat

#### `POST /communities`

| | |
|--|--|
| **Auth** | Bearer + active |
| **Fungsi** | Pengelola membuat komunitas; sistem menghasilkan `code` undangan. Opsional sertakan roster awal. |

**Tipe (`type`)**

| Nilai | Alias | RT / RW | Kecamatan / desa |
|-------|-------|---------|------------------|
| `rt` | — | **`rt` wajib** | Wajib |
| `rw` | — | **`rw` wajib** | Wajib |
| `desa` / `instansi` / `other` | — | Opsional | Wajib |
| `family` | `keluarga` | **Opsional** (tidak perlu) | Opsional |

**Body contoh RT**

```json
{
  "name": "RT 05 Melati",
  "type": "rt",
  "district": "Sukajadi",
  "village": "Pasteur",
  "rt": "05",
  "rw": "02",
  "roster": [{ "nik": "3201010101010001", "name": "Budi" }]
}
```

**Body contoh keluarga (tanpa RT/RW)**

```json
{
  "name": "Keluarga Santoso",
  "type": "family",
  "roster": [{ "nik": "3201010101010001", "name": "Budi" }]
}
```

`type`: `rt` | `rw` | `desa` | `instansi` | `family` | `other` (alias request: `keluarga` → `family`)

**Format kode undangan** (tanggal `YYMMDD`, contoh `261218` = 18 Des 2026):

| Tipe | Format | Contoh |
|------|--------|--------|
| Wilayah | `ID-{YYMMDD}-{KEC}-{DES}-RT{xx}` | `ID-261218-SUKAJADI-PASTEUR-RT05` |
| Family | `ID-{YYMMDD}-FAM-{NAMA}` | `ID-261218-FAM-KELUARGA-SANTOSO` |

#### `GET /communities/mine`

| | |
|--|--|
| **Auth** | Bearer + active |
| **Fungsi** | Daftar komunitas yang dimiliki / diikuti user. |

#### `POST /communities/join`

| | |
|--|--|
| **Auth** | Bearer + active |
| **Fungsi** | Akun yang sudah login bergabung ke komunitas dengan kode + NIK (tanpa buat user baru). |

**Body:** `{ "code": "...", "nik": "..." }`

#### `GET /communities/{id}`

| | |
|--|--|
| **Auth** | Bearer + active |
| **Fungsi** | Detail komunitas (nama, kode, wilayah, peran user, dll.). |

#### `GET /communities/{id}/roster`

| | |
|--|--|
| **Auth** | Bearer + active · **pengelola** |
| **Fungsi** | Melihat daftar NIK roster komunitas. |

#### `POST /communities/{id}/roster`

| | |
|--|--|
| **Auth** | Bearer + active · **pengelola** |
| **Fungsi** | Import roster NIK (JSON body atau file CSV/TXT/XLSX/XLS/PDF). NIK 16 digit; header opsional. |

#### `GET /communities/{id}/join-requests`

| | |
|--|--|
| **Auth** | Bearer + active · **pengelola** |
| **Fungsi** | Antrean pengajuan join yang masih pending. |

#### `POST /communities/{id}/join-requests/{requestId}/approve`

| | |
|--|--|
| **Auth** | Bearer + active · **pengelola** |
| **Fungsi** | Menyetujui pengajuan; warga bisa lanjut OTP/login sesuai alur. |

#### `POST /communities/{id}/join-requests/{requestId}/reject`

| | |
|--|--|
| **Auth** | Bearer + active · **pengelola** |
| **Fungsi** | Menolak pengajuan (opsional `reason`). |

**Body opsional:** `{ "reason": "NIK tidak cocok" }`

#### `GET /communities/{id}/safety-board`

| | |
|--|--|
| **Auth** | Bearer + active · **pengelola** |
| **Fungsi** | Papan pantauan warga: ringkasan + daftar `AMAN` / `BUTUH_BANTUAN` / `BELUM_MERESPONS` untuk event gempa. |

**Query:** `earthquake_event_id` (opsional; default event relevan)

Saklar WA ke pengelola saat alert warga: `COMMUNITY_NOTIFY_MANAGERS_ON_ALERT` (default `true`).

#### `GET /communities/{id}/activity-board`

| | |
|--|--|
| **Auth** | Bearer + active · **anggota** komunitas |
| **Fungsi** | Papan gerak **family only**: total km lari/jalan anggota yang berbagi. |

**Query:** `period` = `today` \| `week` (default) \| `all`  
Bukan komunitas family → **422**. Anggota tanpa share → muncul tanpa angka jarak.

---

## 10b. Aktivitas lari/jalan (ringkas)

Bukan GPS start–stop di server. App mengirim jarak setelah sesi selesai. Default **tidak** dibagikan ke komunitas.

#### `POST /activities`

```json
{
  "type": "run",
  "distance_m": 5200,
  "duration_seconds": 1800,
  "started_at": "2026-12-18T06:00:00+07:00",
  "ended_at": "2026-12-18T06:30:00+07:00"
}
```

#### `GET /activities/summary` · `GET /activities`

Ringkasan + riwayat milik user.

#### `PUT /activities/share-settings`

`{ "enabled": true }` — izinkan komunitas **family** melihat total km di activity-board.

---

## 11. Modul kesehatan

Bukan resep/obat/telemedicine. Jarak faskes = **lurus** (Haversine), bukan rute jalan.

### `GET /air-quality`

| | |
|--|--|
| **Auth** | Bearer + active |
| **Fungsi** | Kualitas udara saat ini dari Open-Meteo (`us_aqi`, PM2.5, PM10) + kategori, warna, saran. |

**Query opsional:** `latitude`, `longitude`  
Jika kosong → pakai `last_known_*` user. Belum ada lokasi → **422**. Upstream gagal → **502**.

**Data minimal:** `aqi_us`, `category`, `color`, `advice`, `pm2_5`, `pm10`, `source`, `disclaimer`

### `GET /faskes/nearby`

| | |
|--|--|
| **Auth** | Bearer + active |
| **Fungsi** | Rumah sakit terdekat dari DB Kemenkes/SIRS. Overpass opsional untuk koreksi koordinat / tipe non-RS. |

**Query**

| Param | Aturan |
|-------|--------|
| `latitude` / `longitude` | Opsional; fallback `last_known_*` |
| `radius_m` | 500–20000, default 5000 |
| `type` | Opsional: `hospital` \| `clinic` \| `puskesmas` \| `dentist` \| `other` |

**Response:** `items[]` (`name`, `type`, lat/lon, `distance_km`, `address`, `phone`, `source`, `location_accuracy`, `kode_rs`, `region`, `facility_class`, `bed_count`), `center`, `disclaimer`

- Sumber utama: tabel `hospitals` (import CSV Kemenkes/SIRS via `php artisan jagara:import-hospitals`)
- `location_accuracy`: `approximate` (CSV) atau `osm_enriched` (kalau Overpass berhasil mencocokkan)
- Overpass down → tetap **200** dari DB (bukan 502)
- Bukan jaminan ketersediaan IGD realtime

---

## 12. Mode demo gempa

Untuk uji alert / safety / SOS **tanpa** berada di lokasi gempa BMKG sungguhan.

- Default **OFF** (`DEMO_MODE_ENABLED=false`)
- Di **production selalu off**
- Hanya menotifikasi **user pemanggil** (`source_feed=demo`), bukan broadcast radius

### `GET /demo/status`

| | |
|--|--|
| **Auth** | Bearer + active |
| **Fungsi** | Status mode demo: `enabled`, daftar `modes`, `defaults`, `user_has_location`. |

### `POST /demo/earthquakes`

| | |
|--|--|
| **Auth** | Bearer + active · throttle `demo` |
| **Fungsi** | Membuat gempa simulasi dekat user lalu (opsional) matching/notifikasi ke pemanggil saja. |

**Body opsional**

```json
{
  "mode": "near_me",
  "magnitude": 5.2,
  "offset_km": 15,
  "depth_km": 10,
  "latitude": -6.2088,
  "longitude": 106.8456,
  "sync": true
}
```

| Field | Aturan |
|-------|--------|
| `mode` | `near_me` (default) atau `clone_latest` |
| `magnitude` | 1–10 |
| `offset_km` | 0–300 |
| `depth_km` | 1–700 |
| `latitude` / `longitude` | Opsional; jika diisi, lokasi user ikut di-update |
| `sync` | Default true — matching langsung |

**CLI**

```bash
php artisan jagara:demo-earthquake {user_id} --mode=near_me --magnitude=5.0 --offset_km=15
```

(Alias: `selamet:demo-earthquake`)

---

## Jobs / scheduler (bukan HTTP, tapi terkait alur)

| Job / jadwal | Fungsi |
|--------------|--------|
| Poll BMKG/InaTEWS tiap menit | Ambil feed → dedupe → `earthquake_events` |
| Matching lokasi → FCM | Alert `earthquake_alert` ke user dalam radius |
| Eskalasi BELUM_MERESPONS | WA kontak setelah timeout |
| Check-in harian + eskalasi | Pantau kondisi YA/TIDAK |
| Antrian Fonnte | Kirim / retry WA |

CLI poll: `php artisan bmkg:poll`

---

## Yang tidak ada di API ini

Sesuai spek — **tidak** dibuat:

- Modul obat / resep / telemedicine / diagnosis  
- Tracking lari/jalan **GPS start–stop di server** (yang ada: kirim jarak selesai + board family)  
- Profil medis (golongan darah, alergi, catatan)  
- Endpoint monitoring internal BMKG untuk client  

---

## Uji

```bash
php artisan test
```

Attribution data gempa: **BMKG / InaTEWS**. Udara: **Open-Meteo**. Faskes: **Kemenkes/SIRS** (DB) + Overpass opsional.
