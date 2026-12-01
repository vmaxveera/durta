# VYBE Cabs – Driver app (Stage 3)

Flutter app for Android and iOS, for drivers and parcel delivery partners. Needs backend v1.4 or newer (v1.8 for GST lines, v1.9 for payouts and Tamil). By VYBE Technologies.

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

- **Call drivers** sign up by choosing **Call Driver** instead of a vehicle: no vehicle number, and only driving licence, ID proof and a photo. They switch on "I can drive automatic (gearless) cars" if they can, during sign-up or later in Account. Jobs for automatic cars only go to these drivers.
- Call driver jobs say "New call driver job" and show the customer's car ("Sedan · Automatic · Honda City · TN38AB1234"), the hours or days, and what the fare includes. The trip screen says "Driving the customer's car". There is no breakdown button, because it is the customer's car.
- Tamil: `{n}` in the dictionary now only matches a number.
- Needs the v2.1.0 backend.

## New in v2.0.0

- **Rental and outstation offers.** Offers say "New rental" or "New outstation trip", with the package ("4 hr · 40 km") or the days. During the trip the driver sees the km driven (measured from GPS for the rental extra charge).
- Rentals and outstation trips cannot be ended halfway, so the breakdown option is offered only on city rides.
- **Chat with the rider** (`lib/screens/chat.dart`) from the pickup card and during the trip, with quick replies and an unread count.
- **Invite drivers** (`lib/screens/invite.dart`): the driver's invite code in Account and on the signup screens; the inviter is paid once the new driver completes the number of rides set by the admin.
- Fixed: the text-field helper in `lib/theme.dart` would not have compiled.
- Needs the v2.0.0 backend. With an older backend the chat and invite card simply do not appear.

## New in v1.9.2

- The server address can be given when building, without editing `lib/brand.dart`: `flutter build apk --dart-define=API_BASE_URL=https://yourdomain.com/vybecabs/api/v1`.
- Map tile requests carry the app's real package name.
- The guide below now includes the Razorpay rules for release builds (`android/app/proguard-rules.pro`).

## New in v1.9.1

- Map fixes: tile addresses with `{s}` (a/b/c servers, used by some providers) now work, tiles that failed load again when they come back into view, and failures are written to the debug console (`Map tile failed: …`).
- Tile requests identify the app (`com.vybetechno.vybe_cabs_driver`), as OpenStreetMap and other providers ask.
- Works with any backend from v1.4 on; the map settings come from Admin → Settings → Maps. If the map stays blank, open Admin → Settings → **Check maps**.

## New in v1.9

- **Pay dues / Get paid** (Earnings → button under the wallet): pay commission owed from cash trips by UPI/card, or add a UPI ID or bank account and ask for the money in the wallet. Payout history shows paid and declined requests with the reference number.
- **English / தமிழ்**: choose on the login screen or in Account; the "You are online" notification follows the language too.
- Needs backend v1.9 or newer.

## New in v1.8

- **GST on commission**: when the admin sets a GST rate, the trip summary shows commission + GST, earnings show commission including GST, and the wallet shows a separate *GST on commission* line. Offers already show the earning after GST.
- Maps follow the admin's map choice (OpenStreetMap or Google) and show the right map credit.

## New in v1.6

- **Passes** (menu): buy a day or week pass from the wallet or by UPI/card, see when the current pass ends. No commission while a pass is active.
- The home screen shows the pass status, and a *Buy a pass* button when the driver's service requires one.
- Needs backend v1.6 or newer.
- New package `razorpay_flutter`: add the same `android/app/proguard-rules.pro` lines as the rider app (see its README) before a release build.

## New in v1.5

- The trip can only start at the pickup point (within 200 m by default); the app shows the distance if the driver is too far.
- **Vehicle broke down? End trip here** during a trip: the rider pays for the distance covered.
- If the rider ends the trip early, the app shows it straight away with the amount to collect.
- Needs backend v1.5 or newer.

## New in v1.4

- At the pickup, the driver sees the waiting rule (free minutes, then a charge per minute).
- **Rider did not come**: after the waiting time the driver can end the trip and is paid the cancellation fee.
- The trip summary shows any waiting charge included in the earning.
- Needs backend v1.6 or newer.

## What it does

- Login with mobile number and OTP
- Sign-up: name, vehicle type and number, document photos (camera or gallery), send for approval
- "Under review" and "needs changes" screens, with the admin's note
- Go online / offline; location is shared while online, also when the app is in the background
- Ride and parcel requests with a countdown, sound and vibration; accept or reject
- Trip flow: navigate to pickup (opens Google Maps), I have arrived, start with the rider's OTP, end trip
- Parcel flow: pickup OTP from the sender, call the receiver, delivery OTP from the receiver
- After the trip: how much cash to collect (or "paid in the app"), "took cash instead" for failed online payments, rate the rider
- Earnings for today / week / month, commission wallet and its history
- Trip history, parcel jobs on/off, SOS button during trips, logout, delete account

## 1. Create the platform folders

This zip contains `lib/` and `pubspec.yaml` only:

```bash
cd driver_app
flutter create --org com.vybetechno --project-name vybe_cabs_driver --platforms android,ios .
flutter pub get
```

App ID: `com.vybetechno.vybe_cabs_driver` (a separate store listing from the rider app).

## 2. Point the app at your server

Edit `lib/brand.dart` and use the same address as the rider app:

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
<uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
<uses-permission android:name="android.permission.FOREGROUND_SERVICE_LOCATION"/>
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
<uses-permission android:name="android.permission.WAKE_LOCK"/>
<queries>
    <intent><action android:name="android.intent.action.DIAL"/><data android:scheme="tel"/></intent>
    <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="https"/></intent>
</queries>
```

Set `android:label` on `<application>` to your app name (`kAppName` in `lib/brand.dart`).

**`android/app/build.gradle.kts`** (or `build.gradle`): `minSdk = 23`.

**`android/app/proguard-rules.pro`** – create it with these lines (Razorpay, used to pay dues, needs them in release builds):

```
-keepattributes *Annotation*
-dontwarn com.razorpay.**
-keep class com.razorpay.** {*;}
-optimizations !method/inlining/
-keepclasseswithmembers class * {
  public void onPayment*(...);
}
```

While the driver is online, Android shows a permanent notification ("You are online..."). That notification is what lets the app keep sharing location in the background; do not remove it.

## 4. iOS settings

**`ios/Runner/Info.plist`** – add inside the top `<dict>`:

```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>VYBE Cabs Driver uses your location to send you nearby rides and show riders where you are.</string>
<key>NSLocationAlwaysAndWhenInUseUsageDescription</key>
<string>VYBE Cabs Driver shares your location while you are online, even when the app is in the background, so riders can track their trip.</string>
<key>UIBackgroundModes</key>
<array><string>location</string></array>
<key>NSCameraUsageDescription</key>
<string>Take photos of your licence and vehicle documents.</string>
<key>NSPhotoLibraryUsageDescription</key>
<string>Choose photos of your licence and vehicle documents.</string>
<key>LSApplicationQueriesSchemes</key>
<array><string>tel</string><string>comgooglemaps</string></array>
<key>CFBundleDisplayName</key>
<string>VYBE Driver</string>
```

**`ios/Podfile`**: `platform :ios, '15.0'`, then `cd ios && pod install`.

## 5. Try a full ride

1. In the admin panel keep **OTP demo mode** on (OTP is `123456`).
2. Driver phone: log in with one number, fill the sign-up, upload the three required documents, send for approval.
3. Admin panel → Drivers → open the driver → **Approve driver**.
4. Driver app: tap **Check status**, then **Go online**.
5. Rider phone (a different number): book a ride of the same vehicle type, with a pickup within 5 km of the driver.
6. Driver accepts → I have arrived → enters the OTP shown in the rider app → End trip.

Testing on one computer: run the rider app on one emulator and the driver app on another, and set both emulators to nearby GPS positions.

## 6. Push notifications (needed for real use)

While the app is open or in the background with the online notification, requests arrive by themselves. If Android kills the app or the phone is in deep sleep, only a push notification will alert the driver. Set it up the same way as the rider app:

1. Add Android and iOS apps for `com.vybetechno.vybe_cabs_driver` to the same Firebase project.
2. Run `flutterfire configure` in this folder.
3. iOS: add the Push Notifications capability and upload the APNs key.
4. Set `enablePush = true` in `lib/config.dart`.

## 7. Store review notes

- **Google Play** asks every app with background location to fill in a declaration and show a prominent in-app disclosure. This app uses a foreground service with "while in use" permission, which is the lighter route, but you still need to declare the *Foreground service: location* use in the Play Console and describe it ("driver shares live location with the rider during trips").
- **Apple** will ask why background location is needed; answer the same way and mention the blue location indicator stays visible.
- Both stores need the Privacy Policy and Delete Account links from the admin **Pages** screen.

## Files

| Part | File |
|---|---|
| Sign-up, documents, waiting for approval | `lib/screens/onboarding.dart` |
| Map, online switch, requests, trip and parcel flow | `lib/screens/home.dart` |
| Earnings and wallet | `lib/screens/earnings.dart` |
| Trip history | `lib/screens/history.dart` |
| Account, parcel on/off, logout, delete | `lib/screens/account.dart` |
| GPS tracking in the background | `lib/tracker.dart` |

## Known limits

- The request alert uses the phone's system alert sound and vibration once a second. A louder custom ringtone needs an audio package and a sound file; say if you want it.
- Turn-by-turn navigation opens Google Maps. The in-app map shows positions only.
- Some phone brands (Xiaomi, Oppo, Vivo, Realme) stop background apps aggressively. Drivers on those phones should set the app's battery setting to "No restrictions".
