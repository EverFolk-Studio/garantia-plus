import SwiftUI
import VisionKit
import UIKit

// MARK: - DocumentScannerRepresentable
//
// Puente SwiftUI → `VNDocumentCameraViewController` (VisionKit) para escanear
// tickets y facturas con la cámara. Extrae todas las páginas escaneadas:
// si hay una sola devuelve esa página; si hay varias, las combina en una
// única imagen apilada verticalmente y la entrega vía `onFinish`.
//
// Nota: el protocolo de delegación de VisionKit no está aislado al actor
// principal, por lo que la `Coordinator` es no aislada y salta a `MainActor`
// con `MainActor.assumeIsolated` (UIKit entrega los callbacks en hilo main).

struct DocumentScannerRepresentable: UIViewControllerRepresentable {

    /// Devuelve el documento escaneado (todas las páginas combinadas).
    var onFinish: @MainActor (UIImage) -> Void
    /// El usuario ha cancelado el escaneo.
    var onCancel: @MainActor () -> Void
    /// El escaneo ha fallado, con un mensaje legible.
    var onError: @MainActor (String) -> Void

    // MARK: - Support

    @MainActor
    static var isSupported: Bool {
        VNDocumentCameraViewController.isSupported
    }

    // MARK: - Coordinator

    @MainActor
    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        var onFinish: @MainActor (UIImage) -> Void = { _ in }
        var onCancel: @MainActor () -> Void = {}
        var onError: @MainActor (String) -> Void = { _ in }

        // MARK: VNDocumentCameraViewControllerDelegate

        nonisolated func documentCameraViewController(
            _ controller: VNDocumentCameraViewController,
            didFinishWith scan: VNDocumentCameraScan
        ) {
            let pages = (0..<scan.pageCount).compactMap { scan.imageOfPage(at: $0) }
            MainActor.assumeIsolated {
                Self.dismissScanner(controller)
                if let image = Self.combinedImage(from: pages) {
                    self.onFinish(image)
                } else {
                    self.onError("No se pudo procesar el documento escaneado.")
                }
            }
        }

        nonisolated func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            MainActor.assumeIsolated {
                Self.dismissScanner(controller)
                self.onCancel()
            }
        }

        nonisolated func documentCameraViewController(
            _ controller: VNDocumentCameraViewController,
            didFailWithError error: Error
        ) {
            let message = error.localizedDescription
            MainActor.assumeIsolated {
                Self.dismissScanner(controller)
                self.onError(message)
            }
        }

        // MARK: Private

        /// El escáner vive dentro del sheet que lo presenta:
        /// se cierra desde el rootViewController de la ventana.
        @MainActor
        private static func dismissScanner(_ controller: VNDocumentCameraViewController) {
            controller.view?.window?.rootViewController?.dismiss(animated: true)
        }

        /// Combina varias páginas en una sola imagen (apiladas verticalmente,
        /// mismo ancho) o devuelve la única página existente.
        nonisolated static func combinedImage(from pages: [UIImage]) -> UIImage? {
            guard let first = pages.first else { return nil }
            guard pages.count > 1 else { return first }

            let targetWidth: CGFloat = 1400
            var scaledSizes: [CGSize] = []
            for page in pages where page.size.width > 0 {
                let scale = targetWidth / page.size.width
                scaledSizes.append(CGSize(width: targetWidth, height: page.size.height * scale))
            }
            let totalHeight = scaledSizes.reduce(0) { $0 + $1.height }
            guard totalHeight > 0 else { return first }

            let renderer = UIGraphicsImageRenderer(
                size: CGSize(width: targetWidth, height: totalHeight)
            )
            return renderer.image { context in
                UIColor.white.setFill()
                context.fill(CGRect(x: 0, y: 0, width: targetWidth, height: totalHeight))
                var y: CGFloat = 0
                for (page, size) in zip(pages, scaledSizes) {
                    page.draw(in: CGRect(x: 0, y: y, width: size.width, height: size.height))
                    y += size.height
                }
            }
        }
    }

    // MARK: - UIViewControllerRepresentable

    @MainActor
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    @MainActor
    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        syncCallbacks(with: context.coordinator)
        return controller
    }

    @MainActor
    func updateUIViewController(
        _ uiViewController: VNDocumentCameraViewController,
        context: Context
    ) {
        syncCallbacks(with: context.coordinator)
    }

    @MainActor
    private func syncCallbacks(with coordinator: Coordinator) {
        coordinator.onFinish = onFinish
        coordinator.onCancel = onCancel
        coordinator.onError = onError
    }
}