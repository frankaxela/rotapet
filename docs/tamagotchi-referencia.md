# Referencia: el virtual pet original de 1996

Esta es la mecánica en la que se inspira Rotapet: el primer Tamagotchi de Bandai (Gen 1 / P1, 1996–97). Copiamos **solo la estructura del juego**. Los nombres y diseños de sus personajes son de Bandai y **no** se usan; Rotapet tiene su propio reparto (sección 7).

> ⚠️ Las fuentes de fans no coinciden en algunos umbrales; donde hay dudas, está marcado.

## 1. Necesidades y medidores

| Medidor | Cómo funciona |
|---|---|
| Hambre | 4 corazones. La comida suma +1 corazón y +1 g. |
| Felicidad | 4 corazones. La chuche suma +1 corazón y +2 g; ganar el minijuego también suma. |
| Disciplina | 0–100 % en pasos de 25 %. Sube al regañarle cuando llama "sin motivo". |
| Peso | La comida suma 1 g, la chuche 2 g, y cada partida resta 1 g. |
| Edad | 1 año = 1 día real. Suma uno al despertarse y solo crece despierto. |

En adultos, como máximo se pierde 1 corazón de hambre cada ~6 min y 1 de felicidad cada ~7 min. Los personajes más sanos se vacían más despacio.

## 2. Menú (8 iconos)

Comida (comida o chuche) · Luz · Juego ("izquierda o derecha", 5 rondas, se gana con 3 aciertos) · Medicina (a veces hacen falta 2 dosis) · Baño · Estado · Disciplina · Atención (no se puede seleccionar; se ilumina cuando necesita algo).

## 3. Errores

- **Error de cuidado:** el icono de atención está encendido (medidor vacío o luz encendida al dormir) y nadie responde en 15 min.
- **Error de disciplina:** no responder a una llamada caprichosa. En el original de 1996 solo hacía que la disciplina no subiera; en la reedición cuenta como error.
- Los errores de cada etapa deciden la evolución siguiente. Además, cada error de cuidado acorta la vida.

## 4. Enfermedad, cacas, sueño y muerte

- **Enfermedad** (aparece una calavera; rechaza comida y juego). Causas:
  - cacas sin limpiar
  - exceso de chuches
  - llamadas ignoradas
  - antes de evolucionar o de morir
  - la vejez
- **Cacas:** de bebé a los ~15 y ~40–45 min; de niño a los 5 min y luego cada ~3 h.
- **Sueño:** cada personaje tiene su propio horario. Si la luz sigue encendida mientras duerme, es un error.
- **Muerte:** por descuido o vejez.
- **Valoración final:** 0–5 años *inténtalo mejor*, 6–10 *mejorable*, 11–16 *buen trabajo*.

## 5. Etapas y tiempos

| Etapa | Duración |
|---|---|
| Huevo | eclosiona a los ~5 min |
| Bebé | ~65 min |
| Niño | hasta los 3 años |
| Adolescente | de los 3 a los 6 años |
| Adulto | desde los 6 años |
| Secreto | más tarde (~10–15 años según la versión) |

Las evoluciones solo ocurren con la mascota despierta.

## 6. Árbol de evolución (estructura)

**1 bebé → 1 niño → 2 adolescentes → 6 adultos → 1 secreto**

- **Niño → adolescente:** con 0–1 errores de cuidado sale el adolescente "bueno"; con más, el "malo". ⚠️ Algunas fuentes dicen ≤2.
- **Adolescente bueno → adulto** (según los errores de cuidado / disciplina de esa etapa):

  | Errores de cuidado | Errores de disciplina | Adulto (de más a menos sano) |
  |---|---|---|
  | 0–2 | 0 | 1.º |
  | 0–2 | 1 | 2.º |
  | 0–2 | 2+ | 3.º (puede llegar al secreto) |
  | 3+ | 0–1 | 4.º |
  | 3+ | 2–3 | 5.º |
  | 3+ | 4+ | 6.º |

- **Adolescente malo:** solo puede llegar a los adultos 4.º, 5.º o 6.º.
- **Al evolucionar** la disciplina baja a la mitad (por ejemplo, de 100 % a 50 %).
- **Secreto:** el 3.º adulto, sin disciplina y bien cuidado después, se transforma.

## 7. El reparto de Rotapet (personajes propios)

| Etapa | Personaje | Regla en `Species.kt` / `Evolution` |
|---|---|---|
| Huevo | HUEVO | eclosiona a los 5 min |
| Bebé | PIXI | 65 min, no duerme |
| Niño | BLOOP | hasta los 3 años |
| Adolescente | NOVA (bueno) / SMOG (malo) | ≤1 error de cuidado → NOVA |
| Adultos | COMETA > ORBI > GLITCH > MOCHI > SLIMO > ROCA | según la tabla de la sección 6 |
| Secreto | NEBULA | GLITCH con ≤1 error de cuidado llega a los 11 años |

![Reparto](cast.png)

## 8. Assets libres (si se añaden)

| Recurso | Licencia | Qué hay que hacer |
|---|---|---|
| DawnLike (DragonDePlatino), por ejemplo vía el repo `ousama52/Pixel-Pet` | CC-BY 4.0 | acreditar |
| Lythbound Creatures (Jackalune, itch.io) | CC BY 4.0 | acreditar |
| My pixel Monsters (j0j0n4th4n, OpenGameArt) | CC0 | nada |
| Kenney, sonidos | CC0 | nada |

Antes de usar cualquier cosa, revisa su `LICENSE`. Un repo sin licencia no se puede reutilizar. Cada asset añadido se apunta en `CREDITS.md`.

## 9. Fondos según la Wi‑Fi

| Situación | Fondo |
|---|---|
| Wi‑Fi de casa | casa |
| Wi‑Fi desconocida | cafetería |
| Sin Wi‑Fi | parque (de día) / calle (de noche) |

Leer el SSID requiere `ACCESS_FINE_LOCATION`, con la ubicación activada. En Android 12+ además hace falta un `NetworkCallback` con `FLAG_INCLUDE_LOCATION_INFO`. Está implementado en `PlaceMonitor.kt`.

### Fuentes

- Tamagotchi Wiki (fandom), mimitchi.com, tamavault.com
- Guías de TamaTalk y de Thaao
- Manual original de 1996
- Android Developers: permisos de Wi‑Fi
