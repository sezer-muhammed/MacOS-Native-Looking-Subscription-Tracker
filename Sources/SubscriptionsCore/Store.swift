import Foundation

// Small stand-ins for the storage helpers of Skyboard, the app this tracker was taken from. `Subscriptions.swift`,
// `SubscriptionViews.swift` and `SubscriptionEditor.swift` are shared with Skyboard and call these by the same names,
// so the three files can be copied between the two projects with only their imports and the app's URL changed.

/// The app's own folder in Application Support, and the JSON format of everything stored there.
public enum SnapshotStore {
    /// The folder's name, which the unsigned widget's sandbox exception also names (see `App/Widgets*.entitlements`).
    public static let folderName = "Subscription Tracker"

    /// A file in the app's folder; `subscriptions.json` sits next to it.
    public static var url: URL {
        let folder = home.appendingPathComponent("Library/Application Support/\(folderName)", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("snapshot.json")
    }

    /// The user's real home folder. Inside the widget's sandbox `NSHomeDirectory()` is the sandbox container,
    /// so the home folder is read from the user database instead.
    public static var home: URL {
        if let entry = getpwuid(getuid()), let dir = entry.pointee.pw_dir { return URL(fileURLWithPath: String(cString: dir), isDirectory: true) }
        return FileManager.default.homeDirectoryForCurrentUser
    }

    static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }

    static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}

/// The folder the app and its sandboxed widget both reach.
///
/// A build signed with an Apple team (`scripts/install.sh`) uses an App Group container. The unsigned release build has
/// no team and so no App Group; its widget instead has a read-only sandbox exception for the app's own folder, and
/// reads the app's file there.
public enum Shared {
    /// The app group, written into each bundle's Info.plist at build time because it starts with the signing team.
    public static var group: String? {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "AppGroup") as? String, !group.isEmpty, !group.hasPrefix("$(") else { return nil }
        return group
    }

    /// A file in the shared folder; `subscriptions.json` sits next to it.
    public static var snapshotURL: URL? {
        if let group, let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) {
            return container.appendingPathComponent("snapshot.json")
        }
        return SnapshotStore.url
    }
}

/// Copies a list kept by Skyboard, if there is one, the first time the tracker starts. The format is the same.
public enum Migration {
    public static func importFromSkyboardIfNeeded(
        to target: URL = SubscriptionStore.url,
        from source: URL = SnapshotStore.home.appendingPathComponent("Library/Application Support/Skyboard/subscriptions.json")
    ) -> Bool {
        let files = FileManager.default
        guard !files.fileExists(atPath: target.path), files.fileExists(atPath: source.path) else { return false }
        return (try? files.copyItem(at: source, to: target)) != nil
    }
}
