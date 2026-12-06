# Аврора — музыкальный плеер для Android

Тёмный интерфейс с лаймовым акцентом: стеклянная плавающая навигация, мини-плеер с кольцом прогресса,
полноэкранный плеер, окрашенный в цвет обложки, перемотка в виде волны.
Музыка берётся из памяти телефона (MediaStore): все папки, включая Download. Потяните список «Песни» вниз,
чтобы перечитать медиатеку. Играет в фоне, есть уведомление с управлением.

## Как получить APK без установки Flutter

1. Создайте пустой репозиторий на GitHub и загрузите в него содержимое этой папки.
2. Откройте вкладку **Actions** → **Build APK** → **Run workflow**.
3. Через 5–8 минут скачайте артефакт **aurora-player-apk**, внутри — `app-release.apk`.
4. Перекиньте файл на телефон и разрешите установку из неизвестных источников.

## Локальная сборка

```
flutter create --platforms=android --org dev.musicplayer --project-name aurora_player .
cp android_overlay/AndroidManifest.xml android/app/src/main/AndroidManifest.xml
mkdir -p android/app/src/main/kotlin/dev/musicplayer/aurora_player
cp android_overlay/MainActivity.kt android/app/src/main/kotlin/dev/musicplayer/aurora_player/
flutter build apk --release
```

## Структура

- `lib/main.dart` — запуск, провайдеры, системные панели
- `lib/shell.dart` — вкладки и мини-плеер
- `lib/screens/library_screens.dart` — песни, альбомы, исполнители, поиск
- `lib/screens/now_playing.dart` — полноэкранный плеер
- `lib/player.dart`, `lib/data.dart` — воспроизведение и медиатека
- `android_overlay/` — манифест и Kotlin-код чтения MediaStore
