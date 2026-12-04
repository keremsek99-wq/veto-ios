import CoreText
import SwiftUI

/// VETO brand tokens (design system "VETO", dark theme first).
/// Contrast on surface0: ink 17.1:1, inkMuted 8.3:1, inkFaint 6.1:1, veto 6.5:1, trust 10.3:1.
enum Theme {
    // Surfaces
    static let surface0 = Color(hex: 0x07080B)
    static let surface100 = Color(hex: 0x13151C)
    static let surface200 = Color(hex: 0x1C1F28)
    static let line = Color(hex: 0x37383C)
    static let controlBorder = Color(hex: 0x666A78)

    // Text
    static let ink = Color(hex: 0xF1EDE4)
    static let inkMuted = Color(hex: 0xA3A7B3)
    static let inkFaint = Color(hex: 0x8A8E99)

    // Signals: VETO = stop, the planted flaw. TRUST = approve, the machine side.
    static let veto = Color(hex: 0xFF5B2E)
    static let vetoSoft = Color(hex: 0x341F1F)
    static let onVeto = Color(hex: 0x0A0B0F)
    static let trust = Color(hex: 0x3CC8F5)
    static let trustSoft = Color(hex: 0x12303B)
    static let miss = Color(hex: 0x6F7380)

    // Light theme, used by the share card.
    static let paper = Color(hex: 0xFBF9F4)
    static let paperGround = Color(hex: 0xF4F1EA)
    static let paperInk = Color(hex: 0x0A0B0F)
    static let paperMuted = Color(hex: 0x4B4C53)
    static let paperVetoInk = Color(hex: 0xB8320C)
    static let paperMiss = Color(hex: 0x8C857A)

    enum DisplayWeight {
        case semibold, bold, extraBold, black

        var postScriptName: String {
            switch self {
            case .semibold: return "Unbounded-SemiBold"
            case .bold: return "Unbounded-Bold"
            case .extraBold: return "Unbounded-ExtraBold"
            case .black: return "Unbounded-Black"
            }
        }

        var fallback: Font.Weight {
            switch self {
            case .semibold: return .semibold
            case .bold: return .bold
            case .extraBold: return .heavy
            case .black: return .black
            }
        }
    }

    /// Unbounded: scores, headlines and the VETO/TRUST buttons.
    static func display(_ size: CGFloat, _ weight: DisplayWeight = .bold, relativeTo style: Font.TextStyle = .title) -> Font {
        if FontRegistry.available {
            return .custom(weight.postScriptName, size: size, relativeTo: style)
        }
        return .system(size: size, weight: weight.fallback)
    }

    /// JetBrains Mono: tags and numbers.
    static func mono(_ size: CGFloat, bold: Bool = false, relativeTo style: Font.TextStyle = .caption) -> Font {
        if FontRegistry.available {
            return .custom(bold ? "JetBrainsMonoRoman-Bold" : "JetBrainsMonoRoman-Regular", size: size, relativeTo: style)
        }
        return .system(size: size, weight: bold ? .semibold : .regular, design: .monospaced)
    }

    /// Instrument Serif italic: at most one line of judgment per screen.
    static func verdict(_ size: CGFloat, relativeTo style: Font.TextStyle = .title2) -> Font {
        if FontRegistry.available {
            return .custom("InstrumentSerif-Italic", size: size, relativeTo: style)
        }
        return .system(size: size, design: .serif).italic()
    }

    /// Body text uses SF Pro so it follows Dynamic Type natively.
    static func text(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
    }

    static func color(for outcome: Outcome?) -> Color {
        guard let outcome else { return surface200 }
        return outcome.isCorrectCall ? veto : miss
    }
}

enum FontRegistry {
    private(set) static var available = false

    static let fileNames = [
        "Unbounded-SemiBold", "Unbounded-Bold", "Unbounded-ExtraBold", "Unbounded-Black",
        "JetBrainsMonoRoman-Regular", "JetBrainsMonoRoman-Bold", "InstrumentSerif-Italic",
    ]

    /// Registers the bundled fonts for this process. Call once at launch.
    static func registerBundledFonts() {
        var ok = true
        for name in fileNames {
            guard let url = Bundle.main.url(forResource: name, withExtension: "ttf") else {
                ok = false
                continue
            }
            var error: Unmanaged<CFError>?
            if !CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error) {
                if let err = error?.takeRetainedValue(),
                   CFErrorGetCode(err) != CTFontManagerError.alreadyRegistered.rawValue {
                    ok = false
                }
            }
        }
        available = ok
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}
