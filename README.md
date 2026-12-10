# RumahKita 🏠

Aplikasi operasional rumah tangga Ahmad & Ayu — pendamping DuitKita.
**DuitKita = uang. RumahKita = rumah. Dua aplikasi, satu akun.**

- **Belanja** 🛒 — daftar belanja bersama (real-time), Langganan, arsip, hapus daftar.
  Tampilan R2: latar hangat, tambah cepat satu baris, label bagian ber-emoji.
  R3: harga per bahan saat dicentang, total otomatis, arsip jadi catatan
  belanja (bahan + harga + total), petunjuk "terakhir Rp X".
  R4: tombol Arsip pindah ke baris pemilih daftar — selalu kelihatan
  walau tidak ada daftar aktif; satuan "papan" ditambahkan.
  R4 (Riwayat harga; penanda kode "RH"): tampilan "📈 Riwayat harga" —
  harga terbaru per bahan + selisih vs sebelumnya + entri tanggal/daftar;
  empty state tidak tampil sebelum data selesai dimuat.
  R4.1 (penanda kode "R41"): baris atas tenang — "+ Daftar baru" satu-satunya
  aksi utama full-width, Arsip + Riwayat harga tombol kecil tenang;
  riwayat dikelompokkan per daftar (satu section per daftar + total)
  dengan tombol hapus per section arsip (konfirmasi dulu).
  R5 (brand per bahan; penanda kode "R5"): kolom brand saat centang
  (di samping harga, opsional, ada saran dari brand sebelumnya);
  brand tampil di riwayat per daftar + arsip; badge "★ termurah" di
  harga termurah per bahan; petunjuk "terakhir" ikut menampilkan brand.
  R5.1 (penanda kode "R51"): petunjuk "terakhir" langsung update tanpa
  reload — setelah simpan harga/brand, centang/batalkan, hapus bahan,
  selesai belanja, atau hapus daftar, petunjuk dimuat ulang dari DB.
  R5.2 (penanda kode "R52"): baris bahan yang sudah dibeli jadi dua
  baris (centang + nama + hapus; Harga + brand) dan tombol "+ Langganan"
  pindah ke baris sendiri — kolom brand tidak lagi kejepit tombol.
  R6 (penanda kode "R6"): di atas tampilan "📈 Riwayat harga", kartu
  ringkasan belanja bulanan (satu kartu per bulan: total + jumlah daftar
  + jumlah bahan ada harga) dan kartu "🏆 Paling sering dibeli" (top 5
  bahan: jumlah pembelian + total yang dihabiskan) — keduanya dari data
  riwayat yang sama, tanpa query baru.
  R6.1 (penanda kode "R61"): hanya bulan terbaru tampil sebagai kartu
  penuh; bulan-bulan lama masuk lipatan "📅 Bulan sebelumnya" (default
  tertutup) supaya ringkasan tidak menumpuk ke bawah — bila hanya ada
  satu bulan, lipatan tidak tampil sama sekali.
- **Menu** 🍳 — *segera (Fase 3).*
- **Stok** 📦 — *segera (Fase 2).*
- **Dokumen** 🗂️ — *segera (Fase 4).*
- **Ingat** 🔔 — momen keluarga + pengingat (umpan otomatis menyusul Fase 2/4).

## Status

**Fase 1 — MVP** (kerangka + Belanja + Ingat dasar). Lihat `NOTE` di
`~/workspace/rumahkita/NOTE-FASE-1.md` (bukan di repo) untuk catatan
pembangunan dan status verifikasi.

## Teknologi

Satu berkas `index.html` — Alpine.js + Tailwind + Supabase JS via CDN
(pola yang sama dengan DuitKita). Backend: proyek Supabase "duitkita"
yang sama (Auth + Postgres tabel `rk_*`). Tanpa Edge Function baru.
Hosting: GitHub Pages — https://ahmdfzan19.github.io/rumahkita

## Batas wilayah (mengikat)

1. RumahKita **TIDAK PERNAH** menulis ke tabel keuangan DuitKita.
   Jembatan ke DuitKita hanya berupa tombol lompat + "Catat ke DuitKita"
   versi **salin teks** (pengguna menempel sendiri di Catat Cepat
   DuitKita dan menyimpan di sana).
2. Data RumahKita hidup di tabel `rk_*` — menghapusnya tidak
   menyentuh DuitKita sedikit pun.
3. Hanya Ahmad dan Ayu. Tanpa registrasi publik; akun lain ditolak
   di level RLS.

## Menyiapkan database (dilakukan sekali, oleh parent)

Jalankan `sql/001_rumahkita_fase1.sql` di SQL Editor Supabase
(proyek "duitkita") — **uji rollback dulu** (`BEGIN; ... ROLLBACK;`),
baca hasilnya, baru jalankan tanpa rollback. Berkas itu hanya
`CREATE TABLE` + `CREATE POLICY` + `GRANT` + penambahan ke publikasi
Realtime untuk tabel `rk_*`; tidak ada `ALTER`/`DROP`/`UPDATE` atas
objek DuitKita. **R3:** jalankan juga `sql/002_harga_per_item.sql`
(uji rollback dulu) — hanya menambah satu kolom `price` (nullable)
di `rk_shop_items`; tanpa GRANT/RLS/publikasi baru. Terapkan 002
SEBELUM uji live R3 (aplikasi tahan bila kolom belum ada, tapi harga
tidak bisa tersimpan sampai 002 diterapkan). **R5:** jalankan juga
`sql/003_brand_per_item.sql` (uji rollback dulu) — hanya menambah satu
kolom `brand` (text, nullable) di `rk_shop_items`; tanpa GRANT/RLS/
publikasi baru. Terapkan 003 SEBELUM uji live R5 (aplikasi tahan bila
kolom belum ada — riwayat + petunjuk terakhir tetap tampil tanpa
brand — tapi brand tidak bisa tersimpan sampai 003 diterapkan).

## Pengembangan

Fase 2 (Stok), Fase 3 (Menu), Fase 4 (Dokumen) mengikuti dokumen
rancangan `FEATURE-rumahkita_6_wpj1.pdf` — masing-masing fase berhenti
di titik yang sudah berguna.
