enum StatusLevel { normal, warning, critical }

enum HygieneStatus { good, moderate, poor }

enum AlertType {
  highTemperature,
  highAmmonia,
  lowFeed,
  lowWater,
  sensorMalfunction,
  cleaningReminder,
}

enum CoopScenario {
  normal,
  hotWeather,
  poorHygiene,
  lowResources,
  sensorOffline,
}

class UserProfile {
  final String userId;
  final String fullName;
  final String email;
  final String phoneNumber;
  final String coopName;
  final int henCount;

  const UserProfile({
    required this.userId,
    required this.fullName,
    required this.email,
    required this.phoneNumber,
    this.coopName = 'Backyard Smart Coop #1',
    this.henCount = 6,
  });

  UserProfile copyWith({
    String? fullName,
    String? email,
    String? phoneNumber,
    String? coopName,
    int? henCount,
  }) {
    return UserProfile(
      userId: userId,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      coopName: coopName ?? this.coopName,
      henCount: henCount ?? this.henCount,
    );
  }
}

class CoopReading {
  final double temperature; // °C
  final double humidity; // %
  final double ammoniaLevel; // ppm
  final double feedLevel; // %
  final double waterLevel; // %
  final bool esp32Connected;
  final bool tempSensorOk;
  final bool ammoniaSensorOk;
  final bool feedSensorOk;
  final bool waterSensorOk;
  final DateTime updatedTime;

  const CoopReading({
    required this.temperature,
    required this.humidity,
    required this.ammoniaLevel,
    required this.feedLevel,
    required this.waterLevel,
    required this.esp32Connected,
    this.tempSensorOk = true,
    this.ammoniaSensorOk = true,
    this.feedSensorOk = true,
    this.waterSensorOk = true,
    required this.updatedTime,
  });
}

class CoolingActivity {
  final String coolingId;
  final bool fanStatus;
  final bool pumpStatus;
  final String coolingStatus;
  final double triggerTemp;
  final DateTime timestamp;

  const CoolingActivity({
    required this.coolingId,
    required this.fanStatus,
    required this.pumpStatus,
    required this.coolingStatus,
    required this.triggerTemp,
    required this.timestamp,
  });
}

class HygieneRecord {
  final String hygieneId;
  final double ammoniaLevel;
  final HygieneStatus status;
  final bool reminderGenerated;
  final String note;
  final DateTime timestamp;

  const HygieneRecord({
    required this.hygieneId,
    required this.ammoniaLevel,
    required this.status,
    required this.reminderGenerated,
    required this.note,
    required this.timestamp,
  });
}

class AppNotification {
  final String notificationId;
  final String title;
  final String message;
  final String recommendedAction;
  final AlertType type;
  final StatusLevel severity;
  final DateTime timestamp;
  final bool isRead;

  const AppNotification({
    required this.notificationId,
    required this.title,
    required this.message,
    required this.recommendedAction,
    required this.type,
    required this.severity,
    required this.timestamp,
    this.isRead = false,
  });

  AppNotification copyWith({bool? isRead}) {
    return AppNotification(
      notificationId: notificationId,
      title: title,
      message: message,
      recommendedAction: recommendedAction,
      type: type,
      severity: severity,
      timestamp: timestamp,
      isRead: isRead ?? this.isRead,
    );
  }
}

class AiMessage {
  final String id;
  final String text;
  final bool isUser;
  final DateTime timestamp;

  const AiMessage({
    required this.id,
    required this.text,
    required this.isUser,
    required this.timestamp,
  });
}
