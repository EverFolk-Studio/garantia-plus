import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import SwiftData

// MARK: - ScanHubView
//
// Pestaña "Escanear" (Diseño 3): cuatro tarjetas de acción para registrar
// una garantía por cualquiera de estos canales:
//   1. Escáner de cámara (VisionKit) — solo donde esté soportado.
//   2. Importación desde Fotos (PhotosPicker).
//   3. Importación de factura PDF (fileImporter).
//   4. Entrada manual directa.
// Con imagen o PDF, abre el formulario precargado con el adjunto y el OCR
// se lanza automáticamente desde su propio `.task`.

struct ScanHubView: View {
    // Estados de presentación
    @State private var showCameraSheet = false
    @State private var showWarrantyForm = false
    @State private var showPDFImporter = false
    @State private var cameraUnavailableAlert = false
    @State private var importErrorAlert = false

    // Mensaje de error del escáner
    @State private var scannerErrorMessage = ""
    @State private var scannerErrorAlert = false

    // Adjunto pendiente para el formulario
    @State private var pendingImage: UIImage?
    @State private var pendingPDFData: Data?

    // Importación desde Fotos
    @State private var photoItem: PhotosPickerItem?

    // MARK: - Body

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Elige cómo quieres registrar el ticket o la factura.")
                        .font(.footnote)
                        .foregroundStyle(Color("TextSecondary"))

                    VStack(spacing: 12) {
                        cameraCard
                        photosCard
                        pdfCard
                        manualCard
                    }
                }
                .padding(16)
            }
            .background(Color("BackgroundPrimary"))
            .navigationTitle("Escanear")
        }
        .sheet(isPresented: $showCameraSheet) {
            DocumentScannerRepresentable(
                onFinish: { image in
                    showCameraSheet = false
                    openForm(pendingImage: image, pendingPDFData: nil)
                },
                onCancel: {
                    showCameraSheet = false
                },
                onError: { message in
                    showCameraSheet = false
                    scannerErrorMessage = message
                    scannerErrorAlert = true
                }
            )
        }
        .fullScreenCover(isPresented: $showWarrantyForm) {
            AddEditWarrantyView(
                pendingImage: pendingImage,
                pendingPDFData: pendingPDFData
            )
        }
        .onChange(of: showWarrantyForm) { _, presenting in
            if !presenting {
                pendingImage = nil
                pendingPDFData = nil
            }
        }
        .onChange(of: photoItem) { _, newItem in
            photoItem = nil
            guard let newItem else { return }
            Task {
                guard
                    let data = try? await newItem.loadTransferable(type: Data.self),
                    let image = UIImage(data: data)
                else {
                    importErrorAlert = true
                    return
                }
                openForm(pendingImage: image, pendingPDFData: nil)
            }
        }
        .fileImporter(
            isPresented: $showPDFImporter,
            allowedContentTypes: [.pdf]
        ) { result in
            handlePDFImport(result)
        }
        .alert("Escáner no disponible", isPresented: $cameraUnavailableAlert) {
            Button("Entendido", role: .cancel) {}
        } message: {
            Text(
                "La cámara no está disponible en este dispositivo o simulador. "
                    + "Importa el ticket desde Fotos, como PDF, o añádelo manualmente."
            )
        }
        .alert("Error al importar", isPresented: $importErrorAlert) {
            Button("Entendido", role: .cancel) {}
        } message: {
            Text("No se pudo leer el archivo seleccionado. Prueba con otro PDF o una foto nítida.")
        }
        .alert("Error del escáner", isPresented: $scannerErrorAlert) {
            Button("Entendido", role: .cancel) {}
        } message: {
            Text(scannerErrorMessage)
        }
    }

    // MARK: - Tarjetas

    private var cameraCard: some View {
        Button {
            if DocumentScannerRepresentable.isSupported {
                showCameraSheet = true
            } else {
                cameraUnavailableAlert = true
            }
        } label: {
            ScanOptionCard(
                title: "Escanear ticket con cámara",
                subtitle: "Sostén el ticket frente a la cámara; detectamos el borde y lo escaneamos.",
                systemImage: "camera.viewfinder"
            )
        }
        .buttonStyle(.plain)
    }

    private var photosCard: some View {
        PhotosPicker(selection: $photoItem, matching: .images) {
            ScanOptionCard(
                title: "Importar desde Fotos",
                subtitle: "Usa un ticket o una factura que ya tienes como foto.",
                systemImage: "photo.on.rectangle"
            )
        }
        .buttonStyle(.plain)
    }

    private var pdfCard: some View {
        Button {
            showPDFImporter = true
        } label: {
            ScanOptionCard(
                title: "Importar factura PDF",
                subtitle: "Elige un PDF desde Archivos o cualquier app que lo comparta.",
                systemImage: "doc.richtext"
            )
        }
        .buttonStyle(.plain)
    }

    private var manualCard: some View {
        Button {
            openForm(pendingImage: nil, pendingPDFData: nil)
        } label: {
            ScanOptionCard(
                title: "Añadir manualmente",
                subtitle: "Rellena producto, tienda, fecha y garantía a mano.",
                systemImage: "square.and.pencil"
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Helpers

    private func openForm(pendingImage: UIImage?, pendingPDFData: Data?) {
        self.pendingImage = pendingImage
        self.pendingPDFData = pendingPDFData
        showWarrantyForm = true
    }

    private func handlePDFImport(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            let accessingResource = url.startAccessingSecurityScopedResource()
            defer {
                if accessingResource {
                    url.stopAccessingSecurityScopedResource()
                }
            }
            let fileSize = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            guard fileSize <= ReceiptStorageService.maxFileSizeBytes,
                  let data = try? Data(contentsOf: url),
                  data.count <= ReceiptStorageService.maxFileSizeBytes else {
                importErrorAlert = true
                return
            }
            openForm(pendingImage: nil, pendingPDFData: data)
        case .failure:
            importErrorAlert = true
        }
    }
}

// MARK: - ScanOptionCard

/// Tarjeta de acción del Diseño 3: SurfaceCard, radio 14, borde hairline 1pt,
/// icono SF Symbol en caja 36x36 (acento al 10%) y chevron de navegación.
private struct ScanOptionCard: View {
    let title: String
    let subtitle: String
    let systemImage: String

    private let cardCornerRadius: CGFloat = 14
    private let iconSize: CGFloat = 36
    private let cardPadding: CGFloat = 14

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color("AccentEmerald").opacity(0.1))
                .frame(width: iconSize, height: iconSize)
                .overlay(
                    Image(systemName: systemImage)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(Color("AccentEmerald"))
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color("TextPrimary"))
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(Color("TextSecondary"))
                    .lineLimit(2)
            }

            Spacer(minLength: 8)

            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color("TextSecondary"))
        }
        .padding(cardPadding)
        .background(Color("SurfaceCard"), in: RoundedRectangle(cornerRadius: cardCornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: cardCornerRadius)
                .strokeBorder(Color("BorderHairline"), lineWidth: 1)
        )
        .contentShape(Rectangle())
    }
}

// MARK: - Preview

#Preview {
    ScanHubView()
        .modelContainer(WarrantyPreviewSample.container)
}