# Unidad 4 - Estación de monitoreo (simulado con USB)

Proyecto de la materia **Lenguajes de Interfaz** desarrollado en lenguaje ensamblador **MASM (x86)** para detectar y monitorear en tiempo real las unidades lógicas disponibles en Windows al conectar o retirar dispositivos USB.

## Integrantes del equipo
* **Jesus Eduardo Diaz Gastelum**
* **Alexander Gonzalez Can**

## Descripción del funcionamiento
El programa utiliza la función `GetLogicalDrives` de la API de Windows (`Kernel32.lib`) junto con la biblioteca `Irvine32` para consultar la máscara de bits de las unidades montadas en el sistema:

1. Limpia la pantalla de la consola y muestra el encabezado **`Unidades Disponibles`**.
2. Llama a `GetLogicalDrives`, que devuelve en `EAX` una máscara de 32 bits donde cada bit representa una letra de unidad (`bit 0 = A:\`, `bit 1 = B:\`, `bit 2 = C:\`, etc.).
3. Recorre de la `'A'` a la `'Z'` comprobando el bit menos significativo (`test mascara, 1`) y desplazando a la derecha (`shr mascara, 1`) para imprimir únicamente las unidades activas.
4. Queda en espera de una tecla (`ReadChar`):
   * **Cualquier tecla:** vuelve a consultar y actualiza el listado (reflejando si se conectó o retiró una USB).
   * **`ESC` (ASCII 27):** finaliza la ejecución del programa.

## Requisitos y entorno de compilación
* **IDE:** Visual Studio (plataforma `x86` / `Win32`)
* **Ensamblador:** Microsoft Macro Assembler (`MASM`)
* **Bibliotecas:** `Irvine32.lib`, `Kernel32.lib`, `User32.lib` (ubicadas en `C:\Irvine`)

## Cómo compilar y ejecutar en Visual Studio
1. Abrir el proyecto `DeteccionUSB.vcxproj` y asegurarse de tener seleccionada la configuración **Debug** y arquitectura **x86**.
2. Verificar que `main.asm` tenga el tipo de elemento **Microsoft Macro Assembler** y que `C:\Irvine` esté configurado en los directorios de inclusión y bibliotecas.
3. Compilar la solución con **`Ctrl + Shift + B`**.
4. Ejecutar sin depurar con **`Ctrl + F5`**.

## Estructura del repositorio
```text
├── DeteccionUSB.vcxproj                  # Archivo de proyecto de Visual Studio
├── main.asm                              # Código fuente principal en ensamblador MASM
├── Reporte Unidad 4 - Monitoreo USB.pdf  # Documentación y evidencias de pruebas
└── README.md                             # Descripción general del proyecto
