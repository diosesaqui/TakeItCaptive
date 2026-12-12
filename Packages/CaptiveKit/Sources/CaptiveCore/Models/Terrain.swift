import Foundation

// MARK: - Terrain

/// SpeakLife's nine terrains (`ThoughtCategory` in SpeakLifeCore), the ground
/// a thought comes in on. Every answer carries one: Claude returns it, the
/// reviewed library files every pair under one, and it drives analytics and
/// the fallback.
///
/// Raw values are English and internal: they are the keys in the library JSON,
/// the proxy's wire format and analytics, so never rename one. Only display
/// text is translated.
public enum Terrain: String, Codable, CaseIterable, Sendable, Hashable {
    case fear
    case condemnation
    case lack
    case rejection
    case sickness
    case inadequacy
    case abandonment
    case confusion
    case lust

    /// The line spoken TO the thing when nothing better is on hand: an empty
    /// library, or a written rebuke that failed review and no reviewed pair in
    /// this terrain. English lines are SpeakLife's `ThoughtCategory.rebuke`,
    /// unchanged. Each one commands the thing, never a person.
    ///
    /// TODO(content-es): native Spanish review of the `es` lines.
    public func builtInRebuke(_ language: AppLanguage) -> String {
        switch language {
        case .en:
            switch self {
            case .fear:         return "Fear, you have no place here. Go, in Jesus' name."
            case .condemnation: return "Shame, you have no claim on me. Go."
            case .lack:         return "Lack, you have no claim on my house. Leave now."
            case .rejection:    return "Rejection, you have no hold on me. Go."
            case .sickness:     return "Sickness, you have no claim on this body. Go."
            case .inadequacy:   return "Every lie about who I am is broken. Go."
            case .abandonment:  return "Despair, you have no claim on my heart. Leave now."
            case .confusion:    return "Confusion, you have no place in my mind. Get out."
            case .lust:         return "Lust, you have no claim on my eyes. Get out."
            }
        case .es:
            switch self {
            case .fear:         return "Miedo, no tienes lugar aquí. Vete, en el nombre de Jesús."
            case .condemnation: return "Vergüenza, no tienes derecho sobre mí. Vete."
            case .lack:         return "Escasez, no tienes derecho sobre mi casa. Vete ya."
            case .rejection:    return "Rechazo, no tienes poder sobre mí. Vete."
            case .sickness:     return "Enfermedad, no tienes derecho sobre este cuerpo. Vete."
            case .inadequacy:   return "Toda mentira sobre quién soy queda rota. Vete."
            case .abandonment:  return "Desesperanza, no tienes derecho sobre mi corazón. Vete ya."
            case .confusion:    return "Confusión, no tienes lugar en mi mente. Fuera."
            case .lust:         return "Lujuria, no tienes derecho sobre mis ojos. Fuera."
            }
        }
    }
}

public extension Topic {
    /// The terrain an onboarding topic lives in, used as the tie-breaker when
    /// the on-device classifier cannot place a sentence. Overthinking sits on
    /// fear because SpeakLife's lexicon files "can't stop thinking", "racing
    /// thoughts" and "spiral" there.
    var terrain: Terrain {
        switch self {
        case .anxiety, .fearOfFuture, .overthinking: return .fear
        case .shame: return .condemnation
        case .healthWorries: return .sickness
        case .moneyWorries: return .lack
        case .relationships: return .rejection
        }
    }
}

// MARK: - Language

/// The two languages the answer engine writes in. The phone's language
/// decides; anything that is not Spanish is English.
public enum AppLanguage: String, Codable, CaseIterable, Sendable, Hashable {
    case en
    case es

    /// The language for this launch.
    ///
    /// The app bundle ships a Spanish localization (the String Catalog's
    /// Spanish column), so `preferredLocalizations` honours both the phone's
    /// language and the iOS per-app language setting, and it wins. A bundle
    /// without Spanish (a test host, for example) falls back to the device's
    /// own preferred languages.
    public static func current(bundle: Bundle = .main,
                               preferredLanguages: [String] = Locale.preferredLanguages) -> AppLanguage {
        if bundle.localizations.contains(where: { $0.lowercased().hasPrefix("es") }),
           let first = bundle.preferredLocalizations.first {
            return from(identifier: first)
        }
        return from(preferredLanguages: preferredLanguages)
    }

    /// The first preferred language decides: "es-US", "es-419" and "es" are
    /// Spanish, everything else (or nothing) is English.
    public static func from(preferredLanguages: [String]) -> AppLanguage {
        guard let first = preferredLanguages.first else { return .en }
        return from(identifier: first)
    }

    /// "es", "es-MX", "es_US" → `.es`; anything else → `.en`.
    public static func from(identifier: String) -> AppLanguage {
        let code = identifier.lowercased()
            .split(whereSeparator: { $0 == "-" || $0 == "_" })
            .first.map(String.init) ?? ""
        return code == "es" ? .es : .en
    }
}
