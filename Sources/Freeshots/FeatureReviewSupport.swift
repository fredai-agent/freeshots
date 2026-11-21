import AppKit
import SwiftUI
import FreeshotsCore

/// Isolated synthetic review surfaces. Never used during a normal launch.
@MainActor enum FeatureReviewSupport {
    private static var window: NSWindow?
    static func recordCapture(_ result:CaptureResult,action:CaptureAction) {
        guard ProcessInfo.processInfo.environment["FREESHOTS_PREVIEW_EDITOR"] == "1",
              let path = ProcessInfo.processInfo.environment["FREESHOTS_PREVIEW_CAPTURE_REPORT"],
              let image = result.image.cgImage(forProposedRect:nil,context:nil,hints:nil) else { return }
        let url = URL(fileURLWithPath:path)
        let bitmap = NSBitmapImageRep(cgImage:image)
        let color = bitmap.colorAt(x:image.width/2,y:image.height/2)?.usingColorSpace(.deviceRGB)
        var entries = (try? Data(contentsOf:url)).flatMap { try? JSONSerialization.jsonObject(with:$0) as? [[String:Any]] } ?? []
        entries.append(["action":action.rawValue,"width":image.width,"height":image.height,
                        "rgb":[color?.redComponent ?? 0,color?.greenComponent ?? 0,color?.blueComponent ?? 0]])
        if let data = try? JSONSerialization.data(withJSONObject:entries,options:.prettyPrinted) { try? data.write(to:url,options:.atomic) }
    }
    static func showSettings() {
        let suite = UserDefaults(suiteName:"Freeshots-review-\(UUID())")!
        suite.set("shortcuts",forKey:"freeshots.settingsPane")
        let view = SettingsView().environment(HotkeyCenter.shared).themed().appAppearance().defaultAppStorage(suite)
        show(NSHostingView(rootView:view),title:"Keyboard Shortcuts",size:NSSize(width:600,height:680))
    }
    static func show(_ view:NSView,title:String,size:NSSize) {
        let panel = NSWindow(contentRect:CGRect(origin:.zero,size:size),styleMask:[.titled,.closable],backing:.buffered,defer:false)
        panel.title = title; panel.isReleasedWhenClosed = false; panel.contentView = view
        NSApp.unhide(nil); NSApp.activate(ignoringOtherApps:true)
        panel.center(); panel.makeKeyAndOrderFront(nil); panel.makeMain(); window = panel
    }
}
