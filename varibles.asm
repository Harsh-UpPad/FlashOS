; draw-functions.asm
.cur_x:     dd 0
.cur_y:     dd 0
.rows_left: dd 0
bpp:     dd 3
pitch:   dd 4096
color:   dd 0
x:       dd 0
y:       dd 0
w:       dd 0
h:       dd 0
img_ptr: dd 0
scale: dd 1

; mouse-driver.asm
mouse_x:     dd 512
mouse_y:     dd 384
mouse_btn:   db 0
mouse_cycle: db 0
mouse_pkt:   db 0, 0, 0
setting_app_coorsX: db 50, 150
setting_app_coorsY: db 75, 175
is_cursor_click: db 0

; Bitmaps
current_cursor: dd cursor

cursor:
    db 10000000b
    db 11000000b
    db 11100000b
    db 11110000b
    db 11111000b
    db 11100000b
    db 10010000b
    db 00001000b

cursor_click:
    db 00001000b
    db 00011000b
    db 00011100b
    db 00111110b
    db 01111111b
    db 01111111b
    db 00011000b
    db 00011000b

app1:
    db 00011100b
    db 00111100b
    db 01101100b
    db 11001100b
    db 00001100b
    db 00001100b
    db 11111111b
    db 00000000b
x_letter:
    db 00000000b
    db 11000111b
    db 01101100b
    db 00011000b
    db 00111100b
    db 01100110b
    db 11000011b
    db 00000000b