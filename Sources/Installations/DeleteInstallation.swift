import Foundation
import HTTPTypes

extension Client {
  /// Deletes an installation. Its FID, refresh token and auth tokens stop working.
  public func deleteInstallation(fid: String, refreshToken: String) async throws {
    let request = request(
      method: .delete, url: installationsUrl(fid: fid), refreshToken: refreshToken)
    let (data, response) = try await httpClient.execute(for: request, from: nil)
    guard response.status.kind == .successful else {
      throw try decodeError(from: data)
    }
  }
}
