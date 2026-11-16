import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            LogFlowView()
                .tabItem { Label("Log", systemImage: "plus.circle") }
            HistoryView()
                .tabItem { Label("History", systemImage: "clock") }
        }
    }
}
