import Foundation
import HTTPTypes

extension Client {
  /// Issues a new auth token for an installation, for example before the current one expires.
  public func generateAuthToken(fid: String, refreshToken: String) async throws -> AuthToken {
    let url = installationsUrl(fid: fid).appending(path: "authTokens:generate")
    let request = request(method: .post, url: url, refreshToken: refreshToken)
    let body = ["installation": ["sdkVersion": sdkVersion]]
    let bodyData = try JSONEncoder().encode(body)
    let (data, response) = try await httpClient.execute(for: request, from: bodyData)
    return try decode(AuthToken.self, from: data, response: response)
  }
}
