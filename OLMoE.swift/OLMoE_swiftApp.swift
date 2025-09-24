import SwiftUI
import Foundation

@MainActor
@main
struct OLMoE_swiftApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var themeManager: ThemeManager
    @StateObject private var conversationStore: ConversationStore
    @StateObject private var preferences: AppPreferences
    @StateObject private var memoryController: MemoryController
    @StateObject private var memoryService: MemoryService

    init() {
        let themeManager = ThemeManager()
        let conversationStore = ConversationStore()
        let preferences = AppPreferences()
        let memoryController = MemoryController()
        let memoryService = MemoryService(detector: HeuristicMemoryDetector(),
                                          controller: memoryController,
                                          preferences: preferences)

        _themeManager = StateObject(wrappedValue: themeManager)
        _conversationStore = StateObject(wrappedValue: conversationStore)
        _preferences = StateObject(wrappedValue: preferences)
        _memoryController = StateObject(wrappedValue: memoryController)
        _memoryService = StateObject(wrappedValue: memoryService)
    }

    var body: some Scene {
        WindowGroup {
            MainView()
                .environment(\.font, .manrope())
                .preferredColorScheme(themeManager.colorScheme)
                .environmentObject(themeManager)
                .environmentObject(conversationStore)
                .environmentObject(preferences)
                .environmentObject(memoryController)
                .environmentObject(memoryService)
        }
    }
}

class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, handleEventsForBackgroundURLSession identifier: String, completionHandler: @escaping () -> Void) {
        print("Background URL session: \(identifier)")
        completionHandler()
    }
}
