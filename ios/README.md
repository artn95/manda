# Мандавошка для iPhone

Обёртка: игра (`Resources/index.html`) открывается во встроенном WKWebView.

## Как получить IPA
Сборка идёт на GitHub (macOS), workflow `.github/workflows/ios-mandavoshka.yml`.
Он запускается при пуше в папку `ios-mandavoshka/` или вручную (Actions → iOS Мандавошка → Run workflow).
Результат — артефакт `Mandavoshka-unsigned-ipa` с файлом `Mandavoshka-unsigned.ipa`.

IPA собран **без подписи**. Подпишите его своим сертификатом разработчика и профилем
(например, в Sideloadly, ESign или через `codesign` на Mac), Bundle ID: `com.artn95.mandavoshka`
(можно заменить при подписи на свой из профиля).

## Собрать на своём Mac
```
brew install xcodegen
cd ios-mandavoshka && xcodegen
open Mandavoshka.xcodeproj   # выбрать свою команду в Signing и запустить на iPhone
```
