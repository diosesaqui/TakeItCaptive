import SwiftUI
import WidgetKit

/// The widget extension's entry point: the player's sky, Quick Catch, and
/// (iOS 18 and up) the Quick Catch control.
@main
struct TakeItCaptiveWidgetBundle: WidgetBundle {
    @WidgetBundleBuilder
    var body: some Widget {
        SkyWidget()
        QuickCatchWidget()
        if #available(iOS 18.0, *) {
            QuickCatchControl()
        }
    }
}
