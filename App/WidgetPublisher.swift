import Foundation
import WidgetKit
import CVDomain

/// Writes the widget's numbers to the shared app-group folder and asks WidgetKit to
/// redraw. The widget never opens the meal database (ADR-016).
enum WidgetPublisher {
    static let appGroup = "group.com.plovark.calorievision"
    static let fileName = "widget-snapshot.json"

    static func publish(_ snapshot: WidgetSnapshot) {
        guard let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
            .appending(path: fileName, directoryHint: .notDirectory)
        else { return } // No app group (e.g. unsigned build): the widget just stays empty.
        do {
            try JSONEncoder().encode(snapshot).write(to: url, options: [.atomic, .completeFileProtection])
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            // A widget that is a little stale is acceptable; never disturb logging.
        }
    }
}
