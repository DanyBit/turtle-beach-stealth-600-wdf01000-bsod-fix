# Turtle Beach Stealth 600 Gen 2 USB: soluzione al BSOD Wdf01000.sys e xboxgip.sys su Windows 10

![Turtle Beach Stealth 600 Gen 2 USB - soluzione BSOD Wdf01000.sys](./001001.PNG)

> Guida pratica per risolvere un BSOD riproducibile su Windows 10 causato dal collegamento del dongle USB delle **Turtle Beach Stealth 600 Gen 2 USB/Xbox**.  
> Nel caso documentato, il crash coinvolgeva `Wdf01000.sys` e `xboxgip.sys` durante l’inizializzazione Plug and Play del dispositivo.

## Indice

- [Sintomi](#sintomi)
- [Configurazione interessata](#configurazione-interessata)
- [Verifiche effettuate](#verifiche-effettuate)
- [Analisi del dump con WinDbg](#analisi-del-dump-con-windbg)
- [Causa probabile](#causa-probabile)
- [Soluzione](#soluzione)
- [Risultato](#risultato)
- [Comandi di riparazione Windows](#comandi-di-riparazione-windows)
- [Come prevenire il problema](#come-prevenire-il-problema)
- [Avvertenze](#avvertenze)

---

## Sintomi

Il problema si è presentato dopo un blackout e mostrava i seguenti sintomi:

- Windows 10 andava in BSOD circa cinque secondi dopo il collegamento del dongle;
- la schermata blu indicava `Wdf01000.sys`;
- lasciando il dongle inserito, il PC continuava a riavviarsi e ricadere nel BSOD;
- il LED del dongle lampeggiava, si spegneva oppure diventava rosso;
- Turtle Beach Control Center non rilevava le cuffie;
- Gestione dispositivi mostrava errori su:
  - `Stealth 600X Gen 2 USB`;
  - `Xbox Controller`;
- comparivano errori come Codice 10 e Codice 28.

## Configurazione interessata

La procedura è stata verificata con:

- Turtle Beach Stealth 600 Gen 2 USB/Xbox;
- Windows 10;
- dongle USB con identificativo hardware:

```text
USB\VID_10F5&PID_004C
```

L’identificativo hardware può essere controllato da:

```text
Gestione dispositivi
→ Proprietà del dispositivo
→ Dettagli
→ ID hardware
```

> Questa guida è basata sul VID/PID specifico del dispositivo utilizzato durante la diagnosi.  
> Non applicare automaticamente gli stessi comandi a un modello differente.

---

## Verifiche effettuate

Prima di modificare Windows, il dongle e le cuffie sono stati provati su un secondo computer con Windows 10.

Sul secondo PC:

- il dongle è stato riconosciuto immediatamente;
- le cuffie si sono collegate;
- audio e microfono funzionavano correttamente;
- non si è verificato alcun BSOD.

Questo test ha permesso di escludere con buona probabilità:

- guasto del dongle;
- guasto delle cuffie;
- firmware Turtle Beach danneggiato.

Il problema era quindi specifico dell’installazione Windows del PC principale.

---

## Analisi del dump con WinDbg

Windows aveva creato un dump completo in:

```text
C:\Windows\MEMORY.DMP
```

L’analisi con WinDbg mostrava:

```text
SYSTEM_THREAD_EXCEPTION_NOT_HANDLED (7E)
```

Eccezione:

```text
0xC0000005 - Access violation
```

Punto del crash:

```text
Wdf01000!FxNonPagedObject::Lock
```

Lo stack rilevante era:

```text
Wdf01000!FxPkgPnp::_PnpStartDevice
Wdf01000!FxDevice::DispatchWithLock
nt!IofCallDriver
xboxgip!gipPnP
xboxgip!gipGenDispatch
nt!PnpStartDevice
```

Nel momento del crash, WDF tentava di utilizzare un riferimento nullo:

```text
rcx = 0000000000000000
Attempt to read from address 0000000000000018
```

Il crash avveniva quindi durante l’avvio Plug and Play e la gestione energetica dell’interfaccia Xbox GIP del dongle.

`Wdf01000.sys` era il punto in cui Windows andava in crash, ma non necessariamente la causa originale del problema.

---

## Causa probabile

La causa più plausibile era una configurazione Plug and Play corrotta o incoerente associata al dongle.

Dopo il blackout, Windows continuava a conservare vecchie istanze del dispositivo con stato `Unknown`.

Tra le periferiche residue erano presenti:

```text
Xbox Controller
Cuffie (Xbox Controller)
Cuffia auricolare con microfono (Xbox Controller)
Dispositivo USB composito
Dispositivo di input USB
```

Quando `xboxgip.sys` tentava di avviare l’interfaccia Xbox del dongle, il framework WDF entrava in uno stato non valido e provocava il BSOD.

![Flusso della soluzione PnP per Wdf01000.sys e xboxgip.sys](./002002.PNG)

---

## Soluzione

### 1. Preparare il sistema

Prima di procedere:

1. scollegare il dongle Turtle Beach;
2. lasciare spente le cuffie;
3. chiudere Turtle Beach Control Center;
4. scollegare eventuali controller Xbox o periferiche Xbox aggiuntive;
5. aprire PowerShell come amministratore.

Il dongle deve restare scollegato durante tutta la pulizia.

---

### 2. Individuare le istanze USB del dongle

Eseguire:

```powershell
Get-PnpDevice -PresentOnly:$false |
Where-Object {
    $_.InstanceId -like "USB\VID_10F5&PID_004C*"
} |
Format-Table Status, Class, FriendlyName, InstanceId -AutoSize
```

Questo comando:

- non elimina nulla;
- cerca soltanto dispositivi associati al VID/PID del dongle;
- non intercetta genericamente tutti i controller Xbox presenti nel sistema.

Nel caso risolto erano presenti istanze come:

```text
Xbox Controller
Dispositivo USB composito
Dispositivo di input USB
```

con stato:

```text
Unknown
```

---

### 3. Individuare gli endpoint audio residui

Gli endpoint audio Windows possono avere un identificativo `SWD\MMDEVAPI` che non contiene direttamente il VID/PID del dongle.

Per visualizzare gli endpoint audio non presenti associati al nome `Xbox Controller`, eseguire:

```powershell
Get-PnpDevice -PresentOnly:$false |
Where-Object {
    $_.Status -eq "Unknown" -and
    $_.Class -eq "AudioEndpoint" -and
    $_.FriendlyName -in @(
        "Cuffie (Xbox Controller)",
        "Cuffia auricolare con microfono (Xbox Controller)"
    )
} |
Format-Table Status, Class, FriendlyName, InstanceId -AutoSize
```

Nel caso documentato erano presenti:

```text
Cuffie (Xbox Controller)
Cuffia auricolare con microfono (Xbox Controller)
```

---

### 4. Controllare attentamente l’elenco

> [!CAUTION]
> **Non procedere alla rimozione senza aver controllato l’elenco.**
>
> Il sistema potrebbe contenere periferiche appartenenti ad altri controller Xbox.
>
> Prima di continuare:
>
> - scollegare eventuali altri controller Xbox;
> - verificare che i dispositivi USB mostrati contengano `VID_10F5&PID_004C`;
> - verificare che gli endpoint audio abbiano stato `Unknown`;
> - interrompere la procedura se compare una periferica non riconosciuta.

---

### 5. Rimuovere le istanze residue

Il seguente script:

1. seleziona i dispositivi USB con il VID/PID esatto del dongle;
2. aggiunge soltanto gli endpoint audio `Unknown` con i nomi attesi;
3. mostra l’elenco completo;
4. richiede una conferma manuale;
5. non rimuove nulla finché non viene digitato `RIMUOVI`.

Con il dongle ancora scollegato, eseguire:

```powershell
$targetUsbDevices = Get-PnpDevice -PresentOnly:$false |
Where-Object {
    $_.InstanceId -like "USB\VID_10F5&PID_004C*"
}

$targetAudioEndpoints = Get-PnpDevice -PresentOnly:$false |
Where-Object {
    $_.Status -eq "Unknown" -and
    $_.Class -eq "AudioEndpoint" -and
    $_.FriendlyName -in @(
        "Cuffie (Xbox Controller)",
        "Cuffia auricolare con microfono (Xbox Controller)"
    )
}

$devices = @(
    $targetUsbDevices
    $targetAudioEndpoints
) |
Where-Object { $_ } |
Sort-Object InstanceId -Unique

Write-Host ""
Write-Host "Dispositivi selezionati per la rimozione:" -ForegroundColor Yellow
Write-Host ""

$devices |
Format-Table Status, Class, FriendlyName, InstanceId -AutoSize

Write-Host ""
$confirmation = Read-Host "Controlla attentamente l'elenco e digita RIMUOVI per procedere"

if ($confirmation -eq "RIMUOVI") {
    $devices |
    Sort-Object { $_.InstanceId.Length } -Descending |
    ForEach-Object {
        Write-Host ""
        Write-Host "Rimozione:" $_.FriendlyName "-" $_.InstanceId
        pnputil /remove-device "$($_.InstanceId)"
    }
}
else {
    Write-Host ""
    Write-Host "Operazione annullata. Nessun dispositivo è stato rimosso."
}
```

Per ogni periferica rimossa correttamente, Windows dovrebbe mostrare:

```text
Rimozione del dispositivo completata.
```

Nel caso documentato sono state rimosse:

```text
Cuffie (Xbox Controller)
Cuffia auricolare con microfono (Xbox Controller)
Xbox Controller
Dispositivo di input USB
Dispositivo USB composito
```

---

### 6. Riavviare Windows

Dopo la rimozione:

1. lasciare il dongle scollegato;
2. riavviare il computer;
3. attendere il caricamento completo del desktop;
4. aspettare circa un minuto;
5. non aprire ancora Turtle Beach Control Center.

---

### 7. Ricollegare il dongle

Collegare il dongle:

- direttamente a una porta USB posteriore della scheda madre;
- senza utilizzare hub USB;
- senza utilizzare prolunghe;
- preferibilmente nella porta che verrà usata in modo permanente.

Attendere almeno 15-20 secondi.

Windows dovrebbe ricreare automaticamente:

- il dispositivo USB composito;
- gli endpoint audio;
- l’endpoint del microfono;
- la periferica HID;
- l’interfaccia Xbox GIP.

---

### 8. Accendere le cuffie

Accendere le Turtle Beach Stealth 600 Gen 2 USB.

Verificare che:

- il LED del dongle diventi verde;
- le cuffie si colleghino;
- Windows mostri le cuffie tra i dispositivi di uscita;
- Windows mostri il microfono tra i dispositivi di ingresso;
- non si verifichi più alcun BSOD.

Soltanto dopo questa verifica aprire Turtle Beach Control Center.

---

## Risultato

Dopo la rimozione delle vecchie istanze Plug and Play:

- il dongle è stato riconosciuto;
- il LED è diventato verde;
- il PC non è più andato in BSOD;
- cuffie e microfono hanno ripreso a funzionare;
- Turtle Beach Control Center ha rilevato correttamente il dispositivo;
- Windows ha ricreato automaticamente tutte le interfacce;
- non è stato necessario reinstallare Windows;
- non è stato necessario sostituire il dongle.

La soluzione effettiva è stata la pulizia delle istanze PnP associate a:

```text
USB\VID_10F5&PID_004C
```

---

## Comandi di riparazione Windows

Durante la diagnosi sono stati eseguiti anche:

```cmd
DISM /Online /Cleanup-Image /RestoreHealth
```

e:

```cmd
sfc /scannow
```

La riparazione dell’immagine Windows è terminata correttamente, ma nel caso documentato questi comandi non hanno eliminato il BSOD.

Restano comunque utili per controllare e riparare eventuali file di sistema danneggiati.

La soluzione decisiva è stata la rimozione delle vecchie istanze Plug and Play.

---

## Come prevenire il problema

Per ridurre il rischio che si ripresenti:

- lasciare il dongle nella stessa porta USB posteriore;
- evitare hub USB e porte frontali del case;
- non scollegare il dongle durante gli aggiornamenti firmware;
- non interrompere Turtle Beach Control Center durante l’applicazione delle impostazioni;
- non togliere alimentazione al PC durante l’arresto;
- dopo un blackout, avviare Windows senza dongle se compaiono comportamenti anomali;
- collegare il dongle soltanto dopo il caricamento completo del desktop;
- utilizzare una ciabatta con protezione da sovratensioni;
- valutare l’utilizzo di un piccolo UPS.

Se il PC entra in un ciclo continuo di BSOD:

1. scollegare immediatamente il dongle;
2. lasciare avviare Windows senza il dispositivo;
3. ripetere la verifica delle istanze PnP.

---

## Avvertenze

Questa guida utilizza l’identificativo hardware specifico:

```text
USB\VID_10F5&PID_004C
```

Prima di applicare la procedura a un altro modello:

1. verificare VID e PID corretti;
2. controllare l’elenco prodotto dai comandi di ricerca;
3. non rimuovere dispositivi non correlati;
4. scollegare eventuali altri controller Xbox;
5. mantenere il dongle scollegato durante la pulizia;
6. non digitare `RIMUOVI` se l’elenco contiene dispositivi dubbi.

Non eliminare, rinominare o sostituire manualmente:

```text
Wdf01000.sys
xboxgip.sys
```

Sono componenti Microsoft di sistema.

---

## Problemi trattati da questa guida

Questa procedura può essere rilevante per ricerche e sintomi come:

- Turtle Beach Stealth 600 Gen 2 USB BSOD;
- schermata blu `Wdf01000.sys`;
- crash `xboxgip.sys` su Windows 10;
- dongle Turtle Beach non riconosciuto;
- Turtle Beach Control Center non rileva le cuffie;
- Xbox Controller Codice 10;
- Xbox Controller Codice 28;
- `SYSTEM_THREAD_EXCEPTION_NOT_HANDLED 7E`;
- `USB\VID_10F5&PID_004C`;
- pulizia dei dispositivi Plug and Play con PowerShell;
- BSOD continuo con dongle USB collegato.

---

## Nota finale

Questa procedura descrive un caso reale e riproducibile, risolto senza formattare il computer e senza sostituire le cuffie.

La configurazione di ogni sistema può essere diversa: controllare sempre gli identificativi hardware e l’elenco delle periferiche prima di eseguire qualsiasi comando di rimozione.


### Script automatico

Per automatizzare la pulizia è disponibile:

[Scarica lo script `reset-stealth600-pnp.bat`](tools/reset-stealth600-pnp.bat)

> Eseguire il file con **tasto destro → Esegui come amministratore**.
> Chiudere Turtle Beach Control Center e scollegare eventuali altri controller Xbox prima dell’esecuzione.
