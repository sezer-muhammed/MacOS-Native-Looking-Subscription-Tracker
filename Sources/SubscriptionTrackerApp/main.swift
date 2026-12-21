import AppKit
import SubscriptionsCore
import SubscriptionsUI
import SwiftUI
import WidgetKit

/// A plain Mac app: one window to add, change and delete subscriptions. The desktop widget shows the list;
/// clicking it opens this window. Nothing runs in the background: the widget rolls dates forward by itself,
/// and the exchange rates are refreshed whenever the app is opened.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let subscriptions: Subscriptions = {
        _ = Migration.importFromSkyboardIfNeeded()
        return Subscriptions()
    }()
    var editor: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = Self.menu()
        // A fresh launch usually follows an update, so the widget is redrawn even when the data is unchanged.
        WidgetCenter.shared.reloadAllTimelines()
        showEditor()
    }

    /// Clicks on the widget arrive here as `subscriptiontracker://subscriptions`.
    func application(_ application: NSApplication, open urls: [URL]) { showEditor() }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showEditor()
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func showEditor() {
        if editor == nil {
            let created = NSWindow(contentViewController: NSHostingController(rootView: SubscriptionEditor(store: subscriptions)))
            created.title = "Subscriptions"
            created.styleMask = [.titled, .closable, .miniaturizable]
            created.isReleasedWhenClosed = false
            created.setFrameAutosaveName("Editor")
            if !created.setFrameUsingName("Editor") { created.center() }
            editor = created
        }
        NSApp.activate(ignoringOtherApps: true)
        editor?.makeKeyAndOrderFront(nil)
        Task { await subscriptions.refresh() }
    }

    /// The app, Edit and Window menus, so Quit, copy and paste, and closing the window work from the keyboard.
    static func menu() -> NSMenu {
        let name = ProcessInfo.processInfo.processName
        let bar = NSMenu()
        func add(_ title: String, _ items: [NSMenuItem]) {
            let menu = NSMenu(title: title)
            for item in items { menu.addItem(item) }
            let holder = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            holder.submenu = menu
            bar.addItem(holder)
        }
        func item(_ title: String, _ action: Selector, _ key: String, _ modifiers: NSEvent.ModifierFlags = .command) -> NSMenuItem {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
            item.keyEquivalentModifierMask = modifiers
            return item
        }
        add(name, [
            item("About \(name)", #selector(NSApplication.orderFrontStandardAboutPanel(_:)), ""), .separator(),
            item("Hide \(name)", #selector(NSApplication.hide(_:)), "h"),
            item("Hide Others", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]), .separator(),
            item("Quit \(name)", #selector(NSApplication.terminate(_:)), "q"),
        ])
        add("Edit", [
            item("Undo", Selector(("undo:")), "z"), item("Redo", Selector(("redo:")), "z", [.command, .shift]), .separator(),
            item("Cut", #selector(NSText.cut(_:)), "x"), item("Copy", #selector(NSText.copy(_:)), "c"),
            item("Paste", #selector(NSText.paste(_:)), "v"), item("Select All", #selector(NSText.selectAll(_:)), "a"),
        ])
        add("Window", [
            item("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"),
            item("Close", #selector(NSWindow.performClose(_:)), "w"),
        ])
        return bar
    }
}

if CommandLine.arguments.contains("--render-examples") || CommandLine.arguments.contains("--render-icon") {
    try await Render.run(CommandLine.arguments)
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
