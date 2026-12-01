# DURTA apps – source code

The complete source code of the two DURTA apps, ready to open in Android Studio and build.
DURTA runs on VYBE Cabs by VYBE Technologies, so the guides inside each app folder use the name VYBE Cabs.

| Folder | App | Name on the phone | App ID |
|---|---|---|---|
| `rider_app/` | Passenger app | DURTA | `com.vybetechno.vybe_cabs_rider` |
| `driver_app/` | Driver app | DURTA Driver | `com.vybetechno.vybe_cabs_driver` |

Both apps connect to `https://durta.in/api/v1`.

## What's inside

- **`rider_app/`, `driver_app/`** – Flutter projects: the app code (`lib/`), the logos (`assets/brand/`), the package versions they were built with (`pubspec.yaml`, `pubspec.lock`) and the **Android project, already set up** (`android/`: permissions, app name, launcher icons, launch screen, Razorpay rules). The apps run on Android 7.0 and newer.
- **`ci/brand/`** – the DURTA logo as SVG and the 512 px icons for the Play Store listing.
- **`ci/icons/`** – the launcher icons and launch screen of each app (already copied into `android/`).
- **`ci/prepare_android.py`**, **`.github/workflows/build-apk.yml`** – the GitHub build (see the end).

## Build the APKs on your computer

You need Flutter 3.50 or newer (stable channel; these were built with 3.50.1), Android Studio with the Android SDK, and Java 17 or newer.

```bash
cd rider_app
flutter pub get
flutter build apk --release
```

The APK is `rider_app/build/app/outputs/flutter-apk/app-release.apk`. Do the same in `driver_app`.
You can also open `rider_app` or `driver_app` in Android Studio (**File → Open**) and press **Run** with a phone connected.

To use another server, change `kApiBaseUrl` in `lib/brand.dart`, or build with
`flutter build apk --release --dart-define=API_BASE_URL=https://example.com/api/v1`.

## Change the brand

- **`lib/brand.dart`** – the app name, the three colours, the logo files and the server.
- **`assets/brand/`** – `logo_on_dark.png` (splash screen) and `logo_on_light.png` (login screen). Keep the file names.
- **`android/app/src/main/res/`**
  - `mipmap-*/` – the launcher icon (`ic_launcher.png`, plus the foreground, background and monochrome layers for Android 8 and newer).
  - `drawable-xxxhdpi/splash_logo.png` and `values/splash_colors.xml` – the screen shown while the app starts.
- **The name on the phone** – `android:label` in `android/app/src/main/AndroidManifest.xml`.
- **The app ID** – `applicationId` in `android/app/build.gradle.kts`. Choose the final ID before the first Play Store upload; it cannot change afterwards.

## Your own signing key (Play Store, and updates without uninstalling)

Without a key, release builds use a debug key. That is fine for testing, but the Play Store needs your own upload key, and a phone only installs an update signed with the same key as the installed app.

1. Make the key once and keep it safe; losing it means you cannot update the app:
   ```bash
   keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. Put `upload-keystore.jks` in `android/app/` of each app, and create `android/key.properties`:
   ```
   storePassword=your-keystore-password
   keyPassword=your-key-password
   keyAlias=upload
   storeFile=upload-keystore.jks
   ```
3. Build: `flutter build appbundle --release` for the Play Store (`build/app/outputs/bundle/release/app-release.aab`), or `flutter build apk --release`.

`android/app/build.gradle.kts` already uses `key.properties` when it exists. Never put the key or `key.properties` in a public repository.

## Push notifications

Off by default (`enablePush = false` in `lib/config.dart`); the apps work fully without them. To turn them on, follow **Push notifications** in each app's `README.md` (a Firebase project and `google-services.json`).

## iOS

These folders contain the Android project only. On a Mac, run `flutter create --platforms ios .` in an app folder, then follow **iOS settings** in its `README.md`.

## Build on GitHub instead

1. Put the files of this folder (`rider_app/`, `driver_app/`, `ci/`, `.github/`) in a GitHub repository and push to `main`.
2. **Actions** builds both apps (about 10 minutes) and publishes a release with the two APKs and this source zip.

`ci/api_url.txt` sets the server for these builds. To sign them with your own key, add these repository secrets (**Settings → Secrets and variables → Actions**):

| Secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | the keystore as text: `base64 -w 0 upload-keystore.jks` |
| `ANDROID_KEYSTORE_PASSWORD` | the keystore password |
| `ANDROID_KEY_ALIAS` | only if the alias is not `upload` |
| `ANDROID_KEY_PASSWORD` | only if the key password differs from the keystore password |

The build summary on GitHub shows which certificate signed each APK.

`ci/prepare_android.py` sets up the Android project after `flutter create` (running it again on these folders changes nothing), and `ci/use_signing_key.sh` turns the secrets into `key.properties`.

VYBE Technologies · vybetechno.com
