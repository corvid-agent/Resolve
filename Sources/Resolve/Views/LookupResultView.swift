import SwiftUI

/// Displays DNS lookup results with record details.
struct LookupResultView: View {

    // MARK: - Properties

    let result: LookupResult

    private let accent = Theme.accent
    private let info = Theme.info

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            resultHeader
            Divider().opacity(0.3)

            if result.records.isEmpty {
                emptyState
            } else {
                recordsList
            }

            if let error = result.error {
                Divider().opacity(0.3)
                errorBanner(error)
            }
        }
    }

    // MARK: - Header

    private var resultHeader: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(result.query)
                    .font(Theme.mono)
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                HStack(spacing: 8) {
                    Label(result.latencyFormatted, systemImage: "clock")
                    Label("\(result.records.count) records", systemImage: "list.bullet")
                }
                .font(Theme.monoTiny)
                .foregroundStyle(.secondary)
            }

            Spacer()

            Text(result.relativeTime)
                .font(Theme.monoTiny)
                .foregroundStyle(.quaternary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(accent.opacity(0.05))
    }

    // MARK: - Records List

    private var recordsList: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(result.records) { record in
                recordRow(record)
                    .contextMenu {
                        Button("Copy Value") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(record.value, forType: .string)
                        }
                        Button("Copy Record") {
                            let text = "\(record.type.rawValue)\t\(record.name)\t\(record.value)"
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(text, forType: .string)
                        }
                    }
            }
        }
    }

    private func recordRow(_ record: DNSRecord) -> some View {
        HStack(spacing: 0) {
            // Record type badge
            Text(record.type.rawValue)
                .font(Theme.monoTiny)
                .foregroundStyle(colorForType(record.type))
                .frame(width: 48, alignment: .leading)

            // Value
            Text(record.value)
                .font(Theme.monoSmall)
                .foregroundStyle(.primary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)

            // Priority (MX)
            if let priority = record.priority {
                Text("pri:\(priority)")
                    .font(Theme.monoTiny)
                    .foregroundStyle(.tertiary)
                    .frame(width: 42, alignment: .trailing)
            }

            // TTL
            if let ttl = record.ttl {
                Text("\(ttl)s")
                    .font(Theme.monoTiny)
                    .foregroundStyle(.quaternary)
                    .frame(width: 52, alignment: .trailing)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.title2)
                .foregroundStyle(.tertiary)
            Text("no records found")
                .font(Theme.mono)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 80)
    }

    // MARK: - Error Banner

    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "exclamationmark.triangle")
                .font(.caption)
            Text(message)
                .font(Theme.monoTiny)
                .lineLimit(2)
        }
        .foregroundStyle(Theme.warning)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }

    // MARK: - Helpers

    private func colorForType(_ type: DNSRecord.RecordType) -> Color {
        switch type {
        case .a: return accent
        case .aaaa: return info
        case .mx: return .purple
        case .ns: return .cyan
        case .cname: return .yellow
        case .txt: return .orange
        case .ptr: return .pink
        }
    }
}
