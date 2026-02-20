import Foundation

/// Represents a single DNS record returned from a lookup.
public struct DNSRecord: Sendable, Identifiable, Hashable {

    // MARK: - Record Type

    public enum RecordType: String, Sendable, CaseIterable, Hashable {
        case a = "A"
        case aaaa = "AAAA"
        case mx = "MX"
        case ns = "NS"
        case cname = "CNAME"
        case txt = "TXT"
        case ptr = "PTR"
    }

    // MARK: - Properties

    /// Unique identifier.
    public let id: UUID

    /// The record type.
    public let type: RecordType

    /// The record name / domain.
    public let name: String

    /// The record value (IP address, hostname, etc).
    public let value: String

    /// Time-to-live in seconds, if available.
    public let ttl: Int?

    /// Priority (used for MX records).
    public let priority: Int?

    // MARK: - Initializers

    public init(
        id: UUID = UUID(),
        type: RecordType,
        name: String,
        value: String,
        ttl: Int? = nil,
        priority: Int? = nil
    ) {
        self.id = id
        self.type = type
        self.name = name
        self.value = value
        self.ttl = ttl
        self.priority = priority
    }
}

/// Result of a DNS lookup including timing information.
public struct LookupResult: Sendable, Identifiable, Hashable {

    // MARK: - Properties

    /// Unique identifier.
    public let id: UUID

    /// The query that was looked up.
    public let query: String

    /// All records returned.
    public let records: [DNSRecord]

    /// Resolution latency in milliseconds.
    public let latencyMs: Double

    /// Timestamp of the lookup.
    public let timestamp: Date

    /// Optional error message if lookup partially failed.
    public let error: String?

    // MARK: - Initializers

    public init(
        id: UUID = UUID(),
        query: String,
        records: [DNSRecord],
        latencyMs: Double,
        timestamp: Date = Date(),
        error: String? = nil
    ) {
        self.id = id
        self.query = query
        self.records = records
        self.latencyMs = latencyMs
        self.timestamp = timestamp
        self.error = error
    }

    // MARK: - Computed Properties

    /// Formatted latency string.
    public var latencyFormatted: String {
        String(format: "%.1f ms", latencyMs)
    }

    /// Relative time description.
    public var relativeTime: String {
        let interval = Date().timeIntervalSince(timestamp)
        if interval < 60 { return "now" }
        if interval < 3600 { return "\(Int(interval / 60))m ago" }
        if interval < 86400 { return "\(Int(interval / 3600))h ago" }
        return "\(Int(interval / 86400))d ago"
    }

    /// Records filtered by type.
    public func records(ofType type: DNSRecord.RecordType) -> [DNSRecord] {
        records.filter { $0.type == type }
    }
}

/// Current network configuration information.
public struct NetworkInfo: Sendable, Hashable {

    // MARK: - Properties

    /// Local IP addresses (interface name -> IP).
    public let localAddresses: [(interface: String, address: String)]

    /// Configured DNS servers.
    public let dnsServers: [String]

    /// Default gateway address.
    public let gateway: String?

    // MARK: - Initializers

    public init(
        localAddresses: [(interface: String, address: String)] = [],
        dnsServers: [String] = [],
        gateway: String? = nil
    ) {
        self.localAddresses = localAddresses
        self.dnsServers = dnsServers
        self.gateway = gateway
    }

    // MARK: - Hashable

    public static func == (lhs: NetworkInfo, rhs: NetworkInfo) -> Bool {
        lhs.dnsServers == rhs.dnsServers &&
        lhs.gateway == rhs.gateway &&
        lhs.localAddresses.count == rhs.localAddresses.count
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(dnsServers)
        hasher.combine(gateway)
        hasher.combine(localAddresses.count)
    }
}
