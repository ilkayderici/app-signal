# Mac'te yapılacaklar

## Sessiz güncelleme (Windows'taki gibi)

Windows'ta güncelleme artık hiçbir pencere göstermeden kuruluyor (`lib/data/windows_updater.dart`): appcast okunur, kurulum indirilir, EdDSA imzası doğrulanır, `/VERYSILENT` ile kurulur, uygulama yeniden açılır.

Mac'te hâlâ Sparkle'ın "yeni sürüm mevcut" penceresi çıkıyor. Aynısını Mac'te de yap. Windows makinesinde denenemediği için burada bekliyor.

1. `macos/Runner/Info.plist` içine ekle:
   ```xml
   <key>SUAutomaticallyUpdate</key>
   <true/>
   <key>SUAllowsAutomaticUpdates</key>
   <true/>
   ```
   Sparkle güncellemeyi arka planda indirir ve sorgusuz kurar. `SUEnableAutomaticChecks` zaten açık; ilk açılışta izin sormaz.
2. Sorun: Sparkle indirilen güncellemeyi ancak uygulama kapanırken kurar. App Signal menü çubuğu uygulaması (`LSUIElement`), çoğu zaman hiç kapanmaz; güncelleme uzun süre bekler. Sparkle bir süre sonra yine "kurmaya hazır" uyarısı gösterebilir.
3. Tam sessizlik için: `auto_updater_macos` eklentisi yerine Swift tarafında (`macos/Runner/MainFlutterWindow.swift` ya da `AppDelegate.swift`) `SPUUpdater` + kendi `SPUUserDriver`'ını kur. Sürücü her adımı kullanıcıya göstermeden onaylasın; güncelleme indirilince `reply(.install)` ile hemen kurup yeniden başlatsın. Dart tarafı (`lib/data/updater.dart`) bir method channel ile `checkForUpdatesInBackground` çağırsın.
   - Daha basit seçenek: 1. adımla birlikte, uygulama boştayken (ör. pencere kapalı ve gece) `exit(0)` yerine Sparkle'a `installUpdatesIfAvailable`/yeniden başlatma yaptıran küçük bir kanal.
4. Elle dene: eski sürümü kur, yeni sürümü yayınla, pencere çıkmadan güncellendiğini ve yeniden açıldığını gör.
5. "Güncellemeleri denetle" düğmesi Mac'te `Updater.checkNow()` için `null` alır (sonucu Sparkle gösterir). Sessiz sürücüye geçince Windows'taki gibi `UpdateResult` döndür; ayarlar ekranı mesajı zaten gösteriyor.
