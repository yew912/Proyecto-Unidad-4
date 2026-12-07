; ============================================================================
; Proyecto Unidad 4: Estacion de monitoreo (simulado con USB)
; Autor: Jesus Eduardo Diaz Gastelum y Alexander Gonzalez Can
; Asignatura: Lenguajes de Interfaz (SCC-1014)
; Docente: Dr. Jose Luis Medina Jimenez
; Entorno: MASM x86 (32 bits) + Irvine32
; ============================================================================

.386
.model flat, stdcall
.stack 4096

INCLUDE Irvine32.inc
GetLogicalDrives PROTO
GetDriveTypeA PROTO, lpRootPathName:DWORD

; Constantes de tipos de unidad Windows API
DRIVE_REMOVABLE EQU 2
DRIVE_FIXED     EQU 3

; Constantes de interfaz y buffers
POLL_MS         EQU 500
MAX_BUF_INI     EQU 512
MAX_BUF_CSV     EQU 4096
MAX_BUF_OUT     EQU 8192

; Colores requeridos (foreground + background * 16)
COLOR_ESPERA    EQU lightGray + (black * 16)
COLOR_INFO      EQU white + (black * 16)
COLOR_DETECTA   EQU lightCyan + (black * 16)
COLOR_LEYENDO   EQU white + (blue * 16)
COLOR_LECTURA   EQU lightGreen + (black * 16)
COLOR_FIN       EQU lightGreen + (black * 16)
COLOR_ERROR     EQU lightRed + (black * 16)

.data
    txtHeader       BYTE "=== ESTACION DE MONITOREO DE TEMPERATURA (USB) ===", 0
    msgEspera       BYTE "Esperando memoria USB...", 0
    msgDiscoFijo    BYTE "Disco local detectado: ", 0
    msgUsbLetra     BYTE "Memoria USB detectada en unidad: ", 0
    msgDetectada    BYTE "USB detectada: ", 0
    msgLeyendo      BYTE "Leyendo archivo...", 0
    msgLecturaPre   BYTE "Lectura ", 0
    msgLecturaSep   BYTE ": ", 0
    msgLecturaPost  BYTE " C", 0
    msgTerminado    BYTE "Proceso terminado. Puede retirar la USB.", 0
    msgErrCsv       BYTE "Error al abrir lecturas.csv", 0
    msgErrOut       BYTE "Error al escribir resultados.csv", 0

    ; Cadena auxiliar para evaluar cada letra de la mascara de bits
    unidadEval      BYTE "A:\", 0

    ; Rutas dinamicas en la unidad USB detectada (indice 0 = letra)
    rutaIni         BYTE "X:\sensor.ini", 0
    rutaCsv         BYTE "X:\lecturas.csv", 0
    rutaOut         BYTE "X:\resultados.csv", 0

    ; Claves de configuracion y encabezados CSV
    claveSitio      BYTE "SITIO=", 0
    claveInterv     BYTE "INTERVALO_MS=", 0
    encabCsvIn      BYTE "temperatura_c", 0
    encabCsvOut     BYTE "sitio,numero,temperatura_c", 13, 10, 0

    ; Control de unidades y mascara de bits
    mascaraActual   DWORD 0
    bitUsbActivo    DWORD 0
    letraDiscoFijo  BYTE 0
    letraUsb        BYTE 0

    ; Datos extraidos de sensor.ini
    sitioNombre     BYTE 64 DUP(0)
    intervaloMs     DWORD 1500

    ; Buffers y variables de archivos
    bufIni          BYTE MAX_BUF_INI + 1 DUP(0)
    bufCsv          BYTE MAX_BUF_CSV + 1 DUP(0)
    bufOut          BYTE MAX_BUF_OUT + 1 DUP(0)
    valTempStr      BYTE 32 DUP(0)
    numStr          BYTE 16 DUP(0)
    bytesLeidos     DWORD 0
    bytesPrevistos  DWORD 0
    hFile           DWORD ?
    idxLectura      DWORD 0

.code
main PROC
    call LimpiarEIniciarPantalla

buclePrincipal:
    ; Consultar mascara de bits de unidades activas (bit 0 = A:, bit 2 = C:, etc.)
    invoke GetLogicalDrives
    mov mascaraActual, eax

    mov letraDiscoFijo, 0
    mov letraUsb, 0
    mov bitUsbActivo, 0

    ; Barrido de los 26 bits (A..Z) mediante desplazamiento de mascara
    mov ecx, 0                      ; indice de letra (0..25)
    mov ebx, 1                      ; mascara de bit actual (1 << ecx)

escanearMascara:
    cmp ecx, 26
    jae evaluarResultadosBarrido

    mov eax, mascaraActual
    test eax, ebx
    jz siguienteBit

    ; Construir "L:\" para consultar el tipo de dispositivo
    mov al, 'A'
    add al, cl
    mov unidadEval[0], al

    push ebx
    push ecx
    invoke GetDriveTypeA, ADDR unidadEval
    pop ecx
    pop ebx

    cmp eax, DRIVE_FIXED
    je registrarDiscoFijo

    cmp eax, DRIVE_REMOVABLE
    je registrarUsb

    jmp siguienteBit

registrarDiscoFijo:
    cmp letraDiscoFijo, 0
    jne siguienteBit
    mov al, unidadEval[0]
    mov letraDiscoFijo, al
    jmp siguienteBit

registrarUsb:
    cmp letraUsb, 0
    jne siguienteBit
    mov al, unidadEval[0]
    mov letraUsb, al
    mov bitUsbActivo, ebx

siguienteBit:
    inc ecx
    shl ebx, 1
    jmp escanearMascara

evaluarResultadosBarrido:
    ; Mostrar disco duro fijo detectado en su renglon fijo
    call MostrarInfoUnidades

    ; Si no hay USB conectada, esperar y volver a escanear
    cmp letraUsb, 0
    je esperarCiclo

    ; Preparar rutas dinamicas con la letra asignada a la USB (ej. 'D')
    mov al, letraUsb
    mov rutaIni[0], al
    mov rutaCsv[0], al
    mov rutaOut[0], al

    ; Verificar si la USB tiene el perfil obligatorio sensor.ini
    call EjecutarMonitoreoUSB

    ; Si la sesion se ejecuto (o fallo lecturas.csv), esperar retiro de la USB
    cmp eax, 1
    jne esperarCiclo

    call EsperarRetiroUSB
    call LimpiarEIniciarPantalla

esperarCiclo:
    mov eax, POLL_MS
    call Delay
    jmp buclePrincipal

main ENDP

; ----------------------------------------------------------------------------
; LimpiarEIniciarPantalla: dibuja encabezado y estado inicial en gris claro
; ----------------------------------------------------------------------------
LimpiarEIniciarPantalla PROC
    push eax
    push edx

    mov eax, COLOR_ESPERA
    call SetTextColor
    call Clrscr

    mov dl, 0
    mov dh, 0
    call Gotoxy
    mov edx, OFFSET txtHeader
    call WriteString

    mov dl, 0
    mov dh, 2
    call Gotoxy
    mov edx, OFFSET msgEspera
    call WriteString

    pop edx
    pop eax
    ret
LimpiarEIniciarPantalla ENDP

; ----------------------------------------------------------------------------
; MostrarInfoUnidades: muestra letra de disco duro y letra de USB en pantalla
; ----------------------------------------------------------------------------
MostrarInfoUnidades PROC
    push eax
    push edx

    mov eax, COLOR_INFO
    call SetTextColor

    ; Renglon 4: Disco duro local (ej. C:)
    mov dl, 0
    mov dh, 4
    call Gotoxy
    mov edx, OFFSET msgDiscoFijo
    call WriteString
    cmp letraDiscoFijo, 0
    je sinDisco
    mov al, letraDiscoFijo
    call WriteChar
    mov al, ':'
    call WriteChar
    jmp limpiarRenglonDisco
sinDisco:
    mov al, '-'
    call WriteChar
limpiarRenglonDisco:
    call RellenarEspaciosLinea

    ; Renglon 5: Unidad USB detectada por mascara (ej. D: o Ninguna)
    mov dl, 0
    mov dh, 5
    call Gotoxy
    mov edx, OFFSET msgUsbLetra
    call WriteString
    cmp letraUsb, 0
    je sinUsbMostrada
    mov al, letraUsb
    call WriteChar
    mov al, ':'
    call WriteChar
    jmp limpiarRenglonUsb
sinUsbMostrada:
    mov al, '-'
    call WriteChar
limpiarRenglonUsb:
    call RellenarEspaciosLinea

    pop edx
    pop eax
    ret
MostrarInfoUnidades ENDP

; ----------------------------------------------------------------------------
; EsperarRetiroUSB: conserva mensaje final/error hasta desconectar la USB
; ----------------------------------------------------------------------------
EsperarRetiroUSB PROC
    push eax
    push ebx

cicloEsperaRetiro:
    invoke GetLogicalDrives
    mov ebx, bitUsbActivo
    test eax, ebx
    jz usbDesconectada

    mov eax, POLL_MS
    call Delay
    jmp cicloEsperaRetiro

usbDesconectada:
    pop ebx
    pop eax
    ret
EsperarRetiroUSB ENDP

; ----------------------------------------------------------------------------
; EjecutarMonitoreoUSB:
;   Retorna EAX = 1 si encontro sensor.ini y ejecuto sesion (o error CSV)
;   Retorna EAX = 0 si la USB no tiene sensor.ini (sigue esperando)
; ----------------------------------------------------------------------------
EjecutarMonitoreoUSB PROC
    push ebx
    push ecx
    push edx

    mov sitioNombre[0], 0
    mov intervaloMs, 1500

    ; 1. Abrir sensor.ini en la raiz de la USB
    mov edx, OFFSET rutaIni
    call OpenInputFile
    cmp eax, INVALID_HANDLE_VALUE
    je noTienePerfil

    mov hFile, eax
    mov edx, OFFSET bufIni
    mov ecx, MAX_BUF_INI
    call ReadFromFile
    jc cerrarIniInvalido
    mov bytesLeidos, eax
    mov ebx, eax
    mov BYTE PTR bufIni[ebx], 0
    mov eax, hFile
    call CloseFile

    call ParsearIni
    cmp BYTE PTR sitioNombre[0], 0
    je noTienePerfil

    ; 2. Mostrar "USB detectada: <sitio>" en cian sobre negro (Renglon 7)
    mov eax, COLOR_DETECTA
    call SetTextColor
    mov dl, 0
    mov dh, 7
    call Gotoxy
    mov edx, OFFSET msgDetectada
    call WriteString
    mov edx, OFFSET sitioNombre
    call WriteString
    call RellenarEspaciosLinea

    ; 3. Mostrar "Leyendo archivo..." en blanco sobre azul (Renglon 8)
    mov eax, COLOR_LEYENDO
    call SetTextColor
    mov dl, 0
    mov dh, 8
    call Gotoxy
    mov edx, OFFSET msgLeyendo
    call WriteString
    call RellenarEspaciosLinea

    ; 4. Abrir lecturas.csv en la raiz de la USB
    mov edx, OFFSET rutaCsv
    call OpenInputFile
    cmp eax, INVALID_HANDLE_VALUE
    je errorLecturasCsv

    mov hFile, eax
    mov edx, OFFSET bufCsv
    mov ecx, MAX_BUF_CSV
    call ReadFromFile
    jc cerrarCsvConError
    mov bytesLeidos, eax
    mov ebx, eax
    mov BYTE PTR bufCsv[ebx], 0

    mov eax, hFile
    call CloseFile

    ; 5. Procesar mediciones, actualizar renglon 9 y generar resultados.csv
    call ProcesarYGuardarCSV
    mov eax, 1
    jmp finMonitoreo

cerrarIniInvalido:
    mov eax, hFile
    call CloseFile

noTienePerfil:
    mov eax, 0
    jmp finMonitoreo

cerrarCsvConError:
    mov eax, hFile
    call CloseFile

errorLecturasCsv:
    mov eax, COLOR_ERROR
    call SetTextColor
    mov dl, 0
    mov dh, 9
    call Gotoxy
    mov edx, OFFSET msgErrCsv
    call WriteString
    call RellenarEspaciosLinea
    mov eax, 1

finMonitoreo:
    pop edx
    pop ecx
    pop ebx
    ret
EjecutarMonitoreoUSB ENDP

; ----------------------------------------------------------------------------
; ParsearIni: obtiene SITIO= e INTERVALO_MS= desde bufIni
; ----------------------------------------------------------------------------
ParsearIni PROC
    pushad

    mov esi, OFFSET bufIni
buscarSitioIni:
    cmp BYTE PTR [esi], 0
    je buscarIntervaloIni
    mov eax, esi
    mov edi, OFFSET claveSitio
    call CoincidePrefijo
    test eax, eax
    jnz extraerSitioIni
    inc esi
    jmp buscarSitioIni

extraerSitioIni:
    add esi, 6                      ; longitud de "SITIO="
    mov edi, OFFSET sitioNombre
    mov ecx, 63
copiarSitioIni:
    mov al, [esi]
    cmp al, 0
    je terminarSitioIni
    cmp al, 13
    je terminarSitioIni
    cmp al, 10
    je terminarSitioIni
    mov [edi], al
    inc esi
    inc edi
    loop copiarSitioIni
terminarSitioIni:
    mov BYTE PTR [edi], 0

buscarIntervaloIni:
    mov esi, OFFSET bufIni
cicloBuscarInt:
    cmp BYTE PTR [esi], 0
    je finParsearIni
    mov eax, esi
    mov edi, OFFSET claveInterv
    call CoincidePrefijo
    test eax, eax
    jnz extraerEnteroInt
    inc esi
    jmp cicloBuscarInt

extraerEnteroInt:
    add esi, 13                     ; longitud de "INTERVALO_MS="
    mov eax, 0
    mov ebx, 10
cicloDigitosInt:
    movzx edx, BYTE PTR [esi]
    cmp dl, '0'
    jb guardarIntervalo
    cmp dl, '9'
    ja guardarIntervalo
    sub dl, '0'
    imul eax, ebx
    add eax, edx
    inc esi
    jmp cicloDigitosInt
guardarIntervalo:
    cmp eax, 0
    jbe finParsearIni
    mov intervaloMs, eax

finParsearIni:
    popad
    ret
ParsearIni ENDP

; ----------------------------------------------------------------------------
; ProcesarYGuardarCSV: muestra cada lectura en el renglon 9 y crea resultados.csv
; ----------------------------------------------------------------------------
ProcesarYGuardarCSV PROC
    pushad

    mov idxLectura, 0
    mov bufOut[0], 0

    ; Encabezado de resultados.csv
    mov esi, OFFSET encabCsvOut
    mov edi, OFFSET bufOut
    call CopiarCadena

    mov esi, OFFSET bufCsv
    mov ebx, esi
    add ebx, bytesLeidos            ; limite estricto de bytes leidos

    cmp esi, ebx
    jae guardarArchivoSalida

    ; Omitir primera linea si contiene el encabezado "temperatura_c"
    mov eax, esi
    mov edi, OFFSET encabCsvIn
    call CoincidePrefijo
    test eax, eax
    jz leerFilasCsv

omitirEncabezadoCsv:
    cmp esi, ebx
    jae guardarArchivoSalida
    mov al, [esi]
    inc esi
    cmp al, 10
    jne omitirEncabezadoCsv

leerFilasCsv:
    cmp esi, ebx
    jae guardarArchivoSalida

    mov al, [esi]
    cmp al, 0
    je guardarArchivoSalida
    cmp al, ' '
    je saltarCaracterCsv
    cmp al, 9
    je saltarCaracterCsv
    cmp al, 13
    je saltarCaracterCsv
    cmp al, 10
    je saltarCaracterCsv

    mov edi, OFFSET valTempStr
    mov ecx, 30
extraerValorTemp:
    cmp esi, ebx
    jae cerrarValorTemp
    mov al, [esi]
    cmp al, 0
    je cerrarValorTemp
    cmp al, ','
    je cerrarValorTemp
    cmp al, 13
    je cerrarValorTemp
    cmp al, 10
    je cerrarValorTemp
    mov [edi], al
    inc esi
    inc edi
    loop extraerValorTemp
cerrarValorTemp:
    mov BYTE PTR [edi], 0

irSiguienteLineaCsv:
    cmp esi, ebx
    jae mostrarYAcumular
    mov al, [esi]
    inc esi
    cmp al, 10
    jne irSiguienteLineaCsv

mostrarYAcumular:
    cmp BYTE PTR valTempStr[0], 0
    je leerFilasCsv

    inc idxLectura

    ; Actualizar el mismo renglon (fila 9, columna 0) en verde claro sobre negro
    mov eax, COLOR_LECTURA
    call SetTextColor
    mov dl, 0
    mov dh, 9
    call Gotoxy

    mov edx, OFFSET msgLecturaPre
    call WriteString
    mov eax, idxLectura
    call WriteDec
    mov edx, OFFSET msgLecturaSep
    call WriteString
    mov edx, OFFSET valTempStr
    call WriteString
    mov edx, OFFSET msgLecturaPost
    call WriteString
    call RellenarEspaciosLinea

    ; Anexar fila al buffer de salida: sitio,numero,temperatura_c\r\n
    mov eax, OFFSET sitioNombre
    call AnexarEnBufOut
    mov al, ','
    call AnexarCharEnBufOut

    mov eax, idxLectura
    call EnteroACadenaNum
    mov eax, OFFSET numStr
    call AnexarEnBufOut
    mov al, ','
    call AnexarCharEnBufOut

    mov eax, OFFSET valTempStr
    call AnexarEnBufOut

    mov al, 13
    call AnexarCharEnBufOut
    mov al, 10
    call AnexarCharEnBufOut

    mov eax, intervaloMs
    call Delay
    jmp leerFilasCsv

saltarCaracterCsv:
    inc esi
    jmp leerFilasCsv

guardarArchivoSalida:
    mov esi, OFFSET bufOut
    call LongitudCadena
    mov bytesPrevistos, eax

    mov edx, OFFSET rutaOut
    call CreateOutputFile
    cmp eax, INVALID_HANDLE_VALUE
    je errorEscribirResultados

    mov hFile, eax
    mov ecx, bytesPrevistos
    mov edx, OFFSET bufOut
    call WriteToFile
    jc cerrarConErrorEscritura

    cmp eax, bytesPrevistos
    jne cerrarConErrorEscritura

    mov eax, hFile
    call CloseFile

    ; Mensaje final en verde claro sobre negro (Renglon 11)
    mov eax, COLOR_FIN
    call SetTextColor
    mov dl, 0
    mov dh, 11
    call Gotoxy
    mov edx, OFFSET msgTerminado
    call WriteString
    call RellenarEspaciosLinea
    jmp finProcesarCsv

cerrarConErrorEscritura:
    mov eax, hFile
    call CloseFile

errorEscribirResultados:
    mov eax, COLOR_ERROR
    call SetTextColor
    mov dl, 0
    mov dh, 11
    call Gotoxy
    mov edx, OFFSET msgErrOut
    call WriteString
    call RellenarEspaciosLinea

finProcesarCsv:
    popad
    ret
ProcesarYGuardarCSV ENDP

; ----------------------------------------------------------------------------
; RellenarEspaciosLinea: limpia sobrantes sin desbordar el ancho de consola
; ----------------------------------------------------------------------------
RellenarEspaciosLinea PROC
    push eax
    push ecx

    mov ecx, 35
    mov al, ' '
cicloRellenoEsp:
    call WriteChar
    loop cicloRellenoEsp

    pop ecx
    pop eax
    ret
RellenarEspaciosLinea ENDP

; ----------------------------------------------------------------------------
; Subrutinas auxiliares de manejo de cadenas
; ----------------------------------------------------------------------------
CoincidePrefijo PROC
    push ebx
    push esi
    push edi
    mov esi, eax
cicloPrefijo:
    mov bl, [edi]
    cmp bl, 0
    je prefijoCoincide
    cmp [esi], bl
    jne prefijoNoCoincide
    inc esi
    inc edi
    jmp cicloPrefijo
prefijoCoincide:
    mov eax, 1
    jmp finCoincidePrefijo
prefijoNoCoincide:
    mov eax, 0
finCoincidePrefijo:
    pop edi
    pop esi
    pop ebx
    ret
CoincidePrefijo ENDP

CopiarCadena PROC
    push eax
    push esi
    push edi
cicloCopiarCad:
    mov al, [esi]
    mov [edi], al
    cmp al, 0
    je finCopiarCad
    inc esi
    inc edi
    jmp cicloCopiarCad
finCopiarCad:
    pop edi
    pop esi
    pop eax
    ret
CopiarCadena ENDP

LongitudCadena PROC
    push esi
    mov ecx, 0
cicloLongCad:
    cmp BYTE PTR [esi], 0
    je finLongCad
    inc ecx
    inc esi
    jmp cicloLongCad
finLongCad:
    mov eax, ecx
    pop esi
    ret
LongitudCadena ENDP

AnexarEnBufOut PROC
    push eax
    push esi
    push edi
    mov esi, eax
    mov edi, OFFSET bufOut
buscarFinBufOut:
    cmp BYTE PTR [edi], 0
    je copiarEnBufOut
    inc edi
    jmp buscarFinBufOut
copiarEnBufOut:
    mov al, [esi]
    mov [edi], al
    cmp al, 0
    je finAnexarBufOut
    inc esi
    inc edi
    jmp copiarEnBufOut
finAnexarBufOut:
    pop edi
    pop esi
    pop eax
    ret
AnexarEnBufOut ENDP

AnexarCharEnBufOut PROC
    push edi
    mov edi, OFFSET bufOut
buscarFinCharOut:
    cmp BYTE PTR [edi], 0
    je escribirCharOut
    inc edi
    jmp buscarFinCharOut
escribirCharOut:
    mov [edi], al
    mov BYTE PTR [edi + 1], 0
    pop edi
    ret
AnexarCharEnBufOut ENDP

EnteroACadenaNum PROC
    push ebx
    push ecx
    push edx
    push edi
    mov edi, OFFSET numStr
    mov ecx, 0
    mov ebx, 10
    cmp eax, 0
    jne cicloDivision
    mov BYTE PTR [edi], '0'
    mov BYTE PTR [edi + 1], 0
    jmp finEnteroACadena
cicloDivision:
    cmp eax, 0
    je invertirDigitos
    mov edx, 0
    div ebx
    add dl, '0'
    push edx
    inc ecx
    jmp cicloDivision
invertirDigitos:
    cmp ecx, 0
    je cerrarCadenaNum
    pop edx
    mov [edi], dl
    inc edi
    dec ecx
    jmp invertirDigitos
cerrarCadenaNum:
    mov BYTE PTR [edi], 0
finEnteroACadena:
    pop edi
    pop edx
    pop ecx
    pop ebx
    ret
EnteroACadenaNum ENDP

END main
