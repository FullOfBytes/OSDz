[BITS 32]
[ORG 0x1000]

KERNEL_CODE   equ 0x08
KERNEL_DATA   equ 0x10
T1_CODE       equ 0x18
T1_DATA_STACK equ 0x20
T2_CODE       equ 0x28
T2_DATA_STACK equ 0x30
VGA_SEG       equ 0x38

kernel_main:
    ; --- 1. Clear the 80x25 VGA Text Screen (2000 cells) ---
    mov edi, 0xB8000            ; Physical VGA memory (DS/ES currently Base 0)
    mov ax, 0x0720              ; 0x20 = ' ' (space), 0x07 = Light Gray on Black
    mov ecx, 2000               ; 80 columns * 25 rows
    cld
    rep stosw                   ; Fill all 2000 16-bit cells with spaces

    ; --- 2. Initialize Private Task Variables in Physical RAM ---
    mov byte [0x20000], 'A'     ; Task 1's private counter at [T1_DATA:0]
    mov byte [0x30000], '0'     ; Task 2's private counter at [T2_DATA:0]

    ; --- 3. Build Initial Stack Frame for Task 1 (Physical 0x20000..0x20FFF) ---
    mov eax, 0x21000
    sub eax, 4
    mov dword [eax], T1_CODE        ; Far return CS
    sub eax, 4
    mov dword [eax], task1          ; Far return EIP
    sub eax, 32                     ; 8 zeroed registers for popad
    sub eax, 4
    mov dword [eax], T1_DATA_STACK  ; DS
    sub eax, 4
    mov dword [eax], VGA_SEG        ; ES
    sub eax, 4
    mov dword [eax], T1_DATA_STACK  ; FS
    sub eax, 4
    mov dword [eax], T1_DATA_STACK  ; GS
    sub eax, 0x20000                ; Segment-relative ESP offset
    mov [task1_esp], eax

    ; --- 4. Build Initial Stack Frame for Task 2 (Physical 0x30000..0x30FFF) ---
    mov eax, 0x31000
    sub eax, 4
    mov dword [eax], T2_CODE        ; Far return CS
    sub eax, 4
    mov dword [eax], task2          ; Far return EIP
    sub eax, 32                     ; 8 zeroed registers for popad
    sub eax, 4
    mov dword [eax], T2_DATA_STACK  ; DS
    sub eax, 4
    mov dword [eax], VGA_SEG        ; ES
    sub eax, 4
    mov dword [eax], T2_DATA_STACK  ; FS
    sub eax, 4
    mov dword [eax], T2_DATA_STACK  ; GS
    sub eax, 0x30000                ; Segment-relative ESP offset
    mov [task2_esp], eax

    ; --- 5. Launch Task 1 ---
    mov dword [current_task], 1
    mov ax, T1_DATA_STACK
    mov ss, ax
    mov esp, [task1_esp]
    jmp yield.restore

; ===========================================================================
; Segmented Cooperative Context Switcher
; ===========================================================================
yield:
    pushad
    push ds
    push es
    push fs
    push gs

    mov ax, KERNEL_DATA
    mov ds, ax

    cmp dword [current_task], 1
    je .switch_to_2

.switch_to_1:
    mov [task2_esp], esp
    mov dword [current_task], 1
    mov ax, T1_DATA_STACK
    mov ss, ax
    mov esp, [task1_esp]
    jmp .restore

.switch_to_2:
    mov [task1_esp], esp
    mov dword [current_task], 2
    mov ax, T2_DATA_STACK
    mov ss, ax
    mov esp, [task2_esp]

.restore:
    pop gs
    pop fs
    pop es
    pop ds
    popad
    retf

; ===========================================================================
; Task 1 Loop: Cycles 'A' -> 'Z' at Row 0, Col 0 (Light Green)
; ===========================================================================
task1:
    mov al, [0x0000]                ; Read Task 1's private char from 0x20000
    mov [es:0], al                  ; Draw on clean VGA screen (Row 0, Col 0)
    mov byte [es:1], 0x0A           ; Light Green on Black

    inc al                          ; Advance to next letter
    cmp al, 'Z' + 1
    jne .save
    mov al, 'A'                     ; Wrap back to 'A'
.save:
    mov [0x0000], al                ; Save back to Task 1's private segment

    ;mov dword [0x10000], 0xDEADBEEF
    call delay
    call KERNEL_CODE:yield          ; Switch to Task 2
    jmp task1                       ; Loop forever

; ===========================================================================
; Task 2 Loop: Cycles '0' -> '9' at Row 0, Col 2 (Yellow)
; ===========================================================================
task2:
    mov al, [0x0000]                ; Read Task 2's private char from 0x30000
    mov [es:4], al                  ; Draw on clean VGA screen (Row 0, Col 2)
    mov byte [es:5], 0x0E           ; Yellow on Black

    inc al                          ; Advance to next digit
    cmp al, '9' + 1
    jne .save
    mov al, '0'                     ; Wrap back to '0'
.save:
    mov [0x0000], al                ; Save back to Task 2's private segment

    call delay
    ;;;;;;;; BOOOMMMMM !!! !!!!!!
    ;mov dword [0x10000], 0xDEADBEEF

    call KERNEL_CODE:yield          ; Switch back to Task 1
    jmp task2                       ; Loop forever

delay:
    mov ecx, 0x007FFFFF
.loop:
    dec ecx
    jnz .loop
    ret

; --- Kernel State ---
current_task dd 0
task1_esp    dd 0
task2_esp    dd 0

times 1024 - ($ - $$) db 0
