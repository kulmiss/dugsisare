import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:dugsisare/core/files/file_vault.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List randomBytes(int n) {
  final r = Random(42);
  return Uint8List.fromList(List.generate(n, (_) => r.nextInt(256)));
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('vault'));
  tearDown(() => dir.deleteSync(recursive: true));

  final key = Uint8List.fromList(List.generate(32, (i) => i));

  test('encrypts a file so the PDF text is not readable on disk, and decrypts it back', () async {
    final plain = Uint8List.fromList([
      ...'%PDF-1.4 secret exam'.codeUnits,
      ...randomBytes(3 * 1024 * 1024 + 17),
    ]);
    final src = File('${dir.path}/a.part')..writeAsBytesSync(plain);
    final out = File('${dir.path}/a.enc');

    await FileVault(key, chunkSize: 1024 * 1024).encryptFile(src, out);

    final onDisk = out.readAsBytesSync();
    expect(String.fromCharCodes(onDisk.take(64)).contains('%PDF'), isFalse);
    expect(onDisk.length, greaterThan(plain.length));
    expect(await FileVault(key).decryptFile(out), plain);
  });

  test('a wrong key cannot open the file', () async {
    final src = File('${dir.path}/a.part')..writeAsBytesSync(randomBytes(5000));
    final out = File('${dir.path}/a.enc');
    await FileVault(key).encryptFile(src, out);
    final other = Uint8List.fromList(List.generate(32, (i) => 255 - i));
    await expectLater(
      FileVault(other).decryptFile(out),
      throwsA(isA<VaultException>()),
    );
  });

  test('a changed byte is detected', () async {
    final src = File('${dir.path}/a.part')..writeAsBytesSync(randomBytes(5000));
    final out = File('${dir.path}/a.enc');
    await FileVault(key).encryptFile(src, out);
    final bytes = out.readAsBytesSync();
    bytes[bytes.length - 40] ^= 1;
    out.writeAsBytesSync(bytes);
    await expectLater(
      FileVault(key).decryptFile(out),
      throwsA(isA<VaultException>()),
    );
  });

  test('chunks cannot be swapped around', () async {
    final src = File('${dir.path}/a.part')..writeAsBytesSync(randomBytes(4096));
    final out = File('${dir.path}/a.enc');
    await FileVault(key, chunkSize: 1024).encryptFile(src, out);
    final b = out.readAsBytesSync();
    const header = 8, rec = 12 + 1024 + 16;
    final swapped = Uint8List.fromList([
      ...b.sublist(0, header),
      ...b.sublist(header + rec, header + 2 * rec),
      ...b.sublist(header, header + rec),
      ...b.sublist(header + 2 * rec),
    ]);
    out.writeAsBytesSync(swapped);
    await expectLater(
      FileVault(key).decryptFile(out),
      throwsA(isA<VaultException>()),
    );
  });

  test('a cut-off file is detected', () async {
    final src = File('${dir.path}/a.part')..writeAsBytesSync(randomBytes(4096));
    final out = File('${dir.path}/a.enc');
    await FileVault(key, chunkSize: 1024).encryptFile(src, out);
    final b = out.readAsBytesSync();
    out.writeAsBytesSync(b.sublist(0, b.length - (12 + 1024 + 16)));
    await expectLater(
      FileVault(key).decryptFile(out),
      throwsA(isA<VaultException>()),
    );
  });

  test('a failed encryption leaves no half-written file behind', () async {
    final out = File('${dir.path}/a.enc');
    await expectLater(
      FileVault(key).encryptFile(File('${dir.path}/missing.part'), out),
      throwsA(isA<FileSystemException>()),
    );
    expect(dir.listSync(), isEmpty);
  });
}
