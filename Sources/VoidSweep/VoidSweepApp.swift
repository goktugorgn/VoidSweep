import SwiftUI

// Use the SwiftUI property wrapper with the Command Line Tools SDK, which does not ship SwiftUIMacros.
typealias ViewState<Value> = State<Value>

@main
struct VoidSweepApp: App {
    var body: some Scene {
        Window("VoidSweep", id: "main") {
            SweepWindow()
                .frame(minWidth: 850, minHeight: 500)
        }
        .defaultSize(width: 1160, height: 720)
        .windowToolbarStyle(.unified)
    }
}
