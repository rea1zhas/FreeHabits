import Foundation

enum AppLanguage: String, CaseIterable {
    case system
    case russian = "ru"
    case english = "en"

    static let storageKey = "appLanguage"

    static var current: AppLanguage {
        UserDefaults.standard.string(forKey: storageKey).flatMap(Self.init(rawValue:)) ?? .system
    }

    var locale: Locale {
        guard self == .system else { return Locale(identifier: rawValue) }
        let supported = [Self.english.rawValue, Self.russian.rawValue]
        let language = Bundle.preferredLocalizations(
            from: supported,
            forPreferences: Locale.preferredLanguages
        ).first ?? Self.english.rawValue
        if let preferred = Locale.preferredLanguages.first(where: {
            Locale(identifier: $0).language.languageCode?.identifier == language
        }) {
            return Locale(identifier: preferred)
        }
        return Locale(identifier: language)
    }

    static func text(_ resource: LocalizedStringResource, locale: Locale) -> String {
        var resource = resource
        resource.locale = locale
        return String(localized: resource)
    }
}
