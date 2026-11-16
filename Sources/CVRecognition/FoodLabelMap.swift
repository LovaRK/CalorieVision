/// Which classifier labels are food, how to show them, and what to search the food
/// catalog for. An explicit allowlist: anything not listed (e.g. "angelfish",
/// "dishwasher", "teapot") is ignored, so non-food guesses never become suggestions.
public struct FoodLabel: Sendable, Equatable {
    /// Shown to the user ("Looks like curry").
    public var displayName: String
    /// Catalog searches to run, most likely first; the best match of each becomes a
    /// suggestion. Empty for broad categories ("food", "fruit").
    public var catalogQueries: [String]
}

public enum FoodLabelMap {
    public static func label(for identifier: String) -> FoodLabel? {
        if let generic = genericNames[identifier] {
            return FoodLabel(displayName: generic, catalogQueries: [])
        }
        guard let queries = queries[identifier] else { return nil }
        return FoodLabel(displayName: identifier.replacingOccurrences(of: "_", with: " "), catalogQueries: queries)
    }

    /// All identifiers this map understands (for tests and coverage reports).
    /// True for labels that lead to specific foods ("curry"); false for generic
    /// ("food", "fruit") and unknown labels. Only specific labels get personal memory.
    public static func isSpecific(_ identifier: String) -> Bool {
        label(for: identifier).map { !$0.catalogQueries.isEmpty } ?? false
    }

    public static var knownIdentifiers: Set<String> {
        Set(queries.keys).union(genericNames.keys)
    }

    /// Broad categories: recognized as food, but too vague to pick a food.
    static let genericNames: [String: String] = [
        "food": "food", "dessert": "a dessert", "fruit": "fruit", "vegetable": "vegetables",
        "meat": "meat", "drink": "a drink", "seafood": "seafood", "candy_other": "sweets",
    ]

    /// Apple Vision `ClassifyImageRequest` identifier -> catalog searches.
    /// A general classifier names food *types*; for Indian meals the closest types are
    /// expanded into the dishes they usually are (curry -> dal, sabzi, chicken curry…;
    /// tortilla -> roti; pancake -> dosa; soup -> dal, sambar). The user always picks.
    static let queries: [String: [String]] = [
        // Indian-aware expansions
        "curry": ["vegetable curry", "chicken curry", "dal", "lentil curry", "fish curry", "chana saag", "palak paneer"],
        "rice": ["rice", "pulao", "biryani", "brown rice"],
        "naan": ["naan", "roti", "paratha"],
        "tortilla": ["roti", "paratha", "tortilla"],
        "bread": ["bread", "roti"],
        "white_bread": ["white bread"],
        "pancake": ["dosa", "pancake"],
        "soup": ["dal", "sambar", "soup"],
        "dumpling": ["dumpling"],
        "yogurt": ["dahi"],
        // Eggs, meat, fish
        "egg": ["egg", "omelette"], "fried_egg": ["egg fried"], "scrambled_eggs": ["scrambled egg"],
        "fried_chicken": ["fried chicken"], "grilled_chicken": ["chicken breast"], "meatball": ["meatball"],
        "steak": ["steak"], "fish": ["fish"], "shellfish": ["shrimp"], "shellfish_prepared": ["shrimp"],
        // Vegetables, nuts
        "salad": ["lettuce salad"], "potato": ["potato"], "fries": ["french fries"],
        "eggplant": ["eggplant"], "green_beans": ["green beans"], "pea": ["peas"], "bean": ["rajma", "beans"],
        "corn": ["corn"], "carrot": ["carrot"], "cucumber": ["cucumber"], "onion": ["onion"],
        "tomato": ["tomato"], "radish": ["radish"], "bell_pepper": ["pepper"], "pepper_veggie": ["pepper"],
        "cheese": ["paneer", "cheese"], "nut": ["nuts"], "peanut": ["peanuts"], "chestnut": ["chestnuts"],
        "coconut": ["coconut"], "oatmeal": ["oatmeal"],
        // Fruit
        "apple": ["apple"], "banana": ["banana"], "mango": ["mango"], "papaya": ["papaya"], "guava": ["guava"],
        "oranges": ["orange"], "citrus_fruit": ["orange"], "grapefruit": ["grapefruit"], "lemon": ["lemon"],
        "lime": ["lime"], "grape": ["grapes"], "melon": ["melon"], "watermelon": ["watermelon"],
        "pineapple": ["pineapple"], "pear": ["pear"], "peach": ["peach"], "strawberry": ["strawberries"],
        "raspberry": ["raspberries"], "blueberry": ["blueberries"], "blackberry": ["blackberries"],
        "cranberry": ["cranberries"], "berry": ["berries"], "passionfruit": ["passion fruit"],
        "mangosteen": ["mangosteen"], "starfruit": ["carambola"],
        // Bakery, sweets, snacks
        "biscuit": ["biscuit"], "cookie": ["cookie"], "cake": ["cake"], "cake_regular": ["cake"],
        "birthday_cake": ["cake"], "wedding_cake": ["cake"], "cheesecake": ["cheesecake"],
        "cupcake": ["cupcake"], "fruitcake": ["fruitcake"], "gingerbread": ["gingerbread"],
        "muffin": ["muffin"], "donut": ["doughnut"], "croissant": ["croissant"], "bagel": ["bagel"],
        "waffle": ["waffle"], "pie": ["pie"], "chocolate": ["chocolate"],
        "chocolate_chip": ["chocolate chip cookie"], "candy": ["candy"], "ice_cream": ["ice cream"],
        "frozen_dessert": ["ice cream"], "popcorn": ["popcorn"], "cereal": ["cereal"],
        // Dishes
        "pizza": ["pizza"], "pepperoni": ["pepperoni pizza"], "pasta": ["pasta"], "sandwich": ["sandwich"],
        "hamburger": ["hamburger"], "burrito": ["burrito"], "taco": ["taco"], "sushi": ["sushi"],
        "pierogi": ["pierogi"],
        // Drinks
        "coffee": ["coffee"], "tea_drink": ["tea"], "juice": ["orange juice"], "milkshake": ["milk shake"],
        "bubble_tea": ["bubble tea"], "tapioca_pearls": ["tapioca"],
    ]
}
