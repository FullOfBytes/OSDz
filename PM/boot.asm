[BITS 16]
[ORG 0x7C00]

KERNEL_OFFSET equ 0x1000

start:
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7C00
    mov [BOOT_DRIVE], dl

    ; Load 2 sectors (1024 bytes) of the kernel to 0x1000
    mov bx, KERNEL_OFFSET
    mov ah, 0x02
    mov al, 2
    mov ch, 0x00
    mov dh, 0x00
    mov cl, 0x02
    mov dl, [BOOT_DRIVE]
    int 0x13
    jc disk_error


    cli
    lgdt [gdt_desc]
    mov eax, cr0            ; W're in 386 so we can use 32bits registers
    or eax, 0x1             ; eax = 0x1  , 1st lsb bit is set
    mov cr0, eax            ; PE bit is set in CR0 register to enable protectde mode
    
    jmp 0x08:init_pm        ; Jump to put the segment selector 0x08 in CS
                            ; 0x08 = 0000 0000 00001 |0| 00

disk_error:
    jmp $

; ===========================================================================
; Single Master GDT (Written as Explicit Descriptor Fields)
; ===========================================================================


; DESCRIPTOR FORMAT :
;======================
;      63             56 55  52 51     48 47             40 39             32
; +-----------------+------+---------+-----------------+-----------------+

; |  Base (24..31)  |Flags | Limit   |   Access Byte   |  Base (16..23)  |  High DWORD
; |    (8 bits)     |(4b)  |(16..19) |    (8 bits)     |    (8 bits)     |  (Bytes 4..7)
; +-----------------+------+---------+-----------------+-----------------+

;  31                              16 15                                0
; +----------------------------------+-----------------------------------+

; |           Base (0..15)           |           Limit (0..15)           |  Low DWORD
; |            (16 bits)             |             (16 bits)             |  (Bytes 0..3)
; +----------------------------------+-----------------------------------+



; FLAGS :
;=========
;    Byte 6: Flags & Limit (16..19)            Byte 5: Access Byte
;   55  54  53  52  51  50  49  48           47  46  45  44  43  42  41  40
; +---+---+---+---+---+---+---+---+        +---+---+---+---+---+---+---+---+

; | G |D/B| 0 |AVL|  Limit 16..19 |        | P |  DPL  | S | E |D/C|R/W| A |
; +---+---+---+---+---+---+---+---+        +---+---+---+---+---+---+---+---+

;   |   |   |   |         |                  |     |     |   |   |   |   |
;   |   |   |   |         |                  |     |     |   |   |   |   +-- Accessed (CPU sets to 1)
;   |   |   |   |         |                  |     |     |   |   |   +------ Readable (Code) / Writable (Data)
;   |   |   |   |         |                  |     |     |   |   +---------- Direction (Data) / Conforming (Code)
;   |   |   |   |         |                  |     |     |   +-------------- Executable (1 = Code, 0 = Data)
;   |   |   |   |         |                  |     |     +------------------ Descriptor Type (1 = Code/Data, 0 = System/TSS)
;   |   |   |   |         |                  |     +------------------------ Privilege Level (0 = Kernel, 3 = User)
;   |   |   |   |         |                  +------------------------------ Present (1 = Valid in memory)
;   |   |   |   |         |
;   |   |   |   |         +------------------------------------------------- Upper 4 bits of 20-bit Segment Limit
;   |   |   |   +----------------------------------------------------------- Available for OS software use
;   |   |   +--------------------------------------------------------------- Reserved (Always 0 on 386)
;   |   +------------------------------------------------------------------- Size (1 = 32-bit segment, 0 = 16-bit segment)
;   +----------------------------------------------------------------------- Granularity (1 = 4KB blocks, 0 = 1-byte units)



gdt_start:
    ; --- 0x00: Null Descriptor (Required by x86 CPU) ---
    dw 0x0000               ; Limit (0-15)
    dw 0x0000               ; Base  (0-15)
    db 0x00                 ; Base  (16-23)
    db 00000000b            ; Access Byte
    db 00000000b            ; Flags + Limit (16-19)
    db 0x00                 ; Base  (24-31)

    ; --- 0x08: Kernel Code Segment (Base = 0x00000000, Limit = 4GB) ---
    dw 0xFFFF               ; Limit (0-15)  = 0xFFFFF (with 4KB granularity = 4GB)
    dw 0x0000               ; Base  (0-15)  = 0x0000
    db 0x00                 ; Base  (16-23) = 0x00
    db 10011010b            ; Access: Present=1, Ring=0, Code/Data=1, Exec=1, Read=1
    db 11001111b            ; Flags: 4KB Gran=1, 32-bit=1 | Limit (16-19) = 0xF
    db 0x00                 ; Base  (24-31) = 0x00

    ; --- 0x10: Kernel Data + Stack Segment (Base = 0x00000000, Limit = 4GB) ---
    dw 0xFFFF               ; Limit (0-15)  = 0xFFFFF (4GB)
    dw 0x0000               ; Base  (0-15)  = 0x0000
    db 0x00                 ; Base  (16-23) = 0x00
    db 10010010b            ; Access: Present=1, Ring=0, Code/Data=1, Exec=0, Write=1
    db 11001111b            ; Flags: 4KB Gran=1, 32-bit=1 | Limit (16-19) = 0xF
    db 0x00                 ; Base  (24-31) = 0x00

    ; --- 0x18: Task 1 Code Segment (Base = 0x00000000, Limit = 64KB) ---
    dw 0xFFFF               ; Limit (0-15)  = 0x0FFFF (with 1B granularity = 64KB)
    dw 0x0000               ; Base  (0-15)  = 0x0000
    db 0x00                 ; Base  (16-23) = 0x00
    db 10011010b            ; Access: Present=1, Ring=0, Code/Data=1, Exec=1, Read=1
    db 01000000b            ; Flags: 1B Gran=0, 32-bit=1  | Limit (16-19) = 0x0
    db 0x00                 ; Base  (24-31) = 0x00

    ; --- 0x20: Task 1 Data + Stack Segment (Base = 0x00020000, Limit = 4KB) ---
    dw 0x0FFF               ; Limit (0-15)  = 0x00FFF (with 1B granularity = 4KB)
    dw 0x0000               ; Base  (0-15)  = 0x0000
    db 0x02                 ; Base  (16-23) = 0x02   (0x00020000)
    db 10010010b            ; Access: Present=1, Ring=0, Code/Data=1, Exec=0, Write=1
    db 01000000b            ; Flags: 1B Gran=0, 32-bit=1  | Limit (16-19) = 0x0
    db 0x00                 ; Base  (24-31) = 0x00

    ; --- 0x28: Task 2 Code Segment (Base = 0x00000000, Limit = 64KB) ---
    dw 0xFFFF               ; Limit (0-15)  = 0x0FFFF (64KB)
    dw 0x0000               ; Base  (0-15)  = 0x0000
    db 0x00                 ; Base  (16-23) = 0x00
    db 10011010b            ; Access: Present=1, Ring=0, Code/Data=1, Exec=1, Read=1
    db 01000000b            ; Flags: 1B Gran=0, 32-bit=1  | Limit (16-19) = 0x0
    db 0x00                 ; Base  (24-31) = 0x00

    ; --- 0x30: Task 2 Data + Stack Segment (Base = 0x00030000, Limit = 4KB) ---
    dw 0x0FFF               ; Limit (0-15)  = 0x00FFF (4KB)
    dw 0x0000               ; Base  (0-15)  = 0x0000
    db 0x03                 ; Base  (16-23) = 0x03   (0x00030000)
    db 10010010b            ; Access: Present=1, Ring=0, Code/Data=1, Exec=0, Write=1
    db 01000000b            ; Flags: 1B Gran=0, 32-bit=1  | Limit (16-19) = 0x0
    db 0x00                 ; Base  (24-31) = 0x00

    ; --- 0x38: Shared VGA Video Segment (Base = 0x000B8000, Limit = 4KB) ---
    dw 0x0FFF               ; Limit (0-15)  = 0x00FFF (4KB)
    dw 0x8000               ; Base  (0-15)  = 0x8000
    db 0x0B                 ; Base  (16-23) = 0x0B   (0x000B8000)
    db 10010010b            ; Access: Present=1, Ring=0, Code/Data=1, Exec=0, Write=1
    db 01000000b            ; Flags: 1B Gran=0, 32-bit=1  | Limit (16-19) = 0x0
    db 0x00                 ; Base  (24-31) = 0x00

gdt_end:

gdt_desc:
    dw gdt_end - gdt_start - 1
    dd gdt_start


;GDTR REGISTER FORMAT:
;====================== 

;  47                                      16 15                           0
; +------------------------------------------+------------------------------+

; |          GDT Linear Base Address         |      GDT Size in Bytes - 1   |
; |                 (32 bits)                |           (16 bits)          |
; +------------------------------------------+------------------------------+





[BITS 32]
init_pm:
    ; SELECTOR FORMAT:
    ;==================

;      15                                       3   2   1       0
; +-------------------------------------------+---+-----------+

; |              Descriptor Index             |TI |    RPL    |
; |                 (13 bits)                 |1b |  (2 bits) |
; +-------------------------------------------+---+-----------+

;   |                                           |       |
;   |                                           |       +-- Requested Privilege Level (0..3)
;   |                                           |             00 = Ring 0 (Kernel)
;   |                                           |             11 = Ring 3 (User)
;   |                                           |
;   |                                           +---------- Table Indicator (1 bit)
;   |                                                         0 = GDT (Global Descriptor Table)
;   |                                                         1 = LDT (Local Descriptor Table)
;   |
;   +------------------------------------------------------ Entry Index (0..8191)
;                                                             Multiplied by 8 bytes to get offset




    mov ax, 0x10
    mov ds, ax
    mov ss, ax
    mov es, ax
    mov fs, ax
    mov gs, ax
    mov esp, 0x90000
    call KERNEL_OFFSET
    jmp $

BOOT_DRIVE db 0
times 510 - ($ - $$) db 0
dw 0xAA55
