@echo off
setlocal EnableExtensions EnableDelayedExpansion
title USB Storage Policy Manager

:: ================================
:: Configuration
:: ================================
set "POLICY_KEY=HKLM\SOFTWARE\Policies\Microsoft\Windows\RemovableStorageDevices"
set "VALUE_NAME=Deny_All"
set "BACKUP_DIR=%~dp0backup"
set "LOG_FILE=%~dp0usb_policy_manager.log"
set "TIMESTAMP=%date% %time%"

:: ================================
:: Admin Check
:: ================================
net session >nul 2>&1
if not "%errorlevel%"=="0" (
    echo.
    echo [ERROR] This script must be run as Administrator.
    echo Right-click the file and choose "Run as administrator".
    echo.
    pause
    exit /b 1
)

:: ================================
:: Prepare backup folder
:: ================================
if not exist "%BACKUP_DIR%" mkdir "%BACKUP_DIR%" >nul 2>&1

call :log "Script started"

:menu
cls
echo ==========================================
echo        USB Storage Policy Manager
echo   Supports Windows 7 / 8 / 8.1 / 10 / 11
echo ==========================================
echo.
echo  1. Block USB storage devices
echo  2. Unblock USB storage devices
echo  3. Check current USB block status
echo  4. Run gpupdate /force
echo  5. Restore last registry backup
echo  6. Exit
echo.
set /p choice=Choose an option [1-6]: 

if "%choice%"=="1" goto block_usb
if "%choice%"=="2" goto unblock_usb
if "%choice%"=="3" goto check_status
if "%choice%"=="4" goto run_gpupdate
if "%choice%"=="5" goto restore_backup
if "%choice%"=="6" goto end_script

echo.
echo Invalid choice.
timeout /t 2 >nul
goto menu

:block_usb
cls
echo ==========================================
echo           Block USB Storage
echo ==========================================
echo.
echo This will enable the equivalent of:
echo "All Removable Storage classes: Deny all access"
echo.
choice /c YN /m "Continue"
if errorlevel 2 goto menu

call :backup_registry

reg add "%POLICY_KEY%" /f >nul 2>&1
if not "%errorlevel%"=="0" (
    echo.
    echo [ERROR] Could not create policy key.
    call :log "ERROR: Failed to create policy key"
    pause
    goto menu
)

reg add "%POLICY_KEY%" /v "%VALUE_NAME%" /t REG_DWORD /d 1 /f >nul 2>&1
if not "%errorlevel%"=="0" (
    echo.
    echo [ERROR] Failed to set USB block policy.
    call :log "ERROR: Failed to set Deny_All=1"
    pause
    goto menu
)

echo.
echo [OK] USB storage blocking policy has been enabled.
call :log "USB block enabled (Deny_All=1)"

call :ask_gpupdate
goto menu

:unblock_usb
cls
echo ==========================================
echo          Unblock USB Storage
echo ==========================================
echo.
choice /c YN /m "Continue"
if errorlevel 2 goto menu

call :backup_registry

reg query "%POLICY_KEY%" /v "%VALUE_NAME%" >nul 2>&1
if "%errorlevel%"=="0" (
    reg delete "%POLICY_KEY%" /v "%VALUE_NAME%" /f >nul 2>&1
    if not "%errorlevel%"=="0" (
        echo.
        echo [ERROR] Failed to remove USB block policy value.
        call :log "ERROR: Failed to delete Deny_All"
        pause
        goto menu
    )
)

echo.
echo [OK] USB storage blocking policy has been removed.
call :log "USB block disabled (Deny_All removed)"

call :ask_gpupdate
goto menu

:check_status
cls
echo ==========================================
echo            Current USB Status
echo ==========================================
echo.

reg query "%POLICY_KEY%" /v "%VALUE_NAME%" >nul 2>&1
if not "%errorlevel%"=="0" (
    echo Status: NOT BLOCKED
    echo Policy value does not exist.
    call :log "Checked status: NOT BLOCKED"
    echo.
    pause
    goto menu
)

for /f "tokens=2,3*" %%A in ('reg query "%POLICY_KEY%" /v "%VALUE_NAME%" 2^>nul ^| find /i "%VALUE_NAME%"') do (
    set "VALTYPE=%%A"
    set "VALDATA=%%B"
)

if /i "!VALDATA!"=="0x1" (
    echo Status: BLOCKED
    echo Policy "%VALUE_NAME%" is set to 1.
    call :log "Checked status: BLOCKED"
) else (
    echo Status: PRESENT BUT NOT BLOCKING
    echo Current data: !VALDATA!
    call :log "Checked status: PRESENT with value !VALDATA!"
)

echo.
pause
goto menu

:run_gpupdate
cls
echo ==========================================
echo            Running gpupdate
echo ==========================================
echo.
echo Applying policy updates...
gpupdate /force
echo.
call :log "Ran gpupdate /force"
echo Done.
pause
goto menu

:restore_backup
cls
echo ==========================================
echo          Restore Last Backup
echo ==========================================
echo.

if not exist "%BACKUP_DIR%\usb_policy_backup.reg" (
    echo [ERROR] No backup file found.
    call :log "Restore failed: no backup found"
    pause
    goto menu
)

choice /c YN /m "Restore the last backup now"
if errorlevel 2 goto menu

reg import "%BACKUP_DIR%\usb_policy_backup.reg" >nul 2>&1
if not "%errorlevel%"=="0" (
    echo.
    echo [ERROR] Failed to restore backup.
    call :log "ERROR: Backup restore failed"
    pause
    goto menu
)

echo.
echo [OK] Backup restored successfully.
call :log "Backup restored successfully"

call :ask_gpupdate
goto menu

:backup_registry
echo Creating backup...
if exist "%BACKUP_DIR%\usb_policy_backup.reg" del /f /q "%BACKUP_DIR%\usb_policy_backup.reg" >nul 2>&1

reg export "%POLICY_KEY%" "%BACKUP_DIR%\usb_policy_backup.reg" /y >nul 2>&1
if "%errorlevel%"=="0" (
    echo [OK] Existing policy backup saved.
    call :log "Backup created successfully"
) else (
    echo Windows Registry Editor Version 5.00>"%BACKUP_DIR%\usb_policy_backup.reg"
    echo.>>"%BACKUP_DIR%\usb_policy_backup.reg"
    call :log "No existing key found; empty backup placeholder created"
)
exit /b 0

:ask_gpupdate
echo.
choice /c YN /m "Run gpupdate /force now"
if errorlevel 2 (
    call :log "User skipped gpupdate"
    echo.
    echo You may need to restart or run gpupdate later.
    pause
    exit /b 0
)

gpupdate /force
call :log "Ran gpupdate /force after policy change"
echo.
echo Policy refresh completed.
echo For best results, unplug and replug any USB drive already connected.
pause
exit /b 0

:log
echo [%date% %time%] %~1>>"%LOG_FILE%"
exit /b 0

:end_script
call :log "Script exited"
endlocal
exit /b 0