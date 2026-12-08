import Foundation
import HTTPTypes
import ProtobufKit

/// `gdt_cct.ClientInfo`: describes the device that sends the report.
public enum ClientInfo: Sendable, Hashable {
  /// iOS, tvOS, watchOS and visionOS.
  case ios(
    osMajorVersion: String,
    osFullVersion: String,
    applicationBuild: String,
    country: String?,
    model: String,
    languageCode: String,
    applicationBundleId: String
  )
  case mac(
    osMajorVersion: String,
    osFullVersion: String,
    applicationBuild: String,
    applicationBundleId: String
  )
}

/// `gdt_cct.LogResponse`
public struct UploadResponse: Sendable, Hashable {
  /// How long the server asks to wait before the next upload, if it says so.
  public var nextRequestWaitMillis: Int64?
}

extension Client {
  /// Crashlytics' log source in Firebase's batched log protocol.
  static var logSource: UInt { 1206 }

  /// Uploads a report.
  ///
  /// - Parameters:
  ///   - eventTime: When the report was created.
  ///   - timeZoneOffsetSeconds: The device time zone's offset from GMT, e.g. `32400` for UTC+9.
  public func upload(
    _ report: Report,
    clientInfo: ClientInfo,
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
    report: Report,
    clientInfo: ClientInfo,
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
          switch clientInfo {
          case .ios(
            let osMajorVersion, let osFullVersion, let applicationBuild, let country, let model,
            let languageCode, let applicationBundleId):
            try encoder.messageField(4) { encoder in
              try encoder.stringField(3, osMajorVersion)
              try encoder.stringField(4, osFullVersion)
              try encoder.stringField(5, applicationBuild)
              try encoder.stringField(6, country ?? "")
              try encoder.stringField(7, model)
              try encoder.stringField(8, languageCode)
              try encoder.stringField(11, applicationBundleId)
            }
          case .mac(
            let osMajorVersion, let osFullVersion, let applicationBuild, let applicationBundleId):
            try encoder.messageField(13) { encoder in
              try encoder.stringField(1, osMajorVersion)
              try encoder.stringField(2, osFullVersion)
              try encoder.stringField(3, applicationBuild)
              try encoder.stringField(7, applicationBundleId)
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
