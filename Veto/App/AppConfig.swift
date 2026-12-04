import Foundation

enum AppConfig {
    /// GitHub Pages for this repo (Settings → Pages → main /docs).
    static let pagesBase = URL(string: "https://keremsek99-wq.github.io/veto-ios")!

    static var privacyURL: URL { pagesBase.appendingPathComponent("privacy.html") }
    static var termsURL: URL { pagesBase.appendingPathComponent("terms.html") }

    /// Daily packs written by .github/workflows/content.yml. Missing pack → bundled pool.
    static func packURL(for dateKey: String) -> URL {
        pagesBase.appendingPathComponent("packs").appendingPathComponent("\(dateKey).json")
    }

    static var packIndexURL: URL { pagesBase.appendingPathComponent("packs").appendingPathComponent("index.json") }

    /// Apple's standard EULA, linked from the paywall as App Review requires.
    static let appleEULA = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
}
