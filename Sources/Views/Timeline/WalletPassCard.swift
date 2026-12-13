import SwiftUI

// MARK: - WalletPassTheme
//
// Temas de fondo de las pass cards de la pila Apple Wallet:
// - Posición 0 (la más urgente): esmeralda profundo si vence pronto,
//   ámbar cálido si quedan 7 días o menos.
// - Posición 1: azul de Apple.
// - Posición 2 (y el resto): grafito de Apple.

enum WalletPassTheme: String, Sendable {
    case urgentEmerald
    case urgentAmber
    case appleBlue
    case graphite

    var gradientColors: [Color] {
        switch self {
        case .urgentEmerald:
            return [Color(hex: 0x047857), Color(hex: 0x065F46)]
        case .urgentAmber:
            return [Color(hex: 0xD97706), Color(hex: 0xB45309)]
        case .appleBlue:
            return [Color(hex: 0x0A84FF), Color(hex: 0x005BBF)]
        case .graphite:
            return [Color(hex: 0x1C1C1E), Color(hex: 0x2C2C2E)]
        }
    }

    /// Selecciona el tema según la posición en la pila y la urgencia:
    /// la posición 0 usa el slot urgente (ámbar con 7 días o menos
    /// restantes si expira pronto), la posición 1 el azul de Apple y
    /// el resto el grafito.
    static func theme(for item: WarrantyItem, passIndex: Int) -> WalletPassTheme {
        switch passIndex {
        case 0:
            if item.status == .expiringSoon && item.daysRemaining <= 7 {
                return .urgentAmber
            }
            return .urgentEmerald
        case 1:
            return .appleBlue
        default:
            return .graphite
        }
    }
}

// MARK: - WalletPassCard
//
// Pass card estilo Apple Wallet: radio 16pt, altura fija 180pt y sombra
// sutil. Degradado según posición/urgencia, fila superior con tienda y
// badge de días (píldora translúcida), producto con subtítulo de
// categoría y duración, y fila inferior con fecha de compra e importe.

struct WalletPassCard: View {
    let item: WarrantyItem
    let passIndex: Int

    private let cardCornerRadius: CGFloat = 16
    private let cardHeight: CGFloat = 180
    private let cardPadding: CGFloat = 16

    var body: some View {
        let theme = WalletPassTheme.theme(for: item, passIndex: passIndex)

        VStack(alignment: .leading, spacing: 0) {
            topRow

            Spacer(minLength: 10)

            middle

            Spacer(minLength: 10)

            bottomRow
        }
        .padding(cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: cardHeight)
        .background(
            LinearGradient(
                colors: theme.gradientColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous))
        .shadow(color: Color.black.opacity(0.12), radius: 8, x: 0, y: 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(item.productName), \(item.storeName.isEmpty ? "tienda sin nombre" : item.storeName), \(Self.badgeText(for: item))"
        )
    }

    // MARK: - Rows

    private var topRow: some View {
        HStack(alignment: .center, spacing: 8) {
            Text(item.storeName.isEmpty ? "TIENDA" : item.storeName.uppercased())
                .font(.caption.weight(.semibold))
                .tracking(0.6)
                .foregroundStyle(.white.opacity(0.9))
                .lineLimit(1)

            Spacer(minLength: 8)

            Text(Self.badgeText(for: item))
                .font(.caption2.weight(.semibold).monospacedDigit())
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(.white.opacity(0.22), in: Capsule())
        }
    }

    private var middle: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(item.productName)
                .font(.title3.bold())
                .foregroundStyle(.white)
                .lineLimit(2)
                .multilineTextAlignment(.leading)

            Text("\(item.category.displayName) · \(item.warrantyMonths) meses")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.75))
                .lineLimit(1)
        }
    }

    private var bottomRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("Compra: \(formattedPurchaseDate)")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.8))
                .lineLimit(1)

            Spacer(minLength: 8)

            Text(item.formattedPrice ?? "")
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(.white)
                .lineLimit(1)
        }
    }

    // MARK: - Helpers

    /// Texto del badge de vencimiento: "Ndías" o "Vencida".
    static func badgeText(for item: WarrantyItem) -> String {
        item.status == .expired ? "Vencida" : "\(item.daysRemaining) días"
    }

    private var formattedPurchaseDate: String {
        item.purchaseDate.formatted(
            .dateTime
                .day(.twoDigits)
                .month(.twoDigits)
                .year(.twoDigits)
                .locale(Locale(identifier: "es-ES"))
        )
    }
}

// MARK: - Color Hex

private extension Color {
    /// Inicializa un color sRGB literal desde un valor hexadecimal `0xRRGGBB`.
    init(hex: UInt) {
        self.init(
            .sRGB,
            red: Double((hex & 0xFF00_00) >> 16) / 255,
            green: Double((hex & 0x00FF_00) >> 8) / 255,
            blue: Double(hex & 0x0000_FF) / 255,
            opacity: 1
        )
    }
}

// MARK: - Preview

#Preview {
    let calendar = Calendar.current
    let now = Date()

    // Primera pass con 5 días de vigencia (ámbar del slot urgente),
    // segunda vigente (azul) y tercera que vence pronto (grafito).
    let expiringSoon = calendar.date(byAdding: .day, value: 5, to: now)!
    let passes: [WarrantyItem] = [
        WarrantyItem(
            productName: "Lavadora Samsung EcoBubble",
            storeName: "MediaMarkt",
            category: .appliances,
            purchaseDate: calendar.date(byAdding: .month, value: -12, to: expiringSoon)!,
            warrantyMonths: 12,
            priceAmount: 499.00,
            serialNumber: "SM-EB123456"
        ),
        WarrantyItem(
            productName: "MacBook Pro 14 M3",
            storeName: "Apple Store",
            category: .electronics,
            purchaseDate: calendar.date(byAdding: .month, value: -2, to: now)!,
            warrantyMonths: 24,
            priceAmount: 2399.00,
            serialNumber: "MBP-M3-789012"
        ),
        WarrantyItem(
            productName: "Taladro Bosch Professional",
            storeName: "Leroy Merlin",
            category: .tools,
            purchaseDate: calendar.date(byAdding: .month, value: -35, to: now)!,
            warrantyMonths: 36,
            priceAmount: 189.50,
            serialNumber: "BSH-PRO-345"
        )
    ]

    ZStack(alignment: .top) {
        ForEach(Array(passes.enumerated()), id: \.element.id) { index, item in
            WalletPassCard(item: item, passIndex: index)
                .offset(y: CGFloat(index) * 54)
                .zIndex(Double(index))
        }
    }
    .frame(height: 180 + CGFloat(max(0, passes.count - 1)) * 54)
    .padding(16)
    .background(Color("BackgroundPrimary"))
}