import Foundation
import Testing
@testable import SubscriptionsCore

@Test func subscriptionTotalsSpreadYearlyPlansAndConvertCurrencies() {
    var book = SubscriptionBook()
    book.rates = ["TRY": 50]
    func item(_ name: String, _ amount: Double?, _ currency: String = "USD", yearly: Bool = false, quantity: Int = 1,
        state: Subscription.State = .active, date: Date? = nil) -> Subscription {
        var item = Subscription()
        item.name = name; item.amount = amount; item.currency = currency; item.yearly = yearly
        item.quantity = quantity; item.state = state; item.date = date
        return item
    }
    book.items = [
        item("Chat", 20), item("Lines", 120, yearly: true, quantity: 2), item("Film", 500, "TRY"),
        item("Gone", 14, state: .cancelled, date: Date(timeIntervalSince1970: 200)),
        item("Trial", 21, state: .trial, date: Date(timeIntervalSince1970: 100)),
        item("Euro", 5, "EUR"), item("Team", nil, state: .free),
    ]
    #expect(book.monthlyTotalUSD == 20 + 20 + 10)
    #expect(book.uncounted.map(\.name) == ["Euro"])
    #expect(book.count(.trial, .free) == 2)
    #expect(book.sorted.map(\.name) == ["Trial", "Gone", "Chat", "Lines", "Film", "Euro", "Team"])
}

@Test func logoNamesAndParsing() {
    #expect(LogoFinder.candidates(for: "ChatGPT Plus (Apple)") == ["chatgptplusapple", "chatgptplus", "openai", "chatgpt", "plus", "apple"])
    #expect(LogoFinder.candidates(for: "Disney+/Hulu").contains("hulu"))
    let svg = "<svg fill=\"#E50914\" viewBox=\"0 0 24 24\"><title>N</title><path d=\"M1 2z\"/></svg>"
    #expect(LogoFinder.parse(svg)?.path == "M1 2z")
    #expect(LogoFinder.parse(svg)?.color == "E50914")
    #expect(LogoFinder.parse("<html>not found</html>") == nil)
}

@Test func fallbackLogoPicksTheAppWithTheSameNameAndRejectsTinyIcons() {
    let search: [String: Any] = ["results": [
        ["trackName": "Acme Bank Mobile Banking", "artworkUrl100": "https://x/a/100x100bb.jpg"],
        ["trackName": "Acme Mobile", "artworkUrl100": "https://x/b/100x100bb.jpg"],
    ]]
    #expect(LogoFinder.appIcon(in: search, for: "Acme Mobile") == "https://x/b/200x200bb.jpg")
    #expect(LogoFinder.appIcon(in: search, for: "Domains") == nil)
    var png = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52, 0, 0, 0, 16, 0, 0, 0, 16])
    #expect(LogoFinder.pngWidth(png) == 16)
    png[19] = 128
    #expect(LogoFinder.pngWidth(png) == 128)
    #expect(LogoFinder.pngWidth(Data("GIF89a".utf8)) == nil)
}

@Test func subscriptionsRollForwardAndEndedOnesDropOut() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    func day(_ text: String) -> Date { ISO8601DateFormatter().date(from: text + "T12:00:00Z")! }
    func item(_ name: String, _ state: Subscription.State, _ date: String?, yearly: Bool = false) -> Subscription {
        var item = Subscription()
        item.name = name; item.state = state; item.date = date.map(day); item.yearly = yearly; item.amount = 10
        return item
    }
    var book = SubscriptionBook()
    book.items = [
        item("Ended", .cancelled, "2026-11-29"), item("Ending", .cancelled, "2026-12-18"),
        item("Monthly", .active, "2026-10-06"), item("Yearly", .active, "2026-07-19", yearly: true),
        item("Trial over", .trial, "2026-11-10"), item("Trial running", .trial, "2027-01-02"),
        item("Undated", .active, nil),
    ]
    let now = book.current(at: day("2026-11-30"), calendar: calendar)
    #expect(now.items.map(\.name) == ["Ending", "Monthly", "Yearly", "Trial over", "Trial running", "Undated"])
    #expect(now.items[1].date == day("2026-12-06"))
    #expect(now.items[2].date == day("2027-07-19"))
    #expect(now.items[3].state == .active && now.items[3].date == day("2026-12-10"))
    #expect(now.items[4].state == .trial)
    #expect(book.items.count == 7)
}

@Test func bookSurvivesASaveAndLoadInTheStoredFormat() throws {
    var book = SubscriptionBook()
    var item = Subscription()
    item.name = "Example"; item.amount = 9.5; item.currency = "EUR"; item.date = Date(timeIntervalSince1970: 1_800_000_000)
    book.items = [item]
    book.rates = ["EUR": 0.9]
    let data = try SnapshotStore.encoder.encode(book)
    #expect(String(decoding: data, as: UTF8.self).contains("\"date\" : \"2027-01-15T08:00:00Z\""))
    #expect(try SnapshotStore.decoder.decode(SubscriptionBook.self, from: data) == book)
}

@Test func skyboardListIsCopiedOnceAndNeverOverwritesAnExistingOne() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let source = folder.appendingPathComponent("old.json"), target = folder.appendingPathComponent("new.json")
    #expect(!Migration.importFromSkyboardIfNeeded(to: target, from: source))
    try Data("old".utf8).write(to: source)
    #expect(Migration.importFromSkyboardIfNeeded(to: target, from: source))
    try Data("newer".utf8).write(to: source)
    #expect(!Migration.importFromSkyboardIfNeeded(to: target, from: source))
    #expect(try String(contentsOf: target, encoding: .utf8) == "old")
}
