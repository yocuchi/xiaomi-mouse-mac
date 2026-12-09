// Servicio del Mi Silent Mouse (se ejecuta con launchd: com.local.xiaomi-side-buttons).
//  - Reinyecta los botones laterales (bits 0x08 y 0x10 del informe HID 3, que el
//    descriptor no declara) como botones 4/5, o ejecuta la acción configurada.
//  - Combinaciones: ⌘ + lateral, botón central + lateral.
//  - Arrastrar con el botón central: izquierda/derecha/arriba/abajo.
// La configuración está en ~/.config/xiaomi-side-buttons/config.json (la edita la GUI)
// y se recarga sola. Necesita Accesibilidad y Monitorización de entrada; si faltan,
// reintenta cada 3 s.
import Foundation
import IOKit.hid
import CoreGraphics
import ApplicationServices
import AppKit

let VID = 10007, PID = 20500
let MAGIC: Int64 = 0x58494D49          // marca de los eventos reinyectados por nosotros
let CLICK_SLACK: CGFloat = 8
let VERT_DISTANCE: CGFloat = 140

func log(_ s: String) { FileHandle.standardError.write((s + "\n").data(using: .utf8)!) }

// ---------- Zona de pruebas: la GUI crea TEST_FLAG y lee EVENTS_LOG ----------
let TEST_FLAG = "/tmp/xiaomi-test-on", EVENTS_LOG = "/tmp/xiaomi-events.log"
var testMode = false, dryRun = false
func updateTestMode() {
    let on = FileManager.default.fileExists(atPath: TEST_FLAG)
    if on && !testMode { try? "".write(toFile: EVENTS_LOG, atomically: true, encoding: .utf8) }
    testMode = on
    dryRun = on && ((try? String(contentsOfFile: TEST_FLAG, encoding: .utf8)) ?? "").hasPrefix("dry")
}
let tsFmt: DateFormatter = { let f = DateFormatter(); f.dateFormat = "HH:mm:ss.SSS"; return f }()
func emit(_ s: String) {
    guard testMode, let h = FileHandle(forWritingAtPath: EVENTS_LOG) else { return }
    h.seekToEndOfFile()
    h.write((tsFmt.string(from: Date()) + "\t" + s + "\n").data(using: .utf8)!)
    h.closeFile()
}
func fire(_ gesture: String, _ act: String) {
    emit("gesto \(gesture) → \(act == "default" ? "comportamiento normal" : act == "none" ? "nada" : act)")
    if isActive(act) { postKey(act) }
}

// ---------- Configuración (recarga en caliente) ----------
var cfg = Config.load()
var cfgStamp: Date? = nil
func reloadIfChanged() {
    let m = (try? FileManager.default.attributesOfItem(atPath: Config.path.path))?[.modificationDate] as? Date
    if m != cfgStamp {
        cfgStamp = m
        cfg = Config.load()
        log("xiaomi-side-buttons: configuración cargada")
    }
}
func isActive(_ a: String) -> Bool { a != "none" && a != "default" }
var middleIntercept: Bool {
    ["middle+back","middle+forward","middle+left","middle+right","middle+scrollup","middle+scrolldown"].contains { cfg.action($0) != "default" }
        || isActive(cfg.action("middle-hold")) || isActive(cfg.action("middle-double"))
}
var rightIntercept: Bool {
    ["right+back","right+forward","right+middle"].contains { cfg.action($0) != "default" }
        || ["rdrag-left","rdrag-right","rdrag-up","rdrag-down"].contains { isActive(cfg.action($0)) }
}
var dragIntercept: Bool { ["drag-left","drag-right","drag-up","drag-down"].contains { isActive(cfg.action($0)) } }

// ---------- Eventos ----------
let MEDIA: [String: Int] = ["volup": 0, "voldown": 1, "mute": 7, "play": 16, "next": 17, "prev": 18]
func postMedia(_ name: String) {
    guard let code = MEDIA[name] else { return }
    for down in [true, false] {
        let flags: UInt = down ? 0xa00 : 0xb00
        let d1 = (code << 16) | (down ? 0xa00 : 0xb00)
        NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: NSEvent.ModifierFlags(rawValue: flags), timestamp: 0,
                           windowNumber: 0, context: nil, subtype: 8, data1: d1, data2: -1)?.cgEvent?.post(tap: .cghidEventTap)
    }
}

func postKey(_ combo: String) {
    if dryRun { return }          // zona de pruebas en modo "solo mostrar"
    if combo.hasPrefix("media:") { postMedia(String(combo.dropFirst(6))); return }
    guard let (code, flags) = parseCombo(combo) else { log("atajo no válido: \(combo)"); return }
    for down in [true, false] {
        guard let e = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down) else { continue }
        e.flags = flags
        e.post(tap: .cghidEventTap)
    }
}

func postOther(_ down: Bool, _ button: Int64, magic: Bool = false, at p: CGPoint? = nil) {
    let loc = p ?? CGEvent(source: nil)?.location ?? .zero
    let type: CGEventType = down ? .otherMouseDown : .otherMouseUp
    guard let e = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: loc, mouseButton: .center) else { return }
    e.setIntegerValueField(.mouseEventButtonNumber, value: button)
    e.setIntegerValueField(.mouseEventClickState, value: 1)
    if magic { e.setIntegerValueField(.eventSourceUserData, value: MAGIC) }
    e.post(tap: .cghidEventTap)
}

// ---------- Botones laterales (HID) ----------
let sideMap: [(mask: UInt8, button: Int64, name: String)] = [(0x08, 3, "back"), (0x10, 4, "forward")]
var sideState: UInt8 = 0
var sideMode: [Int64: String] = [:]      // acción con la que se pulsó cada botón
var middleDown = false, middleChord = false
var rightDown = false, rightChord = false, rightDragging = false, rightSwallowed = false, rVertDone = false
var rightStart = CGPoint.zero
var rAnchorX: CGFloat = 0
var rLastDir = 0, mLastDir = 0, lastScroll = Date.distantPast
var rightMiddleMode: String? = nil

extension String { func leading(_ n: Int) -> String { String(repeating: "0", count: max(0, n - count)) + self } }
let hidCB: IOHIDReportCallback = { _, _, _, _, id, report, len in
    guard id == 3, len >= 2 else { return }
    let now = report[1]
    if now != sideState { emit("HID crudo: botones = 0b" + String(now, radix: 2).leading(8) + "  (bit0 izq, bit1 der, bit2 central, bit3 atrás, bit4 adelante)") }
    for (mask, button, name) in sideMap {
        let was = sideState & mask != 0, isDown = now & mask != 0
        guard was != isDown else { continue }
        if isDown {
            var trigger = name
            if middleDown { trigger = "middle+" + name; middleChord = true }
            else if rightDown { trigger = "right+" + name; rightChord = true }
            else if CGEventSource.flagsState(.combinedSessionState).contains(.maskCommand) { trigger = "cmd+" + name }
            let act = cfg.action(trigger)
            sideMode[button] = act
            emit("lateral \(name) pulsado, gesto \(trigger) → \(act == "default" ? "comportamiento normal" : act == "none" ? "nada" : act)")
            if act == "default" { postOther(true, button) }
            else if act != "none" { postKey(act) }
        } else {
            if sideMode[button] == "default" { postOther(false, button) }
            sideMode[button] = nil
        }
    }
    sideState = now
}

func replayRight(at p: CGPoint) {
    for type in [CGEventType.rightMouseDown, .rightMouseUp, .rightMouseDragged, .scrollWheel] {
        guard let e = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: p, mouseButton: .right) else { continue }
        e.setIntegerValueField(.eventSourceUserData, value: MAGIC)
        e.post(tap: .cghidEventTap)
    }
}

// ---------- Tap: botón central (clic, doble, mantener, combos y arrastre) ----------
var middleDragging = false, vertDone = false, middleSwallowed = false
var middleStart = CGPoint.zero
var anchorX: CGFloat = 0
var lastMiddleClick = Date.distantPast
var holdWork: DispatchWorkItem?
var clickMode: [String: String] = [:]      // clic izquierdo/derecho pulsado con el central
var tapPort: CFMachPort?

func middleMove(_ p: CGPoint) {
    if !middleDragging {
        if hypot(p.x - middleStart.x, p.y - middleStart.y) < CLICK_SLACK { return }
        middleDragging = true; holdWork?.cancel()
        emit("arrastre central detectado")
    }
    let step = CGFloat(max(30, cfg.step))
    let dx = p.x - anchorX
    if abs(dx) >= step {
        let dir = dx > 0 ? 1 : -1
        if dir != mLastDir {                 // un cambio por gesto; otro solo si inviertes el sentido
            fire(dir > 0 ? "drag-right" : "drag-left", cfg.action(dir > 0 ? "drag-right" : "drag-left"))
            mLastDir = dir
        }
        anchorX = p.x
    }
    let dy = p.y - middleStart.y
    if !vertDone, abs(dy) >= VERT_DISTANCE, abs(p.x - middleStart.x) < VERT_DISTANCE {
        fire(dy < 0 ? "drag-up" : "drag-down", cfg.action(dy < 0 ? "drag-up" : "drag-down"))
        vertDone = true
    }
}

var lastRawDrag = Date.distantPast
let TYPE_NAMES: [CGEventType: String] = [.otherMouseDown: "central/otro pulsado", .otherMouseUp: "central/otro soltado", .otherMouseDragged: "arrastre con central/otro",
    .leftMouseDown: "izquierdo pulsado", .leftMouseUp: "izquierdo soltado", .rightMouseDown: "derecho pulsado", .rightMouseUp: "derecho soltado",
    .rightMouseDragged: "arrastre con derecho", .scrollWheel: "rueda", .mouseMoved: "movimiento"]
func rawLog(_ type: CGEventType, _ e: CGEvent) {
    if type == .mouseMoved && !middleDown { return }
    if type == .otherMouseDragged || type == .rightMouseDragged || type == .mouseMoved {
        guard Date().timeIntervalSince(lastRawDrag) > 0.25 else { return }
        lastRawDrag = Date()
    }
    let btn = e.getIntegerValueField(.mouseEventButtonNumber)
    var extra = ""
    if type == .scrollWheel { extra = " (valor \(e.getIntegerValueField(.scrollWheelEventDeltaAxis1)))" }
    emit("evento: \(TYPE_NAMES[type] ?? "\(type.rawValue)") [botón \(btn)]\(extra)")
}

let tapCB: CGEventTapCallBack = { _, type, event, _ in
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        if let p = tapPort { CGEvent.tapEnable(tap: p, enable: true) }
        return Unmanaged.passUnretained(event)
    }
    let pass = Unmanaged.passUnretained(event)
    if event.getIntegerValueField(.eventSourceUserData) == MAGIC { return pass }
    let p = event.location
    if testMode { rawLog(type, event) }
    switch type {
    case .rightMouseDown where !middleDown:
        rightDown = true; rightChord = false; rightDragging = false; rVertDone = false; rLastDir = 0
        rightSwallowed = rightIntercept
        rightStart = p; rAnchorX = p.x
        return rightSwallowed ? nil : pass
    case .rightMouseDragged:
        guard rightDown, rightSwallowed else { return pass }
        if !rightDragging {
            if hypot(p.x - rightStart.x, p.y - rightStart.y) < CLICK_SLACK { return nil }
            rightDragging = true
        }
        let step = CGFloat(max(30, cfg.step))
        let dx = p.x - rAnchorX
        if abs(dx) >= step {
            let dir = dx > 0 ? 1 : -1
            if dir != rLastDir {
                fire(dir > 0 ? "rdrag-right" : "rdrag-left", cfg.action(dir > 0 ? "rdrag-right" : "rdrag-left"))
                rLastDir = dir
            }
            rAnchorX = p.x
        }
        let dy = p.y - rightStart.y
        if !rVertDone, abs(dy) >= VERT_DISTANCE, abs(p.x - rightStart.x) < VERT_DISTANCE {
            fire(dy < 0 ? "rdrag-up" : "rdrag-down", cfg.action(dy < 0 ? "rdrag-up" : "rdrag-down"))
            rVertDone = true
        }
        return nil
    case .scrollWheel:
        guard middleDown else { return pass }
        let d = event.getIntegerValueField(.scrollWheelEventDeltaAxis1)
        guard d != 0 else { return pass }
        let act = cfg.action(d > 0 ? "middle+scrollup" : "middle+scrolldown")
        if act == "default" { return pass }
        middleChord = true; holdWork?.cancel()
        if act != "none", Date().timeIntervalSince(lastScroll) > 0.18 { lastScroll = Date(); fire(d > 0 ? "middle+scrollup" : "middle+scrolldown", act) }
        return nil
    case .leftMouseDown, .rightMouseDown:
        guard middleDown else { return pass }
        let name = type == .leftMouseDown ? "left" : "right"
        let act = cfg.action("middle+" + name)
        middleChord = true; holdWork?.cancel()
        clickMode[name] = act
        if act == "default" { return pass }
        fire("middle+" + name, act)
        return nil
    case .leftMouseUp, .rightMouseUp:
        let name = type == .leftMouseUp ? "left" : "right"
        guard let act = clickMode[name] else {
            guard type == .rightMouseUp, rightDown else { return pass }
            rightDown = false
            let sw = rightSwallowed
            if sw && !rightChord && !rightDragging { replayRight(at: rightStart) }
            rightDragging = false
            return sw ? nil : pass
        }
        clickMode[name] = nil
        return act == "default" ? pass : nil
    default: break
    }
    // En los arrastres el número de botón puede no venir informado: nos fiamos del estado del central.
    guard type == .otherMouseDragged || type == .mouseMoved || event.getIntegerValueField(.mouseEventButtonNumber) == 2 else { return pass }
    switch type {
    case .otherMouseDown where rightDown:
        let act = cfg.action("right+middle")
        if act == "default" { fallthrough }
        rightChord = true; rightMiddleMode = act
        fire("right+middle", act)
        return nil
    case .otherMouseDown:
        middleDown = true; middleChord = false; middleDragging = false; vertDone = false; mLastDir = 0
        middleSwallowed = middleIntercept || dragIntercept
        middleStart = p; anchorX = p.x
        holdWork?.cancel()
        if middleSwallowed, isActive(cfg.action("middle-hold")) {
            let w = DispatchWorkItem {
                if middleDown && !middleDragging && !middleChord {
                    middleChord = true
                    fire("middle-hold", cfg.action("middle-hold"))
                }
            }
            holdWork = w
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: w)
        }
        return middleSwallowed ? nil : pass
    case .otherMouseDragged:
        if rightMiddleMode != nil { return nil }
        guard middleSwallowed else { return pass }
        middleMove(p)
        return nil
    case .otherMouseUp:
        if rightMiddleMode != nil { rightMiddleMode = nil; return nil }
        middleDown = false; holdWork?.cancel()
        let swallowed = middleSwallowed
        middleSwallowed = false
        if swallowed && !middleChord && !middleDragging {
            let dbl = cfg.action("middle-double")
            if isActive(dbl), Date().timeIntervalSince(lastMiddleClick) < 0.35 {
                lastMiddleClick = .distantPast
                fire("middle-double", dbl)                    // doble clic: acción en vez del segundo clic
            } else {
                lastMiddleClick = Date()
                postOther(true, 2, magic: true, at: middleStart)   // clic normal: se reproduce al soltar
                postOther(false, 2, magic: true, at: middleStart)
            }
        }
        middleDragging = false
        return swallowed ? nil : pass
    case .mouseMoved:
        // Plan B: si el sistema no emite "arrastre" con el central, usamos el movimiento normal.
        if middleDown, middleSwallowed, rightMiddleMode == nil { middleMove(p) }
        return pass
    default:
        return pass
    }
}

// ---------- Arranque con reintentos ----------
var hidManager: IOHIDManager?
var hidOK = false, tapOK = false

func setupHID() {
    let mgr = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
    IOHIDManagerSetDeviceMatching(mgr, [kIOHIDVendorIDKey: VID, kIOHIDProductIDKey: PID] as CFDictionary)
    IOHIDManagerRegisterInputReportCallback(mgr, hidCB, nil)
    IOHIDManagerScheduleWithRunLoop(mgr, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
    let r = IOHIDManagerOpen(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
    if r == kIOReturnSuccess {
        hidManager = mgr; hidOK = true
        log("xiaomi-side-buttons: botones laterales OK")
    } else {
        IOHIDManagerUnscheduleFromRunLoop(mgr, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        log("xiaomi-side-buttons: HID open=\(r) (falta Monitorización de entrada); reintento")
    }
}

func setupTap() {
    let types: [CGEventType] = [.otherMouseDown, .otherMouseUp, .otherMouseDragged, .leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp, .rightMouseDragged, .scrollWheel, .mouseMoved]
    let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
    guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                       eventsOfInterest: mask, callback: tapCB, userInfo: nil) else {
        log("xiaomi-side-buttons: sin tap (falta Accesibilidad / Monitorización de entrada); reintento")
        return
    }
    tapPort = port
    CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0), .commonModes)
    CGEvent.tapEnable(tap: port, enable: true)
    tapOK = true
    log("xiaomi-side-buttons: arrastre y botón central OK")
}

log("xiaomi-side-buttons: accesibilidad=\(AXIsProcessTrusted())")
reloadIfChanged()
setupHID(); setupTap()
Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { _ in
    if !hidOK { setupHID() }
    if !tapOK { setupTap() }
}
Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in reloadIfChanged() }
Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { _ in updateTestMode() }
CFRunLoopRun()
