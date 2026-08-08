import SwiftUI

@main struct SiftApp: App {
    @StateObject private var model = AppViewModel()

    var body: some Scene {
        WindowGroup { RootView().environmentObject(model) }
    }
}
