import Foundation
import UIKit
import SwiftData

// MARK: - ReceiptStoring

/// Abstracción del almacenamiento de tickets/facturas.
/// Permite inyectar mocks en tests sin tocar `ReceiptStorageService`.
protocol ReceiptStoring: Sendable {
    /// Guarda una `UIImage` y devuelve el nombre de archivo relativo.
    func saveUIImage(_ image: UIImage) throws -> String

    /// Guarda los datos de un PDF y devuelve el nombre de archivo relativo.
    func savePDF(_ data: Data) throws -> String

    /// Carga los datos del archivo dado su nombre relativo.
    func loadData(filename: String) throws -> Data

    /// Elimina el archivo dado su nombre relativo.
    func delete(filename: String) throws
}

// MARK: - DefaultReceiptStore

/// Implementación por defecto: envuelve los métodos estáticos de `ReceiptStorageService`.
struct DefaultReceiptStore: ReceiptStoring {
    func saveUIImage(_ image: UIImage) throws -> String {
        try ReceiptStorageService.saveUIImage(image)
    }

    func savePDF(_ data: Data) throws -> String {
        try ReceiptStorageService.savePDF(data)
    }

    func loadData(filename: String) throws -> Data {
        try ReceiptStorageService.loadData(filename: filename)
    }

    func delete(filename: String) throws {
        try ReceiptStorageService.delete(filename: filename)
    }
}

// MARK: - NotificationScheduling

/// Abstracción de la programación de recordatorios locales.
/// Permite inyectar mocks en tests sin tocar `UNUserNotificationCenter`.
protocol NotificationScheduling: Sendable {
    /// Solicita autorización de notificaciones locales.
    func requestAuthorization() async -> Bool

    /// Programa un recordatorio local a las 09:00, `daysBefore` días antes de `expirationDate`.
    func scheduleReminder(
        id: UUID,
        productName: String,
        storeName: String,
        expirationDate: Date,
        daysBefore: Int
    ) async

    /// Cancela un recordatorio concreto por su identificador.
    func cancelReminder(id: UUID)

    /// Cancela todos los recordatorios programados.
    func cancelAllReminders()
}

// MARK: - WarrantyStore

/// Operaciones que combinan varios servicios (adjuntos + recordatorios + SwiftData):
/// borrado de un ítem y borrado total de datos.
///
/// - Note: Inyecta `ReceiptStoring` y `NotificationScheduling` para testabilidad.
@MainActor
@Observable
final class WarrantyStore {
    private let receiptStore: any ReceiptStoring
    private let notificationScheduler: any NotificationScheduling

    init(
        receiptStore: any ReceiptStoring = DefaultReceiptStore(),
        notificationScheduler: any NotificationScheduling = NotificationService()
    ) {
        self.receiptStore = receiptStore
        self.notificationScheduler = notificationScheduler
    }

    /// Elimina una garantía: borra su adjunto (si existe), cancela su recordatorio
    /// y la borra de SwiftData guardando el contexto.
    func delete(item: WarrantyItem, in context: ModelContext) {
        if let filename = item.attachmentFileName {
            try? receiptStore.delete(filename: filename)
        }
        notificationScheduler.cancelReminder(id: item.id)
        context.delete(item)
        try? context.save()
    }

    /// Elimina todas las garantías listadas: borra todos los adjuntos,
    /// borra todos los ítems, guarda el contexto y cancela todos los recordatorios.
    func deleteAll(items: [WarrantyItem], in context: ModelContext) {
        for item in items {
            if let filename = item.attachmentFileName {
                try? receiptStore.delete(filename: filename)
            }
        }
        for item in items {
            context.delete(item)
        }
        try? context.save()
        notificationScheduler.cancelAllReminders()
    }
}