# omarchy game bar

Overlay al estilo de la Game Bar de Windows, hecho como plugin nativo de `omarchy-shell` (Quickshell) y pensado para usarse con el mando Xbox, aunque también responde a teclado y ratón. Se abre encima de juegos a pantalla completa sin mover ventanas: los widgets flotan en dos columnas del mismo ancho a los bordes, el fondo recibe una opacidad simple del 10 % y el centro queda despejado.

![omarchy game bar](preview.png)

## Funcionalidades

- **juegos**: lanzador con las entradas visibles de la sección Juegos del menú de Omarchy (`omarchy-menu.jsonc`), incluidas las de usuario y los lanzadores. Al elegir una, cierra el overlay y ejecuta la misma acción que el menú.
- **captura**: guarda los últimos 30 s del búfer de repetición de `gpu-screen-recorder`, toma capturas de región o de pantalla completa y graba o detiene la pantalla. La regla de 30 marcas muestra cuánto búfer hay disponible (cada marca es un segundo real) y se enciende en verde al guardar un clip.
- **audio**: arriba los pulsadores momentáneos Mute y Deafen de Serein; debajo, volumen y silencio de la salida y del micrófono del sistema; y al final la lista de apps que están sacando sonido (PipeWire/PulseAudio vía `pactl`), agrupadas por app, con volumen y silencio individuales. Muestra hasta 5 filas visibles con desplazamiento, se refresca cada 1,8 s mientras el overlay está visible y se puede silenciar o ajustar cada app con mando, teclado o ratón.
- **spotify**: portada, título, artista, progreso y controles de reproducción vía MPRIS (`spotifyd` o Spotify).
- **rendimiento**: CPU (uso y temperatura), GPU (uso, temperatura y potencia) y RAM. Se actualiza a 1 Hz solo mientras el overlay está visible.
- **sistema**: brillo por DDC/CI, perfil de energía, modo noche, No molestar, mantener despierto y bloqueo de sesión con confirmación.

## Requisitos y dependencias externas

El plugin en sí no instala paquetes ni dependencias propias; usa las herramientas de Omarchy y del sistema:

- Omarchy 4.6 o superior con `omarchy-shell`, Hyprland (configuración Lua) y la CLI `omarchy`.
- Python 3 (solo biblioteca estándar) para los helpers de `bin/` y el daemon del mando.
- `wpctl` (WirePlumber) y `pactl` (PipeWire/PulseAudio) para el audio del sistema y las apps.
- `gpu-screen-recorder` y `gsr-cli` para la captura, grabación y el búfer de repetición (Omarchy ya los usa; el resto del overlay funciona sin ellos).
- Reproductor MPRIS (`spotifyd` o Spotify) para la tarjeta de Spotify (opcional).
- Serein con sus atajos globales de voz registrados por el portal para los botones Mute y Deafen (opcional; ver más abajo).
- `hyprctl`, `bash`, `setsid` y los comandos de Omarchy para atajos, energía, brillo y lanzador de juegos.

## Instalación

Desde la tienda de plugins de Omarchy o directamente desde GitHub:

```bash
omarchy plugin add https://github.com/Remyyyyyl/omarchy-gamebar --enable
omarchy restart shell
```

También puedes clonarlo a mano en el directorio de plugins y validarlo antes de habilitarlo:

```bash
git clone https://github.com/Remyyyyyl/omarchy-gamebar ~/.config/omarchy/plugins/oscar.gamebar
omarchy plugin validate ~/.config/omarchy/plugins/oscar.gamebar
omarchy plugin enable oscar.gamebar
omarchy restart shell
```

El plugin no sobrescribe tu configuración: solo guarda el layout de widgets en `~/.config/omarchy-gamebar/layout.json` (o bajo `$XDG_CONFIG_HOME`) cuando mueves un widget. El atajo de teclado y los atajos de Serein se configuran a mano como se indica abajo.

## Eliminación

```bash
omarchy plugin disable oscar.gamebar
omarchy plugin remove oscar.gamebar --yes
```

Si lo instalaste clonando el repositorio a mano, borra `~/.config/omarchy/plugins/oscar.gamebar` después de deshabilitarlo. Opcionalmente elimina `~/.config/omarchy-gamebar/` (configuración y layout guardados), quita la línea de `SUPER + KP_Enter` de `~/.config/hypr/bindings.lua` y recarga Hyprland con `hyprctl reload`.

### Atajo de teclado

El plugin registra el atajo global `oscar.gamebar:toggle`. Añade esta línea a `~/.config/hypr/bindings.lua` y recarga Hyprland:

```lua
o.bind("SUPER + KP_Enter", "Game Bar", hl.dsp.global("oscar.gamebar:toggle"))
```

```bash
hyprctl reload
hyprctl configerrors
```

## Uso

| Entrada | Acción |
|---|---|
| Botón Xbox (`BTN_MODE`) | Abre o cierra el overlay |
| `SUPER + KP_Enter` (Intro del numpad) | Abre o cierra el overlay |
| D-pad o stick izquierdo | Mueve el foco |
| A | Activa el control enfocado |
| B | Cierra el overlay |
| LB / RB | Salta al widget anterior o siguiente (captura → spotify → juegos → sistema → audio) |
| LT / RT | Baja o sube el slider enfocado (volumen o brillo) |
| Flechas del teclado | Mueven el foco |
| `Enter` / `Espacio` | Activan el control enfocado |
| `Esc` | Cierran el overlay |
| `Tab` / `Shift+Tab` | Cambian de widget |
| `+` / `−` o `RePág` / `AvPág` | Ajustan el slider enfocado |
| Ratón | Clic en botones, sliders, filas de apps y juegos; arrastrar un fader ajusta el volumen; arrastrar la cabecera mueve un widget; doble clic en la cabecera lo restablece; clic fuera de los widgets cierra |

Detalles de interacción:

- Al abrir, el foco queda siempre en **Guardar clip · 30 s**.
- El D-pad mueve el foco dentro de cada widget y entre widgets cercanos de la misma columna. Para pasar de una columna a otra se usa `LB/RB` (o `Tab`), de modo que el foco no salta a través del centro despejado.
- En las filas de salida y micrófono, `A` silencia o activa y `LT/RT` ajusta el volumen en pasos de 5 %. Subir el volumen quita el silencio.
- Las filas de **apps con sonido** funcionan igual: `A`, `Enter` o clic en la parte superior de la fila silencian la app; `LT/RT`, `+/-` o arrastrar su fader ajustan el volumen en pasos del 5 %; subir el volumen quita el silencio. Si una app deja de sonar, desaparece de la lista y el foco pasa a la salida del sistema. El widget se refresca cada 1,8 s solo con el overlay abierto.
- El fondo del overlay es una opacidad simple del 10 % sin blur, así que la barra de Omarchy y tu escritorio siguen visibles detrás. La hora se lee directamente en la barra (no se duplica en el overlay); la píldora superior solo aparece unos 2,8 s cuando hay un aviso transitorio (clip guardado, errores, app silenciada, mando conectado…) y luego desaparece. No hay barra inferior de estado ni pistas.
- **Bloquear sesión** pide confirmación: el primer `A` arma la acción durante 2,8 s y el segundo bloquea.
- Mientras el overlay está abierto, el daemon toma el mando con `EVIOCGRAB` para que el juego no reciba las pulsaciones. Al cerrar lo suelta después de que sueltes el botón que cerró el overlay, para no dejar eventos huérfanos en el juego.
- Si se desconecta el mando con el overlay abierto, el foco se mantiene y un aviso en la píldora superior indica **Mando desconectado**.

### Widgets y layout

Los widgets son independientes y llenan dos columnas de borde a borde, ambas del mismo ancho (456 px), sobre un fondo con opacidad simple del 10 % y sin blur. Los márgenes son de 8 px a los lados y abajo, con 8 px de separación entre widgets; la columna empieza 8 px debajo de la barra (34 px con la barra por defecto) y el radio de las tarjetas coincide con el de las pestañas de la barra (6 px en el tema Tokyo Night). La distribución inicial en 1920×1080 es:

- Izquierda: **captura** (arriba), **spotify**, **juegos** y **rendimiento** (abajo).
- Derecha: **sistema** (arriba) y **audio** (abajo, con Serein arriba y la lista de apps al final).

Ambas columnas empiezan y terminan a la misma altura y comparten proporciones. Las listas de **juegos** y de apps de **audio** muestran un indicador de desplazamiento cuando su contenido no cabe entero. Arrastra un widget desde su cabecera para moverlo; se ajusta a una rejilla de 8 px y a los márgenes de la pantalla. La posición se guarda en `~/.config/omarchy-gamebar/layout.json` (o bajo `$XDG_CONFIG_HOME`) con `version: 2`; los archivos antiguos de la versión 1 se ignoran y se sustituyen por la distribución nueva al mover un widget. Doble clic en la cabecera devuelve ese widget a su sitio; para restablecer todos, borra `layout.json` o usa `python3 bin/gamebar-layout reset`. Los widgets se mantienen dentro de la pantalla al cambiar de resolución.

### Lanzador de juegos

`bin/gamebar-games` lee el menú por defecto (`$OMARCHY_PATH/default/omarchy/omarchy-menu.jsonc`) y el de usuario (`~/.config/omarchy/extensions/omarchy-menu.jsonc`), fusiona las entradas por id, evalúa las condiciones `when:` con bash y devuelve las hojas con `action` bajo `games.*` (incluye submenús como `games.launchers`). El widget **juegos** muestra esa lista en el mismo orden del menú; si una entrada no cumple su `when:` no aparece. Al activarla, el overlay se cierra y se ejecuta la acción tal como la ejecutaría el menú de Omarchy. La lista se refresca cada vez que se abre el overlay.

### Búfer de repetición y grabación

`gpu-screen-recorder` no admite dos instancias estables en este equipo. Si el búfer de repetición está activo y empiezas a grabar desde el overlay, el plugin pausa el búfer, espera a que termine y arranca la grabación. Al detenerla, vuelve a lanzar el búfer automáticamente. Mientras grabas, el botón de clip muestra **Búfer en pausa** y no permite reactivarlo hasta detener la grabación.

### Serein (Mute y Deafen)

Serein no expone D-Bus, CLI ni socket para controlarlo desde fuera. Sus atajos de voz solo se pueden disparar si están registrados como atajos globales:

1. Abre Serein y ve a **Ajustes → Keybinds**.
2. Deja activo **Enable global keybinds**.
3. Añade o reasigna un atajo global con modificador para **Toggle Mute** (por ejemplo `Ctrl+Alt+M`) y otro para **Toggle Deafen** (por ejemplo `Ctrl+Alt+D`).
4. El plugin detecta los atajos al abrir el overlay consultando `hyprctl globalshortcuts`; busca nombres que contengan `serein` y `mute` o `deafen`.

Los botones Mute y Deafen están en la parte superior del widget **audio** y son pulsadores momentáneos: no muestran estado porque Serein no lo publica. Si falta un atajo, el botón correspondiente queda deshabilitado, sigue siendo enfocable y la línea de Serein indica «faltan atajos».

Si el nombre que registra tu versión de Serein no contiene `serein`, puedes fijarlo en la configuración:

```json
{
  "sereinMute": "cz.viceverse.serein:toggle-mute",
  "sereinDeafen": "cz.viceverse.serein:toggle-deafen"
}
```

### Brillo

El brillo se controla por DDC/CI con `omarchy brightness display --no-osd --monitor <monitor>`. Algunos monitores informan valores que no coinciden con el brillo real o rechazan DDC/CI; si un cambio falla, el overlay muestra el error y vuelve a leer el valor del sistema.

## Configuración

Archivo opcional: `~/.config/omarchy-gamebar/config.json`.

| Clave | Valor | Descripción |
|---|---|---|
| `keyboardFocus` | `"exclusive"` (por defecto) o `"none"` | Con `exclusive` el overlay recibe teclado y ratón y el juego pierde el foco de teclado mientras está abierto. Con `none` el juego conserva el foco; el mando sigue navegando el overlay y el teclado físico solo sirve para el atajo global. |
| `sereinMute` | cadena | Nombre exacto del atajo global de mute en `hyprctl globalshortcuts`. |
| `sereinDeafen` | cadena | Nombre exacto del atajo global de deafen. |

El layout de widgets se guarda aparte en `~/.config/omarchy-gamebar/layout.json` (lo crea el propio overlay al mover un widget).

## Solución de problemas

- **El botón Xbox no abre el overlay**: Steam suele quedarse ese botón cuando está abierto. Desactívalo en los ajustes de Steam o usa `SUPER + KP_Enter`. También puedes comprobar si el mando está conectado con `omarchy-shell shell call oscar.gamebar getState ''`.
- **El mando no aparece**: el daemon busca dispositivos `/dev/input/event*` cuyo nombre contenga `xbox`/`x-box` (incluye el mando virtual remoto de Sunshine, `Sunshine (libvirtualhid) X-Box Series Controller`, y excluye el mando virtual de Steam). El nodo debe ser legible por tu usuario mediante la ACL de `uaccess`.
- **Algún juego se pausa al abrir el overlay**: prueba `"keyboardFocus": "none"` en la configuración y guarda el archivo o reinicia el shell.
- **El widget de juegos sale vacío o con "No se pudo leer el menú de Omarchy"**: comprueba que `~/.config/omarchy/extensions/omarchy-menu.jsonc` y el menú por defecto son JSONC válidos y que sus condiciones `when:` se cumplen. Puedes probar el helper a mano con `python3 ~/.config/omarchy/plugins/oscar.gamebar/bin/gamebar-games`.
- **El widget de audio no lista apps**: solo aparecen los streams de salida activos de PipeWire/PulseAudio (los que están en pausa o *corked* se excluyen) y la lista se refresca cada 1,8 s con el overlay abierto. Prueba el helper a mano con `python3 ~/.config/omarchy/plugins/oscar.gamebar/bin/gamebar-audio` y revisa `pactl -f json list sink-inputs`.
- **Un widget se movió o quedó fuera de sitio**: doble clic en su cabecera o borra `~/.config/omarchy-gamebar/layout.json`. Si venías de la versión anterior del layout, el archivo versión 1 se ignora hasta que muevas un widget.
- **Cambios en el código QML no se reflejan**: `omarchy restart shell`. La recarga en caliente de plugins no siempre invalida el QML ya compilado del overlay.
- **Diagnóstico**: `omarchy-shell shell call oscar.gamebar getState ''` devuelve el estado del overlay, el mando, el audio, el sistema y Spotify. Los errores del daemon salen en `journalctl --user -f | grep -E "gamebar|omarchy-shell"`.

## Estructura

```
manifest.json            plugin service + overlay, keepLoaded
Service.qml              lanza y vigila bin/gamebar-pad; gestiona guide/grab/release
GameBar.qml              overlay, estado, comandos, navegación y atajo global
components/              widgets y controles QML (GamesCard, WidgetDragArea, tarjetas…)
bin/gamebar-pad          daemon evdev: BTN_MODE pasivo, EVIOCGRAB, navegación y repetición
bin/gamebar-stats        métricas del sistema y estado de captura en JSON (1 Hz)
bin/gamebar-games        lista visible de juegos del menú de Omarchy en JSON
bin/gamebar-audio        apps que están sacando sonido, agrupadas, en JSON para el widget audio
bin/gamebar-layout       guarda, imprime o reinicia layout.json de forma atómica
lib/                     glifos Nerd Font y lectura de la paleta del tema
config.example.json      configuración opcional de ejemplo
```

## Licencia

MIT.
