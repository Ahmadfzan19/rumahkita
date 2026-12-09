-- ============================================================================
-- RumahKita — Fase 1: skema tabel rk_* + RLS
-- ============================================================================
-- TUJUAN
--   Tabel operasional RumahKita (pendamping DuitKita) di proyek Supabase
--   "duitkita" yang SAMA. Satu login: Ahmad + Ayu memakai akun Auth yang
--   sama dengan DuitKita; household dibaca dari profiles.household_id
--   melalui fungsi public.current_household_id() yang SUDAH ADA.
--
-- ATURAN KERAS (mengikat, dari dokumen rancangan seksi 2):
--   1. Berkas ini HANYA MENAMBAH: CREATE TABLE rk_*, CREATE INDEX,
--      CREATE POLICY untuk tabel itu sendiri.
--   2. DILARANG: ALTER / DROP / UPDATE atas tabel, fungsi, atau policy
--      DuitKita yang sudah ada. Berkas ini tidak menyentuh objek apa pun
--      di luar awalan rk_*.
--   3. RLS AKTIF sejak baris pertama; TIDAK ADA policy untuk anon.
--      Hanya role `authenticated` yang bisa membaca/menulis, dan hanya
--      baris dengan household_id = public.current_household_id().
--   4. Peran SETARA: Ahmad dan Ayu sama-sama bisa tambah/ubah/hapus
--      semua data rumah (tidak ada konsep admin/owner di RumahKita).
--
-- CARA MENERAPKAN (parent, lewat dashboard Supabase — SQL Editor):
--   1. UJI ROLLBACK DULU: jalankan seluruh berkas di dalam
--      BEGIN; ... ROLLBACK; dan baca hasilnya sebelum commit.
--   2. Bila uji lolos, jalankan sekali lagi tanpa ROLLBACK.
--   3. Berkas ini idempotent (IF NOT EXISTS / DO-block): aman
--      dijalankan ulang bila terputus di tengah jalan.
--   4. Verifikasi: SELECT * FROM pg_tables WHERE tablename LIKE 'rk_%';
--      dan coba baca sebagai anon (harus 0 baris / ditolak).
--
-- CATATAN SKEMA (penyimpangan kecil dari dokumen, disengaja):
--   - id memakai uuid (gen_random_uuid()) — pola Postgres standar,
--     bukan teks buatan klien seperti DuitKita.
--   - Kolom created_by_name / done_by_name (text) menyimpan nama
--     tampilan ("Ahmad"/"Ayu") agar UI bisa menunjukkan "siapa yang
--     mengisi" tanpa lookup tambahan. created_by / done_by tetap
--     menyimpan auth.uid() untuk jejak.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. rk_shopping_lists — daftar belanja
--    status: 'active' (masih dipakai) | 'done' (selesai / arsip)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.rk_shopping_lists (
  id            uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  household_id  text        NOT NULL,
  name          text        NOT NULL,
  is_primary    boolean     NOT NULL DEFAULT false,
  status        text        NOT NULL DEFAULT 'active'
                CHECK (status IN ('active', 'done')),
  created_by    text        NOT NULL,
  created_by_name text      NOT NULL DEFAULT '',
  created_at    timestamptz NOT NULL DEFAULT now(),
  done_at       timestamptz
);

-- ----------------------------------------------------------------------------
-- 2. rk_shop_items — item dalam satu daftar belanja
--    source: 'manual' | 'staple' (dari Langganan) | 'menu' (dari Menu, Fase 3)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.rk_shop_items (
  id            uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  household_id  text        NOT NULL,
  list_id       uuid        NOT NULL
                REFERENCES public.rk_shopping_lists (id) ON DELETE CASCADE,
  name          text        NOT NULL,
  qty           numeric     NOT NULL DEFAULT 1,
  unit          text        NOT NULL DEFAULT 'bebas',
  section       text        NOT NULL DEFAULT 'Lainnya',
  note          text        NOT NULL DEFAULT '',
  is_done       boolean     NOT NULL DEFAULT false,
  done_by       text,
  done_by_name  text        NOT NULL DEFAULT '',
  done_at       timestamptz,
  source        text        NOT NULL DEFAULT 'manual'
                CHECK (source IN ('manual', 'staple', 'menu')),
  created_by    text        NOT NULL,
  created_by_name text      NOT NULL DEFAULT '',
  created_at    timestamptz NOT NULL DEFAULT now()
);

-- ----------------------------------------------------------------------------
-- 3. rk_staples — Daftar Langganan (bahan pokok yang dibeli berulang)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.rk_staples (
  id            uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  household_id  text        NOT NULL,
  name          text        NOT NULL,
  qty_default   numeric     NOT NULL DEFAULT 1,
  unit          text        NOT NULL DEFAULT 'bebas',
  section       text        NOT NULL DEFAULT 'Lainnya',
  created_by    text        NOT NULL,
  created_by_name text      NOT NULL DEFAULT '',
  created_at    timestamptz NOT NULL DEFAULT now()
);

-- ----------------------------------------------------------------------------
-- 4. rk_moments — momen keluarga (ulang tahun, hari jadi, acara)
--    kind: 'birthday' | 'anniversary' | 'event' | 'other'
--    yearly: true = berulang setiap tahun (hitung mundur ke kemunculan
--    berikutnya); false = tanggal sekali.
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.rk_moments (
  id            uuid        PRIMARY KEY DEFAULT gen_random_uuid(),
  household_id  text        NOT NULL,
  title         text        NOT NULL,
  kind          text        NOT NULL DEFAULT 'event'
                CHECK (kind IN ('birthday', 'anniversary', 'event', 'other')),
  event_date    date        NOT NULL,
  yearly        boolean     NOT NULL DEFAULT false,
  person        text,
  gift_notes    text        NOT NULL DEFAULT '',
  created_by    text        NOT NULL,
  created_by_name text      NOT NULL DEFAULT '',
  created_at    timestamptz NOT NULL DEFAULT now()
);

-- ----------------------------------------------------------------------------
-- Indeks (baca cepat per household / per daftar)
-- ----------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS rk_lists_household_idx
  ON public.rk_shopping_lists (household_id, status);
CREATE INDEX IF NOT EXISTS rk_items_list_idx
  ON public.rk_shop_items (list_id, is_done);
CREATE INDEX IF NOT EXISTS rk_items_household_idx
  ON public.rk_shop_items (household_id);
CREATE INDEX IF NOT EXISTS rk_staples_household_idx
  ON public.rk_staples (household_id);
CREATE INDEX IF NOT EXISTS rk_moments_household_idx
  ON public.rk_moments (household_id, event_date);

-- ----------------------------------------------------------------------------
-- RLS: aktif + satu policy FOR ALL per tabel (peran setara).
-- TIDAK ADA policy untuk anon: anon tidak bisa membaca/menulis apa pun.
-- Pola household mengikuti DuitKita:
--   household_id = public.current_household_id()
-- (fungsi itu membaca profiles.household_id dari auth.uid(); fungsi
--  tersebut TIDAK diubah oleh berkas ini — hanya dibaca.)
-- ----------------------------------------------------------------------------
ALTER TABLE public.rk_shopping_lists ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.rk_shop_items     ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.rk_staples        ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.rk_moments        ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'rk_shopping_lists'
      AND policyname = 'rk_lists_household_all'
  ) THEN
    CREATE POLICY rk_lists_household_all ON public.rk_shopping_lists
      FOR ALL TO authenticated
      USING (household_id = public.current_household_id())
      WITH CHECK (household_id = public.current_household_id());
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'rk_shop_items'
      AND policyname = 'rk_items_household_all'
  ) THEN
    CREATE POLICY rk_items_household_all ON public.rk_shop_items
      FOR ALL TO authenticated
      USING (household_id = public.current_household_id())
      WITH CHECK (household_id = public.current_household_id());
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'rk_staples'
      AND policyname = 'rk_staples_household_all'
  ) THEN
    CREATE POLICY rk_staples_household_all ON public.rk_staples
      FOR ALL TO authenticated
      USING (household_id = public.current_household_id())
      WITH CHECK (household_id = public.current_household_id());
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'public' AND tablename = 'rk_moments'
      AND policyname = 'rk_moments_household_all'
  ) THEN
    CREATE POLICY rk_moments_household_all ON public.rk_moments
      FOR ALL TO authenticated
      USING (household_id = public.current_household_id())
      WITH CHECK (household_id = public.current_household_id());
  END IF;
END $$;

-- ----------------------------------------------------------------------------
-- GRANT + Realtime (R1, 2026-12-10)
-- Berkas awal lupa memberi GRANT ke role authenticated: tanpa ini, baca
-- dan tulis dari aplikasi ditolak ("permission denied for table rk_*")
-- walau policy RLS sudah benar. Perbaikan ini SUDAH diterapkan langsung
-- di database live via dashboard (2026-12-10, terverifikasi uji ulang);
-- blok ini hanya mencatatnya agar berkas lengkap bila dijalankan dari
-- awal di proyek baru. Tidak ada yang perlu diterapkan ulang di live.
-- Idempotent: GRANT aman dijalankan ulang; penambahan ke publikasi
-- dijaga DO-block yang memeriksa pg_publication_tables dulu.
-- ----------------------------------------------------------------------------
GRANT SELECT, INSERT, UPDATE, DELETE ON public.rk_shopping_lists TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.rk_shop_items TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.rk_staples TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.rk_moments TO authenticated;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'rk_shopping_lists') THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.rk_shopping_lists;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'rk_shop_items') THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.rk_shop_items;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'rk_staples') THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.rk_staples;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'rk_moments') THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.rk_moments;
  END IF;
END $$;

-- ----------------------------------------------------------------------------
-- Verifikasi cepat setelah apply (jalankan manual di SQL Editor):
--   SELECT tablename FROM pg_tables
--     WHERE schemaname = 'public' AND tablename LIKE 'rk_%' ORDER BY 1;
--   -- harus 4 baris.
--   SELECT tablename, policyname, roles, cmd FROM pg_policies
--     WHERE schemaname = 'public' AND tablename LIKE 'rk_%' ORDER BY 1;
--   -- harus 4 policy, semuanya roles = {authenticated}.
--   SELECT grantee, privilege_type FROM information_schema.role_table_grants
--     WHERE table_schema = 'public' AND table_name LIKE 'rk_%'
--     AND grantee = 'authenticated' ORDER BY 1, 2;
--   -- harus 16 baris (4 tabel x SELECT/INSERT/UPDATE/DELETE).
--   SELECT tablename FROM pg_publication_tables
--     WHERE pubname = 'supabase_realtime' AND tablename LIKE 'rk_%' ORDER BY 1;
--   -- harus 4 baris.
-- ----------------------------------------------------------------------------
