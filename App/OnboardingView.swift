import SwiftUI

/// Shown once, on first launch (ADR-018). Three plain statements, nothing to configure.
struct OnboardingView: View {
    let finish: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 8) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Welcome to")
                        // One line that shrinks instead of splitting the app name mid-word.
                        Text("CalorieVision").lineLimit(1).minimumScaleFactor(0.4)
                    }
                    .font(.largeTitle.bold())
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                    Text("Log what you eat and see calories and macros against your goals.")
                        .foregroundStyle(.secondary)
                }

                point(
                    icon: "camera.viewfinder",
                    title: "A photo suggests, you decide",
                    text: "Photos and packet labels are read on your iPhone. The app proposes foods; "
                        + "you pick the food and enter the amount. Calories always come from food data, "
                        + "never from a guess."
                )
                point(
                    icon: "lock.shield",
                    title: "Your data stays on this iPhone",
                    text: "No account, no uploads. You can export or delete everything in Settings."
                )
                point(
                    icon: "target",
                    title: "Set a goal when you like",
                    text: "Tap the target on Today to set daily calories and macros. Apple Health "
                        + "is optional and off until you turn it on."
                )

                Button(action: finish) {
                    Text("Get started").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            .padding(24)
        }
    }

    private func point(icon: String, title: String, text: String) -> some View {
        // At accessibility sizes the icon goes above the text so the text keeps the full width.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 16))
        return layout {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(Color.accentColor)
                .frame(minWidth: 36)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(text).font(.callout).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
