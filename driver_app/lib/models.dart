import 'package:latlong2/latlong.dart';

import 'brand.dart';

double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
String? _s(dynamic v) => (v == null || '$v'.isEmpty) ? null : '$v';

class VehicleType {
  final int id;
  final String name, icon, kind;
  final bool driverSelectable;

  VehicleType.fromJson(Map<String, dynamic> j)
      : id = _i(j['id']),
        name = '${j['name']}',
        icon = '${j['icon']}',
        kind = '${j['kind'] ?? 'ride'}',
        driverSelectable = j['driver_selectable'] != false;

  /// v2.1 Call Driver: these drivers drive the customer's own car and have no vehicle
  bool get isCallDriver => kind == 'driver';
}

class DocType {
  final String key, label;
  final bool required;

  /// v2.1: a call driver uploads only the documents marked callDriver (no vehicle papers)
  final bool callDriver, requiredCallDriver;

  DocType.fromJson(Map<String, dynamic> j)
      : key = '${j['key']}',
        label = '${j['label']}',
        required = j['required'] == true,
        callDriver = j['call_driver'] != false,
        requiredCallDriver = j['required_call_driver'] == true;
}

/// v2.1 Call Driver: the customer's car ("Sedan · Manual · Swift Dzire · TN38AB1234").
class CarInfo {
  final String type, transmission;
  final String? typeLabel, model, number, label;

  CarInfo.fromJson(Map<String, dynamic> j)
      : type = '${j['type'] ?? ''}',
        typeLabel = _s(j['type_label']),
        transmission = '${j['transmission'] ?? ''}',
        model = _s(j['model']),
        number = _s(j['number']),
        label = _s(j['label']);

  bool get isAutomatic => transmission == 'automatic';
}

class AppConfig {
  final String appName, currency, supportPhone, supportEmail, sosPhone, tileUrl, mapProvider, mapAttribution, defaultLanguage;

  /// Languages riders/drivers can choose ({code, name}) and the dictionary version of each.
  final List<Map<String, String>> languages;
  final Map<String, String> i18nVersions;
  final LatLng defaultCenter;
  final List<VehicleType> vehicleTypes;
  final List<DocType> docTypes;

  /// v2.0: chat with the rider, invite codes
  final bool chatEnabled, referralEnabled;

  AppConfig.fromJson(Map<String, dynamic> j)
      : chatEnabled = j['chat_enabled'] == true,
        referralEnabled = j['referral_enabled'] == true,
        appName = '${j['app_name'] ?? kBrandName}',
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
        vehicleTypes = ((j['vehicle_types'] as List?) ?? []).map((e) => VehicleType.fromJson(e as Map<String, dynamic>)).toList(),
        docTypes = ((j['document_types'] as List?) ?? []).map((e) => DocType.fromJson(e as Map<String, dynamic>)).toList();
}

class DocStatus {
  final String status;
  final String? note;
  DocStatus.fromJson(Map<String, dynamic> j)
      : status = '${j['status']}',
        note = _s(j['note']);
}

class DriverProfile {
  final int id;
  final String phone, status;
  final String? name, email, statusNote, vehicleNumber, vehicleModel, vehicleColor;
  final int? vehicleTypeId;
  final bool isOnline, acceptsParcel;
  final double wallet, rating;
  final Map<String, DocStatus> documents;

  /// v2.1 Call Driver: drives customers' cars (no vehicle); can they drive automatic cars?
  final bool isCallDriver, drivesAutomatic;

  DriverProfile.fromJson(Map<String, dynamic> j)
      : id = _i(j['id']),
        isCallDriver = j['is_call_driver'] == true,
        drivesAutomatic = j['drives_automatic'] == true,
        phone = '${j['phone'] ?? ''}',
        status = '${j['status'] ?? 'new'}',
        name = _s(j['name']),
        email = _s(j['email']),
        statusNote = _s(j['status_note']),
        vehicleNumber = _s(j['vehicle_number']),
        vehicleModel = _s(j['vehicle_model']),
        vehicleColor = _s(j['vehicle_color']),
        vehicleTypeId = j['vehicle_type_id'] == null ? null : _i(j['vehicle_type_id']),
        isOnline = j['is_online'] == true,
        acceptsParcel = j['accepts_parcel'] != false,
        wallet = _d(j['wallet_balance']),
        rating = _d(j['rating']),
        documents = (j['documents'] is Map<String, dynamic>)
            ? (j['documents'] as Map<String, dynamic>).map((k, v) => MapEntry(k, DocStatus.fromJson(v as Map<String, dynamic>)))
            : <String, DocStatus>{};
}

class Spot {
  final String address;
  final LatLng point;
  Spot.fromJson(Map<String, dynamic> j)
      : address = '${j['address'] ?? ''}',
        point = LatLng(_d(j['lat']), _d(j['lng']));
}

/// A ride or parcel request waiting for this driver's answer.
/// v2.0: city ride, rental (hours and km from one pickup point) or outstation trip.
class TripInfo {
  final String type;
  final String? label;
  final double extraKmRate, extraHourRate, extra, actualKm, driverAllowance;

  /// v2.1 Call Driver outstation one way: the driver's way back
  final double returnFare;

  TripInfo.fromJson(Map<String, dynamic>? j)
      : type = '${j?['type'] ?? 'city'}',
        returnFare = _d(j?['return_fare']),
        label = _s(j?['label']),
        extraKmRate = _d(j?['extra_km_rate']),
        extraHourRate = _d(j?['extra_hour_rate']),
        extra = _d(j?['extra']),
        actualKm = _d(j?['actual_km']),
        driverAllowance = _d(j?['driver_allowance']);

  bool get isRental => type == 'rental';
  bool get isOutstation => type == 'outstation';
  bool get isCity => type == 'city';
}

class Offer {
  final int id, expiresIn;
  final String kind, service, paymentMethod;
  final String? parcelDescription;
  final Spot pickup, drop;
  final double km, fare, earning;
  final double? pickupDistanceKm;
  final TripInfo trip;

  /// v2.1 Call Driver: the customer's car to drive
  final CarInfo? car;

  Offer.fromJson(Map<String, dynamic> j)
      : id = _i(j['id']),
        car = j['car'] is Map<String, dynamic> ? CarInfo.fromJson(j['car'] as Map<String, dynamic>) : null,
        trip = TripInfo.fromJson(j['trip'] as Map<String, dynamic>?),
        expiresIn = _i(j['expires_in']),
        kind = '${j['kind'] ?? 'ride'}',
        service = '${j['service'] ?? ''}',
        paymentMethod = '${j['payment_method'] ?? 'cash'}',
        parcelDescription = _s(j['parcel_description']),
        pickup = Spot.fromJson(j['pickup'] as Map<String, dynamic>),
        drop = Spot.fromJson(j['drop'] as Map<String, dynamic>),
        km = _d(j['distance_km']),
        fare = _d(j['fare']),
        earning = _d(j['earning']),
        pickupDistanceKm = j['pickup_distance_km'] == null ? null : _d(j['pickup_distance_km']);

  bool get isParcel => kind == 'parcel';
  bool get isCallDriver => kind == 'driver';
}

class Ride {
  final int id;
  final String code, status, kind, service, vehicleType, paymentMethod, paymentStatus, createdAt;
  final Spot pickup, drop;
  final double km, fare, earning, commission;

  /// v1.8: GST charged on the company's commission (0 when GST is switched off)
  final double commissionGst;
  final bool rated;
  final String? riderName, riderPhone, receiverName, receiverPhone, parcelDescription;
  final double riderRating;

  // v1.4: waiting charge and no-show
  final String? arrivedAt;
  final double waitingCharge, waitPerMinute;
  final int waitFreeMinutes, noShowWaitMinutes;

  // v1.5: trip ended before the destination
  final bool endedEarly;
  final String? endedBy, endReasonLabel;
  final double? kmCovered, originalFare;

  /// v2.0: trip type, and chat with the rider (open while the ride is on; unread messages)
  final TripInfo trip;
  final bool chatOpen;
  final int chatUnread;

  /// v2.1 Call Driver: the customer's car to drive
  final CarInfo? car;

  Ride.fromJson(Map<String, dynamic> j)
      : id = _i(j['id']),
        car = j['car'] is Map<String, dynamic> ? CarInfo.fromJson(j['car'] as Map<String, dynamic>) : null,
        trip = TripInfo.fromJson(j['trip'] as Map<String, dynamic>?),
        chatOpen = j['chat']?['open'] == true,
        chatUnread = _i(j['chat']?['unread'] ?? 0),
        code = '${j['code']}',
        status = '${j['status']}',
        kind = '${j['kind'] ?? 'ride'}',
        service = '${j['service'] ?? ''}',
        vehicleType = '${j['vehicle_type'] ?? ''}',
        paymentMethod = '${j['payment_method']}',
        paymentStatus = '${j['payment_status']}',
        createdAt = '${j['created_at'] ?? ''}',
        pickup = Spot.fromJson(j['pickup'] as Map<String, dynamic>),
        drop = Spot.fromJson(j['drop'] as Map<String, dynamic>),
        km = _d(j['distance_km']),
        fare = _d(j['fare']),
        earning = _d(j['earning']),
        commission = _d(j['commission']),
        commissionGst = _d(j['commission_gst']),
        rated = j['rated'] == true,
        riderName = _s(j['rider']?['name']),
        riderPhone = _s(j['rider']?['phone']),
        riderRating = _d(j['rider']?['rating']),
        receiverName = _s(j['parcel']?['receiver_name']),
        receiverPhone = _s(j['parcel']?['receiver_phone']),
        parcelDescription = _s(j['parcel']?['description']),
        arrivedAt = _s(j['arrived_at']),
        waitingCharge = _d(j['waiting_charge']),
        waitPerMinute = _d(j['waiting']?['per_minute']),
        waitFreeMinutes = _i(j['waiting']?['free_minutes']),
        noShowWaitMinutes = _i(j['noshow_wait_minutes'] ?? 5),
        endedEarly = j['ended_early'] == true,
        endedBy = _s(j['ended_by']),
        endReasonLabel = _s(j['end_reason_label']),
        kmCovered = j['km_covered'] == null ? null : _d(j['km_covered']),
        originalFare = j['original_fare'] == null ? null : _d(j['original_fare']);

  bool get isParcel => kind == 'parcel';
  bool get isCallDriver => kind == 'driver';
  bool get cashToCollect => paymentMethod == 'cash';
  bool get awaitingOnlinePayment => status == 'completed' && paymentMethod == 'online' && paymentStatus == 'pending';
}

class PassView {
  final int id, days;
  final String name, startsAt, endsAt;
  final double price;
  PassView.fromJson(Map<String, dynamic> j)
      : id = _i(j['id']),
        days = _i(j['days']),
        name = '${j['name']}',
        startsAt = '${j['starts_at'] ?? ''}',
        endsAt = '${j['ends_at'] ?? ''}',
        price = _d(j['price']);
}

/// How this driver's service earns, and the pass in force.
class PassInfo {
  final String model, modelLabel;
  final bool required;
  final PassView? active;
  final String? coveredUntil;
  PassInfo.fromJson(Map<String, dynamic> j)
      : model = '${j['model'] ?? 'commission'}',
        modelLabel = '${j['model_label'] ?? ''}',
        required = j['required'] == true,
        active = j['active'] is Map<String, dynamic> ? PassView.fromJson(j['active'] as Map<String, dynamic>) : null,
        coveredUntil = _s(j['covered_until']);

  bool get offered => model != 'commission';
}

/// What the server tells the driver app on every heartbeat.
class DriverState {
  final String status;
  final bool isOnline;
  final double wallet;
  final Offer? offer;
  final Ride? ride;

  /// A trip the rider ended early in the last few minutes, so the app can show what to collect.
  final Ride? endedEarly;
  final PassInfo? pass;

  DriverState.fromJson(Map<String, dynamic> j)
      : status = '${j['status']}',
        isOnline = j['is_online'] == true,
        wallet = _d(j['wallet_balance']),
        offer = j['offer'] is Map<String, dynamic> ? Offer.fromJson(j['offer'] as Map<String, dynamic>) : null,
        ride = j['ride'] is Map<String, dynamic> ? Ride.fromJson(j['ride'] as Map<String, dynamic>) : null,
        pass = j['pass'] is Map<String, dynamic> ? PassInfo.fromJson(j['pass'] as Map<String, dynamic>) : null,
        endedEarly = j['ended_early'] is Map<String, dynamic> ? Ride.fromJson(j['ended_early'] as Map<String, dynamic>) : null;
}

class Period {
  final int trips;
  final double earned, commission, gst;
  Period.fromJson(Map<String, dynamic> j)
      : trips = _i(j['trips']),
        earned = _d(j['earned']),
        commission = _d(j['commission']),
        gst = _d(j['gst']);
}

class WalletTx {
  final double amount, balanceAfter;
  final String reason, createdAt;

  WalletTx.fromJson(Map<String, dynamic> j)
      : amount = _d(j['amount']),
        balanceAfter = _d(j['balance_after']),
        reason = '${j['reason'] ?? ''}'.replaceAll('_', ' ').replaceFirst(RegExp(r'^gst\b'), 'GST'),
        createdAt = '${j['created_at'] ?? ''}';
}
