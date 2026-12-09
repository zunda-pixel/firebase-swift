import Foundation
import HTTPTypes

extension Web {
/// The app's telemetry configuration (`GetClientConfig`), used for session sampling.
public struct ClientConfig: Sendable, Hashable {
  /// Whether telemetry collection is enabled for the app. A disabled app should export nothing.
  public var isEnabled: Bool
  /// Session sampling rate in `0...1`. `0` pauses collection.
  public var samplingRate: Double

  public init(isEnabled: Bool = true, samplingRate: Double = 1) {
    self.isEnabled = isEnabled
    self.samplingRate = samplingRate
  }
}
}

extension WebClient {
  /// Fetches the app's telemetry configuration.
  ///
  /// The official SDK collects everything (``Web/ClientConfig/init(isEnabled:samplingRate:)``'s
  /// defaults) until this succeeds. Decide whether to export a session with
  /// ``Web/Session/isSampled(at:)`` and set ``Web/Session/samplingRate`` to the rate used.
  public func fetchClientConfig() async throws -> Web.ClientConfig {
    let request = HTTPRequest(
      method: .get,
      url: clientConfigUrl,
      headerFields: [.accept: "application/json"]
    )
    let (data, response) = try await httpClient.execute(for: request, from: nil)
    guard response.status.kind == .successful else {
      throw RequestError(status: response.status, body: data)
    }
    return try Self.decodeClientConfig(data)
  }

  static func decodeClientConfig(_ data: Data) throws -> Web.ClientConfig {
    let response = try JSONDecoder().decode(RawClientConfig.self, from: data)
    if response.enablementState == "TELEMETRY_ENABLEMENT_STATE_DISABLED" {
      return Web.ClientConfig(isEnabled: false, samplingRate: 0)
    }
    let rate = response.samplingRate?.value
    guard let rate, rate.isFinite, (0...1).contains(rate) else {
      return Web.ClientConfig()
    }
    return Web.ClientConfig(isEnabled: true, samplingRate: rate)
  }
}

private struct RawClientConfig: Decodable {
  var enablementState: String?
  var samplingRate: DoubleValue?

  /// A number, or a number in a string.
  struct DoubleValue: Decodable {
    var value: Double?

    init(from decoder: any Decoder) throws {
      let container = try decoder.singleValueContainer()
      if let number = try? container.decode(Double.self) {
        value = number
      } else {
        value = (try? container.decode(String.self)).flatMap(Double.init)
      }
    }
  }
}
