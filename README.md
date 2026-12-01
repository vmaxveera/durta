# DURTA – Android apps

The DURTA passenger app (**DURTA**) and driver app (**DURTA Driver**), built into APK files by GitHub.
DURTA runs on VYBE Cabs by VYBE Technologies.

## Get the APKs and the source code

Every change pushed to `main` builds both apps (about 10 minutes). When it is done:

1. Open **Releases** (on the repository page) and pick the newest **DURTA apps – build N**.
2. Download `DURTA-v….apk` (passengers) or `DURTA-Driver-v….apk` (drivers) on the Android phone and open it. Allow installing from this source when the phone asks.
3. `DURTA-source-v….zip` is the complete source code, with the Android project ready to open in Android Studio. Its `README.md` explains how to build and publish.

While a build runs, its progress is under **Actions**. Each build is also kept there for 30 days.

## Server address

The apps connect to the address in `ci/api_url.txt` (now `https://durta.in/api/v1`).
To build for another address without changing the file: **Actions → Build APKs → Run workflow**, and type the address.

## Signing

Without a key of your own, every build is signed with a new test key, so a phone must uninstall the old version before installing a new one.
To sign every build with your own key (needed for the Play Store, and to update without uninstalling), add the repository secrets `ANDROID_KEYSTORE_BASE64` and `ANDROID_KEYSTORE_PASSWORD` – see `ci/SOURCE_README.md`. The summary of each build under **Actions** shows which certificate signed it.

## Files

- `rider_app/`, `driver_app/` – the app code (`lib/`, `pubspec.yaml`), the brand (`lib/brand.dart`, `assets/brand/`) and each app's own guide (`README.md`)
- `ci/prepare_android.py` – sets up the Android project after `flutter create` (permissions, app name, minimum Android version, signing, Razorpay rules, icons)
- `ci/use_signing_key.sh` – signs the build with the key in the repository secrets, if there is one
- `ci/icons/` – the launcher icons and launch screen of each app
- `ci/brand/` – the DURTA logo as SVG and the Play Store icons
- `ci/SOURCE_README.md` – the guide inside the source zip
- `.github/workflows/build-apk.yml` – the build itself

VYBE Technologies · vybetechno.com
