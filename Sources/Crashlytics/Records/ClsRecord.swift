import Foundation

/// Writes `.clsrecord` files: newline-delimited JSON, one `{"section": value}` object per line.
///
/// Arbitrary text (names, reasons, messages, keys) is hex-encoded UTF-8, the same as the
/// official SDK, so the backend decodes it the same way.
enum ClsRecord {
  static func file(_ filename: String, sections: [(String, Any)]) throws -> Report.File {
    var contents = Data()
    for (key, value) in sections {
      contents.append(
        try JSONSerialization.data(
          withJSONObject: [key: value],
          options: [.sortedKeys, .withoutEscapingSlashes]
        )
      )
      contents.append(UInt8(ascii: "\n"))
    }
    return Report.File(filename: filename, contents: contents)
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
}
