.PHONY: clean all run debug disass


all: boot.bin hdimage

boot.bin: mymsboot.asm
	nasm -f bin -o boot.bin mymsboot.asm


hdimage: boot.bin
	qemu-img create -f raw disk.img 1440K
	mkfs.vfat -F 12 disk.img
	dd if=boot.bin of=disk.img bs=512 count=1 skip=0  conv=notrunc    # skip affects input file  : jump 0 sector, so starts from the 1st sector. 
	
	mcopy -i disk.img IO.SYS ::IO.SYS
	mcopy -i disk.img MSDOS.SYS ::MSDOS.SYS
	mcopy -i disk.img COMMAND.COM ::COMMAND.COM
	#mattrib -i disk.img +h +s +r ::IO.SYS
	#mattrib -i disk.img +h +s +r ::MSDOS.SYS


run: boot.bin hdimage
	qemu-system-i386 -boot a -fda disk.img #-drive file=disk.img,format=raw
valid_msdos:
	dd if=msdos6boot.bin of=disk.img bs=512 count=1 skip=0  conv=notrunc
	qemu-system-i386 -boot a -fda disk.img #-drive file=disk.img,format=raw
debug: boot.bin hdimage
	qemu-system-i386 -s -S -boot a -fda disk.img #-drive file=disk.img,format=raw

log_debug:
	qemu-system-i386 -drive file=disk.img,format=raw -D ErrorLog.txt -d int,guest_errors

disass_boot: boot.bin
	objdump -D -b binary -M intel -m i8086 boot.bin
nasm_disass:
	ndisasm -b 16 boot.bin

okteta: hdimage
	okteta disk.img

clean:
	rm -f boot.bin
	rm -f disk.img

