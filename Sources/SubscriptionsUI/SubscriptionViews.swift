import AppKit
import SubscriptionsCore
import SwiftUI
import WidgetKit

/// How a subscription's money and dates are written on the widget and in the editor.
public enum SubscriptionText {
    static let symbols = ["USD": "$", "TRY": "₺", "EUR": "€"]

    public static func money(_ value: Double, _ currency: String) -> String {
        let symbol = symbols[currency] ?? currency + " "
        return symbol + (value == value.rounded() ? String(format: "%.0f", value) : String(format: "%.2f", value))
    }

    /// The price for one period, such as "$398 / yr"; "Free" or "–" when there is none.
    public static func price(_ item: Subscription) -> String {
        guard let cost = item.periodCost else { return item.state == .free || item.state == .trial ? "Free" : "–" }
        return money(cost, item.currency) + (item.yearly ? " / yr" : "")
    }

    /// One word for what happens on the subscription's date.
    public static func word(_ item: Subscription, now: Date = .now) -> String {
        switch item.state {
        case .active: item.date == nil ? (item.yearly ? "yearly" : "monthly") : "renews"
        case .cancelled: (item.date ?? now) < Calendar.current.startOfDay(for: now) ? "ended" : "ends"  // "ended" shows only in the editor
        case .trial: "free until"
        case .free: ""  // the price already says "Free"
        }
    }
}

/// The owner's or a fetched picture if there is one, else the stored logo in its brand colour, else the first letter of the name.
struct SubscriptionLogo: View {
    let item: Subscription
    var size: CGFloat = 22

    var body: some View {
        if let data = item.logoImage, let image = NSImage(data: data) {
            Image(nsImage: image).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFit().frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)).accessibilityHidden(true)
        } else if let path = item.logoPath, let image = Self.image(path) {
            Image(nsImage: image).renderingMode(.template).resizable().scaledToFit()
                .frame(width: size, height: size).foregroundStyle(Self.color(item.logoColor)).accessibilityHidden(true)
        } else {
            Text(item.name.prefix(1).uppercased()).font(.system(size: size * 0.55, weight: .semibold))
                .frame(width: size, height: size).background(Look.track, in: RoundedRectangle(cornerRadius: size * 0.25))
                .accessibilityHidden(true)
        }
    }

    static func image(_ path: String) -> NSImage? {
        let svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 24 24\"><path d=\"\(path)\"/></svg>"
        let image = NSImage(data: Data(svg.utf8))
        image?.isTemplate = true
        return image
    }

    /// The brand colour; black and missing colours follow the text colour so they stay visible in dark mode.
    static func color(_ hex: String?) -> Color {
        guard let hex, let value = UInt32(hex, radix: 16) else { return .primary }
        let red = Double((value >> 16) & 255) / 255, green = Double((value >> 8) & 255) / 255, blue = Double(value & 255) / 255
        return max(red, green, blue) < 0.2 ? .primary : Color(red: red, green: green, blue: blue)
    }
}

/// Calendar-style box: the month in red over the day. A date in another year shows the year over the month.
struct DateBox: View {
    let date: Date?

    var body: some View {
        VStack(spacing: 0) {
            if let date {
                let far = !Calendar.current.isDate(date, equalTo: .now, toGranularity: .year)
                    && date.timeIntervalSinceNow > 300 * 86400
                Text(far ? date.formatted(.dateTime.year()) : date.formatted(.dateTime.month(.abbreviated)).uppercased())
                    .font(.system(size: 8.5, weight: .semibold)).foregroundStyle(Look.red).widgetAccentable()
                Text(far ? date.formatted(.dateTime.month(.abbreviated)) : date.formatted(.dateTime.day()))
                    .font(.system(size: far ? 12 : 16)).monospacedDigit()
            }
        }
        .frame(width: 30)
    }
}

struct SubscriptionRow: View {
    let item: Subscription

    var body: some View {
        let state = item.state
        HStack(spacing: 8) {
            SubscriptionLogo(item: item)
            VStack(alignment: .leading, spacing: 0) {
                Text(item.name).fontWeight(.semibold).lineLimit(1)
                Text(item.plan.isEmpty ? " " : item.plan).font(.system(size: 10.5)).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 2)
            VStack(alignment: .trailing, spacing: 0) {
                Group {
                    if state == .trial, let cost = item.periodCost {
                        Text("\(SubscriptionText.money(0, item.currency)) → \(SubscriptionText.money(cost, item.currency))").foregroundStyle(.secondary)
                    } else {
                        Text(SubscriptionText.price(item)).fontWeight(state == .cancelled ? .regular : .semibold)
                            .strikethrough(state == .cancelled).foregroundStyle(state == .cancelled ? .secondary : .primary)
                    }
                }
                .monospacedDigit().lineLimit(1)
                Text(SubscriptionText.word(item)).font(.system(size: 10.5))
                    .foregroundStyle(state == .cancelled ? Look.color(.warn) : state == .active ? Color.secondary : Look.color(.ok))
            }
            .layoutPriority(1)
            DateBox(date: item.date)
        }
    }
}

/// The subscriptions widget: one total, a bar split by subscription, then the list, soonest date first.
/// Large shows one column of seven, extra large two columns, tall one column of seventeen. A click opens the editor.
public struct SubscriptionsWidgetView: View {
    let size: WidgetSize
    let book: SubscriptionBook?
    var perColumn: Int { size == .tall ? 17 : 7 }

    public init(size: WidgetSize, book: SubscriptionBook?) {
        self.size = size
        self.book = book
    }

    public var body: some View {
        Group {
            if let book = book?.current(), !book.items.isEmpty {
                let rows = book.sorted
                let shown = perColumn * (size == .extraLarge ? 2 : 1)
                VStack(alignment: .leading, spacing: 6) {
                    header(book)
                    HStack(alignment: .top, spacing: 24) {
                        ForEach(0..<(size == .extraLarge ? 2 : 1), id: \.self) { column in
                            VStack(spacing: 0) {
                                ForEach(rows.dropFirst(column * perColumn).prefix(perColumn)) { item in
                                    SubscriptionRow(item: item)
                                    Spacer(minLength: 0)
                                }
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        }
                    }
                    if rows.count > shown {
                        Text("+\(rows.count - shown) more · click to see all").font(.system(size: 10.5)).foregroundStyle(.secondary)
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Head(title: "Subscriptions")
                    Text("Click to add your subscriptions.").foregroundStyle(.secondary)
                }
            }
        }
        .font(.system(size: 12))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(URL(string: "subscriptiontracker://subscriptions")!)
    }

    @ViewBuilder
    func header(_ book: SubscriptionBook) -> some View {
        let total = book.monthlyTotalUSD
        let paying = book.items.filter { $0.state == .active }.compactMap { item in book.monthlyUSD(item).map { (item, $0) } }
            .sorted { $0.1 > $1.1 }
        HStack(spacing: 5) {
            Text("SUBSCRIPTIONS").font(.system(size: 11, weight: .semibold)).kerning(0.4).foregroundStyle(Look.red).widgetAccentable()
            Spacer(minLength: 2)
            Text("\(book.count(.active)) active · \(book.count(.cancelled)) ending · \(book.count(.trial, .free)) free")
                .font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
        }
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            BigNumber(text: Look.money(total), size: 32).widgetAccentable()
            Text(book.uncounted.isEmpty ? "a month" : "a month, without \(book.uncounted.count) unpriced").font(.system(size: 10.5)).foregroundStyle(.secondary)
        }
        if total > 0 {
            GeometryReader { box in
                HStack(spacing: 1) {
                    ForEach(Array(paying.enumerated()), id: \.offset) { index, pair in
                        // Logos without a colour of their own take alternating greys so neighbours stay apart.
                        let own = pair.0.logoColor.map { SubscriptionLogo.color($0) }
                        Rectangle().fill(own == nil || own == .primary ? Color.primary.opacity(index.isMultiple(of: 2) ? 0.55 : 0.3) : own!)
                            .frame(width: max(box.size.width * pair.1 / total - 1, 1))
                    }
                }
            }
            .frame(height: 8).clipShape(Capsule())
        }
    }
}
