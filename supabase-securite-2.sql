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
