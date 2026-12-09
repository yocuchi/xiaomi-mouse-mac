// GUI de configuración del Mi Silent Mouse. Edita ~/.config/xiaomi-side-buttons/config.json;
// el servicio lo recarga solo. No necesita permisos especiales.
import SwiftUI
import Combine
import ServiceManagement

struct ActionRow: View {
    let trigger: Trigger
    @Binding var value: String
    @State private var custom = false
    @State private var text = ""

    var noDefault: Bool { trigger.id.hasPrefix("drag-") || trigger.id.hasPrefix("rdrag-") || trigger.id == "middle-hold" || trigger.id == "middle-double" }
    var presets: [Preset] { noDefault ? PRESETS.filter { $0.value != "default" } : PRESETS }
    var isPreset: Bool { presets.contains { $0.value == value } }
    var valid: Bool { parseCombo(text) != nil }

    var body: some View {
        HStack {
            Text(trigger.label).frame(width: 190, alignment: .leading)
            Picker("", selection: Binding<String>(
                get: { (custom || !isPreset) ? "__custom" : value },
                set: { v in
                    if v == "__custom" { custom = true; text = isPreset ? "" : value }
                    else { custom = false; value = v }
                })) {
                ForEach(PRESET_GROUPS, id: \.self) { g in
                    Section(g) { ForEach(presets.filter { $0.group == g }, id: \.self) { Text($0.label).tag($0.value) } }
                }
                Divider()
                Text("Atajo personalizado…").tag("__custom")
            }.labelsHidden().frame(width: 230)
            if custom || !isPreset {
                TextField("ej. cmd+shift+t", text: $text)
                    .textFieldStyle(.roundedBorder).frame(width: 150)
                    .foregroundStyle(valid || text.isEmpty ? Color.primary : Color.red)
                    .onChange(of: text) { _, t in if parseCombo(t) != nil { value = t.lowercased().replacingOccurrences(of: " ", with: "") } }
                    .onAppear { if text.isEmpty && !isPreset { text = value } }
            }
        }
    }
}

struct TestZone: View {
    @State private var lines: [String] = []
    @State private var dry = false
    let timer = Timer.publish(every: 0.3, on: .main, in: .common).autoconnect()
    static let flag = "/tmp/xiaomi-test-on", events = "/tmp/xiaomi-events.log"

    func setFlag() { try? (dry ? "dry" : "live").write(toFile: Self.flag, atomically: true, encoding: .utf8) }
    func refresh() {
        let t = (try? String(contentsOfFile: Self.events, encoding: .utf8)) ?? ""
        lines = Array(t.split(separator: "\n").suffix(14).map(String.init))
    }

    var body: some View {
        GroupBox(label: Text("Zona de pruebas").font(.headline)) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Pulsa, arrastra o gira la rueda con el ratón: abajo ves lo que recibe el servicio y qué gesto detecta. Sirve también para ver si el sistema envía el arrastre central.")
                    .font(.footnote).foregroundStyle(.secondary)
                Toggle("Solo mostrar, sin ejecutar las acciones (no cambia de escritorio ni toca el volumen)", isOn: $dry)
                    .onChange(of: dry) { _, _ in setFlag() }
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        if lines.isEmpty { Text("Esperando eventos…").foregroundStyle(.secondary) }
                        ForEach(Array(lines.enumerated()), id: \.offset) { _, l in
                            Text(l.replacingOccurrences(of: "\t", with: "  ")).font(.system(.caption, design: .monospaced))
                                .foregroundStyle(l.contains("gesto") || l.contains("lateral") ? Color.green : Color.primary)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(6)
                }
                .frame(height: 190).background(Color.black.opacity(0.06)).cornerRadius(6)
                Button("Limpiar") { try? "".write(toFile: Self.events, atomically: true, encoding: .utf8); lines = [] }
            }.padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear { setFlag(); refresh() }
        .onDisappear { try? FileManager.default.removeItem(atPath: Self.flag) }
        .onReceive(timer) { _ in refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in try? FileManager.default.removeItem(atPath: Self.flag) }
    }
}

struct ContentView: View {
    @State private var cfg = Config.load()
    @State private var status = ""
    let timer = Timer.publish(every: 2, on: .main, in: .common).autoconnect()

    func binding(_ id: String) -> Binding<String> {
        Binding(get: { cfg.action(id) }, set: { cfg.actions[id] = $0 })
    }
    var groups: [String] { var seen: [String] = []; for t in TRIGGERS where !seen.contains(t.group) { seen.append(t.group) }; return seen }

    func refreshStatus() {
        let log = (try? String(contentsOfFile: "/tmp/xiaomi-side-buttons.log", encoding: .utf8)) ?? ""
        let lines = log.split(separator: "\n").map(String.init)
        let hid = lines.last { $0.contains("botones laterales OK") || $0.contains("HID open=") }
        let tap = lines.last { $0.contains("botón central OK") || $0.contains("sin tap") }
        let hidOK = hid?.contains("OK") == true, tapOK = tap?.contains("OK") == true
        if hidOK && tapOK { status = "✅ Servicio funcionando" }
        else if lines.isEmpty { status = "⚠️ El servicio no ha escrito nada (¿parado?)" }
        else { status = "⚠️ Faltan permisos: " + [hidOK ? nil : "Monitorización de entrada", tapOK ? nil : "Accesibilidad"].compactMap { $0 }.joined(separator: " y ") }
    }
    func sh(_ args: [String]) { let p = Process(); p.executableURL = URL(fileURLWithPath: args[0]); p.arguments = Array(args.dropFirst()); try? p.run() }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Mi Silent Mouse").font(.title2.bold())
                HStack {
                    Text(status).font(.callout)
                    Spacer()
                    Button("Accesibilidad…") { sh(["/usr/bin/open", "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"]) }
                    Button("Monitorización…") { sh(["/usr/bin/open", "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"]) }
                    Button("Reiniciar servicio") { sh(["/bin/launchctl", "kickstart", "-k", "gui/\(getuid())/com.local.xiaomi-side-buttons"]) }
                }
                TestZone()
                ForEach(groups, id: \.self) { g in
                    GroupBox(label: Text(g).font(.headline)) {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(TRIGGERS.filter { $0.group == g }) { t in ActionRow(trigger: t, value: binding(t.id)) }
                            if g == "Arrastrar con el botón central" {
                                HStack {
                                    Text("Distancia por cambio").frame(width: 190, alignment: .leading)
                                    Slider(value: Binding(get: { Double(cfg.step) }, set: { cfg.step = Int($0) }), in: 40...300, step: 10).frame(width: 230)
                                    Text("\(cfg.step) px").monospacedDigit()
                                }
                            }
                        }.padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                Text("Los cambios se guardan y se aplican al instante. Los atajos se escriben como ctrl+shift+tab, cmd+w, alt+left… Con «Central + …» el clic central se envía al soltar el botón.")
                    .font(.footnote).foregroundStyle(.secondary)
            }.padding(20)
        }
        .frame(minWidth: 680, minHeight: 640)
        .onChange(of: cfg) { _, c in c.save() }
        .onReceive(timer) { _ in refreshStatus() }
        .onAppear { refreshStatus() }
    }
}

struct MenuContent: View {
    @Environment(\.openWindow) var openWindow
    @State private var login = SMAppService.mainApp.status == .enabled
    var body: some View {
        Button("Configurar botones…") { openWindow(id: "cfg"); NSApp.activate(ignoringOtherApps: true) }
        Toggle("Abrir al iniciar sesión", isOn: Binding(get: { login }, set: { on in
            do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } } catch {}
            login = SMAppService.mainApp.status == .enabled
        }))
        Button("Reiniciar servicio") {
            let p = Process(); p.executableURL = URL(fileURLWithPath: "/bin/launchctl")
            p.arguments = ["kickstart", "-k", "gui/\(getuid())/com.local.xiaomi-side-buttons"]; try? p.run()
        }
        Divider()
        Button("Salir") { NSApp.terminate(nil) }
    }
}

@main struct XiaomiMouseApp: App {
    var body: some Scene {
        MenuBarExtra("Ratón Xiaomi", systemImage: "computermouse") { MenuContent() }
        Window("Ratón Xiaomi", id: "cfg") { ContentView() }
    }
}
