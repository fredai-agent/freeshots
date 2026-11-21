import FreeshotsCore
import Carbon.HIToolbox
import Observation
import SwiftUI

struct ShortcutBinding: Codable, Equatable, Hashable {
    var keyCode: UInt32
    var modifiers: UInt32

    var label: String {
        var parts: [String] = []
        if modifiers & UInt32(cmdKey) != 0 { parts.append("⌘") }
        if modifiers & UInt32(optionKey) != 0 { parts.append("⌥") }
        if modifiers & UInt32(controlKey) != 0 { parts.append("⌃") }
        if modifiers & UInt32(shiftKey) != 0 { parts.append("⇧") }
        parts.append(Self.keyLabels[keyCode] ?? "Key \(keyCode)")
        return parts.joined()
    }

    static let defaults: [CaptureAction: ShortcutBinding] = [
        .captureArea: .init(keyCode: UInt32(kVK_ANSI_1), modifiers: UInt32(cmdKey | optionKey | controlKey)),
        .captureWindow: .init(keyCode: UInt32(kVK_ANSI_2), modifiers: UInt32(cmdKey | optionKey | controlKey)),
        .captureDisplay: .init(keyCode: UInt32(kVK_ANSI_3), modifiers: UInt32(cmdKey | optionKey | controlKey)),
        .recaptureArea: .init(keyCode: UInt32(kVK_ANSI_4), modifiers: UInt32(cmdKey | optionKey | controlKey)),
        .recaptureWindow: .init(keyCode: UInt32(kVK_ANSI_5), modifiers: UInt32(cmdKey | optionKey | controlKey)),
        .recaptureScreen: .init(keyCode: UInt32(kVK_ANSI_6), modifiers: UInt32(cmdKey | optionKey | controlKey)),
    ]

    var keyboardShortcut: KeyboardShortcut? {
        guard let label = Self.keyLabels[keyCode] else { return nil }
        let character = label == "Space" ? Character(" ") : label.lowercased().first!
        var flags: SwiftUI.EventModifiers = []
        if modifiers & UInt32(cmdKey) != 0 { flags.insert(.command) }
        if modifiers & UInt32(optionKey) != 0 { flags.insert(.option) }
        if modifiers & UInt32(controlKey) != 0 { flags.insert(.control) }
        if modifiers & UInt32(shiftKey) != 0 { flags.insert(.shift) }
        return KeyboardShortcut(KeyEquivalent(character),modifiers:flags)
    }

    private static let keyLabels: [UInt32: String] = [
        UInt32(kVK_ANSI_1): "1", UInt32(kVK_ANSI_2): "2", UInt32(kVK_ANSI_3): "3",
        UInt32(kVK_ANSI_4): "4", UInt32(kVK_ANSI_5): "5", UInt32(kVK_ANSI_6): "6",
        UInt32(kVK_ANSI_7): "7", UInt32(kVK_ANSI_8): "8", UInt32(kVK_ANSI_9): "9",
        UInt32(kVK_ANSI_A): "A", UInt32(kVK_ANSI_B): "B", UInt32(kVK_ANSI_C): "C",
        UInt32(kVK_ANSI_D): "D", UInt32(kVK_ANSI_E): "E", UInt32(kVK_ANSI_F): "F",
        UInt32(kVK_ANSI_G): "G", UInt32(kVK_ANSI_H): "H", UInt32(kVK_ANSI_I): "I",
        UInt32(kVK_ANSI_J): "J", UInt32(kVK_ANSI_K): "K", UInt32(kVK_ANSI_L): "L",
        UInt32(kVK_ANSI_M): "M", UInt32(kVK_ANSI_N): "N", UInt32(kVK_ANSI_O): "O",
        UInt32(kVK_ANSI_P): "P", UInt32(kVK_ANSI_Q): "Q", UInt32(kVK_ANSI_R): "R",
        UInt32(kVK_ANSI_S): "S", UInt32(kVK_ANSI_T): "T", UInt32(kVK_ANSI_U): "U",
        UInt32(kVK_ANSI_V): "V", UInt32(kVK_ANSI_W): "W", UInt32(kVK_ANSI_X): "X",
        UInt32(kVK_ANSI_Y): "Y", UInt32(kVK_ANSI_Z): "Z",
        UInt32(kVK_Space): "Space",
    ]
}

struct ShortcutSlot: Codable, Equatable { var binding: ShortcutBinding? }

@MainActor protocol ShortcutRegistering {
    func register(_ binding:ShortcutBinding,for action:CaptureAction) throws
    func unregister(_ action:CaptureAction)
}

@MainActor @Observable
final class ShortcutConfiguration {
    private(set) var bindings: [CaptureAction:ShortcutSlot] = [:]
    private(set) var errors: [CaptureAction:String] = [:]
    private let defaults: UserDefaults
    private let registrar: any ShortcutRegistering
    private let key = "captureActionShortcuts.v1"
    init(defaults:UserDefaults,registrar:any ShortcutRegistering) { self.defaults = defaults; self.registrar = registrar }

    func loadAndRegister() {
        errors.removeAll()
        let saved = defaults.data(forKey:key).flatMap { try? JSONDecoder().decode([String:ShortcutSlot].self,from:$0) }
        let migrating = saved == nil
        let legacy = defaults.data(forKey:"captureShortcuts").flatMap { try? JSONDecoder().decode([String:ShortcutBinding].self,from:$0) } ?? [:]
        var desired: [CaptureAction:ShortcutSlot] = [:]
        for action in CaptureAction.allCases {
            if let saved { desired[action] = saved[action.storageKey] ?? ShortcutSlot(binding:nil) }
            else if !action.isRecapture { desired[action] = ShortcutSlot(binding:legacy[action.storageKey] ?? ShortcutBinding.defaults[action]) }
            else {
                let proposed = ShortcutBinding.defaults[action]!
                if desired.values.contains(where: { $0.binding == proposed }) {
                    desired[action] = ShortcutSlot(binding:nil)
                    errors[action] = "Default shortcut already in use. Choose another combination."
                } else { desired[action] = ShortcutSlot(binding:proposed) }
            }
        }
        var occupied: Set<ShortcutBinding> = []
        for action in CaptureAction.allCases {
            guard let binding = desired[action]?.binding else { continue }
            do {
                guard !occupied.contains(binding) else { throw CocoaError(.featureUnsupported) }
                try registrar.register(binding,for:action)
                occupied.insert(binding)
            } catch {
                errors[action] = "Shortcut already in use. Choose another combination."
                if migrating && action.isRecapture { desired[action] = ShortcutSlot(binding:nil) }
            }
        }
        bindings = desired
        if migrating { persist() }
    }
    func set(_ binding:ShortcutBinding?,for action:CaptureAction) {
        errors[action] = nil
        if let binding, bindings.contains(where: { $0.key != action && $0.value.binding == binding }) {
            errors[action] = "Shortcut already in use by another capture action."; return
        }
        let previous = bindings[action]?.binding
        registrar.unregister(action)
        if let binding {
            do { try registrar.register(binding,for:action) }
            catch {
                errors[action] = "Shortcut already in use. Choose a different key combination."
                if let previous {
                    do { try registrar.register(previous,for:action) }
                    catch { errors[action] = "Unable to restore the previous shortcut. Choose another combination." }
                }
                return
            }
        }
        bindings[action] = ShortcutSlot(binding:binding)
        persist()
    }
    func restoreDefaults() {
        let previous = bindings
        errors.removeAll()
        for action in CaptureAction.allCases { registrar.unregister(action) }
        var failure: CaptureAction?
        for action in CaptureAction.allCases {
            do { try registrar.register(ShortcutBinding.defaults[action]!,for:action) }
            catch { failure = action; break }
        }
        if let failure {
            errors[failure] = "Default shortcut already in use. Choose another combination."
            for action in CaptureAction.allCases { registrar.unregister(action) }
            for action in CaptureAction.allCases {
                guard let binding = previous[action]?.binding else { continue }
                do { try registrar.register(binding,for:action) }
                catch { errors[action] = "Unable to restore the previous shortcut. Choose another combination." }
            }
            return
        }
        bindings = Dictionary(uniqueKeysWithValues:CaptureAction.allCases.map { ($0,ShortcutSlot(binding:ShortcutBinding.defaults[$0])) })
        persist()
    }
    private func persist() {
        let payload = Dictionary(uniqueKeysWithValues:bindings.map { ($0.key.storageKey,$0.value) })
        if let data = try? JSONEncoder().encode(payload) { defaults.set(data,forKey:key) }
    }
}
