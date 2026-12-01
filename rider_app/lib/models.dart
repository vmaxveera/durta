import 'package:latlong2/latlong.dart';

import 'brand.dart';

double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
String? _s(dynamic v) => (v == null || '$v'.isEmpty) ? null : '$v';

/// A module the admin can switch on or off: Cab, Auto, Bike, Parcel.
class Service {
  final int id;
  final String slug, name, kind, icon;
  final String? description;

  Service.fromJson(Map<String, dynamic> j)
      : id = _i(j['id']),
        slug = '${j['slug']}',
        name = '${j['name']}',
        kind = '${j['kind'] ?? 'ride'}',
        icon = '${j['icon'] ?? 'car'}',
        description = _s(j['description']);

  bool get isParcel => kind == 'parcel';

  /// v2.1 Call Driver: a driver for the rider's own car
  bool get isCallDriver => kind == 'driver';
}

/// v2.1: the rider's own car, for a Call Driver booking ("Sedan · Manual · Swift Dzire · TN38AB1234").
class CarInfo {
  final String type, transmission;
  final String? typeLabel, model, number, label;

  CarInfo({required this.type, required this.transmission, this.typeLabel, this.model, this.number, this.label});

  CarInfo.fromJson(Map<String, dynamic> j)
      : type = '${j['type'] ?? ''}',
        typeLabel = _s(j['type_label']),
        transmission = '${j['transmission'] ?? ''}',
        model = _s(j['model']),
        number = _s(j['number']),
        label = _s(j['label']);

  /// The fields a booking sends.
  Map<String, dynamic> toBooking() => {'car_type': type, 'car_transmission': transmission, 'car_model': model ?? '', 'car_number': number ?? ''};
}

/// v2.1 Call Driver settings: which trips can be booked, outstation extras, car types to choose from.
class CallDriverConfig {
  final bool hourly, outstation;
  final double nightAllowance, returnPerKm;
  final List<MapEntry<String, String>> carTypes; // key -> label

  CallDriverConfig.fromJson(Map<String, dynamic>? j)
      : hourly = j?['hourly'] == true,
        outstation = j?['outstation'] == true,
        nightAllowance = _d(j?['night_allowance']),
        returnPerKm = _d(j?['return_per_km']),
        carTypes = ((j?['car_types'] as List?) ?? []).map((e) => MapEntry('${(e as Map)['key']}', '${e['label']}')).toList();
}

class AppConfig {
  final String appName, currency, supportPhone, supportEmail, sosPhone, tileUrl, mapProvider, mapAttribution, defaultLanguage;

  /// Languages riders/drivers can choose ({code, name}) and the dictionary version of each.
  final List<Map<String, String>> languages;
  final Map<String, String> i18nVersions;
  final LatLng defaultCenter;
  final bool onlinePayment;
  final List<Service> services;

  /// v2.0: rentals, outstation trips, chat with the driver, invite codes
  final bool rentals, outstation, chatEnabled, referralEnabled;

  /// v2.1: Call Driver
  final CallDriverConfig callDriver;

  AppConfig.fromJson(Map<String, dynamic> j)
      : appName = '${j['app_name'] ?? kBrandName}',
        currency = '${j['currency_symbol'] ?? '₹'}',
        supportPhone = '${j['support_phone'] ?? ''}',
        supportEmail = '${j['support_email'] ?? ''}',
        sosPhone = '${j['sos_phone'] ?? '112'}',
        tileUrl = '${j['tile_url'] ?? 'https://tile.openstreetmap.org/{z}/{x}/{y}.png'}',
        mapProvider = '${j['map_provider'] ?? 'osm'}',
        mapAttribution = '${j['map_attribution'] ?? '© OpenStreetMap contributors'}',
        defaultLanguage = '${j['default_language'] ?? 'en'}',
        languages = ((j['languages'] as List?) ?? []).map((e) => {'code': '${(e as Map)['code']}', 'name': '${e['name']}'}).toList(),
        i18nVersions = ((j['i18n_versions'] as Map?) ?? {}).map((k, v) => MapEntry('$k', '$v')),
        defaultCenter = LatLng(_d(j['map_default']?['lat']), _d(j['map_default']?['lng'])),
        onlinePayment = j['online_payment_enabled'] == true,
        rentals = j['trips']?['rental'] == true,
        outstation = j['trips']?['outstation'] == true,
        chatEnabled = j['chat_enabled'] == true,
        referralEnabled = j['referral_enabled'] == true,
        callDriver = CallDriverConfig.fromJson(j['call_driver'] as Map<String, dynamic>?),
        services = ((j['services'] as List?) ?? []).map((e) => Service.fromJson(e as Map<String, dynamic>)).toList();
}

class UserProfile {
  final int id;
  final String phone;
  final String? name, email;
  final double wallet, rating;

  /// Permanent ride PIN (null when this rider gets a new OTP every ride), and whether the rider may switch it.
  final String? ridePin;
  final bool usePin, pinChoice;

  /// v2.1: the car of the rider's last Call Driver booking, to fill in the next one
  final CarInfo? car;

  UserProfile.fromJson(Map<String, dynamic> j)
      : id = _i(j['id']),
        car = j['car'] is Map<String, dynamic> ? CarInfo.fromJson(j['car'] as Map<String, dynamic>) : null,
        phone = '${j['phone'] ?? ''}',
        name = _s(j['name']),
        email = _s(j['email']),
        wallet = _d(j['wallet_balance']),
        rating = _d(j['rating']),
        ridePin = _s(j['ride_pin']),
        usePin = j['use_pin'] == true,
        pinChoice = j['pin_choice'] == true;
}

class Place {
  final String address;
  final String? name;
  final LatLng point;
  Place({required this.address, required this.point, this.name});

  Place.fromJson(Map<String, dynamic> j)
      : address = '${j['address'] ?? ''}',
        name = _s(j['name']),
        point = LatLng(_d(j['lat']), _d(j['lng']));

  Map<String, dynamic> toJson() => {'lat': point.latitude, 'lng': point.longitude, 'address': address};

  /// Short label for buttons and lists.
  String get title => name ?? address.split(',').first.trim();
}

class FareOption {
  final int vehicleTypeId, capacity;
  final String name, icon, kind;
  final double fareBefore, discount, fare;
  final double? maxWeightKg;

  /// Peak or night pricing in force for this option (its name, e.g. "Evening peak"), or null.
  final String? surgeLabel;

  /// v2.0 rentals: the package to book, and the rates for time and km beyond it
  final int? packageId;
  final double? extraKmRate, extraHourRate;

  FareOption.fromJson(Map<String, dynamic> j)
      : vehicleTypeId = _i(j['vehicle_type_id']),
        packageId = j['package_id'] == null ? null : _i(j['package_id']),
        extraKmRate = j['extra_km_rate'] == null ? null : _d(j['extra_km_rate']),
        extraHourRate = j['extra_hour_rate'] == null ? null : _d(j['extra_hour_rate']),
        surgeLabel = j['surge'] is Map ? _s((j['surge'] as Map)['label']) : null,
        capacity = _i(j['capacity']),
        name = '${j['name']}',
        icon = '${j['icon']}',
        kind = '${j['kind'] ?? 'ride'}',
        maxWeightKg = j['max_weight_kg'] == null ? null : _d(j['max_weight_kg']),
        fareBefore = _d(j['fare_before_discount']),
        discount = _d(j['discount']),
        fare = _d(j['fare']);
}

class Estimate {
  final double km, minutes;
  final String? polyline, promoError;

  /// An unpaid cancellation fee from an earlier ride; it is added to whichever option is booked.
  final double previousDues;

  /// Fixed area extras already inside every fare, e.g. {'Chennai Airport pickup charge': 100}.
  final Map<String, double> areaCharges;
  final bool scheduleEnabled;
  final int scheduleMinMinutes, scheduleMaxDays;
  final List<FareOption> options;

  /// v2.0 rentals: the packages to choose from ({hours, km, label}) and the one priced
  final List<RentalSlot> packages;
  final RentalSlot? package;

  /// v2.0 outstation: kilometres charged, the driver allowance included, most days for a round trip
  final double? kmBilled;
  final double driverAllowance;
  final int maxDays;

  /// v2.1 Call Driver outstation: days charged, nights away (food and stay), the driver's way back
  final int daysBilled, nights;
  final double nightAllowance, returnFare;

  Estimate.fromJson(Map<String, dynamic> j)
      : km = _d(j['distance_km']),
        daysBilled = j['days_billed'] == null ? 1 : _i(j['days_billed']),
        nights = _i(j['nights'] ?? 0),
        nightAllowance = _d(j['night_allowance']),
        returnFare = _d(j['return_fare']),
        packages = ((j['packages'] as List?) ?? []).map((e) => RentalSlot.fromJson(e as Map<String, dynamic>)).toList(),
        package = j['package'] is Map<String, dynamic> ? RentalSlot.fromJson(j['package'] as Map<String, dynamic>) : null,
        kmBilled = j['km_billed'] == null ? null : _d(j['km_billed']),
        driverAllowance = _d(j['driver_allowance']),
        maxDays = j['max_days'] == null ? 7 : _i(j['max_days']),
        minutes = _d(j['duration_min']),
        polyline = _s(j['route_polyline']),
        promoError = _s(j['promo_error']),
        previousDues = _d(j['previous_dues']),
        areaCharges = j['area_charges'] is Map ? (j['area_charges'] as Map).map((k, v) => MapEntry('$k', _d(v))) : const {},
        scheduleEnabled = j['schedule']?['enabled'] == true,
        scheduleMinMinutes = _i(j['schedule']?['min_minutes_ahead'] ?? 30),
        scheduleMaxDays = _i(j['schedule']?['max_days'] ?? 7),
        options = ((j['options'] as List?) ?? []).map((e) => FareOption.fromJson(e as Map<String, dynamic>)).toList();
}

class RideDriver {
  final String name;
  final String? phone, vehicleNumber, vehicleModel, vehicleColor;
  final double rating;
  final LatLng? position;

  RideDriver.fromJson(Map<String, dynamic> j)
      : name = '${j['name'] ?? 'Driver'}',
        phone = _s(j['phone']),
        vehicleNumber = _s(j['vehicle_number']),
        vehicleModel = _s(j['vehicle_model']),
        vehicleColor = _s(j['vehicle_color']),
        rating = _d(j['rating']),
        position = (j['lat'] != null && j['lng'] != null) ? LatLng(_d(j['lat']), _d(j['lng'])) : null;
}

class ParcelInfo {
  final String receiverName, description;
  final String? receiverPhone, deliveryOtp;

  ParcelInfo.fromJson(Map<String, dynamic> j)
      : receiverName = '${j['receiver_name'] ?? ''}',
        description = '${j['description'] ?? ''}',
        receiverPhone = _s(j['receiver_phone']),
        deliveryOtp = _s(j['delivery_otp']);
}

/// A rental package choice: hours and km, e.g. "4 hr · 40 km".
class RentalSlot {
  final double hours;
  final int km;
  final String label;

  RentalSlot.fromJson(Map<String, dynamic> j)
      : hours = _d(j['hours']),
        km = _i(j['km']),
        label = '${j['label'] ?? ''}';

  bool same(RentalSlot? o) => o != null && (o.hours - hours).abs() < 0.01 && o.km == km;
}

/// v2.0: city ride, rental or outstation trip details.
class TripInfo {
  final String type;
  final String? label;
  final bool roundTrip;
  final int days;
  final double extraKmRate, extraHourRate, extra, actualKm, driverAllowance;

  /// v2.1 Call Driver outstation one way: the driver's way back
  final double returnFare;

  TripInfo.fromJson(Map<String, dynamic>? j)
      : type = '${j?['type'] ?? 'city'}',
        returnFare = _d(j?['return_fare']),
        label = _s(j?['label']),
        roundTrip = j?['round_trip'] == true,
        days = j?['days'] == null ? 1 : _i(j!['days']),
        extraKmRate = _d(j?['extra_km_rate']),
        extraHourRate = _d(j?['extra_hour_rate']),
        extra = _d(j?['extra']),
        actualKm = _d(j?['actual_km']),
        driverAllowance = _d(j?['driver_allowance']);

  bool get isRental => type == 'rental';
  bool get isOutstation => type == 'outstation';
}

class Ride {
  final int id;
  final String code, status, vehicleType, paymentMethod, paymentStatus, createdAt, kind, service;
  final ParcelInfo? parcel;
  final Place pickup, drop;
  final double km, minutes, fare, fareBefore, discount;
  final String? polyline, startOtp, cancelledBy;
  final bool rated;

  // v1.4: booking in advance, waiting charge, cancellation fee
  final String? scheduledAt;
  final double waitingCharge, previousDues, cancelFee, cancelFeeNow, waitPerMinute;

  /// v1.9: peak or night pricing included in the fare
  final String? surgeLabel;
  final double surgeAmount;
  final int waitFreeMinutes;
  final RideDriver? driver;

  // v1.5: permanent PIN and ending a trip early
  final bool otpIsPin, endedEarly;
  final String? endedBy, endReason, endReasonLabel;
  final double? kmCovered, originalFare;
  final LatLng? endPoint;

  /// v2.0: trip type, and chat with the driver (open while the ride is on; unread messages)
  final TripInfo trip;
  final bool chatOpen;
  final int chatUnread;

  /// v2.1 Call Driver: the rider's own car that the driver drives
  final CarInfo? car;

  Ride.fromJson(Map<String, dynamic> j)
      : id = _i(j['id']),
        car = j['car'] is Map<String, dynamic> ? CarInfo.fromJson(j['car'] as Map<String, dynamic>) : null,
        trip = TripInfo.fromJson(j['trip'] as Map<String, dynamic>?),
        chatOpen = j['chat']?['open'] == true,
        chatUnread = _i(j['chat']?['unread'] ?? 0),
        code = '${j['code']}',
        status = '${j['status']}',
        vehicleType = '${j['vehicle_type'] ?? ''}',
        paymentMethod = '${j['payment_method']}',
        paymentStatus = '${j['payment_status']}',
        createdAt = '${j['created_at'] ?? ''}',
        kind = '${j['kind'] ?? 'ride'}',
        service = '${j['service'] ?? ''}',
        parcel = j['parcel'] is Map<String, dynamic> ? ParcelInfo.fromJson(j['parcel'] as Map<String, dynamic>) : null,
        pickup = Place.fromJson(j['pickup'] as Map<String, dynamic>),
        drop = Place.fromJson(j['drop'] as Map<String, dynamic>),
        km = _d(j['distance_km']),
        minutes = _d(j['duration_min']),
        fare = _d(j['fare']),
        fareBefore = _d(j['fare_before_discount']),
        discount = _d(j['discount']),
        polyline = _s(j['route_polyline']),
        startOtp = _s(j['start_otp']),
        cancelledBy = _s(j['cancelled_by']),
        rated = j['rated'] == true,
        scheduledAt = _s(j['scheduled_at']),
        waitingCharge = _d(j['waiting_charge']),
        surgeLabel = j['surge'] is Map ? _s((j['surge'] as Map)['label']) : null,
        surgeAmount = j['surge'] is Map ? _d((j['surge'] as Map)['amount']) : 0,
        previousDues = _d(j['previous_dues']),
        cancelFee = _d(j['cancel_fee']),
        cancelFeeNow = _d(j['cancel_fee_now']),
        waitPerMinute = _d(j['waiting']?['per_minute']),
        waitFreeMinutes = _i(j['waiting']?['free_minutes']),
        otpIsPin = j['otp_is_pin'] == true,
        endedEarly = j['ended_early'] == true,
        endedBy = _s(j['ended_by']),
        endReason = _s(j['end_reason']),
        endReasonLabel = _s(j['end_reason_label']),
        kmCovered = j['km_covered'] == null ? null : _d(j['km_covered']),
        originalFare = j['original_fare'] == null ? null : _d(j['original_fare']),
        endPoint = j['end_point'] is Map ? LatLng(_d(j['end_point']['lat']), _d(j['end_point']['lng'])) : null,
        driver = j['driver'] is Map<String, dynamic> ? RideDriver.fromJson(j['driver'] as Map<String, dynamic>) : null;

  bool get isParcel => kind == 'parcel';
  bool get isCallDriver => kind == 'driver';
  bool get isScheduled => status == 'scheduled';
  bool get isLive => const ['searching', 'accepted', 'arrived', 'started'].contains(status);
  bool get needsPayment => status == 'completed' && paymentMethod == 'online' && paymentStatus == 'pending';
}

class WalletTx {
  final double amount, balanceAfter;
  final String reason, createdAt;

  WalletTx.fromJson(Map<String, dynamic> j)
      : amount = _d(j['amount']),
        balanceAfter = _d(j['balance_after']),
        reason = '${j['reason'] ?? ''}'.replaceAll('_', ' '),
        createdAt = '${j['created_at'] ?? ''}';
}
