import Foundation
import ProtobufKit
import Synchronization
import Testing

@testable import Analytics

struct LogEventPayloadTests {
  /// The backend drops a bundle whose index was already used.
  @Test
  func everyBundleHasItsOwnIndex() async throws {
    let client = RecordingHTTPClient()
    let index = Atomic<UInt>(7)
    let analytics = analytics(client) { index.add(1, ordering: .relaxed).newValue }

    try await analytics.appOpen()
    #expect(try await payload(client).bundleSequentialIndex == 8)
    try await analytics.appOpen()
    #expect(try await payload(client).bundleSequentialIndex == 9)
  }

  /// The backend holds back events of an app instance until it receives `_f`.
  @Test
  func firstOpenIsAnAutomaticEvent() async throws {
    let client = RecordingHTTPClient()
    try await analytics(client).firstOpen()

    let event = try #require(try await payload(client).events?.first)
    #expect(event.eventName == "_f")
    #expect(event.parameters == ["_o": "auto", "_c": .uint(1)])
  }

  /// Reports read the screen from `_sn` and `_sc`. `screen_name` is only a custom parameter there.
  @Test
  func screenViewUsesTheReservedParameters() async throws {
    let client = RecordingHTTPClient()
    try await analytics(client).screenView(name: "Home", className: "HomeView")

    let event = try #require(try await payload(client).events?.first)
    #expect(event.eventName == "_vs")
    #expect(event.parameters == ["_o": "app", "_sn": "Home", "_sc": "HomeView"])
  }

  @Test
  func debugModeMarksEvents() async throws {
    let client = RecordingHTTPClient()
    var analytics = analytics(client)
    analytics.isDebugModeEnabled = true
    try await analytics.login(method: "Google")

    let event = try #require(try await payload(client).events?.first)
    #expect(
      event.parameters == ["_o": "app", "_dbg": .uint(1), "_r": .uint(1), "method": "Google"])
  }

  private func analytics(
    _ client: RecordingHTTPClient,
    nextBundleIndex: @escaping @Sendable () -> UInt = { 1 }
  ) -> Analytics<RecordingHTTPClient> {
    Analytics(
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
        appInstanceId: "0123456789ABCDEF0123456789ABCDEF"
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
      nextBundleIndex: nextBundleIndex
    )
  }

  private func payload(_ client: RecordingHTTPClient) async throws -> Payload {
    let (_, body) = try #require(await client.recorded)
    // Single stored deflate block: 10-byte gzip header, 5-byte block header, 8-byte trailer.
    var decoder = ProtobufDecoder(Data(body.dropFirst(15).dropLast(8)))
    return try NestedValue<Payload>(from: &decoder).value
  }
}
