-- ============================================================================
-- RumahKita — F2.7: Obrolan Rumah (catatan Ahmad & Ayu)
-- ============================================================================
-- TUJUAN
--   Satu tabel baru untuk seksi "💬 Obrolan Rumah" di Beranda:
--     rk_messages — catatan singkat antar penghuni rumah (Ahmad & Ayu),
--                    ditambah umpan peristiwa turunan yang TIDAK memakai
--                    tabel (daftar belanja selesai + stok ditandai habis
--                    dihitung di frontend dari data yang sudah ada).
--   Catatan tersimpan: pengirim (id + nama), jenis, teks, waktu kirim.
--   Realtime: insert rk_messages disiarkan supaya catatan muncul live
--   di HP satunya tanpa reload (channel rk-chat di aplikasi).
--
-- ATURAN KERAS (mengikat, dari dokumen rancangan seksi 2):
--   1. Berkas ini HANYA MENAMBAH: CREATE TABLE rk_messages, CREATE
--      INDEX, CREATE POLICY untuk tabel itu sendiri.
--   2. DILARANG: ALTER / DROP / UPDATE atas tabel, fungsi, atau policy
--      DuitKita yang sudah ada — dan atas tabel rk_* Fase 1/2 yang
--      sudah ada (rk_shopping_lists, rk_shop_items, rk_staples,
--      rk_moments, rk_pantry_items, rk_items, rk_service_cycles).
--      Berkas ini tidak menyentuh objek apa pun di luar rk_messages.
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
-- CATATAN SKEMA (penyimpangan kecil dari rencana, disengaja):
--   - household_id / sender_id memakai text (BUKAN uuid) — mengikuti
--     pola semua tabel rk_* yang sudah ada (001, 004): household_id
--     text, created_by text. Aplikasi mengirim id sebagai teks.
--   - kind memakai CHECK (kind = 'note') — hari ini hanya catatan
--     yang ditulis; peristiwa turunan TIDAK disimpan ke tabel, jadi
--     tidak butuh jenis lain. Bila nanti ada jenis catatan lain,
--     CHECK ini yang diubah (bukan tabel baru).
--   - sender_name disimpan di baris (seperti created_by_name di tabel
--     lain) supaya bubble bisa menunjukkan nama tanpa lookup tambahan.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. rk_messages — catatan obrolan rumah
--    kind: 'note' (catatan singkat Ahmad/Ayu). Peristiwa otomatis
--    (daftar selesai, stok habis) TIDAK disimpan di sini.
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.rk_messages (
  id            uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  household_id  text        NOT NULL,
  sender_id     text,
  sender_name   text        NOT NULL DEFAULT '',
  kind          text        NOT NULL DEFAULT 'note'
                CHECK (kind = 'note'),
  text          text        NOT NULL,
  created_at    timestamptz NOT NULL DEFAULT now()
);

-- ----------------------------------------------------------------------------
-- Indeks (baca cepat per household / terbaru dulu)
-- ----------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS rk_messages_household_idx
  ON public.rk_messages (household_id, created_at DESC);

-- ----------------------------------------------------------------------------
-- RLS: aktif + satu policy FOR ALL (peran setara).
-- TIDAK ADA policy untuk anon: anon tidak bisa membaca/menulis apa pun.
-- Pola household mengikuti Fase 1:
--   household_id = public.current_household_id()
-- (fungsi itu TIDAK diubah oleh berkas ini — hanya dibaca.)
-- ----------------------------------------------------------------------------
ALTER TABLE public.rk_messages ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'rk_messages'
      AND policyname = 'rk_messages_household_all'
  ) THEN
    CREATE POLICY rk_messages_household_all ON public.rk_messages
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
GRANT SELECT, INSERT, UPDATE, DELETE ON public.rk_messages TO authenticated;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'rk_messages') THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.rk_messages;
  END IF;
END $$;

-- ----------------------------------------------------------------------------
-- Verifikasi cepat setelah apply (jalankan manual di SQL Editor):
--   SELECT tablename FROM pg_tables
--     WHERE schemaname = 'public' AND tablename LIKE 'rk_%' ORDER BY 1;
--   -- harus 8 baris (4 Fase 1 + 3 Fase 2 + 1 F2.7).
--   SELECT tablename, policyname, roles, cmd FROM pg_policies
--     WHERE schemaname = 'public' AND tablename = 'rk_messages';
--   -- harus 1 policy, roles = {authenticated}.
--   SELECT grantee, privilege_type FROM information_schema.role_table_grants
--     WHERE table_schema = 'public' AND table_name = 'rk_messages'
--     AND grantee = 'authenticated' ORDER BY 1, 2;
--   -- harus 4 baris (SELECT/INSERT/UPDATE/DELETE).
--   SELECT tablename FROM pg_publication_tables
--     WHERE pubname = 'supabase_realtime' AND tablename LIKE 'rk_%' ORDER BY 1;
--   -- harus 8 baris (4 Fase 1 + 3 Fase 2 + 1 F2.7).
--   SELECT COUNT(*) FROM public.rk_messages;  -- 0 untuk data lama
-- ----------------------------------------------------------------------------

-- ----------------------------------------------------------------------------
-- CATATAN PENERAPAN (penting):
--   Aplikasi F2.7 SUDAH di-deploy sebelum migrasi ini diterapkan.
--   Aplikasi dirancang tahan terhadap itu: pemuatan catatan dibungkus
--   try/catch — bila tabel belum ada (error 42P01), umpan Obrolan
--   tetap menampilkan peristiwa turunan (daftar selesai + stok habis)
--   dan composer nonaktif dengan petunjuk singkat; Beranda yang lain
--   tetap jalan. Yang gagal hanya pengiriman catatan (tombol Kirim
--   nonaktif) sampai migrasi ini diterapkan. Jadi: terapkan migrasi
--   ini SEBELUM uji live F2.7 (pola yang sama seperti pra-migrasi
--   R3/R5/Fase 2).
-- ----------------------------------------------------------------------------
