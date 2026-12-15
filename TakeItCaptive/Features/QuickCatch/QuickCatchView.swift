import SwiftUI
import CaptiveCore

/// Quick Catch, full screen over whatever was open: the widget, the control
/// or the Home link lands here with the keyboard up. Catch it in seconds,
/// answer it later.
struct QuickCatchView: View {

    @EnvironmentObject private var router: AppRouter
    @StateObject private var model: QuickCatchViewModel
    @FocusState private var focused: Bool

    @MainActor
    init(entry: CatchEntry, env: AppEnvironment) {
        _model = StateObject(wrappedValue: QuickCatchViewModel(entry: entry, store: env.quickCatch,
                                                               safety: env.safety, analytics: env.analytics))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            HStack {
                ThemeEyebrow(String(localized: "QUICK CATCH"))
                Spacer()
                Button {
                    router.cover = nil
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(Theme.Colors.textSecondary)
                        .frame(width: Theme.Space.tapTarget, height: Theme.Space.tapTarget)
                        .premiumGlass(in: Circle(), interactive: true)
                }
                .buttonStyle(GoldPressStyle(scale: 0.92, haptic: .selection))
                .accessibilityLabel(Text("Close"))
            }

            if model.didCatch {
                caught
                    .transition(.opacity)
            } else {
                Text("What thought is trying to get in?")
                    .themeText(.title)
                    .foregroundColor(Theme.Colors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)

                TextField("", text: $model.text,
                          prompt: Text("Type it as it sounds in your head").foregroundColor(Theme.Colors.muted),
                          axis: .vertical)
                    .lineLimit(2...6)
                    .focused($focused)
                    .glassField(isFocused: focused)
                    .submitLabel(.done)
                    .accessibilityLabel(Text("Your thought"))

                Text("It waits in your Inbox. Answer it at your next check-in. Catching is always free.")
                    .themeText(.caption)
                    .foregroundColor(Theme.Colors.muted)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)

                GoldButton(title: String(localized: "Catch it")) {
                    catchIt()
                }
                .disabled(!model.canCatch)
            }
        }
        .padding(.horizontal, Theme.Space.screen)
        .padding(.top, Theme.Space.m)
        .padding(.bottom, Theme.Space.screenBottom)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .premiumBackground(glow: 0.6)
        .animation(.easeOut(duration: 0.25), value: model.didCatch)
        .onAppear { focused = true }
    }

    private var caught: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(Theme.Gradients.goldText)
                .accessibilityHidden(true)
            Text("Caught.")
                .themeText(.title)
                .foregroundColor(Theme.Colors.textPrimary)
            Text("It's in your Inbox. It doesn't get to run your day.")
                .themeText(.body)
                .foregroundColor(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            GoldButton(title: String(localized: "Answer it now")) {
                router.cover = nil
                router.popToRoot()
                router.push(.inbox)
            }
            QuietButton(title: String(localized: "Done"), style: .plain) {
                router.cover = nil
            }
        }
    }

    private func catchIt() {
        focused = false
        switch model.catchIt() {
        case .caught?:
            Haptics.success()
        case .crisis?:
            router.showCrisis()
        case nil:
            break
        }
    }
}
