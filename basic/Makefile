.PHONY: clean all run debug disass


all: boot.bin stage2.bin hdimage

boot.bin: boot0.asm
	nasm -f bin -o boot.bin boot0.asm

stage2.bin: stage2.asm
	nasm -f bin -o stage2.bin stage2.asm


hdimage: boot.bin stage2.bin
	qemu-img create -f raw disk.img 1440K
	mkfs.vfat -F 12 disk.img
	dd if=boot.bin of=disk.img bs=512 count=1 skip=0  conv=notrunc    # skip affects input file  : jump 0 sector, so starts from the 1st sector. 
	#dd if=stage2.bin of=disk.img bs=512 count=1 seek=1 conv=notrunc   # seek affects output file : jump sector n1 and copy after that one sector
	mcopy -i disk.img stage2.bin ::stage2.bin

run: boot.bin hdimage
	qemu-system-i386 -boot a -accel tcg -fda disk.img #-drive file=disk.img,format=raw


debug: boot.bin hdimage
	qemu-system-i386 -s -S -boot a -fda disk.img #-drive file=disk.img,format=raw

log_debug:
	qemu-system-i386 -drive file=disk.img,format=raw -D ErrorLog.txt -d int,guest_errors

disass_boot: boot.bin
	objdump -D -b binary -M intel -m i8086 boot.bin
disass_stage2:
	objdump -D -b binary -M intel -m i8086 stage2.bin
okteta: hdimage
	okteta disk.img

clean:
	rm -f boot.bin
	rm -f stage2.bin
	rm -f disk.img
