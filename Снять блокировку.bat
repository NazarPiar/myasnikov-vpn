@echo off
powershell -NoProfile -Command "Get-ChildItem -Path '%~dp0' -Recurse | Unblock-File"
echo Готово: блокировка снята. Запусти MyasnikovVPN.exe
pause
