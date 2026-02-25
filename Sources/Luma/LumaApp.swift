import SwiftUI
#if canImport(TipKit)
import TipKit
#endif

@main
struct LumaApp: App {
    // wait do I realy need all these stateobjects? 
    // i hope the ipad can handle it lol
    @StateObject private var gameVM = GameViewModel()
    @StateObject private var progressManager = ProgressManager()
    @StateObject private var audioManager = AudioManager()
    @StateObject private var hapticsManager = HapticsManager()
    @StateObject private var reflectionStore = ReflectionStore()

    init() {
        configureTipsIfAvailable()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(gameVM)
                .environmentObject(progressManager)
                .environmentObject(audioManager)
                .environmentObject(hapticsManager)
                .environmentObject(reflectionStore)
        }
    }

    private func configureTipsIfAvailable() {
        #if canImport(TipKit)
        if #available(iOS 17.0, *) {
            try? Tips.configure([
                .displayFrequency(.immediate),
                .datastoreLocation(.applicationDefault)
            ])
        }
        #endif
    }
}
