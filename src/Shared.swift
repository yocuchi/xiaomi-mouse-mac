// Configuración compartida entre el servicio (main.swift) y la GUI (App.swift).
import Foundation
import CoreGraphics

/// Acciones: "default" (comportamiento normal), "none" (no hacer nada) o un atajo "ctrl+shift+tab".
struct Trigger: Identifiable, Hashable {
    let id: String          // clave en el JSON
    let label: String
    let group: String
    let def: String         // acción por defecto
}

let TRIGGERS: [Trigger] = [
    Trigger(id: "back",           label: "Atrás",                 group: "Botones laterales",             def: "default"),
    Trigger(id: "forward",        label: "Adelante",              group: "Botones laterales",             def: "default"),
    Trigger(id: "cmd+back",       label: "⌘ + Atrás",             group: "Con ⌘ pulsado",                 def: "ctrl+shift+tab"),
    Trigger(id: "cmd+forward",    label: "⌘ + Adelante",          group: "Con ⌘ pulsado",                 def: "ctrl+tab"),
    Trigger(id: "middle+back",    label: "Central + Atrás",       group: "Con el botón central pulsado",  def: "ctrl+left"),
    Trigger(id: "middle+forward", label: "Central + Adelante",    group: "Con el botón central pulsado",  def: "ctrl+right"),
    Trigger(id: "middle+left",    label: "Central + clic izquierdo", group: "Con el botón central pulsado", def: "default"),
    Trigger(id: "middle+right",   label: "Central + clic derecho",   group: "Con el botón central pulsado", def: "default"),
    Trigger(id: "middle+scrollup",   label: "Central + rueda arriba", group: "Con el botón central pulsado", def: "default"),
    Trigger(id: "middle+scrolldown", label: "Central + rueda abajo",  group: "Con el botón central pulsado", def: "default"),
    Trigger(id: "right+back",     label: "Derecho + Atrás",          group: "Con el botón derecho pulsado", def: "default"),
    Trigger(id: "right+forward",  label: "Derecho + Adelante",       group: "Con el botón derecho pulsado", def: "default"),
    Trigger(id: "right+middle",   label: "Derecho + clic central",   group: "Con el botón derecho pulsado", def: "default"),
    Trigger(id: "middle-hold",    label: "Mantener pulsado (½ s)",   group: "Botón central solo",           def: "none"),
    Trigger(id: "middle-double",  label: "Doble clic",               group: "Botón central solo",           def: "none"),
    Trigger(id: "drag-left",      label: "Arrastrar a la izquierda", group: "Arrastrar con el botón central", def: "ctrl+left"),
    Trigger(id: "drag-right",     label: "Arrastrar a la derecha",   group: "Arrastrar con el botón central", def: "ctrl+right"),
    Trigger(id: "drag-up",        label: "Arrastrar hacia arriba",   group: "Arrastrar con el botón central", def: "ctrl+up"),
    Trigger(id: "drag-down",      label: "Arrastrar hacia abajo",    group: "Arrastrar con el botón central", def: "ctrl+down"),
    Trigger(id: "rdrag-left",     label: "Arrastrar a la izquierda", group: "Arrastrar con el botón derecho", def: "none"),
    Trigger(id: "rdrag-right",    label: "Arrastrar a la derecha",   group: "Arrastrar con el botón derecho", def: "none"),
    Trigger(id: "rdrag-up",       label: "Arrastrar hacia arriba",   group: "Arrastrar con el botón derecho", def: "none"),
    Trigger(id: "rdrag-down",     label: "Arrastrar hacia abajo",    group: "Arrastrar con el botón derecho", def: "none"),
]

struct Preset: Hashable { let label: String; let value: String; let group: String }
func P(_ g: String, _ l: String, _ v: String) -> Preset { Preset(label: l, value: v, group: g) }
let PRESETS: [Preset] = [
    P("General", "Normal (el clic de siempre)", "default"),
    P("General", "No hacer nada", "none"),
    P("Escritorios", "Escritorio de la izquierda", "ctrl+left"),
    P("Escritorios", "Escritorio de la derecha", "ctrl+right"),
    P("Escritorios", "Mission Control", "ctrl+up"),
    P("Escritorios", "Exposé de la app", "ctrl+down"),
    P("Escritorios", "Mostrar escritorio (F11)", "f11"),
    P("Apps y ventanas", "App anterior (⌘Tab rápido)", "cmd+tab"),
    P("Apps y ventanas", "Siguiente ventana de la app (⌘`)", "cmd+`"),
    P("Apps y ventanas", "Pantalla completa", "ctrl+cmd+f"),
    P("Apps y ventanas", "Minimizar ventana", "cmd+m"),
    P("Apps y ventanas", "Ocultar app", "cmd+h"),
    P("Apps y ventanas", "Spotlight", "cmd+space"),
    P("Apps y ventanas", "Bloquear pantalla", "ctrl+cmd+q"),
    P("Pestañas y navegación", "Pestaña anterior", "ctrl+shift+tab"),
    P("Pestañas y navegación", "Pestaña siguiente", "ctrl+tab"),
    P("Pestañas y navegación", "Atrás (⌘[)", "cmd+["),
    P("Pestañas y navegación", "Adelante (⌘])", "cmd+]"),
    P("Pestañas y navegación", "Cerrar pestaña/ventana", "cmd+w"),
    P("Pestañas y navegación", "Nueva pestaña", "cmd+t"),
    P("Pestañas y navegación", "Reabrir pestaña cerrada", "cmd+shift+t"),
    P("Pestañas y navegación", "Recargar", "cmd+r"),
    P("Pestañas y navegación", "Página arriba", "pageup"),
    P("Pestañas y navegación", "Página abajo", "pagedown"),
    P("Edición", "Copiar", "cmd+c"),
    P("Edición", "Pegar", "cmd+v"),
    P("Edición", "Cortar", "cmd+x"),
    P("Edición", "Deshacer", "cmd+z"),
    P("Edición", "Rehacer", "cmd+shift+z"),
    P("Edición", "Seleccionar todo", "cmd+a"),
    P("Edición", "Buscar", "cmd+f"),
    P("Edición", "Guardar", "cmd+s"),
    P("Edición", "Zoom +", "cmd+="),
    P("Edición", "Zoom −", "cmd+-"),
    P("Edición", "Emojis", "ctrl+cmd+space"),
    P("Capturas", "Captura de zona", "cmd+shift+4"),
    P("Capturas", "Captura de pantalla completa", "cmd+shift+3"),
    P("Capturas", "Panel de capturas/grabación", "cmd+shift+5"),
    P("Multimedia", "Subir volumen", "media:volup"),
    P("Multimedia", "Bajar volumen", "media:voldown"),
    P("Multimedia", "Silenciar", "media:mute"),
    P("Multimedia", "Reproducir / pausa", "media:play"),
    P("Multimedia", "Pista siguiente", "media:next"),
    P("Multimedia", "Pista anterior", "media:prev"),
]
let PRESET_GROUPS: [String] = { var s: [String] = []; for p in PRESETS where !s.contains(p.group) { s.append(p.group) }; return s }()

struct Config: Codable, Equatable {
    var step: Int = 120                 // píxeles por cada cambio de escritorio al arrastrar
    var actions: [String: String] = [:]

    func action(_ id: String) -> String {
        actions[id] ?? TRIGGERS.first { $0.id == id }?.def ?? "none"
    }
    static var path: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".config/xiaomi-side-buttons/config.json")
    }
    static func load() -> Config {
        guard let d = try? Data(contentsOf: path), let c = try? JSONDecoder().decode(Config.self, from: d) else { return Config() }
        return c
    }
    func save() {
        let dir = Config.path.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let d = try? enc.encode(self) { try? d.write(to: Config.path, options: .atomic) }
    }
}

// ---- Atajos "ctrl+shift+tab" -> (keycode, flags) ----
let KEYCODES: [String: CGKeyCode] = {
    var m: [String: CGKeyCode] = [
        "a":0,"s":1,"d":2,"f":3,"h":4,"g":5,"z":6,"x":7,"c":8,"v":9,"b":11,"q":12,"w":13,"e":14,"r":15,"y":16,"t":17,
        "1":18,"2":19,"3":20,"4":21,"6":22,"5":23,"=":24,"9":25,"7":26,"-":27,"8":28,"0":29,"]":30,"o":31,"u":32,"[":33,
        "i":34,"p":35,"return":36,"l":37,"j":38,"'":39,"k":40,";":41,"\\":42,",":43,"/":44,"n":45,"m":46,".":47,
        "pageup":116,"pagedown":121,"home":115,"end":119,"forwarddelete":117,"tab":48,"space":49,"`":50,"delete":51,"escape":53,
        "left":123,"right":124,"down":125,"up":126,
        "f1":122,"f2":120,"f3":99,"f4":118,"f5":96,"f6":97,"f7":98,"f8":100,"f9":101,"f10":109,"f11":103,"f12":111,
    ]
    m["esc"] = 53; m["enter"] = 36; m["backspace"] = 51
    return m
}()

func parseCombo(_ s: String) -> (key: CGKeyCode, flags: CGEventFlags)? {
    let parts = s.lowercased().replacingOccurrences(of: " ", with: "").split(separator: "+", omittingEmptySubsequences: false).map(String.init)
    guard let last = parts.last, !last.isEmpty else { return nil }
    // "cmd++" no se admite; el "+" como tecla se escribe "plus" (no soportado): evitamos ambigüedad
    guard let code = KEYCODES[last] else { return nil }
    var flags: CGEventFlags = []
    for m in parts.dropLast() {
        switch m {
        case "cmd", "command":      flags.insert(.maskCommand)
        case "ctrl", "control":     flags.insert(.maskControl)
        case "alt", "opt", "option": flags.insert(.maskAlternate)
        case "shift":               flags.insert(.maskShift)
        default: return nil
        }
    }
    if ["left","right","up","down"].contains(last) { flags.insert(.maskSecondaryFn) }   // las flechas llevan fn
    return (code, flags)
}
