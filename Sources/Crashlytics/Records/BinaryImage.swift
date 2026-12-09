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

  /// Mach-O UUID as the backend expects it: 32 lowercase hex characters.
  var normalizedUUID: String {
    uuid.replacing("-", with: "").lowercased()
  }

  /// A `load` line in `binary_images.clsrecord`.
  struct Load: Encodable {
    var path: String
    var uuid: String
    var base: UInt64
    var size: UInt64
  }

  /// The `executable` line in `metadata.clsrecord`.
  struct Executable: Encodable {
    var architecture: String?
    var uuid: String
    var base: UInt64
    var size: UInt64
    var encrypted = false
    var minimumSdkVersion = "0.0.0"
    var builtSdkVersion = "0.0.0"

    enum CodingKeys: String, CodingKey {
      case architecture, uuid, base, size, encrypted
      case minimumSdkVersion = "minimum_sdk_version"
      case builtSdkVersion = "built_sdk_version"
    }
  }

  var executable: Executable {
    Executable(architecture: architecture, uuid: normalizedUUID, base: base, size: size)
  }

  static func file(_ images: [BinaryImage]) throws -> AppleReport.File {
    try ClsRecord.file(
      "binary_images.clsrecord",
      sections: images.map { image in
        (
          "load",
          Load(path: image.path, uuid: image.normalizedUUID, base: image.base, size: image.size)
        )
      }
    )
  }

}
