import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../config/app_config.dart';
import '../models/coop_models.dart';
import '../services/firebase_coop_service.dart';
import '../services/gemini_advisor_service.dart';

class AvianCareState extends ChangeNotifier {
  final GeminiAdvisorService _geminiService = GeminiAdvisorService();
  String _geminiApiKey = AppConfig.geminiApiKey;
  String get geminiApiKey => _geminiApiKey;
  bool get hasGeminiKey =>
      _geminiApiKey.trim().isNotEmpty &&
      !_geminiApiKey.contains('YOUR_GEMINI_API_KEY');
  static const MethodChannel _bleMethod = MethodChannel(
    'com.aviancare.ble/methods',
  );
  static const EventChannel _bleEvents = EventChannel(
    'com.aviancare.ble/events',
  );
  StreamSubscription<dynamic>? _bleSub;

  final FirebaseCoopService _firebaseService = FirebaseCoopService();
  String _firebaseUrl = AppConfig.firebaseDbUrl;
  String get firebaseUrl => _firebaseUrl;

  String _firebaseAuth = AppConfig.firebaseAuth;
  String get firebaseAuth => _firebaseAuth;

  bool _hasFirebaseReading = false;
  String get readingSource {
    if (_isFirebaseConnected) {
      if (!_hasFirebaseReading) return 'Waiting for data';
      return _bleStatusMessage.contains('retrying')
          ? 'Last Firebase reading'
          : 'Firebase';
    }
    if (_isBleConnected) return 'Bluetooth';
    if (!_reading.esp32Connected) return 'Device offline';
    return _hasFirebaseReading ? 'Last Firebase reading' : 'Demo data';
  }

  bool _isFirebaseConnected = false;
  bool get isFirebaseConnected => _isFirebaseConnected;

  bool? _remoteFanOn;
  bool? _remotePumpOn;
  DateTime? _lastLowWaterAlertTime;

  bool _isBleConnected = false;
  bool get isBleConnected => _isBleConnected;

  bool _isBleBusy = false;
  bool get isBleBusy => _isBleBusy;

  String _bleStatusMessage = 'Connecting to Firebase...';
  String get bleStatusMessage => _bleStatusMessage;

  DateTime? _lastTempAlertTime;
  static const double tempThreshold = 30.0;
  static const double ammoniaWarningThreshold = 15.0;
  static const double ammoniaCriticalThreshold = 25.0;
  static const double lowResourceThreshold = 25.0;

  bool _isAuthenticated = false;
  bool get isAuthenticated => _isAuthenticated;

  bool _notificationsEnabled = true;
  bool get notificationsEnabled => _notificationsEnabled;

  CoopScenario _currentScenario = CoopScenario.normal;
  CoopScenario get currentScenario => _currentScenario;

  UserProfile _user = const UserProfile(
    userId: 'USR-001',
    fullName: 'Syakir Zufayrin',
    email: 'syakir@aviancare.my',
    phoneNumber: '+60 12-345 6789',
    coopName: 'Backyard Smart Coop #1',
    henCount: 6,
  );
  UserProfile get user => _user;

  CoopReading _reading = CoopReading(
    temperature: 28.4,
    humidity: 66.0,
    ammoniaLevel: 8.5,
    feedLevel: 78.0,
    waterLevel: 84.0,
    esp32Connected: true,
    updatedTime: DateTime.now(),
  );
  CoopReading get reading => _reading;

  final List<CoolingActivity> _coolingHistory = [
    CoolingActivity(
      coolingId: 'CL-104',
      fanStatus: false,
      pumpStatus: false,
      coolingStatus: 'Cooling Deactivated (Normal Temp)',
      triggerTemp: 28.9,
      timestamp: DateTime.now().subtract(const Duration(hours: 2)),
    ),
    CoolingActivity(
      coolingId: 'CL-103',
      fanStatus: true,
      pumpStatus: true,
      coolingStatus: 'Cooling Activated (Auto)',
      triggerTemp: 32.1,
      timestamp: DateTime.now().subtract(const Duration(hours: 4, minutes: 20)),
    ),
    CoolingActivity(
      coolingId: 'CL-102',
      fanStatus: false,
      pumpStatus: false,
      coolingStatus: 'Cooling Deactivated (Normal Temp)',
      triggerTemp: 29.2,
      timestamp: DateTime.now().subtract(const Duration(days: 1, hours: 1)),
    ),
  ];
  List<CoolingActivity> get coolingHistory =>
      List.unmodifiable(_coolingHistory);

  final List<HygieneRecord> _hygieneHistory = [
    HygieneRecord(
      hygieneId: 'HY-204',
      ammoniaLevel: 8.5,
      status: HygieneStatus.good,
      reminderGenerated: false,
      note: 'Routine morning check — air quality optimal.',
      timestamp: DateTime.now().subtract(const Duration(hours: 1)),
    ),
    HygieneRecord(
      hygieneId: 'HY-203',
      ammoniaLevel: 19.2,
      status: HygieneStatus.moderate,
      reminderGenerated: true,
      note: 'Droppings tray cleaned and bedding refreshed.',
      timestamp: DateTime.now().subtract(const Duration(days: 1)),
    ),
  ];
  List<HygieneRecord> get hygieneHistory => List.unmodifiable(_hygieneHistory);

  final List<AppNotification> _notifications = [
    AppNotification(
      notificationId: 'NT-01',
      title: 'Daily Coop Check Complete',
      message: 'All sensors are reporting normal readings for Backyard Smart Coop #1.',
      recommendedAction:
          'No action needed. Maintain regular feed and water schedule.',
      type: AlertType.cleaningReminder,
      severity: StatusLevel.normal,
      timestamp: DateTime.now().subtract(const Duration(minutes: 35)),
      isRead: true,
    ),
    AppNotification(
      notificationId: 'NT-02',
      title: 'Afternoon Cooling Activated',
      message:
          'Coop temperature reached 32.1°C, exceeding the 30.0°C threshold.',
      recommendedAction: 'Cooling fan and water pump activated automatically.',
      type: AlertType.highTemperature,
      severity: StatusLevel.warning,
      timestamp: DateTime.now().subtract(const Duration(hours: 4, minutes: 20)),
      isRead: false,
    ),
    AppNotification(
      notificationId: 'NT-03',
      title: 'Hygiene Cleaning Reminder',
      message: 'Ammonia rose to 19.2 ppm yesterday afternoon.',
      recommendedAction:
          'Clean droppings tray and ensure ventilation slots are clear.',
      type: AlertType.highAmmonia,
      severity: StatusLevel.warning,
      timestamp: DateTime.now().subtract(const Duration(days: 1)),
      isRead: true,
    ),
  ];
  List<AppNotification> get notifications => List.unmodifiable(_notifications);

  int get unreadNotificationsCount =>
      _notifications.where((n) => !n.isRead).length;

  final List<AiMessage> _aiMessages = [
    AiMessage(
      id: 'AI-1',
      text: 'Hello! I am your AI Laying Hen Advisor. Ask me anything about feeding, egg production, coop hygiene, temperature control, or disease prevention for your backyard hens.',
      isUser: false,
      timestamp: DateTime.now().subtract(const Duration(minutes: 10)),
    ),
  ];
  List<AiMessage> get aiMessages => List.unmodifiable(_aiMessages);

  // Derived Cooling & Hygiene states (Automatic per SRS CR014 & CR019)
  bool get isCoolingActive =>
      isFanOn ||
      isPumpOn ||
      (_reading.esp32Connected &&
          _reading.tempSensorOk &&
          _reading.temperature > tempThreshold);

  bool get isFanOn =>
      _remoteFanOn ??
      (_reading.esp32Connected &&
          _reading.tempSensorOk &&
          _reading.temperature > tempThreshold);

  bool get isPumpOn =>
      _remotePumpOn ??
      (_reading.esp32Connected &&
          _reading.tempSensorOk &&
          _reading.temperature >= tempThreshold + 1.5);

  HygieneStatus get hygieneStatus {
    if (!_reading.esp32Connected) {
      return HygieneStatus.moderate;
    }
    if (!_reading.ammoniaSensorOk) {
      return HygieneStatus.good;
    }
    if (_reading.ammoniaLevel >= ammoniaCriticalThreshold) {
      return HygieneStatus.poor;
    }
    if (_reading.ammoniaLevel >= ammoniaWarningThreshold) {
      return HygieneStatus.moderate;
    }
    return HygieneStatus.good;
  }

  StatusLevel get temperatureStatus {
    if (_reading.temperature >= tempThreshold + 3.0) {
      return StatusLevel.critical;
    }
    if (_reading.temperature > tempThreshold) return StatusLevel.warning;
    return StatusLevel.normal;
  }

  StatusLevel get ammoniaStatus {
    if (_reading.ammoniaLevel >= ammoniaCriticalThreshold) {
      return StatusLevel.critical;
    }
    if (_reading.ammoniaLevel >= ammoniaWarningThreshold) {
      return StatusLevel.warning;
    }
    return StatusLevel.normal;
  }

  StatusLevel resourceStatus(double percent) {
    if (percent <= 15.0) return StatusLevel.critical;
    if (percent <= lowResourceThreshold) return StatusLevel.warning;
    return StatusLevel.normal;
  }

  // Auth actions
  bool login(String email, String password) {
    if (email.trim().isEmpty || password.length < 8) return false;
    _isAuthenticated = true;
    autoConnectFirebase();
    notifyListeners();
    return true;
  }

  void register({
    required String fullName,
    required String email,
    required String phoneNumber,
  }) {
    _user = _user.copyWith(
      fullName: fullName.trim(),
      email: email.trim(),
      phoneNumber: phoneNumber.trim(),
    );
    _isAuthenticated = true;
    autoConnectFirebase();
    notifyListeners();
  }

  void logout() {
    disconnectFirebase();
    _isAuthenticated = false;
    notifyListeners();
  }

  Future<void> autoConnectFirebase() async {
    if (AppConfig.firebaseDbUrl.trim().isEmpty) return;
    await connectFirebase(
      AppConfig.firebaseDbUrl,
      auth: AppConfig.firebaseAuth,
    );
  }

  void updateProfile({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String coopName,
    required int henCount,
  }) {
    _user = _user.copyWith(
      fullName: fullName.trim(),
      email: email.trim(),
      phoneNumber: phoneNumber.trim(),
      coopName: coopName.trim(),
      henCount: henCount,
    );
    notifyListeners();
  }

  void setNotificationsEnabled(bool value) {
    _notificationsEnabled = value;
    notifyListeners();
  }

  void markAllNotificationsRead() {
    for (var i = 0; i < _notifications.length; i++) {
      _notifications[i] = _notifications[i].copyWith(isRead: true);
    }
    notifyListeners();
  }

  void markNotificationRead(String id) {
    final index = _notifications.indexWhere((n) => n.notificationId == id);
    if (index != -1) {
      _notifications[index] = _notifications[index].copyWith(isRead: true);
      notifyListeners();
    }
  }

  Future<void> refreshReadings() async {
    if (_isFirebaseConnected && _firebaseUrl.isNotEmpty) {
      try {
        final snap = await _firebaseService.fetchOnce(
          databaseUrl: _firebaseUrl,
          authToken: _firebaseAuth,
        );
        if (snap != null) {
          _applyFirebaseSnapshot(snap);
        }
      } catch (e) {
        _bleStatusMessage = 'Firebase refresh error';
      }
      notifyListeners();
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
    _reading = CoopReading(
      temperature: _reading.temperature,
      humidity: _reading.humidity,
      ammoniaLevel: _reading.ammoniaLevel,
      feedLevel: _reading.feedLevel,
      waterLevel: _reading.waterLevel,
      esp32Connected: _reading.esp32Connected,
      tempSensorOk: _reading.tempSensorOk,
      ammoniaSensorOk: _reading.ammoniaSensorOk,
      feedSensorOk: _reading.feedSensorOk,
      waterSensorOk: _reading.waterSensorOk,
      updatedTime: DateTime.now(),
    );
    notifyListeners();
  }

  void markCoopCleaned() {
    _reading = CoopReading(
      temperature: _reading.temperature,
      humidity: _reading.humidity,
      ammoniaLevel: 7.2,
      feedLevel: _reading.feedLevel,
      waterLevel: _reading.waterLevel,
      esp32Connected: true,
      updatedTime: DateTime.now(),
    );
    _hygieneHistory.insert(
      0,
      HygieneRecord(
        hygieneId: 'HY-${205 + _hygieneHistory.length}',
        ammoniaLevel: 7.2,
        status: HygieneStatus.good,
        reminderGenerated: false,
        note: 'Coop cleaned manually by user.',
        timestamp: DateTime.now(),
      ),
    );
    _currentScenario = CoopScenario.normal;
    notifyListeners();
  }

  void applyScenario(CoopScenario scenario) {
    if (_isFirebaseConnected) {
      _firebaseService.stop();
      _isFirebaseConnected = false;
    }
    _remoteFanOn = null;
    _remotePumpOn = null;
    _hasFirebaseReading = false;
    _currentScenario = scenario;
    final now = DateTime.now();

    switch (scenario) {
      case CoopScenario.normal:
        _reading = CoopReading(
          temperature: 28.4,
          humidity: 66.0,
          ammoniaLevel: 8.5,
          feedLevel: 78.0,
          waterLevel: 84.0,
          esp32Connected: true,
          updatedTime: now,
        );
      case CoopScenario.hotWeather:
        _reading = CoopReading(
          temperature: 33.6,
          humidity: 58.0,
          ammoniaLevel: 11.0,
          feedLevel: 72.0,
          waterLevel: 65.0,
          esp32Connected: true,
          updatedTime: now,
        );
        _coolingHistory.insert(
          0,
          CoolingActivity(
            coolingId: 'CL-${105 + _coolingHistory.length}',
            fanStatus: true,
            pumpStatus: true,
            coolingStatus: 'Cooling Activated (Auto)',
            triggerTemp: 33.6,
            timestamp: now,
          ),
        );
        _addAlert(
          title: 'High Temperature Alert',
          message: 'Coop temperature reached 33.6°C (Threshold: 30.0°C).',
          action: 'Cooling fan and water pump activated automatically.',
          type: AlertType.highTemperature,
          severity: StatusLevel.critical,
        );
      case CoopScenario.poorHygiene:
        _reading = CoopReading(
          temperature: 29.2,
          humidity: 76.0,
          ammoniaLevel: 27.4,
          feedLevel: 64.0,
          waterLevel: 70.0,
          esp32Connected: true,
          updatedTime: now,
        );
        _hygieneHistory.insert(
          0,
          HygieneRecord(
            hygieneId: 'HY-${205 + _hygieneHistory.length}',
            ammoniaLevel: 27.4,
            status: HygieneStatus.poor,
            reminderGenerated: true,
            note: 'High ammonia detected — immediate cleaning required.',
            timestamp: now,
          ),
        );
        _addAlert(
          title: 'High Ammonia & Hygiene Alert',
          message: 'Ammonia gas reached 27.4 ppm (Safe limit: < 25 ppm).',
          action: 'Clean droppings tray and increase coop ventilation.',
          type: AlertType.highAmmonia,
          severity: StatusLevel.critical,
        );
      case CoopScenario.lowResources:
        _reading = CoopReading(
          temperature: 28.8,
          humidity: 64.0,
          ammoniaLevel: 10.2,
          feedLevel: 14.0,
          waterLevel: 18.0,
          esp32Connected: true,
          updatedTime: now,
        );
        _addAlert(
          title: 'Low Feed & Water Alert',
          message: 'Feed is at 14% and drinking water is at 18%.',
          action: 'Refill layer feed hopper and clean water tank soon.',
          type: AlertType.lowFeed,
          severity: StatusLevel.warning,
        );
      case CoopScenario.sensorOffline:
        _reading = CoopReading(
          temperature: 28.4,
          humidity: 66.0,
          ammoniaLevel: 8.5,
          feedLevel: 78.0,
          waterLevel: 84.0,
          esp32Connected: false,
          ammoniaSensorOk: false,
          updatedTime: now,
        );
        _addAlert(
          title: 'IoT Device / Sensor Offline',
          message:
              'ESP32 connection lost or MQ-135 ammonia sensor unavailable.',
          action: 'Check ESP32 Wi-Fi connection and power supply.',
          type: AlertType.sensorMalfunction,
          severity: StatusLevel.critical,
        );
    }
    notifyListeners();
  }

  void _addAlert({
    required String title,
    required String message,
    required String action,
    required AlertType type,
    required StatusLevel severity,
  }) {
    if (!_notificationsEnabled) return;
    _notifications.insert(
      0,
      AppNotification(
        notificationId: 'NT-${DateTime.now().millisecondsSinceEpoch}',
        title: title,
        message: message,
        recommendedAction: action,
        type: type,
        severity: severity,
        timestamp: DateTime.now(),
      ),
    );
  }

  void setGeminiApiKey(String key) {
    _geminiApiKey = key.trim();
    notifyListeners();
  }

  Future<void> askAiAdvisor(String question) async {
    final trimmed = question.trim();
    if (trimmed.isEmpty) return;

    _aiMessages.add(
      AiMessage(
        id: 'U-${DateTime.now().millisecondsSinceEpoch}',
        text: trimmed,
        isUser: true,
        timestamp: DateTime.now(),
      ),
    );
    notifyListeners();

    String reply;
    if (hasGeminiKey) {
      try {
        final contextSummary =
            'Coop: ${_user.coopName}, Laying Hens: ${_user.henCount}, '
            'Temperature: ${_reading.tempSensorOk ? "${_reading.temperature.toStringAsFixed(1)}°C" : "Unavailable"}, '
            'Humidity: ${_reading.humidity.toStringAsFixed(0)}%, '
            'Ammonia: ${_reading.ammoniaSensorOk ? "${_reading.ammoniaLevel.toStringAsFixed(1)} ppm" : "Sensor not installed"}, '
            'Feed Level: ${_reading.feedSensorOk ? "${_reading.feedLevel.toStringAsFixed(0)}%" : "Unavailable"}, '
            'Water Level: ${_reading.waterSensorOk ? "${_reading.waterLevel.toStringAsFixed(0)}%" : "Unavailable"}, '
            'Cooling Fan: ${isFanOn ? "ON" : "OFF"}, Water Pump: ${isPumpOn ? "ON" : "OFF"}.';

        reply = await _geminiService.ask(
          apiKey: _geminiApiKey,
          question: trimmed,
          coopContext: contextSummary,
        );
      } catch (e) {
        reply =
            'AI service is temporarily unavailable ($e). Please check your Gemini API key or internet connection and try again.';
      }
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 550));
      reply = _generateMockAiReply(trimmed);
    }

    _aiMessages.add(
      AiMessage(
        id: 'A-${DateTime.now().millisecondsSinceEpoch}',
        text: reply,
        isUser: false,
        timestamp: DateTime.now(),
      ),
    );
    notifyListeners();
  }

  String _generateMockAiReply(String query) {
    final q = query.toLowerCase();
    if (q.contains('feed') || q.contains('makan') || q.contains('diet')) {
      return 'For laying hens (${_user.henCount} hens in ${_user.coopName}), provide balanced layer mash/pellets (16–18% protein) at ~110–120g per hen daily, plus crushed oyster shells for strong eggshells. Current feed level is ${_reading.feedLevel.toStringAsFixed(0)}%.';
    }
    if (q.contains('egg') || q.contains('telur') || q.contains('production')) {
      return 'To sustain consistent egg production, keep coop temperature between 24°C–29°C, ensure 14–16 hours of light, and provide clean water at all times. Heat stress above 30°C can reduce laying rate.';
    }
    if (q.contains('ammonia') ||
        q.contains('clean') ||
        q.contains('hygiene') ||
        q.contains('bau')) {
      return 'Your current ammonia reading is ${_reading.ammoniaLevel.toStringAsFixed(1)} ppm. Keep ammonia below 15 ppm by removing droppings every 2–3 days and using dry wood shavings or rice husks as bedding.';
    }
    if (q.contains('heat') ||
        q.contains('hot') ||
        q.contains('temp') ||
        q.contains('panas') ||
        q.contains('cool')) {
      return 'Current coop temperature is ${_reading.temperature.toStringAsFixed(1)}°C. AvianCare automatically activates the cooling fan above 30°C and water pump misting above 31.5°C to prevent heat stress.';
    }
    if (q.contains('disease') ||
        q.contains('sick') ||
        q.contains('penyakit') ||
        q.contains('health')) {
      return 'Monitor hens daily for lethargy, ruffled feathers, sneezing, or sudden drop in egg production. Keep feeders/drinkers sanitized weekly and isolate any sick bird promptly. Note: Always consult a licensed veterinarian for medical diagnosis.';
    }
    return 'Based on your coop\'s current conditions (${_reading.temperature.toStringAsFixed(1)}°C, ${_reading.humidity.toStringAsFixed(0)}% humidity, ${_reading.ammoniaLevel.toStringAsFixed(1)} ppm ammonia), your flock environment is ${hygieneStatus.name}. Keep fresh water available and check droppings trays regularly.';
  }

  void _ensureBleListener() {
    _bleSub ??= _bleEvents.receiveBroadcastStream().listen(
      (event) {
        if (event is! Map) return;
        final type = event['type']?.toString() ?? '';
        final payload = event['payload']?.toString() ?? '';
        switch (type) {
          case 'scanning':
            _isBleBusy = true;
            _bleStatusMessage = 'Scanning for $payload...';
          case 'connecting':
            _isBleBusy = true;
            _bleStatusMessage = 'Connecting to $payload...';
          case 'connected':
            _isBleBusy = false;
            _isBleConnected = true;
            _bleStatusMessage = 'Live BLE: $payload';
          case 'disconnected':
            _isBleBusy = false;
            _isBleConnected = false;
            _bleStatusMessage = 'Demo Mode (BLE disconnected)';
          case 'error':
            _isBleBusy = false;
            _isBleConnected = false;
            _bleStatusMessage = payload.isNotEmpty ? payload : 'BLE Error';
          case 'data':
            _handleBleJson(payload);
        }
        notifyListeners();
      },
      onError: (_) {
        _isBleBusy = false;
        _isBleConnected = false;
        _bleStatusMessage = 'BLE stream error';
        notifyListeners();
      },
    );
  }

  void _handleBleJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final temp = ((decoded['t'] ?? decoded['temp']) as num?)?.toDouble();
      final hum = ((decoded['h'] ?? decoded['hum']) as num?)?.toDouble();
      if (temp == null || hum == null) return;

      _bleStatusMessage =
          'Live BLE: ${temp.toStringAsFixed(1)}°C • ${hum.toStringAsFixed(0)}%';

      final now = DateTime.now();
      _reading = CoopReading(
        temperature: temp,
        humidity: hum,
        ammoniaLevel: _reading.ammoniaLevel,
        feedLevel: _reading.feedLevel,
        waterLevel: _reading.waterLevel,
        esp32Connected: true,
        tempSensorOk: true,
        ammoniaSensorOk: _reading.ammoniaSensorOk,
        feedSensorOk: _reading.feedSensorOk,
        waterSensorOk: _reading.waterSensorOk,
        updatedTime: now,
      );

      if (temp > tempThreshold &&
          (_lastTempAlertTime == null ||
              now.difference(_lastTempAlertTime!).inMinutes >= 2)) {
        _lastTempAlertTime = now;
        _coolingHistory.insert(
          0,
          CoolingActivity(
            coolingId: 'CL-${105 + _coolingHistory.length}',
            fanStatus: true,
            pumpStatus: temp >= tempThreshold + 1.5,
            coolingStatus: 'Cooling Activated (Live DHT22)',
            triggerTemp: temp,
            timestamp: now,
          ),
        );
        _addAlert(
          title: 'High Temperature Alert (ESP32-H2)',
          message: 'Live DHT22 reading reached ${temp.toStringAsFixed(1)}°C.',
          action: 'Cooling fan activated automatically.',
          type: AlertType.highTemperature,
          severity: temp >= tempThreshold + 3.0
              ? StatusLevel.critical
              : StatusLevel.warning,
        );
      }
    } catch (_) {
      // Ignore malformed BLE packet
    }
  }

  Future<void> connectEsp32Ble() async {
    _ensureBleListener();
    _isBleBusy = true;
    _bleStatusMessage = 'Starting Bluetooth scan...';
    notifyListeners();
    try {
      await _bleMethod.invokeMethod<void>('scanAndConnect');
    } on PlatformException catch (e) {
      _isBleBusy = false;
      _bleStatusMessage = e.message ?? 'BLE not supported on this platform';
      notifyListeners();
    }
  }

  Future<void> disconnectBle() async {
    try {
      await _bleMethod.invokeMethod<void>('disconnect');
    } catch (_) {}
    _isBleBusy = false;
    _isBleConnected = false;
    _bleStatusMessage = 'Demo Mode (BLE disconnected)';
    notifyListeners();
  }

  Future<String?> connectFirebase(String url, {String auth = ''}) async {
    final trimmedUrl = url.trim();
    final trimmedAuth = auth.trim();
    try {
      final firstSnap = await _firebaseService.fetchOnce(
        databaseUrl: trimmedUrl,
        authToken: trimmedAuth,
      );
      _firebaseUrl = trimmedUrl;
      _firebaseAuth = trimmedAuth;
      _hasFirebaseReading = firstSnap != null;
      _isFirebaseConnected = true;
      _bleStatusMessage = firstSnap == null
          ? 'Firebase Connected (Waiting for ESP32E)'
          : 'Firebase Live: ${firstSnap.temperature.toStringAsFixed(1)}°C • ${firstSnap.humidity.toStringAsFixed(0)}%';
      if (firstSnap != null) {
        _applyFirebaseSnapshot(firstSnap);
      }

      _firebaseService.startPolling(
        databaseUrl: _firebaseUrl,
        authToken: _firebaseAuth,
        onData: (snap) {
          if (snap != null) {
            _applyFirebaseSnapshot(snap);
            _bleStatusMessage =
                'Firebase Live: ${snap.temperature.toStringAsFixed(1)}°C • ${snap.humidity.toStringAsFixed(0)}%';
          } else {
            _bleStatusMessage = 'Firebase Connected (No ESP32E data yet)';
          }
          notifyListeners();
        },
        onError: (_) {
          _bleStatusMessage = 'Firebase sync retrying...';
          notifyListeners();
        },
      );
      notifyListeners();
      return null;
    } catch (e) {
      return 'Connection failed: $e';
    }
  }

  void _applyFirebaseSnapshot(FirebaseCoopSnapshot snap) {
    _hasFirebaseReading = true;
    final now = DateTime.now();
    _remoteFanOn = snap.fanOn;
    _remotePumpOn = snap.pumpOn;
    _reading = CoopReading(
      temperature: snap.temperature,
      humidity: snap.humidity,
      ammoniaLevel: snap.ammoniaLevel,
      feedLevel: snap.feedLevel,
      waterLevel: snap.waterLevel,
      esp32Connected: true,
      tempSensorOk: snap.tempOk,
      ammoniaSensorOk: snap.ammoniaOk,
      feedSensorOk: snap.feedOk,
      waterSensorOk: snap.waterOk,
      updatedTime: now,
    );

    if (snap.tempOk &&
        snap.temperature > tempThreshold &&
        (_lastTempAlertTime == null ||
            now.difference(_lastTempAlertTime!).inMinutes >= 2)) {
      _lastTempAlertTime = now;
      _coolingHistory.insert(
        0,
        CoolingActivity(
          coolingId: 'CL-${105 + _coolingHistory.length}',
          fanStatus: snap.fanOn,
          pumpStatus: snap.pumpOn,
          coolingStatus: 'Cooling Activated (Firebase Live)',
          triggerTemp: snap.temperature,
          timestamp: now,
        ),
      );
      _addAlert(
        title: 'High Temperature Alert (ESP32E)',
        message:
            'Live temperature reached ${snap.temperature.toStringAsFixed(1)}°C.',
        action: 'Check coop ventilation and cooling system.',
        type: AlertType.highTemperature,
        severity: snap.temperature >= tempThreshold + 3.0
            ? StatusLevel.critical
            : StatusLevel.warning,
      );
    }

    if (snap.waterOk &&
        snap.waterLevel <= lowResourceThreshold &&
        (_lastLowWaterAlertTime == null ||
            now.difference(_lastLowWaterAlertTime!).inMinutes >= 5)) {
      _lastLowWaterAlertTime = now;
      _addAlert(
        title: 'Low Water Level (Auto Refill)',
        message:
            'Water tank dropped to ${snap.waterLevel.toStringAsFixed(0)}%.',
        action: snap.pumpOn
            ? 'Water pump relay activated automatically.'
            : 'Check water supply and tank.',
        type: AlertType.lowWater,
        severity: StatusLevel.warning,
      );
    }
  }

  void disconnectFirebase() {
    _firebaseService.stop();
    _isFirebaseConnected = false;
    _remoteFanOn = null;
    _remotePumpOn = null;
    _bleStatusMessage = 'Demo Mode (Firebase disconnected)';
    notifyListeners();
  }

  @override
  void dispose() {
    _firebaseService.dispose();
    _bleSub?.cancel();
    super.dispose();
  }
}
