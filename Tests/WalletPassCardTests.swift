import Testing
import Foundation
@testable import GarantiaPlus

@MainActor
@Suite("WalletPassCard Tests")
struct WalletPassCardTests {

    // MARK: - Helpers

    /// Crea una garantía cuyo vencimiento cae exactamente a
    /// `daysRemaining` días desde hoy (negativo = vencida).
    private func makeItem(daysRemaining: Int, storeName: String = "Tienda de prueba") -> WarrantyItem {
        let calendar = Calendar.current
        let expiration = calendar.date(byAdding: .day, value: daysRemaining, to: calendar.startOfDay(for: Date()))!
        let months = 24
        let purchaseDate = calendar.date(byAdding: .month, value: -months, to: expiration)!
        return WarrantyItem(
            productName: "Producto de prueba",
            storeName: storeName,
            category: .electronics,
            purchaseDate: purchaseDate,
            warrantyMonths: months,
            priceAmount: 149.99
        )
    }

    // MARK: - Theme Selection

    @Test("Urgent slot 0 uses emerald for active item")
    func urgentSlotActiveUsesEmerald() {
        let item = makeItem(daysRemaining: 60)
        #expect(item.status == .active)
        #expect(WalletPassTheme.theme(for: item, passIndex: 0) == .urgentEmerald)
    }

    @Test("Urgent slot 0 uses emerald for expiringSoon beyond 7 days")
    func urgentSlotExpiringOverSevenDaysUsesEmerald() {
        let item = makeItem(daysRemaining: 15)
        #expect(item.status == .expiringSoon)
        #expect(WalletPassTheme.theme(for: item, passIndex: 0) == .urgentEmerald)
    }

    @Test("Urgent slot 0 uses amber at exactly 7 days remaining")
    func urgentSlotBoundarySevenDaysUsesAmber() {
        let item = makeItem(daysRemaining: 7)
        #expect(item.status == .expiringSoon)
        #expect(WalletPassTheme.theme(for: item, passIndex: 0) == .urgentAmber)
    }

    @Test("Urgent slot 0 uses amber at 0 days remaining")
    func urgentSlotZeroDaysUsesAmber() {
        let item = makeItem(daysRemaining: 0)
        #expect(WalletPassTheme.theme(for: item, passIndex: 0) == .urgentAmber)
    }

    @Test("Urgent slot 0 uses emerald at 8 days remaining")
    func urgentSlotEightDaysUsesEmerald() {
        let item = makeItem(daysRemaining: 8)
        #expect(item.status == .expiringSoon)
        #expect(WalletPassTheme.theme(for: item, passIndex: 0) == .urgentEmerald)
    }

    @Test("Position 1 always uses Apple blue")
    func slotOneAlwaysAppleBlue() {
        #expect(WalletPassTheme.theme(for: makeItem(daysRemaining: 3), passIndex: 1) == .appleBlue)
        #expect(WalletPassTheme.theme(for: makeItem(daysRemaining: 200), passIndex: 1) == .appleBlue)
    }

    @Test("Position 2 and beyond use graphite")
    func slotTwoAndBeyondUseGraphite() {
        let item = makeItem(daysRemaining: 5)
        #expect(WalletPassTheme.theme(for: item, passIndex: 2) == .graphite)
        #expect(WalletPassTheme.theme(for: item, passIndex: 5) == .graphite)
    }

    @Test("Every theme exposes a two-stop gradient")
    func themesExposeTwoStopGradients() {
        let allThemes: [WalletPassTheme.RawValue] = [
            WalletPassTheme.urgentEmerald.rawValue,
            WalletPassTheme.urgentAmber.rawValue,
            WalletPassTheme.appleBlue.rawValue,
            WalletPassTheme.graphite.rawValue
        ]
        for raw in allThemes {
            let theme = WalletPassTheme(rawValue: raw)!
            #expect(theme.gradientColors.count == 2)
        }
    }

    // MARK: - Badge Text

    @Test("Badge shows 'N días' for active and expiringSoon items")
    func badgeTextForActiveAndExpiring() {
        #expect(WalletPassCard.badgeText(for: makeItem(daysRemaining: 45)) == "45 días")
        #expect(WalletPassCard.badgeText(for: makeItem(daysRemaining: 0)) == "0 días")
    }

    @Test("Badge shows 'Vencida' for expired items")
    func badgeTextForExpired() {
        #expect(WalletPassCard.badgeText(for: makeItem(daysRemaining: -12)) == "Vencida")
    }
}