import Foundation

/// Firebase installation ID (FID).
public enum FID {
  /// Generates a new FID: 22 base64url characters whose first 4 bits are `0111`.
  public static func generate() -> String {
    let uuid = UUID().uuid
    let uuidBytes = withUnsafeBytes(of: uuid) { Array($0) }
    // The last 4 UUID bits are cut off below, so copy them after the `0111` prefix.
    let prefix: UInt8 = 0b0111_0000 | (uuidBytes[uuidBytes.count - 1] & 0b0000_1111)
    let base64 = Data([prefix] + uuidBytes).base64EncodedString()
      .replacingOccurrences(of: "+", with: "-")
      .replacingOccurrences(of: "/", with: "_")
    return String(base64.prefix(22))
  }
}
