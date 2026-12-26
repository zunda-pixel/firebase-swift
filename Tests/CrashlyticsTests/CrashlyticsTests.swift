import Foundation
import HTTPClient
import HTTPTypes
import ProtobufKit
import Testing

@testable import Crashlytics

let metadata = Metadata(
  sessionId: "0123456789abcdef0123456789abcdef",
  startedAt: Date(timeIntervalSince1970: 1_700_000_000),
  platform: .iOS,
  model: "iPhone17,3",
  osBuildVersion: "22D63",
  osDisplayVersion: "18.3",
  locale: "ja_JP",
  bundleId: "com.example.App",
  buildVersion: "7",
  displayVersion: "1.2",
  executable: BinaryImage(
    path: "/private/var/containers/Bundle/Application/X/App.app/App",
    uuid: "AFD4B090-5895-3315-9FA2-B371A2787A2B",
    base: 0x1_0000_0000,
    size: 0x10_0000,
    architecture: "arm64"
  )
)

func lines(_ file: AppleReport.File) throws -> [[String: Any]] {
  try String(decoding: file.contents, as: UTF8.self)
    .split(separator: "\n")
    .map { try #require(JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any]) }
}

struct ClsRecordTests {
  @Test
  func hexEncodesUTF8() {
    #expect(ClsRecord.hex("A log") == "41206c6f67")
    #expect(ClsRecord.hex("あ") == "e38182")
  }

  @Test
  func metadataHasIdentityHostAndApplicationInOrder() throws {
    let file = try metadata.file(
      sdkVersion: "12.0.0", installId: "B9D7D868-2EF0-47B8-A31E-EE4D8C57CD6E")
    #expect(file.filename == "metadata.clsrecord")
    let sections = try lines(file)
    #expect(sections.map { $0.keys.first } == ["identity", "host", "application", "executable"])
    let identity = try #require(sections[0]["identity"] as? [String: Any])
    #expect(identity["generator"] as? String == "Crashlytics iOS SDK/12.0.0")
    #expect(identity["session_id"] as? String == "0123456789abcdef0123456789abcdef")
    #expect(identity["started_at"] as? Int == 1_700_000_000)
    #expect(identity["install_id"] as? String == "B9D7D868-2EF0-47B8-A31E-EE4D8C57CD6E")
    #expect(identity["app_quality_session_id"] == nil)
    let host = try #require(sections[1]["host"] as? [String: Any])
    #expect(host["platform"] as? String == "ios")
    let application = try #require(sections[2]["application"] as? [String: Any])
    #expect(application["build_version"] as? String == "7")
    #expect(application["display_version"] as? String == "1.2")
    let executable = try #require(sections[3]["executable"] as? [String: Any])
    #expect(executable["uuid"] as? String == "afd4b090589533159fa2b371a2787a2b")
    #expect(executable["architecture"] as? String == "arm64")
    #expect(executable["path"] == nil)
  }

  @Test
  func customExceptionHexEncodesText() throws {
    let content = ReportContent(
      metadata: metadata,
      event: .customException(
        CustomException(
          name: "MyError",
          reason: "Something failed",
          time: Date(timeIntervalSince1970: 1_700_000_001),
          frames: [StackFrame(symbol: "f()", file: "a.swift", line: 3)]
        )
      )
    )
    let file = try #require(
      try content.files(sdkVersion: "12.0.0", installId: "B9D7D868-2EF0-47B8-A31E-EE4D8C57CD6E")
        .first {
          $0.filename == "custom_exception_a.clsrecord"
        })
    let exception = try #require(try lines(file)[0]["exception"] as? [String: Any])
    #expect(exception["type"] as? String == "custom")
    #expect(exception["name"] as? String == ClsRecord.hex("MyError"))
    #expect(exception["reason"] as? String == ClsRecord.hex("Something failed"))
    #expect(exception["time"] as? Int == 1_700_000_001)
    let frame = try #require((exception["frames"] as? [[String: Any]])?.first)
    #expect(frame["symbol"] as? String == ClsRecord.hex("f()"))
    #expect(frame["file"] as? String == ClsRecord.hex("a.swift"))
    #expect(frame["line"] as? Int == 3)
    #expect(frame["pc"] as? Int == 0)
  }

  /// The backend drops reports without `binary_images.clsrecord`.
  @Test
  func executableIsListedWhenImagesAreMissing() throws {
    let event = ReportContent.Event.error(NonFatalError(domain: "D", code: 1))
    let other = BinaryImage(path: "/other", uuid: UUID().uuidString, base: 1, size: 1)
    let cases: [([BinaryImage], [String])] = [
      ([], [metadata.executable.path]),
      ([other], [metadata.executable.path, other.path]),
      ([other, metadata.executable], [other.path, metadata.executable.path]),
    ]
    for (images, expected) in cases {
      let content = ReportContent(metadata: metadata, event: event, binaryImages: images)
      let file = try #require(
        try content.files(sdkVersion: "12.0.0", installId: "UUID")
          .first { $0.filename == "binary_images.clsrecord" })
      let paths = try lines(file).map { ($0["load"] as? [String: Any])?["path"] as? String }
      #expect(paths == expected)
    }
  }

  @Test
  func filesAreSortedAndIncludeContext() throws {
    let content = ReportContent(
      metadata: metadata,
      event: .error(NonFatalError(domain: "Domain", code: -1, stacktrace: [1, 2])),
      binaryImages: [
        BinaryImage(
          path: "/App", uuid: "AFD4B090-5895-3315-9FA2-B371A2787A2B", base: 4096, size: 8192)
      ],
      logs: [LogMessage("hello", time: Date(timeIntervalSince1970: 1))],
      customKeys: ["key": "value"],
      userId: "user"
    )
    let files = try content.files(
      sdkVersion: "12.0.0", installId: "B9D7D868-2EF0-47B8-A31E-EE4D8C57CD6E")
    #expect(
      files.map(\.filename) == [
        "binary_images.clsrecord",
        "errors_a.clsrecord",
        "internal_incremental_kv.clsrecord",
        "log_a.clsrecord",
        "metadata.clsrecord",
        "user_incremental_kv.clsrecord",
      ])

    let image = try #require(try lines(files[0])[0]["load"] as? [String: Any])
    #expect(image["uuid"] as? String == "afd4b090589533159fa2b371a2787a2b")
    #expect(image["base"] as? Int == 4096)

    let error = try #require(try lines(files[1])[0]["error"] as? [String: Any])
    #expect(error["code"] as? Int == -1)
    #expect(error["stacktrace"] as? [Int] == [1, 2])

    let userId = try #require(try lines(files[2])[0]["kv"] as? [String: String])
    #expect(
      userId == ["key": ClsRecord.hex("com.crashlytics.user-id"), "value": ClsRecord.hex("user")])

    let log = try #require(try lines(files[3])[0]["log"] as? [String: Any])
    #expect(log["msg"] as? String == ClsRecord.hex("hello"))
    #expect(log["time"] as? Int == 1000)
  }

  @Test
  func signalCrashHasCrashedThread() throws {
    let crash = SignalCrash(
      number: 6,
      address: 10,
      name: "SIGABRT",
      codeName: "ABORT",
      time: Date(timeIntervalSince1970: 5),
      threads: [
        CrashThread(stacktrace: [10, 20], registers: ["pc": 10], crashed: true),
        CrashThread(stacktrace: [30]),
      ]
    )
    let sections = try lines(try crash.file())
    #expect(
      sections.map { $0.keys.first } == [
        "signal", "threads", "runtime", "dispatch_queue_names", "thread_names",
      ])
    let signal = try #require(sections[0]["signal"] as? [String: Any])
    #expect(signal["name"] as? String == "SIGABRT")
    #expect(signal["time"] as? Int == 5)
    let threads = try #require(sections[1]["threads"] as? [[String: Any]])
    #expect(threads[0]["crashed"] as? Bool == true)
    #expect(threads[0]["stacktrace"] as? [Int] == [10, 20])
    #expect(threads[1]["crashed"] == nil)
    let runtime = try #require(sections[2]["runtime"] as? [String: Any])
    #expect(runtime["objc_selector"] as? String == "")
    #expect(sections[4]["thread_names"] as? [String] == ["", ""])
  }
}

struct ProtobufTests {
  let client = CrashlyticsAppleClient(
    apiKey: "KEY",
    googleAppId: "1:1:ios:1",
    httpClient: MockHTTPClient(status: .ok, body: Data())
  )

  @Test
  func reportFieldNumbers() throws {
    let report = try client.makeReport(
      ReportContent(metadata: metadata, event: .error(NonFatalError(domain: "D", code: 1))),
      installationUUID: "UUID",
      firebaseInstallationId: "FID",
      firebaseAuthenticationToken: "TOKEN"
    )
    var decoder = ProtobufDecoder(try ProtobufEncoder.encoding(report))
    var strings: [UInt: String] = [:]
    var platform: UInt?
    var fileNames: [String] = []
    while let field = try decoder.nextField() {
      switch field.tag {
      case 4: platform = try decoder.uintField(field)
      case 10:
        var payload = ProtobufDecoder(try decoder.dataField(field))
        while let fileField = try payload.nextField() {
          var file = ProtobufDecoder(try payload.dataField(fileField))
          while let f = try file.nextField() {
            if f.tag == 1 {
              fileNames.append(try file.stringField(f))
            } else {
              try file.skipField(f)
            }
          }
        }
      default: strings[field.tag] = try decoder.stringField(field)
      }
    }
    #expect(strings[1] == "12.0.0")
    #expect(strings[3] == "1:1:ios:1")
    #expect(platform == 1)
    #expect(strings[5] == "UUID")
    #expect(strings[6] == "7")
    #expect(strings[7] == "1.2")
    #expect(strings[16] == "FID")
    #expect(strings[19] == "TOKEN")
    #expect(fileNames == ["binary_images.clsrecord", "errors_a.clsrecord", "metadata.clsrecord"])
  }

  @Test
  func batchedLogRequestUsesCrashlyticsLogSource() throws {
    let report = try client.makeReport(
      ReportContent(metadata: metadata, event: .error(NonFatalError(domain: "D", code: 1))),
      installationUUID: "UUID"
    )
    let data = try CrashlyticsAppleClient<MockHTTPClient>.encodeBatchedLogRequest(
      report: report,
      clientInfo: AppleClientInfo(
        osMajorVersion: "18", osFullVersion: "18.3", applicationBuild: "7", country: "JP",
        model: "iPhone17,3", languageCode: "ja", applicationBundleId: "com.example.App"),
      eventTime: Date(timeIntervalSince1970: 2),
      requestTime: Date(timeIntervalSince1970: 3),
      timeZoneOffsetSeconds: 32400
    )
    var batch = ProtobufDecoder(data)
    let logRequestField = try #require(try batch.nextField())
    #expect(logRequestField.tag == 1)
    var logRequest = ProtobufDecoder(try batch.dataField(logRequestField))
    var logSource: UInt?
    var requestTime: UInt?
    var eventTime: UInt?
    var timeZone: Int?
    var extensionData: Data?
    var clientType: UInt?
    while let field = try logRequest.nextField() {
      switch field.tag {
      case 1:
        var clientInfo = ProtobufDecoder(try logRequest.dataField(field))
        while let f = try clientInfo.nextField() {
          if f.tag == 1 {
            clientType = try clientInfo.uintField(f)
          } else {
            try clientInfo.skipField(f)
          }
        }
      case 2: logSource = try logRequest.uintField(field)
      case 3:
        var event = ProtobufDecoder(try logRequest.dataField(field))
        while let f = try event.nextField() {
          switch f.tag {
          case 1: eventTime = try event.uintField(f)
          case 6: extensionData = try event.dataField(f)
          case 15: timeZone = try event.intField(f)
          default: try event.skipField(f)
          }
        }
      case 4: requestTime = try logRequest.uintField(field)
      default: try logRequest.skipField(field)
      }
    }
    #expect(clientType == 15)
    #expect(logSource == 1206)
    #expect(eventTime == 2000)
    #expect(requestTime == 3000)
    #expect(timeZone == 32400)
    #expect(extensionData == (try ProtobufEncoder.encoding(report)))
  }
}

struct ApiKeyTests {
  @Test
  func defaultApiKeyIsAGoogleApiKey() {
    let key = CrashlyticsAppleClient<MockHTTPClient>.defaultApiKey
    #expect(key.count == 39)
    #expect(key.hasPrefix("AIza"))
  }

  @Test
  func clientUsesDefaultApiKey() {
    let client = CrashlyticsAppleClient(
      googleAppId: "1:1:ios:1", httpClient: MockHTTPClient(status: .ok, body: Data()))
    #expect(client.apiKey == CrashlyticsAppleClient<MockHTTPClient>.defaultApiKey)
  }
}

struct UploadTests {
  func report() throws -> AppleReport {
    try CrashlyticsAppleClient(
      apiKey: "KEY", googleAppId: "1:1:ios:1", httpClient: MockHTTPClient(status: .ok, body: Data())
    )
    .makeReport(
      ReportContent(metadata: metadata, event: .error(NonFatalError(domain: "D", code: 1))),
      installationUUID: "UUID"
    )
  }

  let clientInfo = AppleClientInfo(
    osMajorVersion: "18", osFullVersion: "18.3", applicationBuild: "7", model: "iPhone17,3",
    languageCode: "ja", applicationBundleId: "com.example.App")

  @Test
  func uploadSendsProtobufWithApiKey() async throws {
    // LogResponse.next_request_wait_millis = 30000
    let mock = MockHTTPClient(status: .ok, body: Data([0x08, 0xb0, 0xea, 0x01]))
    let client = CrashlyticsAppleClient(apiKey: "KEY", googleAppId: "1:1:ios:1", httpClient: mock)

    let response = try await client.upload(try report(), clientInfo: clientInfo)

    #expect(response.nextRequestWaitMillis == 30000)
    let (request, body) = try #require(mock.recorded)
    #expect(request.method == .post)
    #expect(
      request.url?.absoluteString
        == "https://crashlyticsreports-pa.googleapis.com/v1/firelog/legacy/batchlog")
    #expect(request.headerFields[.contentType] == "application/x-protobuf")
    #expect(request.headerFields[HTTPField.Name("X-Goog-Api-Key")!] == "KEY")
    #expect(body?.isEmpty == false)
  }

  @Test
  func uploadThrowsOnErrorStatus() async throws {
    let mock = MockHTTPClient(status: .forbidden, body: Data("denied".utf8))
    let client = CrashlyticsAppleClient(apiKey: "KEY", googleAppId: "1:1:ios:1", httpClient: mock)

    await #expect(throws: RequestError(status: .forbidden, body: Data("denied".utf8))) {
      try await client.upload(try report(), clientInfo: clientInfo)
    }
  }
}

final class MockHTTPClient: HTTPClientProtocol, Hashable, @unchecked Sendable {
  let status: HTTPResponse.Status
  let body: Data
  private let lock = NSLock()
  private var _recorded: (HTTPRequest, Data?)?

  var recorded: (HTTPRequest, Data?)? { lock.withLock { _recorded } }

  init(status: HTTPResponse.Status, body: Data) {
    self.status = status
    self.body = body
  }

  func execute(for request: HTTPRequest, from body: Data?) async throws -> (Data, HTTPResponse) {
    lock.withLock { _recorded = (request, body) }
    return (self.body, HTTPResponse(status: status))
  }

  static func == (lhs: MockHTTPClient, rhs: MockHTTPClient) -> Bool { lhs === rhs }
  func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}

struct PlatformTests {
  @Test
  func stringLiteralMapsToProtoValue() {
    let platform: Platform = "ios"
    #expect(platform == .iOS)
    #expect(Platform.iOS.protoValue == 1)
    #expect(Platform.tvOS.protoValue == 2)
    #expect(Platform.macOS.protoValue == 5)
    #expect(Platform(rawValue: "watchos").protoValue == 0)
  }

  @Test(arguments: [(Platform.iOS, 4), (Platform.macOS, 13)])
  func clientInfoMessageFollowsReportPlatform(platform: Platform, expectedTag: Int) throws {
    var macMetadata = metadata
    macMetadata.platform = platform
    let report = try CrashlyticsAppleClient(
      googleAppId: "1:1:ios:1", httpClient: MockHTTPClient(status: .ok, body: Data())
    )
    .makeReport(
      ReportContent(metadata: macMetadata, event: .error(NonFatalError(domain: "D", code: 1))),
      installationUUID: "UUID"
    )
    let data = try CrashlyticsAppleClient<MockHTTPClient>.encodeBatchedLogRequest(
      report: report,
      clientInfo: AppleClientInfo(
        osMajorVersion: "15", osFullVersion: "15.1", applicationBuild: "7", model: "Mac15,3",
        languageCode: "ja", applicationBundleId: "com.example.App"),
      eventTime: .now,
      requestTime: .now,
      timeZoneOffsetSeconds: 0
    )
    var batch = ProtobufDecoder(data)
    let logRequestField = try #require(try batch.nextField())
    var logRequest = ProtobufDecoder(try batch.dataField(logRequestField))
    let clientInfoField = try #require(try logRequest.nextField())
    #expect(clientInfoField.tag == 1)
    var clientInfo = ProtobufDecoder(try logRequest.dataField(clientInfoField))
    var tags: [Int] = []
    while let field = try clientInfo.nextField() {
      tags.append(Int(field.tag))
      try clientInfo.skipField(field)
    }
    #expect(tags == [1, expectedTag])
  }
}
