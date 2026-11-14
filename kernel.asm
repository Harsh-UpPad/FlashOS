[org 0x7E00]
[BITS 16]

start:
    cli
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7C00
    sti

    mov ax, 0x4F01
    mov cx, 0x118
    mov di, 0x5000          ; VBE Mode Info Block stored at 0x5000
    int 0x10
    cmp ax, 0x004F
    jne halt                ; Halt if VBE mode 0x118 is unsupported

    ; 2. Set VBE Mode 0x118 with Linear Framebuffer bit (0x4000)
    mov ax, 0x4F02
    mov bx, 0x4118
    int 0x10
    cmp ax, 0x004F
    jne halt

    ; 3. Enable A20 & Unreal Mode after BIOS calls so int 0x10 can't reset limits
    cli
    in al, 0x92
    test al, 2
    jnz .a20_done
    or al, 2
    and al, 0xFE            ; Ensure bit 0 stays 0
    out 0x92, al
.a20_done:

    lgdt [gdt_desc]
    mov eax, cr0
    or al, 1
    mov cr0, eax
    jmp $+2                 ; Flush prefetch queue
    mov bx, 0x08
    mov ds, bx
    mov es, bx
    and al, 0xFE
    mov cr0, eax
    xor ax, ax
    mov ds, ax
    mov es, ax
    sti

    ; 4. Read dynamic VBE parameters from 0x5000
    movzx eax, byte [0x5000 + 25]   ; BitsPerPixel
    shr eax, 3                      ; Convert bits to bytes per pixel
    mov [bpp], eax

    movzx eax, word [0x5000 + 16]   ; BytesPerScanLine (pitch)
    mov [pitch], eax

    ; 5. Initialize USB Legacy
    call init_mouse

.desktop_loop:
    ; Draw desktop and app icons ONCE
    call draw_screen

    mov dword [x], 50
    mov dword [y], 75
    mov dword [color], 0x00FF0000
    mov dword [w], 100
    mov dword [h], 100
    call draw_rect

    mov dword [img_ptr], app1
    mov dword [x], 50
    mov dword [y], 75
    mov dword [h], 8
    mov dword [scale], 12
    mov dword [color], 0x00FFFFFF
    call draw_scaled_bitmap

    ; Initialize mouse & draw initial cursor
    call init_mouse
    call save_cursor_bg
    call .draw_cursor_only

.main_loop:
    call poll_mouse
    jnc .main_loop                  ; Keep polling until full 3-byte packet arrives

    call restore_cursor_bg          ; Erase cursor at old position
    call save_cursor_bg             ; Save background at new position

    call check_left_clicked
    cmp eax, 2
    je .open_settings

    call cursor_app_check
    cmp eax, 1
    je .switch_cursor_click
    mov byte [is_cursor_click], 0

    mov dword [current_cursor], cursor       ; Outside box: set 32-bit pointer to cursor
    jmp .draw_cursor

.switch_cursor_click:
    mov dword [current_cursor], cursor_click ; Inside box: set 32-bit pointer to cursor_click
    mov byte [is_cursor_click], 1

.draw_cursor:
    call .draw_cursor_only          ; Draw cursor at new position
    jmp .main_loop

.open_settings:
    mov dword [x], 350
    mov dword [y], 350
    mov dword [color], 0x00AAAAAA
    mov dword [w], 400
    mov dword [h], 300
    call draw_rect

    mov dword [x], 350
    mov dword [y], 350
    mov dword [color], 0x00CCCCCC
    mov dword [w], 400
    mov dword [h], 50
    call draw_rect

    mov dword [img_ptr], x_letter
    mov dword [x], 700
    mov dword [y], 350
    mov dword [h], 8
    mov dword [scale], 6
    mov dword [color], 0x00FFFFFF
    call draw_scaled_bitmap

    jmp .main_loop

.draw_cursor_only:
    mov eax, [mouse_x]
    mov [x], eax
    mov eax, [mouse_y]
    mov [y], eax
    mov eax, [current_cursor]       ; Read the 32-bit address stored in current_cursor
    mov [img_ptr], eax
    mov dword [w], 8
    mov dword [h], 8
    mov dword [color], 0x00FFFFFF
    call draw_bitmap
    ret

halt:
    cli
    hlt
    jmp halt

gdt_start:
    dq 0
    dw 0xFFFF, 0x0000
    db 0x00, 10010010b
    db 11001111b, 0x00
gdt_end:

gdt_desc:
    dw gdt_end - gdt_start - 1
    dd gdt_start

%include "varibles.asm"
%include "draw_functions.asm"
%include "mouse_driver.asm"