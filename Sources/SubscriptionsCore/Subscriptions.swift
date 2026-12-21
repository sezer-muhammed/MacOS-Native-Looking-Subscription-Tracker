import Foundation

/// One thing the owner pays for on a schedule, entered by hand in the editor.
public struct Subscription: Codable, Sendable, Equatable, Identifiable {
    public enum State: String, Codable, Sendable, CaseIterable {
        /// Being charged. `date` is the next renewal, when known.
        case active
        /// Cancelled but still running. `date` is the day it ends.
        case cancelled
        /// Free for now. `date` is the day it starts charging `amount`.
        case trial
        /// Free with no end.
        case free
    }

    public var id = UUID()
    public var name = ""
    public var plan = ""
    /// Price of one unit per period; nil when unknown or free.
    public var amount: Double?
    /// ISO currency code: USD, TRY or EUR.
    public var currency = "USD"
    public var yearly = false
    public var quantity = 1
    public var state = State.active
    public var date: Date?
    /// The logo as an SVG path on a 24-point canvas, and its brand colour as a hex string, once found.
    public var logoPath: String?
    public var logoColor: String?
    /// A picture used when the icon set has no logo: an App Store icon, a site icon, or one the owner chose.
    public var logoImage: Data?
    /// True once a logo has been looked for, so a service without one is not asked about again.
    public var logoSearched = false

    public init() {}

    /// What one period costs: unit price times quantity.
    public var periodCost: Double? { amount.map { $0 * Double(max(quantity, 1)) } }
}

/// Every subscription plus the exchange rates used to add them up.
public struct SubscriptionBook: Codable, Sendable, Equatable {
    public var items: [Subscription] = []
    /// Units of each currency per one US dollar, for example ["TRY": 50.8].
    public var rates: [String: Double] = [:]
    public var ratesDate: Date?

    public init() {}

    /// A subscription's cost per month in US dollars, with yearly plans spread over twelve months.
    /// Nil when the price is unknown or its currency has no rate yet.
    public func monthlyUSD(_ item: Subscription) -> Double? {
        guard let cost = item.periodCost else { return nil }
        let rate = item.currency == "USD" ? 1 : rates[item.currency]
        guard let rate, rate > 0 else { return nil }
        return cost / rate / (item.yearly ? 12 : 1)
    }

    /// What is being paid each month right now: active subscriptions only.
    public var monthlyTotalUSD: Double {
        items.filter { $0.state == .active }.compactMap(monthlyUSD).reduce(0, +)
    }

    /// Active subscriptions whose price could not be added to the total, because it is missing or has no exchange rate.
    public var uncounted: [Subscription] {
        items.filter { $0.state == .active && monthlyUSD($0) == nil }
    }

    /// The book as it stands on `now`, which is what the widget shows:
    /// - a cancelled subscription whose end date has passed is left out;
    /// - a free trial whose date has passed has started charging, so it becomes active;
    /// - an active subscription whose renewal date has passed moves on to its next month or year.
    /// Entries are only hidden here, never deleted; the editor still lists them.
    public func current(at now: Date = .now, calendar: Calendar = .current) -> SubscriptionBook {
        let today = calendar.startOfDay(for: now)
        var result = self
        result.items = items.compactMap { original in
            var item = original
            guard let date = item.date, date < today else { return item }
            switch item.state {
            case .cancelled: return nil
            case .free: return item
            case .trial: item.state = .active
            case .active: break
            }
            var next = date
            while next < today, let later = calendar.date(byAdding: item.yearly ? .year : .month, value: 1, to: next) { next = later }
            item.date = next
            return item
        }
        return result
    }

    public func count(_ states: Subscription.State...) -> Int { items.filter { states.contains($0.state) }.count }

    /// Dated subscriptions first, soonest at the top; the rest by monthly cost, dearest first.
    public var sorted: [Subscription] {
        items.sorted { a, b in
            switch (a.date, b.date) {
            case let (x?, y?): return x < y
            case (.some, nil): return true
            case (nil, .some): return false
            case (nil, nil): return (monthlyUSD(a) ?? 0, b.name) > (monthlyUSD(b) ?? 0, a.name)
            }
        }
    }
}

/// The subscription book on disk. The app owns the file and copies it to the shared folder for the widget.
public enum SubscriptionStore {
    public static var url: URL { SnapshotStore.url.deletingLastPathComponent().appendingPathComponent("subscriptions.json") }
    static var sharedURL: URL? { Shared.snapshotURL?.deletingLastPathComponent().appendingPathComponent("subscriptions.json") }

    public static func load() -> SubscriptionBook { read(url) ?? SubscriptionBook() }
    /// What the widget reads.
    public static func loadShared() -> SubscriptionBook? { sharedURL.flatMap(read) }

    static func read(_ url: URL) -> SubscriptionBook? {
        (try? Data(contentsOf: url)).flatMap { try? SnapshotStore.decoder.decode(SubscriptionBook.self, from: $0) }
    }

    public static func save(_ book: SubscriptionBook) {
        guard let data = try? SnapshotStore.encoder.encode(book) else { return }
        try? data.write(to: url, options: .atomic)
        if let sharedURL { try? data.write(to: sharedURL, options: .atomic) }
    }
}

/// Exchange rates against the US dollar from the European Central Bank's daily reference rates.
public enum Rates {
    public static func fetch() async -> [String: Double]? {
        guard let url = URL(string: "https://api.frankfurter.dev/v1/latest?base=USD&symbols=TRY,EUR"),
            let (data, _) = try? await URLSession.shared.data(from: url),
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }
        return json["rates"] as? [String: Double]
    }
}

/// Finds a service's logo in the Simple Icons set by guessing its name there.
public enum LogoFinder {
    /// Names people use that differ from the icon set's own.
    static let aliases = ["chatgpt": "openai", "prime": "amazonprime", "lightroom": "adobelightroom", "gemini": "googlegemini"]
    /// Brand colours for icons that come from older releases, which carry no colour.
    static let colors = [
        "amazon": "FF9900", "amazonprime": "00A8E1", "hulu": "1CE783", "linkedin": "0A66C2",
        "adobelightroom": "31A8FF", "adobe": "FF0000",
    ]

    /// Likely icon names for a service, most specific first: "ChatGPT Plus (Apple)" gives chatgptplusapple, openai, chatgpt, …
    public static func candidates(for name: String) -> [String] {
        let words = name.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
        var result = [words.joined(), words.prefix(2).joined()]
        for word in words {
            if let alias = aliases[word] { result.append(alias) }
            result.append(word)
        }
        var seen = Set<String>()
        return result.filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    /// The path and fill colour inside an icon's SVG text.
    public static func parse(_ svg: String) -> (path: String, color: String?)? {
        guard let path = svg.firstMatch(of: /<path[^>]*\sd="([^"]+)"/)?.1 else { return nil }
        let color = svg.firstMatch(of: /fill="#([0-9A-Fa-f]{6})"/)?.1
        return (String(path), color.map(String.init))
    }

    static func squashed(_ text: String) -> String { text.lowercased().filter { $0.isLetter || $0.isNumber } }

    /// The width of a PNG, read from its header; nil for anything else.
    static func pngWidth(_ data: Data) -> Int? {
        guard data.count >= 24, data.prefix(8).elementsEqual([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) else { return nil }
        return data[16..<20].reduce(0) { $0 << 8 | Int($1) }
    }

    /// The App Store app whose name is the service's name, from a search answer; its icon stands in for a logo.
    static func appIcon(in search: [String: Any], for name: String) -> String? {
        let wanted = squashed(name)
        let match = (search["results"] as? [[String: Any]] ?? []).first { squashed($0["trackName"] as? String ?? "") == wanted }
        return (match?["artworkUrl100"] as? String)?.replacingOccurrences(of: "100x100bb", with: "200x200bb")
    }

    /// A picture for a service the icon set does not know: the site's own icon when the name is a domain,
    /// otherwise the icon of the App Store app with exactly that name. Site icons under 32 pixels are too blurry to use.
    public static func findImage(_ name: String) async -> Data? {
        func get(_ address: String) async -> Data? {
            guard let url = URL(string: address), let (data, response) = try? await URLSession.shared.data(from: url),
                (response as? HTTPURLResponse)?.statusCode == 200
            else { return nil }
            return data
        }
        if name.contains("."), !name.contains(" ") {
            let icon = await get("https://www.google.com/s2/favicons?domain=\(name.lowercased())&sz=128")
            return icon.flatMap { (pngWidth($0) ?? 0) >= 32 ? $0 : nil }
        }
        guard let term = name.addingPercentEncoding(withAllowedCharacters: .alphanumerics),
            let found = await get("https://itunes.apple.com/search?term=\(term)&entity=software&limit=5&country=us"),
            let search = try? JSONSerialization.jsonObject(with: found) as? [String: Any],
            let icon = appIcon(in: search, for: name)
        else { return nil }
        return await get(icon)
    }

    /// Tries the current icon set first, which knows the brand colour, then older releases that still carry removed brands.
    public static func find(_ name: String) async -> (path: String, color: String?)? {
        for slug in candidates(for: name) {
            var addresses = ["https://cdn.simpleicons.org/\(slug)"]
            addresses += [15, 13, 9].map { "https://cdn.jsdelivr.net/npm/simple-icons@\($0)/icons/\(slug).svg" }
            for address in addresses {
                guard let url = URL(string: address), let (data, response) = try? await URLSession.shared.data(from: url),
                    (response as? HTTPURLResponse)?.statusCode == 200,
                    let found = parse(String(decoding: data, as: UTF8.self))
                else { continue }
                return (found.path, found.color ?? colors[slug])
            }
        }
        return nil
    }
}
