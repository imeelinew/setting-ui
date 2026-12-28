import SwiftUI

struct StudioPaletteView: View {
    @Bindable var store: StudioStore
    @State private var filterText = ""

    private var filteredTypes: [BlueprintControlType] {
        let query = filterText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return BlueprintControlType.allCases }
        return BlueprintControlType.allCases.filter {
            $0.displayName.localizedCaseInsensitiveContains(query)
                || $0.paletteSubtitle.localizedCaseInsensitiveContains(query)
                || $0.rawValue.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Components")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("Drag or Click +")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.tertiary)
                }

                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    TextField("Filter controls…", text: $filterText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                    if !filterText.isEmpty {
                        Button {
                            filterText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(.tertiary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 8)
                .frame(height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Color.primary.opacity(0.06))
                )
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)
            .padding(.bottom, 10)

            Divider()

            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 14) {
                    ForEach(BlueprintControlCategory.allCases) { category in
                        let items = filteredTypes.filter { $0.category == category }
                        if !items.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(category.rawValue)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 4)

                                ForEach(items) { controlType in
                                    PaletteCard(controlType: controlType) {
                                        if store.mode == .preview { store.mode = .design }
                                        store.insertNewItem(type: controlType)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(12)
            }
        }
        .background(Color(NSColor.controlBackgroundColor).opacity(0.5))
    }
}

private struct PaletteCard: View {
    let controlType: BlueprintControlType
    let onInsert: () -> Void

    @State private var isHovered = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let dark = colorScheme == .dark
        HStack(spacing: 9) {
            ZStack {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.accentColor.opacity(dark ? 0.18 : 0.10))
                Image(systemName: controlType.paletteSymbol)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.accentColor)
            }
            .frame(width: 26, height: 26)

            VStack(alignment: .leading, spacing: 1.5) {
                Text(controlType.displayName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(controlType.paletteSubtitle)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Button(action: onInsert) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(isHovered ? Color.accentColor : Color.secondary.opacity(0.45))
            }
            .buttonStyle(.plain)
            .help("Insert \(controlType.displayName) into active tab")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(
                    dark
                        ? Color.white.opacity(isHovered ? 0.08 : 0.045)
                        : Color.white.opacity(isHovered ? 0.95 : 0.72)
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(
                    isHovered ? Color.accentColor.opacity(0.45) : Color.primary.opacity(0.08),
                    lineWidth: 0.75
                )
        )
        .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .onHover { isHovered = $0 }
        .onTapGesture(count: 2, perform: onInsert)
        .draggable(StudioDragPayload.palette(controlType).rawValue) {
            HStack(spacing: 6) {
                Image(systemName: controlType.paletteSymbol)
                Text(controlType.displayName)
                    .font(.system(size: 12, weight: .medium))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.regularMaterial, in: Capsule())
        }
    }
}
