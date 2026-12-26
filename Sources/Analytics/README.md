# Analytics

## Setup

```swift
import Analytics

let analytics = Analytics(
  httpClient: .urlSession(.shared),
  userAgent: "SampleApp/1 CFNetwork/3826.400.120 Darwin/24.3.0",
  clientInformation: ClientInformation(
    os: "ios",
    osVersion: "18.3",
    deviceModel: "iPhone17,3",
    locale: "ja-jp",
    timeZoneOffsetMinutes: 540,
    installMethod: "manual_install",
    bundleId: "com.example.SampleApp",
    appVersion: "1.0",
    googleAppId: "1:1234567890:ios:0123456789abcdef",  // GOOGLE_APP_ID in GoogleService-Info.plist
    appInstanceId: appInstanceId,  // 32 uppercase hex characters, generated once per install and stored
    vendorDeviceId: UIDevice.current.identifierForVendor?.uuidString
  ),
  session: Session(
    firstOpenAfterInstall: false,
    firstOpenTime: firstOpenTimeMillis,
    nonPersonalizedAds: false,
    sessionId: sessionStartSeconds,
    sessionNumber: 1,
    lifetimeEngagement: 0,
    sessionEngagement: 0,
    userId: nil
  ),
  // Higher than every index sent before, across launches. Store it with the app instance ID.
  nextBundleIndex: { store.nextBundleIndex() }
)

// Once per app instance, before other events.
try await analytics.firstOpen()
```

> [!IMPORTANT]
> The backend answers 204 even for events it drops. It drops a bundle when its index was already
> used, and holds back all events of an app instance until it receives `firstOpen()`.

## DebugView

Set `isDebugModeEnabled` to see events in
[DebugView](https://firebase.google.com/docs/analytics/debugview). Debug events are left out of the
reports.

```swift
analytics.isDebugModeEnabled = true
```

## Custom Event

```swift
try await analytics.log(
  eventName: "custom_event",
  parameters: [
    "id": "item-id",
    "name": "item-name",
  ]
)
```

## Application

```swift
try await analytics.appOpen()
try await analytics.tutorialBegin()
try await analytics.tutorialComplete()
try await analytics.signUp(method: "email")
try await analytics.login(method: "Google")
try await analytics.screenView(name: "TopView", className: "TopView")
try await analytics.search(term: "Search Item")
try await analytics.viewSearchResults(term: "Search Item")
try await analytics.selectContent(itemId: "item-id", contentType: "article")
try await analytics.share(method: "Twitter", itemId: "item-id", contentType: "article")
try await analytics.joinGroup(groupId: "group-id")
try await analytics.viewItem(items: [
  Item(id: "SKU_1", name: "Item1")
])
```

## Shopping

```swift
let items = [
  Item(id: "SKU_1", name: "Item1", price: Price(currency: .usd, value: 9.99), quantity: 1),
  Item(id: "SKU_2", name: "Item2", price: Price(currency: .usd, value: 19.99), quantity: 1),
]
let total = Price(currency: .usd, value: 29.98)

try await analytics.viewItemList(items: items, itemListName: "Recommended")
try await analytics.selectItem(items: [items[0]], itemListName: "Recommended")
try await analytics.addToWishlist(items: [items[0]], price: items[0].price)
try await analytics.addToCart(items: items, price: total)
try await analytics.viewCart(items: items, price: total)
try await analytics.removeFromCart(items: [items[1]], price: items[1].price)
try await analytics.beginCheckout(items: items, coupon: "DISCOUNT", price: total)
try await analytics.addShippingInfo(coupon: "DISCOUNT", shippingTier: "Standard", price: total, items: items)
try await analytics.addPaymentInfo(coupon: "DISCOUNT", paymentType: "Visa", price: total, items: items)
try await analytics.purchase(
  transactionId: "T_12345",
  coupon: "DISCOUNT",
  tax: 2.0,
  price: total,
  shipping: 5.0,
  items: items
)
try await analytics.refund(transactionId: "T_12345", price: total, items: items)
```

## Promotion

```swift
try await analytics.viewPromotion(promotionId: "P_1", promotionName: "Summer Sale", items: [])
try await analytics.selectPromotion(promotionId: "P_1", promotionName: "Summer Sale", items: [])
```

## Lead

```swift
try await analytics.generateLead(price: Price(currency: .usd, value: 10))
try await analytics.qualifyLead(price: Price(currency: .usd, value: 10))
try await analytics.workingLead(leadStatus: "Started conversations")
try await analytics.closeConvertLead(price: Price(currency: .usd, value: 10))
try await analytics.closeUnConvertLead(reason: "Never responded")
try await analytics.disqualifyLead(reason: "Not a fit")
```

## Advertising

```swift
try await analytics.adImpression(
  platform: "AdMob",
  format: "Banner",
  source: "AdMob",
  unitName: "Top Banner",
  price: Price(currency: .usd, value: 0.01)
)
```

## Game

```swift
try await analytics.levelStart(levelName: "First Stage")
try await analytics.levelUp(level: 2, character: "Hero")
try await analytics.levelEnd(levelName: "First Stage", success: true)
try await analytics.postScore(score: 100, level: 2)
try await analytics.unlockAchievement(achievementId: "first_achievement")
```

## Virtual Currency

```swift
try await analytics.earnVirtualCurrency(currencyName: "Coins", value: 100)
try await analytics.spendVirtualCurrency(itemName: "Shield", currencyName: "Coins", value: 10)
```
