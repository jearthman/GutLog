import SwiftUI

@main
struct GutLogApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var store = BloodJournalStore()
    @State private var transcriptionService = ParakeetTranscriptionService()
    @State private var themeManager = TimeOfDayThemeManager()

    var body: some Scene {
        WindowGroup {
            let activeScheme = themeManager.effectiveColorScheme(for: store.preferences.themeMode)
            ContentView()
                .environment(store)
                .environment(transcriptionService)
                .environment(themeManager)
                .preferredColorScheme(activeScheme)
                .animation(.easeInOut(duration: 0.35), value: activeScheme)
                .task {
                    themeManager.refreshNow()
                    themeManager.startMonitoring()
                    let model = store.preferences.selectedParakeetModel
                    transcriptionService.refreshCacheStatus(for: model)
                    await transcriptionService.preloadIfCached(model)
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        themeManager.refreshNow()
                    }
                }
        }
    }
}
