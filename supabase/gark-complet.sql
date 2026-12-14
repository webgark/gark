-- ============================================================
--  GARK — BASE DE DONNÉES COMPLÈTE (un seul fichier)
--
--  Regroupe tous les anciens fichiers supabase-*.sql, dans
--  l'ordre où ils ont été exécutés.
--
--  QUAND L'UTILISER ?
--   • Nouveau projet Supabase vide : Supabase > SQL Editor >
--     New query > coller tout ce fichier > Run.
--   • Projet actuel : rien à faire, tout est déjà en place.
--     Le relancer est sans danger (pas de suppression de
--     données, les prix modifiés dans l'admin ne changent pas).
--
--  AUCUNE clé secrète dans ce fichier.
--
--  APRÈS l'exécution (nouveau projet seulement) :
--   1. Créer le compte admin : Authentication > Users > Add user
--      puis exécuter :
--      update public.profiles set role = 'admin' where email = 'VOTRE_EMAIL';
--   2. Alertes email : Edge Functions > Secrets :
--      RESEND_API_KEY, NOTIF_EMAIL, GARK_WEBHOOK_SECRET
--      puis exécuter (même mot de passe que GARK_WEBHOOK_SECRET) :
--      select vault.create_secret('VOTRE_MOT_DE_PASSE', 'gark_webhook_secret');
--      et déployer supabase/functions/notif-devis.
--      L'URL de la fonction (section 12) contient l'id du projet :
--      à remplacer si le projet change.
--
--  Les données de test (fausses réalisations, faux avis) ne
--  sont pas incluses.
-- ============================================================



-- ############################################################
-- 01. supabase-gark.sql
-- ############################################################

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


-- ############################################################
-- 02. supabase-estimation.sql
-- ############################################################

-- ============================================================
--  GARK — Estimation en ligne + Devis sur place
--  À exécuter dans Supabase > SQL Editor (après supabase-gark.sql).
--  GARK ne vend pas de matériel : les prix ci-dessous concernent
--  UNIQUEMENT l'installation et le raccordement (main d'œuvre).
--  Prix PROVISOIRES, en DH TTC : modifiez-les ensuite dans l'admin > Tarifs.
--  Le script peut être relancé sans risque : il ne change jamais un prix déjà en place.
-- ============================================================

-- 1. Grille de tarifs ------------------------------------------------
create table if not exists public.tarifs (
  id          uuid primary key default gen_random_uuid(),
  code        text unique not null,
  categorie   text not null,     -- pose | passage | mur | forfait | autre
  label       text not null,     -- texte en français (sur le devis PDF)
  label_ar    text,              -- nom en arabe (page Tarifs)
  unite       text default 'u',  -- u | m | trou | forfait
  prix        numeric not null default 0,   -- prix TTC en DH
  valeur      numeric,
  tech        text,
  sort_order  integer default 0,
  active      boolean default true,
  updated_at  timestamptz default now()
);
alter table public.tarifs add column if not exists label_ar text;

alter table public.tarifs enable row level security;
drop policy if exists "tarifs_read" on public.tarifs;
create policy "tarifs_read" on public.tarifs for select using (active = true or public.is_admin());
drop policy if exists "tarifs_admin" on public.tarifs;
create policy "tarifs_admin" on public.tarifs for all using (public.is_admin()) with check (public.is_admin());
-- droits d'accès (lecture pour tous, modification réservée à l'admin via la règle ci-dessus)
grant select on public.tarifs to anon, authenticated;
grant insert, update, delete on public.tarifs to authenticated;

-- Anciennes versions de ce script : on retire le matériel et l'ancien prix du câble au mètre
delete from public.tarifs where code in (
  'cam_2mp_int','cam_2mp_ext','cam_4mp_int','cam_4mp_ext','cam_4k_int','cam_4k_ext',
  'opt_audio','opt_couleur','rec_4','rec_8','rec_16','rec_32','hdd_1','hdd_2','hdd_4','hdd_6',
  'cable_rj45','cable_coax','mo_camera','acc_camera','mo_config','alarme_kit','interphone_kit',
  'route_direct','route_goulotte','route_gaine'
);

-- Prix au mètre du câble = type de mur × façon de passer le câble (pass_<façon>_<mur>)
insert into public.tarifs (code, categorie, label, label_ar, unite, prix, sort_order) values
('pose_cam_int', 'pose', 'Pose et fixation d''une caméra intérieure', 'تركيب كاميرا داخلية', 'u', 150, 10),
('pose_cam_ext', 'pose', 'Pose et fixation d''une caméra extérieure', 'تركيب كاميرا خارجية', 'u', 200, 11),
('diff_echelle', 'pose', 'Supplément pose en hauteur (grande échelle)', 'زيادة: تركيب فالعلو (سلوم طويل)', 'u', 50, 12),
('diff_echafaudage', 'pose', 'Supplément pose avec échafaudage', 'زيادة: تركيب بالسقالة (إيشافوداج)', 'u', 150, 13),
('racc_camera', 'pose', 'Branchement d''une caméra (connecteurs, boîte étanche, test)', 'ربط كاميرا (كونيكتور، بواط، تجريب)', 'u', 30, 14),
('config_cam_ip', 'pose', 'Configuration d''une caméra IP (adresse réseau, mot de passe, mise à jour)', 'إعداد كاميرا IP (العنوان، كلمة السر، التحديث)', 'u', 30, 15),
('config_cam_analog', 'pose', 'Réglage d''une caméra analogique HD (format vidéo, image)', 'إعداد كاميرا أنالوج HD (الفورما والصورة)', 'u', 10, 16),
('supp_ptz', 'pose', 'Supplément caméra motorisée PTZ (support renforcé, réglage des positions)', 'زيادة: كاميرا كتدور PTZ (سوبور قوي وضبط البوزيسيونات)', 'u', 200, 17),
('supp_vision_nuit', 'pose', 'Réglage de la vision de nuit et test dans le noir', 'ضبط الرؤية الليلية والتجربة فالظلام', 'u', 20, 18),
('supp_micro', 'pose', 'Raccordement et réglage du micro (son)', 'ربط وضبط الميكرو (الصوت)', 'u', 30, 19),
('pass_direct_placo', 'passage', 'Câble fixé directement (colliers) — mur en plâtre / placo', 'كابل مكشوف (كوليي) — الجبص / البلاكو', 'm', 4, 20),
('pass_direct_brique', 'passage', 'Câble fixé directement (colliers) — mur en brique', 'كابل مكشوف (كوليي) — الياجور', 'm', 5, 21),
('pass_direct_beton', 'passage', 'Câble fixé directement (colliers) — mur en béton', 'كابل مكشوف (كوليي) — الباطون', 'm', 7, 22),
('pass_direct_pierre', 'passage', 'Câble fixé directement (colliers) — mur en pierre', 'كابل مكشوف (كوليي) — الحجر', 'm', 8, 23),
('pass_goulotte_placo', 'passage', 'Câble en goulotte — mur en plâtre / placo', 'كابل فالكولوط — الجبص / البلاكو', 'm', 10, 24),
('pass_goulotte_brique', 'passage', 'Câble en goulotte — mur en brique', 'كابل فالكولوط — الياجور', 'm', 12, 25),
('pass_goulotte_beton', 'passage', 'Câble en goulotte — mur en béton', 'كابل فالكولوط — الباطون', 'm', 15, 26),
('pass_goulotte_pierre', 'passage', 'Câble en goulotte — mur en pierre', 'كابل فالكولوط — الحجر', 'm', 16, 27),
('pass_gaine_placo', 'passage', 'Câble en gaine (tube) — mur en plâtre / placo', 'كابل فالكين (تيو) — الجبص / البلاكو', 'm', 8, 28),
('pass_gaine_brique', 'passage', 'Câble en gaine (tube) — mur en brique', 'كابل فالكين (تيو) — الياجور', 'm', 10, 29),
('pass_gaine_beton', 'passage', 'Câble en gaine (tube) — mur en béton', 'كابل فالكين (تيو) — الباطون', 'm', 13, 30),
('pass_gaine_pierre', 'passage', 'Câble en gaine (tube) — mur en pierre', 'كابل فالكين (تيو) — الحجر', 'm', 14, 31),
('pass_saignee_placo', 'passage', 'Câble encastré (saignée + rebouchage) — mur en plâtre / placo', 'كابل داخل الحيط (حفر + تسداد) — الجبص / البلاكو', 'm', 15, 32),
('pass_saignee_brique', 'passage', 'Câble encastré (saignée + rebouchage) — mur en brique', 'كابل داخل الحيط (حفر + تسداد) — الياجور', 'm', 25, 33),
('pass_saignee_beton', 'passage', 'Câble encastré (saignée + rebouchage) — mur en béton', 'كابل داخل الحيط (حفر + تسداد) — الباطون', 'm', 40, 34),
('pass_saignee_pierre', 'passage', 'Câble encastré (saignée + rebouchage) — mur en pierre', 'كابل داخل الحيط (حفر + تسداد) — الحجر', 'm', 45, 35),
('route_enterre', 'passage', 'Passage enterré (tranchée + gaine)', 'تحت الأرض (حفر + كين)', 'm', 40, 40),
('mur_placo', 'mur', 'Perçage cloison plâtre / placo', 'تثقاب حيط الجبص / البلاكو', 'trou', 30, 50),
('mur_brique', 'mur', 'Perçage mur en brique', 'تثقاب حيط الياجور', 'trou', 50, 51),
('mur_beton', 'mur', 'Perçage mur en béton', 'تثقاب حيط الباطون', 'trou', 100, 52),
('mur_pierre', 'mur', 'Perçage mur en pierre', 'تثقاب حيط الحجر', 'trou', 120, 53),
('inst_enregistreur', 'forfait', 'Installation de l''enregistreur (DVR/NVR) et du disque dur', 'تركيب جهاز التسجيل والديسك دور', 'forfait', 200, 60),
('config_app', 'forfait', 'Configuration : date et heure, mode d''enregistrement (continu ou détection), application sur le téléphone du client et explication', 'الإعدادات: الوقت والتاريخ، طريقة التسجيل، التطبيق فالتيليفون والشرح', 'forfait', 200, 61),
('pose_ecran', 'forfait', 'Installation d''un écran de visualisation', 'تركيب شاشة', 'forfait', 100, 64),
('deplacement', 'forfait', 'Déplacement', 'التنقل', 'forfait', 0, 70)
on conflict (code) do update
  set categorie = excluded.categorie, label = excluded.label, label_ar = excluded.label_ar,
      unite = excluded.unite, sort_order = excluded.sort_order
  where public.tarifs.label_ar is null;   -- seulement les lignes d'une ancienne version (le prix n'est jamais touché)

-- 2. Nouveaux champs dans les demandes de devis ----------------------
alter table public.devis add column if not exists source          text default 'formulaire';  -- formulaire | estimation | terrain
alter table public.devis add column if not exists estimation      jsonb;     -- réponses du client (estimation en ligne)
alter table public.devis add column if not exists estimation_min  numeric;
alter table public.devis add column if not exists estimation_max  numeric;
alter table public.devis add column if not exists devis_terrain   jsonb;     -- relevé fait sur place (caméras, distances, murs…)

-- 3. Recharger le cache de l'API Supabase (nouvelles colonnes visibles tout de suite)
notify pgrst, 'reload schema';


-- ############################################################
-- 03. supabase-securite.sql
-- ############################################################

-- ============================================================
--  GARK — Renforcement de la sécurité
--  À exécuter UNE FOIS dans Supabase > SQL Editor
--  (après supabase-gark.sql et supabase-estimation.sql).
--  Peut être relancé sans risque.
-- ============================================================

-- 1. Formulaires publics (demandes de devis / messages) ---------------
--    Un visiteur ne peut envoyer QUE les champs du formulaire :
--    les champs réservés à l'admin (devis chiffré, totaux, notes…) sont vidés,
--    les textes trop longs sont refusés et l'envoi en masse est bloqué.

create or replace function public.gark_clean_text(v text, maxlen int)
returns text language plpgsql immutable as $$
begin
  if v is null then return null; end if;
  v := btrim(v);
  if length(v) > maxlen then
    raise exception 'Texte trop long (max % caractères)', maxlen using errcode = '22001';
  end if;
  return nullif(v, '');
end $$;

create or replace function public.gark_check_contact_fields(p_email text, p_tel text)
returns void language plpgsql immutable as $$
begin
  if p_email is not null and p_email !~* '^[^\s@]+@[^\s@]+\.[^\s@]+$' then
    raise exception 'Adresse email non valide' using errcode = '22023';
  end if;
  if p_tel is not null and length(regexp_replace(p_tel, '\D', '', 'g')) < 8 then
    raise exception 'Numéro de téléphone non valide' using errcode = '22023';
  end if;
  if p_email is null and p_tel is null then
    raise exception 'Indiquez un téléphone ou un email' using errcode = '22023';
  end if;
end $$;

create or replace function public.gark_protect_devis_insert()
returns trigger language plpgsql security definer set search_path = public as $$
declare recent int;
begin
  if public.is_admin() then return new; end if;   -- l'admin crée ses devis librement

  -- champs du formulaire (longueurs limitées)
  new.prenom       := public.gark_clean_text(new.prenom, 80);
  new.nom          := public.gark_clean_text(new.nom, 80);
  new.email        := lower(public.gark_clean_text(new.email, 150));
  new.telephone    := public.gark_clean_text(new.telephone, 30);
  new.projet       := public.gark_clean_text(new.projet, 150);
  new.delai        := public.gark_clean_text(new.delai, 80);
  new.commune      := public.gark_clean_text(new.commune, 120);
  new.code_postal  := public.gark_clean_text(new.code_postal, 10);
  new.type_terrain := public.gark_clean_text(new.type_terrain, 80);
  new.budget       := public.gark_clean_text(new.budget, 80);
  new.message      := public.gark_clean_text(new.message, 3000);
  if new.surface is not null and (new.surface < 0 or new.surface > 200) then new.surface := null; end if;
  perform public.gark_check_contact_fields(new.email, new.telephone);

  -- estimation en ligne : seulement des nombres raisonnables
  if new.estimation is not null and (jsonb_typeof(new.estimation) <> 'object' or length(new.estimation::text) > 4000) then
    new.estimation := null;
  end if;
  if new.estimation_min is not null and (new.estimation_min < 0 or new.estimation_min > 10000000) then new.estimation_min := null; end if;
  if new.estimation_max is not null and (new.estimation_max < 0 or new.estimation_max > 10000000) then new.estimation_max := null; end if;

  -- champs réservés à l'admin : remis à zéro
  new.created_at   := now();
  new.status       := 'new';
  new.type         := 'demande';
  new.source       := case when new.source in ('formulaire', 'estimation') then new.source else 'formulaire' end;
  new.statut_devis := null;
  new.adresse      := null;
  new.devis_numero := null;
  new.devis_date   := null;
  new.tva_pct      := 20;
  new.total_ht     := null;
  new.total_tva    := null;
  new.total_ttc    := null;
  new.lignes       := '[]'::jsonb;
  new.notes        := null;
  new.devis_terrain := null;

  -- anti-spam : même numéro / email max 3 fois par heure, 40 demandes max par 10 minutes au total
  select count(*) into recent from public.devis
   where created_at > now() - interval '1 hour'
     and ((new.telephone is not null and telephone = new.telephone) or (new.email is not null and email = new.email));
  if recent >= 3 then
    raise exception 'Trop de demandes envoyées. Merci de nous appeler directement.' using errcode = '54000';
  end if;
  select count(*) into recent from public.devis where created_at > now() - interval '10 minutes';
  if recent >= 40 then
    raise exception 'Trop de demandes en ce moment. Réessayez plus tard.' using errcode = '54000';
  end if;
  return new;
end $$;

drop trigger if exists gark_protect_devis_insert on public.devis;
create trigger gark_protect_devis_insert before insert on public.devis
  for each row execute function public.gark_protect_devis_insert();

create or replace function public.gark_protect_contact_insert()
returns trigger language plpgsql security definer set search_path = public as $$
declare recent int;
begin
  if public.is_admin() then return new; end if;
  new.prenom    := public.gark_clean_text(new.prenom, 80);
  new.nom       := public.gark_clean_text(new.nom, 80);
  new.email     := lower(public.gark_clean_text(new.email, 150));
  new.telephone := public.gark_clean_text(new.telephone, 30);
  new.sujet     := public.gark_clean_text(new.sujet, 150);
  new.message   := public.gark_clean_text(new.message, 3000);
  perform public.gark_check_contact_fields(new.email, new.telephone);
  new.created_at := now();
  new.status     := 'new';

  select count(*) into recent from public.contacts
   where created_at > now() - interval '1 hour'
     and ((new.telephone is not null and telephone = new.telephone) or (new.email is not null and email = new.email));
  if recent >= 3 then
    raise exception 'Trop de messages envoyés. Merci de nous appeler directement.' using errcode = '54000';
  end if;
  select count(*) into recent from public.contacts where created_at > now() - interval '10 minutes';
  if recent >= 40 then
    raise exception 'Trop de messages en ce moment. Réessayez plus tard.' using errcode = '54000';
  end if;
  return new;
end $$;

drop trigger if exists gark_protect_contact_insert on public.contacts;
create trigger gark_protect_contact_insert before insert on public.contacts
  for each row execute function public.gark_protect_contact_insert();

-- 2. Profils : personne ne peut créer / supprimer un profil depuis le site,
--    ni changer son rôle (déjà bloqué par protect_profile_role).
drop policy if exists "profiles_insert_none" on public.profiles;
drop policy if exists "profiles_delete_admin" on public.profiles;
create policy "profiles_delete_admin" on public.profiles for delete using (public.is_admin());
revoke insert on public.profiles from anon, authenticated;

-- Les visiteurs (non connectés) n'ont rien à faire dans les profils
revoke all on public.profiles from anon;

-- 3. Images : seulement JPG / PNG / WEBP / GIF, 5 Mo maximum
update storage.buckets
   set allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp', 'image/gif'],
       file_size_limit = 5242880
 where id in ('realisations', 'mna-assets');

-- 4. Recharger le cache de l'API
notify pgrst, 'reload schema';


-- ############################################################
-- 04. supabase-deux-services.sql
-- ############################################################

-- ============================================================
--  GARK — Le site propose maintenant DEUX services seulement :
--    1. Installation de caméras      (slug : installation-cameras)
--    2. Installation réseau local    (slug : installation-reseau-local)
--
--  À exécuter UNE fois : Supabase > SQL Editor > New query > coller > Run
--  Sans danger si on le relance.
-- ============================================================

-- 1. Service caméras (créé seulement s'il n'existe pas déjà)
insert into public.services (slug, title, short_description, description, badge, icon, sort_order, status) values
('installation-cameras', 'Installation de caméras',
 'Caméras intérieures et extérieures, enregistreur et accès depuis le smartphone.',
 'Nous étudions vos lieux, choisissons les bons emplacements et posons vos caméras intérieures et extérieures. Nous raccordons et configurons l''enregistreur (DVR / NVR) et installons l''application sur votre smartphone pour voir vos caméras en direct, où que vous soyez. Câblage propre et discret, système testé avant notre départ.',
 'Le plus demandé', 'fas fa-video', 1, 'published')
on conflict (slug) do nothing;

-- 2. Nouveau service réseau local
insert into public.services (slug, title, short_description, description, badge, icon, sort_order, status) values
('installation-reseau-local', 'Installation réseau local',
 'Câblage RJ45, prises réseau, coffret de brassage et Wi-Fi dans toutes les pièces.',
 'Nous tirons les câbles réseau (Cat6) jusqu''aux prises RJ45, posons le coffret ou la baie de brassage, raccordons le switch et les points d''accès Wi-Fi, puis testons chaque prise. Idéal pour une maison, un bureau, un commerce ou pour relier des caméras IP. Un réseau stable et bien rangé, sans câbles qui traînent.',
 '', 'fas fa-network-wired', 2, 'published')
on conflict (slug) do nothing;

-- On s'assure que les deux services sont visibles et dans le bon ordre
update public.services set status = 'published', sort_order = 1 where slug = 'installation-cameras';
update public.services set status = 'published', sort_order = 2 where slug = 'installation-reseau-local';

-- 3. Les anciens services passent en brouillon (cachés du site, pas supprimés)
update public.services
   set status = 'draft'
 where slug not in ('installation-cameras', 'installation-reseau-local');

-- 4. Réalisations : les anciennes catégories caméras vont dans « Installation de caméras »
update public.realisations
   set category = 'installation-cameras'
 where category in ('acces-smartphone', 'enregistreurs-dvr-nvr', 'maintenance-depannage');
update public.avant_apres
   set category = 'installation-cameras'
 where category in ('acces-smartphone', 'enregistreurs-dvr-nvr', 'maintenance-depannage');

--    Réalisations alarme / interphone : cachées (brouillon), pas supprimées
update public.realisations
   set status = 'draft'
 where category in ('alarmes', 'interphones-video');

-- 5. Tarifs : alarme et interphone ne sont plus proposés
delete from public.tarifs where code in ('pose_alarme', 'pose_interphone');

-- Vérifier :
-- select slug, title, status, sort_order from public.services order by sort_order;


-- ############################################################
-- 05. supabase-reseaux-sociaux.sql
-- ############################################################

-- ============================================================
-- GARK — Réseaux sociaux (Paramètres admin)
-- À exécuter une seule fois dans Supabase > SQL Editor.
-- Ajoute les liens des réseaux sociaux à la table settings.
-- Lien vide = l'icône ne s'affiche pas sur le site.
-- Lecture publique / écriture admin : déjà gérées par les policies
-- "settings_read" et "settings_admin" (rien à changer).
-- ============================================================

alter table public.settings
  add column if not exists facebook_url  text default '',
  add column if not exists instagram_url text default '',
  add column if not exists youtube_url   text default '',
  add column if not exists tiktok_url    text default '',
  add column if not exists whatsapp      text default '',
  add column if not exists linkedin_url  text default '',
  add column if not exists x_url         text default '';

-- Longueur maximale (évite les textes abusifs)
alter table public.settings drop constraint if exists settings_social_len;
alter table public.settings add constraint settings_social_len check (
      char_length(coalesce(facebook_url,  '')) <= 300
  and char_length(coalesce(instagram_url, '')) <= 300
  and char_length(coalesce(youtube_url,   '')) <= 300
  and char_length(coalesce(tiktok_url,    '')) <= 300
  and char_length(coalesce(whatsapp,      '')) <= 300
  and char_length(coalesce(linkedin_url,  '')) <= 300
  and char_length(coalesce(x_url,         '')) <= 300
);

-- Les liens doivent commencer par https:// (ou rester vides)
alter table public.settings drop constraint if exists settings_social_https;
alter table public.settings add constraint settings_social_https check (
      coalesce(facebook_url,  '') ~* '^(https://.*)?$'
  and coalesce(instagram_url, '') ~* '^(https://.*)?$'
  and coalesce(youtube_url,   '') ~* '^(https://.*)?$'
  and coalesce(tiktok_url,    '') ~* '^(https://.*)?$'
  and coalesce(linkedin_url,  '') ~* '^(https://.*)?$'
  and coalesce(x_url,         '') ~* '^(https://.*)?$'
);


-- ############################################################
-- 06. supabase-securite-2.sql
-- ############################################################

-- ============================================================
--  GARK — Sécurité (2) : renforcements avant lancement
--  À exécuter UNE FOIS dans Supabase > SQL Editor > New query > Run
--  (après supabase-securite.sql). Peut être relancé sans risque.
-- ============================================================

-- 1. Images : on ne peut plus LISTER le contenu des buckets depuis le site.
--    Les images restent visibles par leur lien public (buckets publics).
--    Seul l'admin peut lister (utile pour l'upload avec remplacement).
drop policy if exists "gark_images_read" on storage.objects;
create policy "gark_images_read" on storage.objects
  for select to authenticated
  using (bucket_id in ('realisations', 'mna-assets') and public.is_admin());

-- 2. Fonctions internes : pas appelables depuis l'API (/rest/v1/rpc/...)
--    (les triggers continuent de marcher normalement)
revoke execute on function public.gark_protect_devis_insert()   from public, anon, authenticated;
revoke execute on function public.gark_protect_contact_insert() from public, anon, authenticated;
revoke execute on function public.handle_new_user()             from public, anon, authenticated;
revoke execute on function public.protect_profile_role()        from public, anon, authenticated;
revoke execute on function public.rls_auto_enable()             from public, anon, authenticated;

-- 3. search_path fixe pour les 2 fonctions signalées par Supabase
alter function public.gark_clean_text(text, int)             set search_path = public;
alter function public.gark_check_contact_fields(text, text)  set search_path = public;

-- 4. Droits inutiles pour les visiteurs (TRUNCATE / REFERENCES / TRIGGER)
--    Les règles RLS restent les mêmes : rien ne change pour le site.
do $$
declare t text;
begin
  foreach t in array array['settings','services','realisations','avant_apres','pages','devis','contacts','tarifs'] loop
    execute format('revoke truncate, references, trigger on public.%I from anon, authenticated', t);
  end loop;
end $$;

-- 5. Anti-spam par connexion (adresse IP), pour qu'un robot ne bloque pas
--    les vrais clients :
--    - même IP : 5 envois max par heure
--    - même numéro / email : 3 par heure (comme avant)
--    - au total : 150 par 10 minutes (filet de sécurité, avant c'était 40)
--    L'IP n'est pas gardée en clair : seulement une empreinte (hash).
alter table public.devis    add column if not exists ip_hash text;
alter table public.contacts add column if not exists ip_hash text;
create index if not exists devis_ip_hash_idx    on public.devis (ip_hash, created_at);
create index if not exists contacts_ip_hash_idx on public.contacts (ip_hash, created_at);

create or replace function public.gark_client_ip_hash()
returns text language plpgsql stable set search_path = public as $$
declare h json; ip text;
begin
  begin
    h := nullif(current_setting('request.headers', true), '')::json;
  exception when others then
    return null;
  end;
  if h is null then return null; end if;
  ip := coalesce(nullif(btrim(h->>'cf-connecting-ip'), ''),
                 nullif(btrim(split_part(coalesce(h->>'x-forwarded-for', ''), ',', 1)), ''));
  if ip is null then return null; end if;
  return md5('gark-ip:' || ip);
end $$;
revoke execute on function public.gark_client_ip_hash() from public, anon, authenticated;

create or replace function public.gark_protect_devis_insert()
returns trigger language plpgsql security definer set search_path = public as $$
declare recent int;
begin
  if public.is_admin() then return new; end if;   -- l'admin crée ses devis librement

  -- champs du formulaire (longueurs limitées)
  new.prenom       := public.gark_clean_text(new.prenom, 80);
  new.nom          := public.gark_clean_text(new.nom, 80);
  new.email        := lower(public.gark_clean_text(new.email, 150));
  new.telephone    := public.gark_clean_text(new.telephone, 30);
  new.projet       := public.gark_clean_text(new.projet, 150);
  new.delai        := public.gark_clean_text(new.delai, 80);
  new.commune      := public.gark_clean_text(new.commune, 120);
  new.code_postal  := public.gark_clean_text(new.code_postal, 10);
  new.type_terrain := public.gark_clean_text(new.type_terrain, 80);
  new.budget       := public.gark_clean_text(new.budget, 80);
  new.message      := public.gark_clean_text(new.message, 3000);
  if new.surface is not null and (new.surface < 0 or new.surface > 200) then new.surface := null; end if;
  perform public.gark_check_contact_fields(new.email, new.telephone);

  -- estimation en ligne : seulement des nombres raisonnables
  if new.estimation is not null and (jsonb_typeof(new.estimation) <> 'object' or length(new.estimation::text) > 4000) then
    new.estimation := null;
  end if;
  if new.estimation_min is not null and (new.estimation_min < 0 or new.estimation_min > 10000000) then new.estimation_min := null; end if;
  if new.estimation_max is not null and (new.estimation_max < 0 or new.estimation_max > 10000000) then new.estimation_max := null; end if;

  -- champs réservés à l'admin : remis à zéro
  new.created_at   := now();
  new.status       := 'new';
  new.type         := 'demande';
  new.source       := case when new.source in ('formulaire', 'estimation') then new.source else 'formulaire' end;
  new.statut_devis := null;
  new.adresse      := null;
  new.devis_numero := null;
  new.devis_date   := null;
  new.tva_pct      := 20;
  new.total_ht     := null;
  new.total_tva    := null;
  new.total_ttc    := null;
  new.lignes       := '[]'::jsonb;
  new.notes        := null;
  new.devis_terrain := null;
  new.ip_hash      := public.gark_client_ip_hash();

  -- anti-spam
  if new.ip_hash is not null then
    select count(*) into recent from public.devis
     where ip_hash = new.ip_hash and created_at > now() - interval '1 hour';
    if recent >= 5 then
      raise exception 'Trop de demandes envoyées. Merci de nous appeler directement.' using errcode = '54000';
    end if;
  end if;
  select count(*) into recent from public.devis
   where created_at > now() - interval '1 hour'
     and ((new.telephone is not null and telephone = new.telephone) or (new.email is not null and email = new.email));
  if recent >= 3 then
    raise exception 'Trop de demandes envoyées. Merci de nous appeler directement.' using errcode = '54000';
  end if;
  select count(*) into recent from public.devis where created_at > now() - interval '10 minutes';
  if recent >= 150 then
    raise exception 'Trop de demandes en ce moment. Réessayez plus tard.' using errcode = '54000';
  end if;
  return new;
end $$;

create or replace function public.gark_protect_contact_insert()
returns trigger language plpgsql security definer set search_path = public as $$
declare recent int;
begin
  if public.is_admin() then return new; end if;
  new.prenom    := public.gark_clean_text(new.prenom, 80);
  new.nom       := public.gark_clean_text(new.nom, 80);
  new.email     := lower(public.gark_clean_text(new.email, 150));
  new.telephone := public.gark_clean_text(new.telephone, 30);
  new.sujet     := public.gark_clean_text(new.sujet, 150);
  new.message   := public.gark_clean_text(new.message, 3000);
  perform public.gark_check_contact_fields(new.email, new.telephone);
  new.created_at := now();
  new.status     := 'new';
  new.ip_hash    := public.gark_client_ip_hash();

  if new.ip_hash is not null then
    select count(*) into recent from public.contacts
     where ip_hash = new.ip_hash and created_at > now() - interval '1 hour';
    if recent >= 5 then
      raise exception 'Trop de messages envoyés. Merci de nous appeler directement.' using errcode = '54000';
    end if;
  end if;
  select count(*) into recent from public.contacts
   where created_at > now() - interval '1 hour'
     and ((new.telephone is not null and telephone = new.telephone) or (new.email is not null and email = new.email));
  if recent >= 3 then
    raise exception 'Trop de messages envoyés. Merci de nous appeler directement.' using errcode = '54000';
  end if;
  select count(*) into recent from public.contacts where created_at > now() - interval '10 minutes';
  if recent >= 150 then
    raise exception 'Trop de messages en ce moment. Réessayez plus tard.' using errcode = '54000';
  end if;
  return new;
end $$;

-- (create or replace garde les droits : on les retire encore une fois)
revoke execute on function public.gark_protect_devis_insert()   from public, anon, authenticated;
revoke execute on function public.gark_protect_contact_insert() from public, anon, authenticated;

-- 6. Recharger le cache de l'API
notify pgrst, 'reload schema';


-- ############################################################
-- 07. supabase-avis-analytics.sql
-- ############################################################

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


-- ############################################################
-- 08. supabase-admin-suivi.sql
-- ############################################################

-- ============================================================
--  GARK — Suivi des clients dans l'admin
--  (étapes des devis, d'où viennent les clients, agenda, textes du site)
--  À exécuter UNE FOIS dans Supabase > SQL Editor > New query > Run.
--  Peut être relancé sans risque : rien n'est effacé.
-- ============================================================

-- ------------------------------------------------------------
-- 1. ÉTAPE DE CHAQUE DEVIS + ORIGINE DU CLIENT
--    etape : nouveau → appele → visite → devis_envoye → accepte → termine
--            (ou perdu si le client ne donne pas suite)
--    connu_par : réponse du client « Comment nous avez-vous connu ? »
--    origine   : trouvé automatiquement (lien Facebook, Instagram, Google…)
-- ------------------------------------------------------------
alter table public.devis add column if not exists etape      text not null default 'nouveau';
alter table public.devis add column if not exists etape_maj  timestamptz default now();
alter table public.devis add column if not exists connu_par  text;
alter table public.devis add column if not exists origine    text;

alter table public.devis drop constraint if exists devis_etape_ok;
alter table public.devis add constraint devis_etape_ok
  check (etape in ('nouveau','appele','visite','devis_envoye','accepte','termine','perdu'));

alter table public.contacts add column if not exists connu_par text;
alter table public.contacts add column if not exists origine   text;

-- Les anciennes demandes : on devine l'étape une seule fois
update public.devis set etape = 'devis_envoye'
 where etape = 'nouveau' and statut_devis = 'envoye';
update public.devis set etape = 'perdu'
 where etape = 'nouveau' and status = 'rejected';

create index if not exists devis_etape_idx   on public.devis (etape, created_at desc);
create index if not exists devis_created_idx on public.devis (created_at desc);

-- Envoi depuis le site : l'étape démarre toujours à « nouveau »,
-- et les deux champs d'origine sont nettoyés.
-- (déclencheur séparé : il passe APRÈS gark_protect_devis_insert, qui ne change pas)
create or replace function public.gark_suivi_devis_insert()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if public.is_admin() then return new; end if;
  new.etape     := 'nouveau';
  new.etape_maj := now();
  new.connu_par := case when new.connu_par in
    ('facebook','instagram','google','tiktok','youtube','whatsapp','recommandation','passage','autre')
    then new.connu_par else null end;
  new.origine   := lower(public.gark_clean_text(new.origine, 120));
  return new;
end $$;
drop trigger if exists gark_suivi_devis_insert on public.devis;
create trigger gark_suivi_devis_insert before insert on public.devis
  for each row execute function public.gark_suivi_devis_insert();

create or replace function public.gark_suivi_contact_insert()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if public.is_admin() then return new; end if;
  new.connu_par := case when new.connu_par in
    ('facebook','instagram','google','tiktok','youtube','whatsapp','recommandation','passage','autre')
    then new.connu_par else null end;
  new.origine   := lower(public.gark_clean_text(new.origine, 120));
  return new;
end $$;
drop trigger if exists gark_suivi_contact_insert on public.contacts;
create trigger gark_suivi_contact_insert before insert on public.contacts
  for each row execute function public.gark_suivi_contact_insert();

revoke execute on function public.gark_suivi_devis_insert()   from public, anon, authenticated;
revoke execute on function public.gark_suivi_contact_insert() from public, anon, authenticated;

-- ------------------------------------------------------------
-- 2. AGENDA (visites et installations) — réservé à l'admin
-- ------------------------------------------------------------
create table if not exists public.agenda (
  id          uuid primary key default gen_random_uuid(),
  devis_id    uuid references public.devis(id) on delete set null,
  type        text not null default 'installation',
  client      text not null,
  telephone   text default '',
  lieu        text default '',
  debut       timestamptz not null,
  duree_h     numeric not null default 2,
  notes       text default '',
  fait        boolean not null default false,
  created_at  timestamptz not null default now(),
  constraint agenda_type_ok    check (type in ('visite','installation','autre')),
  constraint agenda_client_len check (char_length(client) between 1 and 120),
  constraint agenda_duree_ok   check (duree_h > 0 and duree_h <= 72)
);
create index if not exists agenda_debut_idx on public.agenda (debut);

alter table public.agenda enable row level security;
drop policy if exists "agenda_admin" on public.agenda;
create policy "agenda_admin" on public.agenda for all to authenticated
  using (public.is_admin()) with check (public.is_admin());
revoke all on public.agenda from anon;
grant select, insert, update, delete on public.agenda to authenticated;
revoke truncate, references, trigger on public.agenda from authenticated;

-- ------------------------------------------------------------
-- 3. TEXTES DU SITE modifiables depuis l'admin (FR / AR / EN)
--    cle = le texte français d'origine, tel qu'il est dans la page.
--    Un champ vide = on garde le texte d'origine.
--    Lecture publique (le site en a besoin), écriture admin.
-- ------------------------------------------------------------
create table if not exists public.site_textes (
  cle         text primary key,
  fr          text not null default '',
  ar          text not null default '',
  en          text not null default '',
  updated_at  timestamptz not null default now(),
  constraint site_textes_len check (
    char_length(cle) between 1 and 3000 and char_length(fr) <= 3000
    and char_length(ar) <= 3000 and char_length(en) <= 3000)
);

alter table public.site_textes enable row level security;
drop policy if exists "site_textes_read" on public.site_textes;
create policy "site_textes_read" on public.site_textes for select using (true);
drop policy if exists "site_textes_admin" on public.site_textes;
create policy "site_textes_admin" on public.site_textes for all to authenticated
  using (public.is_admin()) with check (public.is_admin());
grant select on public.site_textes to anon, authenticated;
grant insert, update, delete on public.site_textes to authenticated;
revoke insert, update, delete, truncate, references, trigger on public.site_textes from anon;
revoke truncate, references, trigger on public.site_textes from authenticated;

-- ------------------------------------------------------------
-- 4. Recharger le cache de l'API
-- ------------------------------------------------------------
notify pgrst, 'reload schema';


-- ############################################################
-- 09. supabase-securite-3.sql
-- ############################################################

-- ============================================================
--  GARK — Sécurité (3) : verrouillage des droits
--  À exécuter UNE FOIS dans Supabase > SQL Editor > New query > Run
--  (après supabase-securite-2.sql et supabase-admin-suivi.sql).
--  Peut être relancé sans risque. Rien n'est effacé.
--
--  Ce qui change :
--  1. Les visiteurs (non connectés) ne passent plus jamais par is_admin() :
--     les règles « admin » sont réservées aux comptes connectés.
--     → supprime les 2 alertes Supabase « SECURITY DEFINER exécutable ».
--  2. Les visiteurs perdent les droits d'écriture qu'ils n'utilisent pas
--     (double protection en plus des règles RLS).
--  3. Les fonctions internes ne sont plus appelables depuis l'API.
--  Le site public et l'admin marchent exactement comme avant.
-- ============================================================

-- ------------------------------------------------------------
-- 1. Lecture publique : seulement le contenu publié, sans is_admin()
--    (l'admin lit tout grâce à la règle *_admin, réservée aux connectés)
-- ------------------------------------------------------------
alter policy "avant_apres_read"  on public.avant_apres  to anon, authenticated using (status = 'published');
alter policy "realisations_read" on public.realisations to anon, authenticated using (status = 'published');
alter policy "services_read"     on public.services     to anon, authenticated using (status = 'published');
alter policy "pages_read"        on public.pages        to anon, authenticated using (status = 'published');
alter policy "tarifs_read"       on public.tarifs       to anon, authenticated using (active = true);
alter policy "avis_read"         on public.avis         to anon, authenticated using (approuve = true);

-- settings : lecture publique (nom, téléphone, logo, réseaux…), toujours vraie
drop policy if exists "settings_read" on public.settings;
create policy "settings_read" on public.settings for select to anon, authenticated using (true);

-- ------------------------------------------------------------
-- 2. Règles « admin » : seulement pour les comptes connectés
-- ------------------------------------------------------------
alter policy "avant_apres_admin"  on public.avant_apres  to authenticated;
alter policy "realisations_admin" on public.realisations to authenticated;
alter policy "services_admin"     on public.services     to authenticated;
alter policy "pages_admin"        on public.pages        to authenticated;
alter policy "tarifs_admin"       on public.tarifs       to authenticated;
alter policy "settings_admin"     on public.settings     to authenticated;
alter policy "devis_admin"        on public.devis        to authenticated;
alter policy "contacts_admin"     on public.contacts     to authenticated;
alter policy "profiles_select_own"   on public.profiles  to authenticated;
alter policy "profiles_update_own"   on public.profiles  to authenticated;
alter policy "profiles_delete_admin" on public.profiles  to authenticated;

-- ------------------------------------------------------------
-- 3. Droits des visiteurs (anon) réduits au strict nécessaire
--    - contenu du site : lecture seulement
--    - devis / contacts : envoi du formulaire seulement (pas de lecture)
-- ------------------------------------------------------------
revoke insert, update, delete, truncate, references, trigger
  on public.avant_apres, public.realisations, public.services, public.pages,
     public.tarifs, public.settings, public.avis, public.site_textes
  from anon;
revoke select, update, delete, truncate, references, trigger
  on public.devis, public.contacts
  from anon;
grant insert on public.devis, public.contacts to anon;
revoke truncate, references, trigger on public.avis from anon, authenticated;

-- ------------------------------------------------------------
-- 4. Fonctions : rien d'appelable par les visiteurs
--    is_admin() reste utilisable par les comptes connectés (règles RLS).
--    Les déclencheurs continuent de marcher (ils tournent avec les droits
--    du propriétaire).
-- ------------------------------------------------------------
revoke execute on function public.is_admin() from public, anon;
grant  execute on function public.is_admin() to authenticated;

revoke execute on function public.gark_clean_text(text, int)            from public, anon, authenticated;
revoke execute on function public.gark_check_contact_fields(text, text) from public, anon, authenticated;
revoke execute on function public.gark_client_ip_hash()                 from public, anon, authenticated;
revoke execute on function public.gark_suivi_devis_insert()             from public, anon, authenticated;
revoke execute on function public.gark_suivi_contact_insert()           from public, anon, authenticated;

-- ------------------------------------------------------------
-- 5. Recharger le cache de l'API
-- ------------------------------------------------------------
notify pgrst, 'reload schema';


-- ############################################################
-- 10. supabase-contenu.sql
-- ############################################################

-- ============================================================
--  GARK — Contenu du site modifiable depuis l'admin
--  (page Admin > « محتوى الموقع » : photos des bannières, FAQ,
--   informations légales, bandeau d'annonce, carte Google Maps)
--  À exécuter UNE FOIS dans Supabase > SQL Editor > New query > Run.
--  Peut être relancé sans risque : rien n'est effacé.
-- ============================================================

-- Une ligne par bloc de contenu, la valeur est un JSON :
--   legal   : { raison_sociale, forme_juridique, siege, rc, ice, if_fiscal,
--               patente, responsable, cndp, hebergeur_nom, hebergeur_adresse,
--               hebergeur_site }
--   images  : { index, services, service, realisations, apropos, contact,
--               devis, estimation, faq }  (adresse https de la photo)
--   faq     : { items: [ { q:{fr,ar,en}, r:{fr,ar,en}, icon } ] }
--   zones   : { items: [ {fr,ar,en} ] }  (villes / quartiers)
--   bandeau : { actif, texte:{fr,ar,en}, lien }
--   carte   : { url }  (lien « Intégrer une carte » de Google Maps)
create table if not exists public.site_contenu (
  cle         text primary key,
  valeur      jsonb not null default '{}'::jsonb,
  updated_at  timestamptz not null default now(),
  constraint site_contenu_cle_ok check (cle in ('legal','images','faq','zones','bandeau','carte')),
  constraint site_contenu_objet check (jsonb_typeof(valeur) = 'object'),
  constraint site_contenu_taille check (octet_length(valeur::text) <= 100000)
);

alter table public.site_contenu enable row level security;

-- Lecture publique (le site en a besoin), écriture réservée à l'admin connecté
drop policy if exists "site_contenu_read" on public.site_contenu;
create policy "site_contenu_read" on public.site_contenu
  for select to anon, authenticated using (true);
drop policy if exists "site_contenu_admin" on public.site_contenu;
create policy "site_contenu_admin" on public.site_contenu
  for all to authenticated using (public.is_admin()) with check (public.is_admin());

grant select on public.site_contenu to anon, authenticated;
grant insert, update, delete on public.site_contenu to authenticated;
revoke insert, update, delete, truncate, references, trigger on public.site_contenu from anon;
revoke truncate, references, trigger on public.site_contenu from authenticated;

-- Les lignes de départ (vides = le site garde son contenu d'origine)
insert into public.site_contenu (cle) values
  ('legal'), ('images'), ('faq'), ('zones'), ('bandeau'), ('carte')
on conflict (cle) do nothing;

notify pgrst, 'reload schema';


-- ############################################################
-- 11. supabase-villes.sql
-- ############################################################

-- ============================================================
--  GARK — Villes desservies (Admin > Paramètres > Zone d'intervention)
--  Ajoute le bloc « villes » dans la table site_contenu.
--  À exécuter UNE FOIS dans Supabase > SQL Editor > New query > Run
--  (après supabase-contenu.sql). Peut être relancé sans risque.
--
--  valeur = { items: [ {fr, ar, en} ], environs: true|false }
--  Le site remplace {villes}, {ville} et {zone} dans les textes
--  par ces villes. Liste vide = « Fès » comme avant.
-- ============================================================

-- 1. Autoriser la nouvelle clé « villes »
alter table public.site_contenu drop constraint if exists site_contenu_cle_ok;
alter table public.site_contenu add constraint site_contenu_cle_ok
  check (cle in ('legal','images','faq','zones','bandeau','carte','villes'));

-- 2. Ligne de départ : Fès (comme le site actuel)
insert into public.site_contenu (cle, valeur) values (
  'villes',
  '{"items":[{"fr":"Fès","ar":"فاس","en":"Fès"}],"environs":true}'::jsonb
)
on conflict (cle) do nothing;

-- Les règles de sécurité de site_contenu restent les mêmes :
-- lecture publique, écriture seulement pour le rôle admin (is_admin()).

notify pgrst, 'reload schema';


-- ############################################################
-- 12. supabase-alertes.sql
-- ############################################################

-- ============================================================
--  GARK — Alerte par email pour chaque nouveau
--  devis ou message de contact.
--
--  Envoie la nouvelle ligne à l'Edge Function « notif-devis »
--  (déjà déployée), qui envoie l'email d'alerte.
--
--  AUCUNE clé dans ce fichier. Le mot de passe du webhook est
--  lu dans Supabase Vault (secret « gark_webhook_secret »),
--  créé à la main dans le SQL Editor avant ce fichier.
--
--  À exécuter UNE fois dans Supabase > SQL Editor.
--  Sans risque à relancer.
-- ============================================================

-- 1. Extension pour appeler une URL depuis la base
create extension if not exists pg_net with schema extensions;

-- 2. Fonction appelée après chaque INSERT
create or replace function public.gark_alerte()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, vault
as $$
declare
  v_secret text;
begin
  -- Les devis créés par l'admin sur place ne déclenchent pas d'alerte
  if tg_table_name = 'devis' and coalesce(to_jsonb(new)->>'source', '') = 'terrain' then
    return new;
  end if;

  select decrypted_secret into v_secret
  from vault.decrypted_secrets
  where name = 'gark_webhook_secret'
  limit 1;

  if v_secret is null then
    return new;  -- pas encore configuré : on ne bloque rien
  end if;

  perform net.http_post(
    url     := 'https://stzydjjbhgyzdtqxvnvj.supabase.co/functions/v1/notif-devis',
    body    := jsonb_build_object('type', 'INSERT', 'table', tg_table_name, 'record', to_jsonb(new)),
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-gark-secret', v_secret),
    timeout_milliseconds := 5000
  );
  return new;
exception when others then
  -- Une alerte ratée ne doit jamais empêcher d'enregistrer la demande
  raise warning 'gark_alerte: %', sqlerrm;
  return new;
end;
$$;

revoke all on function public.gark_alerte() from public, anon, authenticated;

-- 3. Déclencheurs sur devis et contacts
drop trigger if exists gark_alerte_devis on public.devis;
create trigger gark_alerte_devis
  after insert on public.devis
  for each row execute function public.gark_alerte();

drop trigger if exists gark_alerte_contact on public.contacts;
create trigger gark_alerte_contact
  after insert on public.contacts
  for each row execute function public.gark_alerte();
