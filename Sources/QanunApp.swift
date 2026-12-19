import SwiftUI

@main
struct QanunApp: App {
    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(ProgressStore.shared)
                .environment(\.layoutDirection, .rightToLeft)
                .preferredColorScheme(.dark)
        }
    }
}
