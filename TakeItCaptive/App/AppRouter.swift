import SwiftUI
import CaptiveCore

/// Navigation for the whole app. Home is the root of one NavigationStack; the
/// paywall and crisis screen are full-screen covers so nothing can sit on top
/// of the crisis screen.
@MainActor
final class AppRouter: ObservableObject {
    enum Route: Hashable {
        case answer(AnswerBox)
        /// Speak it for a brand-new answer (first speaking stores the thought).
        case speakNew(AnswerBox)
        /// Speak it again for a stored thought (History or a reminder tap).
        case speakAgain(UUID)
        case captured(SpokenBox)
        case history
        case settings
        case howJesusAnswered
    }

    enum Cover: Identifiable, Equatable {
        case crisis
        case paywall(PaywallPlacement)
        var id: String {
            switch self {
            case .crisis: return "crisis"
            case .paywall(let p): return "paywall-\(p.rawValue)"
            }
        }
    }

    @Published var path: [Route] = []
    @Published var cover: Cover?

    func push(_ route: Route) { path.append(route) }
    func popToRoot() { path.removeAll() }

    func showCrisis() {
        // The crisis screen replaces whatever was on screen.
        path.removeAll()
        cover = .crisis
    }

    func showPaywall(_ placement: PaywallPlacement) { cover = .paywall(placement) }

    /// Opened from a "speak it again" notification.
    func openReminder(thoughtID: UUID) {
        cover = nil
        path = [.speakAgain(thoughtID)]
    }
}

/// `Answer` and `SpokenResult` are Equatable but not Hashable; these boxes give
/// them identity for NavigationStack.
struct AnswerBox: Hashable {
    let id = UUID()
    let answer: Answer
    static func == (l: Self, r: Self) -> Bool { l.id == r.id }
    func hash(into h: inout Hasher) { h.combine(id) }
}

struct SpokenBox: Hashable {
    let id = UUID()
    let result: SpokenResult
    static func == (l: Self, r: Self) -> Bool { l.id == r.id }
    func hash(into h: inout Hasher) { h.combine(id) }
}
