import Foundation
import HTTPTypes

public struct ErrorResponse: Sendable, Hashable, Codable, Error {
  public var code: Int
  public var message: String
  public var status: String
}

extension Client {
  func decode<T: Decodable>(_ type: T.Type, from data: Data, response: HTTPResponse) throws -> T {
    guard response.status.kind == .successful else {
      throw try decodeError(from: data)
    }
    return try JSONDecoder().decode(T.self, from: data)
  }

  func decodeError(from data: Data) throws -> ErrorResponse {
    try JSONDecoder().decode(RawErrorResponse.self, from: data).error
  }
}

private struct RawErrorResponse: Decodable {
  var error: ErrorResponse
}
