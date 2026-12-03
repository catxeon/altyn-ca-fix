# altyn-ca-fix

RAM-only **KernelSU** модуль, который добавляет официальный промежуточный сертификат **Sectigo Public Server Authentication CA DV R36** (`0d0afc8d.0`) в хранилище Conscrypt (`/apex/com.android.conscrypt/cacerts`) через `tmpfs`, не изменяя `/system` и раздел `apex` на диске.

## Зачем это нужно

В Android 17 Conscrypt по умолчанию включает постквантовый обмен ключами `X25519MLKEM768` в TLS 1.3. При таком `ClientHello` сервер `altyn-i.kz` (за `ddos-guard`) отправляет только конечный сертификат без промежуточного `Sectigo Public Server Authentication CA DV R36`, из-за чего приложение падает с `CertPathValidatorException`.

В отличие от LSPosed-хуков (из-за которых у сторонних SDK вроде Oz Forensics могут срабатывать внутренние проверки), добавление официального промежуточного сертификата в `tmpfs` решает проблему на уровне системного доверия TLS без инъекции кода в процессы приложений и без изменения системных разделов.

## Как работает

1. При первом запуске [apply.sh](apply.sh) монтирует `tmpfs` в `/dev/altyn_cacerts`, копирует туда все штатные сертификаты из `/apex/com.android.conscrypt/cacerts` и добавляет `cacerts/0d0afc8d.0`.
2. Выставляет владельца `0:2000` (`root:shell`) на каталог и `1000:1000` (`system:system`) на файлы, права `0755`/`0644`, SELinux-контекст `u:object_r:system_security_cacerts_file:s0` и перемонтирует `/dev/altyn_cacerts` в `ro`.
3. Через `nsenter` пробрасывает `mount -o bind /dev/altyn_cacerts /apex/com.android.conscrypt/cacerts` в mount namespace процессов `init` (PID `1`), `zygote64`, `zygote`, `webview_zygote` и `adbd`.
4. Поддерживает три сценария:
   - **Живая установка без перезагрузки** ([customize.sh](customize.sh)) — удобно при временном root;
   - **Обычная загрузка** ([post-fs-data.sh](post-fs-data.sh) и [service.sh](service.sh));
   - **Кнопка Action в KernelSU Manager** ([action.sh](action.sh)) для ручного повторного применения.

## Установка

1. Скачайте `altyn-ca-fix-v1.0.zip` из раздела **Releases**.
2. Откройте **KernelSU Manager -> Модули -> Установить** и выберите скачанный архив.
3. При временном root перезагрузка не обязательна — `customize.sh` сразу применит подмену в RAM. Лог работы пишется в `/dev/altyn_cacerts.log`.
