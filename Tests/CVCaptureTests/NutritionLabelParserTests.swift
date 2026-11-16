import Foundation
import Testing
import CVDomain
@testable import CVCapture

/// All label numbers are TEST VALUES written in the layouts real labels use.
struct NutritionLabelParserTests {
    private func dec(_ text: String) -> Decimal { Decimal(string: text)! }

    @Test func indianFSSAILabelPer100gFirstColumn() throws {
        let label = try #require(NutritionLabelParser.parse(lines: [
            "NUTRITIONAL INFORMATION",
            "Per 100 g  Per Serve (30 g)",
            "Energy (kcal) 502 151",
            "Protein (g) 7.2 2.2",
            "Carbohydrate (g) 60.3 18.1",
            "of which Sugars (g) 22.0 6.6",
            "Total Fat (g) 25.6 7.7",
            "Saturated Fat (g) 12.1 3.6",
            "Dietary Fibre (g) 2.1 0.6",
            "Sodium (mg) 310 93",
        ]))
        #expect(label == ParsedNutritionLabel(
            basis: .per100g, servingSizeGrams: dec("30"), kilocalories: dec("502"),
            protein: dec("7.2"), carbohydrates: dec("60.3"), fat: dec("25.6"), fiber: dec("2.1")
        ))
    }

    @Test func servingColumnFirstPicksSecondColumn() throws {
        let label = try #require(NutritionLabelParser.parse(lines: [
            "Per serve (25g) Per 100g",
            "Energy (kcal) 120 480",
            "Protein (g) 2 8",
            "Carbohydrate (g) 15 60",
            "Fat (g) 6 24",
        ]))
        #expect(label.basis == .per100g)
        #expect(label.kilocalories == dec("480"))
        #expect(label.protein == dec("8"))
        #expect(label.fat == dec("24"))
        #expect(label.servingSizeGrams == dec("25"))
        #expect(label.fiber == nil) // not printed: left for the user, never guessed
    }

    @Test func usNutritionFactsPerServing() throws {
        let label = try #require(NutritionLabelParser.parse(lines: [
            "Nutrition Facts",
            "8 servings per container",
            "Serving size 2/3 cup (55g)",
            "Amount per serving",
            "Calories 230",
            "% Daily Value*",
            "Total Fat 8g 10%",
            "Saturated Fat 1g 5%",
            "Trans Fat 0g",
            "Cholesterol 0mg 0%",
            "Sodium 160mg 7%",
            "Total Carbohydrate 37g 13%",
            "Dietary Fiber 4g 14%",
            "Total Sugars 12g",
            "Protein 3g",
        ]))
        #expect(label == ParsedNutritionLabel(
            basis: .perServing, servingSizeGrams: dec("55"), kilocalories: dec("230"),
            protein: dec("3"), carbohydrates: dec("37"), fat: dec("8"), fiber: dec("4")
        ))
    }

    @Test func euKilojoulesAndKcalOnOneRow() throws {
        let label = try #require(NutritionLabelParser.parse(lines: [
            "Typical values per 100g",
            "Energy 1975kJ/472kcal",
            "Fat 24g",
            "Carbohydrate 56g",
            "Fibre 3.5g",
            "Protein 6.3g",
        ]))
        #expect(label.kilocalories == dec("472"))
        #expect(label.kilocaloriesFromKilojoules == false)
        #expect(label.fiber == dec("3.5"))
    }

    @Test func kilojoulesOnlyIsConvertedAndFlagged() throws {
        let label = try #require(NutritionLabelParser.parse(lines: [
            "Per 100 g",
            "Energy (kJ) 1850",
            "Protein (g) 10",
            "Carbohydrate (g) 70",
        ]))
        #expect(label.kilocalories == dec("442")) // 1850 / 4.184 = 442.16
        #expect(label.kilocaloriesFromKilojoules)
    }

    @Test func decimalCommasThousandsAndOCRSlips() throws {
        let label = try #require(NutritionLabelParser.parse(lines: [
            "Per 100g",
            "Energy 2,100 kJ",
            "Energy 502 kcaI",
            "Protein 7,2 g",
            "Fat O.5 g",
            "Carbohydrate 1O g",
        ]))
        #expect(label.kilocalories == dec("502"))
        #expect(label.protein == dec("7.2"))
        #expect(label.fat == dec("0.5"))
        #expect(label.carbohydrates == dec("10"))
    }

    @Test func milligramMacrosAreConverted() throws {
        let label = try #require(NutritionLabelParser.parse(lines: ["Per 100 g", "Protein 500 mg", "Fat 2 g"]))
        #expect(label.protein == dec("0.5"))
    }

    @Test func secondColumnWithOnlyOneNumberIsNotGuessed() throws {
        let label = try #require(NutritionLabelParser.parse(lines: [
            "Per serve (30 g) Per 100 g",
            "Energy (kcal) 151 502",
            "Protein (g) 7.2", // OCR lost a cell: refuse rather than pick the wrong column
            "Fat (g) 7.7 25.6",
        ]))
        #expect(label.protein == nil)
        #expect(label.fat == dec("25.6"))
    }

    @Test(arguments: [
        [String](),
        ["Ingredients: wheat flour, sugar, palm oil"],
        ["Best before 12 months", "MRP Rs 30", "Net wt 100 g"],
        ["Protein 3g"], // a single field is not a nutrition table
    ])
    func nonLabelTextReturnsNil(lines: [String]) {
        #expect(NutritionLabelParser.parse(lines: lines) == nil)
    }

    @Test func percentDailyValuesAreIgnored() {
        #expect(NutritionLabelParser.numbers(in: "total fat 8g 10%").map(\.value) == [dec("8")])
    }
}

struct TextLayoutTests {
    @Test func cellsOnTheSameRowAreJoinedLeftToRight() {
        let fragments = [
            TextFragment(text: "7.2", minX: 0.6, minY: 0.70, maxX: 0.7, maxY: 0.74),
            TextFragment(text: "Protein (g)", minX: 0.1, minY: 0.705, maxX: 0.4, maxY: 0.745),
            TextFragment(text: "2.2", minX: 0.8, minY: 0.70, maxX: 0.9, maxY: 0.74),
            TextFragment(text: "Energy (kcal)", minX: 0.1, minY: 0.80, maxX: 0.4, maxY: 0.84),
            TextFragment(text: "502", minX: 0.6, minY: 0.80, maxX: 0.7, maxY: 0.84),
            TextFragment(text: "  ", minX: 0.1, minY: 0.1, maxX: 0.2, maxY: 0.14),
        ]
        #expect(TextLayout.lines(from: fragments) == ["Energy (kcal) 502", "Protein (g) 7.2 2.2"])
    }
}

struct GTINTests {
    @Test(arguments: [
        ("4006381333931", "04006381333931"), // EAN-13
        ("036000291452", "00036000291452"),  // UPC-A
        ("96385074", "00000096385074"),      // EAN-8
        ("4006-381 333931", "04006381333931"),
    ])
    func validCodesNormalizeToGTIN14(input: String, gtin14: String) throws {
        #expect(try #require(GTIN(input)).gtin14 == gtin14)
    }

    @Test(arguments: ["4006381333932", "12345", "40063813339311", "abcdefghijklm", "", "٤٠٠٦٣٨١٣٣٣٩٣١"])
    func invalidCodesAreRejected(input: String) {
        #expect(GTIN(input) == nil)
    }

    @Test func descriptionIsEAN13ForRetailCodes() throws {
        #expect(try #require(GTIN("036000291452")).description == "0036000291452")
        #expect(try #require(GTIN("4006381333931")).description == "4006381333931")
    }
}

struct NumberTokenTests {
    @Test func fractionsAreNotReadAsNumbersButSlashSeparatedUnitsAre() {
        #expect(NutritionLabelParser.numbers(in: "serving size 2/3 cup (55g)").map(\.text) == ["55g"])
        #expect(NutritionLabelParser.numbers(in: "energy 1975kj/472kcal").map(\.unit) == ["kj", "kcal"])
    }
}
