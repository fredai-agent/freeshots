import Carbon.HIToolbox
import Observation
import SwiftUI
import FreeshotsCore

@MainActor
final class CarbonShortcutRegistrar: ShortcutRegistering {
    private var references: [CaptureAction:EventHotKeyRef] = [:]
    func register(_ binding:ShortcutBinding, for action:CaptureAction) throws {
        var reference: EventHotKeyRef?
        let id = EventHotKeyID(signature:OSType(0x46524545),id:action.identifier)
        let status = RegisterEventHotKey(binding.keyCode,binding.modifiers,id,GetApplicationEventTarget(),0,&reference)
        guard status == noErr, let reference else { throw NSError(domain:NSOSStatusErrorDomain,code:Int(status)) }
        references[action] = reference
    }
    func unregister(_ action:CaptureAction) {
        if let reference = references.removeValue(forKey:action) { UnregisterEventHotKey(reference) }
    }
}
@MainActor private final class PreviewShortcutRegistrar: ShortcutRegistering {
    func register(_ binding:ShortcutBinding,for action:CaptureAction) throws {}
    func unregister(_ action:CaptureAction) {}
}

@MainActor @Observable
final class HotkeyCenter {
    static let shared = HotkeyCenter()
    let configuration: ShortcutConfiguration
    var bindings: [CaptureAction:ShortcutSlot] { configuration.bindings }
    var errors: [CaptureAction:String] { configuration.errors }
    var onAction: (@MainActor (CaptureAction) -> Void)?
    @ObservationIgnored private var handler: EventHandlerRef?
    private convenience init() {
        let preview = ProcessInfo.processInfo.environment["FREESHOTS_PREVIEW_EDITOR"] == "1"
        let preferences = preview ? UserDefaults(suiteName:"Freeshots-preview-shortcuts-\(UUID())")! : UserDefaults.standard
        let livePreview = preview && ProcessInfo.processInfo.environment["FREESHOTS_PREVIEW_REGISTER_HOTKEYS"] == "1"
        if livePreview {
            let slots = Dictionary(uniqueKeysWithValues:CaptureAction.allCases.map { action in
                var binding = ShortcutBinding.defaults[action]!
                binding.modifiers |= UInt32(shiftKey)
                return (action.storageKey,ShortcutSlot(binding:binding))
            })
            preferences.set(try? JSONEncoder().encode(slots),forKey:"captureActionShortcuts.v1")
        }
        let configuration = ShortcutConfiguration(defaults:preferences,registrar:preview && !livePreview ? PreviewShortcutRegistrar():CarbonShortcutRegistrar())
        self.init(configuration:configuration,installGlobalHandler:!preview || livePreview)
    }
    init(configuration:ShortcutConfiguration,installGlobalHandler:Bool = false) {
        self.configuration = configuration
        onAction = { action in Task { await CaptureCoordinator.shared.perform(action) } }
        if installGlobalHandler { installHandler() }
        configuration.loadAndRegister()
        publish()
    }
    func set(_ binding:ShortcutBinding?,for action:CaptureAction) { configuration.set(binding,for:action); publish() }
    func restoreDefaults() { configuration.restoreDefaults(); publish() }
    func fire(_ identifier:UInt32) {
        guard let action = CaptureAction(identifier:identifier), bindings[action]?.binding != nil else { return }
        onAction?(action)
    }
    private func publish() { EditorMenuState.shared.shortcutBindings = bindings }
    private func installHandler() {
        var eventType = EventTypeSpec(eventClass:OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var id = EventHotKeyID()
            let status = GetEventParameter(event,EventParamName(kEventParamDirectObject),EventParamType(typeEventHotKeyID),nil,MemoryLayout<EventHotKeyID>.size,nil,&id)
            if status == noErr {
                let identifier = UInt32(id.id)
                Task { @MainActor in HotkeyCenter.shared.fire(identifier) }
            }
            return noErr
        },1,&eventType,nil,&handler)
    }
}

struct ShortcutCaptureField: NSViewRepresentable {
    var isRecording: Bool
    var actionTitle: String = "Capture shortcut"
    var binding: ShortcutBinding?
    var onChange: (ShortcutBinding?) -> Void
    var onCancel: () -> Void

    func makeNSView(context: Context) -> ShortcutRecorderNSView {
        let view = ShortcutRecorderNSView()
        view.onChange = onChange
        view.onCancel = onCancel
        view.actionTitle = actionTitle
        view.binding = binding
        view.isRecording = isRecording
        return view
    }

    func updateNSView(_ view: ShortcutRecorderNSView, context: Context) {
        view.onChange = onChange
        view.onCancel = onCancel
        view.actionTitle = actionTitle
        view.binding = binding
        view.isRecording = isRecording
        if isRecording, view.window?.firstResponder !== view { view.window?.makeFirstResponder(view) }
        view.needsDisplay = true
    }
}

final class ShortcutRecorderNSView: NSView {
    var isRecording = false
    var binding: ShortcutBinding?
    var actionTitle = "Capture shortcut"
    var onChange: ((ShortcutBinding?) -> Void)?
    var onCancel: (() -> Void)?

    override var acceptsFirstResponder: Bool { true }
    override func accessibilityLabel() -> String? { actionTitle }
    override func accessibilityValue() -> Any? { isRecording ? "Type shortcut" : binding?.label ?? "Not Set" }
    override func accessibilityHelp() -> String? { "Press a modifier and key combination. Press Escape to cancel." }
    override func mouseDown(with event: NSEvent) { window?.makeFirstResponder(self) }

    override func keyDown(with event: NSEvent) {
        guard isRecording else { super.keyDown(with: event); return }
        if event.keyCode == UInt16(kVK_Escape) { onCancel?(); return }
        if event.keyCode == UInt16(kVK_Delete), event.modifierFlags.intersection([.command,.option,.control,.shift]).isEmpty { onChange?(nil); return }
        let allowed: NSEvent.ModifierFlags = [.command, .option, .control, .shift]
        let flags = event.modifierFlags.intersection(allowed)
        let modifiers = (flags.contains(.command) ? UInt32(cmdKey) : 0)
            | (flags.contains(.option) ? UInt32(optionKey) : 0)
            | (flags.contains(.control) ? UInt32(controlKey) : 0)
            | (flags.contains(.shift) ? UInt32(shiftKey) : 0)
        guard modifiers != 0 else { NSSound.beep(); return }
        onChange?(ShortcutBinding(keyCode: UInt32(event.keyCode), modifiers: modifiers))
    }

    override func draw(_ dirtyRect: NSRect) {
        let text = isRecording ? "Type shortcut…" : binding?.label ?? "Not Set"
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .medium),
            .foregroundColor: isRecording ? NSColor.controlAccentColor : NSColor.labelColor,
            .paragraphStyle: paragraph,
        ]
        (text as NSString).draw(in: bounds.insetBy(dx: 6, dy: 5), withAttributes: attributes)
    }
}
