import SwiftUI
import SwiftData

// MARK: - AddEditWarrantyView
//
// Formulario nativo para crear y editar garantías (Diseño 3):
// preview del adjunto con estado OCR, producto y tienda, compra y
// garantía (fecha + presets 12/24/36/60 + stepper + importe), alerta
// local (0/7/15/30/60 días) y detalles opcionales.
// Si llega con un adjunto pendiente (escáner, Fotos o PDF), lanza
// OCR automáticamente vía `.task` al aparecer.

struct AddEditWarrantyView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var viewModel: WarrantyFormViewModel
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case productName, storeName, price, serial, notes
    }

    // MARK: - Init

    /// - Parameters:
    ///   - item: Ítem existente en modo edición; `nil` para crear.
    ///   - pendingImage: Imagen escaneada/importada lista para adjuntar.
    ///   - pendingPDFData: PDF importado listo para adjuntar.
    init(
        item: WarrantyItem? = nil,
        pendingImage: UIImage? = nil,
        pendingPDFData: Data? = nil
    ) {
        _viewModel = State(
            initialValue: WarrantyFormViewModel(
                item: item,
                pendingImage: pendingImage,
                pendingPDFData: pendingPDFData
            )
        )
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            Form {
                attachmentSection
                errorSection
                productAndStoreSection
                purchaseAndWarrantySection
                localAlertSection
                optionalDetailsSection
            }
            .background(Color("BackgroundPrimary"))
            .navigationTitle(viewModel.isEditing ? "Editar garantía" : "Nueva garantía")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
        }
        .task {
            if let image = viewModel.pendingImage {
                await viewModel.applyOCR(from: image)
            } else if let pdfData = viewModel.pendingPDFData {
                await viewModel.applyOCR(fromPDFData: pdfData)
            }
        }
        .sensoryFeedback(.success, trigger: viewModel.saveSuccessTrigger)
        .sensoryFeedback(.success, trigger: viewModel.ocrCompletionCount)
        .sensoryFeedback(.selection, trigger: viewModel.category)
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancelar") {
                focusedField = nil
                dismiss()
            }
            .disabled(viewModel.isRunningOCR)
        }
        ToolbarItem(placement: .confirmationAction) {
            Button("Guardar") {
                focusedField = nil
                Task {
                    let saved = await viewModel.save(in: modelContext)
                    if saved { dismiss() }
                }
            }
            .font(.body.weight(.semibold))
            .disabled(viewModel.isRunningOCR)
        }
    }

    // MARK: - Sección: adjunto + estado OCR

    private var attachmentSection: some View {
        Section {
            if viewModel.hasAttachment {
                attachmentPreviewRow
            }

            if viewModel.isRunningOCR {
                HStack(spacing: 12) {
                    ProgressView()
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Leyendo documento…")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Color("TextPrimary"))
                        Text("Extraemos tienda, fecha e importe automáticamente.")
                            .font(.caption)
                            .foregroundStyle(Color("TextSecondary"))
                    }
                }
                .padding(.vertical, 2)
            } else if let banner = viewModel.ocrBannerMessage {
                Label(banner, systemImage: "sparkles")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Color("AccentEmerald"))
            } else if !viewModel.hasAttachment {
                Label(
                    "Sin ticket adjunto. Escanea, importa un PDF o rellena todo a mano.",
                    systemImage: "doc.viewfinder"
                )
                .font(.footnote)
                .foregroundStyle(Color("TextSecondary"))
            }
        } header: {
            Text("Ticket o factura")
        }
    }

    private var attachmentPreviewRow: some View {
        HStack(spacing: 12) {
            if let image = viewModel.attachmentPreview {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color("AccentEmerald").opacity(0.1))
                    .frame(width: 56, height: 56)
                    .overlay(
                        Image(systemName: "doc.richtext")
                            .font(.title3.weight(.medium))
                            .foregroundStyle(Color("AccentEmerald"))
                    )
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(viewModel.attachmentTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color("TextPrimary"))
                Text("Guardado en este dispositivo")
                    .font(.caption)
                    .foregroundStyle(Color("TextSecondary"))
            }
        }
        .padding(.vertical, 2)
    }

    // MARK: - Sección: error

    @ViewBuilder
    private var errorSection: some View {
        if let errorMessage = viewModel.errorMessage {
            Section {
                Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Color("StatusExpired"))
            }
        }
    }

    // MARK: - Sección: producto y tienda

    private var productAndStoreSection: some View {
        Section("Producto y tienda") {
            TextField("Producto *", text: $viewModel.productName, axis: .vertical)
                .lineLimit(1...3)
                .focused($focusedField, equals: .productName)
                .submitLabel(.next)

            TextField("Tienda o establecimiento", text: $viewModel.storeName)
                .focused($focusedField, equals: .storeName)
                .submitLabel(.next)

            Picker("Categoría", selection: $viewModel.category) {
                ForEach(WarrantyCategory.allCases) { category in
                    Label(category.displayName, systemImage: category.systemImage)
                        .tag(category)
                }
            }
        }
    }

    // MARK: - Sección: compra y garantía

    private var purchaseAndWarrantySection: some View {
        Section {
            DatePicker(
                "Fecha de compra",
                selection: $viewModel.purchaseDate,
                displayedComponents: .date
            )

            warrantyMonthsRow

            TextField("Importe (p. ej. 129,99)", text: $viewModel.priceText)
                .keyboardType(.decimalPad)
                .focused($focusedField, equals: .price)
        } header: {
            Text("Compra y garantía")
        }
    }

    private var warrantyMonthsRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Meses de garantía")
                .font(.caption)
                .foregroundStyle(Color("TextSecondary"))

            HStack(spacing: 8) {
                ForEach(WarrantyFormViewModel.warrantyMonthPresets, id: \.self) { months in
                    let isSelected = viewModel.warrantyMonths == months
                    Button {
                        viewModel.warrantyMonths = months
                    } label: {
                        Text("\(months)")
                            .font(.subheadline.weight(.medium).monospacedDigit())
                            .foregroundStyle(isSelected ? Color.white : Color("TextPrimary"))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(
                                isSelected ? Color("AccentEmerald") : Color("BackgroundPrimary"),
                                in: RoundedRectangle(cornerRadius: 8)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .strokeBorder(Color("BorderHairline"), lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            Stepper(value: $viewModel.warrantyMonths, in: 1...120) {
                Text("\(viewModel.warrantyMonths) meses")
                    .font(.subheadline)
                    .foregroundStyle(Color("TextPrimary"))
            }
        }
        .padding(.vertical, 2)
    }

    // MARK: - Sección: alerta local

    private var localAlertSection: some View {
        Section {
            Picker("Avisarme", selection: $viewModel.reminderDaysBefore) {
                ForEach(WarrantyFormViewModel.reminderOptions, id: \.self) { days in
                    Text(reminderLabel(days)).tag(days)
                }
            }
        } header: {
            Text("Alerta local")
        } footer: {
            Text(
                viewModel.reminderDaysBefore > 0
                    ? "Recibirás una notificación local \(viewModel.reminderDaysBefore) días antes del vencimiento, a las 09:00."
                    : "Sin alerta: no se programará ninguna notificación."
            )
        }
    }

    private func reminderLabel(_ days: Int) -> String {
        switch days {
        case 0:
            return "Desactivada"
        default:
            return "\(days) días antes"
        }
    }

    // MARK: - Sección: detalles opcionales

    private var optionalDetailsSection: some View {
        Section("Detalles opcionales") {
            TextField("Nº de serie", text: $viewModel.serialNumber)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.characters)
                .focused($focusedField, equals: .serial)

            TextField("Notas", text: $viewModel.notes, axis: .vertical)
                .lineLimit(3...6)
                .focused($focusedField, equals: .notes)
        }
    }
}

// MARK: - Preview

#Preview("Nueva garantía") {
    AddEditWarrantyView()
        .modelContainer(WarrantyPreviewSample.container)
}

#Preview("Editar garantía") {
    AddEditWarrantyView(item: WarrantyPreviewSample.sampleItem)
        .modelContainer(WarrantyPreviewSample.container)
}