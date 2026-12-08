public struct ClientInformation: Sendable {
  public var os: String
  public var osVersion: String
  public var deviceModel: String
  /// e.g. `"ja-jp"`
  public var locale: String
  /// e.g. `540` for UTC+9
  public var timeZoneOffsetMinutes: Int
  public var installMethod: String
  public var bundleId: String
  public var appVersion: String
  public var googleAppId: String
  /// App instance ID: 32 uppercase hex characters, generated once per install and stored.
  public var appInstanceId: String
  /// IDFV (`UIDevice.identifierForVendor`).
  public var vendorDeviceId: String?
  /// Firebase installation ID.
  public var firebaseInstanceId: String?

  public init(
    os: String,
    osVersion: String,
    deviceModel: String,
    locale: String,
    timeZoneOffsetMinutes: Int,
    installMethod: String,
    bundleId: String,
    appVersion: String,
    googleAppId: String,
    appInstanceId: String,
    vendorDeviceId: String? = nil,
    firebaseInstanceId: String? = nil
  ) {
    self.os = os
    self.osVersion = osVersion
    self.deviceModel = deviceModel
    self.locale = locale
    self.timeZoneOffsetMinutes = timeZoneOffsetMinutes
    self.installMethod = installMethod
    self.bundleId = bundleId
    self.appVersion = appVersion
    self.googleAppId = googleAppId
    self.appInstanceId = appInstanceId
    self.vendorDeviceId = vendorDeviceId
    self.firebaseInstanceId = firebaseInstanceId
  }
}
