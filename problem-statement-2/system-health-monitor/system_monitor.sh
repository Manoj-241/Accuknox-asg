
#!/bin/bash

# Linux System Health Monitoring
# Author: Manoj
# Version: 1.0

CPU_THRESHOLD=80
MEMORY_THRESHOLD=80
DISK_THRESHOLD=80

LOG_FILE="./monitor.log"

log_message() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') [$1] $2" | tee -a "$LOG_FILE"
}

check_cpu() {
    read -r _ user nice system idle iowait irq softirq steal _ < /proc/stat

    total1=$((user + nice + system + idle + iowait + irq + softirq + steal))
    idle1=$((idle + iowait))

    sleep 1

    read -r _ user nice system idle iowait irq softirq steal _ < /proc/stat

    total2=$((user + nice + system + idle + iowait + irq + softirq + steal))
    idle2=$((idle + iowait))

    total_diff=$((total2 - total1))
    idle_diff=$((idle2 - idle1))

    if (( total_diff == 0 )); then
        log_message "WARNING" "Unable to calculate CPU usage"
        return
    fi

    cpu_usage=$(( (total_diff - idle_diff) * 100 / total_diff ))

    log_message "INFO" "CPU Usage: ${cpu_usage}%"

    if (( cpu_usage > CPU_THRESHOLD )); then
        log_message "ALERT" "CPU usage exceeds ${CPU_THRESHOLD}%"
    fi
}

check_memory() {
    memory_usage=$(free | awk '/Mem:/ {
        printf "%.0f", ($3 / $2) * 100
    }')

    log_message "INFO" "Memory Usage: ${memory_usage}%"

    if (( memory_usage > MEMORY_THRESHOLD )); then
        log_message "ALERT" "Memory usage exceeds ${MEMORY_THRESHOLD}%"
    fi
}

check_disk() {
    disk_usage=$(df -P / | awk 'NR==2 {
        gsub("%", "", $5);
        print $5
    }')

    log_message "INFO" "Disk Usage: ${disk_usage}%"

    if (( disk_usage > DISK_THRESHOLD )); then
        log_message "ALERT" "Disk usage exceeds ${DISK_THRESHOLD}%"
    fi
}

check_processes() {
    process_count=$(ps -e --no-headers | wc -l)

    log_message "INFO" "Running Processes: ${process_count}"

    if (( process_count == 0 )); then
        log_message "ALERT" "No running processes detected"
    fi

    for process in "$@"; do
        if pgrep -x "$process" > /dev/null; then
            log_message "INFO" "Process $process is running"
        else
            log_message "ALERT" "Process $process is NOT running"
        fi
    done
}

main() {
    log_message "INFO" "========== SYSTEM HEALTH CHECK STARTED =========="

    check_cpu
    check_memory
    check_disk
    check_processes "$@"

    log_message "INFO" "========== SYSTEM HEALTH CHECK COMPLETED =========="
}

main "$@"
