/// ---- The only file you must edit before building ----

/// Your backend API address (the folder where you uploaded the backend, plus /api/v1).
/// Must be https and must NOT end with a slash. Use the same address as the rider app.
/// It can also be given when building, without editing this file:
///   flutter build apk --dart-define=API_BASE_URL=https://yourdomain.com/api/v1
const String apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'https://yourdomain.com/vybecabs/api/v1');

/// Set to true only AFTER you have added the Firebase files to the project
/// (android/app/google-services.json and ios/Runner/GoogleService-Info.plist).
/// With false the app still works while it is open; push is what wakes a driver
/// when the phone is locked, so turn it on before real use.
const bool enablePush = false;

/// Public website pages (Terms, Privacy...) live next to the API.
String pageUrl(String slug) => '${apiBaseUrl.replaceFirst(RegExp(r'/api/v1$'), '')}/page.php?slug=$slug';
