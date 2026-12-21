import Foundation
import SubscriptionsCore

/// Made-up subscriptions, used only to draw the pictures in the README. They are not anyone's real list:
/// the services are well-known ones so the logos show, and the prices and dates are invented.
enum Example {
    /// Fixed exchange rates, so the total in the pictures does not depend on the day they were drawn.
    static let rates = ["EUR": 0.92, "TRY": 41.5]

    static func subscriptions(now: Date = .now) async -> SubscriptionBook {
        func item(_ name: String, _ plan: String, _ amount: Double?, _ state: Subscription.State = .active, currency: String = "USD",
            days: Int? = nil, yearly: Bool = false, quantity: Int = 1) -> Subscription {
            var item = Subscription()
            item.name = name; item.plan = plan; item.amount = amount; item.currency = currency; item.state = state
            item.yearly = yearly; item.quantity = quantity
            item.date = days.map { Calendar.current.date(byAdding: .day, value: $0, to: now)! }
            return item
        }
        var book = SubscriptionBook()
        book.rates = rates
        book.ratesDate = now
        book.items = [
            item("Spotify", "Premium Family", 16.99, .cancelled, days: 2),
            item("Netflix", "Standard", 15.49, days: 5),
            item("Duolingo", "Super trial", 12.99, .trial, days: 8),
            item("iCloud+", "2 TB", 9.99, days: 11),
            item("ChatGPT", "Plus", 20, days: 14),
            item("Disney+", "Standard", 9.99, currency: "EUR", days: 17),
            item("Strava", "Subscription", 11.99, days: 20),
            item("Figma", "Professional", 15, .cancelled, days: 23),
            item("Headspace", "Annual", 69.99, days: 26, yearly: true),
            item("Dropbox", "Plus", 119.88, days: 96, yearly: true),
            item("1Password", "Families", 59.88, days: 190, yearly: true),
            item("Nintendo Switch Online", "Individual", 19.99, days: 320, yearly: true),
            item("Microsoft 365", "Personal", 6.99, currency: "EUR"),
            item("Notion", "Free", nil, .free),
            item("Discord", "Free", nil, .free),
        ]
        for index in book.items.indices {
            if let logo = await LogoFinder.find(book.items[index].name) {
                book.items[index].logoPath = logo.path
                book.items[index].logoColor = logo.color
            } else {
                book.items[index].logoImage = await LogoFinder.findImage(book.items[index].name)
            }
            book.items[index].logoSearched = true
        }
        return book
    }
}
