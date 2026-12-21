-- Dataset ds_detalle_indicadores del tablero del explorador (S12, D42).
-- Qué hace: lista cada indicador que forma los temas del explorador para el año elegido, con su valor real y su puntaje normalizado,
-- para ver por qué un país queda donde queda. El tablero lo filtra por país con un filtro de campo sobre la columna pais.
-- puntaje_indicador es x_orientado * 100 de happiness.semantica.v_explorador_indicador: 100 es el mejor valor del año entre los países
-- con dato (en modo elige es "más de esto", sin aplicar la dirección que elige la persona).
-- es_arrastre marca los valores tomados de uno de los 2 años anteriores porque el año elegido no tiene dato (D40).
-- Parámetro: :anio (entero, 2023 por defecto), el mismo filtro de año que el ranking.
-- Esperado: hasta 36 filas por país (indicadores en modo fijo o elige con dato), puntaje_indicador entre 0 y 100.
SELECT codigo_pais,
       pais,
       region,
       anio,
       tema_explorador                AS tema,
       modo,
       indicador,
       fuente,
       ROUND(valor_final, 2)          AS valor,
       es_arrastre,
       ROUND(100 * x_orientado, 1)    AS puntaje_indicador
FROM happiness.semantica.v_explorador_indicador
WHERE anio = CAST(:anio AS INT)
ORDER BY pais, tema, indicador
