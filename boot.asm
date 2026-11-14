[org 0x7c00]
[BITS 16]

jmp short start
nop
times 59 db 0

boot_drive: db 0

start:
    cli
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7c00
    mov [boot_drive], dl
    sti

    xor ax, ax
    mov dl, [boot_drive]
    int 0x13
    jc disk_error

    mov si, dap
    mov ah, 0x42
    mov dl, [boot_drive]
    int 0x13
    jc disk_error

    mov dl, [boot_drive]
    jmp 0x0000:0x7E00

disk_error:
    mov ax, 0x0E45
    int 0x10
halt:
    cli
    hlt
    jmp halt

align 4
dap:
    db 0x10
    db 0
    dw 128
    dw 0x7E00
    dw 0x0000
    dq 1

times 510 - ($ - $$) db 0
dw 0xaa55
