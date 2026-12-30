; StdBits.s
; The standard routine for CopyBits with the current port as the destination
; $0243D8-$024554
;
; The start of StdPoly.s also tells about this file.
;
; FAULTS. StdBits has faults.

;---------------------------------------------------------------------------------------------------
; StdBits                                                                                   $0243D8
;
; The standard routine for CopyBits with the current port as the destination. It records the bits in
; the open picture and draws them with StretchBits.
;
; The picture gets only the part of the source that is in srcRect, in full bytes. If a row has 8
; bytes or more, PackBits packs it first.
;
; There is a fault for rows of 252 bytes or more. StdBits writes the size of each packed row as 1
; byte. But the size is a word for DrawPicture, if rowBytes is more than 250 (GETPM1DEEP). Then it
; reads incorrect data from there on. If the packed row is longer than 256 bytes, _PackBits also
; writes after the end of the buffer on the stack. A system patch corrects this
; (AllB&WQDPatch.a:1217-1410).
;
; PROCEDURE StdBits(srcBits: BitMap; srcRect, dstRect: Rect; mode: INTEGER; maskRgn: RgnHandle)
;
; In:    18(SP).L  address of srcBits
;        14(SP).L  address of srcRect
;        10(SP).L  address of dstRect
;        8(SP).W   mode
;        4(SP).L   maskRgn, or NIL
;        (A5).L    address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Bitmaps.m.a:36-203
;---------------------------------------------------------------------------------------------------
StdBits:
        LINK.W    A6,#-sbDstPtr
        MOVEM.L   D3-D7/A2-A4,-(SP)
        JSR       CheckPic(PC)                  ; A4 = QuickDraw globals, A3 = the port
        BLE.W     StdBits.NOTPIC                ; no open picture, or pnVis is less than -1
        MOVEQ     #8,D6                         ; size of a Rect, also the smallest row for PackBits
        ; Make a BitMap for the part of the source in srcRect. A3 = address of its first byte, D4 =
        ; rowBytes of the source.
        MOVEA.L   stbSrcBits(A6),A0
        LEA       -sbBits(A6),A1
        MOVEA.L   (A0),A3                       ; baseAddr
        MOVE.W    rowBytes(A0),D4
        MOVE.L    bounds(A0),bounds(A1)
        MOVE.L    bounds+botRight(A0),bounds+botRight(A1)
        MOVEA.L   stbSrcRect(A6),A0
        MOVE.W    (A0),D0                       ; top
        SUB.W     bounds+top(A1),D0
        BLE.S     StdBits.topOk                 ; srcRect starts at the top of the source or above
        ADD.W     D0,bounds+top(A1)
        MULU.W    D4,D0                         ; bytes in the rows above srcRect
        ADDA.L    D0,A3
StdBits.topOk:
        MOVE.W    bottom(A0),D0
        CMP.W     bounds+bottom(A1),D0
        BGE.S     StdBits.BOTOK                 ; srcRect goes to the bottom of the source or below
        MOVE.W    D0,bounds+bottom(A1)
StdBits.BOTOK:
        MOVE.W    left(A0),D0
        SUB.W     bounds+left(A1),D0
        BLE.S     StdBits.leftOk                ; srcRect starts at the left of the source or before
        LSR.W     #3,D0                         ; full bytes to the left of srcRect
        ADDA.W    D0,A3
        LSL.W     #3,D0                         ; pixels
        ADD.W     D0,bounds+left(A1)
StdBits.leftOk:
        MOVE.W    right(A0),D0
        SUB.W     bounds+left(A1),D0
        ADDQ.W    #7,D0                         ; width from the new left side, up to a full byte
        LSR.W     #3,D0
        LSL.W     #3,D0
        ADD.W     bounds+left(A1),D0
        CMP.W     bounds+right(A1),D0
        BGE.S     StdBits.rightOk               ; srcRect goes to the right side of the source or after it
        MOVE.W    D0,bounds+right(A1)
        ; Calculate the new rowBytes, an even number. A fault: the unsigned shift makes a large
        ; positive number from a negative width, thus BLE does not find it. This occurs if srcRect
        ; is 16 pixels or more to the left of the source, or 16 to 23 pixels or more to the right of
        ; it (the left side first moves to the start of a byte). PackBits then packs a row of 4096
        ; bytes or more into the buffer of 256 bytes on the stack, and can write over the return
        ; address.
        ; If rows are between srcRect and the source, the number of rows is negative, and DBF
        ; counts more than 32767 rows.
StdBits.rightOk:
        MOVE.W    bounds+right(A1),D5
        SUB.W     bounds+left(A1),D5
        ADDI.W    #$F,D5
        LSR.W     #4,D5                         ; number of words
        BLE.W     StdBits.BITSOK                ; no width: do not record
        ADD.W     D5,D5
        MOVE.W    D5,rowBytes(A1)
        ; Write the opcode: $90 = bits with rectangles, plus 1 with a mask region, plus 8 with
        ; packed rows.
        MOVE.B    #opBitsRect,-(SP)
        TST.L     stbMaskRgn(A6)
        BEQ.S     StdBits.NOTRGN
        ADDQ.B    #1,(SP)
StdBits.NOTRGN:
        CMP.W     D6,D5                         ; rows of less than 8 bytes?
        BLT.S     StdBits.NOPACK                ; yes: do not pack
        ADDQ.B    #8,(SP)
StdBits.NOPACK:
        JSR       PutPicByte(PC)                ; the opcode
        ; Write rowBytes and bounds, the 2 rectangles, the mode and the mask region.
        PEA       rowBytes-sbBits(A6)
        MOVE.W    #$A,-(SP)
        JSR       PutPicData(PC)
        MOVE.L    stbSrcRect(A6),-(SP)
        MOVE.W    D6,-(SP)
        JSR       PutPicData(PC)
        MOVE.L    stbDstRect(A6),-(SP)
        MOVE.W    D6,-(SP)
        JSR       PutPicData(PC)
        MOVE.W    stbMode(A6),-(SP)
        JSR       PutPicWord(PC)
        TST.L     stbMaskRgn(A6)
        BEQ.S     StdBits.NOMASK
        MOVE.L    stbMaskRgn(A6),-(SP)
        JSR       PutPicRgn(PC)                 ; the data of the region
StdBits.NOMASK:
        LEA       -sbBits(A6),A2
        MOVE.W    bounds+bottom(A2),D7
        SUB.W     bounds+top(A2),D7             ; D7 = number of rows
        CMP.W     D6,D5
        BLT.S     StdBits.START2                ; rows of less than 8 bytes: do not pack
        BRA.S     StdBits.START1
        ; Pack each row and write it, with its packed size in the byte before it.
StdBits.MORE1:
        MOVE.L    A3,-sbSrcPtr(A6)
        LEA       -sbPackBuf(A6),A0
        MOVE.L    A0,-sbDstPtr(A6)
        PEA       -sbSrcPtr(A6)
        PEA       -sbDstPtr(A6)                 ; PackBits moves this address to the end
        MOVE.W    D5,-(SP)                      ; number of bytes
        _PackBits                               ; the trap: PACKBITS packs at most 127 bytes in one part
        MOVE.L    -sbDstPtr(A6),D6
        LEA       -sbPackBuf(A6),A0
        SUB.L     A0,D6                         ; packed size
        MOVE.B    D6,-(SP)                      ; the size, 1 byte: the fault
        JSR       PutPicByte(PC)
        PEA       -sbPackBuf(A6)
        MOVE.W    D6,-(SP)
        JSR       PutPicData(PC)
        ADDA.W    D4,A3                         ; next row of the source
StdBits.START1:
        DBF       D7,StdBits.MORE1              ; count the rows
        BRA.S     StdBits.BITSOK
        ; Write each row without a change.
StdBits.MORE2:
        MOVE.L    A3,-(SP)
        MOVE.W    D5,-(SP)
        JSR       PutPicData(PC)
        ADDA.W    D4,A3                         ; next row of the source
StdBits.START2:
        DBF       D7,StdBits.MORE2              ; the next row
StdBits.BITSOK:
        MOVEA.L   (A4),A3                       ; A3 = the port again
        ; Draw the bits in the port.
StdBits.NOTPIC:
        TST.W     pnVis(A3)
        BLT.S     StdBits.GOHOME                ; the pen is hidden
        MOVE.L    stbSrcBits(A6),-(SP)
        PEA       portBits(A3)                  ; dstBits
        MOVE.L    stbSrcRect(A6),-(SP)
        MOVE.L    stbDstRect(A6),-(SP)
        MOVE.W    stbMode(A6),-(SP)
        MOVE.L    clipRgn(A3),-(SP)
        MOVE.L    visRgn(A3),-(SP)
        MOVE.L    stbMaskRgn(A6),-(SP)
        BNE.S     StdBits.MASKOK
        MOVE.L    wideOpen(A4),(SP)             ; no mask: a region without limits
StdBits.MASKOK:
        JSR       StretchBits(PC)
StdBits.GOHOME:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$12,SP                       ; remove the arguments
        JMP       (A0)
