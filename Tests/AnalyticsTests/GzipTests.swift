import Foundation
import HTTPClient
import HTTPTypes
import Testing

@testable import Analytics

struct GzipTests {
  @Test
  func crc32MatchesCheckValue() {
    #expect(Gzip.crc32(Data("123456789".utf8)) == 0xcbf4_3926)
  }

  @Test(arguments: [0, 1, 65_535, 65_536, 200_000])
  func gzipCommandDecodesOutput(count: Int) async throws {
    let gzipPath = ["/usr/bin/gzip", "/bin/gzip"].first {
      FileManager.default.isExecutableFile(atPath: $0)
    }
    try #require(gzipPath != nil, "gzip command not found")

    let original = Data((0..<count).map { UInt8(truncatingIfNeeded: $0 &* 31) })
    let process = Process()
    process.executableURL = URL(fileURLWithPath: gzipPath!)
    process.arguments = ["-dc"]
    let input = Pipe()
    let output = Pipe()
    process.standardInput = input
    process.standardOutput = output
    try process.run()
    let readTask = Task { output.fileHandleForReading.readDataToEndOfFile() }
    input.fileHandleForWriting.write(Gzip.encode(original))
    try input.fileHandleForWriting.close()
    process.waitUntilExit()

    #expect(process.terminationStatus == 0)
    #expect(await readTask.value == original)
  }

  @Test
  func logSendsGzipBody() async throws {
    let client = RecordingHTTPClient()
    let analytics = Analytics(
      httpClient: client,
      userAgent: "Test",
      clientInformation: .init(
        os: "ios",
        osVersion: "18.3",
        deviceModel: "iPhone17,3",
        locale: "ja-jp",
        timeZoneOffsetMinutes: 540,
        installMethod: "manual_install",
        bundleId: "com.example.App",
        appVersion: "1.0",
        googleAppId: "1:1:ios:1",
        appInstanceId: "00000000000000000000000000000000"
      ),
      session: .init(
        firstOpenAfterInstall: true,
        firstOpenTime: 0,
        nonPersonalizedAds: false,
        sessionId: 0,
        sessionNumber: 1,
        lifetimeEngagement: 0,
        sessionEngagement: 0,
        userId: nil
      ),
      nextBundleIndex: { 1 }
    )
    let body = Data("payload".utf8)

    try await analytics.log(bodyData: body)

    let (request, sentBody) = try #require(await client.recorded)
    #expect(sentBody == Gzip.encode(body))
    #expect(request.headerFields[.contentEncoding] == "gzip")
    #expect(request.headerFields[.contentLength] == "\(sentBody.count)")
  }
}

struct LogEventTests {
  @Test
  func logEventUsesClientIdentifiers() async throws {
    let client = RecordingHTTPClient()
    let analytics = Analytics(
      httpClient: client,
      userAgent: "Test",
      clientInformation: ClientInformation(
        os: "ios",
        osVersion: "18.3",
        deviceModel: "iPhone17,3",
        locale: "ja-jp",
        timeZoneOffsetMinutes: 540,
        installMethod: "manual_install",
        bundleId: "com.example.App",
        appVersion: "1.0",
        googleAppId: "1:1:ios:1",
        appInstanceId: "0123456789ABCDEF0123456789ABCDEF",
        vendorDeviceId: "VENDOR-ID"
      ),
      session: Session(
        firstOpenAfterInstall: false,
        firstOpenTime: 0,
        nonPersonalizedAds: false,
        sessionId: 1,
        sessionNumber: 1,
        lifetimeEngagement: 0,
        sessionEngagement: 0
      ),
      nextBundleIndex: { 1 }
    )

    try await analytics.login(method: "Google")

    let (_, sentBody) = try #require(await client.recorded)
    // Single stored deflate block: 10-byte gzip header, 5-byte block header, 8-byte trailer.
    let body = String(decoding: sentBody.dropFirst(15).dropLast(8), as: UTF8.self)
    #expect(body.contains("0123456789ABCDEF0123456789ABCDEF"))
    #expect(body.contains("VENDOR-ID"))
    #expect(body.contains("login"))
    #expect(!body.contains("BC75E8783E8141ECB7A179248F24080C"))
  }
}

actor RecordingHTTPClient: HTTPClientProtocol {
  var recorded: (HTTPRequest, Data)?

  func execute(for request: HTTPRequest, from body: Data?) async throws -> (Data, HTTPResponse) {
    recorded = (request, body ?? Data())
    return (Data(), HTTPResponse(status: .noContent))
  }
}
