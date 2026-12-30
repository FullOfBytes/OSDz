.PHONY: clean all run debug disass


all: boot.bin kernel.bin hdimage

boot.bin: boot.asm
	nasm -f bin -o boot.bin boot.asm

kernel.bin: kernel.asm
	nasm -f bin -o kernel.bin kernel.asm

hdimage: boot.bin kernel.bin
	rm -f disk.img
	bximage -mode=create -hd=10 -imgmode=flat -q disk.img
	dd if=boot.bin of=disk.img bs=512 count=1 skip=0  conv=notrunc    
		# skip affects input file  : jump 0 sector, so starts from the 1st sector. 
	dd if=kernel.bin of=disk.img bs=512 count=2 seek=1 conv=notrunc   
		# seek affects output file : jump sector n1 and copy after that one sector

run: hdimage
	#qemu-system-i386 -drive file=disk.img,format=raw
	bochs -f bochsrc -q
	#bochs -n -q 'boot: disk' 'ata0-master: type=disk, path="disk.img", mode=flat'

debug: hdimage
	qemu-system-i386 -s -S -drive file=disk.img,format=raw

log_debug: hdimage
	qemu-system-i386 -drive file=disk.img,format=raw -D ErrorLog.txt -d int,cpu

disass_boot: boot.bin
	objdump -D -b binary -M intel -m i8086 boot.bin
okteta: hdimage
	okteta disk.img

clean:
	rm -f boot.bin
	rm -f kernel.bin
	rm -f disk.img
