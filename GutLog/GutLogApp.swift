import SwiftData
import SwiftUI

@main
struct GutLogApp: App {
    @State private var preferences = AppPreferences()
    @State private var transcriptionService = ParakeetTranscriptionService()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(preferences)
                .environment(transcriptionService)
                .task {
                    transcriptionService.refreshCacheStatus(for: preferences.selectedParakeetModel)
                    await transcriptionService.preloadIfCached(preferences.selectedParakeetModel)
                }
        }
        .modelContainer(for: JournalEntry.self)
    }
}
