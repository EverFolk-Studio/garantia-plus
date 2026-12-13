import Foundation
import UniformTypeIdentifiers

struct ReceiptStorageService: Sendable {
    private static let directoryName = "Receipts"
    private static let compressionQuality: CGFloat = 0.82
    static let maxFileSizeBytes = 25 * 1024 * 1024 // 25 MB
    private static let writeOptions: Data.WritingOptions = [.atomic, .completeFileProtection]

    private static var receiptsDirectory: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent(directoryName, isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    // MARK: - Save

    /// Guarda una imagen JPEG y devuelve el nombre de archivo relativo (p.ej. "UUID.jpg")
    @discardableResult
    static func saveImage(_ imageData: Data) throws -> String {
        guard !imageData.isEmpty, imageData.count <= maxFileSizeBytes else {
            throw ReceiptStorageError.fileTooLargeOrEmpty
        }
        let filename = "\(UUID().uuidString).jpg"
        let url = receiptsDirectory.appendingPathComponent(filename)
        try imageData.write(to: url, options: writeOptions)
        return filename
    }

    /// Guarda un PDF tras validar cabecera %PDF- y tamaño máximo (25 MB)
    @discardableResult
    static func savePDF(_ pdfData: Data) throws -> String {
        guard !pdfData.isEmpty, pdfData.count <= maxFileSizeBytes else {
            throw ReceiptStorageError.fileTooLargeOrEmpty
        }
        let pdfMagic = Data("%PDF-".utf8)
        guard pdfData.prefix(pdfMagic.count) == pdfMagic else {
            throw ReceiptStorageError.invalidFileFormat
        }
        let filename = "\(UUID().uuidString).pdf"
        let url = receiptsDirectory.appendingPathComponent(filename)
        try pdfData.write(to: url, options: writeOptions)
        return filename
    }

    /// Guarda una UIImage comprimiéndola a JPEG (quality 0.82)
    @discardableResult
    static func saveUIImage(_ image: PlatformImage) throws -> String {
        guard let imageData = image.jpegData(compressionQuality: compressionQuality) else {
            throw ReceiptStorageError.imageConversionFailed
        }
        return try saveImage(imageData)
    }

    // MARK: - Load

    /// Valida que el nombre de archivo sea de un solo segmento sin path-traversal.
    private static func validatedURL(for filename: String) throws -> URL {
        guard !filename.isEmpty,
              !filename.contains("/"),
              !filename.contains("\\"),
              !filename.contains(".."),
              (filename as NSString).lastPathComponent == filename else {
            throw ReceiptStorageError.invalidFilename(filename)
        }
        return receiptsDirectory.appendingPathComponent(filename)
    }

    /// Carga los datos del archivo (imagen o PDF) dado su nombre relativo
    static func loadData(filename: String) throws -> Data {
        let url = try validatedURL(for: filename)
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw ReceiptStorageError.fileNotFound(filename)
        }
        return try Data(contentsOf: url)
    }

    /// Carga una UIImage desde el nombre de archivo
    static func loadImage(filename: String) throws -> PlatformImage {
        let data = try loadData(filename: filename)
        guard let image = PlatformImage(data: data) else {
            throw ReceiptStorageError.imageLoadFailed(filename)
        }
        return image
    }

    // MARK: - Delete

    /// Elimina el archivo dado su nombre relativo
    static func delete(filename: String) throws {
        let url = try validatedURL(for: filename)
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw ReceiptStorageError.fileNotFound(filename)
        }
        try FileManager.default.removeItem(at: url)
    }

    // MARK: - Helpers

    static func fileURL(for filename: String) -> URL {
        (try? validatedURL(for: filename)) ?? receiptsDirectory.appendingPathComponent((filename as NSString).lastPathComponent)
    }

    static func exists(filename: String) -> Bool {
        FileManager.default.fileExists(atPath: fileURL(for: filename).path)
    }
}

// MARK: - PlatformImage (cross-platform UIImage/NSImage)

#if canImport(UIKit)
import UIKit
typealias PlatformImage = UIImage
#elseif canImport(AppKit)
import AppKit
typealias PlatformImage = NSImage
extension NSImage {
    func jpegData(compressionQuality: CGFloat) -> Data? {
        guard let tiff = tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff) else { return nil }
        return bitmap.representation(using: .jpeg, properties: [.compressionFactor: compressionQuality])
    }
}
#endif

// MARK: - Errors

enum ReceiptStorageError: LocalizedError, Sendable {
    case imageConversionFailed
    case imageLoadFailed(String)
    case fileNotFound(String)
    case fileTooLargeOrEmpty
    case invalidFileFormat
    case invalidFilename(String)

    var errorDescription: String? {
        switch self {
        case .imageConversionFailed:
            return "No se pudo convertir la imagen a JPEG"
        case .imageLoadFailed(let filename):
            return "No se pudo cargar la imagen: \(filename)"
        case .fileNotFound(let filename):
            return "Archivo no encontrado: \(filename)"
        case .fileTooLargeOrEmpty:
            return "El archivo está vacío o supera el límite de 25 MB"
        case .invalidFileFormat:
            return "El archivo PDF no tiene una cabecera válida"
        case .invalidFilename(let filename):
            return "Nombre de archivo no válido: \(filename)"
        }
    }
}