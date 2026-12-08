import Foundation

/// A loaded binary image, used by the backend to symbolicate addresses with uploaded dSYMs.
public struct BinaryImage: Sendable, Hashable {
  public var path: String
  /// Mach-O LC_UUID as 32 hex characters (dashes and case are normalized).
  public var uuid: String
  /// Load address.
  public var base: UInt64
  public var size: UInt64
  public var architecture: String?

  public init(path: String, uuid: String, base: UInt64, size: UInt64, architecture: String? = nil) {
    self.path = path
    self.uuid = uuid
    self.base = base
    self.size = size
    self.architecture = architecture
  }

  var dictionary: [String: Any] {
    var value: [String: Any] = [
      "path": path,
      "uuid": uuid.replacing("-", with: "").lowercased(),
      "base": base,
      "size": size,
    ]
    if let architecture {
      value["architecture"] = architecture
    }
    return value
  }

  static func file(_ images: [BinaryImage]) throws -> Report.File {
    try ClsRecord.file(
      "binary_images.clsrecord",
      sections: images.map { image in
        var value = image.dictionary
        value.removeValue(forKey: "architecture")
        return ("load", value)
      }
    )
  }
}
