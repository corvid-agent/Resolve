import SwiftUI

/// Displays current network configuration information.
struct NetworkInfoView: View {

    // MARK: - Properties

    let networkInfo: NetworkInfo
    let isLoading: Bool

    private let accent = Theme.accent

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if isLoading {
                loadingState
            } else {
                localAddressesSection
                Divider().opacity(0.3)
                dnsServersSection
                Divider().opacity(0.3)
                gatewaySection
            }
        }
    }

    // MARK: - Loading

    private var loadingState: some View {
        VStack(spacing: 8) {
            ProgressView().scaleEffect(0.8)
            Text("gathering network info...")
                .font(Theme.mono)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 100)
    }

    // MARK: - Local Addresses

    private var localAddressesSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            sectionHeader("local addresses", icon: "network")

            if networkInfo.localAddresses.isEmpty {
                Text("none detected")
                    .font(Theme.monoSmall)
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 12)
            } else {
                ForEach(Array(networkInfo.localAddresses.enumerated()), id: \.offset) { _, entry in
                    HStack(spacing: 0) {
                        Text(entry.interface)
                            .font(Theme.monoTiny)
                            .foregroundStyle(.secondary)
                            .frame(width: 48, alignment: .leading)

                        Text(entry.address)
                            .font(Theme.monoSmall)
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 2)
                    .contextMenu {
                        Button("Copy Address") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(entry.address, forType: .string)
                        }
                    }
                }
            }
        }
        .padding(.vertical, 6)
    }

    // MARK: - DNS Servers

    private var dnsServersSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            sectionHeader("dns servers", icon: "server.rack")

            if networkInfo.dnsServers.isEmpty {
                Text("none configured")
                    .font(Theme.monoSmall)
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 12)
            } else {
                ForEach(Array(networkInfo.dnsServers.enumerated()), id: \.offset) { index, server in
                    HStack(spacing: 0) {
                        Text("\(index + 1).")
                            .font(Theme.monoTiny)
                            .foregroundStyle(.tertiary)
                            .frame(width: 24, alignment: .trailing)

                        Text(server)
                            .font(Theme.monoSmall)
                            .foregroundStyle(.primary)
                            .padding(.leading, 8)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 2)
                    .contextMenu {
                        Button("Copy Server") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(server, forType: .string)
                        }
                    }
                }
            }
        }
        .padding(.vertical, 6)
    }

    // MARK: - Gateway

    private var gatewaySection: some View {
        VStack(alignment: .leading, spacing: 4) {
            sectionHeader("gateway", icon: "arrow.triangle.branch")

            if let gateway = networkInfo.gateway {
                Text(gateway)
                    .font(Theme.monoSmall)
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 12)
                    .contextMenu {
                        Button("Copy Gateway") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(gateway, forType: .string)
                        }
                    }
            } else {
                Text("not available")
                    .font(Theme.monoSmall)
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 12)
            }
        }
        .padding(.vertical, 6)
    }

    // MARK: - Section Header

    private func sectionHeader(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(Theme.monoTiny)
            .foregroundStyle(accent)
            .padding(.horizontal, 12)
            .padding(.bottom, 2)
    }
}
