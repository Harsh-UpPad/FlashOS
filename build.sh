#!/bin/sh
set -e

# Ensure directories exist
mkdir -p bin/os

# Assemble boot and kernel
nasm -f bin boot.asm -o bin/boot.bin
nasm -f bin kernel.asm -o bin/kernel.bin

# Concatenate boot and kernel into os.img
cat bin/boot.bin bin/kernel.bin > bin/os/os.img

# Pad os.img to 66,048 bytes
truncate -s 66048 bin/os/os.img

# 4. Run (Optional, right now it doesn't run it)
# qemu-system-x86_64 -vga std -drive format=raw,file=bin/os/os.img
