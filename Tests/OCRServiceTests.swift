import Testing
import Foundation
import Vision
@testable import GarantiaPlus
@testable import GarantiaPlus

@Suite("OCR Service Tests")
struct OCRServiceTests {

    // MARK: - parseReceiptText

    @Test("parseReceiptText detects store from MediaMarkt receipt header")
    func detectMediaMarktStore() {
        let rawText = """
            MEDIA MARKT
            iPhone 15 Pro 128GB
            Precio: 1.259,99 €
            TOTAL 1.259,99 €
            """
        let result = OCRService.parseReceiptText(rawText)
        #expect(result.detectedStore == "MEDIA MARKT")
        #expect(result.rawText == rawText.trimmingCharacters(in: .newlines))
    }

    @Test("parseReceiptText detects store from El Corte Inglés header")
    func detectElCortesInglesStore() {
        let rawText = """
            EL CORTE INGLÉS
            Aspiradora Rowenta
            TOTAL 49,99 €
            """
        let result = OCRService.parseReceiptText(rawText)
        #expect(result.detectedStore == "EL CORTE INGLÉS")
    }

    @Test("parseReceiptText detects store from Amazon receipt header")
    func detectAmazonStore() {
        let rawText = """
            Amazon.es
            Cargador USB
            IMPORTE 29,90 EUR
            """
        let result = OCRService.parseReceiptText(rawText)
        #expect(result.detectedStore == "Amazon.es" || result.detectedStore == "AMAZON.ES")
    }

    @Test("parseReceiptText detects date dd/MM/yyyy")
    func detectDateDDMMYYYY() {
        let rawText = """
            FACTURA 123
            15/03/2024
            """
        let result = OCRService.parseReceiptText(rawText)
        #expect(result.detectedDate != nil)
        #expect(Calendar.current.component(.day, from: result.detectedDate!) == 15)
        #expect(Calendar.current.component(.month, from: result.detectedDate!) == 3)
        #expect(Calendar.current.component(.year, from: result.detectedDate!) == 2024)
    }

    @Test("parseReceiptText detects date dd-MM-yyyy")
    func detectDateDDMMYYYYWithDashes() {
        let rawText = """
            TICKET 587
            21-11-2023
            """
        let result = OCRService.parseReceiptText(rawText)
        #expect(result.detectedDate != nil)
        #expect(Calendar.current.component(.day, from: result.detectedDate!) == 21)
        #expect(Calendar.current.component(.month, from: result.detectedDate!) == 11)
        #expect(Calendar.current.component(.year, from: result.detectedDate!) == 2023)
    }

    @Test("parseReceiptText detects date dd/MM/yy")
    func detectDateDDMMYY() {
        let rawText = """
            SIMPLIFICADA
            07/01/26
            """
        let result = OCRService.parseReceiptText(rawText)
        #expect(result.detectedDate != nil)
    }

    @Test("parseReceiptText detects date yyyy-MM-dd")
    func detectDateYYYYMMDD() {
        let rawText = """
            NIF A1234567X
            2024-06-15
            """
        let result = OCRService.parseReceiptText(rawText)
        #expect(result.detectedDate != nil)
        #expect(Calendar.current.component(.year, from: result.detectedDate!) == 2024)
    }

    @Test("parseReceiptText detects amount with TOTAL and €")
    func detectAmountWithTOTAL() {
        let rawText = """
            LINHA 1: PRODUCTO
            TOTAL 129,99 €
            """
        let result = OCRService.parseReceiptText(rawText)
        #expect(result.detectedAmount == 129.99)
    }

    @Test("parseReceiptText detects amount with IMPORTE")
    func detectAmountWithIMPORTE() {
        let rawText = """
            COMPRA EN TIENDA
            IMPORTE 499.00 EUR
            """
        let result = OCRService.parseReceiptText(rawText)
        #expect(result.detectedAmount == 499.0)
    }

    @Test("parseReceiptText falls back to largest amount when no keyword")
    func detectLargestAmountFallback() {
        let rawText = """
            49,99 €
            29,95 €
            19,99 €
            """
        let result = OCRService.parseReceiptText(rawText)
        #expect(result.detectedAmount == 49.99)
    }

    @Test("parseReceiptText handles generic header words skipped")
    func skipGenericHeaders() {
        let rawText = """
            FACTURA 12345
            TICKET 6789
            SIMPLIFICADA NIF A1234567X
            MEDIA MARKT
            15/03/2024
            TOTAL 129,99 €
            """
        let result = OCRService.parseReceiptText(rawText)
        #expect(result.detectedStore == "MEDIA MARKT")
        #expect(result.detectedDate != nil)
        #expect(result.detectedAmount == 129.99)
    }

    @Test("parseReceiptText returns nil store when only generic words")
    func noStoreWhenOnlyGeneric() {
        let rawText = """
            FACTURA 12345
            TICKET 6789
            SIMPLIFICADA NIF A1234567X
            """
        let result = OCRService.parseReceiptText(rawText)
        #expect(result.detectedStore == nil)
    }

    @Test("OCRParseResult Sendable conformance")
    func ocrParseResultIsSendable() async {
        @Sendable func runTest() -> OCRParseResult {
            OCRService.parseReceiptText("FACTURA TOTAL 100,00 € 15/03/2024")
        }
        let result = await runTest()
        #expect(result.detectedAmount == 100.0)
    }
}