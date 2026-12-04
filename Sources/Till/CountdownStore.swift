import Foundation
import UserNotifications

/// Holds the user's countdowns, saves them to disk and keeps the "time's up" notifications in sync.
@MainActor
final class CountdownStore: ObservableObject {
    @Published var countdowns: [Countdown] = [] {
        didSet { guard loaded else { return }; save(); scheduleNotifications() }
    }
    @Published var pinnedID: UUID? {
        didSet { defaults.set(pinnedID?.uuidString, forKey: "pinnedID") }
    }
    @Published var menuBarStyle: MenuBarStyle {
        didSet { defaults.set(menuBarStyle.rawValue, forKey: "menuBarStyle") }
    }
    @Published var notify: Bool {
        didSet { defaults.set(notify, forKey: "notify"); if notify { requestNotificationAccess() }; scheduleNotifications() }
    }
    @Published var filter: Filter = .upcoming

    /// Non-nil while the editor is showing. `isNew` tells add from edit.
    @Published var draft: Countdown?
    @Published var isNew = false
    /// Bumped to ask the popover to focus its first field.
    @Published var focusToken = 0

    private let defaults = UserDefaults.standard
    private var loaded = false
    private let dataDir: URL = {
        // Debug snapshot runs get their own folder so they can never touch real countdowns.
        if let snap = ProcessInfo.processInfo.environment["TILL_SNAPSHOT_DIR"] {
            let dir = URL(fileURLWithPath: snap).appendingPathComponent("data", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            return dir
        }
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Till", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()
    private var fileURL: URL { dataDir.appendingPathComponent("countdowns.json") }
    private var backupURL: URL { dataDir.appendingPathComponent("countdowns.backup.json") }

    init() {
        pinnedID = defaults.string(forKey: "pinnedID").flatMap(UUID.init(uuidString:))
        menuBarStyle = MenuBarStyle(rawValue: defaults.string(forKey: "menuBarStyle") ?? "") ?? .iconAndTime
        notify = defaults.object(forKey: "notify") as? Bool ?? true
        load()
        loaded = true
        scheduleNotifications()
    }

    // MARK: - Queries

    func upcoming(_ now: Date) -> [Countdown] {
        countdowns.filter { !$0.isDone(now) }.sorted { $0.target(after: now) < $1.target(after: now) }
    }

    func done(_ now: Date) -> [Countdown] {
        countdowns.filter { $0.isDone(now) }.sorted { $0.date > $1.date }
    }

    /// What the menu bar shows: the pinned countdown, or else the next one up.
    func menuBarCountdown(_ now: Date) -> Countdown? {
        if let pinnedID, let pinned = countdowns.first(where: { $0.id == pinnedID }) { return pinned }
        return upcoming(now).first
    }

    // MARK: - Editing

    func startNew(minutes: Int? = nil) {
        let date = minutes.map { Date().addingTimeInterval(TimeInterval($0 * 60)) }
            ?? Calendar.current.date(bySettingHour: 9, minute: 0, second: 0,
                                     of: Calendar.current.date(byAdding: .day, value: 7, to: .now) ?? .now) ?? .now
        draft = Countdown(title: "", emoji: "⏳", date: date, tint: Tint.allCases.randomElement() ?? .blue, repeatsYearly: false)
        isNew = true
        focusToken += 1
    }

    func startEditing(_ countdown: Countdown) {
        draft = countdown
        isNew = false
        focusToken += 1
    }

    func commit(_ countdown: Countdown) {
        guard draft != nil else { return }
        var d = countdown
        d.title = d.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if d.title.isEmpty { d.title = "Countdown" }
        if d.emoji.isEmpty { d.emoji = "⏳" }
        if let i = countdowns.firstIndex(where: { $0.id == d.id }) {
            // Restart the progress bar when the date moves.
            if countdowns[i].date != d.date { d.createdAt = .now }
            countdowns[i] = d
        } else {
            d.createdAt = .now
            countdowns.append(d)
        }
        if notify { requestNotificationAccess() }
        filter = d.isDone(.now) ? .done : .upcoming
        draft = nil
    }

    func cancelDraft() { draft = nil }

    func delete(_ id: UUID) {
        countdowns.removeAll { $0.id == id }
        if pinnedID == id { pinnedID = nil }
        if draft?.id == id { draft = nil }
    }

    func togglePin(_ id: UUID) {
        pinnedID = pinnedID == id ? nil : id
    }

    // MARK: - Persistence

    private func load() {
        let fm = FileManager.default
        guard fm.fileExists(atPath: fileURL.path) else {
            // First launch: one example so the popover isn't empty.
            let cal = Calendar.current
            let nextYear = cal.component(.year, from: .now) + 1
            if let newYear = cal.date(from: DateComponents(year: nextYear, month: 1, day: 1)) {
                countdowns = [Countdown(title: "New Year", emoji: "🎆", date: newYear, tint: .purple, repeatsYearly: true)]
            }
            return
        }
        if let data = try? Data(contentsOf: fileURL), let saved = Self.decode(data) {
            countdowns = saved
            return
        }
        // The file exists but can't be read: keep a copy instead of ever overwriting it.
        let stamp = ISO8601DateFormatter().string(from: .now).replacingOccurrences(of: ":", with: "-")
        try? fm.copyItem(at: fileURL, to: dataDir.appendingPathComponent("countdowns.unreadable-\(stamp).json"))
        if let data = try? Data(contentsOf: backupURL), let saved = Self.decode(data) {
            countdowns = saved
        }
    }

    /// Reads the current ISO-8601 format, and the older number-based format as a fallback.
    private static func decode(_ data: Data) -> [Countdown]? {
        let iso = JSONDecoder()
        iso.dateDecodingStrategy = .iso8601
        if let list = try? iso.decode([Countdown].self, from: data) { return list }
        return try? JSONDecoder().decode([Countdown].self, from: data)
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(countdowns), Self.decode(data) != nil else { return }
        // Keep the previous version as a one-step backup.
        let fm = FileManager.default
        if fm.fileExists(atPath: fileURL.path) {
            try? fm.removeItem(at: backupURL)
            try? fm.copyItem(at: fileURL, to: backupURL)
        }
        try? data.write(to: fileURL, options: .atomic)
    }

    // MARK: - Notifications

    private func requestNotificationAccess() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func scheduleNotifications() {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard notify else { return }
        let now = Date()
        for c in countdowns where !c.isDone(now) {
            let content = UNMutableNotificationContent()
            content.title = "\(c.emoji) \(c.title)"
            content.body = c.repeatsYearly ? "It's today! See you again next year." : "Time's up!"
            content.sound = .default
            let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: c.target(after: now))
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            center.add(UNNotificationRequest(identifier: c.id.uuidString, content: content, trigger: trigger))
        }
    }

    /// Yearly countdowns only get their next date scheduled, so refresh after one fires.
    func refreshNotifications() { scheduleNotifications() }
}
