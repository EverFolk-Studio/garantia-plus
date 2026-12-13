<div align="center">
  <img src="https://raw.githubusercontent.com/EverFolk-Studio/garantia-plus/main/assets/banner.png" alt="garantia-plus" width="100%" />
</div>

<p align="center">
  <img src="Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png" width="110" height="110" alt="Garantía+ Logo" style="border-radius: 22px;" />
</p>

<h1 align="center">Garantía+</h1>

<p align="center">
  <img src="https://img.shields.io/badge/iOS-17.0%2B-047857?style=flat-square&logo=apple" alt="iOS 17+" />
  <img src="https://img.shields.io/badge/Swift-6.0%20Strict-FA7343?style=flat-square&logo=swift" alt="Swift 6" />
  <img src="https://img.shields.io/badge/UI-SwiftUI%20%2B%20SwiftData-0A84FF?style=flat-square" alt="SwiftUI & SwiftData" />
  <img src="https://img.shields.io/badge/Privacy-100%25%20On--Device-111827?style=flat-square" alt="100% Local" />
</p>

**Garantía+** es una aplicación nativa para iOS diseñada para guardar garantías, tickets y facturas de electrodomésticos y compras del hogar de forma **100 % local y privada**, sin servidores externos ni rastreadores.

---

## Capturas de pantalla

<p align="center">
  <img src="docs/assets/screenshot-cartera.png" width="190" alt="Cartera de garantías estilo Apple Wallet" />
  &nbsp;
  <img src="docs/assets/screenshot-detalle.png" width="190" alt="Detalle de garantía y metadatos" />
  &nbsp;
  <img src="docs/assets/screenshot-escanear.png" width="190" alt="Escáner VisionKit e importación de fotos o PDF" />
  &nbsp;
  <img src="docs/assets/screenshot-archivo.png" width="190" alt="Archivo buscable por categorías" />
</p>

---

## Características principales

- **Agenda cronológica de vencimientos:** Línea temporal agrupada por meses con filtros de horizonte (*30 días*, *90 días*, *Este año*, *Historial*) e indicadores visuales de estado.
- **Escáner VisionKit + OCR en dispositivo:** Escanea tickets físicos con la cámara (`VNDocumentCameraViewController`) o importa fotos y facturas PDF; extrae automáticamente tienda, fecha e importe mediante `Vision` (`VNRecognizeTextRequest`) y `PDFKit`.
- **Alertas locales antes del vencimiento:** Recordatorios configurables (7, 15, 30 o 60 días antes) con `UNUserNotificationCenter`.
- **Archivo buscable y exportación:** Búsqueda instantánea por producto, tienda o número de serie, filtros por categoría y exportación de inventario en CSV.
- **Privacidad y seguridad por diseño:**
  - Almacenamiento local con `SwiftData` y adjuntos protegidos con `NSFileProtectionComplete` (Clase A).
  - Validación de cabecera `%PDF-`, límite de tamaño (25 MB) y protección contra *path traversal*.
  - `PrivacyInfo.xcprivacy` incluido (`NSPrivacyTracking: false`, cero SDKs de terceros).

---

## Arquitectura

| Capa | Responsabilidad | Archivos clave |
|---|---|---|
| **App & Navegación** | Contenedor `SwiftData` y `TabView` de 3 pestañas | `Sources/App/GarantiaPlusApp.swift`, `ContentView.swift` |
| **Modelos** | `@Model WarrantyItem`, categorías y estados | `Sources/Models/WarrantyItem.swift` |
| **Servicios** | OCR local, notificaciones y almacenamiento seguro | `OCRService.swift`, `NotificationService.swift`, `ReceiptStorageService.swift` |
| **ViewModels** | Estado `@MainActor @Observable` (Swift 6 estricto) | `TimelineViewModel.swift`, `WarrantyFormViewModel.swift` |
| **Vistas** | Timeline, Escáner, Formulario, Detalle, Archivo y Ajustes | `Sources/Views/` |
| **Tests** | Suite unitaria y de seguridad con **Swift Testing** | `Tests/WarrantyModelTests.swift`, `OCRServiceTests.swift`, `SecurityAuditTests.swift` |

---

## Requisitos y compilación local

1. Instala [XcodeGen](https://github.com/yonaskolb/XcodeGen):
   ```bash
   brew install xcodegen
   ```
2. *(Opcional para dispositivo físico)* Copia la plantilla de firma local:
   ```bash
   cp Local.xcconfig.example Local.xcconfig
   ```
   y define tu `DEVELOPMENT_TEAM` y `APP_BUNDLE_IDENTIFIER`.
3. Genera el proyecto Xcode y compila:
   ```bash
   xcodegen generate
   open GarantiaPlus.xcodeproj
   ```
4. Ejecuta la suite de tests (**Swift Testing**) en simulador:
   ```bash
   xcodebuild test \
     -project GarantiaPlus.xcodeproj \
     -scheme GarantiaPlus \
     -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
     -quiet
   ```
