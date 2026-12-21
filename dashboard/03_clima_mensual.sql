-- Dataset ds_clima_mensual del tablero del explorador (S12, D42).
-- Qué hace: devuelve el clima típico de cada país mes a mes (promedio 2011-2025 de happiness.semantica.v_clima_normal) junto a la
-- temperatura ideal que eligió la persona, para graficar la curva anual del país contra esa línea de referencia.
-- El tablero lo filtra por país con el mismo filtro de campo que el detalle de indicadores.
-- n_ciudades avisa los países medidos con una sola ciudad (D36).
-- Parámetro: :temperatura_ideal (decimal, °C), el mismo filtro que usa el tema Clima del ranking.
-- Esperado: 12 filas por país con clima (218 países).
SELECT codigo_pais,
       pais,
       region,
       mes,
       temperatura_media_c,
       precipitacion_total_mm,
       horas_sol_total,
       CAST(:temperatura_ideal AS DOUBLE) AS temperatura_ideal,
       n_ciudades
FROM happiness.semantica.v_clima_normal
ORDER BY pais, mes
