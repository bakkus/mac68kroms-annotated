; GetUByte.s
; Reads one byte of the picture as a number from 0 to 255
; $02540A-$02541C
;
; This introduction is about the 35 files from GetUByte.s to MapRatio.s. That of StdComment.s has
; more about them: how the ROM records a picture and draws it.
;
; THE FORMAT. A picture has version 1 or version 2. This ROM records only version 1, but DrawPicture
; plays the two versions. Version 2 is the format of Color QuickDraw.
;
;                         version 1                version 2
;     an opcode           1 byte                   1 word, always at an even offset
;     the first opcode    $11, with a byte 1       $0011, with a word $02FF
;     the second one      an operation             $0C00, with a header of 24 bytes
;     the end             $FF                      $00FF
;
; These opcodes are only in pictures of version 2:
;
;     $12-$16     color patterns, the fraction of the pen location, the space between characters.
;     $1A-$1F     RGB colors, the highlight, and the operand of the arithmetic modes.
;     $90-$99     a BitMap or a PixMap.
;     $0100-$FFFF for subsequent versions of QuickDraw. The opcode or its data tells the size.
;
; COLOR. The port has no color, thus PicItem changes the color data of a picture:
;
;     an RGB color          the nearest of the 8 old colors (RGB2OLD)
;     a color pattern       its pattern of 8 bytes. For the type ditherPat, 1 of 8 grays (RGB2PAT)
;     an arithmetic mode    one of the modes 0 to 3 (MAPMODE)
;     a PixMap              a bitmap (CTBitMap, GETPM1DEEP). A pixel is black if the average of red,
;                           green and blue in the color table is less than $8000
;
; The fractions, the space between characters, the highlight and the operand of the modes have no
; effect. STDOPCODEPROC skips the data of all opcodes from $0100 on, and also of the header $0C00.
;
; NO MEMORY. If there is no memory for a block that PicItem needs, the play stops as at the end of
; the picture. The program gets no error. For the color table of a PixMap, the system stops
; (GETPICTABLE). The system also stops if there is no memory for a new or larger region
; (NewHandle.s).

;---------------------------------------------------------------------------------------------------
; GetUByte                                                                                  $02540A
;
; Reads one byte of the picture as a number from 0 to 255.
;
; In:    (A5).L  address of the QuickDraw globals
; Out:   D0.W    the byte, without a sign
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:117-125
;---------------------------------------------------------------------------------------------------
GetUByte:
        CLR.B     -(SP)                         ; room for the byte. A byte on the stack uses 2 bytes
        MOVE.L    SP,-(SP)                      ; its address
        MOVE.W    #1,-(SP)
        JSR       GETPICDATA(PC)
        CLR.W     D0                            ; clear the high byte
        MOVE.B    (SP)+,D0
        RTS
