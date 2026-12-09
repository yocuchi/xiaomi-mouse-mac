# xiaomi-mouse-mac

Botones laterales, combinaciones y gestos para el **Mi Silent Mouse** (Xiaomi, Bluetooth LE) en macOS,
con una pequeña app de configuración en la barra de menús. Sin dependencias: Swift puro.

*Side buttons, chords and gestures for the Xiaomi Mi Silent Mouse (BLE) on macOS, with a small menu-bar
configuration app. Pure Swift, no dependencies.*

## Por qué existe

El Mi Silent Mouse tiene dos botones laterales, pero su descriptor HID **no los declara** (macOS ve solo 3 botones).
Los botones llegan como bits `0x08` y `0x10` del informe HID nº 3. El servicio lee ese informe en bruto con
`IOHIDManager` y los reinyecta como botones 4/5 (atrás/adelante) o ejecuta la acción que elijas.

## Qué hace

| Gesto | Configurable |
|---|---|
| Lateral atrás / adelante | sí (por defecto, atrás/adelante normales) |
| ⌘ + lateral | sí (por defecto cambia de pestaña) |
| Botón central + lateral / clic izq. / clic dcho. | sí |
| Botón derecho + lateral / clic central | sí |
| Botón central: mantener ½ s, doble clic | sí |
| Arrastrar con el botón central o el derecho (←→↑↓) | sí (escritorios, Mission Control…) |

Acciones: atajos de teclado (`ctrl+shift+tab`, `cmd+w`…), teclas multimedia (volumen, reproducir/pausa…),
"normal" o "nada". El clic central/derecho normal se reproduce al soltar el botón cuando hay gestos activos.

## Instalar

```bash
./install.sh
```

Compila, copia el servicio a `~/.local/bin`, crea el LaunchAgent y abre la app. Después hay que dar **a mano**
(macOS no deja hacerlo por terminal) estos permisos a `~/.local/bin/xiaomi-side-buttons`, en
*Ajustes del Sistema → Privacidad y seguridad*:

- **Accesibilidad** (para inyectar eventos)
- **Monitorización de entrada** (para leer el informe HID en bruto)

El servicio reintenta cada 3 s, no hace falta reiniciarlo. Log: `/tmp/xiaomi-side-buttons.log`.
`build.sh` firma el binario con un requisito de firma estable para que los permisos sobrevivan a recompilar.

## Configuración

La app «Ratón Xiaomi» (icono de ratón en la barra de menús) edita
`~/.config/xiaomi-side-buttons/config.json`; el servicio lo recarga solo. También se puede editar a mano:

```json
{ "step": 120, "actions": { "middle+back": "ctrl+left", "drag-up": "ctrl+up", "back": "default" } }
```

## Otro ratón

Cambia `VID`/`PID` en `src/main.swift` y los bits/informe de `sideMap`/`hidCB`
(se ven con `ioreg -r -c IOHIDDevice -l` o una herramienta de volcado de informes HID).

## Licencia

MIT
