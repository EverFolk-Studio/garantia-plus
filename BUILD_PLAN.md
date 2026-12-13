# BUILD_PLAN.md — Garantía+

## Estado Actual
Rediseño Tab 1 a layout Apple Wallet completada: pila de pass cards (esmeralda/ámbar/azul/grafito), sección "Últimas facturas" y Tab `"Cartera"` (`wallet.pass`).
Build Debug OK y suite Swift Testing en verde (`BUILD_EXIT:0`, `TEST_EXIT:0`, 52 tests / 6 suites, 0 errores) en simulador `iPhone 18 Pro`.
Último hito: Tarea 7 (Rediseño Cartera) completada.

## Mapa de Archivos
- `SPEC.md` — Especificación técnica, modelos SwiftData, servicios y diseño visual.
- `BUILD_PLAN.md` — Memoria viva y lista atómica de tareas.
- `.gitignore` — Exclusiones de build, XcodeGen y configuración local.
- `project.yml` — Configuración XcodeGen (iOS 17.0, Swift 6, `Local.xcconfig` opcional).
- `Local.xcconfig.example` — Plantilla neutra de Team y Bundle ID.
- `Resources/PrivacyInfo.xcprivacy` — Privacy Manifest (`CA92.1` + sin rastreo).
- `Assets.xcassets/` — Icono universal 1024x1024 RGB opaco y colores semánticos.
- `Sources/App/GarantiaPlusApp.swift` — Punto de entrada SwiftUI.
- `Sources/App/ContentView.swift` — Vista raíz con `TabView` (Cartera/Escanear/Archivo + Ajustes); Tab 1 `"Cartera"` con `wallet.pass`.
- `Sources/ViewModels/TimelineViewModel.swift` — `@MainActor @Observable`: `TimelineHorizon`, `TimelineSection`, `groupedSections` (filtro por horizonte + agrupación mes/año es-ES ascendente/descendente) y `summaryCounts`.
- `Sources/Views/Timeline/TimelineRowView.swift` — Fila Diseño 3: carril 24pt (línea 2pt + nodo 10pt por estado) y tarjeta compacta (icono 36x36, badge monoespaciado "Nd"/"Vencida").
- `Sources/Views/Timeline/VencimientosView.swift` — Vista principal: `NavigationStack` "Garantía+", `@Query` purchaseDate desc, Picker segmentado + `.sensoryFeedback`, meses + filas táctiles, `ContentUnavailableView` con CTA "Escanear producto".
- `Sources/Views/Scan/DocumentScannerRepresentable.swift` — Puente VisionKit para escaneo de documentos con cámara.
- `Sources/Views/Scan/ScanHubView.swift` — Hub de captura (cámara, Fotos, PDF, entrada manual).
- `Sources/ViewModels/WarrantyFormViewModel.swift` — ViewModel `@Observable` de creación/edición con OCR.
- `Sources/Views/Forms/AddEditWarrantyView.swift` — Formulario nativo con presets de garantía y alertas locales.
- `Sources/Views/Detail/WarrantyDetailView.swift` — Detalle, barra de progreso, visor de ticket/PDF, edición y borrado.
- `Sources/Views/Archive/ArchiveView.swift` — Archivo buscable con `.searchable` y filtros por categoría.
- `Sources/Views/Settings/SettingsView.swift` — Ajustes de notificaciones, exportación local y privacidad/soporte.
- `Sources/Models/WarrantyItem.swift` — Modelos SwiftData, categorías, estado y datos de ejemplo in-memory.
- `Sources/Services/ReceiptStorageService.swift` — Persistencia local de tickets JPEG/PDF en `Application Support/Receipts/`.
- `Sources/Services/OCRService.swift` — OCR en dispositivo (`Vision` + `PDFKit`) y parser de tienda/fecha/importe.
- `Sources/Services/NotificationService.swift` — Programación y cancelación de alertas locales (`UNUserNotificationCenter`).
- `Tests/SmokeTests.swift` — Test inicial con Swift Testing.
- `Tests/WarrantyModelTests.swift` — Tests de modelos SwiftData y almacenamiento local.
- `Tests/OCRServiceTests.swift` — Tests de parsing OCR con recibos en español.

## Tareas
- [x] **Tarea 1 — Base XcodeGen, Privacy Manifest e Icono:** Crear `project.yml`, `Local.xcconfig.example`, `Resources/PrivacyInfo.xcprivacy`, `Assets.xcassets` (colores semánticos + `AppIcon` universal 1024x1024 RGB opaco) y `GarantiaPlusApp.swift` mínimo compilable en simulador.
- [x] **Tarea 2 — Modelos SwiftData y Almacenamiento Local:** Implementar `Models/WarrantyItem.swift` (`WarrantyCategory`, `WarrantyStatus`, `WarrantyItem`, `OCRParseResult`), `Services/ReceiptStorageService.swift` y tests unitarios en Swift Testing (`Tests/WarrantyModelTests.swift`).
- [x] **Tarea 3 — Servicios OCR (Vision) y Notificaciones Locales:** Implementar `Services/OCRService.swift` (extracción de tienda, fecha e importe) y `Services/NotificationService.swift` (`UNUserNotificationCenter`), más tests de parsing OCR (`Tests/OCRServiceTests.swift`).
- [x] **Tarea 4 — Vista Principal Timeline (`VencimientosView`) y ViewModel:** Implementar `ViewModels/TimelineViewModel.swift` (`@MainActor @Observable`) y `Views/Timeline/VencimientosView.swift` con selector de horizonte, agrupación mensual, carril vertical con nodos y tarjetas compactas.
- [x] **Tarea 5 — Flujo de Escáner, Importación y Formulario (`ScanHubView` + `AddEditWarrantyView`):** Implementar `Views/Scan/DocumentScannerRepresentable.swift` (`VNDocumentCameraViewController`), `Views/Scan/ScanHubView.swift`, `ViewModels/WarrantyFormViewModel.swift` y `Views/Forms/AddEditWarrantyView.swift` con autocompletado OCR.
- [x] **Tarea 6 — Detalle, Archivo Buscable y Ajustes:** Implementar `Views/Detail/WarrantyDetailView.swift` (visor de ticket/PDF + progreso), `Views/Archive/ArchiveView.swift` (`.searchable` + filtros), `Views/Settings/SettingsView.swift` (alertas globales, privacidad, soporte) y cableado final en `ContentView.swift`.
