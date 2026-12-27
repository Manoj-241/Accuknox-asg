# Linux System Health Monitor

## Overview
A Bash-based utility that monitors Linux system health and reports resource usage.

## Features
- CPU usage monitoring
- Memory usage monitoring
- Disk usage monitoring
- Running process count
- Optional process availability checks
- Configurable alert thresholds
- Timestamped console and log output

## Default Thresholds
- CPU: 80%
- Memory: 80%
- Disk: 80%

## Usage

Make the script executable:

    chmod +x system_monitor.sh

Run all health checks:

    ./system_monitor.sh

Check a specific process:

    ./system_monitor.sh sshd

View logs:

    cat monitor.log

## Technology
- Bash
- Linux / Ubuntu
- /proc/stat
- free
- df
- ps
- pgrep
