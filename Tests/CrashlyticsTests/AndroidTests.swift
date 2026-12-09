import Foundation
import HTTPClient
import HTTPTypes
import Testing

@testable import Crashlytics

typealias Execution = AndroidReport.Event.Application.Execution

let androidSession = AndroidReport.Session(
  identifier: "65A1B2C3D4E5F60718293A4B5C6D7E8F",
  startedAt: 1_700_000_000,
  endedAt: 1_700_000_010,
  crashed: true,
  app: AndroidReport.Application(
    identifier: "com.example.app",
    version: "7",
    displayVersion: "1.2",
    installationUuid: "b9d7d8682ef047b8a31eee4d8c57cd6e"
  ),
  user: AndroidReport.User(identifier: "user"),
  os: AndroidReport.OperatingSystem(version: "15", buildVersion: "REL"),
  device: AndroidReport.Device(
    arch: AndroidReport.Device.arm64,
    model: "Pixel 9",
    cores: 8,
    ram: 12_000_000_000,
    diskSpace: 128_000_000_000,
    manufacturer: "Google",
    modelClass: "tokay"
  ),
  events: [
    AndroidReport.Event(
      type: AndroidReport.Event.crash,
      timestamp: 1_700_000_009,
      app: AndroidReport.Event.Application(
        execution: Execution(
          threads: [
            Execution.Thread(
              name: "main",
              importance: 4,
              frames: [
                Execution.Frame(
                  symbol: "com.example.Main.run", file: "Main.kt", offset: 42, importance: 4)
              ]
            )
          ],
          exception: Execution.Exception(
            type: "java.lang.IllegalStateException",
            reason: "Something failed",
            frames: [
              Execution.Frame(
                symbol: "com.example.Main.run", file: "Main.kt", offset: 42, importance: 4)
            ],
            causedBy: Execution.Exception(type: "java.io.IOException", frames: [])
          ),
          binaries: [Execution.BinaryImage(name: "com.example.app", uuid: "abc123")]
        ),
        customAttributes: [AndroidReport.CustomAttribute(key: "screen", value: "home")]
      ),
      device: AndroidReport.Event.Device(batteryLevel: 0.5, ramUsed: 100),
      log: AndroidReport.Event.Log(
        [(Date(timeIntervalSince1970: 1_700_000_001.5), "hello\nworld")],
        since: Date(timeIntervalSince1970: 1_700_000_000)
      )
    )
  ]
)

func json(_ data: Data) throws -> [String: Any] {
  try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
}

struct AndroidReportTests {
  let client = AndroidClient(
    googleAppId: "1:1234567890:android:0123456789abcdef",
    sdkVersion: "20.0.0",
    httpClient: MockHTTPClient(status: .ok, body: Data())
  )

  @Test
  func defaultApiKeyIsCrashlyticsKey() {
    #expect(AndroidClient<MockHTTPClient>.defaultApiKey.count == 39)
    #expect(AndroidClient<MockHTTPClient>.defaultApiKey.hasPrefix("AIzaSy"))
    #expect(
      AndroidClient<MockHTTPClient>.defaultApiKey
        != CrashlyticsAppleClient<MockHTTPClient>.defaultApiKey
    )
  }

  @Test
  func reportMatchesOfficialJsonShape() throws {
    let report = client.makeReport(
      session: androidSession,
      installationUuid: "b9d7d8682ef047b8a31eee4d8c57cd6e",
      buildVersion: "7",
      displayVersion: "1.2",
      firebaseInstallationId: "fid"
    )
    let root = try json(try report.jsonData())
    #expect(root["sdkVersion"] as? String == "20.0.0")
    #expect(root["gmpAppId"] as? String == "1:1234567890:android:0123456789abcdef")
    #expect(root["platform"] as? Int == 4)
    #expect(root["installationUuid"] as? String == "b9d7d8682ef047b8a31eee4d8c57cd6e")
    #expect(root["firebaseInstallationId"] as? String == "fid")
    #expect(root["firebaseAuthenticationToken"] == nil)
    #expect(root["buildVersion"] as? String == "7")
    #expect(root["displayVersion"] as? String == "1.2")

    let session = try #require(root["session"] as? [String: Any])
    #expect(session["generator"] as? String == "Crashlytics Android SDK/20.0.0")
    #expect(session["generatorType"] as? Int == 3)
    #expect(
      session["identifier"] as? String
        == Data("65A1B2C3D4E5F60718293A4B5C6D7E8F".utf8).base64EncodedString())
    #expect(session["startedAt"] as? Int == 1_700_000_000)
    #expect(session["endedAt"] as? Int == 1_700_000_010)
    #expect(session["crashed"] as? Bool == true)
    #expect((session["user"] as? [String: String]) == ["identifier": "user"])
    let os = try #require(session["os"] as? [String: Any])
    #expect(os["platform"] as? Int == 3)
    #expect(os["jailbroken"] as? Bool == false)
    let device = try #require(session["device"] as? [String: Any])
    #expect(device["arch"] as? Int == 9)
    #expect(device["ram"] as? Int == 12_000_000_000)

    let event = try #require((session["events"] as? [[String: Any]])?.first)
    #expect(event["type"] as? String == "crash")
    #expect(event["timestamp"] as? Int == 1_700_000_009)
    let log = try #require(event["log"] as? [String: String])
    #expect(log["content"] == "1500 hello world\n")
    let app = try #require(event["app"] as? [String: Any])
    #expect(app["uiOrientation"] as? Int == 1)
    #expect(app["background"] == nil)
    #expect(
      (app["customAttributes"] as? [[String: String]]) == [["key": "screen", "value": "home"]])
    let execution = try #require(app["execution"] as? [String: Any])
    let signal = try #require(execution["signal"] as? [String: Any])
    #expect(signal["name"] as? String == "0")
    #expect(signal["code"] as? String == "0")
    #expect(signal["address"] as? Int == 0)
    let exception = try #require(execution["exception"] as? [String: Any])
    #expect(exception["type"] as? String == "java.lang.IllegalStateException")
    #expect(exception["overflowCount"] as? Int == 0)
    let cause = try #require(exception["causedBy"] as? [String: Any])
    #expect(cause["type"] as? String == "java.io.IOException")
    #expect(cause["reason"] == nil)
    let frame = try #require((exception["frames"] as? [[String: Any]])?.first)
    #expect(frame["symbol"] as? String == "com.example.Main.run")
    #expect(frame["offset"] as? Int == 42)
    #expect(frame["pc"] as? Int == 0)
    let binary = try #require((execution["binaries"] as? [[String: Any]])?.first)
    #expect(binary["name"] as? String == "com.example.app")
    #expect(binary["uuid"] as? String == Data("abc123".utf8).base64EncodedString())
  }

  @Test
  func explicitGeneratorIsKept() {
    var session = androidSession
    session.generator = "Custom/1"
    let report = client.makeReport(
      session: session, installationUuid: "id", buildVersion: "1", displayVersion: "1")
    #expect(report.session.generator == "Custom/1")
  }

  @Test
  func batchedLogRequestWrapsReportJson() throws {
    let report = client.makeReport(
      session: androidSession,
      installationUuid: "b9d7d8682ef047b8a31eee4d8c57cd6e",
      buildVersion: "7",
      displayVersion: "1.2"
    )
    let body = try AndroidClient<MockHTTPClient>.encodeBatchedLogRequest(
      report: report,
      clientInfo: AndroidClientInfo(sdkVersion: 35, model: "Pixel 9", locale: "ja", country: "JP"),
      eventTime: Date(timeIntervalSince1970: 1_700_000_000),
      requestTime: Date(timeIntervalSince1970: 1_700_000_001),
      uptime: 12.5,
      timeZoneOffsetSeconds: 32400
    )
    let root = try json(body)
    let request = try #require((root["logRequest"] as? [[String: Any]])?.first)
    #expect(request["logSourceName"] as? String == "FIREBASE_CRASHLYTICS_REPORT")
    #expect(request["logSource"] == nil)
    #expect(request["requestTimeMs"] as? Int == 1_700_000_001_000)
    #expect(request["requestUptimeMs"] as? Int == 12_500)
    #expect(request["qosTier"] as? String == "DEFAULT")
    let clientInfo = try #require(request["clientInfo"] as? [String: Any])
    #expect(clientInfo["clientType"] as? String == "ANDROID_FIREBASE")
    let android = try #require(clientInfo["androidClientInfo"] as? [String: Any])
    #expect(android["sdkVersion"] as? Int == 35)
    #expect(android["model"] as? String == "Pixel 9")
    #expect(android["hardware"] == nil)

    let event = try #require((request["logEvent"] as? [[String: Any]])?.first)
    #expect(event["eventTimeMs"] as? Int == 1_700_000_000_000)
    #expect(event["eventUptimeMs"] as? Int == 12_500)
    #expect(event["timezoneOffsetSeconds"] as? Int == 32400)
    #expect(event["sourceExtension"] == nil)
    let payload = try #require(event["sourceExtensionJsonProto3"] as? String)
    #expect(Data(payload.utf8) == (try report.jsonData()))
  }

  @Test
  func decodesLogResponse() throws {
    let response = try AndroidClient<MockHTTPClient>.decodeLogResponse(
      Data(#"{"nextRequestWaitMillis":"5000"}"#.utf8))
    #expect(response.nextRequestWaitMillis == 5000)
    #expect(
      try AndroidClient<MockHTTPClient>.decodeLogResponse(
        Data(#"{"nextRequestWaitMillis":3000}"#.utf8)
      ).nextRequestWaitMillis == 3000)
    #expect(
      try AndroidClient<MockHTTPClient>.decodeLogResponse(Data("{}".utf8)).nextRequestWaitMillis
        == nil)
    #expect(
      try AndroidClient<MockHTTPClient>.decodeLogResponse(Data()).nextRequestWaitMillis == nil)
  }

  @Test
  func uploadSendsJsonWithApiKey() async throws {
    let mock = MockHTTPClient(status: .ok, body: Data(#"{"nextRequestWaitMillis":"30000"}"#.utf8))
    let client = AndroidClient(apiKey: "KEY", googleAppId: "1:1:android:1", httpClient: mock)
    let report = client.makeReport(
      session: androidSession, installationUuid: "id", buildVersion: "7", displayVersion: "1.2")

    let response = try await client.upload(report, clientInfo: AndroidClientInfo())

    #expect(response.nextRequestWaitMillis == 30000)
    let (request, body) = try #require(mock.recorded)
    #expect(request.method == .post)
    #expect(
      request.url?.absoluteString
        == "https://crashlyticsreports-pa.googleapis.com/v1/firelog/legacy/batchlog")
    #expect(request.headerFields[.contentType] == "application/json")
    #expect(request.headerFields[HTTPField.Name("X-Goog-Api-Key")!] == "KEY")
    let root = try json(try #require(body))
    #expect((root["logRequest"] as? [Any])?.count == 1)
  }

  @Test
  func uploadThrowsOnErrorStatus() async throws {
    let mock = MockHTTPClient(status: .forbidden, body: Data("denied".utf8))
    let client = AndroidClient(apiKey: "KEY", googleAppId: "1:1:android:1", httpClient: mock)
    let report = client.makeReport(
      session: androidSession, installationUuid: "id", buildVersion: "7", displayVersion: "1.2")
    await #expect(throws: RequestError.self) {
      try await client.upload(report, clientInfo: AndroidClientInfo())
    }
  }
}
