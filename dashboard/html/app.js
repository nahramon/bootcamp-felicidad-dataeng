// Lógica del explorador HTML (S12, D42): carga la foto de datos y recalcula el ranking en el navegador.
// El cálculo replica dashboard/01_ranking_explorador.sql: puntaje final = SUM(puntaje_tema * importancia) / SUM(importancia)
// sobre los temas con dato del país; en los temas en modo elige, la dirección "Menos" usa 100 - puntaje; el clima puntúa por cercanía
// de la temperatura anual a la ideal (15 °C o más de distancia valen 0); solo entran los países con dato en temas que suman al menos
// el 80% de la importancia elegida.
// Toda la lectura de datos pasa por cargarDatos(): para pasar a consulta en vivo a Databricks solo se cambia esa función.
'use strict';

const TEMA_CLIMA = 'Clima';
const UMBRAL_COBERTURA = 0.8;
const DISTANCIA_MAX_C = 15;

// Devuelve la foto de datos con la forma { meta, temas, paises } que escribe dashboard/exportar_snapshot.ipynb.
async function cargarDatos(url) {
  const r = await fetch(url, { cache: 'no-cache' });
  if (!r.ok) throw new Error('No se pudo leer ' + url + ' (' + r.status + ')');
  return r.json();
}

function puntajeClima(pais, tIdeal) {
  if (!pais.clima || pais.clima.t == null) return null;
  const p = 100 * Math.max(0, 1 - Math.abs(pais.clima.t - tIdeal) / DISTANCIA_MAX_C);
  return Math.round(p * 100) / 100;
}

// params: { anio, imp: {tema: 0..10}, dir: {tema: 'Más'|'Menos'}, tIdeal }
// Devuelve los países del ranking ordenados, cada uno con posicion, puntaje, cobertura y el aporte de cada tema.
function calcularRanking(datos, params) {
  const modo = {};
  datos.temas.forEach(t => { modo[t.nombre] = t.modo; });
  const nombres = Object.keys(params.imp).filter(t => params.imp[t] > 0);
  const total = nombres.reduce((s, t) => s + params.imp[t], 0);
  const filas = [];
  if (total === 0) return filas;
  for (const p of datos.paises) {
    const pt = (p.puntajes && p.puntajes[params.anio]) || {};
    let suma = 0, cubierta = 0;
    const temas = [];
    for (const t of nombres) {
      let v = t === TEMA_CLIMA ? puntajeClima(p, params.tIdeal) : (pt[t] == null ? null : pt[t]);
      if (v != null && modo[t] === 'elige' && params.dir[t] === 'Menos') v = 100 - v;
      const w = params.imp[t];
      temas.push({ tema: t, importancia: w, puntaje: v });
      if (v != null) { suma += v * w; cubierta += w; }
    }
    if (cubierta === 0 || cubierta / total < UMBRAL_COBERTURA) continue;
    const final = suma / cubierta;
    temas.forEach(x => { x.aporte = x.puntaje == null ? 0 : x.puntaje * x.importancia / cubierta; });
    filas.push({ codigo: p.c, pais: p.n, region: p.r, puntaje: final, cobertura: cubierta / total, temas, clima: p.clima });
  }
  filas.sort((a, b) => b.puntaje - a.puntaje || a.pais.localeCompare(b.pais));
  filas.forEach((f, i) => { f.posicion = i > 0 && f.puntaje === filas[i - 1].puntaje ? filas[i - 1].posicion : i + 1; });
  return filas;
}

if (typeof module !== 'undefined') module.exports = { calcularRanking, puntajeClima };
