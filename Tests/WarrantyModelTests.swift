import Testing
import Foundation
import SwiftData
@testable import GarantiaPlus

@MainActor
@Suite("WarrantyItem Model Tests")
struct WarrantyModelTests {

    // MARK: - Test Container

    private var testContainer: ModelContainer {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        return try! ModelContainer(for: WarrantyItem.self, configurations: config)
    }

    // MARK: - expirationDate Tests

    @Test("expirationDate adds warrantyMonths to purchaseDate")
    func expirationDateCalculation() throws {
        let container = testContainer
        let context = container.mainContext

        let purchaseDate = DateComponents(calendar: .current, year: 2024, month: 1, day: 15).date!
        let item = WarrantyItem(
            productName: "Test Product",
            storeName: "Test Store",
            category: .electronics,
            purchaseDate: purchaseDate,
            warrantyMonths: 24
        )

        let expectedExpiration = Calendar.current.date(byAdding: .month, value: 24, to: purchaseDate)!
        #expect(item.expirationDate == expectedExpiration)
    }

    @Test("expirationDate with default 36 months")
    func expirationDateDefaultMonths() throws {
        let purchaseDate = DateComponents(calendar: .current, year: 2024, month: 6, day: 1).date!
        let item = WarrantyItem(
            productName: "Test Product",
            storeName: "Test Store",
            category: .appliances,
            purchaseDate: purchaseDate
        )

        let expectedExpiration = Calendar.current.date(byAdding: .month, value: 36, to: purchaseDate)!
        #expect(item.expirationDate == expectedExpiration)
    }

    // MARK: - daysRemaining Tests

    @Test("daysRemaining positive for future expiration")
    func daysRemainingFuture() throws {
        let futureDate = Calendar.current.date(byAdding: .day, value: 45, to: Date())!
        let purchaseDate = Calendar.current.date(byAdding: .month, value: -12, to: futureDate)!

        let item = WarrantyItem(
            productName: "Test Product",
            storeName: "Test Store",
            category: .home,
            purchaseDate: purchaseDate,
            warrantyMonths: 12
        )

        #expect(item.daysRemaining == 45)
    }

    @Test("daysRemaining zero for today expiration")
    func daysRemainingToday() throws {
        let today = Calendar.current.startOfDay(for: Date())
        let purchaseDate = Calendar.current.date(byAdding: .month, value: -12, to: today)!

        let item = WarrantyItem(
            productName: "Test Product",
            storeName: "Test Store",
            category: .tools,
            purchaseDate: purchaseDate,
            warrantyMonths: 12
        )

        #expect(item.daysRemaining == 0)
    }

    @Test("daysRemaining negative for past expiration")
    func daysRemainingPast() throws {
        let pastDate = Calendar.current.date(byAdding: .day, value: -10, to: Date())!
        let purchaseDate = Calendar.current.date(byAdding: .month, value: -12, to: pastDate)!

        let item = WarrantyItem(
            productName: "Test Product",
            storeName: "Test Store",
            category: .other,
            purchaseDate: purchaseDate,
            warrantyMonths: 12
        )

        #expect(item.daysRemaining == -10)
    }

    // MARK: - status Tests

    @Test("status active when daysRemaining > 30")
    func statusActive() throws {
        let futureDate = Calendar.current.date(byAdding: .day, value: 60, to: Date())!
        let purchaseDate = Calendar.current.date(byAdding: .month, value: -12, to: futureDate)!

        let item = WarrantyItem(
            productName: "Test Product",
            storeName: "Test Store",
            category: .electronics,
            purchaseDate: purchaseDate,
            warrantyMonths: 12
        )

        #expect(item.status == .active)
    }

    @Test("status expiringSoon when daysRemaining between 0 and 30")
    func statusExpiringSoon() throws {
        let futureDate = Calendar.current.date(byAdding: .day, value: 15, to: Date())!
        let purchaseDate = Calendar.current.date(byAdding: .month, value: -12, to: futureDate)!

        let item = WarrantyItem(
            productName: "Test Product",
            storeName: "Test Store",
            category: .electronics,
            purchaseDate: purchaseDate,
            warrantyMonths: 12
        )

        #expect(item.status == .expiringSoon)
    }

    @Test("status expiringSoon when daysRemaining is exactly 30")
    func statusExpiringSoonBoundary() throws {
        let futureDate = Calendar.current.date(byAdding: .day, value: 30, to: Date())!
        let purchaseDate = Calendar.current.date(byAdding: .month, value: -12, to: futureDate)!

        let item = WarrantyItem(
            productName: "Test Product",
            storeName: "Test Store",
            category: .electronics,
            purchaseDate: purchaseDate,
            warrantyMonths: 12
        )

        #expect(item.status == .expiringSoon)
    }

    @Test("status expiringSoon when daysRemaining is exactly 0")
    func statusExpiringSoonZero() throws {
        let today = Calendar.current.startOfDay(for: Date())
        let purchaseDate = Calendar.current.date(byAdding: .month, value: -12, to: today)!

        let item = WarrantyItem(
            productName: "Test Product",
            storeName: "Test Store",
            category: .electronics,
            purchaseDate: purchaseDate,
            warrantyMonths: 12
        )

        #expect(item.status == .expiringSoon)
    }

    @Test("status expired when daysRemaining < 0")
    func statusExpired() throws {
        let pastDate = Calendar.current.date(byAdding: .day, value: -5, to: Date())!
        let purchaseDate = Calendar.current.date(byAdding: .month, value: -12, to: pastDate)!

        let item = WarrantyItem(
            productName: "Test Product",
            storeName: "Test Store",
            category: .electronics,
            purchaseDate: purchaseDate,
            warrantyMonths: 12
        )

        #expect(item.status == .expired)
    }

    // MARK: - SwiftData Insert/Fetch Tests

    @Test("WarrantyItem insertion and fetch in SwiftData")
    func warrantyItemInsertAndFetch() throws {
        let container = testContainer
        let context = container.mainContext

        let item = WarrantyItem(
            productName: "Test Product",
            storeName: "Test Store",
            category: .appliances,
            purchaseDate: Date(),
            warrantyMonths: 24,
            priceAmount: 299.99,
            serialNumber: "SN123456",
            notes: "Test notes"
        )

        context.insert(item)
        try context.save()

        let targetID = item.id
        let descriptor = FetchDescriptor<WarrantyItem>(predicate: #Predicate { $0.id == targetID })
        let results = try context.fetch(descriptor)

        #expect(results.count == 1)
        let fetched = results.first!
        #expect(fetched.productName == "Test Product")
        #expect(fetched.storeName == "Test Store")
        #expect(fetched.category == .appliances)
        #expect(fetched.warrantyMonths == 24)
        #expect(fetched.priceAmount == 299.99)
        #expect(fetched.serialNumber == "SN123456")
        #expect(fetched.notes == "Test notes")
    }

    @Test("Multiple WarrantyItems fetch with predicate")
    func multipleItemsFetch() throws {
        let container = testContainer
        let context = container.mainContext

        let item1 = WarrantyItem(
            productName: "Product A",
            storeName: "Store 1",
            category: .electronics,
            purchaseDate: Date(),
            warrantyMonths: 12
        )
        let item2 = WarrantyItem(
            productName: "Product B",
            storeName: "Store 2",
            category: .appliances,
            purchaseDate: Date(),
            warrantyMonths: 36
        )
        let item3 = WarrantyItem(
            productName: "Product C",
            storeName: "Store 1",
            category: .tools,
            purchaseDate: Date(),
            warrantyMonths: 24
        )

        context.insert(item1)
        context.insert(item2)
        context.insert(item3)
        try context.save()

        let electronicsDescriptor = FetchDescriptor<WarrantyItem>(predicate: #Predicate { $0.categoryRaw == "electronics" })
        let electronics = try context.fetch(electronicsDescriptor)
        #expect(electronics.count == 1)
        #expect(electronics.first?.productName == "Product A")

        let store1Descriptor = FetchDescriptor<WarrantyItem>(predicate: #Predicate { $0.storeName == "Store 1" })
        let store1Items = try context.fetch(store1Descriptor)
        #expect(store1Items.count == 2)
    }

    // MARK: - formattedPrice Tests

    @Test("formattedPrice returns formatted string for EUR")
    func formattedPriceEUR() throws {
        let item = WarrantyItem(
            productName: "Test",
            storeName: "Store",
            category: .other,
            purchaseDate: Date(),
            priceAmount: 1299.99,
            currencyCode: "EUR"
        )

        let formatted = item.formattedPrice
        #expect(formatted != nil)
        #expect(formatted!.contains("1.299,99") || formatted!.contains("1,299.99") || formatted!.contains("1299,99"))
    }

    @Test("formattedPrice returns nil when priceAmount is nil")
    func formattedPriceNil() throws {
        let item = WarrantyItem(
            productName: "Test",
            storeName: "Store",
            category: .other,
            purchaseDate: Date(),
            priceAmount: nil
        )

        #expect(item.formattedPrice == nil)
    }

    // MARK: - WarrantyCategory Tests

    @Test("WarrantyCategory all cases have displayName and systemImage")
    func warrantyCategoryProperties() throws {
        for category in WarrantyCategory.allCases {
            #expect(!category.displayName.isEmpty)
            #expect(!category.systemImage.isEmpty)
        }
    }

    @Test("WarrantyCategory raw values match expected")
    func warrantyCategoryRawValues() throws {
        #expect(WarrantyCategory.appliances.rawValue == "appliances")
        #expect(WarrantyCategory.electronics.rawValue == "electronics")
        #expect(WarrantyCategory.home.rawValue == "home")
        #expect(WarrantyCategory.tools.rawValue == "tools")
        #expect(WarrantyCategory.other.rawValue == "other")
    }

    // MARK: - OCRParseResult Tests

    @Test("OCRParseResult is Sendable and holds parsed data")
    func ocrParseResult() throws {
        let date = Date()
        let result = OCRParseResult(
            rawText: "Sample OCR text",
            detectedStore: "MediaMarkt",
            detectedDate: date,
            detectedAmount: 499.99
        )

        #expect(result.rawText == "Sample OCR text")
        #expect(result.detectedStore == "MediaMarkt")
        #expect(result.detectedDate == date)
        #expect(result.detectedAmount == 499.99)
    }
}

@Suite("ReceiptStorageService Tests")
struct ReceiptStorageServiceTests {

    private let testFilename = "test_\(UUID().uuidString).jpg"
    private let testPDFName = "test_\(UUID().uuidString).pdf"
    private let testImageData: Data = {
        // Create a minimal 1x1 pixel JPEG
        let pixelData: [UInt8] = [0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00, 0x01]
        return Data(pixelData)
    }()

    private let testPDFData: Data = {
        // PDF 1.4 header with Latin-1 annotations
        var data = Data("%PDF-1.4\n%".utf8)
        data.append(contentsOf: [0xE2, 0xE3, 0xCF, 0xD3] as [UInt8])
        data.append(contentsOf: "1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] >>\nendobj\nxref\n0 4\n0000000000 65535 f\n0000000009 00000 n\n0000000115 00000 n\ntrailer\n<< /Size 4 /Root 1 0 R >>\nstartxref\n193\n%%EOF".data(using: .utf8)!)
        return data
    }()

    @Test("ReceiptStorageService save/load/delete JPEG roundtrip")
    func saveLoadDeleteJPEG() throws {
        // Save
        let filename = try ReceiptStorageService.saveImage(testImageData)
        #expect(filename.hasSuffix(".jpg"))

        // Load
        let loadedData = try ReceiptStorageService.loadData(filename: filename)
        #expect(loadedData == testImageData)

        // Exists
        #expect(ReceiptStorageService.exists(filename: filename))

        // Delete
        try ReceiptStorageService.delete(filename: filename)
        #expect(!ReceiptStorageService.exists(filename: filename))
    }

    @Test("ReceiptStorageService save/load/delete PDF roundtrip")
    func saveLoadDeletePDF() throws {
        // Save
        let filename = try ReceiptStorageService.savePDF(testPDFData)
        #expect(filename.hasSuffix(".pdf"))

        // Load
        let loadedData = try ReceiptStorageService.loadData(filename: filename)
        #expect(loadedData == testPDFData)

        // Exists
        #expect(ReceiptStorageService.exists(filename: filename))

        // Delete
        try ReceiptStorageService.delete(filename: filename)
        #expect(!ReceiptStorageService.exists(filename: filename))
    }

    @Test("ReceiptStorageService load non-existent file throws")
    func loadNonExistentThrows() throws {
        #expect(throws: ReceiptStorageError.self) {
            try ReceiptStorageService.loadData(filename: "non_existent_\(UUID().uuidString).jpg")
        }
    }

    @Test("ReceiptStorageService delete non-existent file throws")
    func deleteNonExistentThrows() throws {
        #expect(throws: ReceiptStorageError.self) {
            try ReceiptStorageService.delete(filename: "non_existent_\(UUID().uuidString).jpg")
        }
    }
}