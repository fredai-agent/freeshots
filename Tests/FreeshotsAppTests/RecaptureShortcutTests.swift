import Foundation
import Testing
import FreeshotsCore
@testable import Freeshots

@MainActor private final class RegistrarStub: ShortcutRegistering {
    var active: [CaptureAction:ShortcutBinding] = [:]
    var forbidden: Set<UInt32> = []
    var attempted: [CaptureAction] = []
    func register(_ binding:ShortcutBinding, for action:CaptureAction) throws {
        attempted.append(action)
        if forbidden.contains(binding.keyCode) { throw CocoaError(.featureUnsupported) }
        active[action] = binding
    }
    func unregister(_ action:CaptureAction) { active[action] = nil }
}
@MainActor private func shortcutDefaults() -> UserDefaults { UserDefaults(suiteName:"Freeshots-shortcuts-test-\(UUID())")! }

@MainActor @Test func migrationPreservesLegacyBindings() throws {
    let defaults = shortcutDefaults(), registrar = RegistrarStub()
    let legacy = ["area":ShortcutBinding.defaults[.recaptureArea]!,"window":ShortcutBinding.defaults[.recaptureWindow]!,"display":ShortcutBinding.defaults[.recaptureScreen]!]
    let bytes = try JSONEncoder().encode(legacy)
    defaults.set(bytes,forKey:"captureShortcuts")
    let config = ShortcutConfiguration(defaults:defaults,registrar:registrar)
    config.loadAndRegister()
    #expect(config.bindings[.captureArea]?.binding == legacy["area"])
    #expect(config.bindings[.recaptureArea]?.binding == nil)
    #expect(config.bindings[.recaptureWindow]?.binding == nil)
    #expect(config.bindings[.recaptureScreen]?.binding == nil)
    #expect(defaults.data(forKey:"captureShortcuts") == bytes)
}

@MainActor @Test func unassignedSurvivesRestart() {
    let defaults = shortcutDefaults(), registrar = RegistrarStub()
    registrar.forbidden = [ShortcutBinding.defaults[.recaptureArea]!.keyCode]
    let config = ShortcutConfiguration(defaults:defaults,registrar:registrar)
    config.loadAndRegister()
    #expect(config.bindings[.recaptureArea]?.binding == nil)
    let fresh = RegistrarStub()
    let restarted = ShortcutConfiguration(defaults:defaults,registrar:fresh)
    restarted.loadAndRegister()
    #expect(restarted.bindings[.recaptureArea]?.binding == nil)
    #expect(!fresh.attempted.contains(.recaptureArea))
}

@MainActor @Test func shortcutAssignmentPreservesPreviousOnConflict() {
    let defaults = shortcutDefaults(), registrar = RegistrarStub()
    let config = ShortcutConfiguration(defaults:defaults,registrar:registrar)
    config.loadAndRegister()
    let before = config.bindings[.captureArea]
    config.set(ShortcutBinding.defaults[.recaptureWindow],for:.captureArea)
    #expect(config.bindings[.captureArea] == before)
    #expect(config.errors[.captureArea] != nil)
    registrar.forbidden = [99]
    config.set(.init(keyCode:99,modifiers:256),for:.captureArea)
    #expect(config.bindings[.captureArea] == before)
}

@MainActor @Test func defaultsCommitAtomically() {
    let defaults = shortcutDefaults(), registrar = RegistrarStub()
    let config = ShortcutConfiguration(defaults:defaults,registrar:registrar)
    config.loadAndRegister()
    for (index,action) in CaptureAction.allCases.enumerated() { config.set(.init(keyCode:UInt32(80+index),modifiers:256),for:action) }
    let before = config.bindings, bytes = defaults.data(forKey:"captureActionShortcuts.v1")
    registrar.forbidden = [ShortcutBinding.defaults[.recaptureWindow]!.keyCode]
    config.restoreDefaults()
    #expect(config.bindings == before)
    #expect(defaults.data(forKey:"captureActionShortcuts.v1") == bytes)
    #expect(registrar.active == before.compactMapValues(\.binding))
}

@MainActor @Test func rollbackFailureIsVisible() {
    let defaults = shortcutDefaults(), registrar = RegistrarStub()
    let config = ShortcutConfiguration(defaults:defaults,registrar:registrar)
    config.loadAndRegister()
    config.set(.init(keyCode:99,modifiers:256),for:.captureArea)
    let before = config.bindings
    registrar.forbidden = [99,ShortcutBinding.defaults[.recaptureArea]!.keyCode]
    config.restoreDefaults()
    #expect(config.bindings == before)
    #expect(config.errors[.captureArea] != nil && config.errors[.recaptureArea] != nil)
}

@MainActor @Test func oneKeypressDispatchesOnce() {
    let registrar = RegistrarStub()
    let config = ShortcutConfiguration(defaults:shortcutDefaults(),registrar:registrar)
    let center = HotkeyCenter(configuration:config)
    var dispatched: [CaptureAction] = []
    center.onAction = { dispatched.append($0) }
    center.set(.init(keyCode:99,modifiers:256),for:.recaptureWindow)
    registrar.forbidden = [ShortcutBinding.defaults[.recaptureWindow]!.keyCode]
    center.restoreDefaults()
    // A failed reset must not disable the previous successfully restored registration.
    center.fire(CaptureAction.recaptureWindow.identifier)
    #expect(dispatched == [.recaptureWindow])
}
