import SubscriptionsCore
import SubscriptionsUI
import SwiftUI
import WidgetKit

struct SubscriptionsEntry: TimelineEntry {
    let date: Date
    let book: SubscriptionBook?
}

/// Reads the list the app saved. The widget is sandboxed and fetches nothing itself; the app tells WidgetKit to
/// reload whenever the list changes.
struct SubscriptionsTimeline: TimelineProvider {
    func placeholder(in context: Context) -> SubscriptionsEntry { SubscriptionsEntry(date: .now, book: nil) }

    func getSnapshot(in context: Context, completion: @escaping (SubscriptionsEntry) -> Void) {
        completion(SubscriptionsEntry(date: .now, book: SubscriptionStore.loadShared()))
    }

    /// Reloads after midnight too, so renewal dates roll forward and ended subscriptions drop out on the right day.
    func getTimeline(in context: Context, completion: @escaping (Timeline<SubscriptionsEntry>) -> Void) {
        let entry = SubscriptionsEntry(date: .now, book: SubscriptionStore.loadShared())
        let midnight = Calendar.current.startOfDay(for: .now).addingTimeInterval(86400 + 60)
        completion(Timeline(entries: [entry], policy: .after(midnight)))
    }
}

/// Large and extra large everywhere; the tall two-by-four size exists from macOS 27 and needs Xcode 27 (Swift 6.4) to build.
/// A build made with Xcode 26, such as the GitHub release, offers the first two only.
var families: [WidgetFamily] {
    #if compiler(>=6.4)
    if #available(macOS 27.0, *) { return [.systemLarge, .systemExtraLarge, .systemExtraLargePortrait] }
    #endif
    return [.systemLarge, .systemExtraLarge]
}

func size(of family: WidgetFamily) -> WidgetSize {
    #if compiler(>=6.4)
    if #available(macOS 27.0, *), family == .systemExtraLargePortrait { return .tall }
    #endif
    return family == .systemExtraLarge ? .extraLarge : .large
}

extension View {
    /// Apple's own Liquid Glass as the widget's background, the material toolbars and menus use. Nothing about it is
    /// set here, so it follows the Liquid Glass slider in System Settings like every other glass surface.
    /// Before macOS 26 there is no Liquid Glass, and the older frosted material stands in.
    @ViewBuilder
    func systemGlassBackground() -> some View {
        if #available(macOS 26.0, *) {
            containerBackground(for: .widget) { Color.clear.glassEffect(.regular, in: Rectangle()) }
        } else {
            containerBackground(.thinMaterial, for: .widget)
        }
    }
}

struct SubscriptionsFace: View {
    let entry: SubscriptionsEntry
    @Environment(\.widgetFamily) var family

    var body: some View {
        SubscriptionsWidgetView(size: size(of: family), book: entry.book)
            .systemGlassBackground()
    }
}

struct SubscriptionsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "subscriptiontracker.subscriptions", provider: SubscriptionsTimeline()) { SubscriptionsFace(entry: $0) }
            .configurationDisplayName("Subscriptions")
            .description("What you pay each month, and what renews, ends or starts charging next. Click to edit.")
            .supportedFamilies(families)
    }
}

@main
struct SubscriptionTrackerWidgets: WidgetBundle {
    var body: some Widget { SubscriptionsWidget() }
}
