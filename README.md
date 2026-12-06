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

Tocar la escena (fuera de las barras de iconos) hace que la mascota dé un saltito; el huevo
se tambalea y si duerme solo aparece otra "Z". Es solo visual.

## Aventuras (consola abierta)

Al **abrir la RG Rotate** (botones a la vista; la pantalla informa rotación 0) empieza una
aventura de plataformas con un nivel nuevo cada vez. Al **cerrarla** (rotación 1) se vuelve
a la mascota. Las aventuras se juegan **solo con botones**: la pantalla táctil no hace nada.

Tras confirmar un resultado, cierra y vuelve a abrir la consola para empezar otra aventura.

| Botón | En el suelo | En el aire |
|---|---|---|
| Izquierda/Derecha | Andar | Moverse |
| A | Saltar | **Inflarse** y aletear hacia arriba (repite para seguir volando) |
| B | — | **Soplar**: se desinfla y lanza un soplido que derrota enemigos |
| Start | Pausa | Pausa |

- Tres corazones de vida; pisar a un enemigo desde arriba también lo derrota. Enemigos
  originales: **gotita**, **saltin** y **zumbi**. La meta es una puerta arcoíris con estrella.
- **Gana:** +1 felicidad, cada comida recogida +1 hambre, cada chuche +1 felicidad (sin
  pasar del máximo) y la ropa encontrada se guarda. Pulsa A para volver.
- **Pierde** (sin vida, cae a un hoyo o **cierras la consola a mitad**): −1 hambre y
  −1 felicidad. Cerrarla durante la intro "A LA AVENTURA!" no cuenta.
- No puede salir si es un huevo, duerme, está enfermo o ha muerto ("NO PUEDE SALIR: …").
  Si al terminar ya no puede recibir el premio, el resultado dice "NO HA PODIDO".
- **Ropa:** 12 prendas para coleccionar (gorro, gafas, bufanda, lazo, corona, capa,
  pajarita, diadema, botas, casco, flor, antenas); se conservan con cada huevo nuevo. Una
  repetida se convierte en chuche. Estado → página de lugar muestra `ROPA: n/12`.
- El fondo cambia según el lugar (casa, cafetería, parque/calle) y la hora del día.

## Día y noche

La hora del móvil decide la fase: **amanecer** 06–08, **día** 08–19, **atardecer** 19–21 y
**noche** 21–06. Se ve en las ventanas de casa y cafetería, en el cielo del parque/calle y en
las aventuras. Cada especie tiene su hora de dormir (los bebés también: PIXI duerme de 20:00
a 08:00), así que no siempre coincide con la noche de la ventana.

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
flutter test                        # aventuras: niveles, física, partida y sesión
python3 tools/check_sprites.py      # tamaño de los sprites
```

## Licencia y créditos

Código y assets originales bajo licencia [MIT](LICENSE). Los personajes, escenas, fuente,
icono y sonidos son originales; el único recurso de terceros es la paleta Sweetie 16 de
GrafxKid. Detalle completo (y dependencias) en [CREDITS.md](CREDITS.md). Si añades assets de
terceros, apúntalos allí.
