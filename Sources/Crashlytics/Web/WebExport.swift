import Foundation
import HTTPTypes

extension Web {
/// `ExportLogsServiceResponse`
public struct ExportResponse: Sendable, Hashable {
  /// Records the server accepted the request with but did not keep.
  public var rejectedLogRecords: Int
  public var errorMessage: String?
}
}

extension WebClient {
  /// Exports log records, like the official SDK's OTLP log exporter.
  ///
  /// - Parameters:
  ///   - session: Adds the session ID and other attributes every record needs.
  ///   - appCheckToken: Sent as `X-Firebase-AppCheck`, if App Check is enforced.
  public func export(
    _ records: [Web.LogRecord],
    session: Web.Session,
    appCheckToken: String? = nil
  ) async throws -> Web.ExportResponse {
    let body = try encodeLogsRequest(records, session: session)
    var headerFields: HTTPFields = [
      .contentType: "application/json",
      HTTPField.Name("X-Goog-Api-Key")!: apiKey,
    ]
    if let appCheckToken {
      headerFields[HTTPField.Name("X-Firebase-AppCheck")!] = appCheckToken
    }
    let request = HTTPRequest(method: .post, url: logsUrl, headerFields: headerFields)
    let (data, response) = try await httpClient.execute(for: request, from: body)
    guard response.status.kind == .successful else {
      throw RequestError(status: response.status, body: data)
    }
    return try Self.decodeExportResponse(data)
  }

  func encodeLogsRequest(_ records: [Web.LogRecord], session: Web.Session) throws -> Data {
    var resourceAttributes: [String: Web.AttributeValue] = [
      "service.name": "firebase_telemetry_service",
      "gcp.project_id": .string(projectId),
      "gcp.firebase.app_id": .string(appId),
    ]
    if region != Self.defaultRegion {
      resourceAttributes["cloud.region"] = .string(region)
    }

    // One scope per logger, in the order the loggers first appear.
    var scopes: [ScopeLogs] = []
    for record in records {
      let logRecord = OTLPLogRecord(record, attributes: session.attributes(for: record))
      if let index = scopes.firstIndex(where: { $0.scope.name == record.loggerName }) {
        scopes[index].logRecords.append(logRecord)
      } else {
        scopes.append(ScopeLogs(scope: Scope(name: record.loggerName), logRecords: [logRecord]))
      }
    }

    let request = ExportLogsServiceRequest(resourceLogs: [
      ResourceLogs(
        resource: Resource(attributes: KeyValue.list(resourceAttributes)),
        scopeLogs: scopes
      )
    ])
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    return try encoder.encode(request)
  }

  static func decodeExportResponse(_ data: Data) throws -> Web.ExportResponse {
    guard !data.isEmpty else { return Web.ExportResponse(rejectedLogRecords: 0) }
    let response = try JSONDecoder().decode(RawExportResponse.self, from: data)
    return Web.ExportResponse(
      rejectedLogRecords: response.partialSuccess?.rejectedLogRecords?.value ?? 0,
      errorMessage: response.partialSuccess?.errorMessage.flatMap { $0.isEmpty ? nil : $0 }
    )
  }
}

// MARK: - OTLP/JSON

private struct ExportLogsServiceRequest: Encodable {
  var resourceLogs: [ResourceLogs]
}

private struct ResourceLogs: Encodable {
  var resource: Resource
  var scopeLogs: [ScopeLogs]
}

private struct Resource: Encodable {
  var attributes: [KeyValue]
  var droppedAttributesCount = 0
}

private struct ScopeLogs: Encodable {
  var scope: Scope
  var logRecords: [OTLPLogRecord]
}

private struct Scope: Encodable {
  var name: String
}

private struct OTLPLogRecord: Encodable {
  /// Nanoseconds since the epoch, as a string like the official SDK.
  var timeUnixNano: String
  var observedTimeUnixNano: String
  var severityNumber: Int
  var body: AnyValue
  var attributes: [KeyValue]
  var droppedAttributesCount = 0

  init(_ record: Web.LogRecord, attributes: [String: Web.AttributeValue]) {
    // Millisecond precision, like JavaScript's `Date`.
    let nanos = String(Int64((record.time.timeIntervalSince1970 * 1000).rounded()) * 1_000_000)
    self.timeUnixNano = nanos
    self.observedTimeUnixNano = nanos
    self.severityNumber = record.severity.rawValue
    self.body = AnyValue(.string(record.body))
    self.attributes = KeyValue.list(attributes)
  }
}

private struct KeyValue: Encodable {
  var key: String
  var value: AnyValue

  static func list(_ attributes: [String: Web.AttributeValue]) -> [KeyValue] {
    attributes.sorted { $0.key < $1.key }.map { KeyValue(key: $0.key, value: AnyValue($0.value)) }
  }
}

private struct AnyValue: Encodable {
  var value: Web.AttributeValue

  init(_ value: Web.AttributeValue) {
    self.value = value
  }

  private enum CodingKeys: String, CodingKey {
    case stringValue, boolValue, intValue, doubleValue
  }

  func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    switch value {
    case .string(let value): try container.encode(value, forKey: .stringValue)
    case .bool(let value): try container.encode(value, forKey: .boolValue)
    case .int(let value): try container.encode(value, forKey: .intValue)
    case .double(let value): try container.encode(value, forKey: .doubleValue)
    }
  }
}

private struct RawExportResponse: Decodable {
  var partialSuccess: PartialSuccess?

  struct PartialSuccess: Decodable {
    var rejectedLogRecords: Int64Value?
    var errorMessage: String?
  }
}

/// An int64 in protobuf JSON: a string, or a number.
private struct Int64Value: Decodable {
  var value: Int

  init(from decoder: any Decoder) throws {
    let container = try decoder.singleValueContainer()
    if let number = try? container.decode(Int.self) {
      value = number
    } else if let number = Int(try container.decode(String.self)) {
      value = number
    } else {
      throw DecodingError.dataCorruptedError(
        in: container, debugDescription: "Not an int64")
    }
  }
}
