import 'package:flutter_test/flutter_test.dart';
import 'package:focus_guard/models/focus_models.dart';

void main() {
  test('sérialise et restaure une règle complète', () {
    const rule = BlockRule(
      packageName: 'com.example.app',
      name: 'Example',
      scheduleEnabled: true,
      limitEnabled: true,
      startMinutes: 480,
      endMinutes: 1020,
      dailyLimitMinutes: 45,
      days: [1, 3, 5],
      message: 'Reste concentré.',
    );

    final restored = BlockRule.fromJson(rule.toJson());
    expect(restored.packageName, rule.packageName);
    expect(restored.days, rule.days);
    expect(restored.dailyLimitMinutes, 45);
    expect(restored.message, 'Reste concentré.');
  });

  test('crée une règle de semaine par défaut', () {
    const rule = BlockRule(packageName: 'com.example.app', name: 'Example');
    expect(rule.days, [1, 2, 3, 4, 5]);
    expect(rule.startMinutes, 540);
    expect(rule.endMinutes, 1020);
  });
}
