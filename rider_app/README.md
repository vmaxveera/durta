# VYBE Cabs – Rider app (Stage 2)

Flutter app for Android and iOS. Talks to the Stage 1 backend. By VYBE Technologies.

> This code was written without a Flutter compiler available, so it has **not been built or run yet**.
> Expect to fix a few small errors on the first `flutter run`. Send me the error text and I will correct it.

## New in v2.1.1

- **Your own brand in one place.** The app's name, colours, logo and server address are in `lib/brand.dart`, and the logo images are in `assets/brand/`. The splash and login screens show the logo image, and the app's colours come from the brand. Nothing else in the code names the brand.

## Your own brand

1. **`lib/brand.dart`:**
   - `kAppName` is the name inside the app and on the phone. `kBrandName` is the brand used in sentences, and `kCompany` the company under the version number.
   - `kApiBaseUrl` is your server.
   - The three colours: dark (text, the splash screen), accent (buttons) and paper (the screen background).
2. **`assets/brand/`:**
   - `logo_on_dark.png` is shown on the dark splash screen, and `logo_on_light.png` on the light login screen.
   - Use transparent PNGs about 1100 px wide, and keep the file names.
3. **Android name and icons:**
   - The name on the phone is `android:label` in `android/app/src/main/AndroidManifest.xml`.
   - The launcher icons are in `android/app/src/main/res/mipmap-*/`.

## New in v2.1.0

- **Call Driver** (`lib/screens/call_driver.dart`): a driver for the rider's own car. The home screen's second row has Call Driver, Rental and Outstation. The rider chooses by the hour, one way or outstation, then their car: type, manual or automatic, and optionally the model and number. The last car is filled in again next time.
- The booking screen shows the hours, the one-way price (including the driver's way back) or the outstation days with food and stay. The ride screen shows "Driving your car" with the car, and a person on the map until the trip starts. There is no "end ride here" for these trips.
- Tamil: `{n}` in the dictionary now only matches a number, so an entry like "{n} day" no longer changes a whole sentence that ends in "day".
- Needs the v2.1.0 backend. With an older backend the Call Driver tile simply does not appear.

## New in v2.0.0

- **Rentals.** A Rental tile on the home screen books a car by the hour from the pickup point: choose a package ("4 hr · 40 km"), see the rates for extra km and time, and book. The ride screen shows the package, and the map stays on the pickup point.
- **Outstation trips.** An Outstation tile: pick the destination, then one way or a round trip of 1 to 7 days. The price says what it includes (km charged, the driver allowance) and that tolls and parking are paid on the way.
- **Chat with the driver** (`lib/screens/chat.dart`): a chat button with an unread count next to the driver's details while the ride is on, quick replies, and new messages every few seconds.
- **Invite friends** (`lib/screens/invite.dart`): Account shows the rider's invite code with Copy and WhatsApp buttons, and a box to enter a friend's code before the first ride.
- Needs the v2.0.0 backend. With an older backend the new tiles, chat and invite card simply do not appear.

## New in v1.9.2

- The server address can be given when building, without editing `lib/brand.dart`: `flutter build apk --dart-define=API_BASE_URL=https://yourdomain.com/vybecabs/api/v1`.
- Map tile requests carry the app's real package name.
- The end-ride reasons list no longer uses a Flutter widget (`RadioListTile` with `groupValue`) that newer Flutter versions are phasing out.

## New in v1.9.1

- Map fixes: tile addresses with `{s}` (a/b/c servers, used by some providers) now work, tiles that failed load again when they come back into view, and failures are written to the debug console (`Map tile failed: …`).
- Tile requests identify the app (`com.vybetechno.vybe_cabs_rider`), as OpenStreetMap and other providers ask.
- Works with any backend from v1.4 on; the map settings come from Admin → Settings → Maps.

## New in v1.9

- **English / தமிழ்**: choose on the login screen or in Account. The app restarts in the chosen language. Texts come from the server (Admin → Translations), so Tamil wording can be corrected without a new app release.
- The price screen shows peak or night pricing by name (for example *⚡ Evening peak*), and the trip summary shows its amount. Choosing *Later* prices the ride for its pickup time.
- Needs backend v1.9 or newer for these; works with older backends in English.

## New in v1.8

- **Popular areas**: the place search shows the areas the admin picked (Admin → Areas) before the rider types, for one-tap pickup or drop.
- The price screen shows area charges included in the fare (for example an airport pickup fee).
- Maps follow the admin's map choice (OpenStreetMap or Google) and show the right map credit.
- Needs backend v1.8 or newer for these; works with older backends without them.

## New in v1.7

- **Share trip** during a ride: WhatsApp, a text to a trusted contact, or copy the link. Family follow the trip live on a web page.
- **Trusted contacts** in Account (up to 3). SOS texts them the live trip when the server has an SMS route set up.
- Needs backend v1.7 or newer.

## New in v1.5

- **Ride PIN** in Account: change it, get a new random one, or switch to a new OTP for every ride. The ride screen says when the code is your PIN.
- **End ride here** during a trip, with a reason. The fare is charged for the distance covered. After a breakdown, one tap books another ride to the same place.
- Needs backend v1.5 or newer.

## New in v1.4

- **Book for later**: on the price screen choose *Later* and pick a date and time. The booking shows under My rides, where it can be cancelled free.
- **Cancellation fee**: the Cancel button shows the fee once the driver is well on the way; the fee is added to the next ride.
- **Waiting charge** and earlier dues are shown on the ride screen when they apply.
- Needs backend v1.4 or newer.

## New in v1.1 – service modules

- The home screen shows one tile per service that is switched on in the admin panel: **Cab, Auto, Bike, Parcel**. Switch one off in the admin and its tile disappears the next time the app starts.
- **Parcel**: choose where to deliver, enter the receiver's name and mobile number and what you are sending, pick a price, book. The sender gets a *pickup OTP* (told to the delivery partner at handover) and a *delivery OTP* (the receiver must tell it to the delivery partner). A button opens the SMS app to send the delivery OTP to the receiver.
- Needs backend v1.1 or newer.

## What you need

- Flutter 3.27 or newer (`flutter --version`), Android Studio, and for iOS a Mac with Xcode (or Codemagic)
- The Stage 1 backend installed on an **https** address

## 1. Create the platform folders

This zip contains `lib/` and `pubspec.yaml` only. Generate the Android and iOS projects around them:

```bash
cd rider_app
flutter create --org com.vybetechno --project-name vybe_cabs_rider --platforms android,ios .
flutter pub get
```

Your app IDs become `com.vybetechno.vybe_cabs_rider`. Change `--org` if you want a different one – it cannot be changed after you publish.

## 2. Point the app at your server

Edit `lib/brand.dart`:

```dart
const String kApiBaseUrl = 'https://yourdomain.com/vybecabs/api/v1';
```

Change it there, or leave the file alone and give the address when building:
`flutter build apk --dart-define=API_BASE_URL=https://yourdomain.com/vybecabs/api/v1`

## 3. Android settings

**`android/app/src/main/AndroidManifest.xml`** – add inside `<manifest>` (above `<application>`):

```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
<queries>
    <intent><action android:name="android.intent.action.DIAL"/><data android:scheme="tel"/></intent>
    <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="https"/></intent>
    <intent><action android:name="android.intent.action.SENDTO"/><data android:scheme="mailto"/></intent>
    <intent><action android:name="android.intent.action.SENDTO"/><data android:scheme="sms"/></intent>
</queries>
```

In the same file set `android:label` on `<application>` to your app name (`kAppName` in `lib/brand.dart`).

**`android/app/build.gradle.kts`** (or `build.gradle`) – set the minimum Android version:

```kotlin
defaultConfig {
    minSdk = 23
}
```

**`android/app/proguard-rules.pro`** – create it with these lines (needed by Razorpay in release builds):

```
-keepattributes *Annotation*
-dontwarn com.razorpay.**
-keep class com.razorpay.** {*;}
-optimizations !method/inlining/
-keepclasseswithmembers class * {
  public void onPayment*(...);
}
```

## 4. iOS settings

**`ios/Runner/Info.plist`** – add inside the top `<dict>`:

```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>VYBE Cabs uses your location to set your pickup point and show nearby cabs.</string>
<key>LSApplicationQueriesSchemes</key>
<array><string>tel</string><string>mailto</string><string>sms</string></array>
<key>CFBundleDisplayName</key>
<string>VYBE Cabs</string>
```

**`ios/Podfile`** – set `platform :ios, '15.0'` at the top, then run `cd ios && pod install`.

## 5. Run it

```bash
flutter run
```

While **OTP demo mode** is on in the admin Settings, log in with any valid 10-digit number and OTP `123456`.

To test a full ride you need a driver. Until the driver app (Stage 3) is ready you can see the booking flow up to "Finding a driver"; it ends as "No drivers available" after 3 minutes.

## 6. Push notifications (optional, do it later)

The app works without push. To turn it on:

1. Create a Firebase project, add an Android app and an iOS app with your app IDs.
2. Run `dart pub global activate flutterfire_cli` then `flutterfire configure` in this folder (it places `google-services.json` and `GoogleService-Info.plist` and wires up Gradle).
3. iOS only: in Xcode add the **Push Notifications** capability and upload your APNs key in Firebase → Project settings → Cloud Messaging.
4. Set `enablePush = true` in `lib/config.dart`.
5. Paste the Firebase service-account JSON in the admin **Settings**.

Do not set `enablePush = true` before step 2 – the iOS app will crash at start without the Firebase file.

## 7. Release builds

```bash
flutter build appbundle --release     # Play Store (.aab) – set up a signing key first
flutter build apk --release           # APK for direct testing
flutter build ipa --release           # App Store (on a Mac)
```

Store listings need the public links from the admin **Pages** screen (Privacy Policy and Delete Account).

## Screens

| Screen | File |
|---|---|
| Splash, login routing | `lib/screens/splash.dart` |
| Mobile number + OTP | `lib/screens/login.dart` |
| Name / email | `lib/screens/profile_edit.dart` |
| Home map, pickup, nearby cabs, menu | `lib/screens/home.dart` |
| Address search and pick-on-map | `lib/screens/place_search.dart` |
| Parcel: receiver and contents (v1.1) | `lib/screens/parcel_details.dart` |
| Route, prices, payment, promo, book | `lib/screens/booking.dart` |
| Live ride, start OTP, SOS, pay, rate | `lib/screens/ride.dart` |
| Ride history | `lib/screens/history.dart` |
| Wallet and add money | `lib/screens/wallet.dart` |
| Account, pages, logout, delete account | `lib/screens/account.dart` |

Colours are in `lib/theme.dart` (`kInk` black, `kYellow` yellow).

## If something does not work

- **"No internet connection" on every call** – check `apiBaseUrl`, and that it opens in the phone's browser: `…/api/v1/config` should show JSON.
- **Login works but every next call says "Please log in"** – the server is dropping the `Authorization` header. Make sure `api/.htaccess` was uploaded.
- **Profile save or delete account fails with 403/405** – some shared hosts block PUT and DELETE requests (ModSecurity). Ask the host to allow them for the `/api/` folder.
- **Map is blank** – the tile address in Admin → Settings → Maps is wrong or the provider is blocking you. Open **Admin → Settings → Check maps**: it tests the tile server from your server and says what to change. In debug builds, `flutter run` prints `Map tile failed: …` with the reason.
