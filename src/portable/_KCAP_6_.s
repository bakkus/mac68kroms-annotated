; _KCAP_6_.s
; KCAP 6: the picture of the keyboard of the United States
; $0327B4-$0329EC
;
; The start of _KCHR_0_.s also tells about this file.

        DC.L      $C0000238,$000000CC           ; header of a heap block
        ; Resource 'KCAP' 6, the picture of the keyboard of this machine, with the keys of the
        ; United States. The desk accessory Key Caps draws it. No instruction of this ROM reads it.
        ; Its ID is the keyboard type.
        ; Each shape of a key has its points and then a list of its keys. A row of a key has a mask
        ; and the virtual key code in one word, and then the distance from the last key: down, and
        ; to the right. For the first key of a shape, the distance is from the top left corner of
        ; the window. The mask is 0 for all keys: the picture does not depend on the modifier keys.
        ; Doc: Inside Macintosh VI, Table 14-11 and Listing 14-6. Apple: OS/Keyboard/Kbd.r:2214-2320.
        DC.W      60,45,220,455                 ; the rectangle of the window: top, left, bottom, right
        DC.W      12,42,36,368                  ; the rectangle of the text
        DC.W      7                             ; the number of key shapes
        ; Keys 21 high, 21 wide.
        DC.W      0                             ; the number of points less 1
        DC.W      21,21                         ; a point of the shape
        DC.W      70                            ; the number of keys less 1
        DC.W      $0035,50,10                   ; Esc
        DC.W      $0012,0,20                    ; 1
        DC.W      $0013,0,20                    ; 2
        DC.W      $0014,0,20                    ; 3
        DC.W      $0015,0,20                    ; 4
        DC.W      $0017,0,20                    ; 5
        DC.W      $0016,0,20                    ; 6
        DC.W      $001A,0,20                    ; 7
        DC.W      $001C,0,20                    ; 8
        DC.W      $0019,0,20                    ; 9
        DC.W      $001D,0,20                    ; 0
        DC.W      $001B,0,20                    ; -
        DC.W      $0018,0,20                    ; =
        DC.W      $002A,20,30                   ; \
        DC.W      $001E,0,-20                   ; ]
        DC.W      $0021,0,-20                   ; [
        DC.W      $0023,0,-20                   ; P
        DC.W      $001F,0,-20                   ; O
        DC.W      $0022,0,-20                   ; I
        DC.W      $0020,0,-20                   ; U
        DC.W      $0010,0,-20                   ; Y
        DC.W      $0011,0,-20                   ; T
        DC.W      $000F,0,-20                   ; R
        DC.W      $000E,0,-20                   ; E
        DC.W      $000D,0,-20                   ; W
        DC.W      $000C,0,-20                   ; Q
        DC.W      $0000,20,5                    ; A
        DC.W      $0001,0,20                    ; S
        DC.W      $0002,0,20                    ; D
        DC.W      $0003,0,20                    ; F
        DC.W      $0005,0,20                    ; G
        DC.W      $0004,0,20                    ; H
        DC.W      $0026,0,20                    ; J
        DC.W      $0028,0,20                    ; K
        DC.W      $0025,0,20                    ; L
        DC.W      $0029,0,20                    ; the semicolon
        DC.W      $0027,0,20                    ; '
        DC.W      $002C,20,-10                  ; /
        DC.W      $002F,0,-20                   ; .
        DC.W      $002B,0,-20                   ; ,
        DC.W      $002E,0,-20                   ; M
        DC.W      $002D,0,-20                   ; N
        DC.W      $000B,0,-20                   ; B
        DC.W      $0009,0,-20                   ; V
        DC.W      $0008,0,-20                   ; C
        DC.W      $0007,0,-20                   ; X
        DC.W      $0006,0,-20                   ; Z
        DC.W      $0039,20,-45                  ; Caps Lock
        DC.W      $003A,0,20                    ; Option
        DC.W      $0032,0,55                    ; `
        DC.W      $0034,0,115                   ; Enter
        DC.W      $007B,0,20                    ; left arrow
        DC.W      $007C,0,20                    ; right arrow
        DC.W      $007D,0,20                    ; down arrow
        DC.W      $007E,0,20                    ; up arrow
        DC.W      $0041,0,80                    ; keypad .
        DC.W      $0055,-20,0                   ; keypad 3
        DC.W      $0054,0,-20                   ; keypad 2
        DC.W      $0053,0,-20                   ; keypad 1
        DC.W      $0056,-20,0                   ; keypad 4
        DC.W      $0057,0,20                    ; keypad 5
        DC.W      $0058,0,20                    ; keypad 6
        DC.W      $0045,0,20                    ; keypad +
        DC.W      $004E,-20,0                   ; keypad -
        DC.W      $005C,0,-20                   ; keypad 9
        DC.W      $005B,0,-20                   ; keypad 8
        DC.W      $0059,0,-20                   ; keypad 7
        DC.W      $0047,-20,0                   ; keypad Clear
        DC.W      $0051,0,20                    ; keypad =
        DC.W      $004B,0,20                    ; keypad /
        DC.W      $0043,0,20                    ; keypad *
        ; Keys 21 high, 31 wide.
        DC.W      0                             ; the number of points less 1
        DC.W      21,31                         ; a point of the shape
        DC.W      1                             ; the number of keys less 1
        DC.W      $0030,70,10                   ; Tab
        DC.W      $0033,-20,260                 ; Backspace
        ; Keys 21 high, 36 wide.
        DC.W      0                             ; the number of points less 1
        DC.W      21,36                         ; a point of the shape
        DC.W      2                             ; the number of keys less 1
        DC.W      $003B,90,10                   ; Control
        DC.W      $0024,0,255                   ; Return
        DC.W      $0037,40,-215                 ; Command
        ; Keys 21 high, 41 wide.
        DC.W      0                             ; the number of points less 1
        DC.W      21,41                         ; a point of the shape
        DC.W      0                             ; the number of keys less 1
        DC.W      $0052,130,320                 ; keypad 0
        ; Keys 21 high, 46 wide.
        DC.W      0                             ; the number of points less 1
        DC.W      21,46                         ; a point of the shape
        DC.W      1                             ; the number of keys less 1
        DC.W      $0038,110,10                  ; Shift
        DC.W      $0038,0,245                   ; Shift
        ; Keys 21 high, 96 wide.
        DC.W      0                             ; the number of points less 1
        DC.W      21,96                         ; a point of the shape
        DC.W      0                             ; the number of keys less 1
        DC.W      $0031,130,105                 ; space bar
        ; Keys 41 high, 21 wide.
        DC.W      0                             ; the number of points less 1
        DC.W      41,21                         ; a point of the shape
        DC.W      0                             ; the number of keys less 1
        DC.W      $004C,110,380                 ; keypad Enter
