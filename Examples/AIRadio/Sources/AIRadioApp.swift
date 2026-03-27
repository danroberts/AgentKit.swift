import SwiftUI

@main
struct AIRadioApp: App {
    @State private var viewModel = RadioViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView(viewModel: viewModel)
        }
    }
}
