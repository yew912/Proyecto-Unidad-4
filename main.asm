INCLUDE Irvine32.inc
INCLUDELIB kernel32.lib
GetLogicalDrives PROTO STDCALL

.data
titulo   BYTE "Unidades Disponibles", 0
aviso    BYTE "Conecte o retire una USB y presione una tecla", 0
salir    BYTE "Presione ESC para terminar", 0
unidad   BYTE "A:\", 0
mascara  DWORD ?
errorMsg BYTE "Error al leer las unidades", 0

.code
main PROC
Actualizar:
    call Clrscr

    mov edx, OFFSET titulo
    call WriteString
    call Crlf

    INVOKE GetLogicalDrives

    cmp eax, 0
    je ErrorLectura

    mov mascara, eax
    mov unidad, 'A'

Revisar:
    test mascara, 1
    jz Siguiente

    mov edx, OFFSET unidad
    call WriteString
    call Crlf

Siguiente:
    shr mascara, 1
    inc unidad

    cmp unidad, 'Z'
    jbe Revisar

    jmp Esperar

Esperar:
    call Crlf
    mov edx, OFFSET aviso
    call WriteString
    call Crlf

    mov edx, OFFSET salir
    call WriteString
    call Crlf

    call ReadChar          ; espera una tecla, resultado en AL
    cmp al, 27             ; 27 = ESC
    je Terminar
    jmp Actualizar         ; cualquier otra tecla: vuelve a listar

ErrorLectura:
    mov edx, OFFSET errorMsg
    call WriteString
    call Crlf
    call WaitMsg

Terminar:
    exit
main ENDP
END main
