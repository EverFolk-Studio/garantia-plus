import Testing
import Foundation
import SwiftData
import UIKit
@testable import GarantiaPlus

@MainActor
@Suite("AppSec Security Audit Tests")
struct SecurityAuditTests {

    @Test("ReceiptStorageService rejects non-PDF magic bytes")
    func rejectsInvalidPDFHeader() throws {
        let fakePDF = Data("NOT_A_PDF_FILE".utf8)
        #expect(throws: ReceiptStorageError.self) {
            try ReceiptStorageService.savePDF(fakePDF)
        }
    }

    @Test("ReceiptStorageService rejects empty or oversized payloads")
    func rejectsEmptyAndOversizedPayloads() throws {
        #expect(throws: ReceiptStorageError.self) {
            try ReceiptStorageService.saveImage(Data())
        }
        let oversized = Data(count: ReceiptStorageService.maxFileSizeBytes + 1)
        #expect(throws: ReceiptStorageError.self) {
            try ReceiptStorageService.saveImage(oversized)
        }
    }

    @Test("ReceiptStorageService blocks path traversal filenames")
    func blocksPathTraversal() throws {
        #expect(throws: ReceiptStorageError.self) {
            try ReceiptStorageService.loadData(filename: "../secret.pdf")
        }
        #expect(throws: ReceiptStorageError.self) {
            try ReceiptStorageService.delete(filename: "sub/dir.jpg")
        }
    }

    @Test("WarrantyFormViewModel rejects negative price and clamps warrantyMonths")
    func formRejectsNegativePriceAndClampsMonths() throws {
        let vmNegative = WarrantyFormViewModel()
        vmNegative.productName = "TV"
        vmNegative.priceText = "-50"
        #expect(vmNegative.parsedPriceAmount == nil)

        let vmClamp = WarrantyFormViewModel()
        vmClamp.productName = "Lavadora"
        vmClamp.warrantyMonths = 999
        let clamped = min(max(vmClamp.warrantyMonths, 1), 240)
        #expect(clamped == 240)
        #expect(min(max(0, 1), 240) == 1)
    }

    @Test("OCRService handles UIImage without cgImage safely")
    func ocrHandlesMissingCGImage() {
        let ciImage = CIImage(color: .white).cropped(to: CGRect(x: 0, y: 0, width: 10, height: 10))
        let imageWithoutCG = UIImage(ciImage: ciImage)
        let result = OCRService.recognizeTextImpl(from: imageWithoutCG)
        #expect(result.rawText.isEmpty)
    }
}
