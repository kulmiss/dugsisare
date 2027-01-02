import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads the real app font and the icon font so golden images show real
/// text and icons, not grey boxes.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final jakarta = FontLoader('PlusJakartaSans');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    jakarta.addFont(_load('assets/fonts/PlusJakartaSans-$w.ttf'));
  }
  await jakarta.load();
  await (FontLoader(
    'SubjectIcons',
  )..addFont(_load('assets/fonts/SubjectIcons.ttf'))).load();

  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) {
    final icons = File(
      '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    if (icons.existsSync()) {
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
      await loader.load();
    }
  }
  // The fonts of the formulas come with their package.
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final font in manifest.cast<Map<String, dynamic>>()) {
    final family = font['family'] as String;
    if (!family.contains('KaTeX')) continue;
    final loader = FontLoader(family);
    for (final f in font['fonts'] as List) {
      loader.addFont(rootBundle.load((f as Map)['asset'] as String));
    }
    await loader.load();
  }
  await testMain();
}

Future<ByteData> _load(String path) async =>
    ByteData.sublistView(File(path).readAsBytesSync());
