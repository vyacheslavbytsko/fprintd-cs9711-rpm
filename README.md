# Chipsailing CS9711 для Fedora 45

Драйвер USB-сканера отпечатков пальцев Chipsailing CS9711 (`2541:0236`).
Пакет `fprintd-cs9711` устанавливает частную библиотеку для службы `fprintd`.
Исходная задержка сброса — 250 мс.

## Установка на Fedora 45 x86_64

1. Если на ноутбуке уже установлен локальный override CS9711, сохраните
   резервную копию отпечатков и удалите override прежним скриптом.

   ```bash
   sudo systemctl stop fprintd.service
   backup_dir="$(sudo mktemp -d /var/backups/fprint-cs9711.XXXXXXXX)"
   sudo cp -a /var/lib/fprint "$backup_dir/"
   printf 'Резервная копия: %s/fprint\n' "$backup_dir"
   bash "$HOME/Documents/ChatGPT/МШП/output/install-cs9711-fedora.sh" --remove
   ```

2. Скачайте [fprintd-cs9711.repo](https://vyacheslavbytsko.github.io/fprintd-cs9711-rpm/fprintd-cs9711.repo)
   и выполните из папки загрузки:

   ```bash
   sudo dnf config-manager addrepo --from-repofile=./fprintd-cs9711.repo --overwrite
   sudo dnf --setopt=install_weak_deps=False install fprintd-cs9711
   ```

   При запросе импорта ключа сверьте отпечаток
   `6F6D 3F0B 613F E405 5A3E 292D BC9B 9B75 2A00 B4A5`.
   [Открытый ключ](https://vyacheslavbytsko.github.io/fprintd-cs9711-rpm/rpm-signing-key.asc)

3. Перезапустите службу и проверьте ранее зарегистрированный отпечаток.

   ```bash
   sudo systemctl daemon-reload
   sudo systemctl restart fprintd.service
   fprintd-list "$USER"
   fprintd-verify "$USER"
   ```

[Репозиторий DNF, бинарный и исходный RPM](https://vyacheslavbytsko.github.io/fprintd-cs9711-rpm/)

## Сборка и лицензия

GitHub Actions собирает RPM из [закреплённого upstream-коммита](https://github.com/syshlted/libfprint-Chipsailing-CS9711/tree/02b285c9703c38d308fbe47a3c566ef1e7f883ca)
в Fedora 45 x86_64, подписывает пакеты и метаданные, публикует их через GitHub Pages.
Исходный RPM содержит архив исходников и spec. Библиотека распространяется под LGPL-2.1-or-later.
