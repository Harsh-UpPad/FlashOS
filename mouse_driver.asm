init_mouse:
    ; 1. Enable Auxiliary Mouse Device
    call .wait_write
    mov al, 0xA8
    out 0x64, al

    ; 2. Enable mouse interface in Controller Command Byte (disable IRQ12 to poll cleanly)
    call .wait_write
    mov al, 0x20
    out 0x64, al
    call .wait_read
    in al, 0x60
    and al, 0xCD                    ; Clear bit 5 (enable mouse clock) & bit 1 (disable IRQ12)
    push ax

    call .wait_write
    mov al, 0x60
    out 0x64, al
    call .wait_write
    pop ax
    out 0x60, al

    ; 3. Reset to defaults (0xF6)
    mov al, 0xF6
    call .send_cmd
    call .wait_read
    in al, 0x60

    ; 4. Enable streaming (0xF4)
    mov al, 0xF4
    call .send_cmd
    call .wait_read
    in al, 0x60

    mov byte [mouse_cycle], 0
    ret

.send_cmd:
    push ax
    call .wait_write
    mov al, 0xD4
    out 0x64, al
    call .wait_write
    pop ax
    out 0x60, al
    ret

.wait_write:
    mov cx, 0xFFFF
.ww_loop:
    in al, 0x64
    test al, 0x02
    loopnz .ww_loop
    ret

.wait_read:
    mov cx, 0xFFFF
.wr_loop:
    in al, 0x64
    test al, 0x01
    loopz .wr_loop
    ret

poll_mouse:
    in al, 0x64
    test al, 0x01                   ; Does output buffer have data?
    jz .no_packet
    test al, 0x20                   ; Bit 5 = 1 means Mouse byte (0 = Keyboard byte)
    jz .drain_kbd

    in al, 0x60                     ; Read 1 byte from mouse
    movzx ebx, byte [mouse_cycle]

    cmp bl, 0
    jne .store_byte

    ; Verify bit 3 (0x08) is set; if not, ignore byte to stay synced
    test al, 0x08
    jz .no_packet

.store_byte:
    mov [mouse_pkt + ebx], al
    inc bl
    mov [mouse_cycle], bl
    cmp bl, 3
    jb .no_packet                   ; Wait until all 3 bytes arrive

    ; Reset cycle and decode movement
    mov byte [mouse_cycle], 0

    mov bl, [mouse_pkt]             ; Byte 0 = Flags
    ; Ignore overflow packets (bits 6 or 7 set)
    test bl, 0xC0
    jnz .no_packet

    mov al, bl
    and al, 0x07
    mov [mouse_btn], al

    ; Decode Delta X (9-bit signed)
    movzx eax, byte [mouse_pkt + 1]
    test bl, 0x10                   ; X sign bit
    jz .apply_x
    or eax, 0xFFFFFF00
.apply_x:
    add [mouse_x], eax

    ; Clamp X [0 .. 1015]
    cmp dword [mouse_x], 0
    jge .x_max
    mov dword [mouse_x], 0
.x_max:
    cmp dword [mouse_x], 1015
    jle .decode_y
    mov dword [mouse_x], 1015

    ; Decode Delta Y (9-bit signed, inverted for screen coords)
.decode_y:
    movzx eax, byte [mouse_pkt + 2]
    test bl, 0x20                   ; Y sign bit
    jz .apply_y
    or eax, 0xFFFFFF00
.apply_y:
    sub [mouse_y], eax

    ; Clamp Y [0 .. 759]
    cmp dword [mouse_y], 0
    jge .y_max
    mov dword [mouse_y], 0
.y_max:
    cmp dword [mouse_y], 759
    jle .done
    mov dword [mouse_y], 759

.done:
    stc                             ; CF = 1 (new position ready!)
    ret

.drain_kbd:
    in al, 0x60                     ; Discard stray keyboard byte
.no_packet:
    clc                             ; CF = 0
    ret

cursor_app_check:
    movzx eax, byte [setting_app_coorsX] ; Pad the byte to eax
    cmp dword [mouse_x], eax
    ja .x_check ; Check if is higher than the lower limit
.not_true:
    mov eax, 0
    ret
.x_check:
    movzx eax, byte [setting_app_coorsX + 1] ; Pad the next byte to eax
    cmp dword [mouse_x], eax
    ja .not_true ; Check if is higher than the upper limit
.y_check:
    movzx eax, byte [setting_app_coorsY] ; Pad the byte to eax
    cmp dword [mouse_y], eax
    jb .not_true ; Check if is below than the lower limit
    movzx eax, byte [setting_app_coorsY + 1] ; Pad the next byte to eax
    cmp dword [mouse_y], eax
    ja .not_true ; Check if is higher than the higher limit
    mov eax, 1
    ret

check_left_clicked:
    cmp byte [mouse_btn], 00000001b
    je .left_is_clicked
    mov eax, 0
    ret
.left_is_clicked:
    mov eax, 1
    cmp byte [is_cursor_click], 00000001b
    je .click_clicked_left_click
    ret
.click_clicked_left_click:
    mov eax, 2
    ret