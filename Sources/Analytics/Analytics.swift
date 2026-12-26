import Foundation
import HTTPClient
import HTTPTypes
import ProtobufKit

public struct Analytics<HTTPClient: HTTPClientProtocol> {
  public var httpClient: HTTPClient
  public var userAgent: String
  public var endpoint = URL(string: "https://app-analytics-services.com/a")!
  public var clientInformation: ClientInformation
  public var session: Session
  /// Returns the index of the next bundle: higher than every index sent before for the same app
  /// instance, across launches.
  ///
  /// The backend answers 204 but drops a bundle whose index it has already seen, and treats a
  /// missing index as a repeated one.
  public var nextBundleIndex: @Sendable () -> UInt
  /// Marks events so that they appear in DebugView, like the SDK's `-FIRDebugEnabled`.
  ///
  /// Debug events are left out of the reports.
  public var isDebugModeEnabled: Bool

  public init(
    httpClient: HTTPClient,
    userAgent: String,
    clientInformation: ClientInformation,
    session: Session,
    isDebugModeEnabled: Bool = false,
    nextBundleIndex: @escaping @Sendable () -> UInt
  ) {
    self.httpClient = httpClient
    self.userAgent = userAgent
    self.clientInformation = clientInformation
    self.session = session
    self.isDebugModeEnabled = isDebugModeEnabled
    self.nextBundleIndex = nextBundleIndex
  }

  public func log(payload: Payload) async throws {
    let payloadData = try ProtobufEncoder.encoding(NestedValue(value: payload))
    try await log(bodyData: payloadData)
  }

  func log(bodyData: Data) async throws {
    let bodyData = Gzip.encode(bodyData)
    let request = HTTPRequest(
      method: .post,
      url: endpoint,
      headerFields: [
        .contentType: "application/x-www-form-urlencoded",
        .init("Host")!: "app-analytics-services.com",
        .connection: "keep-alive",
        .accept: "*/*",
        .init("Upload-Draft-Interop-Version")!: "6",
        .init("Upload-Complete")!: "?1",
        .contentEncoding: "gzip",
        .acceptLanguage: "ja",
        .contentLength: "\(bodyData.count)",
        .acceptEncoding: "gzip, deflate, br",
        .userAgent: userAgent,
      ]
    )
    let (data, response) = try await httpClient.execute(for: request, from: bodyData)

    guard response.status.code == 204 else {
      throw RequestError(request: request, body: bodyData, response: (data, response))
    }
  }

  /// Logs an event with its parameters.
  ///
  /// Parameters whose value is `nil` are left out.
  public func log(
    eventName: Event.Name,
    parameters: [Parameter.Key: Parameter.Value?]
  ) async throws {
    var parameters = parameters.compactMapValues { $0 }
    if parameters[.platform] == nil {
      parameters[.platform] = "app"
    }
    if isDebugModeEnabled {
      parameters[.debug] = .uint(1)
      parameters[.realtime] = .uint(1)
    }
    let nowMillis = UInt(Date.now.timeIntervalSince1970 * 1000)
    let payload = Payload(
      events: [
        EventPayload(
          eventName: eventName,
          parameters: parameters,
          previousTimestampMillis: nowMillis,
          timestampMillis: nowMillis
        )
      ],
      userAttributes: session.parameters,
      uploadTimestampMillis: nowMillis,
      startTimestampMillis: nowMillis,
      endTimestampMillis: nowMillis,
      os: clientInformation.os,
      osVersion: clientInformation.osVersion,
      deviceModel: clientInformation.deviceModel,
      userDefaultLanguage: clientInformation.locale,
      timeZoneOffsetMinutes: clientInformation.timeZoneOffsetMinutes,
      installMethod: clientInformation.installMethod,
      bundleId: clientInformation.bundleId,
      appVersion: clientInformation.appVersion,
      gmpVersion: 110700,
      uploadingGmpVersion: 110700,
      appInstanceId: clientInformation.appInstanceId,
      bundleSequentialIndex: nextBundleIndex(),
      googleAppId: clientInformation.googleAppId,
      vendorDeviceId: clientInformation.vendorDeviceId,
      firebaseInstanceId: clientInformation.firebaseInstanceId,
      consentSignals: ConsentSettings().consentSignals
    )

    try await log(payload: payload)
  }
}

extension Analytics: Sendable where HTTPClient: Sendable {}
