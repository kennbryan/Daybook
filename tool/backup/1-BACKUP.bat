@echo off
cd /d "%~dp0"
node firebase-backup.js backup
pause
