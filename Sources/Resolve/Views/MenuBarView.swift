import SwiftUI

/// Menu bar popup view for DNS lookup functionality.
struct MenuBarView: View {

    // MARK: - Types

    enum Tab: String, CaseIterable {
        case lookup = "Lookup"
        case reverse = "Reverse"
        case network = "Network"
        case history = "History"
    }

    // MARK: - Properties

    @EnvironmentObject private var appState: AppState
    @State private var selectedTab: Tab = .lookup
    @State private var queryText = ""
    @State private var isQuerying = false
    @FocusState private var isInputFocused: Bool

    private let accent = Theme.accent

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            headerView
            Divider().opacity(0.3)
            tabPicker
            Divider().opacity(0.3)

            switch selectedTab {
            case .lookup:
                lookupView
            case .reverse:
                reverseView
            case .network:
                networkView
            case .history:
                historyView
            }

            Divider().opacity(0.3)
            footerView
        }
        .frame(width: 400)
        .background(Color(nsColor: .windowBackgroundColor))
        .background {
            VStack {
                Button("Focus") { isInputFocused = true }
                    .keyboardShortcut("l", modifiers: .command)
                Button("Clear") { queryText = "" }
                    .keyboardShortcut(.escape, modifiers: [])
            }
            .opacity(0)
            .allowsHitTesting(false)
        }
    }

    // MARK: - Header

    private var headerView: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 1) {
                Text("resolve")
                    .font(.system(.title3, design: .monospaced, weight: .bold))
                    .foregroundStyle(accent)

                Text("dns lookup tool")
                    .font(Theme.monoTiny)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if isQuerying {
                ProgressView()
                    .scaleEffect(0.5)
                    .frame(width: 24, height: 24)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    // MARK: - Tab Picker

    private var tabPicker: some View {
        HStack(spacing: 0) {
            ForEach(Tab.allCases, id: \.self) { tab in
                Button(action: { selectedTab = tab }) {
                    Text(tab.rawValue.lowercased())
                        .font(Theme.monoTiny)
                        .foregroundStyle(selectedTab == tab ? accent : .secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(selectedTab == tab ? accent.opacity(0.1) : Color.clear)
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Input Field

    private func inputField(placeholder: String, onSubmit: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.caption)
                .foregroundStyle(accent)

            TextField(placeholder, text: $queryText)
                .textFieldStyle(.plain)
                .font(Theme.mono)
                .focused($isInputFocused)
                .onSubmit(onSubmit)

            if !queryText.isEmpty {
                Button(action: { queryText = "" }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    // MARK: - Lookup View

    private var lookupView: some View {
        VStack(alignment: .leading, spacing: 0) {
            inputField(placeholder: "hostname or domain...") {
                performLookup()
            }
            Divider().opacity(0.3)

            if let result = appState.currentResult {
                ScrollView {
                    LookupResultView(result: result)
                }
                .frame(maxHeight: 300)
            } else {
                placeholderView(icon: "globe", text: "enter a hostname to resolve")
            }
        }
    }

    // MARK: - Reverse View

    private var reverseView: some View {
        VStack(alignment: .leading, spacing: 0) {
            inputField(placeholder: "ip address...") {
                performReverseLookup()
            }
            Divider().opacity(0.3)

            if let result = appState.currentResult {
                ScrollView {
                    LookupResultView(result: result)
                }
                .frame(maxHeight: 300)
            } else {
                placeholderView(icon: "arrow.uturn.backward", text: "enter an ip for reverse dns")
            }
        }
    }

    // MARK: - Network View

    private var networkView: some View {
        ScrollView {
            NetworkInfoView(
                networkInfo: appState.networkInfo,
                isLoading: appState.isLoadingNetwork
            )
        }
        .frame(maxHeight: 300)
        .onAppear {
            Task { await appState.refreshNetworkInfo() }
        }
    }

    // MARK: - History View

    private var historyView: some View {
        Group {
            if appState.history.isEmpty {
                placeholderView(icon: "clock", text: "no lookups yet")
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(appState.history) { result in
                            historyRow(result)
                        }
                    }
                }
                .frame(maxHeight: 300)
            }
        }
    }

    private func historyRow(_ result: LookupResult) -> some View {
        Button(action: {
            queryText = result.query
            // Determine if this was a reverse lookup (query looks like an IP)
            if isIPAddress(result.query) {
                selectedTab = .reverse
                performReverseLookup()
            } else {
                selectedTab = .lookup
                performLookup()
            }
        }) {
            HStack(spacing: 0) {
                Image(systemName: isIPAddress(result.query) ? "arrow.uturn.backward" : "globe")
                    .font(.system(size: 10))
                    .foregroundStyle(accent)
                    .frame(width: 24)

                VStack(alignment: .leading, spacing: 1) {
                    Text(result.query)
                        .font(Theme.monoSmall)
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    HStack(spacing: 8) {
                        Text("\(result.records.count) records")
                        Text(result.latencyFormatted)
                    }
                    .font(Theme.monoTiny)
                    .foregroundStyle(.tertiary)
                }

                Spacer()

                Text(result.relativeTime)
                    .font(Theme.monoTiny)
                    .foregroundStyle(.quaternary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Placeholder

    private func placeholderView(icon: String, text: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(.tertiary)
            Text(text)
                .font(Theme.mono)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 100)
    }

    // MARK: - Footer

    private var footerView: some View {
        HStack(spacing: 12) {
            if !appState.history.isEmpty {
                Text("\(appState.history.count) lookups")
                    .font(Theme.monoTiny)
                    .foregroundStyle(.quaternary)
            }

            Spacer()

            Button(action: { NSApplication.shared.terminate(nil) }) {
                Text("quit")
                    .font(Theme.monoSmall)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    // MARK: - Actions

    private func performLookup() {
        let query = queryText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }

        isQuerying = true
        Task {
            await appState.performLookup(query)
            isQuerying = false
        }
    }

    private func performReverseLookup() {
        let query = queryText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }

        isQuerying = true
        Task {
            await appState.performReverseLookup(query)
            isQuerying = false
        }
    }

    // MARK: - Helpers

    private func isIPAddress(_ string: String) -> Bool {
        let parts = string.split(separator: ".")
        if parts.count == 4 && parts.allSatisfy({ Int($0) != nil }) {
            return true
        }
        // IPv6 check
        if string.contains(":") && !string.contains(".") {
            return true
        }
        return false
    }
}
