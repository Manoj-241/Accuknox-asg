# Accuknox DevOps Assignment – Problem Statement 2

This project implements two monitoring utilities using Bash and Python.

## Objective 1: Linux System Health Monitoring

Technology: Bash, Linux

Features:
- CPU usage monitoring using /proc/stat.
- Memory usage monitoring.
- Disk utilization monitoring.
- Running process count.
- Named process availability checks.
- Configurable alert thresholds.
- Timestamped logging.

Run:

cd system-health-monitor
chmod +x system_monitor.sh
./system_monitor.sh

Check a specific process:

./system_monitor.sh sshd

## Objective 2: Application Health Checker

Technology: Python 3

Features:
- HTTP availability monitoring.
- HTTP status code validation.
- Connection failure detection.
- Configurable retries and timeout.
- Optional response keyword validation.
- Timestamped logging.
- Exit codes for automation.

Run:

cd application-health-checker
python3 health_checker.py https://example.com

Test failure detection:

python3 health_checker.py http://127.0.0.1:9999

## Project Structure

problem-statement-2/
├── README.md
├── system-health-monitor/
│   ├── system_monitor.sh
│   ├── monitor.log
│   └── README.md
└── application-health-checker/
    ├── health_checker.py
    ├── health.log
    └── README.md

## Environment

- AWS EC2
- Ubuntu 26.04.1 LTS
- Bash
- Python 3

## Testing

Both monitoring utilities were tested on AWS EC2.

- CPU, memory and disk monitoring: Passed
- Process monitoring: Passed
- Threshold alert testing: Passed
- Application HTTP 200 test: Passed
- Connection failure detection: Passed
- Three-attempt retry testing: Passed

## Author

Manoj
