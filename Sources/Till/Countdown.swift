import SwiftUI

struct Countdown: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var emoji: String
    var date: Date
    var tint: Tint
    var repeatsYearly: Bool
    var createdAt = Date()

    /// The moment this countdown is counting towards. Yearly ones roll forward once they pass.
    func target(after now: Date) -> Date {
        guard repeatsYearly else { return date }
        var t = date
        while t <= now { t = Calendar.current.date(byAdding: .year, value: 1, to: t) ?? now.addingTimeInterval(1) }
        return t
    }

    func isDone(_ now: Date) -> Bool { !repeatsYearly && date <= now }

    func remaining(_ now: Date) -> TimeInterval { max(0, target(after: now).timeIntervalSince(now)) }

    /// 0 at creation (or the previous yearly occurrence), 1 when the time comes.
    func progress(_ now: Date) -> Double {
        let end = target(after: now)
        let start = repeatsYearly ? (Calendar.current.date(byAdding: .year, value: -1, to: end) ?? createdAt) : createdAt
        let span = end.timeIntervalSince(start)
        guard span > 0 else { return 1 }
        return min(1, max(0, now.timeIntervalSince(start) / span))
    }
}

enum Tint: String, Codable, CaseIterable, Identifiable {
    case blue, purple, pink, red, orange, yellow, green, teal
    var id: String { rawValue }
    var color: Color {
        switch self {
        case .blue: .blue
        case .purple: .purple
        case .pink: .pink
        case .red: .red
        case .orange: .orange
        case .yellow: .yellow
        case .green: .green
        case .teal: .teal
        }
    }
}

enum MenuBarStyle: String, CaseIterable, Identifiable {
    case iconAndTime, emojiAndTime, iconOnly
    var id: String { rawValue }
    var label: String {
        switch self {
        case .iconAndTime: "Icon and time"
        case .emojiAndTime: "Emoji and time"
        case .iconOnly: "Icon only"
        }
    }
    var symbol: String {
        switch self {
        case .iconAndTime: "hourglass"
        case .emojiAndTime: "face.smiling"
        case .iconOnly: "circle.dashed"
        }
    }
}

enum Filter: String, CaseIterable, Identifiable {
    case upcoming, done
    var id: String { rawValue }
    var label: String { self == .upcoming ? "Upcoming" : "Done" }
}

// MARK: - Formatting

enum TimeText {
    /// Compact text for the menu bar and list rows: "12d 4h", "3h 12m", "4:09".
    static func short(_ interval: TimeInterval) -> String {
        let s = Int(interval.rounded(.up))
        guard s > 0 else { return "Now" }
        let d = s / 86400, h = (s % 86400) / 3600, m = (s % 3600) / 60, sec = s % 60
        if d >= 10 { return "\(d)d" }
        if d >= 1 { return h > 0 ? "\(d)d \(h)h" : "\(d)d" }
        if h >= 1 { return "\(h)h \(m)m" }
        return String(format: "%d:%02d", m, sec)
    }

    /// Big hero numbers, largest unit first, always including seconds.
    static func units(_ interval: TimeInterval) -> [(value: String, unit: String)] {
        let s = max(0, Int(interval.rounded(.up)))
        let d = s / 86400, h = (s % 86400) / 3600, m = (s % 3600) / 60, sec = s % 60
        var parts: [(String, String)] = []
        if d > 0 { parts.append(("\(d)", d == 1 ? "day" : "days")) }
        if d > 0 || h > 0 { parts.append((String(format: "%02d", h), "hrs")) }
        parts.append((String(format: "%02d", m), "min"))
        parts.append((String(format: "%02d", sec), "sec"))
        return parts
    }

    static func date(_ date: Date) -> String {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate(Calendar.current.isDate(date, equalTo: .now, toGranularity: .year)
                                             ? "EEE d MMM HH:mm" : "EEE d MMM yyyy HH:mm")
        return f.string(from: date)
    }

    static func ago(_ date: Date, now: Date) -> String {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .full
        return f.localizedString(for: date, relativeTo: now)
    }
}
