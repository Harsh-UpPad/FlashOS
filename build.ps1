# Ensure directories exist
mkdir -p bin/os

# Assemble boot and kernel
nasm -f bin boot.asm -o bin/boot.bin
nasm -f bin kernel.asm -o bin/kernel.bin

# Concatenate boot and kernel into os.img
cmd /c copy /b bin\boot.bin + bin\kernel.bin bin\os\os.img

# Pad os.img to 10240 bytes
$fs = [System.IO.File]::OpenWrite("$PWD\bin\os\os.img")
$fs.SetLength(10240)
$fs.Close()

# 4. Run (Optional, right now it doesnt run it)
# qemu-system-x86_64 -vga std -drive format=raw,file=bin\os\os.img
