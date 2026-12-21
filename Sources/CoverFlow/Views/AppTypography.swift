import AppKit
import CoreText
import SwiftUI

/// Typography system modeled on classic Apple Garamond ITC (condensed old-style serif).
/// Automatically uses installed `Apple Garamond` / `ITC Garamond` / `Garamond` if present,
/// and otherwise constructs a genuine 86%-condensed `Hoefler Text` / `Baskerville` serif via CoreText
/// matching Apple Garamond ITC's tall, crisp, classic editorial proportions.
public enum AppTypography {
    private static let resolvedBaseFamily: String? = {
        let preferred = [
            "Apple Garamond",
            "AppleGaramond",
            "ITC Garamond",
            "Garamond Condensed",
            "EB Garamond",
            "Garamond"
        ]
        let available = Set(NSFontManager.shared.availableFontFamilies)
        for name in preferred where available.contains(name) {
            return name
        }
        return nil
    }()

    public static func nsFont(size: CGFloat, bold: Bool = false, italic: Bool = false) -> NSFont {
        // 1. Use authentic Apple Garamond / Garamond if installed on the user's Mac
        if let family = resolvedBaseFamily {
            var traits: NSFontTraitMask = []
            if bold { traits.insert(.boldFontMask) }
            if italic { traits.insert(.italicFontMask) }
            if let font = NSFontManager.shared.font(withFamily: family, traits: traits, weight: bold ? 9 : 5, size: size) {
                if family.lowercased().contains("apple") || family.lowercased().contains("condensed") {
                    return font
                }
                return condensedCopy(of: font, scaleX: 0.87)
            }
        }

        // 2. Fallback: Apple's Hoefler Text (commissioned by Apple as Garamond successor) condensed to Apple Garamond ITC proportions
        let postScriptName: String
        switch (bold, italic) {
        case (true, true): postScriptName = "HoeflerText-BlackItalic"
        case (true, false): postScriptName = "HoeflerText-Black"
        case (false, true): postScriptName = "HoeflerText-Italic"
        case (false, false): postScriptName = "HoeflerText-Regular"
        }

        if let base = NSFont(name: postScriptName, size: size) ?? NSFont(name: "Baskerville", size: size) {
            // Note: HoeflerText-Black is slightly heavier than Garamond Bold; for medium-bold UI titles
            // we use Baskerville-SemiBold / HoeflerText-Regular with subtle condensation for crisp elegance
            if bold, let baskSemi = NSFont(name: "Baskerville-SemiBold", size: size) {
                return condensedCopy(of: baskSemi, scaleX: 0.86)
            }
            return condensedCopy(of: base, scaleX: 0.86)
        }

        return NSFont.systemFont(ofSize: size, weight: bold ? .semibold : .regular)
    }

    private static func condensedCopy(of font: NSFont, scaleX: CGFloat) -> NSFont {
        var matrix = CGAffineTransform(scaleX: scaleX, y: 1.0)
        let ctFont = CTFontCreateCopyWithAttributes(font as CTFont, font.pointSize, &matrix, nil)
        return ctFont as NSFont
    }

    public static func font(_ size: CGFloat, bold: Bool = false, italic: Bool = false) -> Font {
        Font(nsFont(size: size, bold: bold, italic: italic))
    }

    public static func monoDigits(_ size: CGFloat, bold: Bool = false) -> Font {
        Font(nsFont(size: size, bold: bold)).monospacedDigit()
    }
}
