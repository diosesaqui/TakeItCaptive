import Foundation

/// Sorts a thought into one of the nine terrains on device, with no model.
/// The library fallback uses it when Claude cannot answer.
///
/// Ported from SpeakLife's `TerrainLexicon` (SpeakLifeServices): it scores
/// every terrain and takes the highest instead of the first keyword that
/// fires, and a key's weight is its length, so a specific phrase ("test
/// results") outranks a stray short word. Single-word keys match when a word
/// in the thought starts with them ("anxiet" catches anxiety and anxious; "ill"
/// can never match "still"). Multi-word keys match whole words.
///
/// English keys are SpeakLife's, unchanged. The Spanish keys are new and
/// written for how people type in Spanish (TODO(content-es): native review).
/// Both lexicons always run, so a Spanish sentence typed on an English phone
/// still lands in the right terrain. The library's own pair keywords join the
/// lexicon, so new content widens what the classifier recognises.
public struct TerrainClassifier: Sendable {

    /// Keys per terrain, already normalised (lowercase, accents folded, no
    /// apostrophes).
    private let lexicon: [Terrain: [String]]

    public init(library: AnswerLibrary? = nil) {
        var merged: [Terrain: [String]] = [:]
        for terrain in Terrain.allCases {
            var keys = (Self.englishLexicon[terrain] ?? []) + (Self.spanishLexicon[terrain] ?? [])
            if let library {
                for pair in library.pairs(in: terrain) {
                    keys.append(contentsOf: pair.keywords.en)
                    keys.append(contentsOf: pair.keywords.es)
                }
            }
            var seen = Set<String>()
            merged[terrain] = keys
                .map(TextMatching.normalizePhrase)
                .filter { !$0.isEmpty && seen.insert($0).inserted }
        }
        self.lexicon = merged
    }

    /// The best terrain, or nil when nothing matched at all, so a caller can
    /// tell "this is about the body" from "no idea". Ties go to the preferred
    /// terrains in order, then `Terrain.allCases` order, so the same sentence
    /// always lands in the same place.
    public func classify(_ text: String, preferred: [Terrain] = []) -> Terrain? {
        let scored = scores(for: text)
        let best = scored.values.max() ?? 0
        guard best > 0 else { return nil }
        let tied = Set(scored.filter { $0.value == best }.map(\.key))
        for terrain in preferred + Terrain.allCases where tied.contains(terrain) {
            return terrain
        }
        return nil
    }

    /// `classify`, or when nothing matched, the first preferred terrain, then
    /// SpeakLife's low-confidence terrain: identity (`.inadequacy`), which is
    /// true of the speaker whatever the thought was.
    public func terrain(for text: String, preferred: [Terrain]) -> Terrain {
        classify(text, preferred: preferred) ?? preferred.first ?? .inadequacy
    }

    /// Every terrain's score (sum of matched key lengths). Zero means no match.
    public func scores(for text: String) -> [Terrain: Int] {
        let normalized = TextMatching.normalize(text)
        let words = TextMatching.words(ofNormalized: normalized)
        var result: [Terrain: Int] = [:]
        for terrain in Terrain.allCases {
            var score = 0
            for key in lexicon[terrain] ?? [] where Self.matches(key, normalized: normalized, words: words) {
                score += key.count
            }
            result[terrain] = score
        }
        return result
    }

    /// The score of one pair's keywords against a thought, for ranking pairs.
    static func keywordScore(_ keywords: [String], normalized: String, words: [String]) -> Int {
        var score = 0
        for key in keywords {
            let k = TextMatching.normalizePhrase(key)
            if !k.isEmpty, matches(k, normalized: normalized, words: words) { score += k.count }
        }
        return score
    }

    static func matches(_ key: String, normalized: String, words: [String]) -> Bool {
        if key.contains(" ") {
            return TextMatching.containsPhrase(normalized, key)
        }
        return words.contains { $0.hasPrefix(key) }
    }

    // MARK: - English (SpeakLife's TerrainLexicon, unchanged)

    static let englishLexicon: [Terrain: [String]] = [
        .fear: [
            "afraid", "scared", "fear", "terrif", "panic", "anxiet", "anxious",
            "worry", "worried", "dread", "nervous", "frighten", "spiral",
            "what if", "worst case", "something bad", "going to happen",
            "can't stop thinking", "racing thoughts", "on edge", "freaking out",
            "overwhelm", "catastroph", "danger", "unsafe", "threat",
        ],
        .sickness: [
            "sick", "ill", "illness", "disease", "cancer", "tumor", "covid",
            "flu", "virus", "infection", "diagnos", "symptom", "chronic",
            "pain", "hurting", "hospital", "doctor", "surgery", "medicat",
            "medicine", "chemo", "test results", "scan", "biopsy",
            // "relapse" lives with condemnation: people type it about addiction.
            "remission", "not getting better", "my body", "my health",
            "won't heal", "never heal", "dying", "terminal", "condition",
            "coming back", "flare up", "immune", "blood pressure", "diabet",
        ],
        .lack: [
            "money", "broke", "bills", "rent", "afford", "debt", "owe",
            "paycheck", "income", "poverty", "poor", "provide", "provision",
            "can't pay", "not enough money", "behind on", "eviction",
            "lost my job", "laid off", "unemploy", "savings", "bankrupt",
            "financ", "cost", "expensive", "make ends meet",
        ],
        .rejection: [
            "nobody wants", "no one wants", "unwanted", "left out", "left me",
            "unloved", "no one cares", "nobody cares", "ignored", "invisible",
            "don't belong", "doesn't want me", "rejected", "rejection",
            "unlikable", "too much for", "not wanted", "pushed away",
            "everyone leaves", "always leave", "abandoned me", "betrayed",
            "cheated", "dumped", "broke up",
        ],
        .condemnation: [
            "guilt", "guilty", "shame", "ashamed", "dirty", "unforgiv",
            "too far gone", "messed up", "screwed up", "ruined", "disappoint",
            "punish", "unworthy", "not worthy", "deserve", "my past",
            "what i did", "can't forgive", "condemn", "judged", "bad person",
            "hypocrite", "keep sinning", "keep falling",
            // Addiction belongs with grace: shame is underneath every compulsion.
            "relapse", "addict", "alcohol", "drinking", "drunk", "drugs",
            "sober", "sobriety", "using again", "clean time", "compulsion",
            "can't stop drinking", "withdrawal", "one more drink",
        ],
        .inadequacy: [
            "not good enough", "not enough", "worthless", "useless", "failure",
            "failing", "loser", "stupid", "dumb", "imposter", "fraud",
            "can't do it", "not smart", "not capable", "incompeten",
            "everyone else is better", "behind everyone", "waste", "pathetic",
            "amount to", "never be", "not cut out", "inadequate", "weak",
        ],
        .abandonment: [
            "god left", "god doesn't", "god isn't", "god won't", "forsaken",
            "forgotten me", "doesn't hear", "not listening", "silence",
            "stopped listening", "won't listen", "doesn't listen", "listening",
            "stopped hearing", "quit on me", "turned away",
            "far from god", "abandoned", "alone", "lonely", "isolated",
            "no one understands", "empty", "numb", "hopeless", "no hope",
            "gave up on me", "unanswered", "where is god", "does god care",
        ],
        // Doubt and guidance, not vocation; "lost" is left out because it is
        // the same word in "I feel lost" and "I lost my mom".
        .confusion: [
            "don't know what", "no idea what", "confused", "confusing",
            "which way", "what am i supposed", "can't decide", "second guess",
            "doubt", "makes no sense", "why is this happening",
            "don't understand", "can't hear god", "god isn't speaking",
            "no answer", "silent about",
        ],
        .lust: [
            "lust", "porn", "pornograph", "temptation", "tempted", "impure",
            "sexual", "craving", "urges", "can't stop looking", "keep looking",
            "looking at", "acting out",
            "fantas", "unfaithful", "my eyes", "purity", "relapsed again",
        ],
    ]

    // MARK: - Spanish (new; TODO(content-es): native review)

    /// Written in plain form; accents are folded when the lexicon is built,
    /// so "pánico" and "panico" are one key. Words with two senses ("solo" is
    /// also "only", "deseo" is also "I wish", "debo" is also "I must") appear
    /// only inside phrases that fix the sense.
    static let spanishLexicon: [Terrain: [String]] = [
        .fear: [
            "miedo", "temor", "temo", "asustad", "aterr", "pánico", "ansiedad",
            "ansios", "angusti", "preocup", "nervios", "pavor", "y si",
            "qué tal si", "lo peor", "algo malo", "va a pasar",
            "no puedo dejar de pensar", "pensamientos acelerados", "al límite",
            "abrumad", "agobi", "catastrof", "peligro", "amenaza",
            "no estoy a salvo",
        ],
        .sickness: [
            "enferm", "cáncer", "tumor", "covid", "gripe", "virus", "infección",
            "diagnóst", "síntoma", "crónic", "dolor", "me duele", "hospital",
            "médico", "doctor", "cirugía", "operación", "medicament", "medicina",
            "quimio", "resultados", "biopsia", "tomografía", "resonancia",
            "remisión", "no mejoro", "no me curo", "mi cuerpo", "mi salud",
            "muriendo", "terminal", "presión alta", "diabet", "inmun",
        ],
        .lack: [
            "dinero", "sin plata", "quebrad", "cuentas", "facturas", "renta",
            "alquiler", "hipoteca", "pagar", "deuda", "sueldo", "salario",
            "ingreso", "pobreza", "pobre", "proveer", "provisión", "no alcanza",
            "atrasad", "desalojo", "perdí mi trabajo", "me despidieron",
            "sin trabajo", "desemple", "ahorros", "bancarrota", "quiebra",
            "finanz", "costo", "llegar a fin de mes",
        ],
        .rejection: [
            "nadie me quiere", "nadie quiere", "no me quieren", "no me quiere",
            "rechaz", "excluid", "me dejó", "me dejaron", "no le importo",
            "a nadie le importo", "ignorad", "me ignoran", "invisible",
            "no pertenezco", "no encajo", "demasiado para", "me alejan",
            "todos se van", "siempre se van", "me abandonó", "traicion",
            "me engañó", "me engañaron", "terminamos", "rompimos", "divorcio",
            "separación",
        ],
        .condemnation: [
            "culpa", "culpable", "vergüenza", "avergonz", "sucio", "sucia",
            "imperdonable", "no merezco", "merezco", "demasiado lejos", "arruiné",
            "la regué", "eché a perder", "decepcion", "castig", "indign",
            "mi pasado", "lo que hice", "no me puedo perdonar", "condena",
            "juzgad", "mala persona", "hipócrita", "sigo pecando", "sigo cayendo",
            "pecado", "recaída", "recaí", "adict", "alcohol", "bebiendo",
            "borrach", "drogas", "sobrio", "sobria", "sobriedad", "abstinencia",
        ],
        .inadequacy: [
            "no soy suficiente", "no soy lo suficientemente", "no sirvo",
            "inútil", "fracas", "perdedor", "perdedora", "estúpid", "tonto",
            "tonta", "impostor", "fraude", "no puedo hacerlo", "no soy capaz",
            "incapaz", "incompeten", "todos son mejores", "patétic",
            "nunca voy a ser", "nunca seré", "no doy la talla", "débil",
            "no valgo", "sin valor", "insegur",
        ],
        .abandonment: [
            "dios me dejó", "dios no", "dios me abandonó", "desamparad",
            "me olvidó", "no me escucha", "silencio", "dejó de escuchar",
            "se apartó", "lejos de dios", "abandonad", "estoy solo", "estoy sola",
            "me siento solo", "me siento sola", "muy solo", "muy sola",
            "soledad", "aislad", "nadie me entiende", "vacío", "vacía",
            "entumecid", "sin esperanza", "desesperanza", "desesper",
            "sin respuesta", "dónde está dios", "le importo a dios",
        ],
        .confusion: [
            "no sé qué", "no tengo idea", "confundid", "confus", "qué camino",
            "qué se supone", "no puedo decidir", "dudo", "duda", "dudas",
            "no tiene sentido", "por qué me pasa", "por qué está pasando",
            "no entiendo", "no escucho a dios", "dios no me habla",
        ],
        .lust: [
            "lujuria", "porno", "pornograf", "tentación", "tentad", "impur",
            "sexual", "impulsos", "no puedo dejar de mirar", "sigo mirando",
            "fantas", "infiel", "mis ojos", "pureza", "masturb", "volví a caer",
        ],
    ]
}
