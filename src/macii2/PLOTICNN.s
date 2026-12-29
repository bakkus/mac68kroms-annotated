; PLOTICNN.s
; Draws an icon with its mask into a rectangle of the current port
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PLOTICNN
;
; Draws an icon with its mask into a rectangle of the current port. It makes 2 BitMaps on the stack
; and calls _CopyMask. Thus it operates for each number of bits per pixel.
;
; In:    4(SP).L  the icon: 128 bytes for the picture, and then 128 bytes for the mask
;        8(SP).L  the address of the rectangle
;        A5.L     the QuickDraw globals, with an open port
; Out:   none. The routine removes the arguments
; Uses:  D0-D2, A0, A1 in the Mac II. A0, A1 in the Portable
;---------------------------------------------------------------------------------------------------
PLOTICNN:
        LINK.W    A6,#0
        MOVEA.L   8(A6),A0                      ; the icon
        MOVEA.L   (A5),A1                       ; A0 is still the icon
        MOVEA.L   (A1),A1                       ; A1 = the current port
        ; The BitMap of the picture, from its end to its start.
        MOVE.L    #$200020,-(SP)                ; bounds: bottom 32, right 32
        CLR.L     -(SP)                         ; bounds: top 0, left 0
        MOVE.W    #4,-(SP)                      ; rowBytes
        MOVE.L    A0,-(SP)                      ; baseAddr
        ; The BitMap of the mask.
        MOVE.L    #$200020,-(SP)
        CLR.L     -(SP)
        MOVE.W    #4,-(SP)
        PEA       $80(A0)                       ; the mask comes after the 128 bytes of the picture
        PEA       picBits(A6)                   ; the source
        PEA       picMask(A6)                   ; the mask
        PEA       portBits(A1)                  ; the destination: the port
        PEA       picBits+bounds(A6)            ; the source rectangle
        PEA       picMask+bounds(A6)            ; the rectangle of the mask
        MOVE.L    $C(A6),-(SP)                  ; the destination rectangle
        _CopyMask
        ADDA.W    #$1C,SP                       ; removes the BitMaps
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDQ.W    #8,SP                         ; removes the arguments
        JMP       (A0)
