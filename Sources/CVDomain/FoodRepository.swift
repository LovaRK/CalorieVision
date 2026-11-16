/// Read access to the canonical food catalog (the nutrition reference data).
///
/// Implementations: an in-memory list (tests, previews, fallback) and the
/// bundled, read-only SQLite reference database (`CVPersistence`).
public protocol FoodRepository: Sendable {
    /// The current canonical record for `id`, or `nil` if the catalog has no such food.
    func food(id: FoodID) throws -> FoodRecord?

    /// Foods matching `query`, best match first, at most `limit` results.
    ///
    /// An empty or whitespace-only query returns featured foods (the curated
    /// everyday list) so the picker is never blank.
    func search(_ query: String, limit: Int) throws -> [FoodRecord]
}
