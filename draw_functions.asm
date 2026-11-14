; Fills memory from ecx to edx using "[bpp]" (3 bytes) and "[color]"
fill_loop:
    mov eax, [color]
    mov [ecx], ax                   ; Write Blue (AL) and Green (AH)
    shr eax, 16
    mov [ecx + 2], al               ; Write Red (AL)

    add ecx, [bpp]                  ; Advance by 3 bytes
    cmp ecx, edx
    jb fill_loop

    ret

draw_screen:
    ; Pass 1: Fill entire screen (768 rows) with green
    mov dword [color], 0x00406F2E   ; 0x00RRGGBB
    mov ecx, [0x5000 + 40]          ; PhysBasePtr
    mov eax, [pitch]
    imul eax, 768                   ; Total screen bytes = pitch * height
    lea edx, [ecx + eax]
    call fill_loop

    ; Pass 2: Draw cyan bar over top portion (131 rows ~= 1280*1024/10 pixels)
    mov dword [color], 0x0000FFFF   ; 0x00RRGGBB
    mov ecx, [0x5000 + 40]          ; PhysBasePtr
    mov eax, [pitch]
    imul eax, 200                   ; 200 rows of 1024px wide
    lea edx, [ecx + eax]
    call fill_loop

    ret

draw_rect:
    ; 1. Calculate top-left starting address -> ECX
    mov ebx, [y]
    imul ebx, [pitch]               ; ebx = y * pitch
    mov eax, [x]
    imul eax, [bpp]                 ; eax = x * bpp
    mov ecx, [0x5000 + 40]          ; ecx = PhysBasePtr
    add ecx, ebx                    ; + y offset
    add ecx, eax                    ; + x offset (top-left corner)

    ; 2. Calculate byte width of one row -> esi
    mov esi, [w]                    ; Load width into register first
    imul esi, [bpp]                 ; esi = width * bpp

    ; 3. Load row count -> EDI
    mov edi, [h]

.row_loop:
    push ecx                        ; Save start of current row
    lea edx, [ecx + esi]            ; edx = end of current row
    call fill_loop                  ; Fill this horizontal row
    pop ecx                         ; Restore start of current row

    add ecx, [pitch]                ; Move down 1 scanline
    dec edi                         ; Decrement remaining rows
    jnz .row_loop

    ret

draw_bitmap:
    ; 1. Calculate top-left framebuffer address -> ECX
    mov ebx, [y]
    imul ebx, [pitch]
    mov eax, [x]
    imul eax, [bpp]
    mov ecx, [0x5000 + 40]          ; PhysBasePtr (from 0x5000)
    add ecx, ebx
    add ecx, eax

    mov esi, [img_ptr]              ; esi = pointer to bitmap bytes
    mov edi, [h]                    ; edi = row counter

.row_loop:
    push ecx                        ; Save start of current screen row
    mov bl, [esi]                   ; Load 8 bits for this row into BL
    mov edx, [w]                    ; edx = width counter (columns)

.bit_loop:
    shl bl, 1                       ; Shift leftmost bit into CF
    jnc .skip_pixel                 ; If bit was 0, leave background untouched

    mov eax, [color]                ; Bit was 1: draw foreground [color]
    mov [ecx], ax
    shr eax, 16
    mov [ecx + 2], al

.skip_pixel:
    add ecx, [bpp]                  ; Advance 1 pixel right on screen
    dec edx
    jnz .bit_loop

    pop ecx                         ; Restore start of current screen row
    inc esi                         ; Advance to next byte/row in bitmap
    add ecx, [pitch]                ; Advance down 1 scanline on screen
    dec edi
    jnz .row_loop

    ret

draw_scaled_bitmap:
    push ebp
    push dword [x]                  ; Save original left-edge X on stack
    mov esi, [img_ptr]              ; Pointer to bitmap row bytes
    mov edi, [y]                    ; edi = current screen Y
    mov ebp, [h]                    ; ebp = rows left (8)

.row_loop:
    mov bl, [esi]                   ; Load 8 bits for this row
    mov edx, [esp]                  
    mov ecx, 8                      ; 8 columns per row

.col_loop:
    shl bl, 1                       ; Shift leftmost bit into Carry Flag
    jnc .next_col                   ; Skip if bit is 0

    push ebx
    push ecx
    push edx
    push esi
    push edi
    push ebp

    mov [x], edx                    ; Set block X
    mov [y], edi                    ; Set block Y
    mov eax, [scale]
    mov [w], eax                    ; Set block width = [scale]
    mov [h], eax                    ; Set block height = [scale]
    call draw_rect

    pop ebp
    pop edi
    pop esi
    pop edx
    pop ecx
    pop ebx

.next_col:
    add edx, [scale]                ; Move right by 1 scaled pixel
    dec ecx
    jnz .col_loop

    add edi, [scale]                ; Move down by 1 scaled row
    inc esi                         ; Advance to next row byte in bitmap
    dec ebp
    jnz .row_loop

    pop dword [x]                   ; Clean up stack
    pop ebp
    ret

cursor_bg: times 64 dd 0            ; Saves 8x8 = 64 pixels under cursor
old_cx:    dd 512
old_cy:    dd 384

; Saves the 8x8 screen region into cursor_bg
save_cursor_bg:
    mov eax, [mouse_x]
    mov [old_cx], eax
    mov ebx, [mouse_y]
    mov [old_cy], ebx

    imul ebx, [pitch]
    imul eax, [bpp]
    mov ecx, [0x5000 + 40]
    add ecx, ebx
    add ecx, eax

    mov edi, cursor_bg
    mov edx, 8                      ; 8 rows
.row:
    push ecx
    mov esi, 8                      ; 8 columns
.col:
    mov eax, [ecx]
    mov [edi], eax
    add edi, 4
    add ecx, [bpp]
    dec esi
    jnz .col
    pop ecx
    add ecx, [pitch]
    dec edx
    jnz .row
    ret

; Restores the saved 8x8 region
restore_cursor_bg:
    mov eax, [old_cx]
    mov ebx, [old_cy]

    imul ebx, [pitch]
    imul eax, [bpp]
    mov ecx, [0x5000 + 40]
    add ecx, ebx
    add ecx, eax

    mov esi, cursor_bg
    mov edx, 8
.row:
    push ecx
    mov edi, 8
.col:
    mov eax, [esi]
    mov [ecx], ax                   ; Restore Blue + Green
    shr eax, 16
    mov [ecx + 2], al               ; Restore Red
    add esi, 4
    add ecx, [bpp]
    dec edi
    jnz .col
    pop ecx
    add ecx, [pitch]
    dec edx
    jnz .row
    ret