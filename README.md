# Desktop Cleaner

Приложение для строки меню macOS: переносит всё с рабочего стола (или другой папки) в выбранную папку, раскладывая по месяцам или по дням. Файлы не удаляются, последнюю уборку можно отменить.

- Уборка вручную или фоновым агентом: каждый день или каждую неделю
- Группировка: всё в одну папку, по месяцам (`YYYY-MM`) или по дням (`YYYY-MM-DD`)
- Можно пропускать файлы с метками Finder
- Отмена последней уборки, уведомления, автозапуск при входе

Требуется macOS 15 Sequoia или новее.

## Установка

```sh
brew tap skar404/desktop-cleaner https://github.com/skar404/desktop-cleaner
brew install --cask desktop-cleaner
```

## Сборка

Откройте `clean.xcodeproj` в Xcode или выполните:

```sh
xcodebuild -project clean.xcodeproj -scheme clean test
```

## Релиз

```sh
NOTARY_PROFILE=<профиль notarytool> scripts/release.sh
```

Скрипт собирает, подписывает Developer ID и нотаризует приложение, а затем печатает путь к zip и его sha256. Zip загружается в GitHub Release `v<версия>`, а `version` и `sha256` обновляются в `Casks/desktop-cleaner.rb`.
