import SwiftUI
import SwiftData

// MARK: - SettingsView

/// Vista de ajustes con notificaciones, privacidad y soporte (100% local).
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \WarrantyItem.purchaseDate, order: .reverse) private var items: [WarrantyItem]
    @AppStorage("defaultReminderDays") private var defaultReminderDays = 30
    @State private var showingPrivacyPolicy = false
    @State private var showingTermsOfService = false
    @State private var showingExportSheet = false
    @State private var showingDeleteAllConfirmation = false
    @State private var deleteAllTrigger = false
    @State private var exportText: String = ""
    @State private var isExporting = false
    @State private var notificationAuthorized = false

    var body: some View {
        NavigationStack {
            Form {
                notificationsSection
                dataSection
                supportSection
            }
            .navigationTitle("Ajustes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Hecho") { dismiss() }
                }
            }
            .sheet(isPresented: $showingPrivacyPolicy) {
                PrivacyPolicyView()
            }
            .sheet(isPresented: $showingTermsOfService) {
                TermsOfServiceView()
            }
            .sheet(isPresented: $showingExportSheet) {
                ExportSummaryView(exportText: $exportText, isExporting: $isExporting, showingSheet: $showingExportSheet)
            }
            .sensoryFeedback(.warning, trigger: deleteAllTrigger)
            .confirmationDialog(
                "¿Eliminar todos los datos?",
                isPresented: $showingDeleteAllConfirmation,
                titleVisibility: .visible
            ) {
                Button("Eliminar todo permanentemente", role: .destructive) {
                    deleteAllUserData()
                }
                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("Se borrarán todas las garantías, tickets adjuntos y recordatorios locales de este dispositivo.")
            }
        }
        .task {
            await checkNotificationAuthorization()
        }
    }

    private var notificationsSection: some View {
        Section("Notificaciones") {
            HStack {
                Label("Estado de alertas", systemImage: notificationAuthorized ? "bell.badge" : "bell.slash")
                Spacer()
                Text(notificationAuthorized ? "Activas" : "Desactivadas")
                    .font(.subheadline)
                    .foregroundStyle(notificationAuthorized ? Color("AccentEmerald") : Color("TextSecondary"))
            }

            Picker("Recordatorio por defecto", selection: $defaultReminderDays) {
                ForEach([0, 7, 15, 30, 60], id: \.self) { days in
                    Text(days == 0 ? "Desactivado" : "\(days) días antes").tag(days)
                }
            }

            Button("Solicitar permiso de alertas") {
                Task {
                    notificationAuthorized = await NotificationService().requestAuthorization()
                }
            }
        }
    }

    private var dataSection: some View {
        Section("Datos y privacidad") {
            HStack(spacing: 12) {
                Image(systemName: "lock.shield")
                    .foregroundStyle(Color("AccentEmerald"))
                    .font(.system(size: 16, weight: .semibold))

                VStack(alignment: .leading, spacing: 2) {
                    Text("100% local y privado")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color("TextPrimary"))

                    Text("Todas tus garantías y recibos permanecen en este dispositivo. Retención: hasta que los elimines manualmente o desinstales la app. Subprocesadores: ninguno.")
                        .font(.caption)
                        .foregroundStyle(Color("TextSecondary"))
                }
            }
            .padding(.vertical, 4)

            Button("Exportar datos (CSV)") {
                generateExportSummary()
                showingExportSheet = true
            }

            Button("Eliminar todos los datos", role: .destructive) {
                showingDeleteAllConfirmation = true
            }
        }
    }

    private var supportSection: some View {
        Section("Legal, soporte y propiedad intelectual") {
            HStack {
                Text("Titular")
                Spacer()
                Text("EverFolk Studio")
                    .font(.caption)
                    .foregroundStyle(Color("TextSecondary"))
            }

            HStack {
                Text("Versión")
                Spacer()
                Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                    .foregroundStyle(Color("TextSecondary"))
            }

            Button("Política de privacidad") {
                showingPrivacyPolicy = true
            }

            Button("Términos de uso") {
                showingTermsOfService = true
            }

            HStack {
                Label("Contacto y soporte", systemImage: "questionmark.circle")
                Spacer()
                Text("contact@everfolkstudio.es")
                    .font(.caption)
                    .foregroundStyle(Color("TextSecondary"))
            }

            HStack {
                Label("Canal DMCA / Copyright", systemImage: "doc.badge.gearshape")
                Spacer()
                Text("contact@everfolkstudio.es")
                    .font(.caption)
                    .foregroundStyle(Color("TextSecondary"))
            }

            Text("Sin dependencias OSS de terceros (únicamente frameworks nativos de Apple).")
                .font(.caption)
                .foregroundStyle(Color("TextSecondary"))
        }
    }

    private func checkNotificationAuthorization() async {
        let status = await NotificationService().authorizationStatus()
        notificationAuthorized = (status == .authorized || status == .provisional)
    }

    private static let exportDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "es-ES")
        formatter.dateFormat = "dd/MM/yyyy"
        return formatter
    }()

    private func generateExportSummary() {
        let formatter = Self.exportDateFormatter

        var lines: [String] = []
        lines.append("Garantía+ - Resumen de garantías")
        lines.append("Fecha de exportación: \(formatter.string(from: Date()))")
        lines.append("Formato: CSV/plain-text")
        lines.append("100% local - Sin datos en servidores externos")
        lines.append("")
        lines.append("Producto,Tienda,Fecha Compra,Vencimiento,Días Restantes,Importe,Serie,Notas")
        if items.isEmpty {
            lines.append("— Sin datos para exportar —")
        } else {
            for item in items {
                let row = [
                    csvEscaped(item.productName),
                    csvEscaped(item.storeName),
                    formatter.string(from: item.purchaseDate),
                    formatter.string(from: item.expirationDate),
                    "\(item.daysRemaining)",
                    csvEscaped(item.formattedPrice ?? ""),
                    csvEscaped(item.serialNumber),
                    csvEscaped(item.notes)
                ].joined(separator: ",")
                lines.append(row)
            }
        }

        exportText = lines.joined(separator: "\n")
    }

    private func csvEscaped(_ value: String) -> String {
        let escaped = value.replacingOccurrences(of: "\"", with: "\"\"")
        return "\"\(escaped)\""
    }

    private func deleteAllUserData() {
        WarrantyStore().deleteAll(items: items, in: modelContext)
        deleteAllTrigger.toggle()
    }
}

// MARK: - ExportSummaryView

struct ExportSummaryView: View {
    @Binding var exportText: String
    @Binding var isExporting: Bool
    @Binding var showingSheet: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Text("Resumen para exportar")
                    .font(.headline)
                    .foregroundStyle(Color("TextPrimary"))

                TextEditor(text: $exportText)
                    .font(.caption.monospaced())
                    .frame(height: 200)
                    .background(Color("BackgroundPrimary"))
                    .clipShape(.rect(cornerRadius: 12))
                    .padding(8)

                Button("Copiar al portapapeles") {
                    UIPasteboard.general.string = exportText
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color("AccentEmerald"))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(Color("AccentEmerald").opacity(0.1))
                .clipShape(.rect(cornerRadius: 8))

                ShareLink(item: exportText) {
                    Text("Compartir")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color("AccentEmerald"))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(Color("AccentEmerald").opacity(0.1))
                        .clipShape(.rect(cornerRadius: 8))
                }

                Button("Cerrar") { dismiss() }
                    .font(.subheadline)
                    .foregroundStyle(Color("TextSecondary"))
            }
            .padding(24)
            .background(Color("BackgroundPrimary"))
            .navigationTitle("Exportar resumen")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cerrar") { dismiss() }
                }
            }
        }
    }
}

// MARK: - PrivacyPolicyView

struct PrivacyPolicyView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Política de Privacidad - Garantía+")
                        .font(.title2)
                        .foregroundStyle(Color("TextPrimary"))

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Última actualización: 12 de diciembre de 2026")
                            .font(.caption)
                            .foregroundStyle(Color("TextSecondary"))

                        Text("1. **Recopilación de datos:** Garantía+ no recopila ni envía datos personales a servidores externos. Todas las garantías y recibos se almacenan localmente en tu dispositivo.")
                        Text("2. **Almacenamiento y retención:** Tus datos se guardan en el contenedor protegido de iOS (Application Support) hasta que los elimines manualmente desde Ajustes > Eliminar todos los datos o desinstales la aplicación.")
                        Text("3. **Permisos:** La app solicita acceso a cámara y fotos únicamente para adjuntar tickets o facturas y ejecutar OCR local en tu dispositivo.")
                        Text("4. **Seguridad y subprocesadores:** No existen servidores propios ni subprocesadores externos. Los datos permanecen protegidos por el cifrado de almacenamiento nativo del dispositivo iOS.")
                        Text("5. **Cookies y tracking:** No utilizamos cookies, SDKs de analítica ni tecnologías de rastreo (`NSPrivacyTracking: false`).")
                        Text("6. **Contacto y derechos:** Puedes exportar o eliminar tus datos en cualquier momento desde Ajustes. Contacto del responsable (EverFolk Studio): contact@everfolkstudio.es.")
                    }
                    .font(.subheadline)
                    .foregroundStyle(Color("TextSecondary"))

                    Spacer()
                }
                .padding(24)
            }
            .navigationTitle("Política de privacidad")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cerrar") { dismiss() }
                }
            }
        }
    }
}

// MARK: - TermsOfServiceView

struct TermsOfServiceView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Términos de Uso — Garantía+")
                        .font(.title2)
                        .foregroundStyle(Color("TextPrimary"))

                    Text("Última actualización: 12 de diciembre de 2026")
                        .font(.caption)
                        .foregroundStyle(Color("TextSecondary"))

                    VStack(alignment: .leading, spacing: 12) {
                        Text("1. **Objeto:** Garantía+ es una herramienta de archivo personal local para registrar compras, tickets y plazos de garantía.")
                        Text("2. **Exactitud del OCR y recordatorios:** El reconocimiento de texto (OCR) y las alertas locales son ayudas organizativas. El usuario es responsable de verificar fechas e importes frente a la factura original.")
                        Text("3. **Propiedad intelectual y DMCA:** Los derechos de la aplicación pertenecen a EverFolk Studio. Para notificaciones de derechos de autor o DMCA, escribe a copyright@everfolkstudio.es.")
                        Text("4. **Contacto:** Para soporte o consultas legales, contacta con contact@everfolkstudio.es.")
                    }
                    .font(.subheadline)
                    .foregroundStyle(Color("TextSecondary"))
                }
                .padding(24)
            }
            .navigationTitle("Términos de uso")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cerrar") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Preview

#Preview {
    SettingsView()
        .modelContainer(WarrantyPreviewSample.container)
}