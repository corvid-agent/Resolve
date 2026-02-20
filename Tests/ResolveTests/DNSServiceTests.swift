import Foundation
@testable import Resolve

// MARK: - DNSService Tests

func runDNSServiceTests() async {
    let service = DNSService()

    // dig output parsing - A records
    print("Testing parseDigOutput for A records...")
    let aOutput = """
    example.com.\t\t300\tIN\tA\t93.184.216.34
    example.com.\t\t300\tIN\tA\t93.184.216.35
    """
    let aRecords = await service.parseDigOutput(aOutput, hostname: "example.com", type: .a)
    assertEqual(aRecords.count, 2, "Should parse 2 A records")
    assertEqual(aRecords[0].type, .a)
    assertEqual(aRecords[0].name, "example.com")
    assertEqual(aRecords[0].value, "93.184.216.34")
    assertEqual(aRecords[0].ttl, 300)

    // dig output parsing - AAAA records
    print("Testing parseDigOutput for AAAA records...")
    let aaaaOutput = """
    example.com.\t\t300\tIN\tAAAA\t2606:2800:220:1:248:1893:25c8:1946
    """
    let aaaaRecords = await service.parseDigOutput(aaaaOutput, hostname: "example.com", type: .aaaa)
    assertEqual(aaaaRecords.count, 1, "Should parse 1 AAAA record")
    assertEqual(aaaaRecords[0].type, .aaaa)
    assertEqual(aaaaRecords[0].value, "2606:2800:220:1:248:1893:25c8:1946")

    // dig output parsing - MX records
    print("Testing parseDigOutput for MX records...")
    let mxOutput = """
    example.com.\t\t3600\tIN\tMX\t10 mail.example.com.
    example.com.\t\t3600\tIN\tMX\t20 mail2.example.com.
    """
    let mxRecords = await service.parseDigOutput(mxOutput, hostname: "example.com", type: .mx)
    assertEqual(mxRecords.count, 2, "Should parse 2 MX records")
    assertEqual(mxRecords[0].priority, 10)
    assertEqual(mxRecords[0].value, "mail.example.com")
    assertEqual(mxRecords[1].priority, 20)
    assertEqual(mxRecords[1].value, "mail2.example.com")

    // dig output parsing - NS records
    print("Testing parseDigOutput for NS records...")
    let nsOutput = """
    example.com.\t\t86400\tIN\tNS\tns1.example.com.
    example.com.\t\t86400\tIN\tNS\tns2.example.com.
    """
    let nsRecords = await service.parseDigOutput(nsOutput, hostname: "example.com", type: .ns)
    assertEqual(nsRecords.count, 2, "Should parse 2 NS records")
    assertEqual(nsRecords[0].value, "ns1.example.com")
    assertEqual(nsRecords[1].value, "ns2.example.com")
    assertEqual(nsRecords[0].ttl, 86400)

    // dig output parsing - CNAME records
    print("Testing parseDigOutput for CNAME records...")
    let cnameOutput = """
    www.example.com.\t\t1800\tIN\tCNAME\texample.com.
    """
    let cnameRecords = await service.parseDigOutput(cnameOutput, hostname: "www.example.com", type: .cname)
    assertEqual(cnameRecords.count, 1, "Should parse 1 CNAME record")
    assertEqual(cnameRecords[0].value, "example.com")
    assertEqual(cnameRecords[0].name, "www.example.com")

    // dig output parsing - TXT records
    print("Testing parseDigOutput for TXT records...")
    let txtOutput = """
    example.com.\t\t3600\tIN\tTXT\t"v=spf1 include:_spf.google.com ~all"
    """
    let txtRecords = await service.parseDigOutput(txtOutput, hostname: "example.com", type: .txt)
    assertEqual(txtRecords.count, 1, "Should parse 1 TXT record")
    assertTrue(txtRecords[0].value.contains("v=spf1"), "TXT value should contain SPF data")

    // dig output parsing - empty output
    print("Testing parseDigOutput with empty output...")
    let emptyRecords = await service.parseDigOutput("", hostname: "empty.com", type: .a)
    assertEqual(emptyRecords.count, 0, "Empty output should produce no records")

    // dig output parsing - comments and blank lines
    print("Testing parseDigOutput skips comments...")
    let commentOutput = """
    ;; ANSWER SECTION:
    ; this is a comment
    example.com.\t\t300\tIN\tA\t93.184.216.34

    ;; another comment
    """
    let commentRecords = await service.parseDigOutput(commentOutput, hostname: "example.com", type: .a)
    assertEqual(commentRecords.count, 1, "Should skip comments and blank lines")

    // dig output parsing - wrong record type in output
    print("Testing parseDigOutput filters wrong record type...")
    let mixedOutput = """
    example.com.\t\t300\tIN\tA\t93.184.216.34
    example.com.\t\t300\tIN\tAAAA\t2606:2800:220:1:248:1893:25c8:1946
    """
    let onlyA = await service.parseDigOutput(mixedOutput, hostname: "example.com", type: .a)
    assertEqual(onlyA.count, 1, "Should only return A records when type is A")

    // dig output parsing - trailing dots removed
    print("Testing parseDigOutput removes trailing dots...")
    let dotOutput = """
    example.com.\t\t300\tIN\tNS\tns1.example.com.
    """
    let dotRecords = await service.parseDigOutput(dotOutput, hostname: "example.com", type: .ns)
    assertEqual(dotRecords[0].name, "example.com", "Trailing dot should be removed from name")
    assertEqual(dotRecords[0].value, "ns1.example.com", "Trailing dot should be removed from value")

    // scutil --dns output parsing
    print("Testing parseSCUtilDNSOutput...")
    let scutilOutput = """
    DNS configuration

    resolver #1
      nameserver[0] : 8.8.8.8
      nameserver[1] : 8.8.4.4
      if_index : 6 (en0)
      flags    : Request A records

    resolver #2
      domain   : local
      nameserver[0] : 1.1.1.1
      nameserver[1] : 8.8.8.8
      timeout  : 5
    """
    let dnsServers = await service.parseSCUtilDNSOutput(scutilOutput)
    assertEqual(dnsServers.count, 3, "Should find 3 unique DNS servers")
    assertEqual(dnsServers[0], "8.8.8.8")
    assertEqual(dnsServers[1], "8.8.4.4")
    assertEqual(dnsServers[2], "1.1.1.1")

    // scutil --dns empty output
    print("Testing parseSCUtilDNSOutput with empty output...")
    let emptyDNS = await service.parseSCUtilDNSOutput("")
    assertEqual(emptyDNS.count, 0, "Empty output should return no servers")

    // scutil --dns deduplication
    print("Testing parseSCUtilDNSOutput deduplication...")
    let dupeOutput = """
    resolver #1
      nameserver[0] : 8.8.8.8
    resolver #2
      nameserver[0] : 8.8.8.8
    resolver #3
      nameserver[0] : 1.1.1.1
    """
    let dedupedServers = await service.parseSCUtilDNSOutput(dupeOutput)
    assertEqual(dedupedServers.count, 2, "Duplicate servers should be deduplicated")

    // route output parsing
    print("Testing parseRouteOutput...")
    let routeOutput = """
       route to: default
    destination: default
           mask: default
        gateway: 192.168.1.1
      interface: en0
          flags: <UP,GATEWAY,DONE,STATIC,PRCLONING,AUTOCONF>
     recvpipe  sendpipe  ssthresh  rtt,msec    rttvar  hopcount      mtu     expire
           0         0         0         0         0         0      1500         0
    """
    let gateway = await service.parseRouteOutput(routeOutput)
    assertEqual(gateway, "192.168.1.1", "Should parse gateway address")

    // route output parsing - empty
    print("Testing parseRouteOutput with no gateway...")
    let noGateway = await service.parseRouteOutput("no gateway info here")
    assertTrue(noGateway == nil, "Should return nil when no gateway found")

    // ifconfig output parsing
    print("Testing parseIfconfigOutput...")
    let ifconfigOutput = """
    lo0: flags=8049<UP,LOOPBACK,RUNNING,MULTICAST> mtu 16384
    \tinet 127.0.0.1 netmask 0xff000000
    en0: flags=8863<UP,BROADCAST,SMART,RUNNING,SIMPLEX,MULTICAST> mtu 1500
    \tinet 192.168.1.100 netmask 0xffffff00 broadcast 192.168.1.255
    en1: flags=8863<UP,BROADCAST,SMART,RUNNING,SIMPLEX,MULTICAST> mtu 1500
    \tinet 10.0.0.5 netmask 0xffffff00 broadcast 10.0.0.255
    """
    let addresses = await service.parseIfconfigOutput(ifconfigOutput)
    assertEqual(addresses.count, 2, "Should find 2 non-loopback addresses")
    assertEqual(addresses[0].interface, "en0")
    assertEqual(addresses[0].address, "192.168.1.100")
    assertEqual(addresses[1].interface, "en1")
    assertEqual(addresses[1].address, "10.0.0.5")

    // ifconfig output parsing - loopback skipped
    print("Testing parseIfconfigOutput skips loopback...")
    let loopbackOnly = """
    lo0: flags=8049<UP,LOOPBACK,RUNNING,MULTICAST> mtu 16384
    \tinet 127.0.0.1 netmask 0xff000000
    """
    let loopAddresses = await service.parseIfconfigOutput(loopbackOnly)
    assertEqual(loopAddresses.count, 0, "Should skip loopback addresses")

    // ifconfig output parsing - empty
    print("Testing parseIfconfigOutput with empty output...")
    let emptyAddresses = await service.parseIfconfigOutput("")
    assertEqual(emptyAddresses.count, 0, "Empty output should return no addresses")

    print("DNSService tests complete.")
}
