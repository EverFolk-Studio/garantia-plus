import Foundation
import Observation
import SwiftUI
import SwiftData

// MARK: - WarrantyFormViewModel
//
// ViewModel del formulario "Nueva garantía" / "Editar garantía".
// Soporta creación y edición, adjuntos pendientes (imagen/PDF),
// autocompletado OCR (solo campos vacíos o no tocados por el usuario)
// y guardado en SwiftData con recordatorio local.

@MainActor
@Observable
final class WarrantyFormViewModel {

    // MARK: - Constantes

    static let warrantyMonthPresets: [Int] = [12, 24, 36, 60]
    static let reminderOptions: [Int] = [0, 7, 15, 30, 60]

    // MARK: - Modo (crear / editar)

    let item: WarrantyItem?
    var isEditing: Bool { item != nil }

    // MARK: - Campos

    var productName: String
    var storeName: String
    var category: WarrantyCategory
    var purchaseDate: Date {
        didSet {
            if !isApplyingOCR, oldValue != purchaseDate {
                purchaseDateEditedByUser = true
            }
        }
    }
    var warrantyMonths: Int
    var priceText: String
    var serialNumber: String
    var notes: String
    var reminderDaysBefore: Int

    // MARK: - Estado de adjuntos

    /// Imagen pendiente por escaneo o importación desde Fotos.
    var pendingImage: UIImage?
    /// Datos PDF pendientes por importación.
    var pendingPDFData: Data?
    /// Adjunto ya persistido en el ítem que se está editando.
    var existingAttachmentFileName: String?
    var existingAttachmentType: String?

    var hasPendingAttachment: Bool { pendingImage != nil || pendingPDFData != nil }

    var hasExistingAttachment: Bool {
        guard let filename = existingAttachmentFileName else { return false }
        return ReceiptStorageService.exists(filename: filename)
    }

    var hasAttachment: Bool { hasPendingAttachment || hasExistingAttachment }

    /// Imagen de previsualización: primero el adjunto pendiente,
    /// después el adjunto guardado (solo si es tipo imagen).
    var attachmentPreview: UIImage? {
        if let pendingImage { return pendingImage }
        guard
            let filename = existingAttachmentFileName,
            existingAttachmentType == WarrantyItem.AttachmentType.image.rawValue
        else { return nil }
        return try? ReceiptStorageService.loadImage(filename: filename)
    }

    var attachmentTitle: String {
        if pendingPDFData != nil { return "Factura PDF adjunta" }
        return "Ticket adjunto"
    }

    // MARK: - OCR / errores / feedback

    var isRunningOCR = false
    var ocrBannerMessage: String?
    /// Se incrementa en cada pasada OCR completada; dispara el haptic `.success`.
    var ocrCompletionCount = 0
    var errorMessage: String?
    var saveSuccessTrigger = false

    // MARK: - Internos

    private let receiptStore: any ReceiptStoring
    private let notificationScheduler: any NotificationScheduling
    private var isApplyingOCR = false
    private var purchaseDateEditedByUser = false

    // MARK: - Init

    /// - Parameters:
    ///   - item: `WarrantyItem` existente en modo edición; `nil` para crear.
    ///   - pendingImage: Imagen recién escaneada/importada para adjuntar.
    ///   - pendingPDFData: PDF recién importado para adjuntar.
    ///   - receiptStore: Almacenamiento de tickets (mockeable en tests).
    ///   - notificationScheduler: Programación de recordatorios (mockeable en tests).
    init(
        item: WarrantyItem? = nil,
        pendingImage: UIImage? = nil,
        pendingPDFData: Data? = nil,
        receiptStore: any ReceiptStoring = DefaultReceiptStore(),
        notificationScheduler: any NotificationScheduling = NotificationService()
    ) {
        self.item = item
        self.pendingImage = pendingImage
        self.pendingPDFData = pendingPDFData
        self.receiptStore = receiptStore
        self.notificationScheduler = notificationScheduler

        if let item {
            self.productName = item.productName
            self.storeName = item.storeName
            self.category = item.category
            self.purchaseDate = item.purchaseDate
            self.warrantyMonths = item.warrantyMonths
            self.priceText = item.priceAmount.map(Self.formattedAmount) ?? ""
            self.serialNumber = item.serialNumber
            self.notes = item.notes
            self.reminderDaysBefore = item.reminderDaysBefore
            self.existingAttachmentFileName = item.attachmentFileName
            self.existingAttachmentType = item.attachmentTypeRaw
        } else {
            self.productName = ""
            self.storeName = ""
            self.category = .other
            self.purchaseDate = Calendar.current.startOfDay(for: Date())
            self.warrantyMonths = 36
            self.priceText = ""
            self.serialNumber = ""
            self.notes = ""
            self.reminderDaysBefore = 30
        }
    }

    // MARK: - OCR

    /// Ejecuta OCR sobre una imagen y autocompleta los campos del formulario.
    func applyOCR(from image: UIImage) async {
        guard !isRunningOCR else { return }
        isRunningOCR = true
        ocrBannerMessage = nil
        defer { isRunningOCR = false }

        do {
            let result = try await OCRService.recognizeText(from: image)
            applyOCRResult(result)
        } catch {
            ocrBannerMessage = "No se pudo leer el documento. Completa los campos a mano."
        }
        ocrCompletionCount += 1
    }

    /// Ejecuta OCR sobre un PDF y autocompleta los campos del formulario.
    func applyOCR(fromPDFData data: Data) async {
        guard !isRunningOCR else { return }
        isRunningOCR = true
        ocrBannerMessage = nil
        defer { isRunningOCR = false }

        do {
            let result = try await OCRService.recognizeText(fromPDFData: data)
            applyOCRResult(result)
        } catch {
            ocrBannerMessage = "No se pudo leer el PDF. Completa los campos a mano."
        }
        ocrCompletionCount += 1
    }

    /// Rellena `storeName`, `purchaseDate` y `priceText` solo si están vacíos
    /// o no han sido modificados por el usuario.
    private func applyOCRResult(_ result: OCRParseResult) {
        isApplyingOCR = true
        defer { isApplyingOCR = false }

        var detectedCount = 0

        if storeName.trimmingCharacters(in: .whitespaces).isEmpty,
           let store = result.detectedStore,
           !store.isEmpty {
            storeName = store
            detectedCount += 1
        }

        if !purchaseDateEditedByUser, let date = result.detectedDate {
            purchaseDate = date
            detectedCount += 1
        }

        if priceText.trimmingCharacters(in: .whitespaces).isEmpty,
           let amount = result.detectedAmount {
            priceText = Self.formattedAmount(amount)
            detectedCount += 1
        }

        ocrBannerMessage = detectedCount > 0
            ? "Datos extraídos del documento: revisa tienda, fecha e importe."
            : "No se han detectado datos. Completa los campos a mano."
    }

    // MARK: - Guardado

    /// Valida, persiste el adjunto, inserta/actualiza el `WarrantyItem` en
    /// `context` y programa o cancela el recordatorio local.
    /// - Returns: `true` si se guardó correctamente.
    func save(in context: ModelContext) async -> Bool {
        guard !isRunningOCR else {
            errorMessage = "Espera a que termine la lectura del ticket."
            return false
        }
        errorMessage = nil

        let name = String(productName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(120))
        guard !name.isEmpty else {
            errorMessage = "Introduce el nombre del producto."
            return false
        }

        let store = String(storeName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(100))
        let clampedMonths = min(max(warrantyMonths, 1), 240)
        let price = parsedPriceAmount
        if let price, price < 0 {
            errorMessage = "El importe no puede ser negativo."
            return false
        }
        let safeSerial = String(serialNumber.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
        let safeNotes = String(notes.trimmingCharacters(in: .whitespacesAndNewlines).prefix(1000))

        do {
            // 1. Adjunto: persistir el pendiente (si lo hay).
            var attachmentFileName = existingAttachmentFileName
            var attachmentType = existingAttachmentType
            if let pendingImage {
                attachmentFileName = try receiptStore.saveUIImage(pendingImage)
                attachmentType = WarrantyItem.AttachmentType.image.rawValue
            } else if let pendingPDFData {
                attachmentFileName = try receiptStore.savePDF(pendingPDFData)
                attachmentType = WarrantyItem.AttachmentType.pdf.rawValue
            }

            // 2. Insertar o actualizar.
            let targetID: UUID
            if let item {
                item.productName = name
                item.storeName = store
                item.category = category
                item.purchaseDate = purchaseDate
                item.warrantyMonths = clampedMonths
                item.priceAmount = price
                item.serialNumber = safeSerial
                item.notes = safeNotes
                item.reminderDaysBefore = reminderDaysBefore
                item.attachmentFileName = attachmentFileName
                item.attachmentTypeRaw = attachmentType
                targetID = item.id
            } else {
                let newItem = WarrantyItem(
                    productName: name,
                    storeName: store,
                    category: category,
                    purchaseDate: purchaseDate,
                    warrantyMonths: clampedMonths,
                    priceAmount: price,
                    serialNumber: safeSerial,
                    notes: safeNotes,
                    attachmentFileName: attachmentFileName,
                    attachmentTypeRaw: attachmentType,
                    reminderDaysBefore: reminderDaysBefore
                )
                context.insert(newItem)
                targetID = newItem.id
            }

            try context.save()

            // 3. Recordatorio local (09:00, N días antes del vencimiento).
            let expirationDate = Calendar.current.date(
                byAdding: .month,
                value: clampedMonths,
                to: purchaseDate
            ) ?? purchaseDate

            if reminderDaysBefore > 0 {
                let authorized = await notificationScheduler.requestAuthorization()
                if authorized {
                    await notificationScheduler.scheduleReminder(
                        id: targetID,
                        productName: name,
                        storeName: store,
                        expirationDate: expirationDate,
                        daysBefore: reminderDaysBefore
                    )
                }
            } else {
                notificationScheduler.cancelReminder(id: targetID)
            }

            saveSuccessTrigger.toggle()
            return true
        } catch {
            errorMessage = "No se pudo guardar la garantía. Inténtalo de nuevo."
            return false
        }
    }

    // MARK: - Helpers

    /// Convierte `priceText` a `Double` ("129,99" → 129.99, tolera "€" y "EUR").
    var parsedPriceAmount: Double? {
        let raw = priceText.trimmingCharacters(in: .whitespaces)
        guard !raw.isEmpty else { return nil }

        var cleaned = raw
            .replacingOccurrences(of: "€", with: "")
            .replacingOccurrences(of: "EUR", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: " ", with: "")

        if cleaned.contains(",") {
            cleaned = cleaned.replacingOccurrences(of: ".", with: "")
            cleaned = cleaned.replacingOccurrences(of: ",", with: ".")
        }

        guard let value = Double(cleaned), value >= 0 else { return nil }
        return value
    }

    private static let amountFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "es-ES")
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 2
        return formatter
    }()

    private static func formattedAmount(_ amount: Double) -> String {
        amountFormatter.string(from: NSNumber(value: amount)) ?? ""
    }
}