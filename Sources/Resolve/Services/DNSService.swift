@preconcurrency import Foundation

/// Actor responsible for performing DNS lookups and gathering network info.
public actor DNSService {

    // MARK: - Types

    public enum DNSError: Error, LocalizedError, Sendable {
        case lookupFailed(String)
        case processExecutionFailed(String)
        case parsingFailed(String)

        public var errorDescription: String? {
            switch self {
            case .lookupFailed(let message):
                return "DNS lookup failed: \(message)"
            case .processExecutionFailed(let message):
                return "Failed to execute process: \(message)"
            case .parsingFailed(let message):
                return "Failed to parse output: \(message)"
            }
        }
    }

    // MARK: - Initializers

    public init() {}

    // MARK: - Forward DNS Lookup

    /// Performs a forward DNS lookup for the given hostname, resolving A and AAAA records
    /// via getaddrinfo, and MX, NS, CNAME, TXT records via dig.
    public func lookup(_ hostname: String) async -> LookupResult {
        let start = Date()
        var allRecords: [DNSRecord] = []
        var errorMessage: String?

        // Resolve A/AAAA via getaddrinfo
        do {
            let addressRecords = try resolveAddresses(hostname)
            allRecords.append(contentsOf: addressRecords)
        } catch {
            errorMessage = error.localizedDescription
        }

        // Resolve MX, NS, CNAME, TXT via dig
        for recordType in [DNSRecord.RecordType.mx, .ns, .cname, .txt] {
            do {
                let output = try await runDig(hostname, type: recordType.rawValue)
                let records = parseDigOutput(output, hostname: hostname, type: recordType)
                allRecords.append(contentsOf: records)
            } catch {
                // Silently skip record types that fail
            }
        }

        let latency = Date().timeIntervalSince(start) * 1000

        return LookupResult(
            query: hostname,
            records: allRecords,
            latencyMs: latency,
            error: errorMessage
        )
    }

    // MARK: - Reverse DNS Lookup

    /// Performs a reverse DNS lookup for the given IP address.
    public func reverseLookup(_ ipAddress: String) async -> LookupResult {
        let start = Date()
        var records: [DNSRecord] = []
        var errorMessage: String?

        do {
            let hostnames = try reverseResolve(ipAddress)
            for hostname in hostnames {
                records.append(DNSRecord(
                    type: .ptr,
                    name: ipAddress,
                    value: hostname
                ))
            }
        } catch {
            errorMessage = error.localizedDescription
        }

        let latency = Date().timeIntervalSince(start) * 1000

        return LookupResult(
            query: ipAddress,
            records: records,
            latencyMs: latency,
            error: errorMessage
        )
    }

    // MARK: - Network Info

    /// Gathers current network configuration (local IPs, DNS servers, gateway).
    public func networkInfo() async -> NetworkInfo {
        async let addresses = getLocalAddresses()
        async let dns = getDNSServers()
        async let gw = getDefaultGateway()

        return NetworkInfo(
            localAddresses: await addresses,
            dnsServers: await dns,
            gateway: await gw
        )
    }

    // MARK: - getaddrinfo Forward Resolution

    private func resolveAddresses(_ hostname: String) throws -> [DNSRecord] {
        var records: [DNSRecord] = []
        var hints = addrinfo()
        hints.ai_family = AF_UNSPEC
        hints.ai_socktype = SOCK_STREAM

        var result: UnsafeMutablePointer<addrinfo>?
        let status = getaddrinfo(hostname, nil, &hints, &result)

        guard status == 0 else {
            let message = String(cString: gai_strerror(status))
            throw DNSError.lookupFailed(message)
        }

        defer { freeaddrinfo(result) }

        var current = result
        var seen = Set<String>()

        while let info = current {
            let family = info.pointee.ai_family
            var hostBuffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))

            let niStatus = getnameinfo(
                info.pointee.ai_addr,
                info.pointee.ai_addrlen,
                &hostBuffer,
                socklen_t(hostBuffer.count),
                nil,
                0,
                NI_NUMERICHOST
            )

            if niStatus == 0 {
                let address = hostBuffer.withUnsafeBufferPointer { buf in
                    String(decoding: buf.prefix(while: { $0 != 0 }).map { UInt8(bitPattern: $0) }, as: UTF8.self)
                }
                if !seen.contains(address) {
                    seen.insert(address)
                    let type: DNSRecord.RecordType = family == AF_INET6 ? .aaaa : .a
                    records.append(DNSRecord(
                        type: type,
                        name: hostname,
                        value: address
                    ))
                }
            }

            current = info.pointee.ai_next
        }

        return records
    }

    // MARK: - getnameinfo Reverse Resolution

    private func reverseResolve(_ ipAddress: String) throws -> [String] {
        var hints = addrinfo()
        hints.ai_family = AF_UNSPEC
        hints.ai_socktype = SOCK_STREAM
        hints.ai_flags = AI_NUMERICHOST

        var result: UnsafeMutablePointer<addrinfo>?
        let status = getaddrinfo(ipAddress, nil, &hints, &result)

        guard status == 0, let info = result else {
            let message = String(cString: gai_strerror(status))
            throw DNSError.lookupFailed(message)
        }

        defer { freeaddrinfo(result) }

        var hostBuffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))
        let niStatus = getnameinfo(
            info.pointee.ai_addr,
            info.pointee.ai_addrlen,
            &hostBuffer,
            socklen_t(hostBuffer.count),
            nil,
            0,
            NI_NAMEREQD
        )

        guard niStatus == 0 else {
            let message = String(cString: gai_strerror(niStatus))
            throw DNSError.lookupFailed(message)
        }

        let hostname = hostBuffer.withUnsafeBufferPointer { buf in
            String(decoding: buf.prefix(while: { $0 != 0 }).map { UInt8(bitPattern: $0) }, as: UTF8.self)
        }
        return [hostname]
    }

    // MARK: - dig Execution

    private func runDig(_ hostname: String, type: String) async throws -> String {
        let process = Process()
        let pipe = Pipe()

        process.executableURL = URL(fileURLWithPath: "/usr/bin/dig")
        process.arguments = [hostname, type, "+noall", "+answer", "+ttlid"]
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            throw DNSError.processExecutionFailed(error.localizedDescription)
        }

        return await withCheckedContinuation { continuation in
            process.terminationHandler = { @Sendable _ in
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                let output = String(data: data, encoding: .utf8) ?? ""
                continuation.resume(returning: output)
            }
        }
    }

    /// Parses dig answer-section output into DNSRecord values.
    func parseDigOutput(_ output: String, hostname: String, type: DNSRecord.RecordType) -> [DNSRecord] {
        var records: [DNSRecord] = []
        let lines = output.components(separatedBy: "\n")

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty, !trimmed.hasPrefix(";") else { continue }

            let columns = trimmed.split(separator: "\t", omittingEmptySubsequences: false)
                .flatMap { $0.split(separator: " ", omittingEmptySubsequences: true) }
                .map { String($0) }

            // Typical dig answer: name TTL IN TYPE value...
            guard columns.count >= 5 else { continue }

            let name = columns[0].hasSuffix(".") ? String(columns[0].dropLast()) : columns[0]
            let ttl = Int(columns[1])
            let recordTypeStr = columns[3]

            guard recordTypeStr.uppercased() == type.rawValue else { continue }

            let value: String
            let priority: Int?

            if type == .mx && columns.count >= 6 {
                priority = Int(columns[4])
                let mxHost = columns[5]
                value = mxHost.hasSuffix(".") ? String(mxHost.dropLast()) : mxHost
            } else {
                priority = nil
                let rawValue = columns[4...].joined(separator: " ")
                value = rawValue.hasSuffix(".") ? String(rawValue.dropLast()) : rawValue
            }

            records.append(DNSRecord(
                type: type,
                name: name,
                value: value,
                ttl: ttl,
                priority: priority
            ))
        }

        return records
    }

    // MARK: - Local Addresses (ifconfig)

    private func getLocalAddresses() async -> [(interface: String, address: String)] {
        guard let output = try? await runProcess("/sbin/ifconfig", arguments: []) else {
            return []
        }
        return parseIfconfigOutput(output)
    }

    /// Parses ifconfig output to extract interface names and IPv4 addresses.
    func parseIfconfigOutput(_ output: String) -> [(interface: String, address: String)] {
        var results: [(interface: String, address: String)] = []
        var currentInterface: String?
        let lines = output.components(separatedBy: "\n")

        for line in lines {
            // Interface header: "en0: flags=..."
            if !line.hasPrefix("\t") && !line.hasPrefix(" ") && line.contains(": flags=") {
                let name = line.components(separatedBy: ":").first ?? ""
                currentInterface = name.trimmingCharacters(in: .whitespaces)
            }

            // IPv4 line: "\tinet 192.168.1.100 ..."
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("inet "), let iface = currentInterface {
                let parts = trimmed.split(separator: " ", omittingEmptySubsequences: true)
                if parts.count >= 2 {
                    let addr = String(parts[1])
                    // Skip loopback
                    if addr != "127.0.0.1" {
                        results.append((interface: iface, address: addr))
                    }
                }
            }
        }

        return results
    }

    // MARK: - DNS Servers (scutil)

    private func getDNSServers() async -> [String] {
        guard let output = try? await runProcess("/usr/sbin/scutil", arguments: ["--dns"]) else {
            return []
        }
        return parseSCUtilDNSOutput(output)
    }

    /// Parses scutil --dns output to extract nameserver addresses.
    func parseSCUtilDNSOutput(_ output: String) -> [String] {
        var servers: [String] = []
        var seen = Set<String>()
        let lines = output.components(separatedBy: "\n")

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("nameserver[") {
                // Format: "nameserver[0] : 8.8.8.8"
                let parts = trimmed.components(separatedBy: " : ")
                if parts.count == 2 {
                    let server = parts[1].trimmingCharacters(in: .whitespaces)
                    if !seen.contains(server) {
                        seen.insert(server)
                        servers.append(server)
                    }
                }
            }
        }

        return servers
    }

    // MARK: - Default Gateway (route)

    private func getDefaultGateway() async -> String? {
        guard let output = try? await runProcess("/sbin/route", arguments: ["-n", "get", "default"]) else {
            return nil
        }
        return parseRouteOutput(output)
    }

    /// Parses `route -n get default` output to extract the gateway address.
    func parseRouteOutput(_ output: String) -> String? {
        let lines = output.components(separatedBy: "\n")

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("gateway:") {
                let parts = trimmed.components(separatedBy: ":")
                if parts.count >= 2 {
                    return parts[1].trimmingCharacters(in: .whitespaces)
                }
            }
        }

        return nil
    }

    // MARK: - Process Runner

    private func runProcess(_ path: String, arguments: [String]) async throws -> String {
        let process = Process()
        let pipe = Pipe()

        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            throw DNSError.processExecutionFailed(error.localizedDescription)
        }

        return await withCheckedContinuation { continuation in
            process.terminationHandler = { @Sendable _ in
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                let output = String(data: data, encoding: .utf8) ?? ""
                continuation.resume(returning: output)
            }
        }
    }
}
