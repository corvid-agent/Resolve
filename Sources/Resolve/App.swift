import SwiftUI

@main
struct ResolveApp: App {

    // MARK: - Properties

    @StateObject private var appState = AppState()

    // MARK: - Body

    var body: some Scene {
        MenuBarExtra {
            MenuBarView()
                .environmentObject(appState)
        } label: {
            HStack(spacing: 3) {
                Image(systemName: "globe.desk")
                    .font(.system(size: 12))
            }
        }
        .menuBarExtraStyle(.window)
    }
}

// MARK: - App State

/// Main application state managing DNS lookups and history.
@MainActor
final class AppState: ObservableObject {

    // MARK: - Constants

    static let maxHistory = 20

    // MARK: - Published Properties

    @Published var currentResult: LookupResult?
    @Published var history: [LookupResult] = []
    @Published var networkInfo: NetworkInfo = NetworkInfo()
    @Published var isLoadingNetwork = false
    @Published var errorMessage: String?

    // MARK: - Services

    let dnsService = DNSService()

    // MARK: - Initializers

    init() {}

    // MARK: - Public Methods

    /// Performs a forward DNS lookup and updates state.
    func performLookup(_ hostname: String) async {
        errorMessage = nil

        let result = await dnsService.lookup(hostname)
        currentResult = result
        addToHistory(result)
    }

    /// Performs a reverse DNS lookup and updates state.
    func performReverseLookup(_ ipAddress: String) async {
        errorMessage = nil

        let result = await dnsService.reverseLookup(ipAddress)
        currentResult = result
        addToHistory(result)
    }

    /// Refreshes network configuration info.
    func refreshNetworkInfo() async {
        isLoadingNetwork = true
        networkInfo = await dnsService.networkInfo()
        isLoadingNetwork = false
    }

    // MARK: - Private Methods

    private func addToHistory(_ result: LookupResult) {
        // Remove any existing entry for the same query
        history.removeAll { $0.query == result.query }
        // Insert at the front
        history.insert(result, at: 0)
        // Trim to max size
        if history.count > Self.maxHistory {
            history = Array(history.prefix(Self.maxHistory))
        }
    }
}
