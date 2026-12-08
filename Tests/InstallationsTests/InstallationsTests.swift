import Foundation
import HTTPClient
import HTTPTypes
import Testing

@testable import Installations

struct FIDTests {
  @Test
  func generatedFIDHasValidFormat() throws {
    for _ in 0..<100 {
      let fid = FID.generate()
      #expect(fid.count == 22)
      #expect(fid.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" })
      // First 4 bits `0111` → first base64url character is c, d, e or f.
      #expect("cdef".contains(fid.first!))
    }
  }

  @Test
  func generatedFIDsAreUnique() {
    let fids = Set((0..<1000).map { _ in FID.generate() })
    #expect(fids.count == 1000)
  }
}

struct AuthTokenTests {
  @Test
  func decodesExpiresInSeconds() throws {
    let data = Data(#"{"token":"abc","expiresIn":"604800s"}"#.utf8)
    let token = try JSONDecoder().decode(AuthToken.self, from: data)
    #expect(token == AuthToken(token: "abc", expiresIn: 604800))
  }

  @Test
  func rejectsInvalidExpiresIn() {
    let data = Data(#"{"token":"abc","expiresIn":"7d"}"#.utf8)
    #expect(throws: DecodingError.self) {
      try JSONDecoder().decode(AuthToken.self, from: data)
    }
  }
}

struct RequestTests {
  func makeClient(_ httpClient: MockHTTPClient) -> InstallationsClient<MockHTTPClient> {
    InstallationsClient(
      apiKey: "API_KEY",
      projectId: "project-id",
      appId: "1:1:ios:1",
      bundleId: "com.example.App",
      httpClient: httpClient
    )
  }

  @Test
  func createInstallation() async throws {
    let mock = MockHTTPClient(
      status: .ok,
      body: #"""
        {
          "name": "projects/123/installations/fid-from-server",
          "fid": "fid-from-server",
          "refreshToken": "refresh-token",
          "authToken": {"token": "auth-token", "expiresIn": "604800s"}
        }
        """#
    )

    let installation = try await makeClient(mock).createInstallation(fid: "cAAAAAAAAAAAAAAAAAAAAA")

    #expect(installation.fid == "fid-from-server")
    #expect(installation.refreshToken == "refresh-token")
    #expect(installation.authToken == AuthToken(token: "auth-token", expiresIn: 604800))

    let (request, body) = try #require(mock.recorded)
    #expect(request.method == .post)
    #expect(
      request.url?.absoluteString
        == "https://firebaseinstallations.googleapis.com/v1/projects/project-id/installations/")
    #expect(request.headerFields[HTTPField.Name("X-Goog-Api-Key")!] == "API_KEY")
    #expect(request.headerFields[HTTPField.Name("X-Ios-Bundle-Identifier")!] == "com.example.App")
    #expect(request.headerFields[.authorization] == nil)
    let bodyData = try #require(body)
    let json = try #require(try JSONSerialization.jsonObject(with: bodyData) as? [String: String])
    #expect(
      json == [
        "fid": "cAAAAAAAAAAAAAAAAAAAAA",
        "authVersion": "FIS_v2",
        "appId": "1:1:ios:1",
        "sdkVersion": "i:12.0.0",
      ])
  }

  @Test
  func generateAuthToken() async throws {
    let mock = MockHTTPClient(status: .ok, body: #"{"token":"new-token","expiresIn":"604800s"}"#)

    let token = try await makeClient(mock).generateAuthToken(fid: "fid", refreshToken: "refresh")

    #expect(token.token == "new-token")
    let (request, _) = try #require(mock.recorded)
    #expect(request.method == .post)
    #expect(
      request.url?.absoluteString
        == "https://firebaseinstallations.googleapis.com/v1/projects/project-id/installations/fid/authTokens:generate"
    )
    #expect(request.headerFields[.authorization] == "FIS_v2 refresh")
  }

  @Test
  func deleteInstallation() async throws {
    let mock = MockHTTPClient(status: .ok, body: "{}")

    try await makeClient(mock).deleteInstallation(fid: "fid", refreshToken: "refresh")

    let (request, body) = try #require(mock.recorded)
    #expect(request.method == .delete)
    #expect(
      request.url?.absoluteString
        == "https://firebaseinstallations.googleapis.com/v1/projects/project-id/installations/fid/")
    #expect(request.headerFields[.authorization] == "FIS_v2 refresh")
    #expect(body == nil)
  }

  @Test
  func errorResponseIsThrown() async throws {
    let mock = MockHTTPClient(
      status: .badRequest,
      body: #"{"error":{"code":400,"message":"API key not valid.","status":"INVALID_ARGUMENT"}}"#
    )

    await #expect(
      throws: ErrorResponse(code: 400, message: "API key not valid.", status: "INVALID_ARGUMENT")
    ) {
      try await makeClient(mock).createInstallation()
    }
  }
}

final class MockHTTPClient: HTTPClientProtocol, Hashable, @unchecked Sendable {
  let status: HTTPResponse.Status
  let body: String
  private let lock = NSLock()
  private var _recorded: (HTTPRequest, Data?)?

  var recorded: (HTTPRequest, Data?)? { lock.withLock { _recorded } }

  init(status: HTTPResponse.Status, body: String) {
    self.status = status
    self.body = body
  }

  func execute(for request: HTTPRequest, from body: Data?) async throws -> (Data, HTTPResponse) {
    lock.withLock { _recorded = (request, body) }
    return (Data(self.body.utf8), HTTPResponse(status: status))
  }

  static func == (lhs: MockHTTPClient, rhs: MockHTTPClient) -> Bool { lhs === rhs }
  func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}
