"""Cliente minimo para LLMs con API compatible con OpenAI.

Groq, Gemini, Ollama y OpenRouter aceptan la misma API
(POST <url>/chat/completions), asi que cambiar de proveedor o de modelo
es cambiar la configuracion, no el codigo. Solo usa la biblioteca
estandar de Python (no hay que instalar nada).

Configuracion, de mayor a menor prioridad:
  1. argumentos de Python (proveedor=..., modelo=...);
  2. variables de entorno o fichero .env de la raiz del proyecto:
       LLM_PROVEEDOR=groq            (groq, gemini, ollama, openrouter)
       LLM_MODELO=openai/gpt-oss-120b
       GROQ_API_KEY=gsk_...          (la clave del proveedor que se use)
  3. los valores por defecto de PROVEEDORES.

La clave nunca se imprime ni se guarda en ningun fichero del proyecto.
"""

import json
import os
import time
import urllib.error
import urllib.request
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent

# url: base de la API; clave: variable de entorno con la clave (None si no
# hace falta); modelo: modelo por defecto (None = hay que indicarlo).
PROVEEDORES = {
    "groq": {"url": "https://api.groq.com/openai/v1", "clave": "GROQ_API_KEY",
             "modelo": "openai/gpt-oss-120b"},
    "gemini": {"url": "https://generativelanguage.googleapis.com/v1beta/openai",
               "clave": "GEMINI_API_KEY", "modelo": None},
    "openrouter": {"url": "https://openrouter.ai/api/v1", "clave": "OPENROUTER_API_KEY",
                   "modelo": None},
    "ollama": {"url": "http://localhost:11434/v1", "clave": None, "modelo": None},
}


class ErrorLLM(Exception):
    """El LLM no ha respondido (clave mala, sin conexion, limite superado...)."""


def cargar_env(fichero=RAIZ / ".env"):
    """Lee KEY=VALOR del .env y lo pone en os.environ (sin pisar lo que ya haya)."""
    if not fichero.exists():
        return
    for linea in fichero.read_text(encoding="utf-8").splitlines():
        linea = linea.strip()
        if not linea or linea.startswith("#") or "=" not in linea:
            continue
        k, v = linea.split("=", 1)
        os.environ.setdefault(k.strip(), v.strip().strip('"').strip("'"))


class ClienteLLM:
    """Cliente de chat. Uso: ClienteLLM().chat([{"role": "user", "content": "..."}])"""

    def __init__(self, proveedor=None, modelo=None, temperatura=0.0, reintentos=3, espera=120):
        cargar_env()
        self.proveedor = proveedor or os.environ.get("LLM_PROVEEDOR", "groq")
        if self.proveedor not in PROVEEDORES:
            raise ErrorLLM(f"proveedor {self.proveedor!r} desconocido; hay: {', '.join(PROVEEDORES)}")
        conf = PROVEEDORES[self.proveedor]
        self.url = conf["url"]
        self.modelo = modelo or os.environ.get("LLM_MODELO") or conf["modelo"]
        if not self.modelo:
            raise ErrorLLM(f"hay que indicar el modelo para {self.proveedor} (LLM_MODELO o --modelo)")
        self._clave = None
        if conf["clave"]:
            self._clave = os.environ.get(conf["clave"])
            if not self._clave:
                raise ErrorLLM(f"falta la clave {conf['clave']} (en el .env o en el entorno)")
        self.temperatura = temperatura
        self.reintentos = reintentos
        self.espera = espera     # segundos maximos por peticion
        self.fin = None          # finish_reason de la ultima respuesta ("length": sin tokens)
        self.tokens = 0          # tokens gastados (para la evaluacion)

    def chat(self, mensajes, json_salida=True, **extra):
        """Envia la conversacion y devuelve el texto de la respuesta.

        extra: campos que se anaden tal cual a la peticion (por ejemplo
        max_completion_tokens), para la evaluacion.
        """
        self.fin = None
        cuerpo = {"model": self.modelo, "messages": mensajes, "temperature": self.temperatura}
        if json_salida:
            cuerpo["response_format"] = {"type": "json_object"}
        cuerpo.update(extra)
        cabeceras = {"Content-Type": "application/json", "User-Agent": "detective"}
        if self._clave:
            cabeceras["Authorization"] = "Bearer " + self._clave
        peticion = urllib.request.Request(self.url + "/chat/completions",
                                          data=json.dumps(cuerpo).encode("utf-8"),
                                          headers=cabeceras)
        for intento in range(self.reintentos + 1):
            try:
                with urllib.request.urlopen(peticion, timeout=self.espera) as r:
                    datos = json.load(r)
                self.tokens += (datos.get("usage") or {}).get("total_tokens", 0)
                self.fin = datos["choices"][0].get("finish_reason")
                return datos["choices"][0]["message"].get("content")
            except urllib.error.HTTPError as e:
                detalle = e.read().decode("utf-8", "replace")[:300]
                # 429: limite de peticiones; 5xx: fallo del servidor -> esperar y reintentar
                if (e.code == 429 or e.code >= 500) and intento < self.reintentos:
                    espera = float(e.headers.get("retry-after") or 2 ** (intento + 1))
                    time.sleep(min(espera, 60))
                    continue
                if e.code == 401:
                    raise ErrorLLM("la clave no es valida (401)") from None
                raise ErrorLLM(f"HTTP {e.code}: {detalle}") from None
            except urllib.error.URLError as e:
                if intento < self.reintentos:
                    time.sleep(2 ** (intento + 1))
                    continue
                raise ErrorLLM(f"sin conexion con {self.url}: {e.reason}") from None
            except TimeoutError:
                # La respuesta tarda mas de self.espera segundos (p. ej. razonando mucho)
                raise ErrorLLM(f"sin respuesta en {self.espera:.0f} s (timeout)") from None
        raise ErrorLLM("no se ha podido completar la peticion")

    def __repr__(self):
        return f"{self.proveedor}:{self.modelo}"
