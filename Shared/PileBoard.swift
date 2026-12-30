import Foundation

enum PileBoard {
    static let suite = "group.com.kevinmcalear.dailyjar"
    static let add = URL(string: "jar://add")!
    private static let key = "pile"

    // ponytail: the widget shows the last pile this phone wrote. It does not open the store. A shared database would refresh it without launching Jar.
    static func write(_ pile: PileSnapshot) {
        guard let data = try? JSONEncoder().encode(pile) else { return }
        UserDefaults(suiteName: suite)?.set(data, forKey: key)
    }

    static func read() -> PileSnapshot? {
        guard let data = UserDefaults(suiteName: suite)?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(PileSnapshot.self, from: data)
    }
}

/// What the widget needs to turn the day over without Jar running.
struct PileSnapshot: Codable, Equatable {
    var left: Int
    var day: String
    var nextCap: Int
    var timezone: String
    var closeHour: Int

    private var zone: TimeZone { TimeZone(identifier: timezone) ?? .current }

    /// Once the day this was written for has closed, a fresh pile is waiting.
    func left(at now: Date) -> Int {
        openDay(now: now, timeZone: zone, closeHour: closeHour) > day ? nextCap : left
    }

    func nextClose(after now: Date) -> Date? {
        dayCloses(openDay(now: now, timeZone: zone, closeHour: closeHour), timeZone: zone, closeHour: closeHour)
    }
}

func pileLeftCents(cap: Int, spent: Int) -> Int {
    max(0, cap - spent)
}
