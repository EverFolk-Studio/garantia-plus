import SwiftUI
import SwiftData

// MARK: - VencimientosView
//
// Vista principal de la pestaña "Cartera" con layout Apple Wallet:
// título "Garantías" (large), toolbar con botón circular "+" (escanear)
// y `gearshape` (ajustes), pila apilada de hasta 3 pass cards de las
// garantías más urgentes (offset 54pt entre cards) y sección
// "Últimas facturas" en tarjeta de superficie con filas divisorias.
// Estado vacío con CTA directo al escáner.

struct VencimientosView: View {
    @Query(sort: \WarrantyItem.purchaseDate, order: .reverse)
    private var items: [WarrantyItem]

    @State
    private var selectedPassID: UUID?

    private let onOpenSettings: () -> Void
    private let onSelectItem: (WarrantyItem) -> Void
    private let onTapScan: () -> Void

    @MainActor
    init(
        onOpenSettings: @escaping () -> Void = {},
        onSelectItem: @escaping (WarrantyItem) -> Void = { _ in },
        onTapScan: @escaping () -> Void = {}
    ) {
        self.onOpenSettings = onOpenSettings
        self.onSelectItem = onSelectItem
        self.onTapScan = onTapScan
    }

    // Constantes de la pila de passports
    private let cardHeight: CGFloat = 180
    private let cardStep: CGFloat = 54
    private let maxVisiblePasses = 3

    // MARK: - Body

    var body: some View {
        NavigationStack {
            content
                .background(Color("BackgroundPrimary"))
                .navigationTitle("Garantías")
                .navigationBarTitleDisplayMode(.large)
                .toolbar {
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        settingsButton
                        addButton
                    }
                }
        }
    }

    // MARK: - Data

    /// Hasta las 3 garantías válidas o próximas a vencer más urgentes,
    /// ordenadas por fecha de vencimiento ascendente.
    private var urgentPasses: [WarrantyItem] {
        items
            .filter { $0.status == .active || $0.status == .expiringSoon }
            .sorted { $0.expirationDate < $1.expirationDate }
            .prefix(maxVisiblePasses)
            .map { $0 }
    }

    // MARK: - Sections

    @ViewBuilder
    private var content: some View {
        if items.isEmpty {
            VStack(spacing: 0) {
                Spacer()
                emptyState
                    .padding(.horizontal, 32)
                Spacer()
            }
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if !urgentPasses.isEmpty {
                        walletDeck
                    }
                    recentInvoicesCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
        }
    }

    // MARK: - Stacked Wallet Deck

    private var walletDeck: some View {
        ZStack(alignment: .top) {
            ForEach(Array(urgentPasses.enumerated()), id: \.element.id) { index, item in
                Button {
                    selectedPassID = item.id
                    onSelectItem(item)
                } label: {
                    WalletPassCard(item: item, passIndex: index)
                }
                .buttonStyle(.plain)
                .offset(y: CGFloat(index) * cardStep)
                .zIndex(Double(index))
            }
        }
        .frame(height: cardHeight + CGFloat(max(0, urgentPasses.count - 1)) * cardStep, alignment: .top)
        .sensoryFeedback(.selection, trigger: selectedPassID)
    }

    // MARK: - Últimas facturas

    private var recentInvoicesCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ÚLTIMAS FACTURAS")
                .font(.caption.weight(.semibold))
                .tracking(0.5)
                .foregroundStyle(Color("TextSecondary"))

            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    Button {
                        onSelectItem(item)
                    } label: {
                        invoiceRow(item: item)
                    }
                    .buttonStyle(.plain)

                    if index < items.count - 1 {
                        Divider()
                            .padding(.leading, 16)
                    }
                }
            }
            .background(Color("SurfaceCard"))
            .clipShape(.rect(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Color("BorderHairline"), lineWidth: 1)
            )
        }
    }

    private func invoiceRow(item: WarrantyItem) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.productName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color("TextPrimary"))
                    .lineLimit(1)

                Text("\(item.storeName) · \(formattedDate(item.purchaseDate))")
                    .font(.caption)
                    .foregroundStyle(Color("TextSecondary"))
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Text(item.formattedPrice ?? "—")
                .font(.subheadline.weight(.medium).monospacedDigit())
                .foregroundStyle(priceColor(for: item))
                .lineLimit(1)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }

    private func priceColor(for item: WarrantyItem) -> Color {
        switch item.status {
        case .active:
            return Color("AccentEmerald")
        case .expiringSoon:
            return Color("StatusAmber")
        case .expired:
            return Color("StatusExpired")
        }
    }

    // MARK: - Toolbar

    private var settingsButton: some View {
        Button {
            onOpenSettings()
        } label: {
            Image(systemName: "gearshape")
                .font(.body.weight(.medium))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Ajustes")
    }

    private var addButton: some View {
        Button {
            onTapScan()
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Color("BackgroundPrimary"))
                .frame(width: 30, height: 30)
                .background(Color.primary, in: Circle())
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Añadir garantía")
    }

    // MARK: - Empty State

    private var emptyState: some View {
        ContentUnavailableView {
            Label("Sin vencimientos", systemImage: "calendar.badge.clock")
        } description: {
            Text("No hay garantías en este periodo. Escanea un ticket para empezar a llevar la cuenta.")
        } actions: {
            Button("Escanear producto") {
                onTapScan()
            }
            .buttonStyle(.borderedProminent)
            .tint(Color("AccentEmerald"))
        }
    }

    // MARK: - Helpers

    private func formattedDate(_ date: Date) -> String {
        date.formatted(
            .dateTime
                .day(.twoDigits)
                .month(.twoDigits)
                .year(.twoDigits)
                .locale(Locale(identifier: "es-ES"))
        )
    }
}

// MARK: - Preview

#Preview {
    VencimientosView()
        .modelContainer(WarrantyPreviewSample.container)
}