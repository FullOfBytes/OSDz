BITS 16
ORG 0x7C00


jmp short start    ; jump over BIOS BLOCK PARAMETERS
nop

;================== BIOS PARAMETERS BLOCK FOR FAT12 ============

bdb_oem:                    db "OSDZ    "       ; 8 bytes OEM identifier
bdb_bytes_per_sector:       dw 512              ; Bytes per sector
bdb_sectors_per_cluster:    db 1                ; Sectors per cluster
bdb_reserved_sectors:       dw 1                ; Reserved sectors (this boot sector)
bdb_fat_count:              db 2                ; Number of FATs
bdb_dir_entries_count:      dw 224              ; Max root directory entries
bdb_total_sectors:          dw 2880             ; Total sectors (2880 * 512 = 1.44MB floppy)
bdb_media_descriptor_type:  db 0xF0             ; Media descriptor (0xF0 = 3.5" floppy)
bdb_sectors_per_fat:        dw 9                ; Sectors per FAT
bdb_sectors_per_track:      dw 18               ; Sectors per track
bdb_heads_count:            dw 2                ; Number of heads
bdb_hidden_sectors:         dd 0                ; Number of hidden sectors
bdb_large_sectors:          dd 0                ; Large sector count (if total > 65535)

; Extended Boot Record (EBR)
ebr_drive_number:           db 0x00             ; Drive number (0x00 for floppy, 0x80 for HDD)
ebr_reserved:               db 0x00             ; Reserved byte
ebr_signature:              db 0x29             ; Extended boot signature
ebr_volume_id:              db 0x12, 0x34, 0x56, 0x78 ; Volume serial number
ebr_volume_label:           db "FLOPPY OS  "    ; 11 bytes Volume label
ebr_system_id:              db "FAT12   "       ; 8 bytes File system type

;================== BPB END ==========================


start:
; BootProtocol:
; 	.DiskParamTable:		db 0,0,0,0,0,0,0,0,0,0,0   	; (11-Bytes Disk Parameter Table) 
; 	.BiosLow:			dw 0 		; Data_LBA Low 
; 	.BiosHigh:			dw 0 		; Data_LBA High
; 	.CurTrk:			dw 0 		; Cylinder Nbre (Root_Dir)
; 	.CurSec:			db 0 		; Sector Index (Root_Dir)
; 	.DirLow:			dw 0 		; Root_Dir_LBA Low
; 	.DirHigh:			dw 0 		; Root_Dir_LBA High

jmp 0x0:changecs
changecs:
xor ax, ax	   ; AX = 0
cld			   ; For String Operations (SI/DI increments)
cli            ; disable interrupts to safely change the stack ss:sp.
mov ss, ax     ; ss = 0x0
mov sp, 0x7c00 ; sp = 0x7c00 --> stack address = 0 * 0x10 + 0x7c00 = 0x7c00
mov ds, ax     ; ds = 0x0
mov es, ax     ; es = 0x0
sti            ; We are safe to enable interrupts.

mov BYTE [bootdrive], dl     ; BIOS give us the nbre of which disk has booted from in dl

; clear screen + put cursor at the upper right corner
mov ax, 0x0003
int 0x10


mov si, BootMsg
call printstring

  

;CALCULATE ROOT_DIR LBA ==============

xor bx, bx

mov bl, BYTE [bdb_fat_count] 
mov ax, WORD [bdb_sectors_per_fat]
mul bx   ; AX = ax * bx = [bdb_sectors_per_fat] * [bdb_fat_count] = 2 * 9 = 18 = 0x12

add ax, WORD [bdb_reserved_sectors] ; AX = 0x12 + 0x01 = 0x13 = 19

mov WORD [root_dir_lba], ax   ;----> AX = ROOT_DIR_LBA = 0x13
;mov WORD [BootProtocol.DirLow], ax

;ROOT_DIR SIZE IN SECTORS

mov ax, WORD [bdb_dir_entries_count]
shl ax, 5                  				; ax = 224 * 32 = RootDir size in bytes
mov bx, WORD [bdb_bytes_per_sector] 	; ax = RootDir size in sectors
xor dx, dx 								; Clear DX , DX=0
div bx									; AX = DX:AX / BX 
mov WORD [root_dir_size], ax  				; Size in Sectors  


;DATA_LBA = ROOT_DIR_LBA + ROOT_DIR_SIZE

mov bx, WORD [root_dir_lba]
add ax, bx
mov WORD [data_lba], ax
;mov WORD [BootProtocol.BiosLow], ax



; LOAD ROOT_DIR TO MEMORY 0x500 (Bcz MSDOS Load the Root_dir from that address, don't change)

mov ax, WORD [root_dir_lba]
;mov cx, WORD [root_dir_size]
mov cx, 1
mov bx, 0x500		; ES = 0 FROM THE BEGINNING

call ReadSectors ;(Read just One sector Bcz MSDOS expects that IOSYS and MSDOSSYS are the 2 first entries)	 
					




;mov cx, WORD [bdb_dir_entries_count]		; CX=224 for the loop 
mov cx, 1 
mov di, 0x500

find_file_loop:		; search for filename in 224 entries
push cx
mov cx, 11
mov si, IOSYSNAME
push di 		; DI will be changed by "repe cmpsb", save it please.
cld				; clear Direction DF Flag, When DF = 0, string instructions 
				; (such as MOVS, STOS, LODS, SCAS) automatically increment the index registers 
				; (ESI and/or EDI), moving forward through memory.

repe cmpsb    	; compare DS:SI and ES:DI strings byte per byte
				; repeate if Bytes equal. for CX times
				; We exit the loop if : CX==0 End of loop, OR ZF==0 bytes diffrents.
				; Inside the loop the SI and DI register got incremented.

pop di          ; reset DI to the beginning of the ENTRY.
je file_found   ; If we found it (ZF==1, DIFFRENCE == 0) EXIT

pop cx			; Try aother Entry in ROOT_DIR
add di, 32		; DI = The Next Entry.
loop find_file_loop	; Loop again

		
mov si, msg_not_found
call printstring
jmp $ 			; NO FILE FOUND !! BYE BYE :)


file_found:
mov si, file_found_msg
call printstring

pop cx						; Clean The Stack
mov ax, WORD [di+26]		; index of first cluster of the file
mov WORD [file_cluster], ax


; ; LOAD FAT1 AT 0x7E00
; mov ax, WORD [bdb_reserved_sectors]
; mov cx, WORD [bdb_sectors_per_fat]
; mov bx, 0x7e00

; call ReadSectors
; mov si, FAT_Loaded_MSG
; call printstring

; Load File Content to 0x70:0x0000

	mov ax, 0x70
    mov es, ax
    xor bx, bx          ; ES:BX = 0x1000:0000

    ;load_file_loop:
    ; Convert Current Cluster to LBA
    ; LBA = (Cluster - 2) * sectors_per_cluster + data_area_lba
    mov ax, WORD [file_cluster]
    sub ax, 2
    xor cx, cx
    mov cl, BYTE [bdb_sectors_per_cluster]
    mul cx
    add ax, WORD [data_lba]		; AX = CLUSTER LBA

    ; Read the cluster sector(s)
    xor cx, cx
    ;mov cl, BYTE [bdb_sectors_per_cluster]
    mov cx, 3  ; Read the first 3 sectors (IO.SYS composed for multiple files, the first 3 sectors is INIT)
    call ReadSectors

    ;Advance ES segment by the cluster size to avoid offset wrapping overflow
    ;Segment step = (sectors_per_cluster * bytes_per_sector) / 16
    ; xor ax, ax
    ; mov al, BYTE [bdb_sectors_per_cluster]
    ; mul word [bdb_bytes_per_sector]
    ; shr ax, 4           ; Divide by 16 to get segment adjustment value
    ; mov bx, es
    ; add bx, ax
    ; mov es, bx
    ; xor bx, bx          ; Reset offset back to 0000 for the next segment chunk



;     ; --- FAT12 12-Bit Cluster Chain Lookup Logic ---
;     mov ax, WORD [file_cluster]
;     mov cx, ax          ; Copy current cluster
;     shl ax, 1           ; AX = AX * 2
;     add ax, cx          ; AX = AX * 2 + AX = 3 * AX
;     shr ax, 1           ; AX = (clusterindex * 3) / 2 = Byte offset in FAT table

;     mov si, 0x7e00      ; SI base of loaded FAT table
;     add si, ax
;     mov ax, WORD [si]   ; Read (16-bits) word containing our 12-bit entry

;     test cx, 1          ; Check if the cluster entry index was odd or even, 
;     					; by testing the 1st bit if it's 1 (ODD), Or 0 (Even)
;     jnz .odd_cluster	
;     					; JNZ : Jump if not zero (for the result of the last operation
;     					; not for the ZF flag). 

; .even_cluster:
;     and ax, 0x0FFF      ; Keep lower 12 bits
;     jmp .check_eof

; .odd_cluster:
;     shr ax, 4           ; Shift right by 4 to extract upper 12 bits

; .check_eof:
;     mov WORD [file_cluster], ax ; Store next cluster reference
;     cmp ax, 0x0FF8      ; FAT12 End-of-File threshold markers are 0xFF8-0xFFF
;     jae execute_file    ; If cluster >= 0xFF8, full file is in memory
;     					; JAE : Jump if Above or Equal (AX >= 0x0FF8); Jump if the Carry Flag CF is not set
;     jmp load_file_loop  ; Loop back to load next data sector


execute_file:
;mov ch, BYTE [bdb_media_descriptor_type]
;mov dl, BYTE [ebr_drive_number]

 ;mov bx, [BootProtocol+11]	; BiosLow
 ;mov ax, [BootProtocol+13]	; BiosHigh

mov bx, [data_lba]
mov ax, 0x0
    ; Jump to the loaded file entry point at 0x1000:0000
    jmp 0x70:0000






; ===============INFINTE LOOP =============
jmp $ ; Idle Task (CPU STOP HERE PLEASE !!)
	
cli
hlt   ; HALT

; CPU CANNOT ARRIVE HERE, WITHOUT BLACK MAGIC :)



; ;;;;;;;;;;;;; FUNCTIONS DECLARATIONS ;;;;;;;;;;;;;;;;;;;;

;==========================================
;Function: printstring
;Description: Prints Null-Terminated string
;Input: DS:SI= Pointer to the string
;Output: None
;==========================================
printstring:

mov ah, 0x0e	; TeleType Mode
.loop:
	lodsb		; Loads one char from the address calculated by DS:SI to AL and move index by one SI=SI+1
	cmp al, 0x0	; compare with null character --> String end
	je .done	; if it is the end return
	int 0x10	; if it is not the end print the cahr on dsiplay
	jmp .loop	; and jump to load the next char from the string
.done:
	ret		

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
;Function: ReadSectors
;Description: Read N sectors from disk
;Inputs:
; AL : How many sectors to read
; AH : 0x02 , Function N2 Read from disk
; CH : Cylinder Nbre (low 8bits)
; CL : Sector Nbre (0-5 bits) ; (bits 6-7 High side of Cylinder Nbre)
; DH : Head Nbre
; DL : Drive Nbre  -> 0x0    , hd -> 0x80
; ES:BX : Address of buffer where we put The read Sectors
;  
;Output: 
; AH : STATUS
; AL : Nbre of sectors Read
; CF : 0 --> Succes  , 1 ---> Error
;==========================================

ReadSectors:
	.Retry:
	push AX
	push BX
	push DX
	push CX		

	;ax = lba
	;cx = size to read

	call lba_to_chs			;Return CH: Cylinder Nbre (Lower 8bits), CL: sector Nbre , DH : HEAD nbre

	;mov ax, 0x1000
	;mov es, ax
	;mov bx, 0x0000     ; ES:BX = 0x1000:0x0000 = 0x1000 * 0x10 + 0x0000 = 0x10000 PHYSICAL.

	mov ah, 0x02
	mov al, 0x01	; Read One sector
;	mov ch, 0x00	; the 1st cylinder.(0->N-1)
;	mov cl, 0x02 	; the 2nd Sector (the one after bootloader). (1->N)
;	mov dh, 0x00    ; The first Head (0)
	mov dl, BYTE [bootdrive]    ; Drive = 0 --> Floppy , 0x80 ---> hd

	int 0x13
	jc .Error
					; 0:0x7e00  --> 0:(0x7e00 + 0x200) = 0:0x8000
	

	mov si, ReadSuccesMsg
	call printstring
               
	pop CX		
	pop DX
	pop BX
	pop AX

	add bx, word [bdb_bytes_per_sector]	; ES:BX = ES:(BX+0x200), To copy the next sector.
	inc ax				; LBA = LBA + 1 , Read the next logical sector
	loop .Retry
	ret

.Error:
	; RESTORE STACK TO OLD STATE.
	pop CX		
	pop DX
	pop BX
	pop AX
	mov si, ReadErrorMsg
	call printstring
	jmp $





;===========================================

; LBA to CHS
; AX = LBA
;


lba_to_chs:

xor dx, dx
div word [bdb_sectors_per_track]  ; AX = Result , DX = Reminder
inc dx     	; dx = dx + 1 bcz LBA is indexed from 0 but CHS starts indexing sectors from 1.
			
mov cl, dl 	; cl = Sector Nbre (1--> N), NB: Sector Nbre is encoded using just 0-5bits of Register CL
;mov BYTE [BootProtocol.CurSec], cl

; AX = Resultat de division precedente.
xor dx, dx
div word [bdb_heads_count]	; AX = Cylinder NBRE , DX = HEAD NBRE
mov ch, al 					; CH = Cylinder lower 8 bits
;mov BYTE [BootProtocol.CurTrk], ch
mov dh, dl					; dh Head nbre
ret

;============== FAT VARIABLES ================
root_dir_lba: 	dw 0
root_dir_size: 	dw 0
data_lba:		dw 0
file_cluster:	dw 0
;================= FAT =======================

bootdrive:		db 0

IOSYSNAME:  db "IO      SYS"
DOSNAME:	db "MSDOS   SYS"

;filename	db "STAGE2  BIN"
msg_not_found		db "IO SYS Not Found", 0x0D, 0x0A, 0x0
file_found_msg		db "IO SYS Found", 0x0D, 0x0A, 0x0
;FloppyResetErrorMsg db 'Error Resetting the Floppy Reader!!', 0x0D, 0x0A, 0x0
;ReadyMsg db 'Ready to jump', 0x0D, 0x0A, 0x0
;letter db 'F' 
ReadErrorMsg db 'E', 0x0D, 0x0A, 0x0
ReadSuccesMsg db 'Sector Read with Succes',0x0D, 0x0A, 0x0
BootMsg db 'HellofromBoot', 0x0D,0x0A, 0x0
FAT_Loaded_MSG db '__FAT__;',0x0
; '\r' = 0x0D return to the beginning of the current line.
; '\n' = 0x0A jump to the next line.

times 510 - ($-$$) db 0


dw 0xAA55  ; Reverse the bytes bcz Intel CPUs are Little Endians :).


;db 0x55
;db 0xAA






; CALCULATE ROOT_DIR LBA
; ROOT_DIR SIZE IN SECTORS

; DATA_LBA = ROOT_DIR_LBA + ROOT_DIR_SIZE

; Load Root Directory to 0x7e00 (ReadSectors(LBA, SizeInSectors, ES=0:0x7e00))

; find_file_loop:

; 	file_found: ReadIndexOf1stCluster

; 	CALCULATE FAT1 LBA
; 	FAT1 SIZE IN SECTORS
	
; 	LOAD FAT1 AT 0x8000 (ReadSectors(LBA, SizeInSectors, ES=0:0x8000))

; 	Load File Content to ES:BX = 0x1000:0x0000
; 		 load_file_loop:

; 		 Load Cluster To ES:BX (ReadSectors(ClusterLBA, ClusterSizeInSectors, ES:BX))
; 		 ES:(BX = BX + Cluster_Size_in_bytes)
; 		 Cluster = FindNextCluster From FAT1
; 		 if Cluster = LastCluster Jump to 0x1000:0x0000
		 
; 		 Jump load_file_loop


; ReadSectors(LBA, SizeInSectors, ES:BX) {

; 	LBA2CHS(LBA);

; 	INT 0x13
; }


