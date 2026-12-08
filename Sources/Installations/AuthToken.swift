import Foundation

/// Installation auth token. Send it to other Firebase services, for example as Remote Config's
/// `app_instance_id_token`.
public struct AuthToken: Sendable, Hashable, Codable {
  public var token: String
  /// Seconds until the token expires (7 days when newly issued).
  public var expiresIn: TimeInterval

  public init(token: String, expiresIn: TimeInterval) {
    self.token = token
    self.expiresIn = expiresIn
  }

  private enum CodingKeys: String, CodingKey {
    case token
    case expiresIn
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    self.token = try container.decode(String.self, forKey: .token)
    // e.g. "604800s"
    let expiresIn = try container.decode(String.self, forKey: .expiresIn)
    guard expiresIn.hasSuffix("s"), let seconds = TimeInterval(expiresIn.dropLast()) else {
      throw DecodingError.dataCorruptedError(
        forKey: .expiresIn,
        in: container,
        debugDescription: "expiresIn: \(expiresIn) is not a duration in seconds"
      )
    }
    self.expiresIn = seconds
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(token, forKey: .token)
    try container.encode("\(Int(expiresIn))s", forKey: .expiresIn)
  }
}
