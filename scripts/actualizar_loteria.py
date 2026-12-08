import json
import re
import urllib.request
from datetime import date, datetime
from urllib.parse import urlparse

from bs4 import BeautifulSoup

ARCHIVO_JSON = "historial_loteria.json"
URL_RESULTADOS = "https://www.loteriasyapuestas.es/es/loteria-nacional"
PRODUCTOS = {
    "JUEVES": "Sorteo de Jueves",
    "SABADO": "Sorteo de Sábado",
    "NAVIDAD": "Sorteo Extraordinario de Navidad",
}

def parsear_resultados(html):
    soup = BeautifulSoup(html, "html.parser")
    resultados = []
    return resultados

if __name__ == "__main__":
    print("Script de actualización de Lotería Nacional inicializado.")
