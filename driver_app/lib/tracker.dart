import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'brand.dart';
import 'i18n.dart';

/// Follows the driver's GPS position while they are online or on a trip.
/// On Android it runs as a foreground service (a permanent notification), so the phone keeps sharing
/// location when the app is behind another app or the screen is off. On iOS it uses background location.
class Tracker {
  static StreamSubscription<Position>? _sub;
  static LatLng? last;
  static int heading = 0;

  static bool get running => _sub != null;

  /// Asks for location permission if needed. Returns false if location is off or refused.
  static Future<bool> ensurePermission() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return false;
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) {
        p = await Geolocator.requestPermission();
      }
      return p == LocationPermission.always || p == LocationPermission.whileInUse;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> start() async {
    if (_sub != null) return true;
    if (!await ensurePermission()) return false;

    LocationSettings settings;
    if (defaultTargetPlatform == TargetPlatform.android) {
      settings = AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
        intervalDuration: const Duration(seconds: 4),
        foregroundNotificationConfig: ForegroundNotificationConfig(
          notificationTitle: tr(kAppName),
          notificationText: tr('You are online. Your location is shared to get rides.'),
          enableWakeLock: true,
        ),
      );
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      settings = AppleSettings(
        accuracy: LocationAccuracy.high,
        activityType: ActivityType.automotiveNavigation,
        distanceFilter: 5,
        pauseLocationUpdatesAutomatically: false,
        showBackgroundLocationIndicator: true,
        allowBackgroundLocationUpdates: true,
      );
    } else {
      settings = LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 5);
    }

    _sub = Geolocator.getPositionStream(locationSettings: settings).listen(_onPosition, onError: (_) {});
    try {
      _onPosition(await Geolocator.getCurrentPosition().timeout(const Duration(seconds: 15)));
    } catch (_) {
      // the stream will deliver a position shortly
    }
    return true;
  }

  static void _onPosition(Position p) {
    last = LatLng(p.latitude, p.longitude);
    if (p.heading.isFinite && p.heading >= 0) {
      heading = p.heading.round() % 360;
    }
  }

  static void stop() {
    _sub?.cancel();
    _sub = null;
  }
}
