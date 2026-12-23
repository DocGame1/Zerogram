# ZEROgram · Swiftgram 13.5.1

Экспериментальная ветка для iOS. Исходники [Swiftgram](https://github.com/Swiftgram/Telegram-iOS) загружаются по коммиту из swiftgram.ref. Лицензии и авторство исходного проекта сохраняются.

В корне этой ветки выполните команды для локальной подготовки исходников.

```sh
git clone --filter=blob:none https://github.com/Swiftgram/Telegram-iOS.git upstream
git -C upstream checkout --detach "$(cat swiftgram.ref)"
python3 verify.py upstream
git -C upstream submodule update --init --recursive
```

verify.py проверяет 35 свойств и дважды применяет integrate.py для проверки повторяемости. В настройках рядом с оформлением появляется ZEROgram на iOS 15+. Переключатели пишут в SGSimpleSettings. Изменения нужно проверить в клиенте после перезапуска. Студия с 11 пресетами использует собственные настройки только для примеров.

client.yml проверяет сборку для симулятора без рабочих ключей. Версия Xcode в versions.json — 27.1, на другом Xcode возможны ошибки. studio.yml отдельно собирает демонстрационную ZeroStudio.ipa без мессенджера. Не публикуйте ключи, профили или сертификаты.

Перенос тем в реальные чаты, автоматический стиль отправки, локальные закрепления и плагины остаются отдельными задачами.
