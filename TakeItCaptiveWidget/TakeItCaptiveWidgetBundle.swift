import SwiftUI
import WidgetKit

/// The widget extension's entry point. One widget for now: the player's sky.
@main
struct TakeItCaptiveWidgetBundle: WidgetBundle {
    var body: some Widget {
        SkyWidget()
    }
}
