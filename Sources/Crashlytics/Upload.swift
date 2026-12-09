import Foundation
import HTTPTypes
import ProtobufKit

/// `gdt_cct.ClientInfo`: describes the device that sends the report.
///
/// macOS reports carry only the OS versions, the build and the bundle ID, like the official SDK.
public struct AppleClientInfo: Sendable, Hashable {
  public var osMajorVersion: String
  public var osFullVersion: String
  public var applicationBuild: String
  public var country: String?
  /// e.g. `"iPhone17,3"`
  public var model: String
  public var languageCode: String
  public var applicationBundleId: String

  public init(
    osMajorVersion: String,
    osFullVersion: String,
    applicationBuild: String,
    country: String? = nil,
    model: String,
    languageCode: String,
    applicationBundleId: String
  ) {
    self.osMajorVersion = osMajorVersion
    self.osFullVersion = osFullVersion
    self.applicationBuild = applicationBuild
    self.country = country
    self.model = model
    self.languageCode = languageCode
    self.applicationBundleId = applicationBundleId
  }
}

/// `gdt_cct.LogResponse`
public struct UploadResponse: Sendable, Hashable {
  /// How long the server asks to wait before the next upload, if it says so.
  public var nextRequestWaitMillis: Int64?
}

extension AppleClient {
  /// Crashlytics' log source in Firebase's batched log protocol.
  static var logSource: UInt { 1206 }

  /// Uploads a report.
  ///
  /// - Parameters:
  ///   - eventTime: When the report was created.
  ///   - timeZoneOffsetSeconds: The device time zone's offset from GMT, e.g. `32400` for UTC+9.
  public func upload(
    _ report: AppleReport,
    clientInfo: AppleClientInfo,
    eventTime: Date = .now,
    timeZoneOffsetSeconds: Int = TimeZone.current.secondsFromGMT()
  ) async throws -> UploadResponse {
    let body = try Self.encodeBatchedLogRequest(
      report: report,
      clientInfo: clientInfo,
      eventTime: eventTime,
      requestTime: .now,
      timeZoneOffsetSeconds: timeZoneOffsetSeconds
    )
    let request = HTTPRequest(
      method: .post,
      url: uploadUrl,
      headerFields: [
        .contentType: "application/x-protobuf",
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
    report: AppleReport,
    clientInfo: AppleClientInfo,
    eventTime: Date,
    requestTime: Date,
    timeZoneOffsetSeconds: Int
  ) throws -> Data {
    let reportData = try ProtobufEncoder.encoding(report)
    return try ProtobufEncoder.encoding { encoder in
      // BatchedLogRequest.log_request
      try encoder.messageField(1) { encoder in
        // LogRequest.client_info
        try encoder.messageField(1) { encoder in
          encoder.uintField(1, 15)  // client_type = IOS_FIREBASE
          if report.platform == .macOS {
            // mac_client_info
            try encoder.messageField(13) { encoder in
              try encoder.stringField(1, clientInfo.osMajorVersion)
              try encoder.stringField(2, clientInfo.osFullVersion)
              try encoder.stringField(3, clientInfo.applicationBuild)
              try encoder.stringField(7, clientInfo.applicationBundleId)
            }
          } else {
            // ios_client_info
            try encoder.messageField(4) { encoder in
              try encoder.stringField(3, clientInfo.osMajorVersion)
              try encoder.stringField(4, clientInfo.osFullVersion)
              try encoder.stringField(5, clientInfo.applicationBuild)
              try encoder.stringField(6, clientInfo.country ?? "")
              try encoder.stringField(7, clientInfo.model)
              try encoder.stringField(8, clientInfo.languageCode)
              try encoder.stringField(11, clientInfo.applicationBundleId)
            }
          }
        }
        encoder.uintField(2, logSource)
        // LogRequest.log_event
        encoder.messageField(3) { encoder in
          encoder.uintField(1, millis(eventTime))  // event_time_ms
          encoder.dataField(6, reportData)  // source_extension
          encoder.intField(15, timeZoneOffsetSeconds)  // timezone_offset_seconds (sint64)
        }
        encoder.uintField(4, millis(requestTime))  // request_time_ms
      }
    }
  }

  static func decodeLogResponse(_ data: Data) throws -> UploadResponse {
    var decoder = ProtobufDecoder(data)
    var response = UploadResponse()
    while let field = try decoder.nextField() {
      switch field.tag {
      case 1:
        response.nextRequestWaitMillis = Int64(bitPattern: UInt64(try decoder.uintField(field)))
      default: try decoder.skipField(field)
      }
    }
    return response
  }

  private static func millis(_ date: Date) -> UInt {
    UInt(max(0, date.timeIntervalSince1970 * 1000))
  }
}
