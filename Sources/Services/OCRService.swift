import Foundation
import Vision
import PDFKit
import CoreGraphics

@MainActor
struct OCRService: Sendable {

    // MARK: - Image OCR

    /// Recognizes text from a `UIImage` using Vision's `VNRecognizeTextRequest`.
    /// Runs the Vision request off the main actor via `Task.detached`.
    /// - Parameter image: The image to process.
    /// - Returns: An `OCRParseResult` with parsed store, date, and amount.
    static func recognizeText(from image: UIImage) async throws -> OCRParseResult {
        await Task.detached {
            OCRService.recognizeTextImpl(from: image)
        }.value
    }

    /// Non‑actor‑isolated helper for pure parsing.
    /// Marked `nonisolated` so it can be called from test contexts without
    /// requiring main‑actor isolation.
    nonisolated static func recognizeTextImpl(from image: UIImage) -> OCRParseResult {
        // Performance de la petición Vision en una cola global.
        // Único escritor del resultado (closure global); lectura posterior tras `dispatchGroup.wait()`.
        final class ResultBox: @unchecked Sendable {
            var value: OCRParseResult?
        }

        let placeholder = OCRParseResult(rawText: "", detectedStore: nil, detectedDate: nil, detectedAmount: nil)
        let resultBox = ResultBox()
        let dispatchGroup = DispatchGroup()
        dispatchGroup.enter()
        DispatchQueue.global().async {
            guard let cgImage = image.cgImage else {
                resultBox.value = placeholder
                dispatchGroup.leave()
                return
            }

            let request = VNRecognizeTextRequest { request, _ in
                let observations = request.results as? [VNRecognizedTextObservation] ?? []
                let recognizedStrings = observations
                    .compactMap { $0.topCandidates(1).first?.string }
                    .filter { !$0.isEmpty }

                let text = recognizedStrings.joined(separator: " ")
                resultBox.value = OCRService.parseReceiptText(text)
                dispatchGroup.leave()
            }

            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["es-ES", "en-US"]
            request.usesLanguageCorrection = true

            let imageRequestHandler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try imageRequestHandler.perform([request])
            } catch {
                resultBox.value = placeholder
                dispatchGroup.leave()
            }
        }
        dispatchGroup.wait()

        // Return the captured result, or a placeholder if nil
        return resultBox.value ?? placeholder
    }

    // MARK: - PDF OCR

    /// Recognizes text from PDF data by rendering the first page as a `UIImage` and
    /// delegating to `recognizeText(from:)`.
    /// - Parameter data: PDF data containing at least one page.
    /// - Returns: An `OCRParseResult` with parsed store, date, and amount.
    static func recognizeText(fromPDFData data: Data) async throws -> OCRParseResult {
        // Load PDF and render first page
        guard let pdfDocument = PDFDocument(data: data),
              pdfDocument.pageCount > 0 else {
            throw NSError(domain: "OCRService", code: -2, userInfo: [NSLocalizedDescriptionKey: "Invalid PDF data or no pages"])
        }

        let page = pdfDocument.page(at: 0)
        // Render PDF page to image using UIGraphicsImageRenderer
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 1600, height: 2000))
        let pageImage = renderer.image { renderContext in
            // Fill white background
            renderContext.cgContext.setFillColor(UIColor.white.cgColor)
            renderContext.cgContext.fill(CGRect(x: 0, y: 0, width: 1600, height: 2000))
            // Draw the PDF page using correct PDFKit API
            page?.draw(with: PDFDisplayBox.cropBox, to: renderContext.cgContext)
        }
        guard let cgImage = pageImage.cgImage else {
            throw NSError(domain: "OCRService", code: -3, userInfo: [NSLocalizedDescriptionKey: "Failed to render PDF page"])
        }
        let uiImage = UIImage(cgImage: cgImage)

        return try await recognizeText(from: uiImage)
    }

    // MARK: - Pure Parsing Function

    /// Parses raw OCR text extracted from a Spanish receipt to find store name,
    /// purchase date, and total amount.
    /// - Parameter rawText: The full raw text string from OCR.
    /// - Returns: An `OCRParseResult` with the detected values.
    nonisolated static func parseReceiptText(_ rawText: String) -> OCRParseResult {
        let lines = rawText.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
        let genericWords: Set<String> = ["FACTURA", "TICKET", "SIMPLIFICADA", "NIF", "CIF"]

        // --- detectedStore: first non-empty line that is not a generic word ---
        /// Heuristic: skip lines where any word (uppercased) is in the generic set.
        /// Accept lines that look like store names (uppercase or title case).
        var detectedStore: String?
        for line in lines where !line.isEmpty {
            let words = line.components(separatedBy: .whitespaces)
            let upperWords = words.map { $0.uppercased() }
            // Skip if any word in the line is a generic word (FACTURA, TICKET, SIMPLIFICADA, NIF, CIF)
            let hasGenericWord = upperWords.contains { genericWords.contains($0) }
            if hasGenericWord { continue }
            // Accept if the line looks like a store name (all caps or title case)
            let upper = line.uppercased()
            let isStoreName = (upper == line || line.first?.isUppercase == true)
                && line.count > 2
                && line.rangeOfCharacter(from: .letters) != nil
            if isStoreName {
                detectedStore = line
                break
            }
        }

        // --- detectedDate: regex matching dd/MM/yyyy, dd-MM-yyyy, dd/MM/yy, yyyy-MM-dd ---
        var detectedDate: Date?
        // Combined pattern: dd/MM/yyyy OR dd-MM-yyyy OR dd/MM/yy OR yyyy-MM-dd
        let datePattern = "(\\d{2}[-/]\\d{2}[-/]\\d{4}|\\d{4}[-/]\\d{2}[-/]\\d{2}|\\d{2}[-/]\\d{2}[-/]\\d{2})"
        for line in lines {
            if let match = try? NSRegularExpression(pattern: datePattern, options: []).firstMatch(in: line, options: [], range: NSRange(line.startIndex..<line.endIndex, in: line)) {
                let dateString = (line as NSString).substring(with: match.range)
                // Normalize separators to "-"
                let normalized = dateString.replacingOccurrences(of: "/", with: "-")
                if let date = OCRService.parseDate(from: normalized) {
                    detectedDate = date
                    break
                }
            }
        }

        // --- detectedAmount: lines containing TOTAL / IMPORTE / EUR / €; fallback to largest currency amount ---
        var detectedAmount: Double?
        // First pass: try to find amount on lines with TOTAL/IMPORTE/EUR/€ keywords
        for line in lines {
            let upper = line.uppercased()
            let hasKeyword = upper.contains("TOTAL") || upper.contains("IMPORTE") || upper.contains("EUR") || upper.contains("€")
            if hasKeyword {
                // Extract amount from the line - look for a number pattern (optionally with € or EUR)
                let amount = extractAmount(from: line)
                if let amount = amount {
                    if detectedAmount == nil || amount > detectedAmount! {
                        detectedAmount = amount
                    }
                }
            }
        }

        // Fallback: if no line contained TOTAL/IMPORTE/EUR/€, find the largest standalone currency amount
        if detectedAmount == nil {
            var largest: Double?
            for line in lines {
                let amount = extractAmount(from: line)
                if let amount = amount {
                    if largest == nil || amount > largest! {
                        largest = amount
                    }
                }
            }
            detectedAmount = largest
        }

        return OCRParseResult(
            rawText: rawText,
            detectedStore: detectedStore,
            detectedDate: detectedDate,
            detectedAmount: detectedAmount
        )
    }

    // Extract a currency amount from a line of text.
    /// Looks for patterns like "129,99 €", "499.00 EUR", "TOTAL 129.99", etc.
    /// - Parameter line: The text line to search.
    /// - Returns: The parsed Double amount, or nil if no valid amount found.
    nonisolated static func extractAmount(from line: String) -> Double? {
        // Pattern: a number (with possible comma or dot as decimal separator)
        /// optionally followed by € or EUR (with optional spaces).
        // Try: number then €/EUR
        let patterns = [
            "(?i)([0-9][0-9,.]*)\\s*€",
            "(?i)([0-9][0-9,.]*)\\s*EUR",
            "(?i)€\\s*([0-9][0-9,.]*)",
            "(?i)EUR\\s*([0-9][0-9,.]*)",
        ]

        for pattern in patterns {
            if let match = try? NSRegularExpression(pattern: pattern, options: []).firstMatch(in: line, options: [], range: NSRange(line.startIndex..<line.endIndex, in: line)),
               let range = Range(match.range(at: 1), in: line) {
                let amountString = String(line[range]).replacingOccurrences(of: ",", with: ".")
                return Double(amountString)
            }
        }
        return nil
    }

    // MARK: - Pure Helper Functions (nonisolated static)

    /// Helper: parse a date string normalized to dd-MM-yyyy or yyyy-MM-dd into Date
    /// - Parameter dateString: The date string to parse.
    /// - Returns: A Date? if parsing succeeded.
    nonisolated static func parseDate(from dateString: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "es_ES")
        // Try dd-MM-yyyy
        formatter.dateFormat = "dd-MM-yyyy"
        if let date = formatter.date(from: dateString) { return date }
        // Try dd/MM/yyyy
        formatter.dateFormat = "dd/MM/yyyy"
        if let date = formatter.date(from: dateString) { return date }
        // Try yyyy-MM-dd
        formatter.dateFormat = "yyyy-MM-dd"
        if let date = formatter.date(from: dateString) { return date }
        // Try dd-MM-yy and dd/MM/yy
        formatter.dateFormat = "dd-MM-yy"
        if let date = formatter.date(from: dateString) { return date }
        formatter.dateFormat = "dd/MM/yy"
        if let date = formatter.date(from: dateString) { return date }
        return nil
    }

    /// Helper: parse a currency string like "129,99 €" or "499.00" into Double
    /// - Parameter string: The currency string to parse.
    /// - Returns: A Double? if parsing succeeded.
    nonisolated static func parseAmount(from string: String) -> Double? {
        let cleaned = string.replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "€", with: "")
            .replacingOccurrences(of: "EUR", with: "")
        // Handle Spanish format: 129,99 -> 129.99
        let normalized = cleaned.replacingOccurrences(of: ",", with: ".")
        return NumberFormatter().number(from: normalized)?.doubleValue
    }
}