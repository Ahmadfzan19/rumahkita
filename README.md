# RumahKita 🏠

Aplikasi operasional rumah tangga Ahmad & Ayu — pendamping DuitKita.
**DuitKita = uang. RumahKita = rumah. Dua aplikasi, satu akun.**

- **Beranda** 🏠 — *baru di F2.5 (penanda kode "BR").* Tab pertama +
  landing saat buka aplikasi: "Perlu perhatian", "Belanja yang lagi
  jalan", "Stok sekilas", "Bulan ini", "Aksi cepat" — semuanya dari
  data yang sudah dimuat (tanpa query baru). F2.7 (penanda kode "OB"):
  "💬 Obrolan Rumah" — umpan chat catatan Ahmad/Ayu + peristiwa
  turunan (daftar selesai + stok habis). F2.9 (penanda kode "F29"):
  "🍳 Masak apa hari ini?" — saran masakan dari stok yang ada (15
  resep di kode, tanpa tabel baru) + "Buat daftar belanja" untuk
  bahan yang kurang.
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
- **Stok** 📦 — *jadi di Fase 2 (penanda kode "F2").* Tiga layar dalam
  satu tab (pemilih segmen di atas): 🥕 Dapur (stok dapur + kedaluwarsa
  + jumlah + lokasi + status Aman/Segera/Kedaluwarsa/Menipis + tandai
  habis + "＋ Belanja"), 🧰 Barang (inventaris + tanggal beli + garansi
  + harga beli sebagai catatan + "🔧 ＋ Servis"), 🔧 Servis (jadwal
  servis berkala + "✓ Sudah dilakukan" menggeser tanggal berikutnya
  satu siklus). Alur Belanja ↔ Stok: bahan yang sudah dibeli di arsip
  bisa masuk Stok lewat tombol "＋ Stok" (digabung bila namanya sudah
  ada); bahan stok yang habis bisa masuk daftar belanja lewat
  "＋ Belanja". Umpan Ingat otomatis dari stok (kedaluwarsa ≤7 hari,
  servis ≤14 hari, garansi ≤30 hari) — dihitung saat tampilan dibuka,
  bukan baris tersimpan.
  F2.1 (penanda kode "F21"): temuan uji live Fase 2 — tombol "🗑 Hapus" di
  tiap entri Arsip (daftar tanpa bahan ber-harga sebelumnya tidak punya
  jalur hapus; memakai modal + logika R41); label garansi "Segera
  berakhir"; judul dialog Selesai memakai snapshot nama daftar (tidak
  berkedip ke daftar berikutnya); lokasi + satuan stok terbukti benar
  lewat tes event DOM — temuan live A/B adalah artefak isi-otomasi,
  bukan bug aplikasi.
  F2.2 (penanda kode "F22"): tombol "🥕 Masukkan semua ke Stok" di
  detail tiap daftar arsip — sekali ketuk, semua bahan yang sudah
  dibeli masuk Stok (modal konfirmasi dulu dengan pratinjau: mana yang
  digabung ke stok yang ada, mana yang baru; bahan belum dibeli
  dilewati; tombol nonaktif bila tidak ada bahan yang dibeli). Ketuk
  kedua = tambah lagi, seperti "＋ Stok" per item.
  F2.3 (penanda kode "F23"): tombol "📷 Scan struk" di daftar belanja
  aktif — foto struk, fungsi `ai-scan-receipt` DuitKita yang sudah ada
  (proyek Supabase yang sama, tanpa kunci API di kode klien) membacanya,
  lalu pratinjau mencocokkan tiap baris struk ke bahan daftar
  (konservatif: semua kata nama bahan harus muncul di nama struk).
  "Terapkan" mencentang + mengisi harga lewat jalur yang sudah ada
  (`toggleItem`/`savePrice`); baris yang tidak cocok bisa dicocokkan
  manual atau ditambah sebagai bahan baru. Batas AI: 30 kali per 6 jam
  per akun, dipakai bersama fitur AI DuitKita.
  F2.4 (penanda kode "F24"): rapikan UI tab Stok — baris stok/barang/
  servis jadi list yang tenang (nama + jumlah/lokasi + lencana);
  kontrol edit (jumlah, satuan, tanggal, "Habis", "＋ Belanja", garansi,
  "Sudah dilakukan") hanya muncul saat baris diketuk (satu baris
  terbuka); form tambah Dapur dirapikan (nama full-width, jumlah +
  satuan + lokasi sebaris, tanggal di baris sendiri); satuan "bebas"
  tidak ditampilkan di baris ringkas (sudah disembunyikan `fmtQty`).
  F2.5 (penanda kode "BR"): tab 🏠 Beranda baru — tab pertama + landing
  saat buka aplikasi: "Perlu perhatian" (logika Ingat yang sama, maks
  5 baris + "Lihat semua di Ingat"), "Belanja yang lagi jalan" (daftar
  aktif + "n dari m terbeli" + total sementara + Lanjutkan + Scan struk;
  tanpa daftar aktif: "+ Daftar baru"), "Stok sekilas" (total • menipis
  • segera kedaluwarsa), "Bulan ini" (total bulan berjalan dari
  ringkasan R6), "Aksi cepat" (+ Daftar baru, Scan struk, Tambah stok).
  Tab Ingat tetap ada (detail pengingat). Modal scan struk pindah ke
  level aplikasi supaya scan dari Beranda menampilkan pratinjau.
  F2.6 (penanda kode "F26"): rapikan UI Beranda — "Bulan ini" dua
  baris (bulan + total, lalu hitungan) tanpa potongan di lebar HP;
  empty state "Perlu perhatian" ringkas; daftar perhatian berisi
  bergaris kiri amber; kartu belanja "Lanjutkan" full-width di atas,
  Scan tenang di bawahnya; "Aksi cepat" grid 3 kolom ikon-di-atas-
  label; "Stok sekilas" tanpa potongan. Perilaku tidak berubah.
- **Menu** 🍳 — *segera (Fase 3).*
- **Dokumen** 🗂️ — *segera (Fase 4).*
- **Ingat** 🔔 — momen keluarga + pengingat; umpan otomatis dari Stok
  sudah menyala (kedaluwarsa, garansi, servis); Dokumen menyusul Fase 4.

## Status

**Fase 2 — Stok** (tab Stok nyata + umpan Ingat dari stok). Lihat `NOTE`
di `~/workspace/rumahkita/NOTE-FASE-2.md` (bukan di repo) untuk catatan
pembangunan dan status verifikasi. Fase 1: lihat
`~/workspace/rumahkita/NOTE-FASE-1.md`.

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
**Fase 2:** jalankan juga `sql/004_stok_fase2.sql` (uji rollback dulu)
— membuat tiga tabel baru `rk_pantry_items`, `rk_items`,
`rk_service_cycles` + index + RLS + GRANT ke `authenticated` +
penambahan ke publikasi Realtime. Terapkan 004 SEBELUM uji live Fase 2
(aplikasi tahan bila tabel belum ada — tab Stok tampil kosong dengan
petunjuk berkas SQL — tapi stok tidak bisa tersimpan sampai 004
diterapkan). **F2.7:** jalankan juga `sql/005_obrolan_rumah.sql`
(uji rollback dulu) — membuat satu tabel baru `rk_messages` + index +
RLS + GRANT ke `authenticated` + penambahan ke publikasi Realtime.
Terapkan 005 SEBELUM uji live F2.7 (aplikasi tahan bila tabel belum ada
— umpan tetap menampilkan peristiwa turunan, composer dinonaktifkan
dengan petunjuk — tapi catatan tidak bisa terkirim sampai 005
diterapkan). **F2.8:** jalankan juga `sql/006_foto_barang_struk.sql`
(uji rollback dulu) — menambah kolom `photo_path` (nullable) di
`rk_pantry_items` + `receipt_photo_path` (nullable) di
`rk_shopping_lists`, membuat bucket Storage PRIVAT `rk-photos` +
empat policy di `storage.objects` (SELECT/INSERT/UPDATE/DELETE, hanya
`authenticated`, hanya path yang folder pertamanya = household user).
Terapkan 006 SEBELUM uji live F2.8 (aplikasi tahan bila kolom/bucket
belum ada — tambah stok + scan tetap jalan tanpa foto).

## Pengembangan

Fase 2 (Stok), Fase 3 (Menu), Fase 4 (Dokumen) mengikuti dokumen
rancangan `FEATURE-rumahkita_6_wpj1.pdf` — masing-masing fase berhenti
di titik yang sudah berguna.
