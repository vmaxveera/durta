import 'brand.dart';

/// Your backend API address is kApiBaseUrl in brand.dart (with the app's name and logo). Use the same address as the rider app.
/// It can also be given when building, without editing any file:
///   flutter build apk --dart-define=API_BASE_URL=https://yourdomain.com/api/v1
const String apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: kApiBaseUrl);

/// Set to true only AFTER you have added the Firebase files to the project
/// (android/app/google-services.json and ios/Runner/GoogleService-Info.plist).
/// With false the app still works while it is open; push is what wakes a driver
/// when the phone is locked, so turn it on before real use.
const bool enablePush = false;

/// Public website pages (Terms, Privacy...) live next to the API.
String pageUrl(String slug) => '${apiBaseUrl.replaceFirst(RegExp(r'/api/v1$'), '')}/page.php?slug=$slug';
