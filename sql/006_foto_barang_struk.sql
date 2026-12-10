-- ============================================================================
-- RumahKita — F2.8: Foto barang & struk tersimpan
-- ============================================================================
-- TUJUAN
--   Dua kolom baru + satu bucket Storage privat untuk seksi foto:
--     rk_pantry_items.photo_path       — path foto stok di bucket
--     rk_shopping_lists.receipt_photo_path — path foto struk di bucket
--     bucket rk-photos (PRIVAT)       — foto barang + foto struk
--   Foto TIDAK PERNAH jadi URL publik: aplikasi menampilkannya lewat
--   signed URL (createSignedUrl, 1 jam). Path memakai household_id
--   sebagai folder pertama supaya policy Storage bisa membatasi per
--   household: <household_id>/pantry/<id>.jpg dan
--   <household_id>/receipts/<list_id>.jpg.
--
-- ATURAN KERAS (mengikat, dari dokumen rancangan seksi 2):
--   1. Berkas ini HANYA MENAMBAH: dua ADD COLUMN, satu INSERT bucket,
--      empat CREATE POLICY di storage.objects.
--   2. DILARANG: ALTER / DROP / UPDATE atas tabel, fungsi, atau policy
--      DuitKita yang sudah ada — dan atas tabel rk_* Fase 1/2/F2.7 yang
--      sudah ada (rk_shopping_lists, rk_shop_items, rk_staples,
--      rk_moments, rk_pantry_items, rk_items, rk_service_cycles,
--      rk_messages). Berkas ini tidak mengubah isi atau struktur
--      tabel-tabel itu — hanya MENAMBAH satu kolom nullable ke dua
--      tabel di antaranya (kolom baru boleh NULL; baris lama tidak
--      berubah).
--   3. Bucket PRIVAT (public = false); TIDAK ADA policy untuk anon.
--      Hanya role `authenticated` yang bisa baca/tulis, dan hanya path
--      yang folder pertamanya = household user sendiri.
--   4. Aplikasi dirancang tahan pra-migrasi: bila kolom/bucket belum
--      ada, tambah stok + scan struk tetap jalan tanpa foto (try/catch
--      di aplikasi; upload yang gagal karena bucket/kolom belum ada
--      dilewati diam-diam).
--
-- CARA MENERAPKAN (parent, lewat dashboard Supabase — SQL Editor):
--   1. UJI ROLLBACK DULU: jalankan seluruh berkas di dalam
--      BEGIN; ... ROLLBACK; dan baca hasilnya sebelum commit.
--   2. Bila uji lolos, jalankan sekali lagi tanpa ROLLBACK.
--   3. Berkas ini idempotent (IF NOT EXISTS / ON CONFLICT DO NOTHING /
--      DO-block): aman dijalankan ulang bila terputus di tengah jalan.
--   4. Verifikasi: lihat daftar periksa di akhir berkas.
--
-- RISIKO UTAMA (baca sebelum apply):
--   Policy Storage adalah bagian paling rawan salah di berkas ini.
--   Bila upload foto ditolak live ("new row violates row-level
--   security" / 403) atau foto tidak bisa dibuka, policy di bawah ini
--   yang pertama dicurigai — BUKAN kode aplikasi. Perbandingan folder
--   memakai `public.current_household_id()::text` (cast eksplisit):
--   fungsi itu mengembalikan household dari profiles.auth.uid();
--   household_id di tabel rk_* bertipe text, jadi cast ini yang
--   membuat perbandingan folder (text) dengan hasil fungsi selalu
--   cocok tipenya. `storage.foldername(name)` adalah fungsi bawaan
--   Storage Supabase (mengembalikan array folder dari path).
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Kolom path foto (nullable — baris lama tidak berubah)
-- ----------------------------------------------------------------------------
ALTER TABLE public.rk_pantry_items
  ADD COLUMN IF NOT EXISTS photo_path text;

ALTER TABLE public.rk_shopping_lists
  ADD COLUMN IF NOT EXISTS receipt_photo_path text;

-- ----------------------------------------------------------------------------
-- 2. Bucket rk-photos (PRIVAT) — hanya gambar, maks 10 MB per file
--    (aplikasi selalu mengompres ke JPEG 768px/0.65 dulu, jadi file
--    nyata jauh di bawah batas ini).
--    ON CONFLICT DO NOTHING: bila bucket sudah ada (mis. berkas
--    dijalankan ulang), pengaturannya TIDAK diubah.
-- ----------------------------------------------------------------------------
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES ('rk-photos', 'rk-photos', false, 10485760, ARRAY['image/jpeg', 'image/png', 'image/webp'])
ON CONFLICT (id) DO NOTHING;

-- ----------------------------------------------------------------------------
-- 3. Policy RLS di storage.objects (bucket rk-photos saja)
--    RLS di storage.objects SUDAH aktif bawaan Supabase; berkas ini
--    hanya menambah empat policy untuk bucket ini. TIDAK ADA policy
--    untuk anon: anon tidak bisa membaca/menulis foto apa pun.
--    UPDATE dibutuhkan karena aplikasi memakai upsert (scan ulang
--    menimpa foto struk lama di path yang sama).
-- ----------------------------------------------------------------------------
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'storage' AND tablename = 'objects'
      AND policyname = 'rk_photos_select'
  ) THEN
    CREATE POLICY rk_photos_select ON storage.objects
      FOR SELECT TO authenticated
      USING (bucket_id = 'rk-photos'
        AND (storage.foldername(name))[1] = public.current_household_id()::text);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'storage' AND tablename = 'objects'
      AND policyname = 'rk_photos_insert'
  ) THEN
    CREATE POLICY rk_photos_insert ON storage.objects
      FOR INSERT TO authenticated
      WITH CHECK (bucket_id = 'rk-photos'
        AND (storage.foldername(name))[1] = public.current_household_id()::text);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'storage' AND tablename = 'objects'
      AND policyname = 'rk_photos_update'
  ) THEN
    CREATE POLICY rk_photos_update ON storage.objects
      FOR UPDATE TO authenticated
      USING (bucket_id = 'rk-photos'
        AND (storage.foldername(name))[1] = public.current_household_id()::text)
      WITH CHECK (bucket_id = 'rk-photos'
        AND (storage.foldername(name))[1] = public.current_household_id()::text);
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'storage' AND tablename = 'objects'
      AND policyname = 'rk_photos_delete'
  ) THEN
    CREATE POLICY rk_photos_delete ON storage.objects
      FOR DELETE TO authenticated
      USING (bucket_id = 'rk-photos'
        AND (storage.foldername(name))[1] = public.current_household_id()::text);
  END IF;
END $$;

-- ----------------------------------------------------------------------------
-- Verifikasi cepat setelah apply (jalankan manual di SQL Editor):
--   SELECT id, name, public, file_size_limit FROM storage.buckets
--     WHERE id = 'rk-photos';
--   -- harus 1 baris: rk-photos | rk-photos | false | 10485760.
--   SELECT policyname, cmd, roles FROM pg_policies
--     WHERE schemaname = 'storage' AND tablename = 'objects'
--       AND policyname LIKE 'rk_photos%' ORDER BY 1;
--   -- harus 4 baris (select/insert/update/delete), roles {authenticated}.
--   SELECT column_name, data_type FROM information_schema.columns
--     WHERE table_schema = 'public' AND table_name = 'rk_pantry_items'
--       AND column_name = 'photo_path';
--   -- harus 1 baris: photo_path | text.
--   SELECT column_name, data_type FROM information_schema.columns
--     WHERE table_schema = 'public' AND table_name = 'rk_shopping_lists'
--       AND column_name = 'receipt_photo_path';
--   -- harus 1 baris: receipt_photo_path | text.
--   SELECT COUNT(*) FROM storage.objects WHERE bucket_id = 'rk-photos';
--   -- harus 0 (belum ada foto).
-- ----------------------------------------------------------------------------

-- ----------------------------------------------------------------------------
-- CATATAN PENERAPAN (penting):
--   Aplikasi F2.8 SUDAH di-deploy sebelum migrasi ini diterapkan.
--   Aplikasi dirancang tahan terhadap itu: upload foto dibungkus
--   try/catch — bila bucket/kolom belum ada, tambah stok + scan struk
--   tetap jalan tanpa foto (hanya foto yang dilewati). Jadi: terapkan
--   migrasi ini SEBELUM uji live F2.8 (pola yang sama seperti
--   pra-migrasi R3/R5/Fase 2/F2.7).
-- ----------------------------------------------------------------------------
