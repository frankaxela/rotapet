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

Mientras Spotify está sonando, Rotapet muestra la canción arriba, la mascota baila y su
felicidad sube poco a poco.

| | |
|---|---|
| **Rótulo** | Franja oscura arriba de la escena con **"♪ TITULO - ARTISTA"**; se desplaza si no cabe. El texto se adapta a la fuente 3×5 (mayúsculas, sin acentos: Á→A, Ñ→N; caracteres sin glifo se quitan). |
| **Baile** | Paso a los lados, salto cada dos tiempos, se gira, y notas ♪ rosa/cian/amarillo suben a su alrededor. No baila si es huevo, duerme, ha muerto o estás en el minijuego. |
| **Felicidad** | **+1 corazón de felicidad por cada 20 minutos** de música (hasta el máximo; no mientras duerme). |

### Cómo funciona

Android da a cada app de música una **sesión multimedia** (la misma que usan la pantalla de
bloqueo y la barra de notificaciones para mostrar la canción y los botones). Rotapet lee esa
sesión: no habla con Spotify, no necesita cuenta de Spotify, internet ni claves de API.

- `NowPlaying.kt` pide a `MediaSessionManager` las sesiones activas, se queda con la de
  `com.spotify.music` y escucha en directo los cambios de canción, play/pausa y cierre.
  Solo cuenta título + artista **mientras el estado es "reproduciendo"**; en pausa, nada.
- `MainActivity` añade `musicTitle`, `musicArtist` y `musicAccess` al estado que recibe
  Flutter, y avisa al motor con `PetEngine.setMusic(true/false)`.
- `lib/scene.dart` dibuja el rótulo (`_nowPlaying`) y el baile (`_dancing`, `_notes`);
  `pixelSafe()` en `lib/pixel.dart` limpia el texto.

### Permiso: acceso a notificaciones

Android solo comparte las sesiones multimedia de otras apps con las que tienen **acceso a
notificaciones**. Para eso la app declara en el manifest un servicio vacío, `MediaListener`.
Actívalo una vez en *Ajustes de Android → Aplicaciones → Acceso especial → Acceso a
notificaciones → Rotapet*. El servicio no lee ni guarda notificaciones; solo existe para que
Android conceda el permiso. Sin él, la app nunca ve la música y todo lo demás funciona igual.

### Detalles

- **Solo cuenta el tiempo que ve en directo.** El motor también simula el tiempo con la app
  cerrada, pero la música solo cuenta desde el momento en que Rotapet la detecta: si abres
  la app horas después con una canción sonando, esas horas no suman.
- **En segundo plano** sigue escuchando mientras Android no cierre la app del todo; si la
  cierra, ese tiempo no cuenta.
- **Solo Spotify.** Otros reproductores se ignoran por el filtro `com.spotify.music` de
  `NowPlaying.kt`; cambiarlo bastaría para aceptar cualquier reproductor.
- Los tests de `PetEngineTest.kt` cubren la subida cada 20 minutos y que solo cuente el
  tiempo visto en directo.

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
