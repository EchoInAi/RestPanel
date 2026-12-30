import Foundation

enum L10n {
    static var language: String {
        let demo = CommandLine.arguments.contains("--preview") || CommandLine.arguments.contains("--smoke-test")
        let preferred = demo ? ProcessInfo.processInfo.environment["RESTPANEL_PREVIEW_LANGUAGE"] : nil
        let identifier = preferred ?? Bundle.main.preferredLocalizations.first ?? Locale.preferredLanguages.first ?? "zh-Hans"
        return identifier.hasPrefix("zh") ? "zh-Hans" : "en"
    }
    static var locale: Locale { Locale(identifier: language) }
    static var bundle: Bundle {
        Bundle.main.path(forResource: language, ofType: "lproj").flatMap(Bundle.init(path:)) ?? .main
    }
    static func string(_ key: String, arguments: [Any]) -> String {
        let format = bundle.localizedString(forKey: key, value: key, table: "Localizable")
        guard !arguments.isEmpty else { return format }
        return String(format: format, locale: locale, arguments: arguments.map { String(describing: $0) as NSString })
    }
}

func L(_ key: String, _ arguments: Any...) -> String { L10n.string(key, arguments: arguments) }
