BITS 16
ORG 0x0

									  

main:
		push cs         
		pop ds      ; Be Carfule : You should prepare Your Data Segment "DS", 
					; bcz it will be used to refrence labels and variables, 
					; Otherwise you will refrence the jungle :).
		 
		 mov si, stage2_msg
		 call printstring

		;mov al, BYTE [letter]
		;call printchar

		jmp $


;==========================================
;Function: printchar
;Description: Prints one char
;Input:  AL= pointer to one character
;Output: None
;==========================================
; printchar:
; 	cmp al, 0x0
; 	je .done
; 	mov ah, 0x0e
; 	int 0x10
; .done:
; 	ret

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




;letter db '2'
stage2_msg 	db 'Hello from the 2nd Stage !!', 0x0D, 0x0A, 0x0
; '\r' = 0x0D return to the beginning of the current line.
; '\n' = 0x0A jump to the next line.



times 512 - ($-$$) db 0
