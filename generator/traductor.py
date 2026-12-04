"""Lenguaje natural -> especificacion de caso, con un LLM y nuestro validador.

El LLM solo TRADUCE: no decide nada del caso. El bucle es:

    peticion del usuario
       -> LLM: {"especificacion": {...}, "avisos": [...]}
       -> validador (especificacion.completar)
            - valida: terminado
            - errores: se le devuelven al LLM para que corrija (max_intentos)

"avisos" son las partes de la peticion que no se pueden representar (por
ejemplo, un escenario que no existe). Se muestran al usuario: asi el
sistema no las ignora en silencio.

Uso solo del traductor:
    python -m generator.traductor "Hazme un caso dificil con 5 sospechosos"
Uso traduciendo y generando:
    python -m generator --texto "Hazme un caso dificil con 5 sospechosos"
"""

import argparse
import json
import sys
import unicodedata
from dataclasses import dataclass, field

from .especificacion import EspecificacionInvalida, completar
from .llm import ClienteLLM, ErrorLLM

MAX_INTENTOS = 3

PROMPT_SISTEMA = """\
Eres un traductor. Conviertes la peticion de un usuario (en espanol) en una ESPECIFICACION de un \
caso de misterio tipo Cluedo, en JSON, para un generador automatico. No inventas el caso: solo \
traduces lo que el usuario pide. El generador elige todo lo demas.

Devuelve SOLO un objeto JSON con esta forma:
{{"especificacion": {{...}}, "avisos": ["..."]}}

- "especificacion": SOLO los campos que el usuario pide de forma explicita. Lo que no menciona NO \
se pone. Si no pide nada concreto: {{}}. Nunca pongas campos con valor null.
- "avisos": partes de la peticion que no se pueden representar con estos campos, y por que. Lista \
vacia si no hay ninguna.
- Nombres de personas y armas SIN articulos: "el conde" -> "conde", "la cuerda" -> "cuerda", \
"una llave inglesa" -> "llave inglesa".

CAMPOS (todos opcionales)
- "escenario": "mansion" (es el unico que existe).
- "dificultad": "facil" | "media" | "dificil". Sencillo/facil -> "facil"; normal/intermedio -> \
"media"; complicado/dificil/muy dificil -> "dificil".
- "num_sospechosos": entero de 3 a 6.
- "num_armas": entero de 2 a 5.
- "num_testimonios": entero (cuantas declaraciones de testigos).
- "sospechosos": lista de nombres, tal como los escribe el usuario.
- "victima": nombre de la victima.
- "culpable": nombre del culpable, si el usuario lo fija.
- "armas": lista de nombres de armas (cualquier arma vale: "pistola", "llave inglesa"...).
- "arma_crimen": el arma del crimen.
- "sala_crimen": la sala del crimen; tiene que ser una de: {salas}.
- "hora_crimen": "HH:MM" si el usuario da la hora exacta del crimen, o ["HH:MM", "HH:MM"] si da \
un intervalo ("entre las 22:00 y las 22:30"). Formato 24 h, minutos multiplo de 15, entre 21:15 y \
22:45.
- "hechos_fijos": lista de objetos de estos tipos:
    {{"tipo": "posicion", "persona": P, "sala": S, "desde": "HH:MM", "hasta": "HH:MM"}}  \
P estuvo en S entre esas horas (si es un solo momento, desde = hasta)
    {{"tipo": "arma_inicial", "arma": A, "sala": S}}  el arma A estaba en S al empezar la noche
    {{"tipo": "no_culpable", "persona": P}}  P no puede ser el culpable
    {{"tipo": "mentiroso", "persona": P}}  P miente en algun testimonio

EL ESCENARIO
- Salas de la mansion: {salas}. Traduce sinonimos a estas salas ("jardin de invierno" -> \
"invernadero"; "recibidor", "entrada" o "hall" -> "vestibulo"; "sala de estar" -> "salon"). Si una \
sala no corresponde a ninguna, no la pongas y anade un aviso.
- La noche va de las 21:00 a las 23:00, en pasos de 15 minutos. Las horas que el usuario dice sin \
mas son SIEMPRE de la noche: "las nueve" -> "21:00", "las diez" -> "22:00", "las once" -> "23:00", \
"las diez y media" -> "22:30", "las diez menos cuarto" -> "21:45" ("menos cuarto" resta 15 \
minutos). Solo una hora que de verdad cae fuera (por ejemplo "a medianoche", "a las 2 de la \
madrugada", "por la manana") no se pone (aviso).

EJEMPLOS
Peticion: "Hazme un caso dificil en la mansion con 5 sospechosos. El arma es el veneno y Luis no \
puede ser el culpable."
Respuesta: {{"especificacion": {{"escenario": "mansion", "dificultad": "dificil", \
"num_sospechosos": 5, "arma_crimen": "veneno", "hechos_fijos": [{{"tipo": "no_culpable", \
"persona": "Luis"}}]}}, "avisos": []}}

Peticion: "Quiero un misterio sencillo. Los sospechosos son Ana, Marta y Jorge y la victima es el \
coronel. Lo mataron en la biblioteca entre las diez y las diez y media."
Respuesta: {{"especificacion": {{"dificultad": "facil", "sospechosos": ["Ana", "Marta", "Jorge"], \
"victima": "coronel", "sala_crimen": "biblioteca", "hora_crimen": ["22:00", "22:30"]}}, \
"avisos": []}}

Peticion: "Un asesinato en un barco a medianoche, y que Ana estuviera en la cocina hasta las 22:00"
Respuesta: {{"especificacion": {{"hechos_fijos": [{{"tipo": "posicion", "persona": "Ana", \
"sala": "cocina", "desde": "21:00", "hasta": "22:00"}}]}}, "avisos": ["solo existe el escenario de \
la mansion: se usa la mansion", "la medianoche esta fuera de la noche del caso (21:00-23:00): no \
se fija la hora"]}}
"""

MENSAJE_CORRECCION = """\
El validador ha rechazado la especificacion con estos errores:
{errores}
Corrigela y devuelve otra vez el objeto JSON completo \
({{"especificacion": {{...}}, "avisos": [...]}}). Si algo de la peticion no se puede representar, \
quitalo de la especificacion y explicalo en "avisos"."""


@dataclass
class Traduccion:
    especificacion: dict
    avisos: list
    intentos: int                      # llamadas al LLM
    errores_por_intento: list = field(default_factory=list)


class TraduccionFallida(Exception):
    def __init__(self, errores, ultima):
        self.errores = errores
        self.ultima = ultima           # ultima respuesta del LLM (texto)
        super().__init__("\n".join(errores))


def sin_tildes(texto):
    """Para imprimir: la consola de Windows muestra mal las tildes."""
    return unicodedata.normalize("NFKD", str(texto)).encode("ascii", "ignore").decode()


def prompt_sistema(catalogo):
    return PROMPT_SISTEMA.format(salas=", ".join(catalogo["salas"]))


def revisar(respuesta, catalogo):
    """Devuelve (especificacion, avisos, errores) de una respuesta del LLM."""
    try:
        datos = json.loads(respuesta)
    except json.JSONDecodeError:
        return None, [], ["la respuesta no es un JSON valido"]
    if not isinstance(datos, dict) or not isinstance(datos.get("especificacion"), dict):
        return None, [], ['falta el objeto "especificacion"']
    espec = {k: v for k, v in datos["especificacion"].items() if v is not None}
    avisos = datos.get("avisos") or []
    if not isinstance(avisos, list):
        avisos = [str(avisos)]
    try:
        completar(espec, catalogo, semilla=0)      # solo para validar
    except EspecificacionInvalida as e:
        return espec, avisos, e.errores
    return espec, avisos, []


def traducir(texto, catalogo, cliente=None, max_intentos=MAX_INTENTOS):
    """Traduce una peticion en lenguaje natural a una especificacion valida."""
    cliente = cliente or ClienteLLM()
    mensajes = [{"role": "system", "content": prompt_sistema(catalogo)},
                {"role": "user", "content": texto}]
    historial = []
    respuesta = ""
    for intento in range(1, max_intentos + 1):
        respuesta = cliente.chat(mensajes)
        espec, avisos, errores = revisar(respuesta, catalogo)
        historial.append(errores)
        if not errores:
            return Traduccion(espec, [sin_tildes(a) for a in avisos], intento, historial)
        mensajes += [{"role": "assistant", "content": respuesta},
                     {"role": "user", "content": MENSAJE_CORRECCION.format(
                         errores="\n".join(f"- {e}" for e in errores))}]
    raise TraduccionFallida(historial[-1], respuesta)


def main(argv=None):
    from . import prolog
    ap = argparse.ArgumentParser(prog="python -m generator.traductor",
                                 description="Traduce una peticion a especificacion de caso (JSON).")
    ap.add_argument("texto", help="peticion en lenguaje natural")
    ap.add_argument("--proveedor", help="groq, gemini, ollama, openrouter (por defecto, el del .env o groq)")
    ap.add_argument("--modelo", help="modelo del proveedor")
    args = ap.parse_args(argv)
    try:
        cliente = ClienteLLM(args.proveedor, args.modelo)
        t = traducir(args.texto, prolog.catalogo(), cliente)
    except ErrorLLM as e:
        print(f"Error del LLM: {e}")
        return 2
    except TraduccionFallida as e:
        print("No se ha conseguido una especificacion valida. Ultimos errores:")
        for err in e.errores:
            print(f"  - {err}")
        return 1
    print(f"Modelo: {cliente} | intentos: {t.intentos} | tokens: {cliente.tokens}")
    for a in t.avisos:
        print(f"Aviso: {a}")
    print(sin_tildes(json.dumps(t.especificacion, ensure_ascii=False, indent=2)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
