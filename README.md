# Тестовое задание: DevOps Engineer / System Administrator

Репозиторий содержит решение практического тестового задания по настройке Linux-хоста, развёртыванию изолированного веб-стека в Docker Compose и автоматизации резервного копирования.

**Полная документация, пошаговая инструкция развёртывания «с нуля», выводы проверочных команд и разбор инцидентов находятся в файле [README.txt](README.txt) (согласно требованиям ТЗ).**

## Структура проекта

- [docker-compose.yml](docker-compose.yml) — конфигурация сервисов `nginx` (reverse proxy с TLS и редиректом HTTP → HTTPS) и `app` (изолированный Python-бэкенд).
- [nginx/nginx.conf](nginx/nginx.conf) — правила проксирования, передачи заголовков (`Host`, `X-Real-IP`, `X-Forwarded-For`, `X-Forwarded-Proto`) и встроенный endpoint для `healthcheck`.
- [app/app.py](app/app.py) — легковесный HTTP-сервер, возвращающий статус и полученные от прокси заголовки.
- [data/sample.txt](data/sample.txt) — тестовый файл данных для проверки работы резервного копирования.
- [scripts/backup.sh](scripts/backup.sh) — скрипт резервного копирования с ротацией архивов (14 дней), логированием, обработкой ошибок и блокировкой от параллельного запуска (`flock`).
- [scripts/healthcheck.sh](scripts/healthcheck.sh) — скрипт проверки доступности сервиса по локальному HTTPS.
- [README.txt](README.txt) — основной отчёт по заданию.
