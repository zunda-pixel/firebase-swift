import Foundation
import HTTPClient
import HTTPTypes
import Testing

@testable import CrashlyticsWeb

final class MockHTTPClient: HTTPClientProtocol, Hashable, @unchecked Sendable {
  let status: HTTPResponse.Status
  let body: String
  private let lock = NSLock()
  private var _recorded: (HTTPRequest, Data?)?

  var recorded: (HTTPRequest, Data?)? { lock.withLock { _recorded } }

  init(status: HTTPResponse.Status = .ok, body: String = "{}") {
    self.status = status
    self.body = body
  }

  func execute(for request: HTTPRequest, from body: Data?) async throws -> (Data, HTTPResponse) {
    lock.withLock { _recorded = (request, body) }
    return (Data(self.body.utf8), HTTPResponse(status: status))
  }

  static func == (lhs: MockHTTPClient, rhs: MockHTTPClient) -> Bool { lhs === rhs }
  func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}

func makeClient(
  _ httpClient: MockHTTPClient = MockHTTPClient(),
  region: String = "global"
) -> CrashlyticsWebClient<MockHTTPClient> {
  CrashlyticsWebClient(
    apiKey: "API_KEY",
    projectId: "project-id",
    appId: "1:1:web:1",
    region: region,
    httpClient: httpClient
  )
}

let session = Session(
  id: "90a59e19-d6fb-4575-8b76-569f6847a2e3",
  appVersion: "1.2.3",
  installationId: "fid",
  customAttributes: ["tenant": "a"]
)

func json(_ data: Data?) throws -> [String: Any] {
  let data = try #require(data)
  return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
}

/// `[{"key": k, "value": {"stringValue": v}}]` → `[k: ["stringValue": v]]`
func attributes(_ list: Any?) throws -> [String: [String: Any]] {
  let list = try #require(list as? [[String: Any]])
  var attributes: [String: [String: Any]] = [:]
  for item in list {
    attributes[try #require(item["key"] as? String)] = try #require(item["value"] as? [String: Any])
  }
  return attributes
}

struct ExportTests {
  @Test
  func sendsOTLPJSONWithApiKey() async throws {
    let mock = MockHTTPClient()
    let client = makeClient(mock)
    let record = LogRecord.error(
      type: "TypeError",
      message: "x is undefined",
      stackTrace: "TypeError: x is undefined\n    at f (app.js:1:2)",
      attributes: ["screen": "home"],
      time: Date(timeIntervalSince1970: 1_700_000_000.123)
    )
    _ = try await client.export([record], session: session, appCheckToken: "APP_CHECK")

    let (request, body) = try #require(mock.recorded)
    #expect(request.method == .post)
    #expect(request.url == URL(string: "https://clienttelemetry.googleapis.com/v1/logs"))
    #expect(request.headerFields[.contentType] == "application/json")
    #expect(request.headerFields[HTTPField.Name("X-Goog-Api-Key")!] == "API_KEY")
    #expect(request.headerFields[HTTPField.Name("X-Firebase-AppCheck")!] == "APP_CHECK")

    let resourceLogs = try #require(try json(body)["resourceLogs"] as? [[String: Any]])
    #expect(resourceLogs.count == 1)
    let resource = try #require(resourceLogs[0]["resource"] as? [String: Any])
    let resourceAttributes = try attributes(resource["attributes"])
    #expect(
      resourceAttributes["service.name"]?["stringValue"] as? String == "firebase_telemetry_service")
    #expect(resourceAttributes["gcp.project_id"]?["stringValue"] as? String == "project-id")
    #expect(resourceAttributes["gcp.firebase.app_id"]?["stringValue"] as? String == "1:1:web:1")
    #expect(resourceAttributes["cloud.region"] == nil)

    let scopeLogs = try #require(resourceLogs[0]["scopeLogs"] as? [[String: Any]])
    let scope = try #require(scopeLogs[0]["scope"] as? [String: Any])
    #expect(scope["name"] as? String == "error-logger")
    let logRecords = try #require(scopeLogs[0]["logRecords"] as? [[String: Any]])
    let logRecord = logRecords[0]
    #expect(logRecord["timeUnixNano"] as? String == "1700000000123000000")
    #expect(logRecord["observedTimeUnixNano"] as? String == "1700000000123000000")
    #expect(logRecord["severityNumber"] as? Int == 17)
    #expect((logRecord["body"] as? [String: Any])?["stringValue"] as? String == "x is undefined")

    let recordAttributes = try attributes(logRecord["attributes"])
    #expect(recordAttributes["exception.type"]?["stringValue"] as? String == "TypeError")
    #expect(recordAttributes["exception.message"]?["stringValue"] as? String == "x is undefined")
    #expect(
      recordAttributes["exception.stacktrace"]?["stringValue"] as? String
        == "TypeError: x is undefined\n    at f (app.js:1:2)")
    #expect(recordAttributes["screen"]?["stringValue"] as? String == "home")
    #expect(recordAttributes["tenant"]?["stringValue"] as? String == "a")
    #expect(recordAttributes["app.build_id"]?["stringValue"] as? String == "1.2.3")
    #expect(
      recordAttributes["session.id"]?["stringValue"] as? String
        == "90a59e19-d6fb-4575-8b76-569f6847a2e3")
    #expect(recordAttributes["session.sampling.rate"]?["intValue"] as? Int == 1)
    #expect(recordAttributes["session.sampling.forced"] == nil)
    #expect(recordAttributes["app.installation.id"]?["stringValue"] as? String == "fid")
  }

  @Test
  func omitsAppCheckHeaderWithoutToken() async throws {
    let mock = MockHTTPClient()
    _ = try await makeClient(mock).export([.log("hello")], session: session)
    let (request, _) = try #require(mock.recorded)
    #expect(request.headerFields[HTTPField.Name("X-Firebase-AppCheck")!] == nil)
  }

  @Test
  func groupsRecordsByLogger() throws {
    let data = try makeClient().encodeLogsRequest(
      [.log("a"), .error("b"), .log("c"), .sessionCreated()],
      session: session
    )
    let resourceLogs = try #require(try json(data)["resourceLogs"] as? [[String: Any]])
    let scopeLogs = try #require(resourceLogs[0]["scopeLogs"] as? [[String: Any]])
    let names = scopeLogs.map { ($0["scope"] as? [String: Any])?["name"] as? String }
    #expect(names == ["custom-logger", "error-logger", "session-logger"])
    let counts = scopeLogs.map { ($0["logRecords"] as? [Any])?.count }
    #expect(counts == [2, 1, 1])
    let session = try #require((scopeLogs[2]["logRecords"] as? [[String: Any]])?.first)
    #expect(session["severityNumber"] as? Int == 5)
    #expect((session["body"] as? [String: Any])?["stringValue"] as? String == "Session created")
  }

  @Test
  func regionalEndpoint() async throws {
    let mock = MockHTTPClient()
    let client = makeClient(mock, region: "europe-west1")
    _ = try await client.export([.log("hello")], session: session)
    let (request, body) = try #require(mock.recorded)
    #expect(
      request.url == URL(string: "https://clienttelemetry.europe-west1.rep.googleapis.com/v1/logs"))
    let resourceLogs = try #require(try json(body)["resourceLogs"] as? [[String: Any]])
    let resource = try #require(resourceLogs[0]["resource"] as? [String: Any])
    #expect(
      try attributes(resource["attributes"])["cloud.region"]?["stringValue"] as? String
        == "europe-west1")
  }

  @Test
  func throwsOnFailure() async throws {
    let mock = MockHTTPClient(status: .tooManyRequests, body: "")
    await #expect {
      _ = try await makeClient(mock).export([.log("hello")], session: session)
    } throws: { error in
      (error as? RequestError)?.isRetryable == true
    }
  }

  @Test
  func decodesPartialSuccess() throws {
    let response = try Client<MockHTTPClient>.decodeExportResponse(
      Data(#"{"partialSuccess":{"rejectedLogRecords":"2","errorMessage":"bad"}}"#.utf8))
    #expect(response == ExportResponse(rejectedLogRecords: 2, errorMessage: "bad"))
    #expect(
      try Client<MockHTTPClient>.decodeExportResponse(Data("{}".utf8))
        == ExportResponse(rejectedLogRecords: 0))
    #expect(
      try Client<MockHTTPClient>.decodeExportResponse(Data())
        == ExportResponse(rejectedLogRecords: 0))
  }
}

struct LogRecordTests {
  @Test
  func errorWithoutStackTrace() {
    let record = LogRecord.error(type: "Error", message: "m")
    #expect(record.attributes["exception.stacktrace"] == "No stack trace available")
    #expect(record.loggerName == "error-logger")
  }

  @Test
  func stringError() {
    let record = LogRecord.error("failed")
    #expect(record.body == "failed")
    #expect(record.severity == .error)
    #expect(record.attributes.isEmpty)
  }

  struct SampleError: Error, CustomStringConvertible {
    var description: String { "sample failed" }
  }

  @Test
  func swiftError() {
    let record = LogRecord.error(SampleError())
    #expect(record.attributes["exception.type"] == "SampleError")
    #expect(record.attributes["exception.message"] == "sample failed")
    #expect(record.body == "sample failed")
  }

  @Test
  func log() {
    let record = LogRecord.log("hello", attributes: ["n": 1])
    #expect(record.loggerName == "custom-logger")
    #expect(record.severity == .info)
    #expect(record.attributes == ["n": 1])
  }
}

struct SessionTests {
  @Test
  func recordAttributesWinOverSessionAttributes() {
    let record = LogRecord.log("x", attributes: ["session.id": "own", "tenant": "b"])
    let attributes = session.attributes(for: record)
    #expect(attributes["session.id"] == "own")
    #expect(attributes["tenant"] == "b")
  }

  @Test
  func samplingAttributes() {
    var session = session
    session.samplingRate = 0.25
    session.isSamplingForced = true
    session.installationId = nil
    let attributes = session.attributes(for: .log("x"))
    #expect(attributes["session.sampling.rate"] == .double(0.25))
    #expect(attributes["session.sampling.forced"] == true)
    #expect(attributes["app.installation.id"] == nil)
  }

  @Test
  func defaultIdIsLowercaseUUID() {
    let id = Session().id
    #expect(UUID(uuidString: id) != nil)
    #expect(id == id.lowercased())
  }

  /// Buckets from the official SDK's tests.
  @Test(arguments: [("test-session-3", 1184), ("test-session-1", 6018), ("sëssion-ü", 8828)])
  func bucket(sessionId: String, bucket: Int) {
    #expect(Int(MurmurHash3.hash(sessionId) % Session.samplingBuckets) == bucket)
    let session = Session(id: sessionId)
    #expect(session.isSampled(at: Double(bucket + 1) / 10_000))
    #expect(!session.isSampled(at: Double(bucket) / 10_000))
  }

  @Test
  func sampledAtFullRateOnly() {
    let session = Session(id: "test-session-1")
    #expect(session.isSampled(at: 1))
    #expect(!session.isSampled(at: 0))
  }
}

struct MurmurHash3Tests {
  /// The server's hashes, from the official SDK's tests.
  @Test(
    arguments: [
      ("", 0x0000_0000),
      ("k", 0xcfbd_a5d1),
      ("hell", 0xa167_dbf3),
      ("hello", 0x248b_fa47),
      ("http://www.google.com/", 0x3d41_b97c),
      ("The quick brown fox jumps over the lazy dog", 0x2e4f_f723),
      ("ABCDefGHI\u{0799}", 0xb5a4_be05),
      ("毎月１日,毎週月曜日", 0xfc5b_a834),
      ("surrogate pair: \u{1F4B0}", 0x8a5c_3699),
      ("00000000-0000-0000-0000-000000000000", 0x16a8_edd4),
      ("ffffffff-ffff-4fff-bfff-ffffffffffff", 0x6fc8_878c),
      ("90a59e19-d6fb-4575-8b76-569f6847a2e3", 0x1f0b_c3f4),
      ("\u{0000}", 0x514e_28b7),
      ("\u{07ff}", 0x8ca7_f27d),
      ("\u{ffff}", 0x3f4a_ff5c),
      ("\u{10ffff}", 0x2bc5_06da),
      ("\u{fffd}", 0xb69c_a6c1),
    ] as [(String, UInt32)]
  )
  func matchesServer(input: String, hash: UInt32) {
    #expect(MurmurHash3.hash(input) == hash)
  }
}

struct ClientConfigTests {
  @Test
  func fetchesClientConfig() async throws {
    let mock = MockHTTPClient(
      body: #"{"enablementState":"TELEMETRY_ENABLEMENT_STATE_ENABLED","samplingRate":0.5}"#)
    let config = try await makeClient(mock).fetchClientConfig()
    #expect(config == ClientConfig(isEnabled: true, samplingRate: 0.5))
    let (request, _) = try #require(mock.recorded)
    #expect(request.method == .get)
    #expect(
      request.url
        == URL(
          string:
            "https://firebasetelemetry.googleapis.com/v1alpha/projects/project-id/locations/global/apps/1:1:web:1/clientConfig"
        ))
  }

  @Test
  func regionalUrl() {
    #expect(
      makeClient(region: "europe-west1").clientConfigUrl.absoluteString
        == "https://firebasetelemetry.europe-west1.rep.googleapis.com/v1alpha/projects/project-id/locations/europe-west1/apps/1:1:web:1/clientConfig"
    )
  }

  @Test
  func disabled() throws {
    let config = try Client<MockHTTPClient>.decodeClientConfig(
      Data(#"{"enablementState":"TELEMETRY_ENABLEMENT_STATE_DISABLED","samplingRate":1}"#.utf8))
    #expect(config == ClientConfig(isEnabled: false, samplingRate: 0))
  }

  @Test(arguments: [#"{}"#, #"{"samplingRate":2}"#, #"{"samplingRate":"x"}"#])
  func invalidRateCollectsEverything(body: String) throws {
    #expect(try Client<MockHTTPClient>.decodeClientConfig(Data(body.utf8)) == ClientConfig())
  }

  @Test
  func rateAsString() throws {
    let config = try Client<MockHTTPClient>.decodeClientConfig(
      Data(#"{"samplingRate":"0.1"}"#.utf8))
    #expect(config.samplingRate == 0.1)
  }
}
