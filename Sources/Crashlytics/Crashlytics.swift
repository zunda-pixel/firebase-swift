import Foundation
import HTTPClient
import HTTPTypes

public typealias CrashlyticsAppleClient = AppleClient

/// Uploads Crashlytics reports over HTTP, the same way the official Apple SDK does.
///
/// This covers only the network side: building reports and sending them. Capturing crashes
/// (signal handlers, stack unwinding) is platform specific and left to the caller.
public struct AppleClient<HTTPClient: HTTPClientProtocol>: Sendable, Hashable
where HTTPClient: Sendable & Hashable {
  /// API key sent as `X-Goog-Api-Key` with uploads. Defaults to ``AppleClient/defaultApiKey``.
  public var apiKey: String
  /// `GOOGLE_APP_ID` in GoogleService-Info.plist
  public var googleAppId: String
  public var settingsBaseUrl = URL(string: "https://firebase-settings.crashlytics.com")!
  public var uploadUrl = URL(
    string: "https://crashlyticsreports-pa.googleapis.com/v1/firelog/legacy/batchlog")!
  /// Firebase SDK version this client reports as.
  public var sdkVersion: String
  public var httpClient: HTTPClient

  public init(
    apiKey: String = defaultApiKey,
    googleAppId: String,
    sdkVersion: String = "12.0.0",
    httpClient: HTTPClient
  ) {
    self.apiKey = apiKey
    self.googleAppId = googleAppId
    self.sdkVersion = sdkVersion
    self.httpClient = httpClient
  }
}

extension AppleClient {
  /// The API key the official Apple SDK uses for Crashlytics uploads.
  ///
  /// The upload endpoint rejects an app's own API key with 403, so this is the key built into
  /// GoogleDataTransport (`GDTCCTUploader.m`, `FLLAndCSHAndINTAPIKey`). It's stored the same
  /// way: two strings interleaved character by character.
  public static var defaultApiKey: String {
    let p1 = Array("AzSBG0honD6A-PxV5nBc")
    let p2 = Array("Iay44Iwtu2vV0AOrz1C")
    var key = ""
    for index in p1.indices {
      key.append(p1[index])
      if index < p2.count { key.append(p2[index]) }
    }
    return key
  }
}

/// A request failed with a non-success status.
public struct RequestError: Error, Sendable, Hashable {
  public var status: HTTPResponse.Status
  public var body: Data
}
