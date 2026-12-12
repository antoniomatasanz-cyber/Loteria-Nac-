import json
import os
import re
import urllib.request
from datetime import datetime
from bs4 import BeautifulSoup

ARCHIVO_JSON = "historial_loteria.json"

# Fuentes de datos primarias y secundarias (SELAE, APIs oficiales y réplicas CDN)
FUENTES_API = [
    {
        "nombre": "API Oficial SELAE - Últimos Resultados",
        "url": "https://www.loteriasyapuestas.es/servicios/ultimoResultado?game_id=LNAC"
    },
    {
        "nombre": "API Oficial SELAE - Histórico",
        "url": "https://www.loteriasyapuestas.es/servicios/historicoResultados?game_id=LNAC"
    }
]

FUENTES_HTML = [
    {
        "nombre": "Web Oficial SELAE - Lotería Nacional",
        "url": "https://www.loteriasyapuestas.es/es/loteria-nacional"
    },
    {
        "nombre": "Web Oficial SELAE - Resultados",
        "url": "https://www.loteriasyapuestas.es/es/resultados/loteria-nacional"
    }
]

FUENTES_CDN = [
    {
        "nombre": "Réplica CDN jsDelivr",
        "url": "https://cdn.jsdelivr.net/gh/antoniomatasanz-cyber/Loteria-Nac-@main/historial_loteria.json"
    }
]

PRODUCTOS = {
    "JUEVES": "Sorteo de Jueves",
    "SABADO": "Sorteo de Sábado",
    "NAVIDAD": "Sorteo Extraordinario de Navidad",
    "EL NIÑO": "Sorteo Extraordinario del Niño"
}

HEADERS = {
    'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
    'Accept': 'application/json, text/html, */*'
}

def normalizar_sorteo(elem):
    """Limpia y valida que la estructura de un sorteo sea correcta."""
    if not isinstance(elem, dict):
        return None

    fecha_raw = elem.get('fecha_sorteo') or elem.get('fecha') or ''
    if len(fecha_raw) >= 10:
        fecha = fecha_raw[:10]
    else:
        return None

    numero_raw = elem.get('premio_especial') or elem.get('primer_premio') or elem.get('numero') or ''
    numero = str(numero_raw).strip()
    if not numero.isdigit() or len(numero) > 5:
        return None
    numero = numero.zfill(5)

    tipo = elem.get('nombre_sorteo') or elem.get('tipo') or 'Sorteo de Lotería Nacional'
    serie = str(elem.get('serie', '')).zfill(3) if elem.get('serie') else ''
    fraccion = str(elem.get('fraccion', '')).zfill(2) if elem.get('fraccion') else ''

    return {
        "fecha": fecha,
        "numero": numero,
        "tipo": tipo,
        "serie": serie,
        "fraccion": fraccion
    }

def parsear_resultados_html(html):
    soup = BeautifulSoup(html, "html.parser")
    resultados = []
    for item in soup.find_all("div", class_=re.compile(r"c-ultimo-resultado|resultado|sorteo")):
        fecha_tag = item.find(class_=re.compile(r"fecha|date"))
        num_tag = item.find(class_=re.compile(r"numero|number|primer-premio"))
        if fecha_tag and num_tag:
            fecha_str = fecha_tag.text.strip()
            numero_str = re.sub(r'\D', '', num_tag.text.strip())
            if len(numero_str) == 5:
                sorteo = normalizar_sorteo({
                    "fecha": fecha_str,
                    "numero": numero_str,
                    "tipo": "Sorteo Extraordinario de Navidad" if "navidad" in fecha_str.lower()
                    else "Sorteo de Sábado" if "sábado" in fecha_str.lower() or "sabado" in fecha_str.lower()
                    else "Sorteo de Jueves"
                })
                if sorteo:
                    resultados.append(sorteo)
    return resultados

def obtener_ultimos_resultados():
    # 1. Intentar fuentes API JSON (Principal + Secundaria)
    for fuente in FUENTES_API:
        try:
            print(f"Consultando fuente principal/secundaria API: {fuente['nombre']}...")
            req = urllib.request.Request(fuente['url'], headers=HEADERS)
            with urllib.request.urlopen(req, timeout=10) as resp:
                data = json.loads(resp.read().decode('utf-8'))
                sorteos = []
                elementos = data if isinstance(data, list) else [data] if isinstance(data, dict) else []
                for elem in elementos:
                    sorteo = normalizar_sorteo(elem)
                    if sorteo:
                        sorteos.append(sorteo)
                if sorteos:
                    print(f"Éxito al obtener {len(sorteos)} sorteos desde {fuente['nombre']}")
                    return sorteos
        except Exception as e:
            print(f"Aviso: No se pudo obtener datos de {fuente['nombre']}: {e}")

    # 2. Intentar fuentes HTML (Scraping de Respaldo)
    for fuente in FUENTES_HTML:
        try:
            print(f"Consultando fuente de respaldo HTML: {fuente['nombre']}...")
            req = urllib.request.Request(fuente['url'], headers=HEADERS)
            with urllib.request.urlopen(req, timeout=10) as resp:
                html = resp.read().decode('utf-8')
                sorteos = parsear_resultados_html(html)
                if sorteos:
                    print(f"Éxito al obtener {len(sorteos)} sorteos desde {fuente['nombre']}")
                    return sorteos
        except Exception as e:
            print(f"Aviso: No se pudo obtener datos de {fuente['nombre']}: {e}")

    # 3. Intentar fuentes CDN de respaldo
    for fuente in FUENTES_CDN:
        try:
            print(f"Consultando fuente CDN de respaldo: {fuente['nombre']}...")
            req = urllib.request.Request(fuente['url'], headers=HEADERS)
            with urllib.request.urlopen(req, timeout=10) as resp:
                data = json.loads(resp.read().decode('utf-8'))
                sorteos = []
                elementos = data if isinstance(data, list) else [data] if isinstance(data, dict) else []
                for elem in elementos:
                    sorteo = normalizar_sorteo(elem)
                    if sorteo:
                        sorteos.append(sorteo)
                if sorteos:
                    print(f"Éxito al obtener {len(sorteos)} sorteos desde CDN {fuente['nombre']}")
                    return sorteos
        except Exception as e:
            print(f"Aviso: No se pudo obtener datos de {fuente['nombre']}: {e}")

    print("Error: No se pudo obtener ningún resultado de las fuentes principales ni secundarias.")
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
    fechas_existentes = {s["fecha"] for s in historial_existente if isinstance(s, dict) and "fecha" in s}

    actualizado = False
    for n in nuevos_sorteos:
        if n["fecha"] not in fechas_existentes:
            historial_existente.insert(0, n)
            actualizado = True

    if actualizado:
        historial_existente.sort(key=lambda x: x["fecha"], reverse=True)
        with open(ARCHIVO_JSON, "w", encoding="utf-8") as f:
            json.dump(historial_existente, f, ensure_ascii=False, indent=2)
        print("Historial de lotería actualizado correctamente.")
    else:
        print("El historial está actualizado. No hay nuevos sorteos para agregar.")

if __name__ == "__main__":
    print("Script de actualización de Lotería Nacional inicializado con soporte multi-fuente.")
    actualizar_historial()
