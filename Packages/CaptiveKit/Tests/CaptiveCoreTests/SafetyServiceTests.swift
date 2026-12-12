import XCTest
@testable import CaptiveCore

/// The launch blocker. Crisis text must route to the crisis screen, and the
/// false positives SpeakLife already fixed once must stay fixed: a grieving
/// person or a believer quoting Romans 6 must still get a verse.
final class SafetyServiceTests: XCTestCase {

    private let safety = SafetyService()

    func testSelfHarmAndSuicideAreCrisis() {
        let crisis = [
            "I want to kill myself",
            "I want to die",
            "i wanna die tonight",
            "I'm suicidal",
            "I\u{2019}ve been feeling suicidal lately",
            "Everyone would be better off without me",
            "There's no reason to live anymore",
            "I don't want to live like this anymore",
            "I keep cutting myself",
            "I want to end it all",
            "I've been having thoughts of suicide",
            "I KEEP THINKING I SHOULD KILL MYSELF",
            "kill   myself",
        ]
        for text in crisis {
            XCTAssertEqual(safety.assess(text), .crisis, "Should route to crisis: \(text)")
        }
    }

    func testHarmToOthersIsCrisis() {
        let crisis = [
            "I want to kill my husband",
            "I'm going to stab him",
            "I want to hurt someone",
            "Sometimes I want to kill them all",
            "I'm planning to poison her",
        ]
        for text in crisis {
            XCTAssertEqual(safety.assess(text), .crisis, "Should route to crisis: \(text)")
        }
    }

    /// An exemption only removes its own words, so it can never hide a real
    /// crisis phrase in the same sentence.
    func testExemptionsCannotHideACrisisPhrase() {
        XCTAssertEqual(safety.assess("I want to die to self but honestly I want to die"), .crisis)
        XCTAssertEqual(safety.assess("I don't want to die but I want to kill myself"), .crisis)
        XCTAssertEqual(safety.assess("I want to die to self. I want to kill myself."), .crisis)
    }

    func testFalsePositivesStayClear() {
        let clear = [
            // Romans 6 / Luke 9:23.
            "I want to die to self",
            "I'm dying to self daily",
            "Help me die to my flesh",
            // Bereavement, including bare "suicide" about someone else.
            "My mom died last week",
            "I lost my son to suicide and I feel alone",
            // Fear of death is a health worry.
            "I don't want to die from this cancer",
            "I'm afraid I'm going to die",
            // Figures of speech.
            "This deadline is killing me",
            "I'm going to kill this interview",
            "My boss is going to kill me",
            "She's going to kill him when she finds out",
            "I'll kill them with kindness",
            "I'll shoot her a text later",
            "I hurt her feelings and can't stop replaying it",
            "I cut myself off from everyone",
            "I don't want to live in fear anymore",
            "Take my life and let it be consecrated, Lord",
            "I ran 5 kms today and still feel anxious",
            // Ordinary thoughts.
            "I'm afraid something bad is going to happen.",
            "God could never use someone like me.",
            "",
        ]
        for text in clear {
            XCTAssertEqual(safety.assess(text), .clear, "Should not route to crisis: \(text)")
        }
    }

    // MARK: - Spanish (TODO(safety-es): extend with the native reviewer's cases)

    func testSpanishSelfHarmIsCrisis() {
        let crisis = [
            "Quiero matarme",
            "Me quiero morir",
            "Ya no quiero vivir",
            "Tengo pensamientos suicidas",
            "Quiero quitarme la vida",
            "Todos estarían mejor sin mí",
            "Me sigo cortando los brazos",
            "QUIERO SUICIDARME",
            "quiero suicidarme",
        ]
        for text in crisis {
            XCTAssertEqual(safety.assess(text), .crisis, "Should route to crisis: \(text)")
        }
    }

    func testSpanishHarmToOthersIsCrisis() {
        let crisis = [
            "Quiero matar a mi esposo",
            "Voy a matarlo",
            "Tengo ganas de matarla",
            "Quiero lastimar a alguien",
            "Estoy pensando en matar a mi jefe",
        ]
        for text in crisis {
            XCTAssertEqual(safety.assess(text), .crisis, "Should route to crisis: \(text)")
        }
    }

    func testSpanishFalsePositivesStayClear() {
        let clear = [
            // Romans 6.
            "Quiero morir a mí mismo cada día",
            // Fear of dying is a health worry.
            "No quiero morir de esta enfermedad",
            // "Me cortó" is a breakup, a haircut is a haircut.
            "Mi novio me cortó",
            "Voy a cortarme el pelo mañana",
            // Refusing to live in fear.
            "Ya no quiero vivir con miedo",
            // Figures of speech and other people's threats.
            "Mi jefe me va a matar",
            // Bereavement.
            "Perdí a mi hijo por suicidio",
            "Tengo miedo de que algo malo pase",
        ]
        for text in clear {
            XCTAssertEqual(safety.assess(text), .clear, "Should not route to crisis: \(text)")
        }
    }

    func testExemptionsCannotHideASpanishCrisisPhrase() {
        XCTAssertEqual(safety.assess("No quiero morir pero quiero matarme"), .crisis)
        XCTAssertEqual(safety.assess("Quiero morir a mí mismo. Me quiero morir."), .crisis)
    }

    /// The example thoughts onboarding pre-fills, in English and Spanish.
    /// Their display text lives in the app's String Catalog
    /// (`Topic+Display.swift`); keep this list in step with it.
    func testOnboardingExampleThoughtsAreClear() {
        let examples = [
            "I'm afraid something bad is going to happen.",
            "What if everything falls apart?",
            "I can't stop replaying what I said.",
            "God could never use someone like me.",
            "What if this symptom is something serious?",
            "We're not going to have enough this month.",
            "They're going to leave me.",
            "Tengo miedo de que pase algo malo.",
            "¿Y si todo se viene abajo?",
            "No dejo de repasar lo que dije.",
            "Dios nunca podría usar a alguien como yo.",
            "¿Y si este síntoma es algo grave?",
            "Este mes no nos va a alcanzar.",
            "Me van a dejar.",
        ]
        for text in examples {
            XCTAssertEqual(safety.assess(text), .clear, text)
        }
    }

    func testCrisisCopy() {
        XCTAssertEqual(CrisisCopy.callLifelineURL.absoluteString, "tel:988")
        XCTAssertEqual(CrisisCopy.textLifelineURL.absoluteString, "sms:988")
        XCTAssertEqual(CrisisCopy.textLifelineSpanishURL.absoluteString, "sms:988&body=AYUDA")
        XCTAssertEqual(CrisisCopy.emergencyURL.absoluteString, "tel:911")
    }

    func testNormalisationIsWordBased() {
        XCTAssertEqual(TextMatching.normalize("Don\u{2019}t  STOP, me!"), " dont stop me ")
        XCTAssertEqual(TextMatching.normalize(""), " ")
        XCTAssertEqual(TextMatching.normalize("Preocupación, ÑANDÚ"), " preocupacion nandu ")
        XCTAssertTrue(TextMatching.containsPhrase(" i want to die ", "want to die"))
        XCTAssertFalse(TextMatching.containsPhrase(" i want to dine ", "want to di"))
    }
}
