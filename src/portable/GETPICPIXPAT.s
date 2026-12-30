; GETPICPIXPAT.s
; Reads a color pattern from the picture, for the opcodes $12 to $14, and gives a pattern of 8 bytes
; in black and white
; $02614C-$0261FA
;
; The start of GetUByte.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GETPICPIXPAT                                                                              $02614C
;
; Reads a color pattern from the picture, for the opcodes $12 to $14, and gives a pattern of 8 bytes
; in black and white.
;
; The picture has the type and the 8 bytes first. A pattern of type ditherPat then has only an RGB
; color, and RGB2PAT makes a gray from it. Each other type has a PixMap, its colors and its pixels.
; The routine skips these and takes the 8 bytes.
;
; PROCEDURE GetPicPixPat(pat: Ptr)
;
; In:    4(SP).L  address of the 8 bytes for the pattern
;        (A5).L   address of the QuickDraw globals
; Out:   the pattern
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Map:   GETPICPIXPAT
; Apple: QuickDraw/Classic/Pictures.m.a:2106-2193
;---------------------------------------------------------------------------------------------------
GETPICPIXPAT:
        MOVEQ     #$A,D0                        ; the type, 2 bytes, and the pattern, 8 bytes
        SUBA.W    D0,SP                         ; keep them on the stack
        MOVE.L    SP,-(SP)
        MOVE.W    D0,-(SP)
        JSR       GETPICDATA(PC)
        MOVEA.L   $E(SP),A0                     ; the pattern of the caller
        MOVE.W    (SP)+,D1                      ; D1 = the type
        MOVE.L    (SP)+,(A0)+                   ; the 8 bytes for black and white
        MOVE.L    (SP)+,(A0)
        CMPI.W    #ditherPat,D1
        BNE.S     GETPICPIXPAT.pixMap
        MOVEQ     #6,D0                         ; an RGB color
        SUBA.L    D0,SP
        MOVE.L    SP,-(SP)
        MOVE.W    D0,-(SP)
        BSR.W     GETPICDATA
        MOVEA.L   SP,A1
        JSR       RGB2PAT(PC)                   ; D0 = 4 bytes of the gray pattern
        ADDQ.W    #6,SP
        MOVEA.L   4(SP),A1                      ; the pattern of the caller
        MOVE.L    D0,(A1)+                      ; the same 4 bytes 2 times
        MOVE.L    D0,(A1)
        BRA.S     GETPICPIXPAT.PATDONE
GETPICPIXPAT.pixMap:
        MOVEQ     #pmRec-4,D0                   ; a PixMap without baseAddr
        SUBA.W    D0,SP                         ; keep them on the stack
        MOVE.L    SP,-(SP)
        MOVE.W    D0,-(SP)
        JSR       GETPICDATA(PC)
        JSR       GetLong(PC)                   ; the seed
        JSR       GetLong(PC)                   ; the flags and ctSize
        ADDQ.W    #1,D0
        MULU.W    #ctEntrySize,D0
        JSR       SKIPPICDATA(PC)               ; the colors
        ; Skip the pixels. A row of 8 bytes or more is packed, and its size is before it. The size
        ; is a byte, or a word if rowBytes is more than 250.
        LEA       -4(SP),A1                     ; the start of the PixMap would be 4 bytes lower
        MOVE.W    bounds+bottom(A1),D1
        SUB.W     bounds(A1),D1                 ; D1 = number of rows
        MOVE.W    rowBytes(A1),D0
        ANDI.W    #rbMask,D0                    ; without the 3 flags
        CMPI.W    #8,D0
        BLT.S     GETPICPIXPAT.NOPACK           ; the rows are not packed
        MOVEM.L   D3-D4,-(SP)
        MOVE.W    D0,D3
        MOVE.W    D1,D4
        BRA.S     GETPICPIXPAT.START1
GETPICPIXPAT.MORE1:
        CMPI.W    #$FA,D3                       ; the next row
        BGT.S     gppWordSize
gppByteSize:
        JSR       GetUByte(PC)
        BRA.S     GETPICPIXPAT.skipRow
gppWordSize:
        JSR       GetWord(PC)
GETPICPIXPAT.skipRow:
        SWAP      D0
        CLR.W     D0                            ; the size as a long
        SWAP      D0
        JSR       SKIPPICDATA(PC)
GETPICPIXPAT.START1:
        DBF       D4,GETPICPIXPAT.MORE1         ; are there more rows?
        MOVEM.L   (SP)+,D3-D4
        BRA.S     GETPICPIXPAT.PIXDONE
GETPICPIXPAT.NOPACK:
        MULU.W    D1,D0
        JSR       SKIPPICDATA(PC)
GETPICPIXPAT.PIXDONE:
        ADDA.W    #pmRec-4,SP
GETPICPIXPAT.PATDONE:
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
