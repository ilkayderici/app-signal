import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

import 'net_retry.dart';

/// Denetimin sonucu. Elle denetimde kullanıcıya gösterilir.
enum UpdateResult { upToDate, installing, failed }

/// Windows'ta pencere göstermeden güncelleme.
///
/// WinSparkle her yeni sürümde "Güncellemeyi yükle" penceresi açıyordu.
/// Bunun yerine appcast'i kendimiz okuyoruz: yeni sürüm varsa kurulumu
/// indirir, EdDSA imzasını (WinSparkle ile aynı anahtar, Runner.rc) doğrular,
/// Inno Setup'ı /VERYSILENT ile başlatır ve uygulamadan çıkarız. Kurulum
/// bitince uygulamayı kendisi yeniden açar (app_signal.iss, [Run]).
class WindowsUpdater {
  WindowsUpdater._();

  /// Runner.rc içindeki EdDSAPub ile aynı olmalı.
  static const _publicKey = 'xbpWRscxgv5NFh/9HNIqhZUigLLhBnuBh8PK7skiqZU=';

  static const _defaultArgs = [
    '/VERYSILENT',
    '/SUPPRESSMSGBOXES',
    '/SP-',
    '/NOCANCEL',
    '/NORESTART',
  ];

  static bool _busy = false;

  static Future<UpdateResult> check(String feedUrl) async {
    if (_busy) return UpdateResult.installing;
    _busy = true;
    final client = retrying(http.Client());
    try {
      final res = await client.get(Uri.parse(feedUrl));
      if (res.statusCode != 200) {
        throw HttpException('appcast ${res.statusCode}');
      }
      final item = AppcastItem.parse(utf8.decode(res.bodyBytes));
      if (item == null) throw const FormatException('appcast boş');

      final info = await PackageInfo.fromPlatform();
      final current = '${info.version}+${info.buildNumber}';
      if (compareVersions(item.version, current) <= 0) {
        _busy = false;
        return UpdateResult.upToDate;
      }

      final bytes = (await client.get(Uri.parse(item.url))).bodyBytes;
      if (item.length != null && bytes.length != item.length) {
        throw FormatException('boyut ${bytes.length} != ${item.length}');
      }
      if (!await verifySignature(bytes, item.signature, _publicKey)) {
        throw const FormatException('imza doğrulanamadı');
      }

      final dir = await Directory.systemTemp.createTemp('app_signal_update');
      final exe = File('${dir.path}\\AppSignal-${item.shortVersion}-setup.exe');
      await exe.writeAsBytes(bytes, flush: true);
      await Process.start(
        exe.path,
        item.installerArgs ?? _defaultArgs,
        mode: ProcessStartMode.detached,
      );
      // Kurulum açık uygulamayı zaten kapatır (CloseApplications=force);
      // dosyalar kilitli kalmasın diye beklemeden çık.
      exit(0);
    } catch (e) {
      debugPrint('Windows güncellemesi başarısız: $e');
      _busy = false;
      return UpdateResult.failed;
    } finally {
      client.close();
    }
  }
}

/// appcast-windows.xml içindeki ilk öğe.
class AppcastItem {
  AppcastItem({
    required this.version,
    required this.shortVersion,
    required this.url,
    required this.signature,
    this.length,
    this.installerArgs,
  });

  final String version;
  final String shortVersion;
  final String url;
  final String signature;
  final int? length;
  final List<String>? installerArgs;

  static AppcastItem? parse(String xml) {
    String? tag(String name) =>
        RegExp('<$name>\\s*([^<]+?)\\s*</$name>').firstMatch(xml)?.group(1);
    final enclosure = RegExp(r'<enclosure\b[^>]*>').firstMatch(xml)?.group(0);
    if (enclosure == null) return null;
    String? attr(String name) =>
        RegExp('$name="([^"]*)"').firstMatch(enclosure)?.group(1);

    final version = tag('sparkle:version') ?? attr('sparkle:version');
    final url = attr('url');
    final signature = attr('sparkle:edSignature');
    if (version == null || url == null || signature == null) return null;
    final args = attr('sparkle:installerArguments');
    return AppcastItem(
      version: version,
      shortVersion:
          tag('sparkle:shortVersionString') ?? version.split('+').first,
      url: url,
      signature: signature,
      length: int.tryParse(attr('length') ?? ''),
      installerArgs: args
          ?.split(RegExp(r'\s+'))
          .where((a) => a.isNotEmpty)
          .toList(),
    );
  }
}

/// "1.0.5+6" biçimindeki sürümleri karşılaştırır: önce noktalı kısım,
/// sonra + sonrası build numarası. Eksik parça 0 sayılır.
int compareVersions(String a, String b) {
  List<int> parts(String v) {
    final plus = v.split('+');
    final nums = plus.first
        .split('.')
        .map((p) => int.tryParse(p.replaceAll(RegExp(r'\D'), '')) ?? 0)
        .toList();
    while (nums.length < 3) {
      nums.add(0);
    }
    nums.add(plus.length > 1 ? int.tryParse(plus[1]) ?? 0 : 0);
    return nums;
  }

  final x = parts(a), y = parts(b);
  for (var i = 0; i < x.length && i < y.length; i++) {
    if (x[i] != y[i]) return x[i].compareTo(y[i]);
  }
  return 0;
}

Future<bool> verifySignature(
  List<int> data,
  String signatureB64,
  String publicKeyB64,
) async {
  try {
    return await Ed25519().verify(
      data,
      signature: Signature(
        base64.decode(signatureB64),
        publicKey: SimplePublicKey(
          base64.decode(publicKeyB64),
          type: KeyPairType.ed25519,
        ),
      ),
    );
  } catch (_) {
    return false;
  }
}
