import XCTest
import UIKit
@testable import ExampleTemplate
import SeelWidget

final class TorridThemeTests: XCTestCase {

    func testEveryTextPairMeetsContrast() {
        let c = TorridTheme.make().colors
        let pairs: [(String, UIColor, UIColor)] = [
            ("primary text on primary bg", c.primaryButtonText, c.primaryButtonBackground),
            ("secondary text on secondary bg", c.secondaryButtonText, c.secondaryButtonBackground),
            ("disabled text on disabled bg", c.disabledButtonText, c.disabledButtonBackground),
            ("textPrimary on card", c.textPrimary, c.cardBackground),
            ("textSecondary on card", c.textSecondary, c.cardBackground),
            ("textSecondary on header", c.textSecondary, c.cardHeaderBackground),
            ("textPrimary on header", c.textPrimary, c.cardHeaderBackground),
            ("link on card", c.link, c.cardBackground),
            ("textSecondary on checkout card", c.textSecondary, TorridTheme.checkoutCardBackground),
            ("textPrimary on checkout card", c.textPrimary, TorridTheme.checkoutCardBackground),
        ]
        for (name, fg, bg) in pairs {
            XCTAssertGreaterThanOrEqual(TemplateTestSupport.contrast(fg, bg), 4.5, name)
        }
    }

    func testCheckboxBorderMeetsNonTextContrastOnTheCard() {
        XCTAssertGreaterThanOrEqual(
            TemplateTestSupport.contrast(TorridTheme.checkboxBorder, TorridTheme.checkoutCardBackground), 3.0)
    }

    func testContrastHelperRejectsIdenticalColours() {
        XCTAssertEqual(TemplateTestSupport.contrast(.white, .white), 1.0, accuracy: 0.0001)
    }

    func testCopyAndRadiiMatchTheContract() {
        let theme = TorridTheme.make()
        XCTAssertEqual(theme.checkoutPlusCopy.primaryTitle, "CHECKOUT+ | {total}")
        XCTAssertEqual(theme.checkoutPlusCopy.primarySubtitle, "{subtotal} + {price} {name}")
        XCTAssertEqual(theme.checkoutPlusCopy.disabledTitle, "CHECKOUT+")
        XCTAssertEqual(theme.checkoutPlusCopy.secondaryTitle, "CHECKOUT | {subtotal}")
        XCTAssertEqual(theme.checkoutPlusCopy.defaultProductName, "Protection")
        XCTAssertEqual(theme.buttonCornerRadius, 2)
        XCTAssertEqual(theme.cardCornerRadius, 2)
    }

    func testCardPriceRoundsHalfUpLikeTheSummary() throws {
        let quote = try TemplateTestSupport.quote(price: "1.125")
        XCTAssertEqual(TorridCardParts.priceText(quote), "$1.13")
        XCTAssertTrue(TorridCardParts.titleText(quote, theme: TorridTheme.make()).hasSuffix("$1.13"))
    }
}
