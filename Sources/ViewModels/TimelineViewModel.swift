import Foundation
import Observation

@MainActor
@Observable
final class TimelineViewModel {

    // MARK: - TimelineHorizon

    enum TimelineHorizon: String, CaseIterable, Identifiable, Sendable {
        case thirtyDays = "30 días"
        case ninetyDays = "90 días"
        case thisYear = "Este año"
        case history = "Historial"

        var id: String { rawValue }
    }

    // MARK: - TimelineSection

    struct TimelineSection: Identifiable {
        let id: String
        let monthTitle: String
        var items: [WarrantyItem]
    }

    // MARK: - State

    var selectedHorizon: TimelineHorizon = .ninetyDays

    // MARK: - Grouping

    /// Filtra por el horizonte seleccionado y agrupa cronológicamente por mes/año
    /// (localización `es-ES`, p. ej. "DICIEMBRE 2026").
    /// Los horizontes activos ordenan por `expirationDate` ascendente;
    /// `.history` incluye vencidas y ordena descendente.
    func groupedSections(from items: [WarrantyItem]) -> [TimelineSection] {
        let filtered = filterByHorizon(items)

        let sorted = filtered.sorted {
            if selectedHorizon == .history {
                return $0.expirationDate > $1.expirationDate
            }
            return $0.expirationDate < $1.expirationDate
        }

        var sections: [TimelineSection] = []
        for item in sorted {
            let title = Self.monthTitle(for: item.expirationDate)
            if let lastIndex = sections.indices.last, sections[lastIndex].monthTitle == title {
                sections[lastIndex].items.append(item)
            } else {
                sections.append(TimelineSection(id: title, monthTitle: title, items: [item]))
            }
        }
        return sections
    }

    /// Contadores globales de garantías vigentes y próximas a vencer.
    func summaryCounts(from items: [WarrantyItem]) -> (active: Int, expiringSoon: Int) {
        (
            active: items.filter { $0.status == .active }.count,
            expiringSoon: items.filter { $0.status == .expiringSoon }.count
        )
    }

    // MARK: - Private

    private func filterByHorizon(_ items: [WarrantyItem]) -> [WarrantyItem] {
        switch selectedHorizon {
        case .thirtyDays:
            return items.filter { 0...30 ~= $0.daysRemaining }
        case .ninetyDays:
            return items.filter { 0...90 ~= $0.daysRemaining }
        case .thisYear:
            return items.filter { 0...365 ~= $0.daysRemaining }
        case .history:
            return items
        }
    }

    private static let monthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "es-ES")
        formatter.dateFormat = "MMMM yyyy"
        return formatter
    }()

    private static func monthTitle(for date: Date) -> String {
        monthFormatter.string(from: date).uppercased()
    }
}