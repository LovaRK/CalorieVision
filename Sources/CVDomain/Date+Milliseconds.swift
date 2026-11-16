import Foundation

/// Millisecond precision is the precision meal timestamps are persisted at.
/// Creating timestamps through `roundedToMilliseconds` keeps an in-memory
/// `MealEntry` exactly equal to the same entry after a save/load round trip.
extension Date {
    /// Whole milliseconds since 1970-01-01 UTC (rounded to the nearest
    /// millisecond, so re-converting an already-whole value is stable).
    public var millisecondsSince1970: Int64 {
        Int64((timeIntervalSince1970 * 1000).rounded())
    }

    /// Creates a date from whole milliseconds since 1970-01-01 UTC.
    public init(millisecondsSince1970 milliseconds: Int64) {
        self.init(timeIntervalSince1970: TimeInterval(milliseconds) / 1000)
    }

    /// This date rounded to the nearest whole millisecond.
    public var roundedToMilliseconds: Date {
        Date(millisecondsSince1970: millisecondsSince1970)
    }
}
