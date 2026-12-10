-- ============================================================================
-- RumahKita — Fase 2: Stok dapur + inventaris barang + jadwal servis
-- ============================================================================
-- TUJUAN
--   Tiga tabel baru untuk modul Stok (dokumen rancangan seksi 5):
--     rk_pantry_items   — stok dapur: nama, jumlah + satuan, lokasi,
--                          tanggal masuk, tanggal kedaluwarsa (opsional),
--                          status active/finished.
--     rk_items          — inventaris barang rumah: nama, kategori,
--                          tanggal beli, harga beli (CATATAN saja — BUKAN
--                          data keuangan), garansi sampai tanggal, tempat
--                          simpan, foto nota (path saja, berkasnya di
--                          bucket Fase 4), catatan.
--     rk_service_cycles — jadwal servis berkala: nama, barang terkait
--                          (opsional), siklus tiap N bulan, tanggal terakhir
--                          dilakukan, tanggal berikutnya (dihitung aplikasi
--                          & disimpan, diperbarui saat "dilakukan").
--   Umpan Ingat (kedaluwarsa stok, garansi, servis) TIDAK memakai tabel
--   baru — dihitung di frontend dari ketiga tabel ini (dokumen seksi 7).
--
-- ATURAN KERAS (mengikat, dari dokumen rancangan seksi 2):
--   1. Berkas ini HANYA MENAMBAH: CREATE TABLE rk_*, CREATE INDEX,
--      CREATE POLICY untuk tabel itu sendiri.
--   2. DILARANG: ALTER / DROP / UPDATE atas tabel, fungsi, atau policy
--      DuitKita yang sudah ada — dan atas tabel rk_* Fase 1 yang sudah
--      ada (rk_shopping_lists, rk_shop_items, rk_staples, rk_moments).
--      Berkas ini tidak menyentuh objek apa pun di luar tiga tabel baru.
--   3. RLS AKTIF sejak baris pertama; TIDAK ADA policy untuk anon.
--      Hanya role `authenticated` yang bisa membaca/menulis, dan hanya
--      baris dengan household_id = public.current_household_id().
--   4. GRANT + publikasi Realtime WAJIB ada di berkas yang sama
--      (pelajaran Fase 1: tanpa GRANT, PostgREST menolak dengan 42501
--      walau policy RLS sudah benar).
--
-- CARA MENERAPKAN (parent, lewat dashboard Supabase — SQL Editor):
--   1. UJI ROLLBACK DULU: jalankan seluruh berkas di dalam
--      BEGIN; ... ROLLBACK; dan baca hasilnya sebelum commit.
--   2. Bila uji lolos, jalankan sekali lagi tanpa ROLLBACK.
--   3. Berkas ini idempotent (IF NOT EXISTS / DO-block): aman
--      dijalankan ulang bila terputus di tengah jalan.
--   4. Verifikasi: lihat daftar periksa di akhir berkas.
--
-- CATATAN SKEMA (penyimpangan kecil dari dokumen, disengaja):
--   - id memakai uuid (gen_random_uuid()) — pola Postgres standar,
--     sama seperti tabel Fase 1 (bukan teks buatan klien).
--   - Kolom created_by_name / created_at mengikuti pola Fase 1 agar UI
--     bisa menunjukkan "siapa yang mengisi" tanpa lookup tambahan.
--   - rk_pantry_items.finished_at (timestamptz, nullable): TIDAK ada di
--     dokumen — ditambahkan supaya daftar "Sudah habis" (riwayat stok)
--     bisa diurutkan berdasarkan kapan bahan ditandai habis. Diisi
--     aplikasi saat status berubah ke 'finished', NULL bila aktif.
--   - rk_items.photo_path hanya menyimpan path (teks); unggah berkasnya
--     memakai bucket rk-documents di Fase 4. Kolom ini boleh tetap NULL
--     sampai saat itu.
--   - rk_service_cycles.next_due_on dihitung aplikasi dari
--     last_done_on + interval_months lalu disimpan (sesuai dokumen);
--     bila last_done_on NULL, next_due_on juga NULL sampai siklus
--     pertama kali ditandai dilakukan.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. rk_pantry_items — stok dapur
--    status: 'active' (masih ada) | 'finished' (sudah habis / terpakai)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.rk_pantry_items (
  id            uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  household_id  text        NOT NULL,
  name          text        NOT NULL,
  qty           numeric     NOT NULL DEFAULT 1,
  unit          text        NOT NULL DEFAULT 'bebas',
  location      text        NOT NULL DEFAULT 'Lemari dapur',
  added_on      date        NOT NULL DEFAULT CURRENT_DATE,
  expires_on    date,
  status        text        NOT NULL DEFAULT 'active'
                CHECK (status IN ('active', 'finished')),
  finished_at   timestamptz,
  created_by    text        NOT NULL,
  created_by_name text      NOT NULL DEFAULT '',
  created_at    timestamptz NOT NULL DEFAULT now()
);

-- ----------------------------------------------------------------------------
-- 2. rk_items — inventaris barang rumah & elektronik
--    price_note: harga beli sebagai CATATAN (bukan transaksi keuangan).
--    warranty_until: garansi berakhir tanggal (nullable = tanpa garansi).
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.rk_items (
  id            uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  household_id  text        NOT NULL,
  name          text        NOT NULL,
  category      text        NOT NULL DEFAULT 'Lainnya',
  bought_on     date,
  price_note    numeric,
  warranty_until date,
  location      text        NOT NULL DEFAULT '',
  photo_path    text,
  note          text        NOT NULL DEFAULT '',
  created_by    text        NOT NULL,
  created_by_name text      NOT NULL DEFAULT '',
  created_at    timestamptz NOT NULL DEFAULT now()
);

-- ----------------------------------------------------------------------------
-- 3. rk_service_cycles — jadwal servis berkala
--    item_id: barang terkait (opsional; bila barang dihapus, siklus
--    tetap ada tanpa tautan — ON DELETE SET NULL).
--    next_due_on: dihitung & disimpan aplikasi (lihat catatan di atas).
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.rk_service_cycles (
  id            uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  household_id  text        NOT NULL,
  item_id       uuid        REFERENCES public.rk_items (id) ON DELETE SET NULL,
  name          text        NOT NULL,
  interval_months int       NOT NULL DEFAULT 3 CHECK (interval_months > 0),
  last_done_on  date,
  next_due_on   date,
  created_by    text        NOT NULL,
  created_by_name text      NOT NULL DEFAULT '',
  created_at    timestamptz NOT NULL DEFAULT now()
);

-- ----------------------------------------------------------------------------
-- Indeks (baca cepat per household / per tanggal penting)
-- ----------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS rk_pantry_household_idx
  ON public.rk_pantry_items (household_id, status);
CREATE INDEX IF NOT EXISTS rk_pantry_expires_idx
  ON public.rk_pantry_items (household_id, expires_on);
CREATE INDEX IF NOT EXISTS rk_inv_household_idx
  ON public.rk_items (household_id);
CREATE INDEX IF NOT EXISTS rk_inv_warranty_idx
  ON public.rk_items (household_id, warranty_until);
CREATE INDEX IF NOT EXISTS rk_cycles_household_idx
  ON public.rk_service_cycles (household_id, next_due_on);
CREATE INDEX IF NOT EXISTS rk_cycles_item_idx
  ON public.rk_service_cycles (item_id);

-- ----------------------------------------------------------------------------
-- RLS: aktif + satu policy FOR ALL per tabel (peran setara).
-- TIDAK ADA policy untuk anon: anon tidak bisa membaca/menulis apa pun.
-- Pola household mengikuti Fase 1:
--   household_id = public.current_household_id()
-- (fungsi itu TIDAK diubah oleh berkas ini — hanya dibaca.)
-- ----------------------------------------------------------------------------
ALTER TABLE public.rk_pantry_items   ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.rk_items          ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.rk_service_cycles ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'rk_pantry_items'
      AND policyname = 'rk_pantry_household_all'
  ) THEN
    CREATE POLICY rk_pantry_household_all ON public.rk_pantry_items
      FOR ALL TO authenticated
      USING (household_id = public.current_household_id())
      WITH CHECK (household_id = public.current_household_id());
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'rk_items'
      AND policyname = 'rk_items_household_all'
  ) THEN
    CREATE POLICY rk_items_household_all ON public.rk_items
      FOR ALL TO authenticated
      USING (household_id = public.current_household_id())
      WITH CHECK (household_id = public.current_household_id());
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'rk_service_cycles'
      AND policyname = 'rk_cycles_household_all'
  ) THEN
    CREATE POLICY rk_cycles_household_all ON public.rk_service_cycles
      FOR ALL TO authenticated
      USING (household_id = public.current_household_id())
      WITH CHECK (household_id = public.current_household_id());
  END IF;
END $$;

-- ----------------------------------------------------------------------------
-- GRANT + Realtime (PELAJARAN FASE 1 — wajib di berkas yang sama)
-- Tanpa GRANT ke role authenticated, baca/tulis ditolak dengan
-- "permission denied for table rk_*" (42501) walau policy RLS benar.
-- Idempotent: GRANT aman dijalankan ulang; penambahan ke publikasi
-- dijaga DO-block yang memeriksa pg_publication_tables dulu.
-- ----------------------------------------------------------------------------
GRANT SELECT, INSERT, UPDATE, DELETE ON public.rk_pantry_items TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.rk_items TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.rk_service_cycles TO authenticated;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'rk_pantry_items') THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.rk_pantry_items;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'rk_items') THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.rk_items;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'rk_service_cycles') THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.rk_service_cycles;
  END IF;
END $$;

-- ----------------------------------------------------------------------------
-- Verifikasi cepat setelah apply (jalankan manual di SQL Editor):
--   SELECT tablename FROM pg_tables
--     WHERE schemaname = 'public' AND tablename LIKE 'rk_%' ORDER BY 1;
--   -- harus 7 baris (4 Fase 1 + 3 Fase 2).
--   SELECT tablename, policyname, roles, cmd FROM pg_policies
--     WHERE schemaname = 'public' AND tablename IN
--       ('rk_pantry_items', 'rk_items', 'rk_service_cycles') ORDER BY 1;
--   -- harus 3 policy, semuanya roles = {authenticated}.
--   SELECT grantee, privilege_type FROM information_schema.role_table_grants
--     WHERE table_schema = 'public' AND table_name IN
--       ('rk_pantry_items', 'rk_items', 'rk_service_cycles')
--     AND grantee = 'authenticated' ORDER BY 1, 2;
--   -- harus 12 baris (3 tabel x SELECT/INSERT/UPDATE/DELETE).
--   SELECT tablename FROM pg_publication_tables
--     WHERE pubname = 'supabase_realtime' AND tablename LIKE 'rk_%' ORDER BY 1;
--   -- harus 7 baris (4 Fase 1 + 3 Fase 2).
--   SELECT COUNT(*) FROM public.rk_pantry_items;  -- 0 untuk data lama
--   SELECT COUNT(*) FROM public.rk_items;         -- 0 untuk data lama
--   SELECT COUNT(*) FROM public.rk_service_cycles; -- 0 untuk data lama
-- ----------------------------------------------------------------------------

-- ----------------------------------------------------------------------------
-- CATATAN PENERAPAN (penting):
--   Aplikasi Fase 2 SUDAH di-deploy sebelum migrasi ini diterapkan.
--   Aplikasi dirancang tahan terhadap itu: pemuatan stok dibungkus
--   try/catch — bila tabel belum ada (error 42P01), tab Stok tampil
--   kosong/ramah (bukan crash) dan Ingat tetap jalan dengan momen saja.
--   Yang gagal hanya penyimpanan stok (toast "Gagal menyimpan") sampai
--   migrasi ini diterapkan. Jadi: terapkan migrasi ini SEBELUM uji live
--   Fase 2 (pola yang sama seperti pra-migrasi R3/R5).
-- ----------------------------------------------------------------------------
