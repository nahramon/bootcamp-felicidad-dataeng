-- Dataset ds_ranking del tablero "Explorador: dónde vivir según lo que valorás" (S12, D42).
-- Qué hace: arma el ranking de países para el año elegido ponderando los 10 temas de happiness.semantica.v_explorador_tema y el
-- tema Clima con la importancia (0 a 10) que la persona da a cada uno. Importancia 0 saca el tema del ranking.
-- Temas en modo elige (Estructura productiva, Estilo de vida): el puntaje de la vista es "más de esto"; si la persona elige 'Menos'
-- se usa 100 - puntaje_tema.
-- Clima: puntaje por cercanía de la temperatura anual típica (v_clima_pais) a la temperatura ideal:
--   100 * GREATEST(0, 1 - ABS(temperatura_anual_c - temperatura_ideal) / 15), con 15 °C como distancia a partir de la cual vale 0 (D40).
-- Puntaje final por país: SUM(puntaje_tema * importancia) / SUM(importancia), sumando solo los temas con dato para ese país.
-- peso_cubierto es la parte de la importancia total que tiene dato en el país; entran al ranking solo los países con al menos 80%,
-- para que un país con pocos temas medidos no quede arriba por promediar solo esos (D42).
-- Formato largo: una fila por país y tema con importancia mayor a 0. aporte = puntaje_tema * importancia / importancia cubierta,
-- así que la suma de aporte de un país es su puntaje_final; con eso se arma la barra apilada del ranking.
-- Parámetros (named parameter markers de los dashboards AI/BI; los dashboards no aceptan la sintaxis {{ }} de Semana 9):
--   :anio (entero, 2023 por defecto), :imp_salud, :imp_bienestar_material, :imp_trabajo, :imp_educacion, :imp_gobernanza,
--   :imp_seguridad, :imp_ambiente, :imp_conectividad, :imp_estructura_productiva, :imp_estilo_de_vida, :imp_clima (enteros 0 a 10),
--   :dir_estructura_productiva y :dir_estilo_de_vida ('Más' o 'Menos'), :temperatura_ideal (decimal, °C).
-- Esperado: con los valores por defecto, unos 150 a 200 países con posición, puntaje_final entre 0 y 100 y suma de aporte igual a
-- puntaje_final por país; cambiar una importancia o una dirección cambia el orden.
WITH pesos AS (
  SELECT tema, CAST(importancia AS INT) AS importancia
  FROM VALUES
    ('Salud',                         :imp_salud),
    ('Bienestar material',            :imp_bienestar_material),
    ('Trabajo',                       :imp_trabajo),
    ('Educación y desarrollo humano', :imp_educacion),
    ('Gobernanza y libertades',       :imp_gobernanza),
    ('Seguridad',                     :imp_seguridad),
    ('Ambiente',                      :imp_ambiente),
    ('Conectividad',                  :imp_conectividad),
    ('Estructura productiva',         :imp_estructura_productiva),
    ('Estilo de vida',                :imp_estilo_de_vida),
    ('Clima',                         :imp_clima)
    AS p(tema, importancia)
),
temas_pais AS (
  SELECT t.codigo_pais, t.pais, t.region, t.tema,
         CASE WHEN t.modo = 'elige'
                   AND ((t.tema = 'Estructura productiva' AND :dir_estructura_productiva = 'Menos')
                     OR (t.tema = 'Estilo de vida'        AND :dir_estilo_de_vida        = 'Menos'))
              THEN 100 - t.puntaje_tema
              ELSE t.puntaje_tema
         END AS puntaje_tema,
         t.n_indicadores
  FROM happiness.semantica.v_explorador_tema t
  WHERE t.anio = CAST(:anio AS INT)
  UNION ALL
  SELECT c.codigo_pais, c.pais, c.region, 'Clima' AS tema,
         ROUND(100 * GREATEST(0, 1 - ABS(c.temperatura_anual_c - CAST(:temperatura_ideal AS DOUBLE)) / 15), 2) AS puntaje_tema,
         CAST(NULL AS BIGINT) AS n_indicadores
  FROM happiness.semantica.v_clima_pais c
),
paises AS (
  SELECT DISTINCT codigo_pais, pais, region FROM temas_pais
),
grilla AS (
  SELECT p.codigo_pais, p.pais, p.region, w.tema, w.importancia, t.puntaje_tema, t.n_indicadores
  FROM paises p
  CROSS JOIN pesos w
  LEFT JOIN temas_pais t ON t.codigo_pais = p.codigo_pais AND t.tema = w.tema
  WHERE w.importancia > 0
),
por_pais AS (
  SELECT codigo_pais,
         SUM(CASE WHEN puntaje_tema IS NOT NULL THEN importancia END) AS importancia_cubierta,
         SUM(importancia)                                             AS importancia_total,
         try_divide(SUM(puntaje_tema * importancia), SUM(CASE WHEN puntaje_tema IS NOT NULL THEN importancia END)) AS puntaje_final
  FROM grilla
  GROUP BY codigo_pais
),
ranking AS (
  SELECT codigo_pais,
         ROUND(puntaje_final, 2)                                       AS puntaje_final,
         ROUND(try_divide(importancia_cubierta, importancia_total), 3) AS peso_cubierto,
         importancia_cubierta,
         RANK() OVER (ORDER BY puntaje_final DESC)                     AS posicion
  FROM por_pais
  WHERE try_divide(importancia_cubierta, importancia_total) >= 0.8
)
SELECT CAST(:anio AS INT)        AS anio,
       r.posicion,
       r.posicion <= 15          AS es_top_15,
       g.codigo_pais,
       g.pais,
       g.region,
       r.puntaje_final,
       r.peso_cubierto,
       g.tema,
       g.importancia,
       g.puntaje_tema,
       ROUND(try_divide(g.puntaje_tema * g.importancia, r.importancia_cubierta), 2) AS aporte,
       g.n_indicadores,
       g.puntaje_tema IS NOT NULL AS tiene_dato
FROM grilla g
JOIN ranking r ON r.codigo_pais = g.codigo_pais
ORDER BY r.posicion, g.pais, g.importancia DESC, g.tema
