import 'dart:async';
import 'dart:io';

import 'package:auto_updater/auto_updater.dart';
import 'package:flutter/foundation.dart';

import 'windows_updater.dart';

export 'windows_updater.dart' show UpdateResult;

/// Tam otomatik güncelleme: macOS'ta Sparkle, Windows'ta WindowsUpdater.
///
/// Uygulama günde bir kez GitHub'daki son sürümün appcast dosyasına bakar.
/// macOS'ta Sparkle kendi penceresini açar, indirir, imzayı (EdDSA)
/// doğrular, kurar ve yeniden başlatır. Windows'ta aynı işi pencere
/// göstermeden WindowsUpdater yapar.
class Updater {
  Updater._();

  static const _base =
      'https://github.com/ilkayderici/app-signal/releases/latest/download';

  static String get feedUrl =>
      '$_base/${Platform.isWindows ? 'appcast-windows.xml' : 'appcast.xml'}';

  /// Hata ayıklama derlemesinde çalışmaz; yerel derleme güncellenmesin.
  static Future<void> start() async {
    if (kDebugMode) return;
    if (Platform.isWindows) {
      // Açılışı yavaşlatmasın; biraz sonra, sonra günde bir.
      Timer(const Duration(seconds: 30), () {
        WindowsUpdater.check(feedUrl);
        Timer.periodic(
          const Duration(hours: 24),
          (_) => WindowsUpdater.check(feedUrl),
        );
      });
      return;
    }
    try {
      await autoUpdater.setFeedURL(feedUrl);
      await autoUpdater.setScheduledCheckInterval(86400);
      await autoUpdater.checkForUpdates(inBackground: true);
    } catch (e) {
      debugPrint('Güncelleme denetimi başlamadı: $e');
    }
  }

  /// Menüden elle denetim. macOS'ta Sparkle sonucu kendi penceresinde
  /// gösterir (null döner); Windows'ta sonucu çağıran gösterir.
  static Future<UpdateResult?> checkNow() async {
    if (Platform.isWindows) return WindowsUpdater.check(feedUrl);
    try {
      await autoUpdater.setFeedURL(feedUrl);
      await autoUpdater.checkForUpdates();
    } catch (e) {
      debugPrint('Güncelleme denetimi başarısız: $e');
    }
    return null;
  }
}
