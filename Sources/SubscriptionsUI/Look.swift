import SwiftUI

// The few building blocks `SubscriptionViews.swift` borrows from the rest of Skyboard, under the same names.

/// The widget sizes: large (2 × 2), extra large (4 × 2) and, from macOS 27, tall (2 × 4).
public enum WidgetSize: String, CaseIterable, Sendable {
    case large, extraLarge, tall

    public var size: CGSize {
        switch self {
        // Measured from a screenshot of the extra-large widget on a 14-inch MacBook: 713 by 356 points.
        // The other two are derived from it; macOS picks the real size per display, so layouts must also flex.
        case .large: CGSize(width: 345, height: 356)
        case .extraLarge: CGSize(width: 713, height: 356)
        case .tall: CGSize(width: 345, height: 736)
        }
    }
}

/// How a line is going: used to colour "ends" (warn) and "free until" (ok).
enum Health { case ok, warn }

/// The Calendar look: red headers, light big numbers.
enum Look {
    static let red = Color(nsColor: .systemRed)
    static let track = Color.primary.opacity(0.1)

    static func money(_ value: Double) -> String { String(format: "$%.2f", value) }

    static func color(_ health: Health) -> Color {
        switch health {
        case .ok: Color(nsColor: .systemGreen)
        case .warn: Color(nsColor: .systemOrange)
        }
    }
}

/// A section title in red capitals.
struct Head: View {
    let title: String

    var body: some View {
        Text(title.uppercased()).font(.system(size: 11, weight: .semibold)).kerning(0.4).foregroundStyle(Look.red).lineLimit(1)
            .widgetAccentable()
    }
}

struct BigNumber: View {
    let text: String
    var size: CGFloat = 32

    var body: some View { Text(text).font(.system(size: size, weight: .light)).monospacedDigit() }
}
