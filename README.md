# Rotapet 🥚

Mascota virtual en pixel art a color para la **Anbernic RG Rotate**, con un reparto de
personajes propio. Sigue la estructura clásica de los años 90: necesidades, errores de
cuidado y árbol de evolución 1 → 1 → 2 → 6 → 1. Cambia de fondo según la Wi‑Fi: casa,
cafetería, o parque/calle si no hay Wi‑Fi.

![Reparto](docs/cast.png)

## Puesta en marcha

Necesitas Flutter (Dart ≥ 3.5) y un JDK 17+. Con la depuración USB activada en la Rotate:

```bash
flutter run
```

El proyecto Android ya está incluido (minSdk 31, permisos, icono, sonidos y el servicio de
Spotify). Después, en la Rotate: activa la ubicación (ver "Fondos según la Wi‑Fi") y, si
quieres lo de Spotify, el acceso a notificaciones.

## Controles

Funciona con los botones y con la pantalla táctil, mezclados como quieras.

| Botón | Táctil | Acción |
|---|---|---|
| Cruceta | — | Moverse entre los 7 iconos (arriba/abajo cambia de fila) |
| A / Start | Tocar el icono o la opción | Usar el icono · confirmar |
| B | Tocar fuera del panel | Volver |
| Select | Mantener pulsado | Ajustes: "esta Wi‑Fi es mi casa", olvidar casas, nuevo huevo |
| Izquierda/Derecha | Tocar mitad izquierda/derecha | En el minijuego: adivinar hacia dónde mira (tocar una barra = salir) |

Iconos: comida, luz, juego, medicina, baño, estado, disciplina y atención (este último solo se
ilumina).

## Fondos según la Wi‑Fi

| Situación | Fondo |
|---|---|
| Wi‑Fi marcada como casa | Casa |
| Wi‑Fi desconocida | Cafetería |
| Sin Wi‑Fi | Parque (de día) / calle (de noche) |

La primera vez la app pide el permiso de ubicación, porque Android lo exige para leer el
nombre de la Wi‑Fi. Además el **interruptor de ubicación del sistema tiene que estar
activado**; si no, la app muestra "ACTIVA LA UBICACION". El firmware de la RG Rotate lo
oculta (`ro.location=disabled`), así que hay que activarlo por adb una vez:

```bash
adb shell cmd location set-location-enabled true
```

La Rotate no tiene GPS ni proveedor de red activos: el interruptor solo desbloquea el nombre
de la Wi‑Fi, no se registra ninguna posición. Las redes de casa se guardan solo en el dispositivo, como hash SHA‑256.

## Sonido

Efectos chiptune originales, generados con `python3 tools/make_sounds.py` (escribe
`android/app/src/main/res/raw/sfx_*.wav`). Se activan/desactivan en Ajustes → SONIDO.

## Spotify

Si Spotify está sonando, arriba aparece "♪ CANCION - ARTISTA" y la mascota baila. Hace
falta dar a Rotapet **acceso a notificaciones** una vez (Ajustes de Android → Aplicaciones →
Acceso especial → Acceso a notificaciones), que es lo que Android exige para ver qué
reproduce otra app.

## Tests

```bash
cd android && ./gradlew test        # motor del juego (JVM puro)
python3 tools/check_sprites.py      # tamaño de los sprites
```

## Licencia y créditos

Código y assets originales bajo licencia [MIT](LICENSE). Los personajes, escenas, fuente,
icono y sonidos son originales; el único recurso de terceros es la paleta Sweetie 16 de
GrafxKid. Detalle completo (y dependencias) en [CREDITS.md](CREDITS.md). Si añades assets de
terceros, apúntalos allí.
