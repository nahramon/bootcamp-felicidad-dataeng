-- Dataset ds_general del tablero general de Databricks (S12, D42).
-- Qué hace: ranking de países del año elegido con los 8 temas de dirección fija de happiness.semantica.v_explorador_tema, todos con
-- la misma importancia. Deja afuera Estructura productiva y Estilo de vida (no hay una dirección buena para todos) y el clima
-- (depende de la temperatura que elija cada persona); esas preferencias se exploran en el sitio HTML.
-- Puntaje final: promedio de puntaje_tema sobre los temas con dato del país. Entran los países con dato en al menos 7 de los 8 temas.
-- Parámetro: :anio (entero, 2023 por defecto), con lista de valores 2011 a 2025.
-- Esperado: unos 150 a 218 países con posicion, puntaje_final entre 0 y 100 y n_temas de 7 u 8; con 2023, la tabla y los
-- contadores del tablero salen de esta única consulta.
SELECT CAST(:anio AS INT)          AS anio,
       RANK() OVER (ORDER BY AVG(puntaje_tema) DESC) AS posicion,
       codigo_pais,
       pais,
       region,
       ROUND(AVG(puntaje_tema), 1) AS puntaje_final,
       COUNT(*)                    AS n_temas,
       MAX(CASE WHEN tema = 'Salud'                         THEN puntaje_tema END) AS salud,
       MAX(CASE WHEN tema = 'Bienestar material'            THEN puntaje_tema END) AS bienestar_material,
       MAX(CASE WHEN tema = 'Trabajo'                       THEN puntaje_tema END) AS trabajo,
       MAX(CASE WHEN tema = 'Educación y desarrollo humano' THEN puntaje_tema END) AS educacion,
       MAX(CASE WHEN tema = 'Gobernanza y libertades'       THEN puntaje_tema END) AS gobernanza,
       MAX(CASE WHEN tema = 'Seguridad'                     THEN puntaje_tema END) AS seguridad,
       MAX(CASE WHEN tema = 'Ambiente'                      THEN puntaje_tema END) AS ambiente,
       MAX(CASE WHEN tema = 'Conectividad'                  THEN puntaje_tema END) AS conectividad
FROM happiness.semantica.v_explorador_tema
WHERE anio = CAST(:anio AS INT) AND modo = 'fijo'
GROUP BY codigo_pais, pais, region
HAVING COUNT(*) >= 7
ORDER BY posicion, pais
