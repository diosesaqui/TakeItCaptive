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
        /// A storm round, full screen (Storm mode).
        case storm(StormLaunch)
        var id: String {
            switch self {
            case .crisis: return "crisis"
            case .paywall(let p): return "paywall-\(p.rawValue)"
            case .storm(let launch): return "storm-\(launch.id.uuidString)"
            }
        }
    }

    /// A rating request earned on Captured, made by Home once it is back on
    /// screen, so the system prompt never draws over the moment itself.
    struct PendingReview: Equatable {
        let id = UUID()
        let placement: ReviewPlacement
    }

    @Published var path: [Route] = []
    @Published var cover: Cover?
    /// Set by `popToRoot(requestingReview:)`; Home takes it and clears it.
    @Published var pendingReview: PendingReview?

    func push(_ route: Route) { path.append(route) }
    func popToRoot() { path.removeAll() }

    /// Back to Home, which then asks for the rating when one was earned.
    func popToRoot(requestingReview placement: ReviewPlacement?) {
        if let placement {
            pendingReview = PendingReview(placement: placement)
        }
        path.removeAll()
    }

    func showCrisis() {
        // The crisis screen replaces whatever was on screen, and no rating
        // prompt follows it.
        pendingReview = nil
        path.removeAll()
        cover = .crisis
    }

    func showPaywall(_ placement: PaywallPlacement) { cover = .paywall(placement) }

    /// Opens a storm round over everything (Answer screen, Home sky, widget,
    /// storm notification).
    func startStorm(_ launch: StormLaunch) {
        pendingReview = nil
        cover = .storm(launch)
    }

    /// Opened from a "speak it again" notification.
    func openReminder(thoughtID: UUID) {
        pendingReview = nil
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
