import SwiftUI
import SwiftData

@main
struct GarantiaPlusApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: WarrantyItem.self)
    }
}