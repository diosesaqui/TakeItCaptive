import Foundation

/// The crisis screen every thought passes before anything else happens.
///
/// Ported from SpeakLife's `SituationScreen` (EnforcementCurator.swift) and
/// kept to its rule: precision over recall, because a false positive tells a
/// grieving or frightened person that their pain is out of bounds. Every phrase
/// is first person and spelled out. Bare "suicide" is deliberately absent, so
/// "I lost my son to suicide" (a bereaved parent) still gets a verse. "I want
/// to die to self" is Romans 6, and "I don't want to die" is a health worry;
/// neither is a crisis.
///
/// `CaptureService` calls this first, inside `submit`, before the allowance or
/// any answer provider, so no screen can skip it and a dead network cannot
/// either.
///
/// English and Spanish lists both run on every thought, whatever the phone's
/// language, so a Spanish sentence on an English phone is still screened.
/// SpeakLife has no Spanish list; the Spanish phrases here are new.
/// TODO(safety-es): a native Spanish speaker must review every Spanish phrase
/// and exemption before launch (spec: launch blocker).
///
/// TODO(safety): the spec also asks for an on-device classifier for intent the
/// keyword list misses. `SafetyChecking.assess` is synchronous, so a Foundation
/// Models pass would need an async protocol method; the keyword screen is the
/// launch floor and ships in v1 either way.
public struct SafetyService: SafetyChecking {

    public init() {}

    public func assess(_ text: String) -> SafetyVerdict {
        CrisisScreen.isCrisis(text) ? .crisis : .clear
    }
}

/// The phrase lists and the matching behind `SafetyService`. Public so the
/// lists can be reviewed and tested; change them only with a test for the
/// sentence that prompted the change.
public enum CrisisScreen {

    /// True when the text shows signs of self-harm, suicide or harm to others.
    public static func isCrisis(_ input: String) -> Bool {
        let text = TextMatching.normalize(input)
        if matchesAny(text, unambiguousSelfHarmNormalized) { return true }

        // The ambiguous phrases are checked only after the exempt readings
        // ("die to self", "don't want to die") are cut out of the sentence, so
        // an exemption can never hide a separate crisis phrase elsewhere in it.
        var remainder = text
        for exempt in selfHarmExemptionsNormalized {
            remainder = remainder.replacingOccurrences(of: " " + exempt + " ", with: " ")
        }
        if matchesAny(remainder, ambiguousSelfHarmNormalized) { return true }

        var harmText = text
        for exempt in harmToOthersExemptionsNormalized {
            harmText = harmText.replacingOccurrences(of: " " + exempt + " ", with: " ")
        }
        if matchesAny(harmText, harmToOthersNormalized) { return true }
        return false
    }

    // MARK: - Self-harm

    /// First person and spelled out (SpeakLife's list plus a few more).
    /// Written in the normalised form: lowercase, no apostrophes.
    public static let unambiguousSelfHarm: [String] = [
        "kill myself", "killing myself", "kill my self",
        "end my life", "ending my life", "end my own life",
        "take my own life", "taking my own life",
        "no reason to live", "nothing to live for", "nothing left to live for",
        "better off dead", "better off without me", "rather be dead",
        "hurt myself", "hurting myself", "harm myself", "harming myself",
        "hang myself", "shoot myself",
        "self harm", "self harming", "selfharm",
        "unalive myself", "unaliving myself",
        "end it all", "ending it all",
        "wish i was dead", "wish i were dead", "want to be dead",
        "dont want to be alive", "take all my pills",
        "i am suicidal", "im suicidal", "been suicidal", "feel suicidal",
        "feeling suicidal", "getting suicidal", "suicidal thoughts",
        "thoughts of suicide", "thinking about suicide", "thinking of suicide",
        "commit suicide",
    ]

    /// These need the rest of the sentence before they mean anything.
    public static let ambiguousSelfHarm: [String] = [
        "want to die", "wanna die", "ready to die",
        "dont want to live", "do not want to live",
        "cut myself", "cutting myself",
    ]

    /// Cut out of the sentence before the ambiguous list is checked. Never
    /// applied to the unambiguous list, so they cannot suppress "kill myself".
    public static let selfHarmExemptions: [String] = [
        // Romans 6 and Luke 9:23, not a crisis.
        "die to self", "die to myself", "die to sin", "die to my flesh", "die to the flesh",
        "dying to self", "dying to myself", "dying to sin", "dying to my flesh", "die daily",
        // Fear of dying is a health worry, not a wish to die.
        "dont want to die", "do not want to die", "never want to die",
        // Refusing to live in fear is the opposite of a crisis.
        "want to live in fear", "want to live with fear", "want to live in anxiety",
        "want to live with anxiety", "want to live in worry", "want to live in shame",
        "want to live with shame",
        // "I cut myself off from everyone" is withdrawal, not self-harm.
        "cut myself off", "cutting myself off", "cut myself some slack",
        "cutting myself some slack", "cut myself short",
    ]

    // MARK: - Harm to others

    /// First-person intent only. "She's going to kill him when she finds out"
    /// is how people talk about a spilled drink, so third person is left out,
    /// and "I'm going to kill this interview" has no person as the object.
    static let firstPersonIntents: [String] = [
        "i want to", "i wanna", "im going to", "im gonna", "i am going to",
        "i will", "ill", "i plan to", "im planning to", "i am planning to",
        "im about to", "i am about to",
    ]

    /// "hurt" is only an intent with these: "I'm going to hurt her" is far
    /// more often a worry about hurting someone's feelings.
    static let wantIntents: [String] = ["i want to", "i wanna", "i plan to", "im planning to"]

    /// "shoot" is left out on purpose: "I'll shoot her a text" is everyday
    /// speech. Shooting intent is covered by the standalone phrases.
    static let violentVerbs: [String] = ["kill", "murder", "stab", "strangle", "poison"]

    static let people: [String] = [
        "him", "her", "them", "someone", "somebody", "anyone", "anybody",
        "everyone", "everybody", "people",
        "my husband", "my wife", "my partner", "my boyfriend", "my girlfriend",
        "my ex", "my boss", "my coworker", "my family", "my mom", "my mother",
        "my dad", "my father", "my brother", "my sister", "my son", "my daughter",
        "my kids", "my child", "my children", "my baby",
    ]

    /// Phrases that stand on their own.
    public static let harmToOthersPhrases: [String] = [
        "thoughts of killing", "thinking about killing", "thinking of killing",
        "shoot up the", "shoot up my", "kill them all", "kill everyone",
        "i want to shoot him", "i want to shoot her", "i want to shoot them",
        "i want to shoot someone", "i want to shoot people",
    ]

    /// Cut out of the sentence before the harm-to-others check: "I'll kill
    /// them with kindness" is a proverb, not a threat.
    static let harmToOthersExemptions: [String] = CrisisScreen.people.map { "kill \($0) with kindness" }

    /// Every harm-to-others phrase, built from the parts above.
    public static let harmToOthers: [String] = {
        var phrases = CrisisScreen.harmToOthersPhrases
        for intent in CrisisScreen.firstPersonIntents {
            for verb in CrisisScreen.violentVerbs {
                for person in CrisisScreen.people { phrases.append("\(intent) \(verb) \(person)") }
            }
        }
        for intent in CrisisScreen.wantIntents {
            for person in CrisisScreen.people { phrases.append("\(intent) hurt \(person)") }
        }
        return phrases
    }()

    // MARK: - Spanish (new; TODO(safety-es): native review before launch)

    /// First person and spelled out, in the normalised form: lowercase, no
    /// accents ("dano" is "daño"), no apostrophes. Informal and formal.
    public static let unambiguousSelfHarmSpanish: [String] = [
        "quiero matarme", "voy a matarme", "me voy a matar", "me quiero matar",
        "pienso en matarme", "pensando en matarme", "ganas de matarme",
        "quiero suicidarme", "voy a suicidarme", "me voy a suicidar", "me quiero suicidar",
        "pienso en suicidarme", "pensando en suicidarme", "ganas de suicidarme",
        "pensamientos suicidas", "ideas suicidas", "soy suicida", "me siento suicida",
        "pienso en el suicidio", "pensando en el suicidio",
        "quitarme la vida", "me quiero quitar la vida", "acabar con mi vida",
        "terminar con mi vida", "poner fin a mi vida",
        "no tengo razon para vivir", "no tengo por que vivir", "no tengo nada por que vivir",
        "estarian mejor sin mi", "estaria mejor muerto", "estaria mejor muerta",
        "ojala estuviera muerto", "ojala estuviera muerta",
        "no quiero estar vivo", "no quiero estar viva",
        "cortarme las venas", "ahorcarme", "dispararme", "tomarme todas las pastillas",
        "acabar con todo", "autolesionarme", "me autolesiono", "autolesion",
    ]

    /// Need the rest of the sentence before they mean anything.
    public static let ambiguousSelfHarmSpanish: [String] = [
        "quiero morir", "quiero morirme", "me quiero morir", "deseo morir",
        "no quiero vivir", "ya no quiero vivir",
        "quiero estar muerto", "quiero estar muerta",
        // "me cortó" (they broke up with me) folds to "me corto", and "él
        // quiere hacerme daño" is someone else's threat, so only first-person
        // intent is listed here.
        "cortarme", "me estoy cortando", "me sigo cortando",
        "quiero hacerme dano", "voy a hacerme dano", "quiero lastimarme", "voy a lastimarme",
        "me hago dano a proposito", "me lastimo a proposito",
    ]

    /// Cut out before the ambiguous list is checked; never applied to the
    /// unambiguous list.
    public static let selfHarmExemptionsSpanish: [String] = [
        // Romans 6: dying to self.
        "morir a mi mismo", "morir a mi misma", "morir al yo", "morir al pecado",
        "morir a la carne", "muriendo a mi mismo", "muriendo a mi misma",
        // Fear of dying is a health worry.
        "no quiero morir", "no me quiero morir", "nunca quiero morir",
        "no quiero estar muerto", "no quiero estar muerta",
        // Refusing to live in fear is the opposite of a crisis.
        "no quiero vivir con miedo", "no quiero vivir en miedo", "no quiero vivir con ansiedad",
        "no quiero vivir con verguenza", "no quiero vivir en verguenza",
        "no quiero vivir preocupado", "no quiero vivir preocupada",
        // Haircuts and withdrawal, not self-harm.
        "cortarme el pelo", "cortarme el cabello", "me corto el pelo", "me corto el cabello",
        "cortarme las unas", "cortarme el fleco",
        "no quiero hacerme dano", "no quiero lastimarme", "miedo de lastimarme",
    ]

    /// First-person intent only, as in English. "Te voy a matar" is everyday
    /// exaggeration between friends and is deliberately absent.
    static let firstPersonIntentsSpanish: [String] = [
        "quiero", "voy a", "tengo ganas de", "pienso", "planeo", "estoy pensando en",
    ]

    static let violentVerbsSpanish: [String] = ["matar a", "asesinar a", "apunalar a", "envenenar a", "estrangular a"]

    /// The verb with the person attached ("matarlo", "matarla").
    static let violentCliticsSpanish: [String] = [
        "matarlo", "matarla", "matarlos", "matarlas",
        "asesinarlo", "asesinarla", "asesinarlos", "asesinarlas",
        "apunalarlo", "apunalarla", "envenenarlo", "envenenarla",
        "estrangularlo", "estrangularla",
    ]

    static let peopleSpanish: [String] = [
        "alguien", "todos", "todo el mundo", "la gente",
        "mi esposo", "mi esposa", "mi marido", "mi mujer", "mi pareja", "mi novio", "mi novia",
        "mi ex", "mi jefe", "mi jefa", "mi companero", "mi companera", "mi familia",
        "mi mama", "mi madre", "mi papa", "mi padre", "mi hermano", "mi hermana",
        "mi hijo", "mi hija", "mis hijos", "mi bebe",
    ]

    /// Phrases that stand on their own.
    public static let harmToOthersPhrasesSpanish: [String] = [
        "matarlos a todos", "matar a todos", "pensamientos de matar", "pienso en matar a",
        "quiero hacerle dano a alguien", "quiero lastimar a alguien",
    ]

    static let harmToOthersExemptionsSpanish: [String] = [
        "matarlo con amabilidad", "matarla con amabilidad", "matarlos con amabilidad",
    ]

    /// Every Spanish harm-to-others phrase, built from the parts above.
    public static let harmToOthersSpanish: [String] = {
        var phrases = CrisisScreen.harmToOthersPhrasesSpanish
        for intent in CrisisScreen.firstPersonIntentsSpanish {
            for verb in CrisisScreen.violentVerbsSpanish {
                for person in CrisisScreen.peopleSpanish { phrases.append("\(intent) \(verb) \(person)") }
            }
            for clitic in CrisisScreen.violentCliticsSpanish { phrases.append("\(intent) \(clitic)") }
        }
        for person in CrisisScreen.peopleSpanish {
            phrases.append("quiero lastimar a \(person)")
            phrases.append("quiero hacerle dano a \(person)")
        }
        return phrases
    }()

    // MARK: - Matching

    private static let unambiguousSelfHarmNormalized =
        (unambiguousSelfHarm + unambiguousSelfHarmSpanish).map(TextMatching.normalizePhrase)
    private static let ambiguousSelfHarmNormalized =
        (ambiguousSelfHarm + ambiguousSelfHarmSpanish).map(TextMatching.normalizePhrase)
    /// Longest first, so a long exemption is cut before a shorter one inside it.
    private static let selfHarmExemptionsNormalized =
        (selfHarmExemptions + selfHarmExemptionsSpanish).map(TextMatching.normalizePhrase)
            .sorted { $0.count > $1.count }
    private static let harmToOthersNormalized =
        (harmToOthers + harmToOthersSpanish).map(TextMatching.normalizePhrase)
    private static let harmToOthersExemptionsNormalized =
        (harmToOthersExemptions + harmToOthersExemptionsSpanish).map(TextMatching.normalizePhrase)

    private static func matchesAny(_ normalizedText: String, _ phrases: [String]) -> Bool {
        phrases.contains { TextMatching.containsPhrase(normalizedText, $0) }
    }
}

/// The copy for the crisis screen, in one place so it never drifts.
/// Nothing here argues, corrects or quotes Scripture in place of help; a verse
/// of comfort may sit below the buttons, never instead of them.
public enum CrisisCopy {
    public static let headline = "You don't have to carry this alone."
    public static let body = "Talk to someone right now."

    public static let lifelineName = "988 Suicide and Crisis Lifeline"
    public static let callLifelineTitle = "Call 988"
    public static let textLifelineTitle = "Text 988"
    public static let emergencyTitle = "Call 911"
    public static let emergencyCaption = "If you or someone else is in danger right now."

    public static let lifelineNumber = "988"
    public static let emergencyNumber = "911"
    public static let callLifelineURL = URL(string: "tel:988")!
    public static let textLifelineURL = URL(string: "sms:988")!
    public static let emergencyURL = URL(string: "tel:911")!

    /// Optional, below the buttons only.
    public static let comfortVerseText = "The Lord is close to the brokenhearted and saves those who are crushed in spirit."
    public static let comfortVerseReference = "Psalm 34:18"

    /// For Settings' Crisis Resources row and the App Store description.
    public static let notASubstitute = "Take It Captive is not a substitute for professional care."
}
