enum StatusLevel { normal, warning, critical }

enum HygieneStatus { good, moderate, poor, unknown }

enum AlertType {
  highTemperature,
  highAmmonia,
  lowFeed,
  lowWater,
  sensorFault,
  deviceOffline,
  cleaningReminder,
}

enum SourceMode { demo, firebase }

/// [checking]: data was received, but not yet proven to be fresh.
/// [unreachable]: the app itself cannot reach the database.
enum DeviceStatus { checking, live, offline, unreachable }

T _enum<T extends Enum>(List<T> values, Object? name, T fallback) =>
    values.where((v) => v.name == name).firstOrNull ?? fallback;

DateTime _time(Object? v) =>
    DateTime.fromMillisecondsSinceEpoch((v as num).toInt());

class UserProfile {
  final String id;
  final String fullName;
  final String email;
  final String phone;
  final String coopName;
  final int henCount;

  const UserProfile({
    required this.id,
    required this.fullName,
    required this.email,
    this.phone = '',
    this.coopName = 'My Smart Coop',
    this.henCount = 6,
  });

  UserProfile copyWith({
    String? fullName,
    String? phone,
    String? coopName,
    int? henCount,
  }) => UserProfile(
    id: id,
    email: email,
    fullName: fullName ?? this.fullName,
    phone: phone ?? this.phone,
    coopName: coopName ?? this.coopName,
    henCount: henCount ?? this.henCount,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'fullName': fullName,
    'email': email,
    'phone': phone,
    'coopName': coopName,
    'henCount': henCount,
  };

  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
    id: j['id'] as String,
    fullName: j['fullName'] as String,
    email: j['email'] as String,
    phone: j['phone'] as String? ?? '',
    coopName: j['coopName'] as String? ?? 'My Smart Coop',
    henCount: (j['henCount'] as num?)?.toInt() ?? 6,
  );
}

/// One device reading. A null value means that sensor is not reporting.
class CoopReading {
  final double? temperature; // °C
  final double? humidity; // %
  final double? ammonia; // ppm
  final double? feed; // %
  final double? water; // %
  final bool fanOn;
  final bool pumpOn;
  final int uptimeSec;

  const CoopReading({
    this.temperature,
    this.humidity,
    this.ammonia,
    this.feed,
    this.water,
    this.fanOn = false,
    this.pumpOn = false,
    this.uptimeSec = 0,
  });

  /// Parses the JSON written by the ESP32E firmware, where every value comes
  /// with an `...Ok` flag and is 0 when its sensor failed.
  factory CoopReading.fromDevice(Map<String, dynamic> j) {
    double? value(String key, String okKey) =>
        j[okKey] == true ? (j[key] as num?)?.toDouble() : null;
    return CoopReading(
      temperature: value('temperature', 'tempOk'),
      humidity: value('humidity', 'tempOk'),
      ammonia: value('ammoniaLevel', 'ammoniaOk'),
      feed: value('feedLevel', 'feedOk'),
      water: value('waterLevel', 'waterOk'),
      fanOn: j['fanOn'] == true,
      pumpOn: j['pumpOn'] == true,
      uptimeSec: (j['uptimeSec'] as num?)?.toInt() ?? 0,
    );
  }

  /// The sensor values by name, without those that are not reporting.
  Map<String, double> get values => {
    'temperature': ?temperature,
    'humidity': ?humidity,
    'ammonia': ?ammonia,
    'feed': ?feed,
    'water': ?water,
  };

  Map<String, dynamic> toJson() => {
    ...values,
    'fanOn': fanOn,
    'pumpOn': pumpOn,
  };

  factory CoopReading.fromJson(Map<String, dynamic> j) {
    double? value(String key) => (j[key] as num?)?.toDouble();
    return CoopReading(
      temperature: value('temperature'),
      humidity: value('humidity'),
      ammonia: value('ammonia'),
      feed: value('feed'),
      water: value('water'),
      fanOn: j['fanOn'] == true,
      pumpOn: j['pumpOn'] == true,
    );
  }
}

class HistorySample {
  final DateTime time;
  final double? temperature, humidity, ammonia, feed, water;

  const HistorySample(
    this.time, {
    this.temperature,
    this.humidity,
    this.ammonia,
    this.feed,
    this.water,
  });

  HistorySample.of(this.time, CoopReading r)
    : temperature = r.temperature,
      humidity = r.humidity,
      ammonia = r.ammonia,
      feed = r.feed,
      water = r.water;

  List<num?> toJson() {
    num? r(double? v) => v == null ? null : (v * 10).round() / 10;
    return [
      time.millisecondsSinceEpoch,
      r(temperature),
      r(humidity),
      r(ammonia),
      r(feed),
      r(water),
    ];
  }

  factory HistorySample.fromJson(List<dynamic> j) {
    double? d(int i) => (j[i] as num?)?.toDouble();
    return HistorySample(
      _time(j[0]),
      temperature: d(1),
      humidity: d(2),
      ammonia: d(3),
      feed: d(4),
      water: d(5),
    );
  }
}

/// A fan or pump switching on or off.
class ActuatorEvent {
  final bool isFan;
  final bool on;
  final double? value; // °C or ppm for the fan, % water for the pump
  final bool byAmmonia; // the fan started for ammonia, so value is ppm
  final DateTime time;

  const ActuatorEvent({
    required this.isFan,
    required this.on,
    required this.value,
    required this.time,
    this.byAmmonia = false,
  });

  Map<String, dynamic> toJson() => {
    'isFan': isFan,
    'on': on,
    'value': value,
    'byAmmonia': byAmmonia,
    'time': time.millisecondsSinceEpoch,
  };

  factory ActuatorEvent.fromJson(Map<String, dynamic> j) => ActuatorEvent(
    isFan: j['isFan'] as bool,
    on: j['on'] as bool,
    value: (j['value'] as num?)?.toDouble(),
    byAmmonia: j['byAmmonia'] == true,
    time: _time(j['time']),
  );
}

class CleaningRecord {
  final DateTime time;
  final String note;
  final double? ammonia; // at the moment of cleaning

  const CleaningRecord({required this.time, this.note = '', this.ammonia});

  Map<String, dynamic> toJson() => {
    'time': time.millisecondsSinceEpoch,
    'note': note,
    'ammonia': ammonia,
  };

  factory CleaningRecord.fromJson(Map<String, dynamic> j) => CleaningRecord(
    time: _time(j['time']),
    note: j['note'] as String? ?? '',
    ammonia: (j['ammonia'] as num?)?.toDouble(),
  );
}

class CoopAlert {
  final String id;
  final AlertType type;
  final StatusLevel severity;
  final String title;
  final String message;
  final String action;
  final DateTime time;
  final bool isRead;

  const CoopAlert({
    required this.id,
    required this.type,
    required this.severity,
    required this.title,
    required this.message,
    required this.action,
    required this.time,
    this.isRead = false,
  });

  CoopAlert asRead() => CoopAlert(
    id: id,
    type: type,
    severity: severity,
    title: title,
    message: message,
    action: action,
    time: time,
    isRead: true,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'severity': severity.name,
    'title': title,
    'message': message,
    'action': action,
    'time': time.millisecondsSinceEpoch,
    'isRead': isRead,
  };

  factory CoopAlert.fromJson(Map<String, dynamic> j) => CoopAlert(
    id: j['id'] as String,
    type: _enum(AlertType.values, j['type'], AlertType.sensorFault),
    severity: _enum(StatusLevel.values, j['severity'], StatusLevel.warning),
    title: j['title'] as String,
    message: j['message'] as String,
    action: j['action'] as String,
    time: _time(j['time']),
    isRead: j['isRead'] as bool? ?? false,
  );
}

class ChatMessage {
  final String text;
  final bool isUser;
  final bool isError;

  /// True when the answer came from the built-in tips, not from Gemini.
  final bool isOffline;

  /// Why Gemini could not answer, when a tip was given in its place.
  final String? reason;
  final DateTime time;

  const ChatMessage({
    required this.text,
    required this.isUser,
    required this.time,
    this.isError = false,
    this.isOffline = false,
    this.reason,
  });

  Map<String, dynamic> toJson() => {
    'text': text,
    'isUser': isUser,
    'isError': isError,
    'isOffline': isOffline,
    if (reason != null) 'reason': reason,
    'time': time.millisecondsSinceEpoch,
  };

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
    text: j['text'] as String,
    isUser: j['isUser'] as bool,
    isError: j['isError'] as bool? ?? false,
    isOffline: j['isOffline'] as bool? ?? false,
    reason: j['reason'] as String?,
    time: _time(j['time']),
  );
}
