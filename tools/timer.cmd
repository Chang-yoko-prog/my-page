@echo off
start "" powershell -NoProfile -ExecutionPolicy RemoteSigned -WindowStyle Hidden -File "%~dp0timer.ps1"
