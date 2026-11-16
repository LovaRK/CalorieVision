/// Foods the user created (for example from a scanned nutrition label) and the
/// barcodes linked to them. User foods live in the user's own database and never
/// change the canonical USDA reference data (PRD §14 safety rail).
public protocol UserFoodRepository: FoodRepository {
    /// Saves `food` (its id must start with `user:`), optionally linking `barcode`
    /// to it. Re-linking a barcode points it at the new food.
    func save(_ food: FoodRecord, barcode: GTIN?) throws

    /// The food linked to `barcode`, if the user saved one.
    func food(forBarcode barcode: GTIN) throws -> FoodRecord?
}

extension FoodID {
    /// Prefix for foods created by the user rather than imported from USDA.
    public static let userPrefix = "user:"

    /// Whether this id belongs to a user-created food.
    public var isUserFood: Bool { rawValue.hasPrefix(Self.userPrefix) }
}
