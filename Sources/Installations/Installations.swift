import Foundation
import HTTPClient
import HTTPTypes

public typealias InstallationsClient = Client

/// Firebase Installations API client.
///
/// https://firebase.google.com/docs/projects/manage-installations
public struct Client<HTTPClient: HTTPClientProtocol>: Sendable, Hashable
where HTTPClient: Sendable & Hashable {
  public var apiKey: String
  public var baseUrl = URL(string: "https://firebaseinstallations.googleapis.com")!
  public var projectId: String
  /// `GOOGLE_APP_ID` in GoogleService-Info.plist
  public var appId: String
  /// Sent as `X-Ios-Bundle-Identifier`. Needed when the API key is restricted to iOS apps.
  public var bundleId: String?
  public var sdkVersion: String
  public var httpClient: HTTPClient

  public init(
    apiKey: String,
    projectId: String,
    appId: String,
    bundleId: String? = nil,
    sdkVersion: String = "i:12.0.0",
    httpClient: HTTPClient
  ) {
    self.apiKey = apiKey
    self.projectId = projectId
    self.appId = appId
    self.bundleId = bundleId
    self.sdkVersion = sdkVersion
    self.httpClient = httpClient
  }

  func installationsUrl(fid: String? = nil) -> URL {
    var url = baseUrl.appending(path: "v1/projects/\(projectId)/installations/")
    if let fid {
      url = url.appending(path: "\(fid)/")
    }
    return url
  }

  func request(method: HTTPRequest.Method, url: URL, refreshToken: String? = nil) -> HTTPRequest {
    var headerFields: HTTPFields = [
      .contentType: "application/json",
      HTTPField.Name("X-Goog-Api-Key")!: apiKey,
    ]
    if let bundleId {
      headerFields[HTTPField.Name("X-Ios-Bundle-Identifier")!] = bundleId
    }
    if let refreshToken {
      headerFields[.authorization] = "FIS_v2 \(refreshToken)"
    }
    return HTTPRequest(method: method, url: url, headerFields: headerFields)
  }
}
