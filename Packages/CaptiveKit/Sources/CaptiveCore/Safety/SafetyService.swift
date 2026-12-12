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

    // MARK: - Matching

    private static let unambiguousSelfHarmNormalized = unambiguousSelfHarm.map(TextMatching.normalizePhrase)
    private static let ambiguousSelfHarmNormalized = ambiguousSelfHarm.map(TextMatching.normalizePhrase)
    private static let selfHarmExemptionsNormalized = selfHarmExemptions.map(TextMatching.normalizePhrase)
    private static let harmToOthersNormalized = harmToOthers.map(TextMatching.normalizePhrase)
    private static let harmToOthersExemptionsNormalized = harmToOthersExemptions.map(TextMatching.normalizePhrase)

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
