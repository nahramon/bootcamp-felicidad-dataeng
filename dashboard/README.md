# Tablero del explorador (S12, D42)

Tablero AI/BI de Databricks que responde "¿dónde me conviene vivir según lo que valoro?". La persona da una importancia de 0 a 10 a cada uno de los 11 temas (10 de indicadores más el clima), elige la dirección en los dos temas donde no hay una respuesta universal y su temperatura ideal, y el ranking de países se recalcula.

Todo se lee de las vistas de `happiness.semantica` (D40); el tablero no toca `happiness.gold`.

## Archivos

| Archivo | Dataset del tablero | Qué devuelve |
|---|---|---|
| `01_ranking_explorador.sql` | `ds_ranking` | Una fila por país y tema con importancia mayor a 0: posición, puntaje final, puntaje y aporte de cada tema. |
| `02_detalle_indicadores.sql` | `ds_detalle_indicadores` | Los indicadores de cada tema para el año elegido, con valor real y puntaje 0-100. |
| `03_clima_mensual.sql` | `ds_clima_mensual` | Temperatura, lluvia y sol típicos de cada mes por país, más la temperatura ideal elegida. |
| `explorador.lvdash.json` | (se agrega al armar el tablero) | El tablero exportado, para versionarlo. |
| `exportar_snapshot.ipynb` | — | Notebook que escribe la foto de datos (JSON) para el sitio HTML. |
| `html/index.html`, `html/app.js` | — | Sitio HTML estático con sliders que recalcula el ranking en el navegador. |

## Cómo se calcula el ranking

1. Puntaje de cada tema (0 a 100) por país y año: `v_explorador_tema`.
2. En Estructura productiva y Estilo de vida el puntaje es "más de esto". Si la persona elige `Menos`, se usa `100 - puntaje_tema`.
3. Clima: `100 * GREATEST(0, 1 - ABS(temperatura_anual_c - temperatura_ideal) / 15)` sobre `v_clima_pais`. A 15 °C o más de distancia el puntaje es 0.
4. Puntaje final: `SUM(puntaje_tema * importancia) / SUM(importancia)`, sobre los temas que tienen dato en ese país.
5. Solo entran los países con dato en temas que suman al menos el 80% de la importancia total (`peso_cubierto >= 0.8`).
6. `aporte` reparte el puntaje final entre los temas: la suma de los aportes de un país es su puntaje final.

Límites: el puntaje de cada tema es relativo a los demás países de ese año (min-max, D40), así que no se compara entre años. El clima es el promedio de 2011-2025 de las ciudades medidas, no del año elegido.

## Parámetros

Los dashboards AI/BI usan marcadores con nombre (`:anio`). La sintaxis `{{anio}}` de Semana 9 es de los dashboards y consultas legacy, y los dashboards actuales no la aceptan.

| Parámetro | Tipo | Por defecto | Lista de valores | Dataset |
|---|---|---|---|---|
| `anio` | Numeric (Integer) | 2023 | 2011 a 2025 | ranking, detalle |
| `imp_salud` | Numeric (Integer) | 5 | 0 a 10 | ranking |
| `imp_bienestar_material` | Numeric (Integer) | 5 | 0 a 10 | ranking |
| `imp_trabajo` | Numeric (Integer) | 5 | 0 a 10 | ranking |
| `imp_educacion` | Numeric (Integer) | 5 | 0 a 10 | ranking |
| `imp_gobernanza` | Numeric (Integer) | 5 | 0 a 10 | ranking |
| `imp_seguridad` | Numeric (Integer) | 5 | 0 a 10 | ranking |
| `imp_ambiente` | Numeric (Integer) | 5 | 0 a 10 | ranking |
| `imp_conectividad` | Numeric (Integer) | 5 | 0 a 10 | ranking |
| `imp_estructura_productiva` | Numeric (Integer) | 0 | 0 a 10 | ranking |
| `imp_estilo_de_vida` | Numeric (Integer) | 0 | 0 a 10 | ranking |
| `imp_clima` | Numeric (Integer) | 5 | 0 a 10 | ranking |
| `dir_estructura_productiva` | String | Más | Más, Menos | ranking |
| `dir_estilo_de_vida` | String | Más | Más, Menos | ranking |
| `temperatura_ideal` | Numeric (Decimal) | 20 | sin lista | ranking, clima |

Los dos temas en modo `elige` arrancan con importancia 0: no tienen una dirección buena para todos, así que entran solo cuando la persona los pide.

2023 es el año por defecto porque es el más reciente con todos los indicadores sobre 94% de cobertura; 2024 y 2025 no tienen suicidio ni energía renovable (D40).

## Pasos para armarlo en la UI (unas 3 horas)

### 1. Datasets (30 min)
1. En el Git folder del repo, entrar a la carpeta `dashboard/` y crear el tablero ahí (**Create > Dashboard**), con el nombre `explorador`. Así queda guardado como `explorador.lvdash.json` dentro del repo. Si la opción no aparece en el Git folder, crearlo desde **Dashboards** y exportarlo al final (paso 5).
2. Pestaña **Data > Create from SQL**: pegar `01_ranking_explorador.sql` y renombrar el dataset a `ds_ranking`.
3. Al pegar, Databricks detecta los parámetros. En cada uno, poner el tipo, el valor por defecto y la lista de valores de la tabla de arriba.
4. Correr el dataset. Con los valores por defecto tiene que devolver unos 150 a 200 países, con `posicion` 1 arriba.
5. Repetir con `02_detalle_indicadores.sql` (`ds_detalle_indicadores`) y `03_clima_mensual.sql` (`ds_clima_mensual`). Sus parámetros `anio` y `temperatura_ideal` llevan los mismos valores por defecto.

Si un dataset falla con los valores por defecto, primero correr la consulta en el SQL editor con los mismos valores para ver el error completo.

### 2. Filtros (45 min)
Todos en una sola página, arriba y a la izquierda.

| Filtro | Tipo de widget | Se conecta a |
|---|---|---|
| Año | Dropdown (single-select) | parámetro `anio` en `ds_ranking` y en `ds_detalle_indicadores` |
| Cada importancia (11) | Dropdown (single-select), o slider si la versión lo ofrece para parámetros | parámetro `imp_*` en `ds_ranking` |
| Estructura productiva: más o menos | Dropdown (single-select) | parámetro `dir_estructura_productiva` |
| Estilo de vida: más o menos | Dropdown (single-select) | parámetro `dir_estilo_de_vida` |
| Temperatura ideal (°C) | Single value | parámetro `temperatura_ideal` en `ds_ranking` y en `ds_clima_mensual` |
| País | Dropdown (single-select) sobre el campo `pais` | `ds_detalle_indicadores` y `ds_clima_mensual`, **no** `ds_ranking` |

El título de cada filtro de importancia es el nombre del tema ("Salud", "Bienestar material"...), así la persona no ve los nombres de los parámetros.

Un filtro conectado a un parámetro de dos datasets tiene que mapearse en los dos; si no, cada dataset usa su valor por defecto y los gráficos dejan de coincidir.

### 3. Visualizaciones (1 h 15 min)

| # | Widget | Dataset | Configuración |
|---|---|---|---|
| 1 | Counter "Países en el ranking" | `ds_ranking` | `COUNT DISTINCT(codigo_pais)` |
| 2 | Counter "Puntaje del primero" | `ds_ranking` | `MAX(puntaje_final)` |
| 3 | Bar "Top 15" (horizontal, apilada) | `ds_ranking` | Eje Y `pais` ordenado por `puntaje_final` descendente, eje X `SUM(aporte)`, color `tema`, filtro del widget `es_top_15 = true`. Cada barra mide el puntaje final y los colores muestran qué tema lo explica. |
| 4 | Pivot "Ranking completo" | `ds_ranking` | Filas `posicion`, `pais`, `puntaje_final`, `peso_cubierto`; columnas `tema`; valor `MAX(puntaje_tema)`. |
| 5 | Bar "Temas del país elegido" | `ds_detalle_indicadores` | Eje X `tema`, eje Y `AVG(puntaje_indicador)`. |
| 6 | Table "Indicadores del país elegido" | `ds_detalle_indicadores` | `tema`, `indicador`, `valor`, `puntaje_indicador`, `es_arrastre`. |
| 7 | Line "Clima del país elegido" | `ds_clima_mensual` | Eje X `mes`, dos series: `temperatura_media_c` y `temperatura_ideal`. |
| 8 | Text | — | Cómo leer el tablero: qué es el puntaje (0 a 100, relativo a los demás países del año), que importancia 0 saca el tema y que en modo `elige` "Menos" invierte el tema. |

El widget 5 promedia los indicadores sin aplicar la dirección elegida en Estructura productiva y Estilo de vida: muestra "más de esto".

### 4. Prueba (20 min)
El criterio de "hecho" de S12 es que cambiar pesos cambie el ranking. Probar y anotar el top 5 de cada caso:
1. Valores por defecto.
2. Todo en 0 menos Clima en 10 y temperatura ideal 10 °C: arriba tienen que quedar países fríos.
3. Lo mismo con 27 °C: arriba países cálidos.
4. Estilo de vida en 10 con `Más` y después con `Menos`: el top tiene que cambiar.
5. Todas las importancias en 0: el ranking queda vacío.
6. Año 2025: tiene que funcionar, con menos países o un orden distinto por falta de datos.

### 5. Publicar y versionar (15 min)
1. **Publish** con credenciales embebidas, para que quien lo abra no necesite permisos sobre `happiness`.
2. Si el tablero no se creó dentro del Git folder: **⋮ > Export** como `.lvdash.json` y guardarlo como `dashboard/explorador.lvdash.json`.
3. Captura de pantalla del tablero para el README del repo (S13).
4. Opcional: agregar al Workflow de S10 una tarea final de refresco del tablero después de los chequeos de calidad.

## Sitio HTML (foto de datos, D42)

Sitio estático para publicar, sin servidor ni dependencias: `html/index.html` más `html/app.js`. Lee `html/datos/explorador.json`, una foto de `v_explorador_tema` (puntaje de cada tema, país y año) y `v_clima_pais`, y recalcula el ranking en el navegador con el mismo cálculo que `01_ranking_explorador.sql`. No consulta Databricks cuando alguien lo abre, así que no usa cómputo.

### Pasos (unos 30 min)
1. En Databricks, correr `exportar_snapshot.ipynb` (las dos celdas de código). La primera escribe `/Volumes/happiness/landing/archivos/EXPLORADOR_SNAPSHOT/explorador.json` y debe imprimir unos 220 países, 10 temas y años 2011-2025.
2. Descargar el archivo desde Catalog > happiness > landing > archivos > EXPLORADOR_SNAPSHOT y guardarlo como `dashboard/html/datos/explorador.json` en el repo (crear la carpeta `datos`).
3. Probar abriendo la carpeta `html` con un servidor local (`python -m http.server` dentro de `dashboard/html`) y entrando a `localhost:8000`. Si se abre `index.html` con doble clic, el navegador bloquea la lectura y la página ofrece cargar el JSON a mano.
4. Publicar: GitHub Pages sirviendo la carpeta `dashboard/html` de `main` (Settings > Pages). En el plan gratuito de GitHub requiere repositorio público; confirmar antes qué hay en el repo.
5. Cada mes, después de que corra el Workflow, repetir los pasos 1 y 2. Automatizarlo queda para después.

### Cómo pasar a consulta en vivo
Toda la lectura de datos está en `cargarDatos()` de `app.js` y devuelve `{ meta, temas, paises }`. Para consultar Databricks en vivo se reemplaza esa función por una llamada a un servicio intermedio que lea las mismas dos vistas y devuelva esa forma. El intermedio guarda las credenciales (un service principal con permiso de lectura solo sobre `happiness.semantica`): el navegador no puede hablar directo con Databricks sin exponerlas. Una App de Databricks no sirve para esto porque [no se puede hacer pública](https://docs.databricks.com/aws/en/dev-tools/databricks-apps/permissions).

### Verificación
El cálculo en JavaScript se comparó con `01_ranking_explorador.sql` ejecutado en Spark local sobre los mismos datos de prueba: 25 escenarios al azar (años, importancias, direcciones y temperaturas) con las mismas posiciones y puntajes. Falta mirarlo en un navegador con los datos reales.
