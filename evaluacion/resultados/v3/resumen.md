# Resultados de la evaluación

Generado con `python -m evaluacion.informe` a partir de `evaluacion/resultados/`.

## 1. Generador a escala

450 casos pedidos (50 semillas por mapa y dificultad). Válidos: 450. El resolutor acierta culpable y arma en 450, y el número mínimo de mentirosos que deduce coincide con el real en 450.

Pruebas obligatorias sobre todos los casos generados: Resumen: 1350 pruebas, 0 fallos

| Mapa | Dificultad | Válidos | Intentos | Generar: media / máx (s) | Testimonios: media (rango) | Sospechosos |
|---|---|---|---|---|---|---|
| Mansión | Fácil | 50/50 | 1.04 | 0.01 / 0.01 | 4.6 (3–6) | 3.5 |
| Mansión | Media | 50/50 | 1.42 | 0.18 / 0.52 | 6.5 (2–13) | 4.5 |
| Mansión | Difícil | 50/50 | 1.90 | 0.71 / 2.11 | 10.3 (5–20) | 5.5 |
| Tren | Fácil | 50/50 | 1.16 | 0.01 / 0.01 | 4.1 (3–6) | 3.5 |
| Tren | Media | 50/50 | 1.68 | 0.14 / 0.40 | 5.8 (3–13) | 4.5 |
| Tren | Difícil | 50/50 | 1.96 | 0.52 / 1.47 | 9.2 (3–17) | 5.5 |
| Universidad | Fácil | 50/50 | 1.04 | 0.01 / 0.02 | 4.7 (3–7) | 3.5 |
| Universidad | Media | 50/50 | 1.68 | 0.25 / 0.80 | 6.6 (3–12) | 4.5 |
| Universidad | Difícil | 50/50 | 1.68 | 0.90 / 2.35 | 11.7 (6–19) | 5.5 |

## 2. Dificultad medida a posteriori

Para cada caso, con la explicación más sencilla: tamaño del núcleo de descarte (cuántos hechos hacen falta, juntos, para descartar a un sospechoso o un arma), número de explicaciones mínimas y tiempo de *Resolver* completo (veredicto, motivos y tablero).

| Dificultad | Mapa | Mentirosos | Núcleo sospechoso (medio) | Núcleo sospechoso (máx.) | Núcleo arma (medio) | Varias explicaciones | Resolver: media / máx (s) |
|---|---|---|---|---|---|---|---|
| Fácil | Mansión | 0.00 | 1.08 | 1.18 | 0.00 | 0 % | 0.017 / 0.027 |
| Fácil | Tren | 0.00 | 1.06 | 1.16 | 0.00 | 0 % | 0.015 / 0.029 |
| Fácil | Universidad | 0.00 | 1.09 | 1.20 | 0.00 | 0 % | 0.024 / 0.036 |
| Fácil | **todos** | 0.00 | 1.08 | 1.18 | 0.00 | 0 % | 0.019 / 0.036 |
| Media | Mansión | 1.00 | 1.40 | 2.06 | 2.85 | 12 % | 0.053 / 0.097 |
| Media | Tren | 1.00 | 1.33 | 1.74 | 2.32 | 2 % | 0.053 / 0.096 |
| Media | Universidad | 1.00 | 1.36 | 1.90 | 2.80 | 6 % | 0.069 / 0.118 |
| Media | **todos** | 1.00 | 1.36 | 1.90 | 2.66 | 7 % | 0.058 / 0.118 |
| Difícil | Mansión | 2.00 | 1.89 | 2.88 | 3.27 | 28 % | 0.119 / 0.260 |
| Difícil | Tren | 2.00 | 1.79 | 2.60 | 3.82 | 32 % | 0.098 / 0.178 |
| Difícil | Universidad | 2.00 | 2.07 | 3.06 | 4.31 | 32 % | 0.135 / 0.267 |
| Difícil | **todos** | 2.00 | 1.92 | 2.85 | 3.80 | 31 % | 0.117 / 0.267 |

## 3. Escalabilidad (mansión, 10 semillas por celda)

**Media**: válidos · tiempo medio de generar · tiempo medio de resolver

| Sospechosos | 2 armas | 3 armas | 4 armas | 5 armas |
|---|---|---|---|---|
| 3 | 10/10 · 0.05 s · 0.017 s | 10/10 · 0.08 s · 0.027 s | 10/10 · 0.12 s · 0.035 s | 10/10 · 0.18 s · 0.051 s |
| 4 | 10/10 · 0.11 s · 0.033 s | 10/10 · 0.10 s · 0.038 s | 10/10 · 0.22 s · 0.066 s | 10/10 · 0.15 s · 0.060 s |
| 5 | 10/10 · 0.18 s · 0.051 s | 10/10 · 0.25 s · 0.077 s | 10/10 · 0.31 s · 0.099 s | 10/10 · 0.36 s · 0.110 s |
| 6 | 10/10 · 0.26 s · 0.075 s | 10/10 · 0.32 s · 0.092 s | 10/10 · 0.37 s · 0.108 s | 10/10 · 0.75 s · 0.159 s |

**Difícil**: válidos · tiempo medio de generar · tiempo medio de resolver

| Sospechosos | 2 armas | 3 armas | 4 armas | 5 armas |
|---|---|---|---|---|
| 3 | 8/10 · 0.42 s · 0.021 s | 8/10 · 0.46 s · 0.030 s | 3/10 · 0.46 s · 0.034 s | 4/10 · 0.51 s · 0.048 s |
| 4 | 10/10 · 0.21 s · 0.039 s | 10/10 · 0.36 s · 0.049 s | 10/10 · 0.47 s · 0.054 s | 10/10 · 0.77 s · 0.090 s |
| 5 | 10/10 · 0.43 s · 0.062 s | 10/10 · 0.50 s · 0.083 s | 10/10 · 0.71 s · 0.117 s | 10/10 · 0.81 s · 0.140 s |
| 6 | 10/10 · 0.65 s · 0.089 s | 10/10 · 0.72 s · 0.125 s | 10/10 · 0.85 s · 0.145 s | 10/10 · 0.79 s · 0.163 s |

## 4. Resolutor frente a LLMs

45 casos: los 9 de ejemplo y 36 generados (4 por mapa y dificultad). Cada LLM recibe las reglas y el caso en texto y responde culpable, arma y mentirosos. «Mentirosos» es correcto si coincide con alguna de las explicaciones mínimas del resolutor.

| Quién resuelve | Casos | Culpable | Arma | Culpable y arma | Mentirosos | Todo | Sin respuesta | Tiempo (mediana) | Tokens (con respuesta) |
|---|---|---|---|---|---|---|---|---|---|
| Resolutor | 45 | 100 % | 100 % | 100 % | 100 % | 100 % | 0 | 0.007 s | – |
| openai/gpt-oss-120b | 45 | 29 % | 38 % | 27 % | 31 % | 27 % | 27 | 9.5 s | 5223 |
| openai/gpt-oss-20b | 45 | 13 % | 18 % | 13 % | 11 % | 9 % | 37 | 6.9 s | 5026 |
| openai/gpt-oss-20b (low) | 45 | 20 % | 56 % | 16 % | 13 % | 0 % | 1 | 5.8 s | 2098 |

Solo entre los casos en los que el modelo respondió:

| Modelo | Con respuesta | Culpable | Arma | Culpable y arma | Mentirosos | Todo |
|---|---|---|---|---|---|---|
| openai/gpt-oss-120b | 18 | 72 % | 94 % | 67 % | 78 % | 67 % |
| openai/gpt-oss-20b | 8 | 75 % | 100 % | 75 % | 62 % | 50 % |
| openai/gpt-oss-20b (low) | 44 | 20 % | 57 % | 16 % | 14 % | 0 % |

«Sin respuesta»: el modelo agota los tokens de salida razonando o devuelve un JSON no válido; cuenta como fallo. El tiempo es la mediana porque alguna petición incluye la espera al límite de peticiones de Groq.

Acierto de **culpable y arma** por dificultad (entre paréntesis, nº de casos):

| Modelo | Fácil | Media | Difícil |
|---|---|---|---|
| openai/gpt-oss-120b | 67 % (15) | 13 % (15) | 0 % (15) |
| openai/gpt-oss-20b | 40 % (15) | 0 % (15) | 0 % (15) |
| openai/gpt-oss-20b (low) | 33 % (15) | 7 % (15) | 7 % (15) |

Acierto de **culpable y arma** por mapa (entre paréntesis, nº de casos):

| Modelo | Mansión | Tren | Universidad |
|---|---|---|---|
| openai/gpt-oss-120b | 33 % (15) | 20 % (15) | 27 % (15) |
| openai/gpt-oss-20b | 13 % (15) | 20 % (15) | 7 % (15) |
| openai/gpt-oss-20b (low) | 13 % (15) | 20 % (15) | 13 % (15) |

## 5. Traducción repetida

| Ejecución | Frases exactas | Campos correctos | Intentos medios | Tokens | Tiempo |
|---|---|---|---|---|---|
| 120b_1 | 17/18 (94 %) | 34/35 (97 %) | 1.00 | 35017 | 79 s |
| 120b_2 | 18/18 (100 %) | 34/34 (100 %) | 1.06 | 37045 | 66 s |

## 6. Nivel 2: los inocentes pueden mover un arma (rama armas-nivel2)

Mismas semillas (20 por mapa y dificultad) con el resolutor y el generador actuales (v3) y con los del nivel 2 (v4).

| Dificultad | Versión | Válidos | Generar: media / máx (s) | Resolver: media / máx (s) | Testimonios | Núcleo sospechoso |
|---|---|---|---|---|---|---|
| Fácil | v3 | 60/60 | 0.01 / 0.02 | 0.020 / 0.034 | 4.6 | 1.10 |
| Fácil | v4 | 60/60 | 0.01 / 0.03 | 0.026 / 0.050 | 4.7 | 1.09 |
| Media | v3 | 60/60 | 0.22 / 0.80 | 0.064 / 0.118 | 6.7 | 1.46 |
| Media | v4 | 60/60 | 0.18 / 0.62 | 0.090 / 0.157 | 6.6 | 1.70 |
| Difícil | v3 | 60/60 | 0.76 / 2.35 | 0.127 / 0.267 | 11.1 | 1.92 |
| Difícil | v4 | 60/60 | 0.76 / 2.71 | 0.212 / 0.431 | 10.4 | 2.25 |

