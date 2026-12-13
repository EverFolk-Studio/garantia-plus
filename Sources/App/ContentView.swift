import SwiftUI

// MARK: - ContentView

/// Vista raíz con TabView de 3 pestañas nativas:
/// - Tab 1: Cartera (pila Apple Wallet de garantías)
/// - Tab 2: Escanear — crea garantías
/// - Tab 3: Archivo — inventario buscable
///
/// Navegación modal centralizada: un único `.sheet(item:)` dirigido por `SheetRoute`.
struct ContentView: View {
    /// Rutas modales de la app: ajustes y detalle de una garantía.
    enum SheetRoute: Identifiable {
        case settings
        case detail(WarrantyItem)

        var id: String {
            switch self {
            case .settings:
                return "settings"
            case .detail(let item):
                return "detail-\(item.id.uuidString)"
            }
        }
    }

    @State private var selectedTab = 0
    @State private var activeSheet: SheetRoute?

    var body: some View {
        TabView(selection: $selectedTab) {
            // MARK: - Tab 1: Cartera

            VencimientosView(
                onOpenSettings: { activeSheet = .settings },
                onSelectItem: { activeSheet = .detail($0) },
                onTapScan: { selectedTab = 1 }
            )
            .tabItem {
                Label("Cartera", systemImage: "wallet.pass")
            }
            .tag(0)

            // MARK: - Tab 2: Escanear

            ScanHubView()
                .tabItem {
                    Label("Escanear", systemImage: "doc.viewfinder")
                }
                .tag(1)

            // MARK: - Tab 3: Archivo

            ArchiveView(
                onSelectItem: { activeSheet = .detail($0) },
                onOpenSettings: { activeSheet = .settings }
            )
            .tabItem {
                Label("Archivo", systemImage: "archivebox")
            }
            .tag(2)
        }
        .tint(Color("AccentEmerald"))
        .sheet(item: $activeSheet) { route in
            switch route {
            case .settings:
                SettingsView()
                    .presentationDetents([.medium, .large])
            case .detail(let item):
                NavigationStack {
                    WarrantyDetailView(item: item)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Cerrar") { activeSheet = nil }
                            }
                        }
                }
            }
        }
    }
}

// MARK: - Preview

#Preview {
    ContentView()
}