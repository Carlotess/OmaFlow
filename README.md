# OmaFlow

Plugin para trackear flujos en la barra de [Omarchy](https://omarchy.org/) (Quickshell + QML).

![OmaFlow en la barra superior](docs/assets/bar.png)

| WORK (celeste) | STUDY (fucsia) | RELAX (verde) | FITNESS (amarillo) |
| :---: | :---: | :---: | :---: |
| ![WORK](docs/assets/work.png) | ![STUDY](docs/assets/study.png) | ![RELAX](docs/assets/relax.png) | ![FITNESS](docs/assets/fitness.png) |

## Capturas

Todas las capturas usan datos ficticios.

### Mapa de calor: cada modo con su color y su propia distribución

| ALL | WORK |
| :---: | :---: |
| ![ALL](docs/assets/heatmap-all.png) | ![WORK](docs/assets/heatmap-work.png) |
| **STUDY** | **RELAX** |
| ![STUDY](docs/assets/heatmap-study.png) | ![RELAX](docs/assets/heatmap-relax.png) |
| **FITNESS** | **Bloque personalizado (LECTURA)** |
| ![FITNESS](docs/assets/heatmap-fitness.png) | ![LECTURA](docs/assets/heatmap-custom.png) |

### Menú del día, sueño, Kanban y Memento Mori

![Menú del día con anillo de 24 h y nota](docs/assets/day-menu.png)
![Reloj de sueño de 24 h](docs/assets/sleep-clock.png)
![Tablero Kanban](docs/assets/kanban.png)
![Memento Mori](docs/assets/memento-mori.png)

## Funcionalidades

- **Cápsula horizontal de modos (`work`, `study`, `relax`, `fitness` + bloques personalizados)**
  - Clic izquierdo avanza de modo, clic derecho retrocede.
  - Puedes agregar bloques nuevos con nombre y color (paleta o código hex `#RRGGBB`, con contraste automático de texto) y eliminar bloques propios.
- **Temporizador diario con Play / Pausa**
  - Acumula por día y se reinicia automáticamente a las `00:00` guardando el historial anterior.
  - Protección contra saltos de reloj si la laptop entra en suspensión.
  - Registra intervalos reales (`segments`) para ubicarlos en el anillo de 24 h.
- **Historial estilo mapa de calor de GitHub** (botón `󰋚`)
  - Grilla de 26 semanas (lunes a domingo) con racha, días activos y total del período.
  - `All` en verde estilo GitHub y cada modo con su propio mapa de calor en su color.
- **Menú de cada día** (botón `󱇗` en la barra o clic/`Enter` en un día del historial)
  - **Anillo circular de 24 h**: `00:00` arriba, sentido horario hasta `23:59`, con cada bloque en su color y las **horas de sueño en morado (`#A855F7`)**.
  - **Botón `+ Agregar horas`** junto al anillo (suma rápida `+15m / +30m / +1h / +2h` o rango horario exacto con reloj).
  - **Nota diaria** multilínea con autoguardado.
  - **Reloj interactivo de 24 h para sueño**: maneja correctamente el cruce de medianoche (ej. `23:30 → 07:30 = 8h`).
- **Modo ventana completa** (`Super + Alt + F`, `Super + D` o botón `󰊓`)
  - **Mini mapa del año** (53 × 7 con días usados y restantes) que al tocarlo abre un calendario **Memento Mori de 80 años** (52 semanas × 80 años, fecha de nacimiento editable, semanas vividas/restantes y semanas con tiempo registrado).
  - **Tablero Kanban minimalista** por modo (notas rápidas solo con título y descripción, 3 columnas: *Por hacer / En curso / Hecho*).
  - **Archivado mensual automático**: cada inicio de mes las tareas en *Hecho* se mueven al **Archivo** con su mes (`YYYY-MM`), con opción de restaurar o borrar.
- **Idiomas live**: incluye catálogos `i18n/es.json` e `i18n/en.json`.

## Atajos de teclado y trackpad

### Menú principal
| Acción | Tecla / Gesto |
| :--- | :--- |
| Abrir / cerrar menú principal (ventana completa) | `Super + D` |
| Alternar ventana completa (si está abierto) | `Super + Alt + F` |
| Moverse entre las 4 secciones | `Tab` / `Shift + Tab` o flechas `← ↑ ↓ →` |
| Entrar a la sección enfocada | `Enter` |
| En el mapa de calor: moverse por días | Flechas (`←/→` ±1 semana, `↑/↓` ±1 día) |
| Abrir menú del día enfocado | `Enter` |
| Volver atrás / cerrar | `Esc` |

### Tablero Kanban
| Acción | Tecla |
| :--- | :--- |
| Navegar entre columnas y notas | Flechas `← ↑ ↓ →` |
| 1.º `Enter`: agarrar / mover nota | Flechas para mover de columna u ordenar |
| 2.º `Enter`: editar título y descripción | `Tab` alterna título/descripción · `Esc` guarda y vuelve |
| Nueva nota rápida | `N` |
| Ver / ocultar archivo mensual | `A` |
| Volver atrás | `Esc` |

### Trackpad (Hyprland)
- **4 dedos abajo:** Cerrado → Historial (ventana completa) → Menú del día.
- **4 dedos arriba:** Menú del día → Historial → Cerrado.

## Instalación

```bash
git clone https://github.com/Carlotess/OmaFlow.git
mkdir -p ~/.config/omarchy/plugins/carlos.tiempos
cp -r OmaFlow/{manifest.json,BarWidget.qml,TiemposModel.js,DayRing.qml,SleepClock.qml,YearMiniCard.qml,MementoMori.qml,KanbanMiniCard.qml,KanbanBoard.qml,toggle-fullscreen.sh,i18n} ~/.config/omarchy/plugins/carlos.tiempos/
chmod +x ~/.config/omarchy/plugins/carlos.tiempos/toggle-fullscreen.sh

omarchy plugin validate ~/.config/omarchy/plugins/carlos.tiempos
omarchy bar put carlos.tiempos --after omarchy.workspaces
omarchy restart shell
```

### Atajos opcionales en Hyprland

En `~/.config/hypr/bindings.lua`:

```lua
-- Super+D: abrir/cerrar menú principal de OmaFlow
o.bind("SUPER + D", "Abrir/cerrar OmaFlow", "omarchy-shell carlos.tiempos toggleMainMenu")

-- Super+Alt+F: ampliar OmaFlow si está abierto; si no, maximizar la ventana
hl.unbind("SUPER + ALT + F")
o.bind("SUPER + ALT + F", "Maximizar ventana / ampliar OmaFlow", os.getenv("HOME") .. "/.config/omarchy/plugins/carlos.tiempos/toggle-fullscreen.sh")
```

En `~/.config/hypr/input.lua` (gestos de 4 dedos):

```lua
hl.gesture({ fingers = 4, direction = "down", action = "unset" })
hl.gesture({ fingers = 4, direction = "down", action = function()
  hl.dispatch(hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/omarchy/plugins/carlos.tiempos/toggle-fullscreen.sh on"))
end })
hl.gesture({ fingers = 4, direction = "up", action = function()
  hl.dispatch(hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/omarchy/plugins/carlos.tiempos/toggle-fullscreen.sh off"))
end })
```

Luego recarga Hyprland:

```bash
hyprctl reload && hyprctl configerrors
```

## Datos locales

Todos tus tiempos, bloques, notas, sueño, fecha de nacimiento y tablero Kanban se guardan localmente en:

```text
~/.local/state/omarchy/carlos-tiempos/history.json
```

Nunca se suben datos ni telemetría a ningún servidor.

## Licencia

[MIT](LICENSE) © 2026 Carlos Juarez
