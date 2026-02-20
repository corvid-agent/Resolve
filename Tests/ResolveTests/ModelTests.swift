import Foundation
@testable import Resolve

// MARK: - Test Helpers

enum TestError: Error {
    case failed(String)
}

func assertEqual<T: Equatable>(_ a: T, _ b: T, _ message: String = "", file: String = #file, line: Int = #line) {
    if a != b {
        print("FAIL [\(file):\(line)] assertEqual: \(a) != \(b) \(message)")
    }
}

func assertTrue(_ condition: Bool, _ message: String = "", file: String = #file, line: Int = #line) {
    if !condition {
        print("FAIL [\(file):\(line)] assertTrue: \(message)")
    }
}

func assertFalse(_ condition: Bool, _ message: String = "", file: String = #file, line: Int = #line) {
    if condition {
        print("FAIL [\(file):\(line)] assertFalse: \(message)")
    }
}

// MARK: - DNSRecord Tests

func runModelTests() {
    // DNSRecord creation
    print("Testing DNSRecord creation...")
    let record = DNSRecord(type: .a, name: "example.com", value: "93.184.216.34", ttl: 300)
    assertEqual(record.type, .a)
    assertEqual(record.name, "example.com")
    assertEqual(record.value, "93.184.216.34")
    assertEqual(record.ttl, 300)
    assertTrue(record.priority == nil, "A record should not have priority")

    // MX record with priority
    print("Testing MX record with priority...")
    let mxRecord = DNSRecord(type: .mx, name: "example.com", value: "mail.example.com", ttl: 3600, priority: 10)
    assertEqual(mxRecord.type, .mx)
    assertEqual(mxRecord.priority, 10)
    assertEqual(mxRecord.value, "mail.example.com")

    // Record types
    print("Testing record types...")
    assertEqual(DNSRecord.RecordType.a.rawValue, "A")
    assertEqual(DNSRecord.RecordType.aaaa.rawValue, "AAAA")
    assertEqual(DNSRecord.RecordType.mx.rawValue, "MX")
    assertEqual(DNSRecord.RecordType.ns.rawValue, "NS")
    assertEqual(DNSRecord.RecordType.cname.rawValue, "CNAME")
    assertEqual(DNSRecord.RecordType.txt.rawValue, "TXT")
    assertEqual(DNSRecord.RecordType.ptr.rawValue, "PTR")
    assertEqual(DNSRecord.RecordType.allCases.count, 7, "Should have 7 record types")

    // LookupResult
    print("Testing LookupResult...")
    let records = [
        DNSRecord(type: .a, name: "example.com", value: "93.184.216.34", ttl: 300),
        DNSRecord(type: .aaaa, name: "example.com", value: "2606:2800:220:1:248:1893:25c8:1946", ttl: 300),
        DNSRecord(type: .mx, name: "example.com", value: "mail.example.com", ttl: 3600, priority: 10),
    ]

    let result = LookupResult(
        query: "example.com",
        records: records,
        latencyMs: 42.5,
        error: nil
    )

    assertEqual(result.query, "example.com")
    assertEqual(result.records.count, 3)
    assertEqual(result.latencyFormatted, "42.5 ms")
    assertTrue(result.error == nil, "Should have no error")

    // LookupResult filtering by type
    print("Testing LookupResult record filtering...")
    let aRecords = result.records(ofType: .a)
    assertEqual(aRecords.count, 1)
    assertEqual(aRecords[0].value, "93.184.216.34")

    let aaaaRecords = result.records(ofType: .aaaa)
    assertEqual(aaaaRecords.count, 1)

    let mxRecords = result.records(ofType: .mx)
    assertEqual(mxRecords.count, 1)
    assertEqual(mxRecords[0].priority, 10)

    let nsRecords = result.records(ofType: .ns)
    assertEqual(nsRecords.count, 0)

    // LookupResult with error
    print("Testing LookupResult with error...")
    let errorResult = LookupResult(
        query: "bad.invalid",
        records: [],
        latencyMs: 5.0,
        error: "DNS lookup failed"
    )
    assertTrue(errorResult.error != nil, "Should have error")
    assertEqual(errorResult.records.count, 0)

    // LookupResult relative time
    print("Testing LookupResult relative time...")
    let recentResult = LookupResult(query: "test", records: [], latencyMs: 1.0)
    assertEqual(recentResult.relativeTime, "now")

    let oldResult = LookupResult(
        query: "test",
        records: [],
        latencyMs: 1.0,
        timestamp: Date().addingTimeInterval(-3600)
    )
    assertEqual(oldResult.relativeTime, "1h ago")

    let dayOldResult = LookupResult(
        query: "test",
        records: [],
        latencyMs: 1.0,
        timestamp: Date().addingTimeInterval(-86400)
    )
    assertEqual(dayOldResult.relativeTime, "1d ago")

    let minuteResult = LookupResult(
        query: "test",
        records: [],
        latencyMs: 1.0,
        timestamp: Date().addingTimeInterval(-120)
    )
    assertEqual(minuteResult.relativeTime, "2m ago")

    // NetworkInfo
    print("Testing NetworkInfo...")
    let netInfo = NetworkInfo(
        localAddresses: [
            (interface: "en0", address: "192.168.1.100"),
            (interface: "en1", address: "10.0.0.5"),
        ],
        dnsServers: ["8.8.8.8", "8.8.4.4"],
        gateway: "192.168.1.1"
    )

    assertEqual(netInfo.localAddresses.count, 2)
    assertEqual(netInfo.dnsServers.count, 2)
    assertEqual(netInfo.dnsServers[0], "8.8.8.8")
    assertEqual(netInfo.gateway, "192.168.1.1")

    // NetworkInfo empty
    print("Testing NetworkInfo empty state...")
    let emptyNet = NetworkInfo()
    assertEqual(emptyNet.localAddresses.count, 0)
    assertEqual(emptyNet.dnsServers.count, 0)
    assertTrue(emptyNet.gateway == nil, "Default gateway should be nil")

    // DNSRecord hashable / equatable
    print("Testing DNSRecord equality...")
    let recordA = DNSRecord(id: UUID(), type: .a, name: "example.com", value: "1.2.3.4")
    let recordB = DNSRecord(id: recordA.id, type: .a, name: "example.com", value: "1.2.3.4")
    assertTrue(recordA == recordB, "Records with same ID and properties should be equal")

    let recordC = DNSRecord(type: .a, name: "example.com", value: "1.2.3.4")
    assertTrue(recordA != recordC, "Records with different IDs should not be equal")

    print("Model tests complete.")
}
