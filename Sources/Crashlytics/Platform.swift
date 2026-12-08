/// The Apple platform a report comes from, as the backend spells it, e.g. `"ios"`.
public struct Platform: RawRepresentable, ExpressibleByStringLiteral, Sendable, Hashable {
  public var rawValue: String

  public init(rawValue: String) {
    self.rawValue = rawValue
  }

  public init(stringLiteral value: String) {
    self.init(rawValue: value)
  }

  public static let iOS: Platform = "ios"
  public static let tvOS: Platform = "tvos"
  public static let macOS: Platform = "mac"

  /// `google_crashlytics.Platforms`
  var protoValue: UInt {
    switch self {
    case .iOS: 1
    case .tvOS: 2
    case .macOS: 5
    default: 0
    }
  }

  /// The SDK name in `metadata.clsrecord`'s generator.
  var sdkName: String {
    switch self {
    case .macOS: "Crashlytics Mac SDK"
    case .tvOS: "Crashlytics tvOS SDK"
    default: "Crashlytics iOS SDK"
    }
  }
}
