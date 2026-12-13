import SwiftUI
import SwiftData
import PDFKit

// MARK: - ReceiptPayload

/// Resultado de la carga de un ticket: imagen decodificada y, si es PDF,
/// número de páginas (la imagen es la miniatura de la primera página).
struct ReceiptPayload: Sendable {
    let image: UIImage?
    let pdfPageCount: Int?
}

// MARK: - ReceiptPayloadLoader

/// Carga de tickets fuera del actor principal vía `Task.detached`.
enum ReceiptPayloadLoader {
    /// Carga el archivo usando `store` y devuelve el payload decodificado
    /// (imagen completa o miniatura de la primera página del PDF) sin bloquear el hilo principal.
    static func load(filename: String, store: any ReceiptStoring) async -> ReceiptPayload {
        await Task.detached(priority: .userInitiated) {
            makePayload(filename: filename, store: store)
        }.value
    }

    /// Construye el payload a partir de los datos en disco (no aislado: corre donde lo llamen).
    static func makePayload(filename: String, store: any ReceiptStoring) -> ReceiptPayload {
        guard let data = try? store.loadData(filename: filename) else {
            return ReceiptPayload(image: nil, pdfPageCount: nil)
        }

        if (filename as NSString).pathExtension.lowercased() == "pdf" {
            guard let document = PDFDocument(data: data) else {
                return ReceiptPayload(image: nil, pdfPageCount: nil)
            }
            let pageCount = document.pageCount
            var firstPageImage: UIImage?
            if let page = document.page(at: 0) {
                firstPageImage = page.thumbnail(of: page.bounds(for: .mediaBox).size, for: .mediaBox)
            }
            return ReceiptPayload(image: firstPageImage, pdfPageCount: pageCount)
        }

        return ReceiptPayload(image: UIImage(data: data), pdfPageCount: nil)
    }
}

// MARK: - ReceiptPreviewCard

/// Tarjeta de previsualización del ticket/factura adjunto:
/// - Carga asíncrona (fuera del actor principal) con `ProgressView` mientras carga.
/// - Toque para abrir `ReceiptFullScreenView`.
/// - `ShareLink` para compartir el archivo.
struct ReceiptPreviewCard: View {
    let item: WarrantyItem
    private let store: any ReceiptStoring

    private enum Phase {
        case idle
        case loading
        case loaded(ReceiptPayload)
        case failed
    }

    @State private var phase: Phase = .idle
    @State private var showingFullScreen = false

    init(item: WarrantyItem, store: any ReceiptStoring = DefaultReceiptStore()) {
        self.item = item
        self.store = store
    }

    /// Nombre de archivo del adjunto, o `nil` si no hay adjunto.
    private var attachmentFileName: String? {
        guard let name = item.attachmentFileName, !name.isEmpty else { return nil }
        return name
    }

    private var title: String {
        guard attachmentFileName != nil else { return "Ticket o factura" }
        if item.attachmentTypeRaw == WarrantyItem.AttachmentType.pdf.rawValue {
            return "Factura PDF adjunta"
        }
        return "Ticket adjunto"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(Color("TextPrimary"))
                Spacer()
            }

            previewArea

            if let filename = attachmentFileName {
                HStack {
                    Button {
                        showingFullScreen = true
                    } label: {
                        Text("Ver a pantalla completa")
                            .font(.subheadline)
                            .foregroundStyle(Color("AccentEmerald"))
                    }

                    ShareLink(item: ReceiptStorageService.fileURL(for: filename)) {
                        Text("Compartir")
                    }
                    .font(.subheadline)
                    .foregroundStyle(Color("AccentEmerald"))
                }
            } else {
                Text("No hay ticket adjunto a esta garantía.")
                    .font(.subheadline)
                    .foregroundStyle(Color("TextSecondary"))
            }
        }
        .padding(.horizontal, 8)
        .task(id: attachmentFileName) {
            await load()
        }
        .fullScreenCover(isPresented: $showingFullScreen) {
            if let filename = attachmentFileName {
                ReceiptFullScreenView(filename: filename)
            }
        }
    }

    // MARK: - Preview area

    @ViewBuilder
    private var previewArea: some View {
        if attachmentFileName == nil {
            placeholderArea(systemImage: "doc.richtext")
        } else {
            switch phase {
            case .idle, .loading:
                placeholderArea(systemImage: "doc.text.fill")
                    .overlay(ProgressView())
            case .loaded(let payload):
                if let image = payload.image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(height: 200)
                        .clipped()
                        .clipShape(.rect(cornerRadius: 12))
                } else {
                    placeholderArea(systemImage: "doc.text.fill")
                }
            case .failed:
                placeholderArea(systemImage: "exclamationmark.triangle")
            }
        }
    }

    private func placeholderArea(systemImage: String) -> some View {
        RoundedRectangle(cornerRadius: 12)
            .fill(Color("AccentEmerald").opacity(0.1))
            .frame(height: 200)
            .overlay(
                Image(systemName: systemImage)
                    .font(.largeTitle)
                    .foregroundStyle(Color("AccentEmerald").opacity(0.5))
            )
    }

    // MARK: - Loading

    private func load() async {
        guard let filename = attachmentFileName else {
            phase = .idle
            return
        }
        phase = .loading
        let payload = await ReceiptPayloadLoader.load(filename: filename, store: store)
        if payload.image == nil && payload.pdfPageCount == nil {
            phase = .failed
        } else {
            phase = .loaded(payload)
        }
    }
}

// MARK: - ReceiptFullScreenView

/// Visor a pantalla completa del ticket/factura (imagen o primera página del PDF)
/// con compartir y cierre.
struct ReceiptFullScreenView: View {
    let filename: String

    @Environment(\.dismiss) private var dismiss
    @State private var payload: ReceiptPayload?
    private let store: any ReceiptStoring

    init(filename: String, store: any ReceiptStoring = DefaultReceiptStore()) {
        self.filename = filename
        self.store = store
    }

    var body: some View {
        NavigationStack {
            Group {
                if let loaded = payload {
                    if let image = loaded.image {
                        VStack(spacing: 16) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFit()

                            if let pageCount = loaded.pdfPageCount, pageCount > 0 {
                                Text("\(pageCount) página\(pageCount > 1 ? "s" : "") de factura PDF")
                                    .font(.subheadline)
                                    .foregroundStyle(Color("TextSecondary"))
                            }
                        }
                    } else {
                        placeholderView
                    }
                } else {
                    ProgressView()
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color("BackgroundPrimary"))
            .navigationTitle("Ticket / Factura")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cerrar") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: ReceiptStorageService.fileURL(for: filename))
                }
            }
            .task(id: filename) {
                payload = await ReceiptPayloadLoader.load(filename: filename, store: store)
            }
        }
    }

    private var placeholderView: some View {
        RoundedRectangle(cornerRadius: 12)
            .fill(Color("AccentEmerald").opacity(0.1))
            .frame(height: 300)
            .overlay(
                Image(systemName: "doc.text.fill")
                    .font(.largeTitle)
                    .foregroundStyle(Color("AccentEmerald").opacity(0.5))
            )
    }
}

// MARK: - Previews

#Preview("Sin adjunto") {
    ReceiptPreviewCard(item: WarrantyPreviewSample.sampleItem)
        .modelContainer(WarrantyPreviewSample.container)
        .padding()
        .background(Color("BackgroundPrimary"))
}

#Preview("Con adjunto") {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: WarrantyItem.self, configurations: config)
    let item = WarrantyItem(
        productName: "Smart TV LG 55\"",
        storeName: "El Corte Inglés",
        category: .electronics,
        purchaseDate: Calendar.current.date(byAdding: .month, value: -3, to: .now)!
    )
    if let icon = UIImage(systemName: "tv"),
       let filename = try? DefaultReceiptStore().saveUIImage(icon) {
        item.attachmentFileName = filename
        item.attachmentTypeRaw = WarrantyItem.AttachmentType.image.rawValue
    }
    container.mainContext.insert(item)
    try? container.mainContext.save()

    return ReceiptPreviewCard(item: item)
        .modelContainer(container)
        .padding()
        .background(Color("BackgroundPrimary"))
}