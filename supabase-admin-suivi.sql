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
