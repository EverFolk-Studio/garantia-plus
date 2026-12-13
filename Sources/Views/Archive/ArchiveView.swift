import SwiftUI
import SwiftData

// MARK: - ArchiveView

/// Vista archivado con buscador, filtros por categoría y lista de garantías.
struct ArchiveView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var allItems: [WarrantyItem]
    @State private var searchText: String = ""
    @State private var selectedCategory: WarrantyCategory = .appliances
    @State private var filterAll: Bool = true

    var filteredItems: [WarrantyItem] {
        allItems.filter { item in
            // Filter by search text (product name, store name, serial number)
            let searchLower = searchText.trimmingCharacters(in: .whitespaces).lowercased()
            let matchesSearch = searchLower.isEmpty
                || item.productName.lowercased().contains(searchLower)
                || item.storeName.lowercased().contains(searchLower)
                || item.serialNumber.lowercased().contains(searchLower)

            // Filter by category
            let matchesCategory: Bool
            if filterAll {
                matchesCategory = true // Show all when "Todas" is selected
            } else {
                matchesCategory = item.categoryRaw == selectedCategory.rawValue
            }

            return matchesSearch && matchesCategory
        }
    }

    var filteredCount: Int { filteredItems.count }

    // Callbacks
    var onSelectItem: (WarrantyItem) -> Void
    var onOpenSettings: () -> Void

    init(
        onSelectItem: @escaping (WarrantyItem) -> Void = { _ in },
        onOpenSettings: @escaping () -> Void = {}
    ) {
        self.onSelectItem = onSelectItem
        self.onOpenSettings = onOpenSettings
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // MARK: - Search and category filter bar
                filterBar

                // MARK: - Items list
                itemsList
            }
            .background(Color("BackgroundPrimary"))
            .navigationTitle("Archivo")
            .toolbar(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Ajustes") { onOpenSettings() }
                        .font(.body.weight(.medium))
                }
            }
            .sensoryFeedback(.selection, trigger: selectedCategory)
        }
    }

    // MARK: - Filter bar

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                // "Todas" chip
                FilterChip(
                    title: "Todas",
                    category: nil,
                    isSelected: filterAll,
                    action: { filterAll = true }
                )

                // Category chips
                ForEach(WarrantyCategory.allCases) { category in
                    let selected = !filterAll && selectedCategory == category
                    FilterChip(
                        title: category.displayName,
                        category: category,
                        isSelected: selected,
                        action: {
                            filterAll = false
                            selectedCategory = category
                        }
                    )
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }

    // MARK: - Filter chip UI

    private struct FilterChip: View {
        let title: String
        let category: WarrantyCategory?
        let isSelected: Bool
        let action: () -> Void

        var body: some View {
            Button(action: action) {
                HStack(spacing: 6) {
                    if let category {
                        Image(systemName: category.systemImage)
                            .font(.caption.weight(.semibold))
                    } else {
                        Image(systemName: "square.grid.2x2")
                            .font(.caption.weight(.semibold))
                    }
                    Text(title)
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)
                }
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(isSelected ? Color("AccentEmerald") : Color("SurfaceCard"))
                .foregroundStyle(isSelected ? .white : Color("TextPrimary"))
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(isSelected ? Color.clear : Color("BorderHairline"), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Items list

    private var itemsList: some View {
        Group {
            if filteredItems.isEmpty {
                if searchText.trimmingCharacters(in: .whitespaces).isEmpty {
                    ContentUnavailableView(
                        "Sin garantías en el archivo",
                        systemImage: "archivebox",
                        description: Text("Escanea o añade una garantía para verla aquí.")
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ContentUnavailableView.search(text: searchText)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        // Summary count header
                        HStack {
                            Text("\(filteredCount) garantía\(filteredCount != 1 ? "s" : "")")
                                .font(.headline)
                                .foregroundStyle(Color("TextPrimary"))
                            Spacer()
                        }
                        .padding(.horizontal, 16)

                        ForEach(filteredItems) { item in
                            Button {
                                onSelectItem(item)
                            } label: {
                                WarrantyRowView(item: item)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                    }
                }
            }
        }
    }
}

// MARK: - WarrantyRowView

struct WarrantyRowView: View {
    let item: WarrantyItem

    var statusTint: Color {
        switch item.status {
        case .active: return Color("AccentEmerald")
        case .expiringSoon: return Color("StatusAmber")
        case .expired: return Color("StatusExpired")
        }
    }

    var body: some View {
        HStack(spacing: 16) {
            // Status badge (small)
            ZStack {
                Circle()
                    .fill(statusTint)
                    .frame(width: 32, height: 32)

                Text(item.status.rawValue.capitalized)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(item.productName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color("TextPrimary"))
                    .lineLimit(1)

                HStack {
                    Text(item.storeName)
                        .font(.caption)
                        .foregroundStyle(Color("TextSecondary"))
                    Spacer()
                    Text("\(item.daysRemaining)d restantes")
                        .font(.caption2)
                        .foregroundStyle(statusTint)
                        .bold()
                }
            }

            Spacer()
        }
        .padding(14)
        .background(Color("SurfaceCard"))
        .clipShape(.rect(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(Color("BorderHairline"), lineWidth: 1)
        )
    }
}

// MARK: - Preview

#Preview {
    ArchiveView { item in
        // Handle selection
    } onOpenSettings: {
        // Handle settings
    }
        .modelContainer(WarrantyPreviewSample.container)
}