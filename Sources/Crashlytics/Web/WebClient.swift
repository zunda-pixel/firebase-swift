import Foundation
import HTTPClient
import HTTPTypes

public typealias CrashlyticsWebClient = WebClient

/// Sends errors and logs to Crashlytics for web apps (Firebase Web Telemetry), the same way
/// `@firebase/crashlytics` does: OpenTelemetry log records, exported as OTLP/JSON.
///
/// Use the configuration of a web app registered in the Firebase project. Unlike ``Client`` and
/// ``AndroidClient``, records go to the Firebase Telemetry API, not the batched log endpoint.
public struct WebClient<HTTPClient: HTTPClientProtocol>: Sendable, Hashable
where HTTPClient: Sendable & Hashable {
  /// `apiKey` in the web app's Firebase config. Sent as `X-Goog-Api-Key`.
  public var apiKey: String
  /// `projectId` in the web app's Firebase config.
  public var projectId: String
  /// `appId` in the web app's Firebase config, e.g. `1:1234:web:abcd`.
  public var appId: String
  /// Region the telemetry data is stored in. `global` unless the project chose a region.
  public var region: String
  /// Overrides the OTLP export base URL, which is derived from ``region`` otherwise.
  public var exportBaseUrl: URL?
  public var httpClient: HTTPClient

  public init(
    apiKey: String,
    projectId: String,
    appId: String,
    region: String = Self.defaultRegion,
    exportBaseUrl: URL? = nil,
    httpClient: HTTPClient
  ) {
    self.apiKey = apiKey
    self.projectId = projectId
    self.appId = appId
    self.region = region
    self.exportBaseUrl = exportBaseUrl
    self.httpClient = httpClient
  }

  public static var defaultRegion: String { "global" }

  /// `https://clienttelemetry.googleapis.com/v1/logs`, or the regional endpoint.
  var logsUrl: URL {
    let base =
      exportBaseUrl
      ?? URL(string: "https://\(regionalHost("clienttelemetry"))")!
    return base.appending(path: "v1/logs")
  }

  /// `GetClientConfig` on the Firebase Telemetry API.
  var clientConfigUrl: URL {
    URL(
      string: "https://\(regionalHost("firebasetelemetry"))/v1alpha/projects/\(projectId)"
        + "/locations/\(region)/apps/\(appId)/clientConfig"
    )!
  }

  private func regionalHost(_ service: String) -> String {
    region == Self.defaultRegion
      ? "\(service).googleapis.com"
      : "\(service).\(region).rep.googleapis.com"
  }
}

/// Namespace for the web format's types.
public enum Web {}

extension RequestError {
  /// Whether the official web SDK retries this status (429, 502, 503 and 504).
  public var isRetryable: Bool {
    [429, 502, 503, 504].contains(status.code)
  }
}
