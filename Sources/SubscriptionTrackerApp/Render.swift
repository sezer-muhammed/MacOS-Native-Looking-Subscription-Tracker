import AppKit
import SubscriptionsCore
import SubscriptionsUI
import SwiftUI

/// Draws the README pictures and the app icon from code, so they can be made again on any Mac:
///
///     swift run SubscriptionTrackerApp --render-examples docs/images
///     swift run SubscriptionTrackerApp --render-icon App/icon-1024.png
///
/// The pictures use `Example`'s made-up list and never read or write the real one.
@MainActor
enum Render {
    static func run(_ arguments: [String]) async throws {
        if let flag = arguments.firstIndex(of: "--render-icon"), arguments.count > flag + 1 {
            try write(Icon(), scale: 1, to: arguments[flag + 1])
        }
        if let flag = arguments.firstIndex(of: "--render-examples"), arguments.count > flag + 1 {
            let folder = arguments[flag + 1]
            try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
            let book = await Example.subscriptions()
            for dark in [false, true] {
                let suffix = dark ? "-dark" : ""
                for size in WidgetSize.allCases {
                    try write(Desktop(dark: dark) { WidgetCard(size: size, book: book, dark: dark) }, dark: dark,
                        to: "\(folder)/widget-\(size.rawValue)\(suffix).png")
                }
                let editor = try editorPicture(book: book, dark: dark)
                try write(Desktop(dark: dark) { WindowFrame(title: "Subscriptions", content: editor, dark: dark) }, dark: dark,
                    to: "\(folder)/editor\(suffix).png")
            }
        }
    }

    /// Pure SwiftUI drawings go through ImageRenderer, at twice the size for sharp pictures on Retina screens.
    static func write<V: View>(_ view: V, scale: CGFloat = 2, dark: Bool = false, to path: String) throws {
        var image: CGImage?
        NSAppearance(named: dark ? .darkAqua : .aqua)!.performAsCurrentDrawingAppearance {
            let renderer = ImageRenderer(content: view.environment(\.colorScheme, dark ? .dark : .light))
            renderer.scale = scale
            image = renderer.cgImage
        }
        guard let image, let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try data.write(to: URL(fileURLWithPath: path))
        print("wrote \(path)")
    }

    /// The editor holds AppKit controls (a list, text fields, pickers), which ImageRenderer leaves out, so it is drawn by
    /// putting it in an off-screen window and asking AppKit for a picture of it.
    static func editorPicture(book: SubscriptionBook, dark: Bool) throws -> NSImage {
        let store = Subscriptions(preview: book)
        let selected = book.sorted.first { $0.name == "Netflix" }?.id
        let host = NSHostingView(rootView: SubscriptionEditor(store: store, selection: selected).environment(\.colorScheme, dark ? .dark : .light))
        host.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        host.frame = NSRect(origin: .zero, size: host.fittingSize)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = host.appearance
        window.contentView = host
        window.layoutIfNeeded()
        host.layoutSubtreeIfNeeded()
        // Give the list and form one turn of the run loop to fill in.
        RunLoop.main.run(until: .now.addingTimeInterval(0.5))
        guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { throw CocoaError(.fileWriteUnknown) }
        host.cacheDisplay(in: host.bounds, to: bitmap)
        let image = NSImage(size: host.bounds.size)
        image.addRepresentation(bitmap)
        return image
    }
}

/// A stand-in for the desktop: a soft wallpaper with the content floating on it.
struct Desktop<Content: View>: View {
    let dark: Bool
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(36)
            .background(
                LinearGradient(
                    colors: dark ? [Color(red: 0.10, green: 0.13, blue: 0.24), Color(red: 0.20, green: 0.10, blue: 0.22)]
                        : [Color(red: 0.73, green: 0.82, blue: 0.95), Color(red: 0.93, green: 0.80, blue: 0.84)],
                    startPoint: .topLeading, endPoint: .bottomTrailing))
    }
}

/// The widget as it sits on the desktop: rounded, translucent, with WidgetKit's 16-point margins.
struct WidgetCard: View {
    let size: WidgetSize
    let book: SubscriptionBook
    let dark: Bool

    var body: some View {
        SubscriptionsWidgetView(size: size, book: book)
            .padding(16)
            .frame(width: size.size.width, height: size.size.height)
            .background(dark ? Color(white: 0.12).opacity(0.82) : Color.white.opacity(0.78),
                in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.white.opacity(dark ? 0.12 : 0.5), lineWidth: 0.5))
            .shadow(color: .black.opacity(0.18), radius: 14, y: 6)
    }
}

/// A window around a picture of the editor, drawn like a standard macOS title bar.
struct WindowFrame: View {
    let title: String
    let content: NSImage
    let dark: Bool

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.primary.opacity(0.85))
                HStack(spacing: 8) {
                    Circle().fill(Color(red: 1, green: 0.37, blue: 0.34)).frame(width: 12, height: 12)
                    Circle().fill(Color(red: 1, green: 0.74, blue: 0.18)).frame(width: 12, height: 12)
                    Circle().fill(Color(white: dark ? 0.35 : 0.8)).frame(width: 12, height: 12)
                    Spacer()
                }
                .padding(.leading, 14)
            }
            .frame(height: 30)
            .frame(maxWidth: .infinity)
            .background(dark ? Color(white: 0.17) : Color(white: 0.93))
            Image(nsImage: content).frame(width: content.size.width, height: content.size.height)
        }
        .fixedSize()
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.primary.opacity(0.15), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.3), radius: 24, y: 10)
    }
}

/// The app icon: a white calendar-style card with a red top band, a dollar sign and a bar split by subscription,
/// on Apple's 1024-point icon grid (an 824-point rounded square with room for the shadow).
struct Icon: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 185, style: .continuous)
                .fill(LinearGradient(colors: [Color(white: 1), Color(white: 0.92)], startPoint: .top, endPoint: .bottom))
                .overlay(alignment: .top) {
                    UnevenRoundedRectangle(topLeadingRadius: 185, topTrailingRadius: 185, style: .continuous)
                        .fill(LinearGradient(colors: [Color(red: 1, green: 0.32, blue: 0.29), Color(red: 0.86, green: 0.16, blue: 0.16)],
                            startPoint: .top, endPoint: .bottom))
                        .frame(height: 230)
                        .overlay {
                            Text("MONTHLY").font(.system(size: 96, weight: .semibold)).kerning(6).foregroundStyle(.white)
                                .offset(y: 14)
                        }
                }
                .overlay {
                    Text("$").font(.system(size: 420, weight: .light)).foregroundStyle(Color(white: 0.16)).offset(y: 60)
                }
                .overlay(alignment: .bottom) {
                    HStack(spacing: 10) {
                        Capsule().fill(Color(red: 0.90, green: 0.04, blue: 0.08)).frame(width: 230)
                        Capsule().fill(Color(red: 0.11, green: 0.73, blue: 0.33)).frame(width: 150)
                        Capsule().fill(Color(red: 0.0, green: 0.48, blue: 1.0)).frame(width: 110)
                        Capsule().fill(Color(white: 0.6)).frame(width: 70)
                    }
                    .frame(height: 44)
                    .padding(.bottom, 92)
                }
                .clipShape(RoundedRectangle(cornerRadius: 185, style: .continuous))
                .frame(width: 824, height: 824)
                .compositingGroup()
                .shadow(color: .black.opacity(0.3), radius: 18, y: 12)
        }
        .frame(width: 1024, height: 1024)
    }
}
