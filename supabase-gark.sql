-- ============================================================
--  GARK — Base de données Supabase (site + espace admin)
--  À coller en entier dans Supabase > SQL Editor > New query > Run
-- ============================================================

create extension if not exists "pgcrypto";

-- ------------------------------------------------------------
-- 1. PROFILS ADMIN (liés aux comptes Supabase Auth)
-- ------------------------------------------------------------
create table if not exists public.profiles (
  id           uuid primary key references auth.users(id) on delete cascade,
  email        text,
  full_name    text,
  role         text not null default 'user',      -- 'admin' pour accéder au back-office
  is_active    boolean not null default true,
  last_login   timestamptz,
  login_count  integer not null default 0,
  created_at   timestamptz not null default now()
);

-- Crée automatiquement un profil à chaque nouvel utilisateur
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, email, full_name)
  values (new.id, new.email, coalesce(new.raw_user_meta_data->>'full_name', ''))
  on conflict (id) do nothing;
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Vrai si l'utilisateur connecté est un admin actif
create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin' and is_active = true
  );
$$;

-- ------------------------------------------------------------
-- 2. PARAMÈTRES DU SITE (une seule ligne, id = 1)
-- ------------------------------------------------------------
create table if not exists public.settings (
  id             integer primary key default 1,
  name           text default 'GARK',
  site_title     text default 'GARK · Installation de Caméras de Surveillance à Fès',
  siret          text default '',            -- utilisé pour RC / ICE
  phone          text default '+212 7 83 28 13 79',
  email          text default 'webgark@gmail.com',
  zone           text default 'Fès et ses environs',
  logo_url       text default '',
  logo_dark_url  text default '',
  favicon_url    text default '',
  updated_at     timestamptz default now()
);

insert into public.settings (id) values (1) on conflict (id) do nothing;

-- ------------------------------------------------------------
-- 3. SERVICES
-- ------------------------------------------------------------
create table if not exists public.services (
  id                 uuid primary key default gen_random_uuid(),
  slug               text unique not null,
  title              text not null,
  short_description  text default '',
  description        text default '',
  image              text default '',
  badge              text default '',
  icon               text default '',
  sort_order         integer default 0,
  status             text default 'published',   -- 'published' | 'draft'
  created_at         timestamptz not null default now()
);

-- ------------------------------------------------------------
-- 4. RÉALISATIONS (portfolio)
-- ------------------------------------------------------------
create table if not exists public.realisations (
  id           uuid primary key default gen_random_uuid(),
  title        text not null,
  category     text default '',          -- slug d'un service
  year         integer,
  location     text default '',
  surface      text default '',
  duree        text default '',
  image        text default '',
  images       jsonb default '[]'::jsonb,
  description  text default '',
  featured     boolean default false,
  sort_order   integer default 0,
  status       text default 'published',
  created_at   timestamptz not null default now()
);

-- ------------------------------------------------------------
-- 5. AVANT / APRÈS
-- ------------------------------------------------------------
create table if not exists public.avant_apres (
  id            uuid primary key default gen_random_uuid(),
  title         text not null,
  category      text default '',
  description   text default '',
  before_image  text not null,
  after_image   text not null,
  featured      boolean default false,
  sort_order    integer default 0,
  status        text default 'published',
  created_at    timestamptz not null default now()
);

-- ------------------------------------------------------------
-- 6. DEMANDES DE DEVIS (formulaire devis.html + éditeur admin)
-- ------------------------------------------------------------
create table if not exists public.devis (
  id            uuid primary key default gen_random_uuid(),
  created_at    timestamptz not null default now(),
  type          text default 'demande',
  status        text default 'new',        -- new | read | done | rejected
  statut_devis  text,                       -- ex : 'envoye'
  prenom        text,
  nom           text,
  email         text,
  telephone     text,
  projet        text,
  delai         text,
  surface       integer,                    -- nombre de caméras souhaité
  commune       text,
  code_postal   text,
  type_terrain  text,                       -- type de lieu
  budget        text,
  message       text,
  adresse       text,
  devis_numero  text,
  devis_date    text,
  tva_pct       numeric default 20,
  total_ht      numeric,
  total_tva     numeric,
  total_ttc     numeric,
  lignes        jsonb default '[]'::jsonb,
  notes         text
);

-- ------------------------------------------------------------
-- 7. MESSAGES DE CONTACT
-- ------------------------------------------------------------
create table if not exists public.contacts (
  id          uuid primary key default gen_random_uuid(),
  created_at  timestamptz not null default now(),
  prenom      text,
  nom         text,
  email       text,
  telephone   text,
  sujet       text,
  message     text,
  status      text default 'new'            -- new | read | done
);

-- ------------------------------------------------------------
-- 8. PAGES (gérées depuis admin.html)
-- ------------------------------------------------------------
create table if not exists public.pages (
  id                 uuid primary key default gen_random_uuid(),
  slug               text unique not null,
  title              text not null,
  category           text default 'service',
  status             text default 'published',
  icon               text default '',
  short_description  text default '',
  description        text default '',
  image              text default '',
  badge              text default '',
  created_at         timestamptz not null default now()
);

-- ============================================================
-- 9. SÉCURITÉ (Row Level Security)
--    Visiteurs : lecture du contenu publié + envoi des formulaires
--    Admins    : tout
-- ============================================================
alter table public.profiles     enable row level security;
alter table public.settings     enable row level security;
alter table public.services     enable row level security;
alter table public.realisations enable row level security;
alter table public.avant_apres  enable row level security;
alter table public.devis        enable row level security;
alter table public.contacts     enable row level security;
alter table public.pages        enable row level security;

-- Profils : chacun lit / met à jour le sien, l'admin voit tout
drop policy if exists "profiles_select_own" on public.profiles;
create policy "profiles_select_own" on public.profiles
  for select using (id = auth.uid() or public.is_admin());
drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own" on public.profiles
  for update using (id = auth.uid() or public.is_admin())
  with check (id = auth.uid() or public.is_admin());

-- Empêche un utilisateur de se donner lui-même le rôle admin
create or replace function public.protect_profile_role()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if (new.role is distinct from old.role or new.is_active is distinct from old.is_active)
     and auth.uid() is not null and not public.is_admin() then
    raise exception 'Modification du rôle non autorisée';
  end if;
  return new;
end $$;
drop trigger if exists protect_profile_role on public.profiles;
create trigger protect_profile_role before update on public.profiles
  for each row execute function public.protect_profile_role();

-- Paramètres : lecture publique, écriture admin
drop policy if exists "settings_read" on public.settings;
create policy "settings_read" on public.settings for select using (true);
drop policy if exists "settings_admin" on public.settings;
create policy "settings_admin" on public.settings for all
  using (public.is_admin()) with check (public.is_admin());

-- Contenu : lecture publique des éléments publiés, écriture admin
do $$
declare t text;
begin
  foreach t in array array['services','realisations','avant_apres','pages'] loop
    execute format('drop policy if exists "%s_read" on public.%I', t, t);
    execute format('create policy "%s_read" on public.%I for select using (status = ''published'' or public.is_admin())', t, t);
    execute format('drop policy if exists "%s_admin" on public.%I', t, t);
    execute format('create policy "%s_admin" on public.%I for all using (public.is_admin()) with check (public.is_admin())', t, t);
  end loop;
end $$;

-- Formulaires : tout visiteur peut envoyer, seul l'admin peut lire/modifier
drop policy if exists "devis_insert_public" on public.devis;
create policy "devis_insert_public" on public.devis
  for insert to anon, authenticated with check (status = 'new');
drop policy if exists "devis_admin" on public.devis;
create policy "devis_admin" on public.devis for all
  using (public.is_admin()) with check (public.is_admin());

drop policy if exists "contacts_insert_public" on public.contacts;
create policy "contacts_insert_public" on public.contacts
  for insert to anon, authenticated with check (status = 'new');
drop policy if exists "contacts_admin" on public.contacts;
create policy "contacts_admin" on public.contacts for all
  using (public.is_admin()) with check (public.is_admin());

-- ============================================================
-- 10. STOCKAGE DES IMAGES
--     'realisations' : photos services / réalisations / avant-après
--     'mna-assets'   : logo du site
-- ============================================================
insert into storage.buckets (id, name, public)
values ('realisations', 'realisations', true), ('mna-assets', 'mna-assets', true)
on conflict (id) do update set public = true;

drop policy if exists "gark_images_read" on storage.objects;
create policy "gark_images_read" on storage.objects
  for select using (bucket_id in ('realisations', 'mna-assets'));
drop policy if exists "gark_images_insert" on storage.objects;
create policy "gark_images_insert" on storage.objects
  for insert to authenticated with check (bucket_id in ('realisations', 'mna-assets') and public.is_admin());
drop policy if exists "gark_images_update" on storage.objects;
create policy "gark_images_update" on storage.objects
  for update to authenticated using (bucket_id in ('realisations', 'mna-assets') and public.is_admin());
drop policy if exists "gark_images_delete" on storage.objects;
create policy "gark_images_delete" on storage.objects
  for delete to authenticated using (bucket_id in ('realisations', 'mna-assets') and public.is_admin());

-- ============================================================
-- 11. SERVICES DE DÉPART (modifiables ensuite dans l'admin)
-- ============================================================
insert into public.services (slug, title, short_description, description, badge, icon, sort_order, status) values
('installation-cameras', 'Installation de caméras',
 'Caméras intérieures et extérieures HD et 4K, avec vision de nuit.',
 'Nous étudions vos lieux, choisissons les bons emplacements et installons des caméras intérieures et extérieures adaptées : HD ou 4K, vision de nuit, résistantes aux intempéries. Câblage propre et discret.',
 'Le plus demandé', 'fas fa-video', 1, 'published'),
('acces-smartphone', 'Accès depuis le smartphone',
 'Voyez vos caméras en direct depuis votre téléphone, où que vous soyez.',
 'Nous configurons l''application sur votre smartphone : direct, relecture des enregistrements et alertes de mouvement. Nous vous montrons comment l''utiliser avant de partir.',
 '', 'fas fa-mobile-alt', 2, 'published'),
('enregistreurs-dvr-nvr', 'Enregistreurs DVR / NVR',
 'Enregistrement continu 24h/24 avec stockage adapté.',
 'Installation et configuration d''enregistreurs DVR ou NVR avec disque dur dimensionné selon le nombre de caméras et la durée de conservation souhaitée.',
 '', 'fas fa-hdd', 3, 'published'),
('maintenance-depannage', 'Maintenance et dépannage',
 'Réparation et mise à niveau de systèmes existants, même installés par d''autres.',
 'Caméra en panne, image floue, enregistreur qui ne répond plus ou accès à distance perdu : nous diagnostiquons et réparons votre système, et pouvons ajouter des caméras à une installation existante.',
 '', 'fas fa-tools', 4, 'published'),
('alarmes', 'Alarmes et détecteurs',
 'Détecteurs de mouvement et sirènes avec alertes sur le téléphone.',
 'Systèmes d''alarme avec détecteurs de mouvement et d''ouverture, sirène et notifications sur votre smartphone, compatibles avec vos caméras.',
 '', 'fas fa-bell', 5, 'published'),
('interphones-video', 'Interphones vidéo',
 'Voir et parler à vos visiteurs, et ouvrir la porte à distance.',
 'Installation d''interphones et visiophones pour maisons, immeubles et bureaux, avec ouverture de porte à distance et renvoi possible sur le smartphone.',
 '', 'fas fa-door-open', 6, 'published')
on conflict (slug) do nothing;

-- ============================================================
-- 12. DONNER LE RÔLE ADMIN
--   a) Supabase > Authentication > Users > Add user (email + mot de passe)
--   b) Remplacez l'email ci-dessous puis exécutez seulement cette ligne :
-- ============================================================
-- update public.profiles set role = 'admin', full_name = 'GARK' where email = 'webgark@gmail.com';

-- Si l'utilisateur a été créé AVANT ce script, son profil n'existe pas encore :
-- cette ligne crée les profils manquants (sans risque, à relancer autant de fois que nécessaire).
insert into public.profiles (id, email)
select id, email from auth.users
on conflict (id) do nothing;
