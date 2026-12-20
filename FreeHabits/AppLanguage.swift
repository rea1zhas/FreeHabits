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


extension HabitFrequency {
    func localizedDisplayName(locale: Locale) -> String {
        switch self {
        case .daily:
            return AppLanguage.text("Every day", locale: locale)
        case .weekdays(let days):
            let sortedDays = days.sorted()
            if sortedDays == [2, 3, 4, 5, 6] { return AppLanguage.text("Weekdays", locale: locale) }
            if sortedDays == [1, 7] { return AppLanguage.text("Weekends", locale: locale) }

            var calendar = Calendar.current
            calendar.locale = locale
            let symbols = calendar.shortWeekdaySymbols
            return sortedDays.filter { (1...symbols.count).contains($0) }
                .map { symbols[$0 - 1] }
                .joined(separator: ", ")
        case .timesPerWeek(let count):
            return AppLanguage.text("\(count) time per week", locale: locale)
        }
    }
}
