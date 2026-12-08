import Foundation
import HTTPTypes

extension Client {
  /// Registers an installation.
  ///
  /// Store the returned ``Installation/fid`` and ``Installation/refreshToken``: they identify this
  /// installation from now on. The server may return a different FID than the one sent.
  public func createInstallation(fid: String = FID.generate()) async throws -> Installation {
    let request = request(method: .post, url: installationsUrl())
    let body = CreateInstallationRequest(
      fid: fid,
      authVersion: "FIS_v2",
      appId: appId,
      sdkVersion: sdkVersion
    )
    let bodyData = try JSONEncoder().encode(body)
    let (data, response) = try await httpClient.execute(for: request, from: bodyData)
    return try decode(Installation.self, from: data, response: response)
  }
}

private struct CreateInstallationRequest: Encodable {
  var fid: String
  var authVersion: String
  var appId: String
  var sdkVersion: String
}

public struct Installation: Sendable, Hashable, Codable {
  /// `projects/{projectNumber}/installations/{fid}`
  public var name: String
  public var fid: String
  public var refreshToken: String
  public var authToken: AuthToken

  public init(name: String, fid: String, refreshToken: String, authToken: AuthToken) {
    self.name = name
    self.fid = fid
    self.refreshToken = refreshToken
    self.authToken = authToken
  }
}
