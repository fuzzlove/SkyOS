import SwiftUI

@main
struct SKYOSRuntimeApp: App {
    @StateObject private var runtime = SKYOSRuntime()

    var body: some Scene {
        WindowGroup {
            RootOSView()
                .environmentObject(runtime)
                .task {
                    await runtime.boot()
                }
        }
    }
}
