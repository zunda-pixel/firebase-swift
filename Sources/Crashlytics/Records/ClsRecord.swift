import Foundation

/// Writes `.clsrecord` files: newline-delimited JSON, one `{"section": value}` object per line.
///
/// Arbitrary text (names, reasons, messages, keys) is hex-encoded UTF-8, the same as the
/// official SDK, so the backend decodes it the same way.
enum ClsRecord {
  static func file(_ filename: String, sections: [(String, any Encodable)]) throws
    -> AppleReport.File
  {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    var contents = Data()
    for (key, value) in sections {
      contents.append(try encoder.encode(Section(key: key, value: value)))
      contents.append(UInt8(ascii: "\n"))
    }
    return AppleReport.File(filename: filename, contents: contents)
  }

  static func hex(_ string: String) -> String {
    string.utf8.map { byte in
      let digits = Array("0123456789abcdef")
      return String([digits[Int(byte >> 4)], digits[Int(byte & 0x0f)]])
    }.joined()
  }

  static func seconds(_ date: Date) -> UInt64 {
    UInt64(max(0, date.timeIntervalSince1970))
  }

  static func millis(_ date: Date) -> UInt64 {
    UInt64(max(0, date.timeIntervalSince1970 * 1000))
  }

  /// One line: `{"key": value}`.
  private struct Section: Encodable {
    var key: String
    var value: any Encodable

    func encode(to encoder: any Encoder) throws {
      var container = encoder.container(keyedBy: Key.self)
      try container.encode(value, forKey: Key(key))
    }
  }

  private struct Key: CodingKey {
    var stringValue: String
    var intValue: Int? { nil }

    init(_ stringValue: String) {
      self.stringValue = stringValue
    }

    init?(stringValue: String) {
      self.init(stringValue)
    }

    init?(intValue: Int) {
      nil
    }
  }

  /// A JSON `null` the official SDK writes for unset values.
  struct Null: Encodable {
    func encode(to encoder: any Encoder) throws {
      var container = encoder.singleValueContainer()
      try container.encodeNil()
    }
  }
}
