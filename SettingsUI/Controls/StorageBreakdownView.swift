import SwiftUI

/// System Settings style segmented storage bar showing two-category usage with minimum-sliver clamping.
struct StorageBreakdownView: View {
    let breakdown: StorageBreakdown
    @Environment(\.colorScheme) private var colorScheme

    private let mediaColor = Color(red: 0.69, green: 0.32, blue: 0.87)
    private let databaseColor = Color(red: 1.00, green: 0.58, blue: 0.00)

    var body: some View {
        let mediaBytes = breakdown.mediaBytes
        let databaseBytes = breakdown.databaseBytes
        let totalBytes = max(0, mediaBytes + databaseBytes)

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Storage Used")
                    .font(.system(size: 13))
                    .foregroundStyle(.primary)
                Spacer(minLength: 12)
                Text(verbatim: "\(formatBytes(totalBytes)) · \(breakdown.itemCount.formatted()) items")
                    .font(.system(size: 12).monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            GeometryReader { proxy in
                let width = max(1, proxy.size.width)
                let (mediaWidth, dbWidth) = segmentWidths(
                    mediaBytes: mediaBytes, databaseBytes: databaseBytes, totalWidth: width
                )
                HStack(spacing: mediaWidth > 0 && dbWidth > 0 ? 1.5 : 0) {
                    if mediaWidth > 0 {
                        Rectangle()
                            .fill(mediaColor)
                            .frame(width: mediaWidth)
                    }
                    if dbWidth > 0 {
                        Rectangle()
                            .fill(databaseColor)
                            .frame(width: dbWidth)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.07))
                .clipShape(Capsule(style: .continuous))
            }
            .frame(height: 8)

            HStack(spacing: 16) {
                legendItem(color: mediaColor, label: "Media", bytes: mediaBytes)
                legendItem(color: databaseColor, label: "Database & Index", bytes: databaseBytes)
                Spacer(minLength: 0)
            }
        }
        .padding(.vertical, 2)
    }

    private func legendItem(color: Color, label: String, bytes: Int64) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(verbatim: "\(label) \(formatBytes(bytes))")
                .font(.system(size: 11.5).monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }

    private func segmentWidths(
        mediaBytes: Int64, databaseBytes: Int64, totalWidth: CGFloat
    ) -> (CGFloat, CGFloat) {
        let total = mediaBytes + databaseBytes
        guard total > 0 else { return (0, 0) }
        let minSliver: CGFloat = 6
        let hasMedia = mediaBytes > 0
        let hasDB = databaseBytes > 0
        let gap: CGFloat = (hasMedia && hasDB) ? 1.5 : 0
        let available = max(0, totalWidth - gap)
        if hasMedia && !hasDB { return (available, 0) }
        if !hasMedia && hasDB { return (0, available) }
        let rawMedia = available * CGFloat(Double(mediaBytes) / Double(total))
        let mediaW = min(available - minSliver, max(minSliver, rawMedia))
        let dbW = max(minSliver, available - mediaW)
        return (mediaW, dbW)
    }

    private func formatBytes(_ bytes: Int64) -> String {
        if bytes <= 0 { return "0 KB" }
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowedUnits = [.useKB, .useMB, .useGB, .useTB]
        formatter.includesUnit = true
        return formatter.string(fromByteCount: bytes)
    }
}
