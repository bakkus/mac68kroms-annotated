; QDUtil.s
; QuickDraw bit ops, shields, and small utilities
; $0053B4-$005776
;
; Toolbox utilities and the small QuickDraw helpers the drawing routines call.
;
; BitAnd, BitOr, BitXor, BitNot and BitShift work on long words. BitTst, BitSet and
; BitClr address a byte array. The bit number is shifted right by 3 to choose the
; byte, and NOT.W of the bit number makes bit 0 the high bit of that byte. A Mac
; bitmap numbers pixels the same way: pixel 0 is the high bit.
;
; Random updates randSeed. ForeColor, BackColor and ColorBit store one field of the
; current port through L_mPortLong and L_mPortWord. BitMask and LeftMask turn a
; horizontal coordinate into a 16-bit edge mask. MASKTAB holds the right-edge
; masks, and PIXTAB holds one bit for each pixel of a word. PatExpand turns an
; 8-byte pattern into the 64-byte buffer the slab routines read. ColorMap rewrites
; a pattern and a transfer mode for one color plane.
;
; GetPixel reads one pixel of the current port. StuffHex packs a Pascal string of
; hex digits into memory. DrawSlab paints one horizontal run in a bitmap, and
; SlabMode picks the copy, or, xor or bic loop for that run.
;
; (A5) holds the address of thePort. The globals are below it: randSeed, patAlign,
; black and the other patterns. The port fields used here are colrBit, fgColor,
; bkColor, patStretch and portBits.
;
; Doc:   Inside Macintosh Vol I, Toolbox Utilities, and QuickDraw for the port,
;        the cursor and GetPixel
; Apple: QuickDraw/Classic/Util.m.a

;---------------------------------------------------------------------------------------------------
; BitAnd                                                                                    $0053B4
;
; Returns the bitwise AND of two longs. The result occupies the slot under the
; arguments.
;
; In:    4(SP)   the second long
;        8(SP)   the first long
; Out:   (SP)    the result. Both arguments are removed
; Uses:  D0, A0
; Doc:   Inside Macintosh Vol I, Toolbox Utilities, BitAnd
; Apple: QuickDraw/Classic/Util.m.a
;---------------------------------------------------------------------------------------------------
BitAnd:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        AND.L     (SP)+,D0
        MOVE.L    D0,(SP)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; BitXor                                                                                    $0053BE
;
; Returns the bitwise exclusive OR of two longs. EOR takes its source from a data
; register, so the first long is loaded into D1. BitXOr is the same entry.
;
; In:    4(SP)   the second long
;        8(SP)   the first long
; Out:   (SP)    the result. Both arguments are removed
; Uses:  D0, D1, A0
; Doc:   Inside Macintosh Vol I, Toolbox Utilities, BitXor
; Apple: QuickDraw/Classic/Util.m.a
;---------------------------------------------------------------------------------------------------
BitXor:
BitXOr:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        MOVE.L    (SP)+,D1
        EOR.L     D1,D0
        MOVE.L    D0,(SP)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; BitNot                                                                                    $0053CA
;
; Returns the bitwise complement of a long. The inverted long is slid down onto
; the result slot.
;
; In:    4(SP)   the long
; Out:   (SP)    the result. The argument is removed
; Uses:  A0
; Doc:   Inside Macintosh Vol I, Toolbox Utilities, BitNot
; Apple: QuickDraw/Classic/Util.m.a
;---------------------------------------------------------------------------------------------------
BitNot:
        MOVEA.L   (SP)+,A0
        NOT.L     (SP)
        MOVE.L    (SP)+,(SP)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; BitOr                                                                                     $0053D2
;
; Returns the bitwise OR of two longs.
;
; In:    4(SP)   the second long
;        8(SP)   the first long
; Out:   (SP)    the result. Both arguments are removed
; Uses:  D0, A0
; Doc:   Inside Macintosh Vol I, Toolbox Utilities, BitOr
; Apple: QuickDraw/Classic/Util.m.a
;---------------------------------------------------------------------------------------------------
BitOr:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        OR.L      (SP)+,D0
        MOVE.L    D0,(SP)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; BitShift                                                                                  $0053DC
;
; Shifts a long. A positive count shifts left and a negative count shifts right.
; Empty bits are filled with zeros. A register count on the 68000 is taken modulo
; 64, so a count from 32 to 63 yields 0.
;
; In:    4(SP)   the count, a word. Positive is left, negative is right
;        6(SP)   the long
; Out:   (SP)    the result. The count and the long are removed
; Uses:  D0, D1, A0
; Doc:   Inside Macintosh Vol I, Toolbox Utilities, BitShift
; Apple: QuickDraw/Classic/Util.m.a
;---------------------------------------------------------------------------------------------------
BitShift:
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,D1
        BPL.S     SHLEFT
        NEG.W     D1
        MOVE.L    (SP)+,D0
        LSR.L     D1,D0
        BRA.S     BITSHIFT_DONE
SHLEFT:
        MOVE.L    (SP)+,D0
        LSL.L     D1,D0
BITSHIFT_DONE:
        MOVE.L    D0,(SP)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; BitTst                                                                                    $0053F2
;
; Returns 1 when the bit is set and 0 when it is clear. The result is one byte.
; The byte index is the bit number shifted right by 3. NOT.W of the low word makes
; bit 0 the high bit of the byte, which is how a bitmap numbers its pixels.
;
; In:    4(SP)   the bit number, a long
;        8(SP)   the address of the first byte
; Out:   (SP)    a byte, 1 or 0. The arguments are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, Toolbox Utilities, BitTst
; Apple: QuickDraw/Classic/Util.m.a
;---------------------------------------------------------------------------------------------------
BitTst:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D1
        MOVE.W    D1,D0
        ASR.L     #$3,D1                        ; byte index
        NOT.W     D0                            ; bit 0 becomes the high bit
        MOVEA.L   (SP)+,A1
        BTST.L    D0,0(A1,D1.L)
        SNE.B     (SP)                          ; $FF when the bit is set
        NEG.B     (SP)                          ; 1 or 0
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; BitSet                                                                                    $005408
;
; Sets the bit. The address is the same as BitTst.
;
; In:    4(SP)   the bit number, a long
;        8(SP)   the address of the first byte
; Out:   the bit set. The arguments are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, Toolbox Utilities, BitSet
; Apple: QuickDraw/Classic/Util.m.a
;---------------------------------------------------------------------------------------------------
BitSet:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D1
        MOVE.W    D1,D0
        ASR.L     #$3,D1
        NOT.W     D0
        MOVEA.L   (SP)+,A1
        BSET.B    D0,0(A1,D1.L)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; BitClr                                                                                    $00541A
;
; Clears the bit. The address is the same as BitTst.
;
; In:    4(SP)   the bit number, a long
;        8(SP)   the address of the first byte
; Out:   the bit clear. The arguments are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, Toolbox Utilities, BitClr
; Apple: QuickDraw/Classic/Util.m.a
;---------------------------------------------------------------------------------------------------
BitClr:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D1
        MOVE.W    D1,D0
        ASR.L     #$3,D1
        NOT.W     D0
        MOVEA.L   (SP)+,A1
        BCLR.B    D0,0(A1,D1.L)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; Random                                                                                    $00542C
;
; Returns a pseudorandom word from -32767 to 32767 and stores the new seed in
; randSeed. The seed is multiplied by 16807, and the product is reduced modulo
; 2^31-1. That modulus makes 2^31 congruent to 1, so the bits above bit 30 are
; added to the bits below them and no division is needed. The value returned is
; the low word of the new seed. When that word is $8000, the seed is kept and the
; word returned is 0.
;
; In:    (A5)     the address of thePort
;        randSeed the previous seed
;        4(SP)    the result word
; Out:   4(SP)    the word. randSeed is the new seed
; Uses:  D0-D2, A0
; Doc:   Inside Macintosh Vol I, QuickDraw, Random
; Apple: QuickDraw/Classic/Util.m.a
;---------------------------------------------------------------------------------------------------
Random:
        MOVEA.L   (A5),A0
        MOVE.W    #$41A7,D0                     ; 16807
        MULU.W    randSeed+2(A0),D0             ; 16807 times the low word
        MOVE.L    D0,D1
        CLR.W     D1
        SWAP      D1                            ; high half of that product
        MOVE.W    #$41A7,D2
        MULU.W    randSeed(A0),D2               ; 16807 times the high word
        ADD.L     D1,D2                         ; the product without its low 16 bits
        MOVE.L    D2,D1
        ADD.L     D1,D1                         ; with the SWAP, a shift of 15
        CLR.W     D1
        SWAP      D1                            ; the bits from bit 31 up
        ANDI.L    #$FFFF,D0                     ; bits 0-15
        SUBI.L    #$7FFFFFFF,D0                 ; subtract 2^31-1 before the add
        ANDI.L    #$7FFF,D2                     ; bits 16-30
        SWAP      D2
        ADD.L     D1,D2
        ADD.L     D2,D0                         ; the sum, minus 2^31-1
        BPL.S     RANDOM_UPDATE
        ADDI.L    #$7FFFFFFF,D0                 ; the sum had wrapped
RANDOM_UPDATE:
        MOVE.L    D0,randSeed(A0)
        CMPI.W    #$8000,D0
        BNE.S     RANDOM_UPDATE_NO
        CLR.W     D0                            ; -32768 becomes 0
RANDOM_UPDATE_NO:
        MOVE.W    D0,4(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; ForeColor                                                                                 $005480
;
; Stores the long at fgColor of the current port. 80 is the offset of fgColor.
;
; In:    4(SP)  the color, a long
; Out:   fgColor. The argument is removed
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, ForeColor
; Apple: QuickDraw/Classic/Util.m.a
;---------------------------------------------------------------------------------------------------
ForeColor:
        MOVEQ     #80,D0                        ; fgColor
        JMP       L_mPortLong(PC)

;---------------------------------------------------------------------------------------------------
; BackColor                                                                                 $005486
;
; Stores the long at bkColor of the current port. 84 is the offset of bkColor.
;
; In:    4(SP)  the color, a long
; Out:   bkColor. The argument is removed
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, BackColor
; Apple: QuickDraw/Classic/Util.m.a
;---------------------------------------------------------------------------------------------------
BackColor:
        MOVEQ     #84,D0                        ; bkColor
        JMP       L_mPortLong(PC)

;---------------------------------------------------------------------------------------------------
; ColorBit                                                                                  $00548C
;
; Stores the word at colrBit of the current port. 88 is the offset of colrBit.
; ColorMap tests that bit of fgColor and bkColor.
;
; In:    4(SP)  the bit number, a word
; Out:   colrBit. The argument is removed
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, ColorBit
; Apple: QuickDraw/Classic/Util.m.a
;---------------------------------------------------------------------------------------------------
ColorBit:
        MOVEQ     #88,D0                        ; colrBit
        JMP       L_mPortWord(PC)

;---------------------------------------------------------------------------------------------------
; BitMask                                                                                   $005492
;
; Returns the left-edge mask for the horizontal coordinate in D0. The low 4 bits
; select the pixel in the word. The result has that pixel and the pixels to its
; right set, so pixel 0 gives $FFFF and pixel 15 gives $0001. MASKTAB stores the
; opposite mask, and this routine complements it. DrawSlab, BitBlt and SeekRgn
; call BitMask with the left coordinate.
;
; In:    D0.W  the horizontal coordinate
; Out:   D0.W  the mask
; Uses:  D0
; Apple: QuickDraw/Classic/Util.m.a
;---------------------------------------------------------------------------------------------------
BitMask:
        ANDI.W    #$000F,D0
        ADD.W     D0,D0
        MOVE.W    MASKTAB(PC,D0.W),D0
        NOT.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; LeftMask                                                                                  $0054A0
;
; Returns the right-edge mask for the horizontal coordinate in D0. The mask has
; the pixels strictly to the left of that position set. Position 0 gives $0000
; and position 15 gives $FFFE. DrawSlab, BitBlt and SeekRgn call LeftMask with the
; right coordinate. The right coordinate of a run is the first pixel not included.
;
; In:    D0.W  the horizontal coordinate
; Out:   D0.W  the mask
; Uses:  D0
; Apple: QuickDraw/Classic/Util.m.a
;---------------------------------------------------------------------------------------------------
LeftMask:
        ANDI.W    #$000F,D0
        ADD.W     D0,D0
        MOVE.W    MASKTAB(PC,D0.W),D0
        RTS

;---------------------------------------------------------------------------------------------------
; LEFTMASK_CONT                                                                             $0054AC
;
; Returns the single-bit mask for the pixel in the low 4 bits of D0. Pixel 0 is
; $8000 and pixel 15 is $0001. DrawLine calls this for one pixel of a line.
;
; In:    D0.W  the horizontal coordinate
; Out:   D0.W  the mask
; Uses:  D0
;---------------------------------------------------------------------------------------------------
LEFTMASK_CONT:
        ANDI.W    #$000F,D0
        ADD.W     D0,D0
        MOVE.W    PIXTAB(PC,D0.W),D0
        RTS

;---------------------------------------------------------------------------------------------------
; MASKTAB                                                                                   $0054B8
;
; Sixteen words. Word n has the pixels strictly to the left of position n set.
;---------------------------------------------------------------------------------------------------
MASKTAB:
        DC.W      $0000,$8000,$C000,$E000,$F000,$F800,$FC00,$FE00
        DC.W      $FF00,$FF80,$FFC0,$FFE0,$FFF0,$FFF8,$FFFC,$FFFE

;---------------------------------------------------------------------------------------------------
; PIXTAB                                                                                    $0054D8
;
; Sixteen words, one bit each, from pixel 0 at the high bit down to pixel 15.
;---------------------------------------------------------------------------------------------------
PIXTAB:
        DC.W      $8000,$4000,$2000,$1000,$0800,$0400,$0200,$0100
        DC.W      $0080,$0040,$0020,$0010,$0008,$0004,$0002,$0001

;---------------------------------------------------------------------------------------------------
; PatExpand                                                                                 $0054F8
;
; Expands an 8-byte pattern into the 64-byte buffer at A1. patAlign.v, in its low
; 3 bits, rotates the pattern vertically: the 8 bytes are copied twice and the
; source starts that many bytes into the copy. D2 is a horizontal pixel offset.
; patAlign.h is added to it, and the low 3 bits are the rotate count for each row.
; D7.B is exclusive-ored into every pattern byte, so $FF inverts the pattern.
;
; patStretch of the port selects the shape of a row. 2 doubles each bit, through
; the STRETCH table. $FFFE, which is -2, writes a zero in front of each bit and
; then a row of zeros. Any other value repeats the 8 pixels four times across 4
; bytes, and copies rows 0 through 7 onto rows 8 through 15.
;
; In:    A0    the 8-byte pattern
;        A1    the 64-byte buffer
;        D2    the horizontal offset, in pixels
;        D7.B  the invert mask
;        (A5)  the address of thePort
; Out:   the buffer. A4 is restored
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Util.m.a
;---------------------------------------------------------------------------------------------------
PatExpand:
        LINK.W    A6,#-$10
        MOVE.L    A4,-(SP)
        MOVEA.L   (A5),A4
        MOVEQ     #7,D0
        AND.W     patAlign(A4),D0               ; patAlign.v, the low 3 bits
        BEQ.S     PATEXPAND_SKIP
        MOVE.L    (A0),-$10(A6)                 ; two copies of the 8 bytes
        MOVE.L    4(A0),-$C(A6)
        MOVE.L    (A0),-8(A6)
        MOVE.L    4(A0),-4(A6)
        LEA       -$10(A6),A0
        ADDA.W    D0,A0                         ; start this far into the pattern
PATEXPAND_SKIP:
        ADD.W     patAlign+h(A4),D2
        ANDI.W    #7,D2                         ; the horizontal rotate
        MOVEQ     #7,D1                         ; 8 rows
        MOVEA.L   (A4),A4                       ; the port
        MOVE.W    patStretch(A4),D0
        CMPI.W    #2,D0
        BEQ.S     NORMAL_CONT
        CMPI.W    #$FFFE,D0                     ; -2
        BEQ.S     DLOOP_CONT
NORMAL:
        MOVE.B    (A0)+,D0
        EOR.B     D7,D0
        ROL.B     D2,D0
        MOVE.B    D0,(A1)+                      ; the 8 pixels, four times
        MOVE.B    D0,(A1)+
        MOVE.W    -2(A1),(A1)+
        MOVE.L    -4(A1),$1C(A1)                ; the same row, 8 rows later
        DBF       D1,NORMAL
        BRA.S     PATEXPAND_DONE
NORMAL_CONT:
        CLR.W     D0
DLOOP:
        MOVE.B    (A0)+,D0
        EOR.B     D7,D0
        ROL.B     D2,D0
        MOVE.B    D0,-(SP)
        LSR.B     #4,D0
        MOVE.B    STRETCH(PC,D0.W),(A1)+        ; each bit becomes two bits
        MOVEQ     #15,D0
        AND.B     (SP)+,D0
        MOVE.B    STRETCH(PC,D0.W),(A1)+
        MOVE.W    -2(A1),(A1)+
        MOVE.L    -4(A1),(A1)+
        DBF       D1,DLOOP
        BRA.S     PATEXPAND_DONE
DLOOP_CONT:
        CLR.W     D0
THINLP:
        MOVE.B    (A0)+,D0
        EOR.B     D7,D0
        ROL.B     D2,D0
        MOVE.B    D0,-(SP)
        LSR.B     #4,D0
        MOVE.B    THINSTR(PC,D0.W),(A1)+        ; a zero before each bit
        MOVEQ     #15,D0
        AND.B     (SP)+,D0
        MOVE.B    THINSTR(PC,D0.W),(A1)+
        MOVE.W    -2(A1),(A1)+
        CLR.L     (A1)+                         ; the next row is white
        DBF       D1,THINLP
PATEXPAND_DONE:
        MOVEA.L   (SP)+,A4
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; STRETCH                                                                                   $0055A6
;
; Sixteen bytes, one for each nibble. Each bit of the nibble is written twice.
;---------------------------------------------------------------------------------------------------
STRETCH:
        DC.W      $0003,$0C0F
        DC.B      '03<?'
        DC.W      $C0C3,$CCCF,$F0F3,$FCFF

;---------------------------------------------------------------------------------------------------
; THINSTR                                                                                   $0055B6
;
; Sixteen bytes, one for each nibble. A zero is written before each bit.
;---------------------------------------------------------------------------------------------------
THINSTR:
        DC.W      $0001,$0405,$1011,$1415
        DC.B      '@ADEPQTU'

;---------------------------------------------------------------------------------------------------
; ColorMap                                                                                  $0055C6
;
; Adjusts a transfer mode and a pattern for the plane selected by colrBit. The two
; low bits of the mode are 0 copy, 1 or, 2 xor and 3 bic. The result replaces the
; arguments. The caller removes them.
;
; Copy uses both colors. Foreground 1 and background 0 leave the mode alone.
; Foreground 1 and background 1 set the mode to 8, patCopy, and the pattern to
; black. Foreground 0 and background 0 set the mode to $C, notPatCopy, and the
; pattern to black. Foreground 0 and background 1 toggle bit 2 of the mode, the
; bit that inverts a pattern mode. Or uses the foreground: a 0 bit turns or into
; bic by toggling bit 1. Bic uses the complement of the background and does the
; same toggle. Xor is left as it arrived.
;
; In:    4(SP)  the pattern pointer
;        8(SP)  the mode, a word
;        (A5)   the address of thePort
; Out:   4(SP)  the pattern pointer, or the black pattern
;        8(SP)  the mode
; Uses:  none
; Apple: QuickDraw/Classic/Util.m.a
;---------------------------------------------------------------------------------------------------
ColorMap:
        MOVEM.L   D0-D3/A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; the port
        MOVE.W    colrBit(A0),D2
        MOVE.W    $1C(SP),D3                    ; the mode, past the saved registers
        MOVEQ     #3,D0
        AND.W     D3,D0                         ; bits 0 and 1
        BEQ.S     COLORMAP_COPY
        CMPI.W    #2,D0
        BEQ.S     COLOROK                       ; xor
        BGT.S     BICMODE
        MOVE.L    fgColor(A0),D1
COLORMAP_SHARE:
        BTST.L    D2,D1
        BNE.S     COLOROK
        EORI.W    #2,D3                         ; or becomes bic, and bic becomes or
        BRA.S     NEWMODE
BICMODE:
        MOVE.L    bkColor(A0),D1
        NOT.L     D1
        BRA.S     COLORMAP_SHARE
COLORMAP_COPY:
        MOVE.L    fgColor(A0),D0
        MOVE.L    bkColor(A0),D1
        BTST.L    D2,D0
        BEQ.S     FORE0
        BTST.L    D2,D1
        BEQ.S     COLOROK                       ; foreground 1, background 0
        MOVE.W    #8,D3                         ; patCopy. Both bits are 1
USEPAT:
        MOVEA.L   (A5),A0
        LEA       black(A0),A0
        MOVE.L    A0,$18(SP)                    ; the pattern argument
        BRA.S     NEWMODE
FORE0:
        BTST.L    D2,D1
        BNE.S     INVMODE                       ; foreground 0, background 1
        MOVE.W    #$000C,D3                     ; notPatCopy. Both bits are 0
        BRA.S     USEPAT
INVMODE:
        EORI.W    #4,D3                         ; toggle the invert bit
NEWMODE:
        MOVE.W    D3,$1C(SP)
COLOROK:
        MOVEM.L   (SP)+,D0-D3/A0
        RTS

;---------------------------------------------------------------------------------------------------
; L_mPortWord                                                                               $005632
;
; Stores a word into the current port at the offset in D0. TextFont, TextMode,
; TextSize, ColorBit and GrafDevice come here.
;
; In:    D0.W   the offset of the field
;        4(SP)  the word, under the return address
; Out:   the field. The word is removed
; Uses:  A0, A1
;---------------------------------------------------------------------------------------------------
L_mPortWord:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; the port
        MOVE.W    (SP)+,0(A0,D0.W)
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; L_mPortLong                                                                               $00563E
;
; Stores a long into the current port at the offset in D0. ForeColor and
; BackColor come here.
;
; In:    D0.W   the offset of the field
;        4(SP)  the long, under the return address
; Out:   the field. The long is removed
; Uses:  A0, A1
;---------------------------------------------------------------------------------------------------
L_mPortLong:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    (SP)+,0(A0,D0.W)
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; GetPixel                                                                                  $00564A
;
; Returns 1 when the pixel is set and 0 when it is clear. h and v are global.
; The port's bitmap bounds are subtracted, the row is v times rowBytes, and the
; byte is h shifted right by 3. NOT.W makes pixel 0 the high bit. The cursor is
; hidden around the read. ShowCursor returns to the caller of GetPixel.
;
; The three instructions after that jump have no path to them.
;
; In:    4(SP)  v
;        6(SP)  h
;        8(SP)  the result byte
; Out:   the result byte, 1 or 0. h and v are removed
; Uses:  D0-D2, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, GetPixel
; Apple: QuickDraw/Classic/Util.m.a
;---------------------------------------------------------------------------------------------------
GetPixel:
        JSR       HideCursor(PC)
        MOVE.L    (SP)+,D2                      ; return to GetPixel's caller
        MOVEA.L   (A5),A1
        MOVEA.L   (A1),A1                       ; the port
        MOVE.W    (SP)+,D0                      ; v
        SUB.W     portBits+bounds+top(A1),D0
        MOVE.W    (SP)+,D1                      ; h
        SUB.W     portBits+bounds+left(A1),D1
        MULU.W    portBits+rowBytes(A1),D0
        MOVEA.L   portBits+baseAddr(A1),A1
        ADDA.L    D0,A1
        MOVE.W    D1,D0
        NOT.W     D0                            ; pixel 0 is the high bit
        LSR.W     #3,D1                         ; the byte in the row
        BTST.L    D0,0(A1,D1.W)
        SNE.B     (SP)
        NEG.B     (SP)                          ; 1 or 0
        MOVE.L    D2,-(SP)
        JMP       ShowCursor(PC)
        MOVEA.L   4(SP),A0                      ; no path reaches these three
        MOVE.L    (SP)+,(SP)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; StuffHex                                                                                  $005686
;
; Packs the hex digits of a Pascal string into successive bytes. The length is
; forced even, so a trailing odd digit is ignored. A digit above '9' is increased
; by 9 before the low nibble is kept, which turns 'A' and 'a' into 10.
;
; In:    4(SP)  the Pascal string
;        8(SP)  the destination
; Out:   the bytes. Both pointers are removed
; Uses:  D0-D2, A0, A1
; Doc:   Inside Macintosh Vol I, Toolbox Utilities, StuffHex
; Apple: QuickDraw/Classic/Util.m.a
;---------------------------------------------------------------------------------------------------
StuffHex:
        MOVEA.L   4(SP),A0                      ; the string
        MOVEA.L   8(SP),A1                      ; the destination
        MOVE.L    (SP),8(SP)                    ; the return, over the destination
        ADDQ.W    #8,SP
        MOVE.B    (A0)+,D2                      ; the length
        ANDI.W    #$00FE,D2                     ; an even number of digits
        BEQ.S     ENDHEX
HEXLOOP:
        BSR.S     NEXTHEX
        MOVE.B    D0,D1
        BSR.S     NEXTHEX
        LSL.B     #4,D1
        ADD.B     D0,D1
        MOVE.B    D1,(A1)+
        SUBQ.W    #2,D2
        BNE.S     HEXLOOP
ENDHEX:
        RTS

;---------------------------------------------------------------------------------------------------
; NEXTHEX                                                                                   $0056AE
;
; Reads the next character of the string in A0 and returns its hex value in D0.
; A character above '9' is increased by 9, then the low nibble is kept.
;
; In:    A0    the next character
; Out:   D0.B  the value, 0 through 15. A0 has advanced
; Uses:  D0
;---------------------------------------------------------------------------------------------------
NEXTHEX:
        MOVE.B    (A0)+,D0
        CMPI.B    #$39,D0                       ; '9'
        BLE.S     SMALL
        ADDI.B    #9,D0
SMALL:
        ANDI.B    #$0F,D0
        RTS

;---------------------------------------------------------------------------------------------------
; DrawSlab                                                                                  $0056C0
;
; Paints one horizontal run and returns through the mode loop selected by SlabMode.
; D1 is the left pixel and D2 is the right pixel, the first pixel not painted.
; A3 points at a rectangle. The run is clipped to its left and right. Nothing is
; drawn when the run is empty, when it starts at or past the right, or when it
; ends at or before the left.
;
; The left mask comes from BitMask and the right mask from LeftMask. Both row
; pointers advance to the word that contains the left pixel. D2 becomes the number
; of words from that word to the word that contains the right edge. The jump lands
; on the BGT of the mode loop. A right edge that falls on a word boundary has a
; right mask of 0, and the extra word is combined with that mask.
;
; The loop uses D6 as the pattern word. A2 walks a mask row and A1 walks the
; destination. On entry to the loop D1 is the left mask. After the first word the
; loop sets D1 to $FFFF, so later words are limited only by the mask row, and the
; last word is also limited by the right mask in D3.
;
; In:    D1    the left pixel
;        D2    the right pixel, exclusive
;        D6    the pattern word, for the mode loop
;        A0    the BGT of the mode loop, from SlabMode
;        A1    the destination row
;        A2    the mask row
;        A3    the clip rectangle
; Out:   the run painted, when the mode loop returns
; Uses:  D0-D3, A0-A2
; Apple: QuickDraw/Classic/Util.m.a
;---------------------------------------------------------------------------------------------------
DrawSlab:
        CMP.W     D2,D1
        BGE.S     DONESLAB                        ; left is at or past the right
        CMP.W     right(A3),D1
        BGE.S     DONESLAB
        CMP.W     left(A3),D1
        BGE.S     DRAWSLAB_RIGHTCLIP
        MOVE.W    left(A3),D1
DRAWSLAB_RIGHTCLIP:
        CMP.W     left(A3),D2
        BLE.S     DONESLAB
        CMP.W     right(A3),D2
        BLE.S     DRAWSLAB_BODY
        MOVE.W    right(A3),D2
DRAWSLAB_BODY:
        MOVE.W    D2,D0
        JSR       LeftMask(PC)
        MOVE.W    D0,D3                         ; the right-edge mask
        MOVE.W    D1,D0
        JSR       BitMask(PC)
        EXG       D0,D1                         ; D1 = the left-edge mask
        ASR.W     #3,D0
        ANDI.W    #$FFFE,D0                     ; the byte offset of the left word
        ADDA.W    D0,A1
        ADDA.W    D0,A2
        ASR.W     #3,D2
        ANDI.W    #$FFFE,D2
        SUB.W     D0,D2
        ASR.W     #1,D2                         ; words from the left word to the right
        JMP       (A0)
DONESLAB:
        RTS

;---------------------------------------------------------------------------------------------------
; SlabMode                                                                                  $00570C
;
; Points A0 at the transfer loop for the low 2 bits of D2. Bit 2 is the pattern
; invert, which the caller has already put into the mask PatExpand uses, so it is
; cleared here. 0 is copy, 1 is or, 2 is xor and 3 is bic.
;
; The table is four words, the distance from the table to the BGT of each loop.
; Those words are the bytes of the ORI instructions below. Each loop is entered
; at its BGT. D2 positive jumps to the body for a word that is not the last.
; D2 zero applies the right mask and falls into the body for the last word.
; D2 negative returns. The body then sets D1 to $FFFF and decrements D2.
;
; Copy writes the pattern into the bits the mask allows and leaves the other
; destination bits. Or, xor and bic combine the pattern with the mask, then OR,
; EOR, or complement-and-AND it into the destination. A 1 in the bic source
; clears the destination bit.
;
; In:    D2.W  the transfer mode
; Out:   A0    the BGT of the loop. D2 holds bits 0 and 1, doubled
; Uses:  A0
; Apple: QuickDraw/Classic/Util.m.a
;---------------------------------------------------------------------------------------------------
SlabMode:
        ANDI.W    #3,D2
        ADD.W     D2,D2
        LEA       SLABMODE_TBL(PC),A0
        ADDA.W    0(A0,D2.W),A0
        RTS
SLABMODE_TBL:
        ORI.B     #$2E,(A4)+                    ; copy $001C, or $002E
        ORI.W     #$0054,D0                     ; xor $0040, bic $0054
SLABMODE_HANDLERS:
        AND.W     D3,D1                         ; copy: the last word, with the right mask
SLAB_NEXT8:
        MOVE.W    D6,D0
        AND.W     (A2)+,D1
        AND.W     D1,D0                         ; pattern bits the mask allows
        NOT.W     D1
        AND.W     (A1),D1                       ; destination bits the mask leaves
        OR.W      D0,D1
        MOVE.W    D1,(A1)+
        MOVEQ     #-1,D1                        ; the next word is not the left edge
        SUBQ.W    #1,D2
        BGT.S     SLAB_NEXT8
        BEQ.S     SLABMODE_HANDLERS
        RTS
SLAB_END9:
        AND.W     D3,D1                         ; or: the last word
SLAB_NEXT9:
        AND.W     D6,D1
        AND.W     (A2)+,D1
        OR.W      D1,(A1)+
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2
        BGT.S     SLAB_NEXT9
        BEQ.S     SLAB_END9
        RTS
SLAB_END10:
        AND.W     D3,D1                         ; xor: the last word
SLAB_NEXT10:
        AND.W     D6,D1
        AND.W     (A2)+,D1
        EOR.W     D1,(A1)+
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2
        BGT.S     SLAB_NEXT10
        BEQ.S     SLAB_END10
        RTS
SLAB_END11:
        AND.W     D3,D1                         ; bic: the last word
SLAB_NEXT11:
        AND.W     D6,D1
        AND.W     (A2)+,D1
        NOT.W     D1
        AND.W     D1,(A1)+
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2
        BGT.S     SLAB_NEXT11
        BEQ.S     SLAB_END11
        RTS
