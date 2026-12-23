import SwiftUI
import SwiftData

@main
struct QuizBankApp: App {
    @State private var library = Library()
    @State private var study: Study?

    init() {
        do {
            let schema = Schema([ProgressRecord.self, Attempt.self, SavedRound.self])
            var config = ModelConfiguration(schema: schema)
            #if DEBUG
            if let name = ProcessInfo.processInfo.environment["QUIZ_TEST_STORE"] {
                config = ModelConfiguration(name, schema: schema)
            }
            #endif
            let container = try ModelContainer(for: schema, configurations: config)
            _study = State(initialValue: try Study(container: container))
        } catch {
            print("无法打开学习记录", error)
        }
    }

    var body: some Scene {
        WindowGroup {
            if let study {
                RootView(study: study)
                    .environment(study)
                    .environment(library)
                    .tint(.brand)
            } else {
                ContentUnavailableView("无法打开学习记录", systemImage: "internaldrive",
                                       description: Text("请检查存储空间并重新打开轻题。"))
            }
        }
    }
}

struct RootView: View {
    @Environment(Library.self) private var library
    @Environment(\.scenePhase) private var phase
    @Bindable var study: Study
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack { HomeView() }
                .tabItem { Label("练习", systemImage: "book") }.tag(0)
            NavigationStack { ReviewView(favorites: false) }
                .tabItem { Label("错题", systemImage: "arrow.counterclockwise") }.tag(1)
            NavigationStack { LibraryView() }
                .tabItem { Label("题库", systemImage: "icloud.and.arrow.down") }.tag(2)
        }
        .fullScreenCover(isPresented: $study.presenting) {
            NavigationStack { PracticeView() }
                .interactiveDismissDisabled()
                .alert("学习记录", isPresented: errorVisible) { Button("好") {} }
                    message: { Text(study.error ?? "") }
        }
        .alert("学习记录", isPresented: errorVisible) { Button("好") {} }
            message: { Text(study.error ?? "") }
        .onChange(of: phase, initial: true) { _, value in
            if value == .active { Task { await library.update() } }
        }
    }

    private var errorVisible: Binding<Bool> {
        Binding(get: { study.error != nil }, set: { if !$0 { study.error = nil } })
    }
}
