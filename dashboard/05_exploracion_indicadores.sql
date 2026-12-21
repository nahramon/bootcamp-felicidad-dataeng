-- Dataset ds_indicadores del tablero general de Databricks (S12, D42).
-- Qué hace: devuelve cada indicador por país para el año elegido desde happiness.semantica.v_indicador_pais_anio, la vista que ya
-- resuelve los JOIN de fact_pais_anio con dim_pais, dim_indicador y dim_tiempo (D40). El tablero lo explora con filtros de campo
-- sobre región, grupo de ingreso, tema, indicador y país, sin escribir JOIN y sin leer las tablas de Gold.
-- valor es lo observado en el año; valor_final es el observado o, si falta, el último valor de los 2 años anteriores (es_arrastre,
-- anio_dato). Cuando valor_final es NULL, el país no tiene dato de ese indicador en la ventana.
-- Parámetro: :anio (entero, 2023 por defecto), el mismo que usa ds_general.
-- Esperado: una fila por país e indicador (220 países × 39 indicadores = 8.580 filas para 2023), con valor_final NULL donde falta el dato.
SELECT codigo_pais,
       pais,
       region,
       grupo_ingreso,
       anio,
       fuente,
       codigo_indicador,
       indicador,
       tema,
       unidad,
       sentido,
       valor,
       valor_final,
       anio_dato,
       es_arrastre
FROM happiness.semantica.v_indicador_pais_anio
WHERE anio = CAST(:anio AS INT)
ORDER BY tema, indicador, pais
