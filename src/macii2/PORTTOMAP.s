; PORTTOMAP.s
; Finds the bitmap or the pixel map of a port. BITSTOMAP does this for the address of a bitmap
; $01E8FC-$01E912
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PORTTOMAP                                                                                 $01E8FC
;
; Finds the bitmap or the pixel map of a port. The code continues in BITSTOMAP. Thus the caller does
; not have to know the kind of the port.
;
; In:    A0.L  the port
; Out:   A0.L  the address of its BitMap or PixMap record
; Uses:  A0
; Apple: QuickDraw/ColorAsm.a:113-125
;---------------------------------------------------------------------------------------------------
PORTTOMAP:
        ADDQ.W    #portBits,A0

;---------------------------------------------------------------------------------------------------
; BITSTOMAP                                                                                 $01E8FE
;
; Finds the real bitmap or pixel map from an address that a program gives as a BitMap. The 2 highest
; bits of the word at 4 (rowBytes) tell what is there:
;
;     bit 15 = 0             a BitMap
;     bit 15 = 1, bit 14 = 0  a PixMap. In a PixMap, pmNewFlag is bit 15
;     both = 1               the field portBits of a color port. The PixMap is behind the handle at
;     0
;
; The third case lets a program use CopyBits with portBits of a color port, and with old code that
; does not know about color ports.
;
; In:    A0.L  the address
; Out:   A0.L  the address of a BitMap or a PixMap record. The memory for a PixMap in a handle can
;              move
; Uses:  A0
; Apple: QuickDraw/ColorAsm.a:127-143
;---------------------------------------------------------------------------------------------------
BITSTOMAP:
        TST.W     rowBytes(A0)
        BPL.S     BITSTOMAP.GOTBITMAP           ; a BitMap
        BTST      #isCPort,rowBytes(A0)         ; BTST in memory uses only 3 bits of the number: bit 6 of the high byte
        BEQ.S     BITSTOMAP.GOTBITMAP           ; a PixMap
        MOVEA.L   (A0),A0                       ; the handle of the PixMap
        MOVEA.L   (A0),A0                       ; its address
BITSTOMAP.GOTBITMAP:
        RTS
