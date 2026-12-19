# Мандавошка

Настольная игра на доске-кресте для четырёх игроков: по 5 фишек, два кубика, домики, полёты, болото.

- `index.html` — вся игра (одна страница, работает в браузере).
- `ios/` — приложение для iPhone: игра во встроенном WKWebView (XcodeGen).
- `sounds/` — записанные звуки кубиков и фишек (уже встроены в `index.html`).

## IPA для iPhone
Сборка идёт автоматически на GitHub Actions (`.github/workflows/ios.yml`) при изменении игры или папки `ios/`,
либо вручную: Actions → «iOS Мандавошка» → Run workflow.
Результат — артефакт `Mandavoshka-unsigned-ipa`. IPA без подписи: подпишите своим сертификатом
(Sideloadly, ESign и т. п.). Bundle ID: `com.artn95.mandavoshka`.
