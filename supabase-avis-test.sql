-- ============================================================
--  GARK — 3 avis de TEST (cachés, ne s'affichent PAS sur le site)
--  But : voir comment marche Admin > Avis clients.
--  À exécuter APRÈS supabase-avis-analytics.sql, dans
--  Supabase > SQL Editor > New query > Run.
--  ⚠️ Ne pas cliquer « Afficher » sur ces avis : ce sont des faux.
-- ============================================================

insert into public.avis (nom, ville, service, note, texte, approuve, ordre)
select v.nom, v.ville, v.service, v.note, v.texte, false, v.ordre
from (values
  ('TEST – Client 1', 'Fès (test)', 'cameras', 5, 'TEST – Avis de démonstration, à supprimer. Installation de 4 caméras.', 1),
  ('TEST – Client 2', 'Fès (test)', 'reseau',  4, 'TEST – Avis de démonstration, à supprimer. Câblage RJ45 et Wi-Fi.', 2),
  ('TEST – Client 3', 'Fès (test)', 'cameras', 5, 'TEST – رأي تجريبي، خاصو يتمسح.', 3)
) as v(nom, ville, service, note, texte, ordre)
where not exists (select 1 from public.avis a where a.nom = v.nom);

-- ------------------------------------------------------------
--  POUR SUPPRIMER LES TESTS (avant les vrais avis) :
--  copier la ligne ci-dessous dans une nouvelle requête, puis Run.
-- ------------------------------------------------------------
-- delete from public.avis where nom like 'TEST –%';
