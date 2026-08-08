import SwiftUI

@main struct PhotoCleanApp: App {
    @StateObject private var model = AppViewModel()

    var body: some Scene {
        WindowGroup { RootView().environmentObject(model) }
    }
}
