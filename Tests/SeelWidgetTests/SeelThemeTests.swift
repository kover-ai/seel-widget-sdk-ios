import XCTest
import UIKit
@testable import SeelWidget

final class SeelThemeTests: XCTestCase {

    private func hex(_ color: UIColor) -> String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        XCTAssertTrue(color.getRed(&r, green: &g, blue: &b, alpha: &a))
        func byte(_ v: CGFloat) -> Int { Int((v * 255).rounded()) }
        return String(format: "#%02X%02X%02X%02X", byte(r), byte(g), byte(b), byte(a))
    }

    private func luminance(_ color: UIColor) -> Double {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        func linear(_ c: CGFloat) -> Double {
            let v = Double(c)
            return v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }

    private func contrast(_ a: UIColor, _ b: UIColor) -> Double {
        let la = luminance(a), lb = luminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    private func weight(_ font: UIFont) -> CGFloat {
        let traits = font.fontDescriptor.object(forKey: .traits) as? [UIFontDescriptor.TraitKey: Any]
        return traits?[.weight] as? CGFloat ?? .nan
    }

    func testDefaultColoursMatchTheContract() {
        let c = SeelTheme.default.colors
        XCTAssertEqual(hex(c.accent), "#635BFFFF")
        XCTAssertEqual(hex(c.primaryButtonBackground), "#000000FF")
        XCTAssertEqual(hex(c.primaryButtonText), "#FFFFFFFF")
        XCTAssertEqual(hex(c.secondaryButtonBackground), "#FFFFFFFF")
        XCTAssertEqual(hex(c.secondaryButtonText), "#000000FF")
        XCTAssertEqual(hex(c.secondaryButtonBorder), "#000000FF")
        XCTAssertEqual(hex(c.disabledButtonBackground), "#6B6B6BFF")
        XCTAssertEqual(hex(c.disabledButtonText), "#FFFFFFFF")
        XCTAssertEqual(hex(c.textPrimary), "#000000FF")
        XCTAssertEqual(hex(c.textSecondary), "#5C5F62FF")
        XCTAssertEqual(hex(c.cardBackground), "#FFFFFFFF")
        XCTAssertEqual(hex(c.cardHeaderBackground), "#F4F3FFFF")
        XCTAssertEqual(hex(c.cardBorder), "#E0E4FFFF")
        XCTAssertEqual(hex(c.link), "#4B44C9FF")
    }

    func testDefaultFontsAndRadiiMatchTheContract() {
        let t = SeelTheme.default
        let expected: [(UIFont, CGFloat, UIFont.Weight)] = [
            (t.fonts.title, 12, .bold),
            (t.fonts.body, 14, .regular),
            (t.fonts.caption, 12, .regular),
            (t.fonts.buttonTitle, 14, .medium),
            (t.fonts.buttonSubtitle, 12, .regular),
        ]
        for (font, size, w) in expected {
            XCTAssertEqual(font.pointSize, size)
            XCTAssertEqual(weight(font), w.rawValue, accuracy: 0.001, "\(size)pt")
        }
        XCTAssertEqual(t.buttonCornerRadius, 4)
        XCTAssertEqual(t.cardCornerRadius, 8)
    }

    func testEveryDefaultTextPairMeetsWCAGAA() {
        let c = SeelTheme.default.colors
        let pairs: [(String, UIColor, UIColor)] = [
            ("primaryButtonText on primaryButtonBackground", c.primaryButtonText, c.primaryButtonBackground),
            ("disabledButtonText on disabledButtonBackground", c.disabledButtonText, c.disabledButtonBackground),
            ("textPrimary on cardBackground", c.textPrimary, c.cardBackground),
            ("textSecondary on cardBackground", c.textSecondary, c.cardBackground),
            ("link on cardBackground", c.link, c.cardBackground),
            ("secondaryButtonText on secondaryButtonBackground", c.secondaryButtonText, c.secondaryButtonBackground),
        ]
        for (name, fg, bg) in pairs {
            XCTAssertGreaterThanOrEqual(contrast(fg, bg), 4.5, name)
        }
    }

    func testContrastHelperGivesOneForIdenticalColours() {
        XCTAssertEqual(contrast(.white, .white), 1.0, accuracy: 0.0001)
        XCTAssertEqual(contrast(.black, .white), 21.0, accuracy: 0.0001)
    }

    func testMutatingACopyLeavesTheDefaultUnchanged() {
        let original = SeelTheme.default
        var copy = original
        copy.colors.accent = .red
        copy.fonts.title = .systemFont(ofSize: 30)
        copy.buttonCornerRadius = 20
        copy.cardCornerRadius = 20

        XCTAssertEqual(hex(original.colors.accent), "#635BFFFF")
        XCTAssertEqual(original.fonts.title.pointSize, 12)
        XCTAssertEqual(original.buttonCornerRadius, 4)
        XCTAssertEqual(original.cardCornerRadius, 8)
    }
}
