import Foundation

/// Wraps data in the gzip format (RFC 1952) using stored deflate blocks (RFC 1951).
///
/// The bytes are not compressed, but the result is valid gzip, so it matches the
/// `Content-Encoding: gzip` header the request sends. Written in Swift so it works
/// on every platform without a zlib dependency.
enum Gzip {
  static func encode(_ data: Data) -> Data {
    var output = Data([
      0x1f, 0x8b,  // magic
      0x08,  // compression method: deflate
      0x00,  // flags
      0x00, 0x00, 0x00, 0x00,  // modification time: none
      0x00,  // extra flags
      0xff,  // OS: unknown
    ])

    let maxBlockSize = Int(UInt16.max)
    var start = data.startIndex
    repeat {
      let end = data.index(start, offsetBy: maxBlockSize, limitedBy: data.endIndex) ?? data.endIndex
      let isFinal = end == data.endIndex
      let length = UInt16(end - start)
      output.append(isFinal ? 0x01 : 0x00)  // BFINAL, BTYPE = 00 (stored)
      output.appendLittleEndian(length)
      output.appendLittleEndian(~length)
      output.append(data[start..<end])
      start = end
    } while start < data.endIndex

    output.appendLittleEndian(crc32(data))
    output.appendLittleEndian(UInt32(truncatingIfNeeded: data.count))
    return output
  }

  static func crc32(_ data: Data) -> UInt32 {
    var crc: UInt32 = 0xffff_ffff
    for byte in data {
      crc = crcTable[Int((crc ^ UInt32(byte)) & 0xff)] ^ (crc >> 8)
    }
    return ~crc
  }

  private static let crcTable: [UInt32] = (0..<256).map { index in
    var value = UInt32(index)
    for _ in 0..<8 {
      value = value & 1 == 1 ? 0xedb8_8320 ^ (value >> 1) : value >> 1
    }
    return value
  }
}

extension Data {
  fileprivate mutating func appendLittleEndian<T: FixedWidthInteger>(_ value: T) {
    Swift.withUnsafeBytes(of: value.littleEndian) { append(contentsOf: $0) }
  }
}
