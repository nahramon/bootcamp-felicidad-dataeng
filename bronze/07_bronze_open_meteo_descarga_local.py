"""Descarga local de clima diario de Open-Meteo (Archive API) para las ciudades de
happiness.meta.config_ciudades_clima.

Se corre fuera de Databricks (D22): la API gratuita devuelve 429 desde infraestructura
compartida y 400 si una llamada pide demasiados datos. Por eso se piden 10 ciudades por
llamada y el script es reanudable: saltea los lotes que ya están en disco.

Entrada: config_ciudades_clima.csv, exportado desde Databricks con
    SELECT iso3, country, city, city_ascii, lat, lng, capital
    FROM happiness.meta.config_ciudades_clima
    ORDER BY iso3, prioridad;
Salida: open_meteo_batches/open_meteo_batch_NN.json (respuesta cruda de la API, sin
modificar) y open_meteo_batches/log_corridas.csv (un registro por intento).
Los JSON se suben a /Volumes/happiness/landing/archivos/OPEN_METEO/.
"""
import csv
import datetime
import random
import time
from pathlib import Path

import requests

ARCHIVO_CIUDADES = "config_ciudades_clima.csv"
CARPETA_SALIDA = Path("open_meteo_batches")
ARCHIVO_LOG = CARPETA_SALIDA / "log_corridas.csv"
FECHA_INICIO = "2011-01-01"
FECHA_FIN = "2025-12-31"
VARIABLES_DIARIAS = "temperature_2m_mean,precipitation_sum,sunshine_duration"
BATCH_SIZE = 10                 # fijo: bronze reconstruye la ciudad por posición (D23)
MAX_REINTENTOS = 3
ESPERA_INICIAL_429_SEG = 60
PAUSA_ENTRE_BATCHES_SEG = 300
PAUSA_TRAS_FALLO_SEG = 300
MAX_BATCHES_POR_CORRIDA = 5     # la cuota gratuita alcanza para pocos lotes por día

CARPETA_SALIDA.mkdir(exist_ok=True)

# El orden del CSV define la posición global de cada ciudad (D23).
with open(ARCHIVO_CIUDADES, newline="", encoding="utf-8") as f:
    ciudades = list(csv.DictReader(f))

print(f"Ciudades totales: {len(ciudades)}")


def log_evento(numero_batch, estado, detalle=""):
    """Agrega un registro al log. Si el archivo está bloqueado (OneDrive, Excel),
    reintenta dos veces y después sigue sin registrar: el log no frena la descarga."""
    for intento in range(3):
        try:
            nuevo = not ARCHIVO_LOG.exists()
            with open(ARCHIVO_LOG, "a", newline="", encoding="utf-8") as f:
                w = csv.writer(f)
                if nuevo:
                    w.writerow(["timestamp", "batch", "estado", "detalle"])
                w.writerow([datetime.datetime.now().isoformat(timespec="seconds"), numero_batch, estado, detalle])
            return
        except OSError as e:
            if intento < 2:
                time.sleep(1)
            else:
                print(f"  (aviso: no se pudo escribir en {ARCHIVO_LOG}: {e})")


def llamar_batch(lote, numero_batch):
    params = {
        "latitude": ",".join(c["lat"] for c in lote),
        "longitude": ",".join(c["lng"] for c in lote),
        "start_date": FECHA_INICIO,
        "end_date": FECHA_FIN,
        "daily": VARIABLES_DIARIAS,
        "timezone": "UTC",
    }
    espera = ESPERA_INICIAL_429_SEG
    for intento in range(1, MAX_REINTENTOS + 1):
        try:
            resp = requests.get("https://archive-api.open-meteo.com/v1/archive", params=params, timeout=60)
        except requests.exceptions.RequestException as e:
            print(f"  Error de red: {e}")
            log_evento(numero_batch, "error_red", str(e))
            return None, "error_red"

        if resp.status_code == 429:
            # Retry-After del servidor tiene prioridad sobre el backoff propio
            retry_after = resp.headers.get("Retry-After")
            espera_real = int(retry_after) if retry_after and retry_after.isdigit() else espera
            print(f"  429, esperando {espera_real}s (intento {intento}/{MAX_REINTENTOS})")
            log_evento(numero_batch, "429", f"intento {intento}, espera {espera_real}s")
            if intento < MAX_REINTENTOS:
                time.sleep(espera_real)
                espera *= 2
            continue

        if resp.status_code >= 400:
            print(f"  ERROR {resp.status_code}: {resp.text[:300]}")
            log_evento(numero_batch, f"error_{resp.status_code}", resp.text[:300])
            return None, f"error_{resp.status_code}"

        log_evento(numero_batch, "ok")
        return resp.text, "ok"

    return None, "429_agotado"


num_batches = (len(ciudades) + BATCH_SIZE - 1) // BATCH_SIZE
intentados = 0
corte_por_cuota = False

for i in range(num_batches):
    if intentados >= MAX_BATCHES_POR_CORRIDA:
        print(f"Límite de {MAX_BATCHES_POR_CORRIDA} lotes por corrida alcanzado.")
        break

    numero_batch = i + 1
    archivo_salida = CARPETA_SALIDA / f"open_meteo_batch_{numero_batch:02d}.json"
    if archivo_salida.exists():
        print(f"Batch {numero_batch}/{num_batches} ya existe, se saltea")
        continue

    lote = ciudades[i * BATCH_SIZE:(i + 1) * BATCH_SIZE]
    intentados += 1
    texto, estado = llamar_batch(lote, numero_batch)

    if texto is None:
        print(f"FALLÓ el batch {numero_batch}/{num_batches} ({estado})")
        if estado == "429_agotado":
            # con la cuota agotada, seguir pidiendo solo genera más 429: se corta la corrida
            corte_por_cuota = True
            break
        time.sleep(PAUSA_TRAS_FALLO_SEG)
        continue

    archivo_salida.write_text(texto, encoding="utf-8")
    print(f"Batch {numero_batch}/{num_batches} OK ({len(lote)} ciudades)")
    time.sleep(PAUSA_ENTRE_BATCHES_SEG + random.randint(0, 30))

faltantes = [i + 1 for i in range(num_batches)
             if not (CARPETA_SALIDA / f"open_meteo_batch_{i + 1:02d}.json").exists()]
print(f"Faltan {len(faltantes)} de {num_batches} lotes: {faltantes}")
if corte_por_cuota:
    print(f"Corte por 429 persistente. Ver {ARCHIVO_LOG}.")
