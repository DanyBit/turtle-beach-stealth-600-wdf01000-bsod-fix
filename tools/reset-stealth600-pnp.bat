@echo off
setlocal EnableExtensions
title Turtle Beach Stealth 600 - Ripristino PnP

echo ================================================================
echo  Turtle Beach Stealth 600 Gen 2 USB - Ripristino dispositivi PnP
echo  Hardware ID previsto: USB\VID_10F5^&PID_004C
echo ================================================================
echo.
echo Questo script rimuove SOLO:
echo - le istanze USB con VID_10F5 e PID_004C;
echo - gli endpoint audio residui "Xbox Controller" con stato Unknown.
echo.
echo Prima di continuare:
echo - scollega eventuali altri controller Xbox;
echo - chiudi Turtle Beach Control Center;
echo - se il dongle provoca BSOD, avvia Windows con il dongle scollegato.
echo.

net session >nul 2>&1
if not "%errorlevel%"=="0" (
    echo ERRORE: esegui questo file con tasto destro ^> Esegui come amministratore.
    echo.
    pause
    exit /b 1
)

choice /C SN /N /M "Vuoi continuare? [S/N]: "
if errorlevel 2 exit /b 0

echo.
echo Ricerca e rimozione delle istanze PnP...
echo.

powershell.exe -NoProfile -ExecutionPolicy Bypass -Command ^
"$ErrorActionPreference='Continue';" ^
"$usb = Get-PnpDevice -PresentOnly:$false ^| Where-Object { $_.InstanceId -like 'USB\VID_10F5&PID_004C\*' -and $_.InstanceId -notlike '*&MI_*' -and $_.InstanceId -notlike '*&IGA_*' };" ^
"if ($usb) { foreach ($d in $usb) { Write-Host ('Rimozione dispositivo radice: ' + $d.InstanceId) -ForegroundColor Yellow; ^& pnputil.exe /remove-device $d.InstanceId /subtree } } else { Write-Host 'Nessuna istanza USB radice trovata.' -ForegroundColor DarkYellow };" ^
"$audio = Get-PnpDevice -PresentOnly:$false ^| Where-Object { $_.Status -eq 'Unknown' -and $_.Class -eq 'AudioEndpoint' -and $_.FriendlyName -in @('Cuffie (Xbox Controller)','Cuffia auricolare con microfono (Xbox Controller)') };" ^
"if ($audio) { foreach ($d in $audio) { Write-Host ('Rimozione endpoint audio: ' + $d.FriendlyName) -ForegroundColor Yellow; ^& pnputil.exe /remove-device $d.InstanceId } } else { Write-Host 'Nessun endpoint audio residuo trovato.' -ForegroundColor DarkYellow };"

if not "%errorlevel%"=="0" (
    echo.
    echo Lo script ha restituito un errore. Non ricollegare il dongle.
    echo Copia l'output e controllalo prima di procedere.
    pause
    exit /b 1
)

echo.
echo ================================================================
echo  Pulizia completata.
echo ================================================================
echo.
echo 1. Scollega ora il dongle, se e' ancora inserito.
echo 2. Riavvia Windows.
echo 3. Attendi il caricamento completo del desktop e circa 1 minuto.
echo 4. Inserisci il dongle nella solita porta USB posteriore.
echo 5. Attendi 20-30 secondi.
echo 6. Accendi le cuffie.
echo 7. Apri Turtle Beach Control Center solo dopo il riconoscimento.
echo.

choice /C SN /N /M "Riavviare il PC adesso? [S/N]: "
if errorlevel 2 (
    echo Riavvio non eseguito. Ricordati di riavviare con il dongle scollegato.
    pause
    exit /b 0
)

echo Il PC verra' riavviato tra 10 secondi. Scollega il dongle.
shutdown.exe /r /t 10 /c "Riavvio dopo pulizia PnP Turtle Beach Stealth 600"
exit /b 0

