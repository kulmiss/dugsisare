import 'dart:async';

import 'package:dugsisare/core/storage/secure_store.dart';
import 'package:flutter_test/flutter_test.dart';

class CountingStore extends MemorySecureStore {
  CountingStore([super.initial]);
  int reads = 0;
  Completer<void>? hold;

  @override
  Future<String?> read(String key) async {
    reads++;
    final value = await super.read(key);
    await hold?.future;
    return value;
  }
}

void main() {
  test('the token is read from the keystore once, not per request', () async {
    final s = CountingStore({'api_token': 'a'});
    expect(await s.readToken(), 'a');
    expect(await s.readToken(), 'a');
    expect(s.reads, 1);
  });

  test('signing out and in again is seen at once', () async {
    final s = CountingStore({'api_token': 'a'});
    await s.readToken();
    await s.delete('api_token');
    expect(await s.readToken(), isNull);
    await s.write('api_token', 'b');
    expect(await s.readToken(), 'b');
  });

  test('a slow answer from before sign-out is not kept', () async {
    final s = CountingStore({'api_token': 'a'});
    final hold = s.hold = Completer<void>();
    final slow = s.readToken();
    await Future<void>.delayed(Duration.zero);
    await s.delete('api_token');
    s.hold = null;
    hold.complete();
    expect(await slow, isNull);
    expect(await s.readToken(), isNull);
  });
}
