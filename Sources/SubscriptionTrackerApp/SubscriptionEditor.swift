import AppKit
import SubscriptionsCore
import SubscriptionsUI
import SwiftUI
import UniformTypeIdentifiers
import WidgetKit

/// The subscription book as the editor and the app see it; every change is saved and sent to the widget.
@MainActor
final class Subscriptions: ObservableObject {
    @Published var book = SubscriptionStore.load() { didSet { if book != oldValue { persist() } } }
    /// False for a preview, which never touches the file on disk.
    private var saves = true

    init() {}

    /// Holds `book` in memory only; the README pictures use it so they never overwrite a real list.
    init(preview book: SubscriptionBook) {
        self.book = book
        saves = false
    }

    func persist() {
        guard saves else { return }
        SubscriptionStore.save(book)
        WidgetCenter.shared.reloadTimelines(ofKind: "subscriptiontracker.subscriptions")
    }

    /// Looks for the logo of every subscription that has not been looked up yet, and refreshes the exchange rates once a day.
    func refresh() async {
        if book.ratesDate.map({ Date.now.timeIntervalSince($0) > 86400 }) ?? true, let rates = await Rates.fetch() {
            book.rates = rates
            book.ratesDate = .now
        }
        for item in book.items where !item.logoSearched && !item.name.isEmpty { await findLogo(for: item.id) }
        // The shared copy is rewritten even when nothing changed, in case the widget's folder was just created.
        persist()
    }

    func findLogo(for id: UUID) async {
        guard let name = book.items.first(where: { $0.id == id })?.name else { return }
        let found = await LogoFinder.find(name)
        let picture = found == nil ? await LogoFinder.findImage(name) : nil
        guard let index = book.items.firstIndex(where: { $0.id == id }) else { return }
        book.items[index].logoPath = found?.path
        book.items[index].logoColor = found?.color
        book.items[index].logoImage = picture
        book.items[index].logoSearched = true
    }
}

extension SubscriptionEditor {
    /// Lets the owner pick any picture as a logo; it is stored as a small PNG.
    static func pickImage() -> Data? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        guard panel.runModal() == .OK, let url = panel.url, let image = NSImage(contentsOf: url) else { return nil }
        let side = 128.0
        let small = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            let scale = min(side / image.size.width, side / image.size.height)
            let size = NSSize(width: image.size.width * scale, height: image.size.height * scale)
            image.draw(in: NSRect(x: (side - size.width) / 2, y: (side - size.height) / 2, width: size.width, height: size.height))
            return rect.width > 0
        }
        guard let tiff = small.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff) else { return nil }
        return bitmap.representation(using: .png, properties: [:])
    }
}

struct SubscriptionEditor: View {
    @ObservedObject var store: Subscriptions
    @State private var selection: UUID?
    @State private var searching = false

    /// `selection` picks the entry shown first; the README pictures use it.
    init(store: Subscriptions, selection: UUID? = nil) {
        self.store = store
        _selection = State(initialValue: selection)
    }

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                List(selection: $selection) {
                    ForEach(store.book.sorted) { item in
                        HStack {
                            Text(item.name.isEmpty ? "New subscription" : item.name).lineLimit(1)
                            Spacer()
                            Text(SubscriptionText.price(item)).foregroundStyle(.secondary).monospacedDigit()
                        }
                        .tag(item.id)
                    }
                }
                Divider()
                HStack {
                    Button("Add") {
                        let item = Subscription()
                        store.book.items.append(item)
                        selection = item.id
                    }
                    Button("Delete") {
                        store.book.items.removeAll { $0.id == selection }
                        selection = nil
                    }
                    .disabled(selection == nil)
                    Spacer()
                }
                .padding(8)
            }
            .frame(width: 260)
            Divider()
            if let index = store.book.items.firstIndex(where: { $0.id == selection }) {
                form($store.book.items[index]).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            } else {
                Text("Choose a subscription, or add one.").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(width: 680, height: 460)
    }

    func form(_ item: Binding<Subscription>) -> some View {
        let state = item.wrappedValue.state
        return Form {
            TextField("Name", text: item.name)
            TextField("Plan", text: item.plan, prompt: Text("Plus, 200 GB, 2 lines…"))
            HStack {
                TextField("Price", value: item.amount, format: .number.precision(.fractionLength(0...2)), prompt: Text("none"))
                Picker("Currency", selection: item.currency) {
                    Text("$ USD").tag("USD")
                    Text("₺ TRY").tag("TRY")
                    Text("€ EUR").tag("EUR")
                }
                .labelsHidden().frame(width: 90)
            }
            Picker("Charged", selection: item.yearly) {
                Text("Monthly").tag(false)
                Text("Yearly").tag(true)
            }
            .pickerStyle(.segmented)
            Stepper("Quantity: \(item.wrappedValue.quantity)", value: item.quantity, in: 1...99)
            Picker("Status", selection: item.state) {
                Text("Active").tag(Subscription.State.active)
                Text("Cancelled").tag(Subscription.State.cancelled)
                Text("Free trial").tag(Subscription.State.trial)
                Text("Free").tag(Subscription.State.free)
            }
            if state != .free {
                let label = state == .cancelled ? "Ends on" : state == .trial ? "Free until" : "Renews on"
                Toggle("\(label) a known date", isOn: Binding(
                    get: { item.wrappedValue.date != nil },
                    set: { item.wrappedValue.date = $0 ? (item.wrappedValue.date ?? .now) : nil }))
                if item.wrappedValue.date != nil {
                    DatePicker(label, selection: Binding(get: { item.wrappedValue.date ?? .now }, set: { item.wrappedValue.date = $0 }),
                        displayedComponents: .date)
                }
            }
            LabeledContent("Logo") {
                HStack {
                    Text(item.wrappedValue.logoPath != nil || item.wrappedValue.logoImage != nil ? "Set"
                        : item.wrappedValue.logoSearched ? "None found; the first letter is shown" : "Not looked up yet")
                        .foregroundStyle(.secondary)
                    Button(searching ? "Looking…" : "Find logo") {
                        let id = item.wrappedValue.id
                        searching = true
                        Task {
                            await store.findLogo(for: id)
                            searching = false
                        }
                    }
                    .disabled(searching || item.wrappedValue.name.isEmpty)
                    Button("Choose Image…") {
                        if let data = Self.pickImage() {
                            item.wrappedValue.logoImage = data
                            item.wrappedValue.logoSearched = true
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}
