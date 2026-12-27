# Family Control v0.3.0 • Telegram

Тестовая версия для OpenWrt 25.12.x, mediatek/mt7622. Стабильный установщик v0.2.1 остаётся без изменений. Для работы дополнения нужны исходящий HTTPS к api.telegram.org, правильное время и доступ к репозиториям OpenWrt при установке зависимостей. Входящие порты не нужны.

## Установка и обновление с v0.2.1

1. Сохраните локально резервную копию /etc/config/family_control и проверенные APK v0.2.1. Убедитесь, что у вас останется доступ к роутеру по LAN. Для теста используйте запасное клиентское устройство.
2. Выберите успешный запуск Family Control CI для текущего коммита [PR #6](https://github.com/Ganzzis/luci-app-family-control/pull/6). Распакуйте family-control-mt7622-apks. Скопируйте три APK и SHA256SUMS в пустой каталог /tmp/fc-test на роутере. Не используйте install.sh для установки тестовой версии. SHA256SUMS проверяет целостность скачанных файлов. Доверие к источнику зависит от проверки репозитория и коммита CI.
3. Выполните по SSH на роутере. Сначала проверьте версию OpenWrt и целевую платформу через ubus call system board. Если они не совпадают, остановитесь.

```sh
cd /tmp/fc-test && sha256sum -c SHA256SUMS &&
apk update &&
apk add luci-base firewall4 flock ip-tiny jshn curl ca-bundle ucode ucode-mod-fs ucode-mod-ubus &&
apk --network=no --cache=no --repositories-file=/dev/null add --allow-untrusted ./luci-app-family-control-0.3.0-r1.apk ./luci-i18n-family-control-ru-0.3.0-r1.apk ./family-control-telegram-0.3.0-r1.apk
```

Разрешение неподписанных APK относится к тестовой установке. Существующий список устройств остаётся в UCI. Проверьте прежние имена и ограничения в LuCI после повторного входа. Для локального режима можно пропустить последний APK. При смене тестовой сборки с той же версией проверьте обновление файлов или используйте чистую тестовую установку.

## Привязка

1. В Telegram откройте проверенного @BotFather, отправьте /newbot, укажите имя и свободный username с окончанием bot. Используйте отдельного бота без других получателей обновлений и вебхуков. Отключите добавление в группы через /setjoingroups.
2. Откройте LuCI по доверенному HTTPS в локальной сети. Перейдите в «Сервисы → Family Control → Telegram». Вставьте токен, включите интеграцию и нажмите «Сохранить и проверить связь». Сверьте имя бота после подключения. Не передавайте токен через переписку, issue или командную строку. Повторный ввод токена сбрасывает доверенные аккаунты.
3. Нажмите «Создать код». В течение трёх минут отправьте **только код** личным сообщением боту. После пяти неверных попыток с корректным форматом создайте новый код.
4. Сверьте Telegram ID в LuCI, введите ответный код из того же личного чата и подтвердите администратора. При неожиданном запросе нажмите «Отмена». Повторите для каждого администратора, до 16 аккаунтов. Каждый может снять все блокировки.
5. Отправьте /start. Команды /menu и /status перечитывают состояние. /help показывает подсказку. Кнопки действуют 5 минут и заменяются после выбора. Если изменили правила через LuCI, обновите меню. После обрыва связи или перезапуска отправьте /menu заново. Команды, отправленные во время отключения, могут быть отброшены.

Пример на вымышленных данных, без реального чата

```text
🛡 Family Control
Планшет · 192.0.2.1
🟢 Доступ открыт

[ Планшет ]
[ Обновить ]
[ Снять все блокировки ]

После выбора устройства
[ 🟢 Разблокировать ]
[ 🔴 Бессрочно ]
[ 15 мин ] [ 30 мин ] [ 60 мин ] [ 120 мин ]
[ Другое время ]
[ ‹ К списку ]
```

Для своего интервала отправьте целое число минут от 1 до 10080. Разблокировка отменяет таймер. Общая разблокировка требует второго нажатия. При сбое после нажатия проверьте /status перед повтором. Telegram получает имена, доступные IP и состояние устройств. Не используйте конфиденциальные названия. Чаты ботов не имеют сквозного шифрования.

## Диагностика, отключение и откат

При ошибке DNS, TLS или тайм-ауте проверьте время, сертификаты и доступ самого роутера к Telegram, в том числе при активном Forkop и Fake-IP. Для проверки без токена используйте команду ниже. Не отключайте проверку сертификатов. HTTP-ответ подтверждает соединение, проверка токена выполняется отдельно в LuCI.

```sh
curl -sS -o /dev/null --connect-timeout 8 --max-time 12 -w '%{http_code}\n' https://api.telegram.org/
```

При конфликте остановите второй процесс, использующий того же бота. При утечке отзовите токен в BotFather через /revoke. Для отзыва отдельного пользователя нажмите «Отозвать». Чтобы временно остановить сервис, снимите галочку и сохраните настройки, оставив поле токена пустым. Доверенные ID и токен сохранятся. Защищайте полные резервные копии /etc как секретные данные.

Для аварийного восстановления доступа используйте локальную кнопку LuCI или family-control unblock-all. Команда ниже удаляет только дополнение и его настройки. Действующие правила и таймеры основного приложения сохраняются.

```sh
apk del family-control-telegram
```

Для полного отката удалите дополнение, скопируйте отдельно проверенную пару из релиза v0.2.1 в /tmp/fc-rollback и установите из локальных файлов. Сверьте конфигурацию с резервной копией, повторно войдите в LuCI и проверьте доступ обоих стеков IP.

```sh
cd /tmp/fc-rollback &&
apk --network=no --cache=no --repositories-file=/dev/null add --allow-untrusted ./luci-app-family-control-0.2.1-r1.apk ./luci-i18n-family-control-ru-0.2.1-r1.apk
```

## English quick start

Use the three test APKs and checksums from the successful PR workflow for the exact commit. Back up /etc/config/family_control, verify the target and use the installation commands above. Keep the signed v0.2.1 APK pair for rollback. The optional module is disabled initially.

Create a dedicated bot with /newbot in @BotFather. In local HTTPS LuCI open Services → Family Control → Telegram. Enter the token, enable Telegram and save. Check the returned username. Send the one-time code to the bot privately within three minutes. Check the candidate ID and enter the bot's reply code in LuCI. Repeat per administrator. Use /menu to get fresh controls. The bot speaks Russian. Telegram receives device aliases, IPs and access status. Replacing the token clears all administrators. Revoke compromised credentials in BotFather. Remove the add-on before downgrading the core. Physical testing with a real bot is pending.
