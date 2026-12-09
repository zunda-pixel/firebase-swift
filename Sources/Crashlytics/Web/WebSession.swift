import Foundation

/// Attributes the official SDK adds to every exported record.
///
/// The backend drops records without a session ID, so keep one per app session (the official SDK
/// keeps it for the browser tab's lifetime).
extension Web {
public struct Session: Sendable, Hashable {
  /// `session.id`. A lowercase UUID in the official SDK.
  public var id: String
  /// `app.build_id`, the version of the deployed code. Defaults to `"unset"` like the official SDK.
  public var appVersion: String
  /// `app.installation.id`, the Firebase installation ID (FID), if available.
  public var installationId: String?
  /// `session.sampling.rate`: the sampling rate in effect when the session was sampled. The
  /// backend uses `1 / rate` as the weight of each record.
  public var samplingRate: Double
  /// `session.sampling.forced`: the session was kept regardless of the sampling rate, like the
  /// official SDK's telemetry debug override.
  public var isSamplingForced: Bool
  /// Attributes added to every record, like `customAttributes` in the official SDK's options.
  public var customAttributes: [String: Web.AttributeValue]

  public init(
    id: String = UUID().uuidString.lowercased(),
    appVersion: String = "unset",
    installationId: String? = nil,
    samplingRate: Double = 1,
    isSamplingForced: Bool = false,
    customAttributes: [String: Web.AttributeValue] = [:]
  ) {
    self.id = id
    self.appVersion = appVersion
    self.installationId = installationId
    self.samplingRate = samplingRate
    self.isSamplingForced = isSamplingForced
    self.customAttributes = customAttributes
  }

  /// Whether this session is in the sample at `rate`, decided the same way as the official SDK
  /// and the backend: MurmurHash3 of the session ID into 10,000 buckets.
  public func isSampled(at rate: Double) -> Bool {
    Double(MurmurHash3.hash(id) % Self.samplingBuckets) / Double(Self.samplingBuckets) < rate
  }

  static var samplingBuckets: UInt32 { 10_000 }

  /// Adds the session attributes to a record's attributes, in the official SDK's precedence:
  /// the record's own attributes win over custom attributes, app version and session ID, while
  /// the sampling attributes and the installation ID overwrite.
  func attributes(for record: Web.LogRecord) -> [String: Web.AttributeValue] {
    var attributes = record.attributes
    var dynamic = customAttributes
    dynamic["app.build_id"] = .string(appVersion)
    dynamic["session.id"] = .string(id)
    attributes.merge(dynamic) { own, _ in own }
    attributes["session.sampling.rate"] = Self.number(samplingRate)
    if isSamplingForced {
      attributes["session.sampling.forced"] = .bool(true)
    }
    if let installationId {
      attributes["app.installation.id"] = .string(installationId)
    }
    return attributes
  }

  /// JavaScript numbers are serialized as `intValue` when they are integers.
  private static func number(_ value: Double) -> Web.AttributeValue {
    value.rounded() == value ? .int(Int(value)) : .double(value)
  }
}
}

/// MurmurHash3 (x86, 32-bit) over the UTF-8 bytes, seed 0.
enum MurmurHash3 {
  static func hash(_ string: String, seed: UInt32 = 0) -> UInt32 {
    let data = Array(string.utf8)
    let c1: UInt32 = 0xcc9e_2d51
    let c2: UInt32 = 0x1b87_3593
    var h1 = seed

    func mix(_ k: UInt32) -> UInt32 {
      var k = k &* c1
      k = (k << 15) | (k >> 17)
      return k &* c2
    }

    let blockCount = data.count / 4
    for block in 0..<blockCount {
      let i = block * 4
      let k1 =
        UInt32(data[i]) | UInt32(data[i + 1]) << 8 | UInt32(data[i + 2]) << 16
        | UInt32(data[i + 3]) << 24
      h1 ^= mix(k1)
      h1 = (h1 << 13) | (h1 >> 19)
      h1 = h1 &* 5 &+ 0xe654_6b64
    }

    let tail = data[(blockCount * 4)...]
    if !tail.isEmpty {
      var k1: UInt32 = 0
      for (offset, byte) in tail.enumerated() {
        k1 ^= UInt32(byte) << (8 * UInt32(offset))
      }
      h1 ^= mix(k1)
    }

    h1 ^= UInt32(truncatingIfNeeded: data.count)
    h1 ^= h1 >> 16
    h1 = h1 &* 0x85eb_ca6b
    h1 ^= h1 >> 13
    h1 = h1 &* 0xc2b2_ae35
    h1 ^= h1 >> 16
    return h1
  }
}
