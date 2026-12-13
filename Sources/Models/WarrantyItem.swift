import Foundation
import SwiftData

// MARK: - WarrantyCategory

enum WarrantyCategory: String, Codable, CaseIterable, Sendable, Identifiable {
    case appliances
    case electronics
    case home
    case tools
    case other

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .appliances: return "Electrodomésticos"
        case .electronics: return "Electrónica"
        case .home: return "Hogar"
        case .tools: return "Herramientas"
        case .other: return "Otros"
        }
    }

    var systemImage: String {
        switch self {
        case .appliances: return "washer"
        case .electronics: return "laptopcomputer"
        case .home: return "sofa"
        case .tools: return "wrench.and.screwdriver"
        case .other: return "shippingbox"
        }
    }
}

// MARK: - WarrantyStatus

enum WarrantyStatus: String, Sendable {
    case active
    case expiringSoon
    case expired
}

// MARK: - OCRParseResult

struct OCRParseResult: Sendable {
    let rawText: String
    let detectedStore: String?
    let detectedDate: Date?
    let detectedAmount: Double?
}

// MARK: - WarrantyItem

@Model
final class WarrantyItem {
    var id: UUID
    var productName: String
    var storeName: String
    var categoryRaw: String
    var purchaseDate: Date
    var warrantyMonths: Int
    var priceAmount: Double?
    var currencyCode: String
    var serialNumber: String
    var notes: String
    var attachmentFileName: String?
    var attachmentTypeRaw: String?
    var reminderDaysBefore: Int
    var createdAt: Date

    init(
        id: UUID = UUID(),
        productName: String,
        storeName: String,
        category: WarrantyCategory,
        purchaseDate: Date,
        warrantyMonths: Int = 36,
        priceAmount: Double? = nil,
        currencyCode: String = "EUR",
        serialNumber: String = "",
        notes: String = "",
        attachmentFileName: String? = nil,
        attachmentTypeRaw: String? = nil,
        reminderDaysBefore: Int = 30,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.productName = productName
        self.storeName = storeName
        self.categoryRaw = category.rawValue
        self.purchaseDate = purchaseDate
        self.warrantyMonths = warrantyMonths
        self.priceAmount = priceAmount
        self.currencyCode = currencyCode
        self.serialNumber = serialNumber
        self.notes = notes
        self.attachmentFileName = attachmentFileName
        self.attachmentTypeRaw = attachmentTypeRaw
        self.reminderDaysBefore = reminderDaysBefore
        self.createdAt = createdAt
    }

    // MARK: - Computed Properties

    var category: WarrantyCategory {
        get { WarrantyCategory(rawValue: categoryRaw) ?? .other }
        set { categoryRaw = newValue.rawValue }
    }

    var expirationDate: Date {
        Calendar.current.date(byAdding: .month, value: warrantyMonths, to: purchaseDate) ?? purchaseDate
    }

    var daysRemaining: Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let expiration = calendar.startOfDay(for: expirationDate)
        return calendar.dateComponents([.day], from: today, to: expiration).day ?? 0
    }

    var status: WarrantyStatus {
        let days = daysRemaining
        if days < 0 { return .expired }
        if days <= 30 { return .expiringSoon }
        return .active
    }

    var formattedPrice: String? {
        guard let priceAmount else { return nil }
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode
        return formatter.string(from: NSNumber(value: priceAmount))
    }

    var attachmentType: AttachmentType? {
        guard let attachmentTypeRaw else { return nil }
        return AttachmentType(rawValue: attachmentTypeRaw)
    }

    enum AttachmentType: String {
        case image
        case pdf
    }
}

// MARK: - WarrantyPreviewSample

@MainActor
enum WarrantyPreviewSample {
    static let container: ModelContainer = {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container: ModelContainer
        do {
            container = try ModelContainer(for: WarrantyItem.self, configurations: config)
        } catch {
            preconditionFailure("Unable to create in-memory ModelContainer: \(error)")
        }
        let context = container.mainContext

        let sampleItems = [
            WarrantyItem(
                productName: "Lavadora Samsung EcoBubble",
                storeName: "MediaMarkt",
                category: .appliances,
                purchaseDate: Calendar.current.date(byAdding: .month, value: -6, to: Date())!,
                warrantyMonths: 36,
                priceAmount: 499.00,
                serialNumber: "SM-EB123456",
                notes: "Garantía extendida 3 años"
            ),
            WarrantyItem(
                productName: "MacBook Pro 14 M3",
                storeName: "Apple Store",
                category: .electronics,
                purchaseDate: Calendar.current.date(byAdding: .month, value: -2, to: Date())!,
                warrantyMonths: 24,
                priceAmount: 2399.00,
                serialNumber: "MBP-M3-789012",
                notes: ""
            ),
            WarrantyItem(
                productName: "Taladro Bosch Professional",
                storeName: "Leroy Merlin",
                category: .tools,
                purchaseDate: Calendar.current.date(byAdding: .month, value: -35, to: Date())!,
                warrantyMonths: 36,
                priceAmount: 189.50,
                serialNumber: "BSH-PRO-345",
                notes: "Próximo a vencer"
            )
        ]

        sampleItems.forEach { context.insert($0) }
        return container
    }()

    static var sampleItem: WarrantyItem {
        (try? container.mainContext.fetch(FetchDescriptor<WarrantyItem>()).first) ?? WarrantyItem(
            productName: "Lavadora Samsung EcoBubble",
            storeName: "MediaMarkt",
            category: .appliances,
            purchaseDate: Date(),
            warrantyMonths: 36
        )
    }
}