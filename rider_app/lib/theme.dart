import 'package:flutter/material.dart';
import 'brand.dart';
import 'i18n.dart';

// the brand's colours (brand.dart)
const Color kInk = kBrandDark;
const Color kYellow = kBrandAccent;
const Color kPaper = kBrandPaper;
const Color kMute = Color(0xFF6F6C7A);
const Color kLine = Color(0xFFE6E3DC);
const Color kGreen = Color(0xFF1A7F4B);
const Color kRed = Color(0xFFC0362C);

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: kYellow, brightness: Brightness.light).copyWith(
    primary: kInk,
    onPrimary: Colors.white,
    secondary: kYellow,
    onSecondary: kInk,
    surface: Colors.white,
    onSurface: kInk,
    error: kRed,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: kPaper,
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: kYellow,
        foregroundColor: kInk,
        disabledBackgroundColor: kLine,
        minimumSize: const Size.fromHeight(52),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: kInk,
        minimumSize: const Size.fromHeight(48),
        side: const BorderSide(color: kLine),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
  );
}

InputDecoration fieldDeco(String label, {String? hint, String? prefix}) => InputDecoration(
      labelText: tr(label),
      hintText: hint == null ? null : tr(hint),
      prefixText: prefix,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kLine)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kLine)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kYellow, width: 2)),
    );

/// White rounded panel used all over the app.
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16)});

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kLine)),
        child: child,
      );
}

void toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(tr(message)), behavior: SnackBarBehavior.floating));
}

IconData vehicleIcon(String icon) {
  switch (icon) {
    case 'bike':
      return Icons.two_wheeler;
    case 'auto':
      return Icons.electric_rickshaw;
    case 'sedan':
      return Icons.local_taxi;
    case 'suv':
      return Icons.airport_shuttle;
    case 'parcel':
      return Icons.inventory_2_outlined;
    case 'driver': // v2.1 Call Driver: a driver for the customer's own car
      return Icons.airline_seat_recline_normal;
    default:
      return Icons.directions_car;
  }
}
