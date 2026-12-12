import json
import os
import re
import urllib.request
from bs4 import BeautifulSoup

ARCHIVO_JSON = "historial_loteria.json"

MESES_ES = {
    "enero": 1,
    "febrero": 2,
    "marzo": 3,
    "abril": 4,
    "mayo": 5,
    "junio": 6,
    "julio": 7,
    "agosto": 8,
    "septiembre": 9,
    "setiembre": 9,
    "octubre": 10,
    "noviembre": 11,
    "diciembre": 12,
}

HEADERS = {
    "User-Agent": (
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
        "AppleWebKit/537.36 (KHTML, like Gecko) "
        "Chrome/124.0.0.0 Safari/537.36"
    ),
    "Accept": "application/json, text/html, */*",
    "Accept-Language": "es-ES,es;q=0.9",
}

FUENTES_WEB_PUBLICAS = [
    {
        "nombre": "El Mundo Loterías",
        "tipo_parser": "elmundo",
        "url": "https://www.elmundo.es/loterias/loteria-nacional.html",
    },
    {
        "nombre": "Combinación Ganadora",
        "tipo_parser": "combinacionganadora",
        "url": "https://www.combinacionganadora.com/loteria-nacional/",
    },
]

FUENTES_API_SELAE = [
    {
        "nombre": "API Oficial SELAE - Últimos Resultados",
        "url": "https://www.loteriasyapuestas.es/servicios/ultimoResultado?game_id=LNAC",
    },
    {
        "nombre": "API Oficial SELAE - Histórico",
        "url": "https://www.loteriasyapuestas.es/servicios/historicoResultados?game_id=LNAC",
    },
]


def parsear_fecha_es(texto):
    """Convierte fechas en español ('Sábado, 12 diciembre 2026' o ISO) a YYYY-MM-DD."""
    if not texto:
        return None
    limpio = texto.strip().lower()

    m_iso = re.search(r"(\d{4})-(\d{2})-(\d{2})", limpio)
    if m_iso:
        return f"{m_iso.group(1)}-{m_iso.group(2)}-{m_iso.group(3)}"

    m_es = re.search(
        r"(\d{1,2})\s+(?:de\s+)?([a-záéíóú]+)\s+(?:de\s+)?(\d{4})",
        limpio,
    )
    if m_es:
        dia = int(m_es.group(1))
        mes_nombre = m_es.group(2)
        anio = int(m_es.group(3))
        mes = MESES_ES.get(mes_nombre)
        if mes:
            return f"{anio:04d}-{mes:02d}-{dia:02d}"
    return None


def inferir_tipo_sorteo(texto_fecha, fecha_iso):
    lower = (texto_fecha or "").lower()
    if fecha_iso.endswith("-12-22") or "navidad" in lower:
        return "Sorteo Extraordinario de Navidad"
    if fecha_iso.endswith("-01-06") or "niño" in lower or "nino" in lower:
        return "Sorteo Extraordinario del Niño"
    if "jueves" in lower:
        return "Sorteo de Jueves"
    if "sábado" in lower or "sabado" in lower:
        return "Sorteo de Sábado"
    return "Sorteo Extraordinario"


def normalizar_sorteo(elem):
    """Limpia y valida que la estructura de un sorteo sea correcta."""
    if not isinstance(elem, dict):
        return None

    fecha_raw = elem.get("fecha_sorteo") or elem.get("fecha") or ""
    fecha = parsear_fecha_es(str(fecha_raw))
    if not fecha:
        return None

    numero_raw = (
        elem.get("premio_especial")
        or elem.get("primer_premio")
        or elem.get("numero")
        or ""
    )
    numero = re.sub(r"\D", "", str(numero_raw).strip())
    if not numero or len(numero) > 5:
        return None
    numero = numero.zfill(5)

    tipo = (
        elem.get("nombre_sorteo")
        or elem.get("tipo")
        or "Sorteo de Lotería Nacional"
    )
    serie = str(elem.get("serie", "")).zfill(3) if elem.get("serie") else ""
    fraccion = (
        str(elem.get("fraccion", "")).zfill(2) if elem.get("fraccion") else ""
    )

    return {
        "fecha": fecha,
        "numero": numero,
        "tipo": tipo,
        "serie": serie,
        "fraccion": fraccion,
    }


def parsear_elmundo(html):
    soup = BeautifulSoup(html, "html.parser")
    fecha_tag = soup.select_one(".ue-c-lottery-raffle__headline-date")
    premio_tag = soup.select_one(
        ".ue-c-lottery-raffle__prices-number.first-price"
    )
    if not fecha_tag or not premio_tag:
        return []

    texto_fecha = fecha_tag.get_text(strip=True)
    fecha_iso = parsear_fecha_es(texto_fecha)
    if not fecha_iso:
        return []

    sorteo = normalizar_sorteo(
        {
            "fecha": fecha_iso,
            "numero": premio_tag.get_text(strip=True),
            "tipo": inferir_tipo_sorteo(texto_fecha, fecha_iso),
        }
    )
    return [sorteo] if sorteo else []


def parsear_combinacionganadora(html):
    soup = BeautifulSoup(html, "html.parser")
    meta = soup.find("meta", attrs={"name": "description"})
    if not meta or not meta.get("content"):
        return []

    desc = meta["content"]
    m = re.search(
        r"(?:último resultado|ultimo resultado)\s+([^:]+):\s*(\d{5})",
        desc,
        re.IGNORECASE,
    )
    if not m:
        return []

    texto_fecha = m.group(1)
    numero = m.group(2)
    fecha_iso = parsear_fecha_es(texto_fecha)
    if not fecha_iso:
        return []

    sorteo = normalizar_sorteo(
        {
            "fecha": fecha_iso,
            "numero": numero,
            "tipo": inferir_tipo_sorteo(texto_fecha, fecha_iso),
        }
    )
    return [sorteo] if sorteo else []


def obtener_ultimos_resultados():
    resultados_por_fecha = {}

    # 1. Consultar fuentes web públicas (sin bloqueo anti-bot)
    for fuente in FUENTES_WEB_PUBLICAS:
        try:
            print(f"Consultando {fuente['nombre']}...")
            req = urllib.request.Request(fuente["url"], headers=HEADERS)
            with urllib.request.urlopen(req, timeout=12) as resp:
                html = resp.read().decode("utf-8", errors="replace")
            if fuente["tipo_parser"] == "elmundo":
                sorteos = parsear_elmundo(html)
            else:
                sorteos = parsear_combinacionganadora(html)

            if sorteos:
                print(
                    f"Éxito al obtener {len(sorteos)} sorteo(s) desde {fuente['nombre']}: {sorteos[0]['fecha']} -> {sorteos[0]['numero']}"
                )
                for s in sorteos:
                    resultados_por_fecha.setdefault(s["fecha"], s)
        except Exception as e:
            print(f"Aviso: No se pudo obtener datos de {fuente['nombre']}: {e}")

    if resultados_por_fecha:
        return list(resultados_por_fecha.values())

    # 2. Respaldo API Oficial SELAE (por si está disponible)
    for fuente in FUENTES_API_SELAE:
        try:
            print(f"Consultando respaldo API: {fuente['nombre']}...")
            req = urllib.request.Request(fuente["url"], headers=HEADERS)
            with urllib.request.urlopen(req, timeout=10) as resp:
                data = json.loads(resp.read().decode("utf-8"))
                elementos = (
                    data
                    if isinstance(data, list)
                    else [data]
                    if isinstance(data, dict)
                    else []
                )
                sorteos = [
                    s for s in (normalizar_sorteo(e) for e in elementos) if s
                ]
                if sorteos:
                    print(
                        f"Éxito al obtener {len(sorteos)} sorteos desde {fuente['nombre']}"
                    )
                    return sorteos
        except Exception as e:
            print(f"Aviso: No se pudo obtener datos de {fuente['nombre']}: {e}")

    print("Error: No se pudo obtener ningún resultado de las fuentes configuradas.")
    return []


def actualizar_historial():
    if not os.path.exists(ARCHIVO_JSON):
        historial_existente = []
    else:
        with open(ARCHIVO_JSON, "r", encoding="utf-8") as f:
            try:
                historial_existente = json.load(f)
            except Exception:
                historial_existente = []

    nuevos_sorteos = obtener_ultimos_resultados()
    fechas_existentes = {
        s["fecha"]
        for s in historial_existente
        if isinstance(s, dict) and "fecha" in s
    }

    actualizado = False
    for n in nuevos_sorteos:
        if n["fecha"] not in fechas_existentes:
            historial_existente.insert(0, n)
            fechas_existentes.add(n["fecha"])
            actualizado = True

    if actualizado:
        historial_existente.sort(key=lambda x: x["fecha"], reverse=True)
        with open(ARCHIVO_JSON, "w", encoding="utf-8") as f:
            json.dump(historial_existente, f, ensure_ascii=False, indent=2)
        print("Historial de lotería actualizado correctamente.")
    else:
        print("El historial está actualizado. No hay nuevos sorteos para agregar.")


if __name__ == "__main__":
    print("Script de actualización de Lotería Nacional inicializado.")
    actualizar_historial()
