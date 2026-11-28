-- ============================================================
--  GARK — Estimation en ligne + Devis sur place
--  À exécuter dans Supabase > SQL Editor (après supabase-gark.sql).
--  GARK ne vend pas de matériel : les prix ci-dessous concernent
--  UNIQUEMENT l'installation et le raccordement (main d'œuvre).
--  Prix PROVISOIRES, en DH TTC : modifiez-les ensuite dans l'admin > Tarifs.
--  Le script peut être relancé sans risque (il ne touche pas aux prix déjà modifiés).
-- ============================================================

-- 1. Grille de tarifs ------------------------------------------------
create table if not exists public.tarifs (
  id          uuid primary key default gen_random_uuid(),
  code        text unique not null,
  categorie   text not null,     -- pose | cheminement | mur | forfait | autre
  label       text not null,
  unite       text default 'u',  -- u | m | forfait | traversée
  prix        numeric not null default 0,   -- prix TTC en DH
  valeur      numeric,
  tech        text,
  sort_order  integer default 0,
  active      boolean default true,
  updated_at  timestamptz default now()
);

alter table public.tarifs enable row level security;
drop policy if exists "tarifs_read" on public.tarifs;
create policy "tarifs_read" on public.tarifs for select using (active = true or public.is_admin());
drop policy if exists "tarifs_admin" on public.tarifs;
create policy "tarifs_admin" on public.tarifs for all using (public.is_admin()) with check (public.is_admin());
-- droits d'accès (lecture pour tous, modification réservée à l'admin via la règle ci-dessus)
grant select on public.tarifs to anon, authenticated;
grant insert, update, delete on public.tarifs to authenticated;

-- Si une ancienne version de ce script a été lancée : on retire les articles de matériel
delete from public.tarifs where code in (
  'cam_2mp_int','cam_2mp_ext','cam_4mp_int','cam_4mp_ext','cam_4k_int','cam_4k_ext',
  'opt_audio','opt_couleur','rec_4','rec_8','rec_16','rec_32','hdd_1','hdd_2','hdd_4','hdd_6',
  'cable_rj45','cable_coax','mo_camera','acc_camera','mo_config','alarme_kit','interphone_kit'
);
-- … et on passe le prix au mètre du câble aux nouveaux prix (pose seulement), s'ils n'ont pas été modifiés
update public.tarifs set prix = 5,  label = 'Passage du câble fixé directement (colliers)', categorie = 'cheminement', sort_order = 20 where code = 'route_direct'   and prix = 3;
update public.tarifs set prix = 12, label = 'Passage du câble en goulotte (pose de la goulotte)', categorie = 'cheminement', sort_order = 21 where code = 'route_goulotte' and prix = 15;
update public.tarifs set prix = 10, label = 'Passage du câble en gaine', categorie = 'cheminement', sort_order = 22 where code = 'route_gaine' and prix = 10;
update public.tarifs set prix = 40, label = 'Passage enterré (creusage de la tranchée)', categorie = 'cheminement', sort_order = 23 where code = 'route_enterre' and prix = 45;

insert into public.tarifs (code, categorie, label, unite, prix, sort_order) values
-- Pose des caméras
('pose_cam_int', 'pose', 'Pose et fixation d''une caméra intérieure', 'u', 150, 10),
('pose_cam_ext', 'pose', 'Pose et fixation d''une caméra extérieure', 'u', 200, 11),
('racc_camera',  'pose', 'Raccordement d''une caméra (connecteurs, test)', 'u', 30, 12),
-- Passage du câble (au mètre, pose seulement)
('route_direct',   'cheminement', 'Passage du câble fixé directement (colliers)',      'm',  5, 20),
('route_goulotte', 'cheminement', 'Passage du câble en goulotte (pose de la goulotte)', 'm', 12, 21),
('route_gaine',    'cheminement', 'Passage du câble en gaine',                          'm', 10, 22),
('route_enterre',  'cheminement', 'Passage enterré (creusage de la tranchée)',          'm', 40, 23),
-- Traversées de murs (perçage)
('mur_placo',  'mur', 'Perçage cloison plâtre / placo', 'traversée',  30, 30),
('mur_brique', 'mur', 'Perçage mur en brique',          'traversée',  50, 31),
('mur_beton',  'mur', 'Perçage mur en béton',           'traversée', 100, 32),
('mur_pierre', 'mur', 'Perçage mur en pierre',          'traversée', 120, 33),
-- Forfaits
('inst_enregistreur', 'forfait', 'Installation de l''enregistreur et du disque dur', 'forfait', 200, 40),
('config_app',        'forfait', 'Configuration (enregistrement, détection, application smartphone)', 'forfait', 200, 41),
('pose_alarme',       'forfait', 'Installation d''une alarme (centrale, détecteurs, sirène)', 'forfait', 500, 42),
('pose_interphone',   'forfait', 'Installation d''un interphone vidéo', 'forfait', 400, 43),
('pose_ecran',        'forfait', 'Installation d''un écran de visualisation', 'forfait', 100, 44),
('deplacement',       'forfait', 'Déplacement', 'forfait', 0, 50)
on conflict (code) do nothing;

-- 2. Nouveaux champs dans les demandes de devis ----------------------
alter table public.devis add column if not exists source          text default 'formulaire';  -- formulaire | estimation | terrain
alter table public.devis add column if not exists estimation      jsonb;     -- réponses du client (estimation en ligne)
alter table public.devis add column if not exists estimation_min  numeric;
alter table public.devis add column if not exists estimation_max  numeric;
alter table public.devis add column if not exists devis_terrain   jsonb;     -- relevé fait sur place (caméras, distances, murs…)
