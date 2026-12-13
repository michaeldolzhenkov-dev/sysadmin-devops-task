#!/usr/bin/env bash
set -euo pipefail

# Конфигурация (можно переопределить через переменные окружения)
SOURCE_DIR="${SOURCE_DIR:-/opt/devops-task/data}"
BACKUP_DIR="${BACKUP_DIR:-/var/backups/devops-task}"
LOG_FILE="${LOG_FILE:-/var/log/devops-backup.log}"
LOCK_FILE="/var/lock/devops-backup.lock"
RETENTION_DAYS=14

TIMESTAMP=$(date +"%Y-%m-%d_%H-%M-%S")
ARCHIVE_NAME="data_backup_${TIMESTAMP}.tar.gz"
ARCHIVE_PATH="${BACKUP_DIR}/${ARCHIVE_NAME}"

log() {
    local level="$1"
    local message="$2"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [${level}] ${message}" | tee -a "${LOG_FILE}"
}

cleanup_on_error() {
    local exit_code=$?
    local line_no=$1
    log "ERROR" "Резервное копирование прервано на строке ${line_no} с кодом ${exit_code}."
    # Удаляем битый/недописанный архив при сбое
    if [[ -f "${ARCHIVE_PATH}" ]]; then
        rm -f "${ARCHIVE_PATH}"
        log "INFO" "Незавершенный архив ${ARCHIVE_PATH} удален."
    fi
    exit "${exit_code}"
}

trap 'cleanup_on_error $LINENO' ERR

# Защита от параллельного запуска (дескриптор 200)
mkdir -p "$(dirname "${LOCK_FILE}")" "$(dirname "${LOG_FILE}")" "${BACKUP_DIR}"
exec 200>"${LOCK_FILE}"
if ! flock -n 200; then
    log "WARN" "Другой экземпляр backup.sh уже выполняется. Завершение работы."
    exit 1
fi

log "INFO" "Запуск резервного копирования каталога ${SOURCE_DIR}..."

# Проверка исходного каталога
if [[ ! -d "${SOURCE_DIR}" ]]; then
    log "ERROR" "Исходный каталог ${SOURCE_DIR} не существует!"
    exit 1
fi

# Создание tar.gz архива
tar -czf "${ARCHIVE_PATH}" -C "$(dirname "${SOURCE_DIR}")" "$(basename "${SOURCE_DIR}")"
ARCHIVE_SIZE=$(du -h "${ARCHIVE_PATH}" | cut -f1)
log "INFO" "Архив успешно создан: ${ARCHIVE_PATH} (размер: ${ARCHIVE_SIZE})"

# Удаление архивов старше 14 дней
DELETED_FILES=$(find "${BACKUP_DIR}" -maxdepth 1 -name "data_backup_*.tar.gz" -type f -mtime +${RETENTION_DAYS} -print -delete)
if [[ -n "${DELETED_FILES}" ]]; then
    log "INFO" "Удалены старые архивы (старше ${RETENTION_DAYS} дней): ${DELETED_FILES}"
else
    log "INFO" "Старых архивов для удаления не найдено."
fi

log "INFO" "Резервное копирование успешно завершено."
exit 0
