# VYBE Cabs – Android apps

The rider and driver apps of VYBE Cabs, built into APK files by GitHub.

## Get the APKs

Every change pushed to `main` builds both apps (about 10 minutes). When it is done:

1. Open **Releases** (on the repository page) and pick the newest **APKs – build N**.
2. Download `VYBE-Cabs-Rider-v….apk` or `VYBE-Cabs-Driver-v….apk` on the Android phone and open it. Allow installing from this source when the phone asks.

While a build runs, its progress is under **Actions**. Each build is also kept there for 30 days.

## Server address

The apps connect to the address in `ci/api_url.txt` (now `https://vybetechno.com/cabs/api/v1`).
To build for another address without changing the file: **Actions → Build APKs → Run workflow**, and type the address.

## Signing

These APKs are signed with a test key. That is fine for testing and for sharing with your drivers, but the Play Store needs your own upload key. Phones that have a test-key build must uninstall it before installing a Play Store build.

## Files

- `rider_app/`, `driver_app/` – the app code (`lib/`, `pubspec.yaml`) and each app's own build guide (`README.md`)
- `ci/prepare_android.py` – fills in the Android project the way the app guides describe (permissions, app name, minimum Android version, Razorpay rules, icons)
- `ci/icons/` – the launcher icons (`ci/make_icons.py` made them from the web app icon)
- `.github/workflows/build-apk.yml` – the build itself

VYBE Technologies · vybetechno.com
