import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/focus_models.dart';

class FocusGuardStore extends ChangeNotifier {
  static const _channel = MethodChannel('focus_guard/native');
  static const _storageKey = 'focus_guard.config.v1';

  bool enabled = true;
  bool loading = true;
  bool usageAccess = false;
  bool accessibilityAccess = false;
  String? error;
  List<InstalledApp> apps = [];
  Map<String, BlockRule> rules = {};
  List<String> websites = [];

  int get protectedCount => rules.length + websites.length;
  int get totalUsageMilliseconds =>
      apps.fold(0, (sum, app) => sum + app.usageMilliseconds);

  Future<void> initialize() async {
    await _loadConfig();
    await refresh();
  }

  Future<void> _loadConfig() async {
    final raw = (await SharedPreferences.getInstance()).getString(_storageKey);
    if (raw == null) return;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      enabled = json['enabled'] as bool? ?? true;
      rules = {
        for (final rule in (json['apps'] as List<dynamic>? ?? const []))
          (rule as Map<String, dynamic>)['packageName'] as String:
              BlockRule.fromJson(rule),
      };
      websites = (json['websites'] as List<dynamic>? ?? const [])
          .cast<String>();
    } catch (_) {
      error = 'Les anciennes règles n’ont pas pu être chargées.';
    }
  }

  Map<String, Object> get configJson => {
    'enabled': enabled,
    'apps': rules.values.map((rule) => rule.toJson()).toList(),
    'websites': websites,
  };

  Future<void> _saveAndSync() async {
    final raw = jsonEncode(configJson);
    await (await SharedPreferences.getInstance()).setString(_storageKey, raw);
    if (Platform.isAndroid) {
      await _channel.invokeMethod<void>('syncRules', {'json': raw});
    }
    notifyListeners();
  }

  Future<void> refresh() async {
    loading = apps.isEmpty;
    error = null;
    notifyListeners();
    try {
      if (!Platform.isAndroid) {
        loading = false;
        error = 'FocusGuard doit être lancé sur Android.';
        notifyListeners();
        return;
      }
      usageAccess =
          await _channel.invokeMethod<bool>('hasUsageAccess') ?? false;
      accessibilityAccess =
          await _channel.invokeMethod<bool>('isAccessibilityEnabled') ?? false;
      final values =
          await _channel.invokeListMethod<Object?>('getInstalledApps') ??
          const [];
      final usageRaw =
          await _channel.invokeMapMethod<Object?, Object?>('getUsageToday') ??
          const {};
      final usage = usageRaw.map(
        (key, value) => MapEntry(key.toString(), (value as num).toInt()),
      );
      apps = values
          .whereType<Map<Object?, Object?>>()
          .map(InstalledApp.fromPlatform)
          .map(
            (app) =>
                app.copyWith(usageMilliseconds: usage[app.packageName] ?? 0),
          )
          .toList();
      loading = false;
      await _saveAndSync();
    } on PlatformException catch (exception) {
      loading = false;
      error =
          exception.message ?? 'Android n’a pas pu charger les applications.';
      notifyListeners();
    }
  }

  Future<void> refreshPermissionsAndUsage() async {
    if (!Platform.isAndroid) return;
    usageAccess = await _channel.invokeMethod<bool>('hasUsageAccess') ?? false;
    accessibilityAccess =
        await _channel.invokeMethod<bool>('isAccessibilityEnabled') ?? false;
    if (usageAccess) {
      final raw =
          await _channel.invokeMapMethod<Object?, Object?>('getUsageToday') ??
          const {};
      final usage = raw.map(
        (key, value) => MapEntry(key.toString(), (value as num).toInt()),
      );
      apps = apps
          .map(
            (app) =>
                app.copyWith(usageMilliseconds: usage[app.packageName] ?? 0),
          )
          .toList();
    }
    notifyListeners();
  }

  Future<void> openUsageSettings() =>
      _channel.invokeMethod<void>('openUsageAccessSettings');
  Future<void> openAccessibilitySettings() =>
      _channel.invokeMethod<void>('openAccessibilitySettings');

  Future<void> setEnabled(bool value) async {
    enabled = value;
    await _saveAndSync();
  }

  Future<void> toggleApp(InstalledApp app, bool selected) async {
    if (selected) {
      rules[app.packageName] = BlockRule(
        packageName: app.packageName,
        name: app.name,
      );
    } else {
      rules.remove(app.packageName);
    }
    await _saveAndSync();
  }

  Future<void> updateRule(BlockRule rule) async {
    rules[rule.packageName] = rule;
    await _saveAndSync();
  }

  Future<bool> addWebsite(String value) async {
    var domain = value.trim().toLowerCase();
    domain = domain.replaceFirst(RegExp(r'^https?://'), '').split('/').first;
    if (domain.startsWith('www.')) domain = domain.substring(4);
    if (domain.isEmpty || !domain.contains('.') || websites.contains(domain)) {
      return false;
    }
    websites = [...websites, domain]..sort();
    await _saveAndSync();
    return true;
  }

  Future<void> removeWebsite(String domain) async {
    websites = websites.where((value) => value != domain).toList();
    await _saveAndSync();
  }
}
