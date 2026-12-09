import Foundation
import HTTPClient
import HTTPTypes

public typealias CrashlyticsAndroidClient = AndroidClient

/// Uploads Crashlytics reports in the Android format, the same way the official Android SDK does.
///
/// The report is JSON inside a JSON `BatchedLogRequest`, sent to the same endpoint as
/// ``AppleClient`` but with a different API key and log source. Like ``AppleClient``, this only
/// builds and sends reports; capturing crashes is left to the caller.
public struct AndroidClient<HTTPClient: HTTPClientProtocol>: Sendable, Hashable
where HTTPClient: Sendable & Hashable {
  /// API key sent as `X-Goog-Api-Key`. Defaults to ``AndroidClient/defaultApiKey``.
  public var apiKey: String
  /// `mobilesdk_app_id` in google-services.json
  public var googleAppId: String
  public var uploadUrl = URL(
    string: "https://crashlyticsreports-pa.googleapis.com/v1/firelog/legacy/batchlog")!
  /// Firebase Crashlytics Android SDK version this client reports as.
  public var sdkVersion: String
  public var httpClient: HTTPClient

  public init(
    apiKey: String = defaultApiKey,
    googleAppId: String,
    sdkVersion: String = "20.0.0",
    httpClient: HTTPClient
  ) {
    self.apiKey = apiKey
    self.googleAppId = googleAppId
    self.sdkVersion = sdkVersion
    self.httpClient = httpClient
  }
}

extension AndroidClient {
  /// The API key the official Android SDK uses for Crashlytics uploads.
  ///
  /// `CommonUtils.CRASHLYTICS_API_KEY`, stored the same way: two strings interleaved character by
  /// character.
  public static var defaultApiKey: String {
    let p1 = Array("AzSBpY4F0rHiHFdinTvM")
    let p2 = Array("IayrSTFL9eJ69YeSUO2")
    var key = ""
    for index in p1.indices {
      key.append(p1[index])
      if index < p2.count { key.append(p2[index]) }
    }
    return key
  }

  /// Crashlytics' transport name, sent as the log source name.
  static var logSourceName: String { "FIREBASE_CRASHLYTICS_REPORT" }

  /// Builds a report for this app.
  ///
  /// - Parameters:
  ///   - installationUuid: Crashlytics install ID: a random UUID, lowercase without dashes,
  ///     generated once per install and stored.
  ///   - firebaseInstallationId: FID from Firebase Installations.
  ///   - firebaseAuthenticationToken: Auth token from Firebase Installations.
  public func makeReport(
    session: AndroidReport.Session,
    installationUuid: String,
    buildVersion: String,
    displayVersion: String,
    firebaseInstallationId: String? = nil,
    firebaseAuthenticationToken: String? = nil
  ) -> AndroidReport {
    AndroidReport(
      sdkVersion: sdkVersion,
      gmpAppId: googleAppId,
      installationUuid: installationUuid,
      firebaseInstallationId: firebaseInstallationId,
      firebaseAuthenticationToken: firebaseAuthenticationToken,
      appQualitySessionId: session.appQualitySessionId,
      buildVersion: buildVersion,
      displayVersion: displayVersion,
      session: session
    )
  }

  /// Uploads a report.
  ///
  /// - Parameters:
  ///   - eventTime: When the report was created.
  ///   - timeZoneOffsetSeconds: The device time zone's offset from GMT, e.g. `32400` for UTC+9.
  public func upload(
    _ report: AndroidReport,
    clientInfo: AndroidClientInfo,
    eventTime: Date = .now,
    timeZoneOffsetSeconds: Int = TimeZone.current.secondsFromGMT()
  ) async throws -> UploadResponse {
    let body = try Self.encodeBatchedLogRequest(
      report: report,
      clientInfo: clientInfo,
      eventTime: eventTime,
      requestTime: .now,
      uptime: ProcessInfo.processInfo.systemUptime,
      timeZoneOffsetSeconds: timeZoneOffsetSeconds
    )
    let request = HTTPRequest(
      method: .post,
      url: uploadUrl,
      headerFields: [
        .contentType: "application/json",
        HTTPField.Name("X-Goog-Api-Key")!: apiKey,
      ]
    )
    let (data, response) = try await httpClient.execute(for: request, from: body)
    guard response.status.kind == .successful else {
      throw RequestError(status: response.status, body: data)
    }
    return try Self.decodeLogResponse(data)
  }

  static func encodeBatchedLogRequest(
    report: AndroidReport,
    clientInfo: AndroidClientInfo,
    eventTime: Date,
    requestTime: Date,
    uptime: TimeInterval,
    timeZoneOffsetSeconds: Int
  ) throws -> Data {
    let uptimeMs = Int64(max(0, uptime * 1000))
    let request = BatchedLogRequest(logRequest: [
      LogRequest(
        requestTimeMs: millis(requestTime),
        requestUptimeMs: uptimeMs,
        clientInfo: LogRequest.ClientInfo(
          clientType: "ANDROID_FIREBASE",
          androidClientInfo: clientInfo
        ),
        logSourceName: logSourceName,
        logEvent: [
          LogRequest.LogEvent(
            eventTimeMs: millis(eventTime),
            eventUptimeMs: uptimeMs,
            sourceExtensionJsonProto3: String(decoding: try report.jsonData(), as: UTF8.self),
            timezoneOffsetSeconds: Int64(timeZoneOffsetSeconds)
          )
        ],
        qosTier: "DEFAULT"
      )
    ])
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    return try encoder.encode(request)
  }

  static func decodeLogResponse(_ data: Data) throws -> UploadResponse {
    guard !data.isEmpty else { return UploadResponse() }
    let response = try JSONDecoder().decode(LogResponse.self, from: data)
    return UploadResponse(nextRequestWaitMillis: response.nextRequestWaitMillis)
  }

  private static func millis(_ date: Date) -> Int64 {
    Int64(max(0, date.timeIntervalSince1970 * 1000))
  }
}

/// `AndroidClientInfo` in Firebase's batched log protocol: describes the device that sends the
/// report. The official SDK fills it from `android.os.Build` and the default locale.
public struct AndroidClientInfo: Encodable, Sendable, Hashable {
  /// `Build.VERSION.SDK_INT`, e.g. `35`.
  public var sdkVersion: Int?
  /// `Build.MODEL`
  public var model: String?
  /// `Build.HARDWARE`
  public var hardware: String?
  /// `Build.DEVICE`
  public var device: String?
  /// `Build.PRODUCT`
  public var product: String?
  /// `Build.ID`
  public var osBuild: String?
  /// `Build.MANUFACTURER`
  public var manufacturer: String?
  /// `Build.FINGERPRINT`
  public var fingerprint: String?
  /// Language code, e.g. `"ja"`.
  public var locale: String?
  /// Country code, e.g. `"JP"`.
  public var country: String?
  public var mccMnc: String?
  /// The app's `versionCode`.
  public var applicationBuild: String?

  public init(
    sdkVersion: Int? = nil,
    model: String? = nil,
    hardware: String? = nil,
    device: String? = nil,
    product: String? = nil,
    osBuild: String? = nil,
    manufacturer: String? = nil,
    fingerprint: String? = nil,
    locale: String? = nil,
    country: String? = nil,
    mccMnc: String? = nil,
    applicationBuild: String? = nil
  ) {
    self.sdkVersion = sdkVersion
    self.model = model
    self.hardware = hardware
    self.device = device
    self.product = product
    self.osBuild = osBuild
    self.manufacturer = manufacturer
    self.fingerprint = fingerprint
    self.locale = locale
    self.country = country
    self.mccMnc = mccMnc
    self.applicationBuild = applicationBuild
  }
}

/// `BatchedLogRequest` as the official Android SDK writes it in JSON.
struct BatchedLogRequest: Encodable {
  var logRequest: [LogRequest]
}

struct LogRequest: Encodable {
  struct ClientInfo: Encodable {
    var clientType: String
    var androidClientInfo: AndroidClientInfo
  }

  struct LogEvent: Encodable {
    var eventTimeMs: Int64
    var eventUptimeMs: Int64
    var sourceExtensionJsonProto3: String
    var timezoneOffsetSeconds: Int64
  }

  var requestTimeMs: Int64
  var requestUptimeMs: Int64
  var clientInfo: ClientInfo
  var logSourceName: String
  var logEvent: [LogEvent]
  var qosTier: String
}

/// `LogResponse` as JSON.
struct LogResponse: Decodable {
  var nextRequestWaitMillis: Int64?

  private enum CodingKeys: String, CodingKey {
    case nextRequestWaitMillis
  }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    // proto3 JSON writes int64 as a string, but a number is accepted too.
    if let string = try? container.decodeIfPresent(String.self, forKey: .nextRequestWaitMillis) {
      guard let value = Int64(string) else {
        throw DecodingError.dataCorruptedError(
          forKey: .nextRequestWaitMillis, in: container,
          debugDescription: "Not an integer: \(string)")
      }
      nextRequestWaitMillis = value
    } else {
      nextRequestWaitMillis = try container.decodeIfPresent(
        Int64.self, forKey: .nextRequestWaitMillis)
    }
  }
}
