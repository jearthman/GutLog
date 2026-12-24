import SwiftUI

@main
struct GutLogApp: App {
    @State private var store = BloodJournalStore()
    @State private var transcriptionService = ParakeetTranscriptionService()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .environment(transcriptionService)
                .task {
                    let model = store.preferences.selectedParakeetModel
                    transcriptionService.refreshCacheStatus(for: model)
                    await transcriptionService.preloadIfCached(model)
                }
        }
    }
}
