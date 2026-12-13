import SwiftUI
import SwiftData

// MARK: - WarrantyDetailView

/// Vista de detalle de una garantía individual (Diseño 3):
/// - Ticket/factura vía `ReceiptPreviewCard` (carga asíncrona, pantalla completa, compartir)
/// - Badge de estado + barra de progreso de vida útil
/// - Cuadrícula limpia de metadatos
/// - Toolbar: Editar y Eliminar (con confirmación, haptic .warning)
struct WarrantyDetailView: View {
    let item: WarrantyItem
    @State private var showingDeleteConfirmation = false
    @State private var showingEditSheet = false
    @State private var deleteTrigger = false
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // MARK: - Ticket / factura (imagen o PDF, carga asíncrona)
                ReceiptPreviewCard(item: item)

                // MARK: - Status badge + progress bar
                statusSection

                // MARK: - Metadata grid
                metadataSection

                // MARK: - Action buttons
                actionSection
            }
            .padding(24)
            .background(Color("BackgroundPrimary"))
            .navigationTitle("Detalle de garantía")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { showingEditSheet = true } label: {
                        Image(systemName: "pencil")
                    }
                    .accessibilityLabel("Editar garantía")

                    Button(role: .destructive) { showingDeleteConfirmation = true } label: {
                        Image(systemName: "trash")
                    }
                    .accessibilityLabel("Eliminar garantía")
                }
            }
            .sensoryFeedback(.warning, trigger: deleteTrigger)
            .confirmationDialog(
                "¿Eliminar garantía?",
                isPresented: $showingDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("Eliminar garantía", role: .destructive) {
                    deleteWarranty()
                }
                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("Se eliminará el registro y su ticket adjunto del dispositivo.")
            }
            .sheet(isPresented: $showingEditSheet) {
                AddEditWarrantyView(item: item)
            }
        }
    }

    // MARK: - Status badge + progress bar

    private var statusSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(item.status.rawValue.capitalized)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(statusBadgeTint)
                    .clipShape(Capsule())

                Spacer()
            }

            ProgressView(value: progressValue, total: 1.0)
                .progressViewStyle(.linear)
                .tint(statusBadgeTint)
                .frame(height: 8)
        }
    }

    private var statusBadgeTint: Color {
        switch item.status {
        case .active: return Color("AccentEmerald")
        case .expiringSoon: return Color("StatusAmber")
        case .expired: return Color("StatusExpired")
        }
    }

    private var progressValue: Double {
        let totalMonths = max(1, item.warrantyMonths)
        let calendar = Calendar.current
        let purchase = calendar.startOfDay(for: item.purchaseDate)
        let expiration = calendar.startOfDay(for: item.expirationDate)
        let now = calendar.startOfDay(for: Date())

        let totalMonthsNum = calendar.dateComponents([.month], from: purchase, to: expiration).month ?? 0
        let elapsedMonthsNum = calendar.dateComponents([.month], from: purchase, to: now).month ?? 0

        let elapsed = max(0, min(elapsedMonthsNum, totalMonthsNum))
        return Double(elapsed) / Double(totalMonths)
    }

    // MARK: - Metadata grid

    private var metadataSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Metadatos")
                .font(.headline)
                .foregroundStyle(Color("TextPrimary"))

            LazyVGrid(columns: [
                GridItem(.flexible(), spacing: 12),
                GridItem(.flexible(), spacing: 12),
            ], spacing: 12) {
                MetricRow(icon: "storefront", label: "Tienda", value: item.storeName)
                MetricRow(icon: "calendar", label: "Fecha compra", value: formattedDate(item.purchaseDate))
                MetricRow(icon: "calendar.badge.exclamation", label: "Fecha vencimiento", value: formattedDate(item.expirationDate))
                MetricRow(icon: "hourglass", label: "Duración (meses)", value: "\(item.warrantyMonths) meses")
                MetricRow(icon: "eurosign", label: "Importe", value: item.formattedPrice ?? "—")
                MetricRow(icon: "serialnumber", label: "Nº de serie", value: item.serialNumber.isEmpty ? "—" : item.serialNumber)
                MetricRow(icon: "text.quote", label: "Notas", value: item.notes.isEmpty ? "—" : item.notes)
                MetricRow(icon: "bell", label: "Recordatorio", value: reminderStatus)
            }
        }
    }

    private var reminderStatus: String {
        if item.reminderDaysBefore > 0 {
            return "Sí (\(item.reminderDaysBefore) días antes)"
        }
        return "No"
    }

    // MARK: - Action buttons

    private var actionSection: some View {
        VStack(alignment: .trailing, spacing: 12) {
            Button {
                showingEditSheet = true
            } label: {
                Text("Editar")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Color("AccentEmerald"))
                    .clipShape(.rect(cornerRadius: 12))
            }

            Button(role: .destructive) {
                showingDeleteConfirmation = true
            } label: {
                Text("Eliminar")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Color("StatusExpired"))
                    .clipShape(.rect(cornerRadius: 12))
            }
        }
    }

    // MARK: - Helpers

    private func deleteWarranty() {
        WarrantyStore().delete(item: item, in: modelContext)
        deleteTrigger.toggle()
        dismiss()
    }

    private static let mediumDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "es-ES")
        formatter.dateStyle = .medium
        return formatter
    }()

    private func formattedDate(_ date: Date) -> String {
        Self.mediumDateFormatter.string(from: date)
    }
}

// MARK: - MetricRow

struct MetricRow: View {
    let icon: String
    let label: String
    let value: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color("TextSecondary"))
                .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.caption2)
                    .foregroundStyle(Color("TextSecondary"))
                Text(value)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color("TextPrimary"))
            }

            Spacer()
        }
    }
}

// MARK: - Preview

#Preview {
    WarrantyDetailView(item: WarrantyPreviewSample.sampleItem)
        .modelContainer(WarrantyPreviewSample.container)
}