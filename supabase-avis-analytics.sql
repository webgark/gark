-- ============================================================
--  GARK — Avis clients + Google Analytics
--  À exécuter UNE FOIS dans Supabase > SQL Editor > New query > Run.
--  Peut être relancé sans risque.
-- ============================================================

-- ------------------------------------------------------------
-- 1. AVIS CLIENTS
--    - Le site affiche seulement les avis "approuve = true".
--    - Seul l'admin ajoute / modifie / supprime.
-- ------------------------------------------------------------
create table if not exists public.avis (
  id          bigint generated always as identity primary key,
  nom         text     not null,
  ville       text     not null default '',
  service     text     not null default 'cameras',
  note        smallint not null default 5,
  texte       text     not null,
  approuve    boolean  not null default false,
  ordre       integer  not null default 0,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  constraint avis_nom_len    check (char_length(nom)   between 1 and 80),
  constraint avis_ville_len  check (char_length(ville) <= 80),
  constraint avis_texte_len  check (char_length(texte) between 1 and 1000),
  constraint avis_note_range check (note between 1 and 5),
  constraint avis_service_ok check (service in ('cameras', 'reseau'))
);

alter table public.avis enable row level security;

drop policy if exists "avis_read" on public.avis;
create policy "avis_read" on public.avis
  for select using (approuve = true or public.is_admin());

drop policy if exists "avis_admin" on public.avis;
create policy "avis_admin" on public.avis
  for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

grant select on public.avis to anon, authenticated;
grant insert, update, delete on public.avis to authenticated;
revoke truncate, references, trigger on public.avis from anon, authenticated;

create index if not exists avis_public_idx on public.avis (approuve, ordre, created_at desc);

-- ------------------------------------------------------------
-- 2. GOOGLE ANALYTICS
--    ID de mesure (ex : G-ABC123XYZ9) réglé dans Admin > Paramètres.
--    Vide = pas de statistiques. Lecture publique / écriture admin :
--    déjà gérées par les policies "settings_read" et "settings_admin".
-- ------------------------------------------------------------
alter table public.settings add column if not exists ga_id text not null default '';

alter table public.settings drop constraint if exists settings_ga_id_format;
alter table public.settings add constraint settings_ga_id_format
  check (ga_id ~ '^(G-[A-Z0-9]{4,20})?$');
