import 'dart:io';

import 'package:app_signal/data/windows_updater.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('compareVersions', () {
    expect(compareVersions('1.0.5+6', '1.0.5+6'), 0);
    expect(compareVersions('1.0.6+7', '1.0.5+6'), greaterThan(0));
    expect(compareVersions('1.0.5+6', '1.0.6+7'), lessThan(0));
    expect(compareVersions('1.0.10+12', '1.0.9+11'), greaterThan(0));
    expect(compareVersions('1.0.5+7', '1.0.5+6'), greaterThan(0));
  });

  test('AppcastItem.parse', () {
    final item = AppcastItem.parse(File(
      'windows/installer/appcast-windows.template.xml',
    ).readAsStringSync());
    expect(item!.version, 'TAM_SURUM');
    expect(item.installerArgs, contains('/VERYSILENT'));
  });

  // Gerçek kurulum dosyasıyla imza denetimi. Yerelde:
  // UPDATE_EXE=...\AppSignal-1.0.5-setup.exe UPDATE_XML=...\appcast-windows.xml
  test('verifySignature', () async {
    final exe = Platform.environment['UPDATE_EXE'];
    final xml = Platform.environment['UPDATE_XML'];
    if (exe == null || xml == null) return;
    final item = AppcastItem.parse(File(xml).readAsStringSync())!;
    final bytes = File(exe).readAsBytesSync();
    const key = 'xbpWRscxgv5NFh/9HNIqhZUigLLhBnuBh8PK7skiqZU=';
    expect(await verifySignature(bytes, item.signature, key), isTrue);
    expect(await verifySignature([...bytes, 0], item.signature, key), isFalse);
  });
}
