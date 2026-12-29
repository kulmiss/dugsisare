import 'package:dugsisare/core/analytics/analytics.dart';

/// Records pages and events instead of sending them.
class FakeAnalytics implements Analytics {
  final screens = <String>[];
  final events = <(String, Map<String, Object>)>[];

  Iterable<String> get eventNames => events.map((e) => e.$1);

  @override
  void screen(String name) => screens.add(name);

  @override
  void event(String name, [Map<String, Object> details = const {}]) =>
      events.add((name, details));
}
