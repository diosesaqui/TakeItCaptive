import SwiftUI
import CaptiveCore

/// Caught thoughts waiting to be answered, newest first. Tap one to sort and
/// answer it (the usual capture: crisis check, then the free allowance);
/// swipe to let it go.
struct InboxView: View {

    @EnvironmentObject private var router: AppRouter
    @State private var items: [CaughtThought] = []
    @State private var loaded = false

    private let store: QuickCatchStore

    @MainActor
    init(env: AppEnvironment) {
        store = env.quickCatch
    }

    var body: some View {
        List {
            if loaded && items.isEmpty {
                Text("Nothing waiting. Catch a thought from the widget, the Control Center or Siri, and it lands here.")
                    .themeText(.body)
                    .foregroundColor(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            ForEach(items) { item in
                Button {
                    router.push(.sort(SortBox(thought: item.text, inputMethod: .typed, inboxItemID: item.id)))
                } label: {
                    VStack(alignment: .leading, spacing: Theme.Space.xs) {
                        Text("\u{201C}\(item.text)\u{201D}")
                            .themeText(.verse)
                            .foregroundColor(Theme.Colors.textPrimary)
                            .lineLimit(4)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(item.caughtAt, style: .relative)
                            .themeText(.caption)
                            .foregroundColor(Theme.Colors.muted)
                    }
                    .padding(Theme.Space.card)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .premiumGlass(cornerRadius: Theme.Radius.large, interactive: true)
                }
                .buttonStyle(GoldPressStyle(scale: 0.98, haptic: .selection))
                .listRowInsets(EdgeInsets(top: Theme.Space.xs, leading: Theme.Space.screen,
                                          bottom: Theme.Space.xs, trailing: Theme.Space.screen))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) {
                        store.remove(id: item.id)
                        reload()
                    } label: {
                        Label("Let it go", systemImage: "trash")
                    }
                }
                .accessibilityHint(Text("Double tap to sort and answer it."))
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .premiumBackground(glow: 0.4)
        .navigationTitle("Inbox")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .onAppear { reload() }
        .onReceive(NotificationCenter.default.publisher(for: .quickCatchDidChange)) { _ in reload() }
    }

    private func reload() {
        items = store.inbox.pending
        loaded = true
    }
}
