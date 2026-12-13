import Testing
import Foundation
import SwiftData
import UIKit
@testable import GarantiaPlus

// MARK: - Mocks

/// `ReceiptStoring` en memoria: registra guardados/borrados e inyecta fallos si se desea.
final class MockReceiptStore: ReceiptStoring, @unchecked Sendable {
    var savedImageFilenames: [String] = []
    var savedPDFFilenames: [String] = []
    var deletedFilenames: [String] = []
    var storeFailure: Error?

    func saveUIImage(_ image: UIImage) throws -> String {
        if let storeFailure { throw storeFailure }
        let filename = "IMG-\(UUID().uuidString).jpg"
        savedImageFilenames.append(filename)
        return filename
    }

    func savePDF(_ data: Data) throws -> String {
        if let storeFailure { throw storeFailure }
        let filename = "PDF-\(UUID().uuidString).pdf"
        savedPDFFilenames.append(filename)
        return filename
    }

    func loadData(filename: String) throws -> Data {
        Data()
    }

    func delete(filename: String) throws {
        if let storeFailure { throw storeFailure }
        deletedFilenames.append(filename)
    }
}

/// `NotificationScheduling` en memoria: registra autorizaciones, recordatorios y cancelaciones.
final class MockNotificationScheduler: NotificationScheduling, @unchecked Sendable {
    var authorizationGranted = true
    var scheduled: [(id: UUID, productName: String, storeName: String, expirationDate: Date, daysBefore: Int)] = []
    var cancelledIDs: [UUID] = []
    var cancelAllCallCount = 0

    func requestAuthorization() async -> Bool {
        authorizationGranted
    }

    func scheduleReminder(
        id: UUID,
        productName: String,
        storeName: String,
        expirationDate: Date,
        daysBefore: Int
    ) async {
        scheduled.append((id: id, productName: productName, storeName: storeName, expirationDate: expirationDate, daysBefore: daysBefore))
    }

    func cancelReminder(id: UUID) {
        cancelledIDs.append(id)
    }

    func cancelAllReminders() {
        cancelAllCallCount += 1
    }
}

// MARK: - WarrantyStore Tests

@MainActor
@Suite("WarrantyStore Tests", .serialized)
struct WarrantyStoreTests {

    // MARK: - Helpers

    /// Contenedor SwiftData efímero (en memoria) para cada test.
    private func makeContainer() throws -> ModelContainer {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        return try ModelContainer(for: WarrantyItem.self, configurations: config)
    }

    private func makeItem(
        _ context: ModelContext,
        name: String = "Lavadora Bosch",
        attachment: String? = nil
    ) -> WarrantyItem {
        let item = WarrantyItem(
            productName: name,
            storeName: "MediaMarkt",
            category: .appliances,
            purchaseDate: Calendar.current.date(byAdding: .month, value: -12, to: .now)!,
            attachmentFileName: attachment
        )
        context.insert(item)
        return item
    }

    // MARK: - WarrantyStore.delete

    @Test("WarrantyStore.delete removes the attachment, cancels the reminder and deletes the item")
    func deleteRemovesAttachmentCancelsReminderAndDeletesItem() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let item = makeItem(context, attachment: "receipt-1.jpg")
        try context.save()

        let receiptStore = MockReceiptStore()
        let scheduler = MockNotificationScheduler()
        let store = WarrantyStore(receiptStore: receiptStore, notificationScheduler: scheduler)

        store.delete(item: item, in: context)

        #expect(receiptStore.deletedFilenames == ["receipt-1.jpg"])
        #expect(scheduler.cancelledIDs == [item.id])
        #expect(try context.fetchCount(FetchDescriptor<WarrantyItem>()) == 0)
    }

    @Test("WarrantyStore.delete without attachment skips receipt deletion but still cancels the reminder")
    func deleteWithoutAttachment() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let item = makeItem(context, attachment: nil)
        try context.save()

        let receiptStore = MockReceiptStore()
        let scheduler = MockNotificationScheduler()
        let store = WarrantyStore(receiptStore: receiptStore, notificationScheduler: scheduler)

        store.delete(item: item, in: context)

        #expect(receiptStore.deletedFilenames.isEmpty)
        #expect(scheduler.cancelledIDs == [item.id])
        #expect(try context.fetchCount(FetchDescriptor<WarrantyItem>()) == 0)
    }

    // MARK: - WarrantyStore.deleteAll

    @Test("WarrantyStore.deleteAll removes every attachment, every item and cancels all reminders")
    func deleteAllRemovesEverything() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let items = [
            makeItem(context, name: "Lavadora Bosch", attachment: "r-1.jpg"),
            makeItem(context, name: "Smart TV LG", attachment: "r-2.pdf"),
            makeItem(context, name: "Taladro Makita", attachment: nil)
        ]
        try context.save()

        let receiptStore = MockReceiptStore()
        let scheduler = MockNotificationScheduler()
        let store = WarrantyStore(receiptStore: receiptStore, notificationScheduler: scheduler)

        store.deleteAll(items: items, in: context)

        #expect(receiptStore.deletedFilenames == ["r-1.jpg", "r-2.pdf"])
        #expect(scheduler.cancelAllCallCount == 1)
        #expect(try context.fetchCount(FetchDescriptor<WarrantyItem>()) == 0)
    }

    // MARK: - WarrantyFormViewModel.save (with injected mocks)

    @Test("WarrantyFormViewModel.save inserts a new item and persists the pending image attachment")
    func formSaveInsertsItemWithImageAttachment() async throws {
        let container = try makeContainer()
        let context = container.mainContext
        let receiptStore = MockReceiptStore()
        let scheduler = MockNotificationScheduler()
        let viewModel = WarrantyFormViewModel(
            pendingImage: UIImage(),
            receiptStore: receiptStore,
            notificationScheduler: scheduler
        )
        viewModel.productName = "Smart TV"
        viewModel.storeName = "MediaMarkt"
        viewModel.reminderDaysBefore = 0

        let saved = await viewModel.save(in: context)

        #expect(saved)
        #expect(receiptStore.savedImageFilenames.count == 1)
        #expect(scheduler.cancelledIDs.count == 1) // reminderDaysBefore == 0 → cancela

        let item = try context.fetch(FetchDescriptor<WarrantyItem>()).first
        #expect(item != nil)
        #expect(item?.productName == "Smart TV")
        #expect(item?.attachmentFileName == receiptStore.savedImageFilenames.first)
        #expect(item?.attachmentTypeRaw == WarrantyItem.AttachmentType.image.rawValue)
    }

    @Test("WarrantyFormViewModel.save schedules the reminder when authorization is granted")
    func formSaveSchedulesReminderWhenAuthorized() async throws {
        let container = try makeContainer()
        let context = container.mainContext
        let receiptStore = MockReceiptStore()
        let scheduler = MockNotificationScheduler()
        scheduler.authorizationGranted = true
        let viewModel = WarrantyFormViewModel(
            receiptStore: receiptStore,
            notificationScheduler: scheduler
        )
        viewModel.productName = "Microondas"
        viewModel.storeName = "Leroy Merlin"
        viewModel.warrantyMonths = 24
        viewModel.reminderDaysBefore = 15

        let saved = await viewModel.save(in: context)

        #expect(saved)
        #expect(scheduler.scheduled.count == 1)
        let item = try context.fetch(FetchDescriptor<WarrantyItem>()).first
        #expect(item != nil)
        #expect(scheduler.scheduled.first?.id == item?.id)
        #expect(scheduler.scheduled.first?.productName == "Microondas")
        #expect(scheduler.scheduled.first?.storeName == "Leroy Merlin")
        #expect(scheduler.scheduled.first?.daysBefore == 15)
    }

    @Test("WarrantyFormViewModel.save does not schedule a reminder when authorization is denied")
    func formSaveSkipsReminderWhenDenied() async throws {
        let container = try makeContainer()
        let context = container.mainContext
        let receiptStore = MockReceiptStore()
        let scheduler = MockNotificationScheduler()
        scheduler.authorizationGranted = false
        let viewModel = WarrantyFormViewModel(
            receiptStore: receiptStore,
            notificationScheduler: scheduler
        )
        viewModel.productName = "Frigorífico"
        viewModel.storeName = "Fnac"
        viewModel.reminderDaysBefore = 30

        let saved = await viewModel.save(in: context)

        #expect(saved)
        #expect(scheduler.scheduled.isEmpty)
        #expect(try context.fetchCount(FetchDescriptor<WarrantyItem>()) == 1)
    }

    @Test("WarrantyFormViewModel.save fails with an empty product name and inserts nothing")
    func formSaveRejectsEmptyName() async throws {
        let container = try makeContainer()
        let context = container.mainContext
        let receiptStore = MockReceiptStore()
        let scheduler = MockNotificationScheduler()
        let viewModel = WarrantyFormViewModel(
            receiptStore: receiptStore,
            notificationScheduler: scheduler
        )
        viewModel.productName = "   "

        let saved = await viewModel.save(in: context)

        #expect(!saved)
        #expect(viewModel.errorMessage != nil)
        #expect(try context.fetchCount(FetchDescriptor<WarrantyItem>()) == 0)
        #expect(receiptStore.savedImageFilenames.isEmpty)
        #expect(scheduler.scheduled.isEmpty)
    }
}