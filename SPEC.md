# SPEC.md — Garantía+ (iOS 17.0+ Native App)

## 1. Visión General
**Garantía+** es una aplicación iOS 100% local y privada para gestionar garantías, tickets y facturas de electrodomésticos, electrónica y compras del hogar, con escáner de documentos, OCR en dispositivo y alertas locales antes del vencimiento.

- **Nombre:** Garantía+
- **Slug:** `garantia-plus`
- **Target mínimo:** `iOS 17.0` (`TARGETED_DEVICE_FAMILY: "1"`, iPhone)
- **Lenguaje y concurrencia:** `SWIFT_VERSION: "6.0"`, `SWIFT_STRICT_CONCURRENCY: complete`
- **Persistencia:** 100% local con `SwiftData` + almacenamiento local de archivos adjuntos (imágenes/PDFs en `Application Support/Receipts/`) + `UserDefaults` para preferencias de alertas. Sin servidor externo.

---

## 2. Stack Técnico y Reglas Estrictas
- **Arquitectura:** MVVM ligero con `@MainActor @Observable final class` (`import Observation`). PROHIBIDO `ObservableObject`, `@StateObject`, `@ObservedObject`.
- **Navegación:** Únicamente `NavigationStack` y `TabView` nativos. PROHIBIDO `NavigationView`.
- **Asincronía:** `.task` en vistas para carga asíncrona (PROHIBIDO `.onAppear { Task { ... } }`).
- **SwiftData + Swift 6:** Los `@Model` no son `Sendable`. Mantener `ModelContext` y ViewModels en `@MainActor`. Cruzar fronteras `async` solo mediante structs `Sendable` o `PersistentIdentifier`. Todos los `#Preview` y `@Test` con SwiftData deben usar `ModelConfiguration(isStoredInMemoryOnly: true)`.
- **Testing:** Exclusivamente **Swift Testing** (`import Testing`, `@Test`, `#expect`). PROHIBIDO `XCTest`.
- **XcodeGen (`project.yml`):**
  - `Local.xcconfig` opcional (ignorado por Git) + `Local.xcconfig.example` versionado.
  - `DEVELOPMENT_TEAM: "${DEVELOPMENT_TEAM}"` y `PRODUCT_BUNDLE_IDENTIFIER: "$(APP_BUNDLE_IDENTIFIER)"` con fallback neutro `com.example.garantiaplus`.
  - `GENERATE_INFOPLIST_FILE: YES`, `INFOPLIST_KEY_UILaunchScreen_Generation: YES`, `INFOPLIST_KEY_ITSAppUsesNonExemptEncryption: NO`.
  - Permisos concretos:
    - `NSCameraUsageDescription`: "Garantía+ usa la cámara para escanear tickets y facturas de tus productos."
    - `NSPhotoLibraryUsageDescription`: "Garantía+ accede a tus fotos para adjuntar tickets o facturas existentes."
  - `Resources/PrivacyInfo.xcprivacy`: `NSPrivacyTracking: false` y `NSPrivacyAccessedAPICategoryUserDefaults` con motivo `CA92.1`.
  - `Assets.xcassets/AppIcon.appiconset`: Icono universal `1024x1024` PNG RGB opaco (sin canal alfa).
- **App Store Review (2.1, 4.2, 5.1.1):** Sin `WKWebView`, sin botones muertos ni textos "Próximamente", manejo limpio de estados vacíos/sin permisos, y pantalla de Ajustes con preferencias de notificaciones, exportación/respaldo local y sección de privacidad/soporte.

---

## 3. Modelos de Datos (SwiftData & Sendable DTOs)

### `WarrantyCategory` (`String, Codable, CaseIterable, Sendable`)
- `appliances` ("Electrodomésticos", SF Symbol: `washer`)
- `electronics` ("Electrónica", SF Symbol: `laptopcomputer`)
- `home` ("Hogar", SF Symbol: `sofa`)
- `tools` ("Herramientas", SF Symbol: `wrench.and.screwdriver`)
- `other` ("Otros", SF Symbol: `shippingbox`)

### `WarrantyStatus` (`String, Sendable`)
- `active` (quedan > 30 días)
- `expiringSoon` (quedan 0...30 días)
- `expired` (fecha de vencimiento pasada)

### `@Model final class WarrantyItem`
- `id: UUID`
- `productName: String`
- `storeName: String`
- `categoryRaw: String` (mapeado a `WarrantyCategory`)
- `purchaseDate: Date`
- `warrantyMonths: Int` (por defecto `36` — garantía legal España/UE, editable: 12, 24, 36, 60 o personalizado)
- `priceAmount: Double?`
- `currencyCode: String` (por defecto `"EUR"`)
- `serialNumber: String`
- `notes: String`
- `attachmentFileName: String?` (nombre relativo en `Application Support/Receipts/`, `.jpg` o `.pdf`)
- `attachmentTypeRaw: String?` (`"image"` | `"pdf"`)
- `reminderDaysBefore: Int` (por defecto `30`, configurable: `7`, `15`, `30`, `60`, o `0` desactivado)
- `createdAt: Date`
- Propiedades computadas (no persistidas):
  - `expirationDate: Date` (`Calendar.current.date(byAdding: .month, value: warrantyMonths, to: purchaseDate)`)
  - `daysRemaining: Int`
  - `status: WarrantyStatus`

### `OCRParseResult: Sendable`
- `rawText: String`
- `detectedStore: String?`
- `detectedDate: Date?`
- `detectedAmount: Double?`

---

## 4. Diseño Visual Concreto — Estilo Apple Cartera / Wallet (Tarjetas Apiladas + Últimas Facturas)

### Paleta Semántica (Light-first adaptativa a Dark Mode)
- **Fondo principal (`backgroundPrimary`):** `#FAFAFA` (Dark: `#0B0F14`)
- **Superficie tarjeta (`surfaceCard`):** `#FFFFFF` (Dark: `#151B23`)
- **Borde hairline (`borderHairline`):** `1pt` sólido `#E5E7EB` (Dark: `#26303D`)
- **Texto primario (`textPrimary`):** `#111827` (Dark: `#F9FAFB`)
- **Texto secundario (`textSecondary`):** `#6B7280` (Dark: `#9CA3AF`)
- **Acento principal (`accentEmerald`):** `#059669` (garantías vigentes, tab activo, CTA principal)
- **Alerta próxima (`statusAmber`):** `#D97706` (caduca en <= 30 días, fondo badge `#FEF3C7` / 15% opacidad)
- **Vencida (`statusExpired`):** `#DC2626` (expirada, fondo badge `#FEE2E2` / 15% opacidad)

### Estructura y Layout (Regla de 4pt, cero slop, cero emojis)
1. **Navegación principal (`TabView` nativo de 3 pestañas):**
   - **Tab 1 — `Vencimientos`** (`calendar.badge.clock`): Vista principal cronológica.
   - **Tab 2 — `Escanear`** (`doc.viewfinder`): Pantalla dedicada rápida para lanzar escáner de cámara (`VisionKit`), importar foto (`PhotosPicker`), importar PDF (`fileImporter`) o entrada manual.
   - **Tab 3 — `Archivo`** (`archivebox`): Inventario completo con buscador `.searchable`, filtro por categoría y ordenación.
2. **Vista `Vencimientos` (Timeline):**
   - Selector superior segmentado (`TimelineHorizon`: `30 días`, `90 días`, `Este año`, `Historial`) con padding horizontal `16pt`.
   - Botón de `Ajustes` (`gearshape`) en la barra de navegación superior derecha.
   - Agrupación cronológica por mes/año (`"DICIEMBRE 2026"`, `"FEBRERO 2027"`, tipografía `.caption.weight(.semibold)` con tracking discreto).
   - **Carril vertical izquierdo (`24pt` ancho):** línea vertical `2pt` en `#E5E7EB` y nodo circular `10pt` coloreado según estado (`#059669` vigente, `#D97706` próxima, `#9CA3AF` vencida).
   - **Tarjeta horizontal compacta a la derecha del nodo:** `cornerRadius: 14`, `1pt` borde hairline, `0` sombra, padding interno `14pt`, icono SF Symbol de categoría en caja `36x36` (`cornerRadius: 8`, fondo acento al 10%), título del producto + tienda, y a la derecha badge tabular monoespaciado con días restantes (`"14d"`, `"42d"`, `"Vencida"`).
   - Estado vacío claro con icono SF Symbol y botón directo a `Escanear`.
3. **Vista `WarrantyDetailView`:**
   - Previsualización del ticket/factura (imagen o primera página PDF, tocable para ver a pantalla completa / compartir).
   - Barra de progreso de vida útil de la garantía y badge de estado.
   - Rejilla limpia de metadatos (Tienda, Fecha de compra, Vencimiento, Duración, Importe, Nº de serie, Notas).
   - Selector rápido de recordatorio local + botones Editar y Eliminar (con confirmación).
4. **Haptics (`.sensoryFeedback`):**
   - `.selection` al cambiar horizonte o categoría.
   - `.success` al guardar garantía o completar OCR.
   - `.warning` al eliminar un registro.

---

## 5. Servicios Locales
- **`ReceiptStorageService`:** Guarda, carga y elimina imágenes JPEG comprimidas y PDFs en `FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)` dentro de `Receipts/`.
- **`OCRService` (`Sendable`):** Usa `Vision` (`VNRecognizeTextRequest`, idiomas `["es-ES", "en-US"]`, `.accurate`) para extraer texto de `UIImage` o primera página `PDFPage` y parsear heurísticamente tienda, fecha de compra (`dd/MM/yyyy`, `dd-MM-yyyy`, etc.) e importe total (`€`, `EUR`, `TOTAL`).
- **`NotificationService`:** Gestiona permisos de `UNUserNotificationCenter` y programa/cancela recordatorios locales por `warrantyItem.id` (`reminderDaysBefore` días antes de `expirationDate` a las 09:00).
