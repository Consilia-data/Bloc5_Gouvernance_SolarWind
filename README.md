# Bloc 5:  Gouvernance des données avec Unity Catalog

Ce TP Databricks de LYRA Academy répond à une question concrète : **comment permettre à deux utilisateurs de consulter la production électrique d’un site tout en réservant l’adresse e-mail du contact à l’équipe d’exploitation ?**

À partir des trois fichiers CSV du projet SolarWind, vous allez créer des groupes de compte, accorder des droits de lecture avec `GRANT`, appliquer un masque à une colonne et vérifier le résultat dans deux sessions Databricks.

## Prérequis

- Un workspace Databricks avec **Unity Catalog** et un **SQL Warehouse**.
- Deux comptes de test distincts, appelés **Alice** et **Samir** dans le TP.
- Pour le formateur, les droits nécessaires pour gérer les groupes, lire le volume source, créer les tables et la fonction de masquage, puis accorder les privilèges.
- Pour les participants, l’accès au notebook et la permission `CAN USE` sur le SQL Warehouse.

## Données utilisées

Le TP réutilise les fichiers du Bloc 1 dans le volume `/Volumes/energy_catalog/landing_energy/raw_files/`.

| Fichier | Contenu |
|---|---|
| `sites.csv` | Référentiel des six sites solaires et éoliens |
| `solar_production.csv` | Mesures de production solaire en kWh |
| `wind_production.csv` | Mesures de production éolienne en kWh |

Les deux adresses de contact utilisées pour la démonstration sont ajoutées directement en SQL. Les trois CSV d’origine restent inchangés.

## Exécuter le notebook

Ouvrez `Bloc5_Gouvernance_SolarWind.sql` dans Databricks et sélectionnez le SQL Warehouse. Le **formateur réalise les sections 1 à 4**. Pour la **section 5**, Alice et Samir exécutent les mêmes requêtes, chacun dans sa propre session.

| Section | Manipulation |
|---|---|
| **1. Créer les groupes** | Dans **Settings > Identity and access > Groups > Manage**, créer `lyra_tp5_lecteurs` et `lyra_tp5_exploitation`. Ajouter Alice et Samir au groupe lecteurs, puis Samir seul au groupe exploitation. |
| **2. Préparer les données** | Réunir les mesures solaires et éoliennes, calculer les kWh par site et les joindre au référentiel pour créer `tp5_contacts_sites`. |
| **3. Protéger les contacts** | Appliquer la fonction `tp5_masquer_email` à la colonne `email_contact` avec `SET MASK`. Créer ensuite `tp5_synthese_energie`, qui contient uniquement le nombre de sites et les kWh par technologie. |
| **4. Accorder la lecture** | Accorder au groupe lecteurs `USE CATALOG` sur `energy_catalog`, `USE SCHEMA` sur `gold_energy` et `SELECT` sur les deux tables. Vérifier les droits avec `SHOW GRANTS`. |
| **5. Tester les accès** | Vérifier l’identité active avec `current_user()`, puis comparer l’e-mail et les kWh affichés pour le même site. |

## Vérifier le masquage

Exécutez cette requête une première fois avec le compte d’Alice, puis avec celui de Samir.

```sql
SELECT
    current_user() AS utilisateur,
    site_name,
    total_kwh,
    email_contact
FROM energy_catalog.gold_energy.tp5_contacts_sites
WHERE site_id = 'SITE_SOL_01';
```

**Résultat attendu pour le site Les Garrigues PV**

| Compte | Groupes | Production (kWh) | Contact affiché |
|---|---|---:|---|
| Alice | Lecteurs | 7 510,593 | `***` |
| Samir | Lecteurs et exploitation | 7 510,593 | Adresse e-mail en clair |

Le privilège `SELECT` permet aux deux comptes de lire la table. Le masque détermine ensuite la valeur affichée dans `email_contact` selon le groupe du lecteur. Une adresse absente reste `NULL`.

## Consulter la synthèse énergétique

Les deux comptes peuvent également interroger `energy_catalog.gold_energy.tp5_synthese_energie`. Cette table agrège la production par technologie et ne contient aucune adresse e-mail ni aucun identifiant de site.

| Technologie | Nombre de sites | Production totale (kWh) |
|---|---:|---:|
| `solar` | 3 | 23 353,881 |
| `wind` | 3 | 68 477,810 |
