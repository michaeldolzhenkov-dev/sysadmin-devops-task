================================================================================
ТЕСТОВОЕ ЗАДАНИЕ: DEVOPS ENGINEER / SYSTEM ADMINISTRATOR
================================================================================

Структура репозитория:
├── docker-compose.yml       # Описание сервисов nginx и python-приложения
├── nginx/
│   ├── nginx.conf           # Конфигурация reverse proxy, TLS и редиректов
│   └── certs/               # Каталог для SSL-сертификатов (генерируются при развертывании)
├── app/
│   └── app.py               # Легковесный HTTP-сервер на Python, возвращающий заголовки
├── data/
│   └── sample.txt           # Каталог с данными для резервного копирования
├── scripts/
│   ├── backup.sh            # Скрипт бэкапа с ротацией, логированием и flock
│   └── healthcheck.sh       # Скрипт проверки доступности по локальному HTTPS
└── README.txt               # Документация, выводы проверок и разбор кейсов

1. КОМАНДЫ "С НУЛЯ": РАЗВЕРТЫВАНИЕ НА ЧИСТОЙ МАШИНЕ (DEBIAN 12)

Шаг 0. Генерация пары SSH-ключей на локальной машине (клиенте):
    ssh-keygen -t ed25519 -C "devops-task" -f ~/.ssh/id_ed25519_devops
    cat ~/.ssh/id_ed25519_devops.pub

Шаг 1. Подготовка пользователя с правами sudo и настройка SSH (выполняется под root):

    adduser --disabled-password --gecos "" devops
    usermod -aG sudo devops
    echo "devops ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/devops
    chmod 440 /etc/sudoers.d/devops
    mkdir -p /home/devops/.ssh && chmod 700 /home/devops/.ssh
    echo "<СОДЕРЖИМОЕ_id_ed25519_devops.pub>" > /home/devops/.ssh/authorized_keys
    chmod 600 /home/devops/.ssh/authorized_keys
    chown -R devops:devops /home/devops/.ssh

Проверка входа по ключу и прав sudo во втором окне терминала до отключения root:


    ssh -i ~/.ssh/id_ed25519_devops devops@<IP_СЕРВЕРА>
    sudo whoami

    cat << 'EOF' > /etc/ssh/sshd_config.d/99-hardening.conf
    PermitRootLogin no
    PasswordAuthentication no
    PubkeyAuthentication yes
    ChallengeResponseAuthentication no
    UsePAM yes
    EOF

    systemctl restart sshd

Шаг 2. Настройка Firewall (UFW) (далее все команды выполняются под пользователем devops):
    sudo apt update && sudo apt install -y ufw
    sudo ufw default deny incoming
    sudo ufw default allow outgoing
    sudo ufw allow 22/tcp
    sudo ufw allow 80/tcp
    sudo ufw allow 443/tcp
    sudo ufw --force enable

Шаг 3. Установка и запуск Docker + Docker Compose Plugin:
    sudo apt install -y ca-certificates curl openssl
    sudo apt update && sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
    sudo systemctl enable --now docker
    sudo systemctl status docker --no-pager
    sudo usermod -aG docker devops

Шаг 4. Размещение проекта, генерация SSL-сертификата и запуск стека:
    sudo mkdir -p /opt/devops-task && sudo chown -R devops:devops /opt/devops-task
    cd /opt/devops-task

(разместить файлы проекта: docker-compose.yml, nginx/nginx.conf, app/app.py, scripts/*)

    mkdir -p nginx/certs data
    echo "test data $(date)" > data/sample.txt

    openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
   -keyout nginx/certs/selfsigned.key \
   -out nginx/certs/selfsigned.crt \
   -subj "/C=BY/ST=Mogilev/L=Mogilev/O=DevOpsTask/CN=localhost"
    sudo docker compose up -d

Шаг 5. Настройка скриптов эксплуатации и ежедневного бэкапа:
    chmod +x scripts/backup.sh scripts/healthcheck.sh
    sudo /opt/devops-task/scripts/backup.sh
    sudo tee /etc/cron.d/devops-backup > /dev/null << 'EOF'
    SHELL=/bin/bash
    PATH=/usr/local/sbin:/usr/local/bin:/sbin:/bin:/usr/sbin:/usr/bin
    0 3 * * * root /opt/devops-task/scripts/backup.sh
    EOF
    sudo chmod 644 /etc/cron.d/devops-backup

2. ПРОВЕРКИ И ВЫВОД КОМАНД

2.1. Статус контейнеров (sudo docker compose ps):
$ sudo docker compose ps

CONTAINER ID   IMAGE                                          COMMAND                  CREATED             STATUS                   PORTS                                                                                                NAMES
2ae03b1341b2   nginx:1.27-alpine                              "/docker-entrypoint.…"   About an hour ago   Up 6 minutes (healthy)   0.0.0.0:80->80/tcp, [::]:80->80/tcp, 0.0.0.0:443->443/tcp, [::]:443->443/tcp                         reverse_proxy
3d157b354170   python:3.12-slim                               "python3 /app/app.py"    About an hour ago   Up 6 minutes                                                                                                                  backend_app

2.2. Проверка HTTP -> HTTPS редиректа (curl -I http://127.0.0.1):
$ curl -I http://127.0.0.1
HTTP/1.1 301 Moved Permanently
Server: nginx/1.27.5
Date: Sun, 13 Dec 2026 20:23:04 GMT
Content-Type: text/html
Content-Length: 169
Connection: keep-alive
Location: https://127.0.0.1/

2.3. Проверка HTTPS и проксирования заголовков (curl -k -i https://127.0.0.1):
$ curl -k -i https://127.0.0.1
HTTP/1.1 200 OK
Server: nginx/1.27.5
Date: Sun, 13 Dec 2026 20:23:47 GMT
Content-Type: application/json
Content-Length: 181
Connection: keep-alive

{
  "status": "ok",
  "path": "/",
  "headers": {
    "Host": "127.0.0.1",
    "X-Real-IP": "172.19.0.1",
    "X-Forwarded-For": "172.19.0.1",
    "X-Forwarded-Proto": "https"
  }
}

2.4. Проверка конфигурации Nginx (sudo docker compose exec nginx nginx -t):
$ sudo docker compose exec nginx nginx -t
nginx: the configuration file /etc/nginx/nginx.conf syntax is ok
nginx: configuration file /etc/nginx/nginx.conf test is successful

2.5. Проверка пользователя, sudo, SSH и Firewall:
$ id devops && sudo whoami
uid=1001(devops) gid=1001(devops) groups=1001(devops),27(sudo),100(users)
root

$ sudo sshd -T | grep -E "permitrootlogin|passwordauthentication|pubkeyauthentication"
permitrootlogin no
pubkeyauthentication yes
passwordauthentication no



$ sudo ufw status
Status: active

To                         Action      From
--                         ------      ----
22/tcp                     ALLOW       Anywhere
80/tcp                     ALLOW       Anywhere
443/tcp                    ALLOW       Anywhere

2.6. Проверка расписания (cron) и healthcheck.sh:
$ cat /etc/cron.d/devops-backup

SHELL=/bin/bash
PATH=/usr/local/sbin:/usr/local/bin:/sbin:/bin:/usr/sbin:/usr/bin
0 3 * * * root /opt/devops-task/scripts/backup.sh


$ ./scripts/healthcheck.sh && echo "Exit code: $?"
OK: https://127.0.0.1 вернул HTTP 200
Exit code: 0

3. РАЗБОР СИТУАЦИЙ (TROUBLESHOOTING)
    3.1. Сайт за nginx отдаёт 502 Bad Gateway. Порядок действий:
        1. Смотрим логи ошибок Nginx (docker logs reverse_proxy или /var/log/nginx/error.log), чтобы увидеть точную причину: Connection refused (бэкенд мёртв/не слушает    порт) или Upstream timed out (бэкенд завис).
        2. Проверяем состояние и логи контейнера/процесса приложения (docker compose ps, docker logs backend_app) — не упало ли оно из-за OOM, ошибки кода или нехватки ресурсов.
        3. Проверяем сетевую связность изнутри контейнера Nginx до апстрима (docker compose exec nginx wget -qO- http://app:8000 или curl -v), убеждаемся, что оба контейнера находятся в одной Docker-сети и резолвится DNS-имя сервиса.
        4. Сверяем порт в директиве proxy_pass конфига Nginx с реальным портом и интерфейсом (должен слушать 0.0.0.0, а не только 127.0.0.1 внутри контейнера приложения).
        5. Проверяем лимиты ресурсов хоста/контейнера (docker stats, dmesg -T | grep -i oom) и исправность внешних зависимостей бэкенда (БД, Redis, внешние API), из-за которых он может не отвечать.
    3.2. На диске 100%. Поиск причины и правила очистки:
        1. Определяем проблемный раздел и проверяем нехватку inode (df -h и df -i — бывает, что место есть, но закончились индексные дескрипторы из-за миллионов мелких файлов).
        2. Ищем самые тяжёлые директории верхнего уровня (du -xhd1 / | sort -hr) и углубляемся в крупнейшие из них (ncdu или du -xhd1 /var).
        3. Проверяем место под Docker (docker system df) и открытые удалённые файлы, которые всё ещё удерживаются процессами (lsof +L1 или find /proc/*/fd -ls | grep deleted).
        4. Что МОЖНО безопасно удалять/чистить: ротированные и сжатые старые логи (journalctl --vacuum-time=7d, старые .gz в /var/log), неиспользуемые образы/кэш сборки Docker (docker image prune -a, docker builder prune), кэш пакетов (apt clean), устаревшие файлы в /tmp.
        5. Что НЕЛЬЗЯ удалять: активные файлы баз данных (/var/lib/postgresql, /var/lib/mysql), Docker volumes с продакшн-данными (docker volume prune без проверки!), системные каталоги (/boot, /etc, /usr, /lib), а также открытые лог-файлы напрямую через rm (место не освободится до перезапуска сервиса; для очистки на лету используем truncate -s 0 file.log).
    3.3. После деплоя контейнер упал. Как определить причину:
        1. Проверяем статус и код завершения (docker compose ps -a и docker inspect <container> --format='{{.State.ExitCode}} {{.State.OOMKilled}} {{.State.Error}}'). Код 137 + OOMKilled: true означает нехватку памяти, код 1 или 2 — ошибку в приложении или конфигурации.
        2. Читаем последние логи контейнера (docker compose logs --tail=100 <service>), ищем стектрейсы, ошибки подключения к БД или синтаксические ошибки конфигов.
        3. Проверяем системный журнал ядра (dmesg -T | grep -i -E 'oom|kill') на предмет принудительного завершения процесса со стороны OOM Killer хоста.
        4. Анализируем изменения последнего релиза (git diff в конфигах, docker-compose.yml, переменных окружения .env, правах доступа к примонтированным томам).
        5. Если контейнер падает мгновенно на старте и не успевает вывести логи, переопределяем entrypoint для ручной отладки (docker compose run --rm --entrypoint sh <service>) и запускаем стартовую команду вручную.

4. ОГРАНИЧЕНИЯ РЕШЕНИЯ И ВОЗМОЖНЫЕ УЛУЧШЕНИЯ
Ограничения текущего решения (что не сделано и почему):
• Использован самоподписанный SSL-сертификат вместо Let's Encrypt, так как по условиям задачи отсутствует привязанное доменное имя.
• Бэкапы сохраняются локально на тот же диск (/var/backups), что защищает от случайного удаления файлов, но не спасёт при физическом выходе из строя всей ВМ/диска.
• Отсутствует централизованный сбор логов и алертинг при падении healthcheck.sh (скрипт лишь возвращает код выхода, но не отправляет уведомление).
• Docker по умолчанию управляет правилами iptables в обход UFW (решено тем, что контейнер app вообще не публикует порты наружу и доступен только во внутренней bridge-сети).

Что можно улучшить, если бы было больше времени:
• Настроить отправку резервных копий во внешнее S3-совместимое хранилище (MinIO / AWS S3 через rclone) и добавить проверку целостности архива (tar -tzf) после создания.
• Подключить автоматический выпуск и продление TLS-сертификатов через Certbot / Caddy при наличии домена.
• Интегрировать healthcheck.sh с системой мониторинга (Prometheus + Blackbox Exporter + Alertmanager) или хотя бы с отправкой уведомлений в Telegram при сбое.
• Оформить развёртывание хоста и деплой в виде Ansible-плейбука для удобного масштабирования на несколько серверов.
