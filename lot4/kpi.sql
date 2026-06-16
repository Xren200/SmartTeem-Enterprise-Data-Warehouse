-- ============================================================
-- Période : 2026-04-29 au 2026-05-10 (inclus)
-- Base     : SOC.PUBLIC
-- ============================================================

-- ============================================================
-- KPI 1 : Âge moyen des patients par pathologie
-- Retourne : une ligne par pathologie
--   pathologie | age_moyen | nb_patients
-- Trié par nombre de patients décroissant.
-- Jointure directe O_INDV (PART_ID = PATN_ID) car O_CONS.PATN_ID
-- est l'identifiant interne DWH, pas un SRC_ID de R_PART.
-- ============================================================
SELECT
    c.PATH_DSC                                                        AS pathologie,
    ROUND(AVG(DATEDIFF('year', i.BIRT_DT, CURRENT_DATE())), 1)       AS age_moyen,
    COUNT(DISTINCT c.PATN_ID)                                         AS nb_patients
FROM SOC.PUBLIC.O_CONS c
JOIN SOC.PUBLIC.O_INDV i ON i.PART_ID = c.PATN_ID
WHERE c.CONS_STRT_DTTM >= TIMESTAMP '2026-04-29 00:00:00'
  AND c.CONS_STRT_DTTM <  TIMESTAMP '2026-05-11 00:00:00'
  AND i.BIRT_DT IS NOT NULL
GROUP BY c.PATH_DSC
ORDER BY nb_patients DESC;


-- ============================================================
-- KPI 2 : Médicament le plus prescrit (en quantité) par pathologie
-- Retourne : une ligne par pathologie
--   pathologie | medicament | quantite_totale
-- Trié par quantité totale décroissante.
-- La jointure se fait sur O_TRET.CONS_ID = O_CONS.CONS_ID (1:N)
-- pour capturer toutes les prescriptions d'une consultation.
-- ============================================================
SELECT
    c.PATH_DSC          AS pathologie,
    m.MEDC_NAME         AS medicament,
    SUM(t.MEDC_QTY)     AS quantite_totale
FROM SOC.PUBLIC.O_CONS c
JOIN SOC.PUBLIC.O_TRET t ON t.CONS_ID = c.CONS_ID
JOIN SOC.PUBLIC.R_MEDC m ON m.MEDC_ID = t.MEDC_ID
WHERE c.CONS_STRT_DTTM >= TIMESTAMP '2026-04-29 00:00:00'
  AND c.CONS_STRT_DTTM <  TIMESTAMP '2026-05-11 00:00:00'
GROUP BY c.PATH_DSC, m.MEDC_NAME
QUALIFY ROW_NUMBER() OVER (PARTITION BY c.PATH_DSC ORDER BY SUM(t.MEDC_QTY) DESC) = 1
ORDER BY quantite_totale DESC;


-- ============================================================
-- KPI 3 : Nombre de chambres distinctes utilisées par pathologie
-- Retourne : une ligne par pathologie
--   pathologie | nb_chambres
-- Trié par nombre de chambres décroissant.
-- ============================================================
SELECT
    c.PATH_DSC                      AS pathologie,
    COUNT(DISTINCT h.ROOM_NUM)      AS nb_chambres
FROM SOC.PUBLIC.O_CONS c
JOIN SOC.PUBLIC.O_HOSP h ON h.CONS_ID = c.CONS_ID
WHERE c.CONS_STRT_DTTM >= TIMESTAMP '2026-04-29 00:00:00'
  AND c.CONS_STRT_DTTM <  TIMESTAMP '2026-05-11 00:00:00'
GROUP BY c.PATH_DSC
ORDER BY nb_chambres DESC;


-- ============================================================
-- KPI 4 : Proportion de médecins par spécialité ayant diagnostiqué chaque pathologie
-- Retourne : une ligne par (pathologie, spécialité)
--   pathologie | specialite | nb_medecins | pourcentage
-- Le pourcentage est calculé sur le total des médecins diagnostiquants
-- de la pathologie (toutes spécialités confondues).
-- ============================================================
SELECT
    c.PATH_DSC                                  AS pathologie,
    rp.SRC_TYP                                  AS specialite,
    COUNT(DISTINCT c.STFF_ID)                   AS nb_medecins,
    ROUND(
        COUNT(DISTINCT c.STFF_ID) * 100.0
        / SUM(COUNT(DISTINCT c.STFF_ID)) OVER (PARTITION BY c.PATH_DSC),
        1
    )                                            AS pourcentage
FROM SOC.PUBLIC.O_CONS c
JOIN SOC.PUBLIC.R_PART rp
    ON rp.PART_ID = c.STFF_ID
   AND rp.SRC_TYP != 'Patient'
WHERE c.CONS_STRT_DTTM >= TIMESTAMP '2026-04-29 00:00:00'
  AND c.CONS_STRT_DTTM <  TIMESTAMP '2026-05-11 00:00:00'
GROUP BY c.PATH_DSC, rp.SRC_TYP
ORDER BY c.PATH_DSC, pourcentage DESC;


-- ============================================================
-- KPI 5 : Proportion de patients hospitalisés ayant passé au moins une nuit
-- Retourne : une seule ligne globale (toutes pathologies)
--   total_patients_hospitalises | patients_au_moins_une_nuit | pourcentage
-- Population : patients dont l'hospitalisation a DÉMARRÉ pendant la période.
-- "Au moins une nuit" = date calendaire de sortie > date calendaire d'entrée.
-- ============================================================
WITH hospitalisations_periode AS (
    SELECT
        c.PATN_ID,
        h.HOSP_STRT_DTTM,
        h.HOSP_END_DTTM
    FROM SOC.PUBLIC.O_HOSP h
    JOIN SOC.PUBLIC.O_CONS c ON c.CONS_ID = h.CONS_ID
    WHERE h.HOSP_STRT_DTTM >= TIMESTAMP '2026-04-29 00:00:00'
      AND h.HOSP_STRT_DTTM <  TIMESTAMP '2026-05-11 00:00:00'
)
SELECT
    COUNT(DISTINCT PATN_ID)                                           AS total_patients_hospitalises,
    COUNT(DISTINCT CASE
        WHEN CAST(HOSP_END_DTTM AS DATE) > CAST(HOSP_STRT_DTTM AS DATE)
        THEN PATN_ID
    END)                                                              AS patients_au_moins_une_nuit,
    ROUND(
        COUNT(DISTINCT CASE
            WHEN CAST(HOSP_END_DTTM AS DATE) > CAST(HOSP_STRT_DTTM AS DATE)
            THEN PATN_ID
        END) * 100.0
        / NULLIF(COUNT(DISTINCT PATN_ID), 0),
        1
    )                                                                 AS pourcentage
FROM hospitalisations_periode;


-- ============================================================
-- KPI 6 : Nombre de chambres non occupées pendant la période
-- Retourne : une seule valeur
--   chambres_non_occupees
-- Seules les chambres créées avant la fin de la période sont considérées
-- (CRTN_DT < 2026-05-11) pour exclure les chambres inexistantes à l'époque.
-- Chevauchement : hospitalisation active si elle a commencé avant la fin
-- ET n'est pas terminée avant le début de la période.
-- ============================================================
SELECT
    COUNT(*) AS chambres_non_occupees
FROM SOC.PUBLIC.R_ROOM r
WHERE r.CRTN_DT < TIMESTAMP '2026-05-11 00:00:00'
  AND NOT EXISTS (
      SELECT 1
      FROM SOC.PUBLIC.O_HOSP h
      WHERE h.ROOM_NUM = r.ROOM_NUM
        AND h.HOSP_STRT_DTTM <  TIMESTAMP '2026-05-11 00:00:00'
        AND (
            h.HOSP_END_DTTM IS NULL
            OR h.HOSP_END_DTTM >= TIMESTAMP '2026-04-29 00:00:00'
        )
  );
