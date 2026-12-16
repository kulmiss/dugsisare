import 'package:dugsisare/core/storage/prefs.dart';
import 'package:dugsisare/features/reader/last_read.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> container(Map<String, Object> prefs) async {
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(sp)],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('fast page turns are remembered at once and written once', () async {
    final c = await container({});
    final last = c.read(lastReadProvider.notifier);
    for (var p = 2; p <= 40; p++) {
      await last.save('exam:11', p);
    }
    expect(last.pageFor('exam:11'), 40);
    expect(c.read(sharedPreferencesProvider).getInt('page:exam:11'), isNull);

    await last.flush();
    expect(c.read(sharedPreferencesProvider).getInt('page:exam:11'), 40);
    expect(c.read(lastReadProvider)!.page, 40);
  });

  test('writes on its own shortly after the last turn', () async {
    final c = await container({});
    await c.read(lastReadProvider.notifier).save('book:21', 7);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    expect(c.read(sharedPreferencesProvider).getInt('page:book:21'), 7);
  });

  test('a damaged saved value does not stop the app', () async {
    final c = await container({'last_read': '{oops'});
    expect(c.read(lastReadProvider), isNull);
  });
}
