# Resultados de la evaluación

Generado con `python -m evaluacion.informe` a partir de `evaluacion/resultados/`.

## 1. Generador a escala

450 casos pedidos (50 semillas por mapa y dificultad). Válidos: 450. El resolutor acierta culpable y arma en 450, y el número mínimo de mentirosos que deduce coincide con el real en 450.

Pruebas obligatorias sobre todos los casos generados: Resumen: 1350 pruebas, 0 fallos

| Mapa | Dificultad | Válidos | Intentos | Generar: media / máx (s) | Testimonios: media (rango) | Sospechosos |
|---|---|---|---|---|---|---|
| Mansión | Fácil | 50/50 | 1.08 | 0.01 / 0.02 | 4.5 (3–8) | 3.5 |
| Mansión | Media | 50/50 | 1.22 | 0.20 / 0.66 | 6.8 (3–13) | 4.5 |
| Mansión | Difícil | 50/50 | 1.42 | 0.78 / 2.93 | 10.7 (5–22) | 5.5 |
| Tren | Fácil | 50/50 | 1.22 | 0.01 / 0.02 | 4.1 (3–7) | 3.5 |
| Tren | Media | 50/50 | 1.38 | 0.15 / 0.37 | 6.1 (3–12) | 4.5 |
| Tren | Difícil | 50/50 | 1.58 | 0.47 / 2.01 | 9.2 (3–15) | 5.5 |
| Universidad | Fácil | 50/50 | 1.04 | 0.01 / 0.02 | 4.5 (3–7) | 3.5 |
| Universidad | Media | 50/50 | 1.30 | 0.20 / 0.56 | 7.4 (3–14) | 4.5 |
| Universidad | Difícil | 50/50 | 1.50 | 0.73 / 1.77 | 11.4 (5–19) | 5.5 |

## 2. Dificultad medida a posteriori

Para cada caso, con la explicación más sencilla: tamaño del núcleo de descarte (cuántos hechos hacen falta, juntos, para descartar a un sospechoso o un arma), número de explicaciones mínimas y tiempo de *Resolver* completo (veredicto, motivos y tablero).

| Dificultad | Mapa | Mentirosos | Núcleo sospechoso (medio) | Núcleo sospechoso (máx.) | Núcleo arma (medio) | Varias explicaciones | Resolver: media / máx (s) |
|---|---|---|---|---|---|---|---|
| Fácil | Mansión | 0.00 | 1.08 | 1.16 | 0.00 | 0 % | 0.021 / 0.035 |
| Fácil | Tren | 0.00 | 1.10 | 1.20 | 0.00 | 0 % | 0.021 / 0.034 |
| Fácil | Universidad | 0.00 | 1.14 | 1.28 | 0.00 | 0 % | 0.023 / 0.038 |
| Fácil | **todos** | 0.00 | 1.11 | 1.21 | 0.00 | 0 % | 0.021 / 0.038 |
| Media | Mansión | 1.00 | 1.51 | 2.30 | 2.64 | 8 % | 0.082 / 0.160 |
| Media | Tren | 1.00 | 1.59 | 2.48 | 2.10 | 4 % | 0.069 / 0.155 |
| Media | Universidad | 1.00 | 1.74 | 2.74 | 2.41 | 6 % | 0.080 / 0.155 |
| Media | **todos** | 1.00 | 1.61 | 2.51 | 2.38 | 6 % | 0.077 / 0.160 |
| Difícil | Mansión | 2.00 | 2.22 | 3.94 | 2.48 | 42 % | 0.172 / 0.459 |
| Difícil | Tren | 2.00 | 2.03 | 3.58 | 2.48 | 34 % | 0.151 / 0.257 |
| Difícil | Universidad | 2.00 | 2.42 | 3.82 | 2.50 | 40 % | 0.167 / 0.335 |
| Difícil | **todos** | 2.00 | 2.22 | 3.78 | 2.49 | 39 % | 0.163 / 0.459 |

## 3. Escalabilidad (mansión, 10 semillas por celda)

**Media**: válidos · tiempo medio de generar · tiempo medio de resolver

| Sospechosos | 2 armas | 3 armas | 4 armas | 5 armas |
|---|---|---|---|---|
| 3 | 10/10 · 0.06 s · 0.022 s | 10/10 · 0.07 s · 0.028 s | 10/10 · 0.07 s · 0.038 s | 10/10 · 0.09 s · 0.040 s |
| 4 | 10/10 · 0.11 s · 0.043 s | 10/10 · 0.13 s · 0.057 s | 10/10 · 0.11 s · 0.062 s | 10/10 · 0.27 s · 0.097 s |
| 5 | 10/10 · 0.14 s · 0.056 s | 10/10 · 0.24 s · 0.086 s | 10/10 · 0.24 s · 0.102 s | 10/10 · 0.29 s · 0.126 s |
| 6 | 10/10 · 0.31 s · 0.096 s | 10/10 · 0.28 s · 0.146 s | 10/10 · 0.42 s · 0.181 s | 10/10 · 0.67 s · 0.223 s |

**Difícil**: válidos · tiempo medio de generar · tiempo medio de resolver

| Sospechosos | 2 armas | 3 armas | 4 armas | 5 armas |
|---|---|---|---|---|
| 3 | 7/10 · 0.24 s · 0.029 s | 8/10 · 0.36 s · 0.041 s | 3/10 · 0.46 s · 0.049 s | 7/10 · 0.57 s · 0.070 s |
| 4 | 10/10 · 0.27 s · 0.055 s | 10/10 · 0.38 s · 0.077 s | 10/10 · 0.31 s · 0.091 s | 10/10 · 0.66 s · 0.135 s |
| 5 | 10/10 · 0.37 s · 0.077 s | 10/10 · 0.63 s · 0.128 s | 10/10 · 0.50 s · 0.169 s | 10/10 · 0.75 s · 0.195 s |
| 6 | 10/10 · 0.53 s · 0.144 s | 10/10 · 1.16 s · 0.189 s | 10/10 · 0.83 s · 0.218 s | 10/10 · 1.11 s · 0.300 s |

## 4. Resolutor frente a LLMs

36 casos: los 9 de ejemplo y 27 generados (semillas 1001 a 1003; 4 casos por mapa y dificultad). Cada LLM recibe las reglas y el caso en texto y responde culpable, arma y mentirosos. «Mentirosos» es correcto si coincide con alguna de las explicaciones mínimas del resolutor.

| Quién resuelve | Casos | Culpable | Arma | Culpable y arma | Mentirosos | Todo | Sin respuesta | Tiempo (mediana) | Tokens (con respuesta) |
|---|---|---|---|---|---|---|---|---|---|
| Resolutor | 36 | 100 % | 100 % | 100 % | 100 % | 100 % | 0 | 0.006 s | – |
| gemini-3.8-flash | 36 | 89 % | 92 % | 89 % | 86 % | 86 % | 1 | 140.4 s | 6728 |
| openai/gpt-oss-120b (low) | 36 | 22 % | 47 % | 11 % | 8 % | 3 % | 0 | 7.0 s | 2275 |
| openai/gpt-oss-20b (low) | 36 | 28 % | 50 % | 25 % | 25 % | 8 % | 0 | 1.8 s | 2144 |

Solo entre los casos en los que el modelo respondió:

| Modelo | Con respuesta | Culpable | Arma | Culpable y arma | Mentirosos | Todo |
|---|---|---|---|---|---|---|
| gemini-3.8-flash | 35 | 91 % | 94 % | 91 % | 89 % | 89 % |
| openai/gpt-oss-120b (low) | 36 | 22 % | 47 % | 11 % | 8 % | 3 % |
| openai/gpt-oss-20b (low) | 36 | 28 % | 50 % | 25 % | 25 % | 8 % |

«Sin respuesta»: el modelo agota los tokens de salida razonando o devuelve un JSON no válido; cuenta como fallo. El tiempo es la mediana porque alguna petición incluye la espera al límite de peticiones de Groq.

Acierto de **culpable y arma** por dificultad (entre paréntesis, nº de casos):

| Modelo | Fácil | Media | Difícil |
|---|---|---|---|
| gemini-3.8-flash | 92 % (12) | 83 % (12) | 92 % (12) |
| openai/gpt-oss-120b (low) | 33 % (12) | 0 % (12) | 0 % (12) |
| openai/gpt-oss-20b (low) | 58 % (12) | 17 % (12) | 0 % (12) |

Acierto de **culpable y arma** por mapa (entre paréntesis, nº de casos):

| Modelo | Mansión | Tren | Universidad |
|---|---|---|---|
| gemini-3.8-flash | 100 % (12) | 92 % (12) | 75 % (12) |
| openai/gpt-oss-120b (low) | 25 % (12) | 8 % (12) | 0 % (12) |
| openai/gpt-oss-20b (low) | 33 % (12) | 25 % (12) | 17 % (12) |

Con todos los casos que tiene cada modelo (de 45):

| Modelo | Casos | Culpable y arma | Mentirosos |
|---|---|---|---|
| gemini-3.8-flash | 37 | 89 % | 86 % |
| openai/gpt-oss-120b (low) | 45 | 13 % | 11 % |
| openai/gpt-oss-20b (low) | 45 | 27 % | 27 % |

## 5. Traducción repetida

| Ejecución | Frases exactas | Campos correctos | Intentos medios | Tokens | Tiempo |
|---|---|---|---|---|---|
| 120b_1 | 17/18 (94 %) | 34/35 (97 %) | 1.00 | 35017 | 79 s |
| 120b_2 | 18/18 (100 %) | 34/34 (100 %) | 1.06 | 37045 | 66 s |

## 6. Comparación con la versión anterior (v3: solo el culpable toca armas)

Mismas semillas y especificaciones; v3 en `resultados/v3/`.

| Dificultad | Versión | Válidos | Generar: media / máx (s) | Resolver: media / máx (s) | Testimonios | Núcleo sospechoso |
|---|---|---|---|---|---|---|
| Fácil | v3 | 150/150 | 0.01 / 0.02 | 0.019 / 0.036 | 4.5 | 1.08 |
| Fácil | nivel 2 | 150/150 | 0.01 / 0.02 | 0.021 / 0.038 | 4.4 | 1.11 |
| Media | v3 | 150/150 | 0.19 / 0.80 | 0.058 / 0.118 | 6.3 | 1.36 |
| Media | nivel 2 | 150/150 | 0.18 / 0.66 | 0.077 / 0.160 | 6.8 | 1.61 |
| Difícil | v3 | 150/150 | 0.71 / 2.35 | 0.117 / 0.267 | 10.4 | 1.92 |
| Difícil | nivel 2 | 150/150 | 0.66 / 2.93 | 0.163 / 0.459 | 10.4 | 2.22 |

Armas que mueven los inocentes en los casos generados:

| Dificultad | Casos | Movimientos | Casos con el arma del crimen movida | Casos con un arma vista fuera de su sala |
|---|---|---|---|---|
| Fácil | 150 | 0 | 0 | 0 |
| Media | 150 | 150 | 7 | 90 |
| Difícil | 150 | 298 | 8 | 113 |

