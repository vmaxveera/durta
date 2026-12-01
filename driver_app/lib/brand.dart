import 'package:flutter/material.dart';

// ---- DURTA: the app's name, colours, logo and server ----
// To change the branding: edit this file, replace the two images in assets/brand/ (keep the file names),
// and replace the launcher icons in android/app/src/main/res/mipmap-*.

/// The app's name, shown on the phone and inside the app.
const String kAppName = 'DURTA Driver';

/// The brand on its own, used in sentences ("Your ... parcel is on the way") when the server does not send one.
const String kBrandName = 'DURTA';

/// The company shown under the version number in Account.
const String kCompany = 'VYBE Technologies';

/// The DURTA server: the backend's address plus /api/v1 (https, no slash at the end).
/// Building with --dart-define=API_BASE_URL=... overrides it.
const String kApiBaseUrl = 'https://durta.in/api/v1';

/// Brand colours: navy (text, the splash screen), amber (buttons, highlights), a cool light grey (screen background).
const Color kBrandDark = Color(0xFF0B1F3A);
const Color kBrandAccent = Color(0xFFFFB400);
const Color kBrandPaper = Color(0xFFF3F6FA);

/// The DURTA logo on the navy splash screen and on the light login screen.
const String kLogoOnDark = 'assets/brand/logo_on_dark.png';
const String kLogoOnLight = 'assets/brand/logo_on_light.png';
