# Публикация Claude Pet

Ниже — безопасный порядок первой публикации в Visual Studio Marketplace.

## 1. Подготовьте аккаунты

1. Создайте или используйте Microsoft account.
2. На странице управления Visual Studio Marketplace создайте издателя.
3. Выберите постоянный уникальный Publisher ID. Его нельзя путать с отображаемым именем.
4. Репозиторий проекта: <https://github.com/kotashovv/claude-pet-vs>.

Официальная инструкция: <https://code.visualstudio.com/api/working-with-extensions/publishing-extension>

## 2. Заполните сведения о проекте

Перед публикацией замените значения в примере ниже на реальные:

```json
{
  "publisher": "YOUR_PUBLISHER_ID",
  "repository": {
    "type": "git",
    "url": "https://github.com/kotashovv/claude-pet-vs.git"
  },
  "homepage": "https://github.com/kotashovv/claude-pet-vs#readme",
  "bugs": {
    "url": "https://github.com/kotashovv/claude-pet-vs/issues"
  }
}
```

Не публикуйте пакет со значением `"publisher": "local"`: оно предназначено только для локальной сборки.

URL репозитория уже заполнен. Для публикации остаётся заменить только Publisher ID; после этого `vsce` сможет собрать README с корректными ссылками на изображения.

## 3. Финальная проверка

```powershell
npm ci
npm test
npm run package
```

Проверьте новый `.vsix` на чистом профиле VS Code:

1. Запустите `Extensions: Install from VSIX...`.
2. Убедитесь, что краб появляется после запуска.
3. Проверьте автоматический статус и команду тестового уведомления.
4. Проверьте перемещение, стены, потолок, скрытие за краем и несколько агентов.
5. Откройте настройки и убедитесь, что все подписи понятны.

## 4. Опубликуйте

Интерактивный вариант:

```powershell
npx @vscode/vsce login YOUR_PUBLISHER_ID
npx @vscode/vsce publish
```

Либо загрузите собранный `.vsix` вручную на странице издателя Marketplace. Секреты и токены нельзя добавлять в репозиторий, документацию или скриншоты.

## 5. После публикации

1. Откройте публичную страницу расширения и проверьте README, изображения и ссылки.
2. Установите расширение из Marketplace на чистом профиле.
3. Создайте GitHub Release с тем же номером версии.
4. Для следующего релиза обновите `version` и `CHANGELOG.md`, затем повторите тесты и публикацию.

## Готовые материалы

- `media/icon.png` — иконка расширения.
- `media/hero.png` — обложка и social preview.
- `media/features.png` — обзор состояний и микрокрабов.
- `media/notifications.png` — уведомления и поведение у стены.
- `docs/MARKETPLACE_COPY.md` — готовый текст карточки.
- `PRIVACY.md` — декларация приватности.
- `SECURITY.md` — правила сообщения об уязвимостях.

Перед публикацией стоит проверить актуальные правила использования названий и визуальных обозначений Anthropic. В README уже добавлена явная пометка о неофициальном проекте.
