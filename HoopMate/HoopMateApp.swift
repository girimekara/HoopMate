import SwiftUI

@main
struct HoopMateApp: App {
    @StateObject private var store = StoreManager()
    @StateObject private var gameStore = GameStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environmentObject(gameStore)
        }
    }
}
