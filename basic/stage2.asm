BITS 16
ORG 0x0

									  

main:
		push cs     ; cs = 0x1000   
		pop ds      ; Be Carfule : You should prepare Your Data Segment "DS", 
					; bcz it will be used to refrence labels and variables, 
					; Otherwise you will refrence the jungle :).
		 
		 mov si, stage2_msg
		 call printstring


		 ;call disable_a20_fast

		 call check_a20
		 cmp ax, 0x0
		 je A20_Disabled
		 
		 mov si, A20_Enabled_Msg
		 call printstring
		 jmp $


		A20_Disabled:
		mov si, A20_Disabled_Msg
		call printstring
		jmp $




;==========================================
;Function: printstring
;Description: Prints Null-Terminated string
;Input: DS:SI = Pointer to the string
;Output: None
;==========================================
printstring:

mov ah, 0x0e
.loop:
	lodsb		; Loads one char from DS:SI to AL and move index by one
	cmp al, 0x0	; compare with null character --> String end
	je .done	; if it is the end return
	int 0x10	; if it is not the end print the cahr on dsiplay
	jmp .loop	; and jump to load the next char from the string
.done:
	ret		



; -----------------------------------------------------------------------------
; check_a20
; Checks the status of the A20 line using the memory wraparound method.
; Returns:
;   AX = 1 if A20 is enabled
;   AX = 0 if A20 is disabled
; -----------------------------------------------------------------------------
check_a20:

    push ds
    push es
    push di
    push si

    cli                     ; Disable interrupts while modifying memory

    xor ax, ax              ; ES = 0x0000
    mov es, ax
    mov di, 0x0500          ; ES:DI = 0x0000:0x0500 (Physical: 0x000500)

    not ax                  ; DS = 0xFFFF
    mov ds, ax
    mov si, 0x0510          ; DS:SI = 0xFFFF:0x0510 (Physical: 0x100500 or 0x000500)

   

    ; Write distinct test values
    mov byte [es:di], 0xCC
    mov byte [ds:si], 0xFF

    ; Check if writing to 0xFFFF:0x0510 overwrote 0x0000:0x0500
    cmp byte [es:di], 0xFF
    mov ax, 0               ; A20 is disabled (wraparound occurred)
    je .done

    mov ax, 1               ; A20 is enabled (no wraparound)

.done:
    pop si
    pop di
    pop es
    pop ds
  	sti
    ret






; -----------------------------------------------------------------------------
; enable_a20_fast  :
;
; -----------------------------------------------------------------------------


enable_a20_fast:
    in al, 0x92
    test al, 2              ; Check if bit 1 (A20) is already set
    jnz .done
    or al, 2                ; Set bit 1 (enable A20)
    and al, 0xFE            ; Ensure bit 0 (fast reset) is 0!
    out 0x92, al
.done:
    ret


; -----------------------------------------------------------------------------
; disable_a20_fast  :
; -----------------------------------------------------------------------------
disable_a20_fast:
    in al, 0x92
    and al, 0xFC            ; Clear bit 1 (disable A20) AND bit 0 (prevent reset)
    out 0x92, al
    ret




;letter db '2'
stage2_msg 	db 'Hello from the 2nd Stage !!', 0x0D, 0x0A, 0x0
A20_Enabled_Msg db 'A20 Enbaled', 0x0D, 0x0A, 0x0
A20_Disabled_Msg db 'A20 Disabled', 0x0D, 0x0A, 0x0 
; '\r' = 0x0D return to the beginning of the current line.
; '\n' = 0x0A jump to the next line.



times 512 - ($-$$) db 0
