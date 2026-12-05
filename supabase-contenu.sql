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
