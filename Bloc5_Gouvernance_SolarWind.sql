-- Databricks notebook source
-- MAGIC %md
-- MAGIC # Bloc 5 · Qui peut voir le contact d’un site SolarWind ?
-- MAGIC Notebook SQL à ouvrir dans Databricks et à connecter à un SQL Warehouse avec Unity Catalog.
-- MAGIC
-- MAGIC Les analystes doivent consulter les kWh produits par site. Seule l’équipe exploitation a besoin de l’adresse du contact. Le formateur réalise les sections 1 à 4 ; les participants testent la section 5 sous leur propre identité.

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## 1 · Créer les groupes et préparer les deux profils
-- MAGIC 1. Comme administrateur du workspace, ouvrir **Avatar → Settings → Identity and access → Groups → Manage**.
-- MAGIC 2. Cliquer sur **Add Group → Add new**, saisir `lyra_tp5_lecteurs`, puis **Add**. Répéter pour `lyra_tp5_exploitation`. Utiliser des groupes de compte compatibles Unity Catalog.
-- MAGIC 3. Ouvrir chaque groupe, puis **Members → Add members**. Ajouter Alice et Samir (deux comptes de test existants) à **lecteurs**. Ajouter uniquement Samir à **exploitation**.
-- MAGIC 4. Donner aux deux comptes l’accès au workspace, au notebook en lecture/exécution et **CAN USE** sur le warehouse. Si « Add new » est absent, demander la création des groupes à l’administrateur.
-- MAGIC
-- MAGIC Le formateur doit pouvoir lire le volume du Bloc 1, créer des tables et une fonction dans `energy_catalog.gold_energy`, appliquer le masque et accorder les privilèges de la section 4.

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## 2 · Réutiliser les trois CSV et ajouter deux contacts fictifs
-- MAGIC Les fichiers restent dans le volume du Bloc 1. La requête calcule le total des kWh par site et ajoute deux adresses de démonstration ; les autres sites n’ont aucun contact renseigné. La colonne `email_contact` représente une donnée personnelle (PII).

-- COMMAND ----------

USE CATALOG energy_catalog;
USE SCHEMA gold_energy;

-- COMMAND ----------

CREATE TABLE IF NOT EXISTS tp5_contacts_sites USING DELTA AS
WITH mesures AS (
  SELECT site_id, TRY_CAST(production_kwh AS DECIMAL(18,3)) AS kwh
  FROM read_files('/Volumes/energy_catalog/landing_energy/raw_files/solar_production.csv',
                  format => 'csv', header => true)
  UNION ALL
  SELECT site_id, TRY_CAST(production_kwh AS DECIMAL(18,3)) AS kwh
  FROM read_files('/Volumes/energy_catalog/landing_energy/raw_files/wind_production.csv',
                  format => 'csv', header => true)
),
production AS (
  SELECT site_id, SUM(kwh) AS total_kwh
  FROM mesures WHERE kwh >= 0 GROUP BY site_id
)
SELECT s.site_id, s.site_name, s.technology, p.total_kwh,
       CASE s.site_id
         WHEN 'SITE_SOL_01' THEN 'rboudiba@consilia-data.com' --Moi le formateur
         WHEN 'SITE_WIN_01' THEN 'yboucetta@consilia-data.com'
       END AS email_contact
FROM read_files('/Volumes/energy_catalog/landing_energy/raw_files/sites.csv',
                format => 'csv', header => true) AS s
LEFT JOIN production AS p ON s.site_id = p.site_id;

-- COMMAND ----------

select * from gold_energy.tp5_contacts_sites

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## 3  Masquer la PII et anonymisation
-- MAGIC **Masquage dynamique.** La table conserve l’adresse. À la lecture, Unity Catalog renvoie sa valeur au groupe exploitation et des astérisques aux autres lecteurs. Un contact absent reste NULL.
-- MAGIC
-- MAGIC **Anonymisation du jeu de démonstration.** Pour diffuser uniquement les résultats énergétiques, créer une seconde table contenant le total par technologie. Elle exclut les contacts, les identifiants et les noms de sites ; aucune ligne n’y représente une personne.

-- COMMAND ----------

CREATE FUNCTION IF NOT EXISTS tp5_masquer_email(email STRING)
RETURNS STRING
RETURN CASE
  WHEN email IS NULL THEN NULL
  WHEN is_account_group_member('lyra_tp5_exploitation') THEN email
  ELSE '***'
END;

-- COMMAND ----------

ALTER TABLE tp5_contacts_sites
ALTER COLUMN email_contact SET MASK tp5_masquer_email;

-- COMMAND ----------

CREATE TABLE IF NOT EXISTS tp5_synthese_energie USING DELTA AS
SELECT technology, COUNT(*) AS nb_sites, SUM(total_kwh) AS total_kwh
FROM tp5_contacts_sites
GROUP BY technology;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## 4 · Accorder les accès avec GRANT
-- MAGIC Le groupe commun reçoit le droit d’utiliser le catalogue et le schéma, puis de lire les deux tables du TP. L’appartenance au groupe exploitation règle uniquement l’affichage du contact.

-- COMMAND ----------

GRANT USE CATALOG ON CATALOG energy_catalog TO `lyra_tp5_lecteurs`;
GRANT USE SCHEMA ON SCHEMA energy_catalog.gold_energy TO `lyra_tp5_lecteurs`;
GRANT SELECT ON TABLE tp5_contacts_sites TO `lyra_tp5_lecteurs`;
GRANT SELECT ON TABLE tp5_synthese_energie TO `lyra_tp5_lecteurs`;
SHOW GRANTS ON TABLE tp5_contacts_sites;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## 5 · Comparer la même requête avec les deux comptes
-- MAGIC Alice puis Samir exécutent **uniquement les trois cellules ci-dessous**, chacun dans sa session. La première confirme l’identité active.
-- MAGIC
-- MAGIC | Compte | Contact du site SITE_SOL_01 | Synthèse par technologie |
-- MAGIC |---|---|---|
-- MAGIC | Alice · lecteurs | *** | Totaux solaire et éolien |
-- MAGIC | Samir · lecteurs et exploitation | lea.martin@example.org | Mêmes totaux |
-- MAGIC
-- MAGIC Avec les CSV fournis, la synthèse contient deux lignes et trois sites par technologie. Comparer les kWh entre les deux sessions : le masque porte uniquement sur l’adresse.

-- COMMAND ----------

SELECT current_user() AS utilisateur,
       is_account_group_member('lyra_tp5_lecteurs') AS lecteur,
       is_account_group_member('lyra_tp5_exploitation') AS exploitation;

-- COMMAND ----------

SELECT site_id, site_name, total_kwh, email_contact
FROM energy_catalog.gold_energy.tp5_contacts_sites
WHERE site_id IN ('SITE_SOL_01', 'SITE_WIN_01')
ORDER BY site_id;

-- COMMAND ----------

SELECT technology, nb_sites, total_kwh
FROM energy_catalog.gold_energy.tp5_synthese_energie
ORDER BY technology;