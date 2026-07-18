import 'dart:convert';
import 'dart:typed_data';

class InstalledApp {
  const InstalledApp({
    required this.name,
    required this.packageName,
    this.icon,
    this.usageMilliseconds = 0,
  });

  final String name;
  final String packageName;
  final Uint8List? icon;
  final int usageMilliseconds;

  Duration get usage => Duration(milliseconds: usageMilliseconds);

  InstalledApp copyWith({int? usageMilliseconds}) => InstalledApp(
    name: name,
    packageName: packageName,
    icon: icon,
    usageMilliseconds: usageMilliseconds ?? this.usageMilliseconds,
  );

  factory InstalledApp.fromPlatform(Map<Object?, Object?> value) {
    final encoded = value['icon'] as String? ?? '';
    return InstalledApp(
      name: value['name'] as String? ?? 'Application',
      packageName: value['packageName'] as String? ?? '',
      icon: encoded.isEmpty ? null : base64Decode(encoded),
    );
  }
}

class BlockRule {
  const BlockRule({
    required this.packageName,
    required this.name,
    this.scheduleEnabled = true,
    this.limitEnabled = false,
    this.startMinutes = 9 * 60,
    this.endMinutes = 17 * 60,
    this.dailyLimitMinutes = 30,
    this.days = const [1, 2, 3, 4, 5],
    this.message = 'Ce moment est réservé à ce qui compte vraiment.',
  });

  final String packageName;
  final String name;
  final bool scheduleEnabled;
  final bool limitEnabled;
  final int startMinutes;
  final int endMinutes;
  final int dailyLimitMinutes;
  final List<int> days;
  final String message;

  BlockRule copyWith({
    bool? scheduleEnabled,
    bool? limitEnabled,
    int? startMinutes,
    int? endMinutes,
    int? dailyLimitMinutes,
    List<int>? days,
    String? message,
  }) => BlockRule(
    packageName: packageName,
    name: name,
    scheduleEnabled: scheduleEnabled ?? this.scheduleEnabled,
    limitEnabled: limitEnabled ?? this.limitEnabled,
    startMinutes: startMinutes ?? this.startMinutes,
    endMinutes: endMinutes ?? this.endMinutes,
    dailyLimitMinutes: dailyLimitMinutes ?? this.dailyLimitMinutes,
    days: days ?? this.days,
    message: message ?? this.message,
  );

  Map<String, Object> toJson() => {
    'packageName': packageName,
    'name': name,
    'scheduleEnabled': scheduleEnabled,
    'limitEnabled': limitEnabled,
    'startMinutes': startMinutes,
    'endMinutes': endMinutes,
    'dailyLimitMinutes': dailyLimitMinutes,
    'days': days,
    'message': message,
  };

  factory BlockRule.fromJson(Map<String, dynamic> value) => BlockRule(
    packageName: value['packageName'] as String,
    name: value['name'] as String? ?? 'Application',
    scheduleEnabled: value['scheduleEnabled'] as bool? ?? true,
    limitEnabled: value['limitEnabled'] as bool? ?? false,
    startMinutes: value['startMinutes'] as int? ?? 540,
    endMinutes: value['endMinutes'] as int? ?? 1020,
    dailyLimitMinutes: value['dailyLimitMinutes'] as int? ?? 30,
    days: (value['days'] as List<dynamic>? ?? const [1, 2, 3, 4, 5])
        .cast<int>(),
    message:
        value['message'] as String? ??
        'Ce moment est réservé à ce qui compte vraiment.',
  );
}
