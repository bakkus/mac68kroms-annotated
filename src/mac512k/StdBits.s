; StdBits.s
; CopyBits
; $009A1E-$009E2C
;
; StdBits is the standard bitsProc. An open picture records the part of
; the source that srcRect covers, in whole bytes. A row of 8 bytes or
; more is packed. StretchBits then draws into the current port, through
; clipRgn, visRgn and the mask.
;
; CopyBits is the trap. The cursor is hidden when the source is the
; screen, so the copy does not pick it up. The destination is drawn by
; bitsProc, or by StdBits, when it is the port's bitmap. That is the
; path that records a picture. Any other destination goes to StretchBits
; with no picture, and with wideOpen where a port would use clipRgn and
; visRgn.
;
; ScrollRect shifts the port's pixels by dh and dv. updateRgn receives
; the area the shift uncovers, and that area is filled with bkPat. The
; shift is not recorded in a picture.
;
; PackBits packs one row and UnpackBits restores it. Three or more equal
; bytes become a count and a value. The other bytes stay in groups, with
; a count in front of each group. The count is one byte.
;
; Doc:   Inside Macintosh Vol I, QuickDraw, Bit Transfer Operations
; Apple: QuickDraw/Classic/Bitmaps.m.a

;---------------------------------------------------------------------------------------------------
; StdBits                                                                                   $009A1E
;
; Records CopyBits, then draws it. CheckPic returns N or Z when the
; picture records nothing. It leaves the port in A3 and the globals in A4.
;
; The recorded bitmap drops the rows above srcRect and the whole bytes
; to its left. The right edge moves out to the byte that contains
; srcRect. The opcode is $90. Bit 3 is set when a row has 8 bytes or
; more, which makes $98 and packs each row. A mask is written after the
; mode, but that path stores $90 as well, so the low 3 bits stay clear.
; Playback reads a region only when those bits are not zero.
;
; LSR makes a large row size from a negative width, and the test for no
; width does not catch it. The packed length is one byte, and the buffer
; on the stack has 256 bytes.
;
; In:    stbSrcBits(A6)  the source bitmap
;        stbSrcRect(A6)  the source rectangle
;        stbDstRect(A6)  the destination rectangle
;        stbMode(A6)     the transfer mode
;        stbMaskRgn(A6)  the mask, or NIL
; Out:   the arguments are removed
; Uses:  D0-D2, A0, A1. D3-D7 and A2-A4 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Bit Transfer Operations
; Apple: QuickDraw/Classic/Bitmaps.m.a
;---------------------------------------------------------------------------------------------------
StdBits:
        LINK.W    A6,#-sbDstPtr                 ; through the PackBits destination
        MOVEM.L   D3-D7/A2-A4,-(SP)
        JSR       CheckPic(PC)                  ; N or Z: record nothing. A3 port, A4 globals
        BLE.W     STDBITS_NOTPIC
        MOVEA.L   stbSrcBits(A6),A0
        LEA       -sbBits(A6),A1                ; bitmap of the part the picture gets
        MOVEA.L   baseAddr(A0),A3
        MOVE.W    rowBytes(A0),D4               ; source rowBytes. The copy may be shorter
        MOVE.L    bounds(A0),bounds(A1)
        MOVE.L    bounds+botRight(A0),bounds+botRight(A1)
        MOVEA.L   stbSrcRect(A6),A0
        MOVE.W    top(A0),D0
        SUB.W     bounds+top(A1),D0
        BLE.S     NXTHOR_CONT_3                 ; srcRect starts at the top of the source, or above
        ADD.W     D0,bounds+top(A1)
        MULU.W    D4,D0                         ; bytes in the rows above srcRect
        ADDA.L    D0,A3
NXTHOR_CONT_3:
        MOVE.W    bottom(A0),D0
        CMP.W     bounds+bottom(A1),D0
        BGE.S     BOTOK                         ; srcRect reaches the bottom, or goes below it
        MOVE.W    D0,bounds+bottom(A1)
BOTOK:
        MOVE.W    left(A0),D0
        SUB.W     bounds+left(A1),D0
        BLE.S     LEFTOK                        ; srcRect starts at the left, or before it
        LSR.W     #3,D0                         ; whole bytes to the left of srcRect
        ADDA.W    D0,A3
        LSL.W     #3,D0
        ADD.W     D0,bounds+left(A1)            ; the byte that contains the left edge
LEFTOK:
        MOVE.W    right(A0),D0
        SUB.W     bounds+left(A1),D0
        ADDQ.W    #7,D0                         ; round the right edge up to a byte
        LSR.W     #3,D0
        LSL.W     #3,D0
        ADD.W     bounds+left(A1),D0
        CMP.W     bounds+right(A1),D0
        BGE.S     LEFTOK_NORECT                 ; srcRect reaches the right side, or passes it
        MOVE.W    D0,bounds+right(A1)
LEFTOK_NORECT:
        MOVE.W    bounds+right(A1),D5
        SUB.W     bounds+left(A1),D5
        ADDI.W    #$000F,D5                     ; round the width up to a word
        LSR.W     #4,D5                         ; words. Logical, so a negative width looks large
        BLE.W     NOPACK_EXIT                   ; no width: record nothing
        ADD.W     D5,D5                         ; rowBytes of the recorded bitmap
        MOVE.W    D5,rowBytes(A1)
        MOVE.B    #opBitsRect,-(SP)             ; $90. Bit 3 will mean packed rows
        TST.L     stbMaskRgn(A6)
        BEQ.S     LEFTOK_NORECT_NOPIC
        MOVE.B    #opBitsRect,(SP)              ; a mask does not set the region bit
LEFTOK_NORECT_NOPIC:
        CMPI.W    #8,D5
        BLT.S     NOPACK                        ; under 8 bytes: the rows stay plain
        ADDQ.B    #8,(SP)                       ; $98: each row is packed
NOPACK:
        JSR       PutPicByte(PC)                ; the opcode
        PEA       rowBytes-sbBits(A6)           ; rowBytes and bounds, no baseAddr
        MOVE.W    #$000A,-(SP)
        JSR       PutPicData(PC)
        MOVE.L    stbSrcRect(A6),-(SP)
        MOVE.W    #8,-(SP)                      ; the source rectangle
        JSR       PutPicData(PC)
        MOVE.L    stbDstRect(A6),-(SP)
        MOVE.W    #8,-(SP)                      ; the destination rectangle
        JSR       PutPicData(PC)
        MOVE.W    stbMode(A6),-(SP)
        JSR       PutPicWord(PC)
        TST.L     stbMaskRgn(A6)
        BEQ.S     NOPACK_SETUP
        MOVE.L    stbMaskRgn(A6),-(SP)
        JSR       PutPicRgn(PC)                 ; the region, though the opcode does not name it
NOPACK_SETUP:
        LEA       -sbBits(A6),A2
        MOVE.W    bounds+bottom(A2),D7
        SUB.W     bounds+top(A2),D7             ; rows. Negative makes DBF run for a long time
        CMPI.W    #8,D5
        BLT.S     STDBITS_RAWROW_TEST
        BRA.S     STDBITS_PACKROW_TEST          ; the test is first, so the count is the height
NOPACK_PACK_LOOP:
        MOVE.L    A3,-sbSrcPtr(A6)
        LEA       -sbPackBuf(A6),A0             ; 256 bytes for one packed row
        MOVE.L    A0,-sbDstPtr(A6)
        PEA       -sbSrcPtr(A6)
        PEA       -sbDstPtr(A6)                 ; PackBits leaves this on the first free byte
        MOVE.W    D5,-(SP)
        JSR       PackBits(PC)
        MOVE.L    -sbDstPtr(A6),D6
        LEA       -sbPackBuf(A6),A0
        SUB.L     A0,D6                         ; packed size. The picture gets the low byte
        MOVE.B    D6,-(SP)
        JSR       PutPicByte(PC)
        PEA       -sbPackBuf(A6)
        MOVE.W    D6,-(SP)
        JSR       PutPicData(PC)
        ADDA.W    D4,A3                         ; the next source row
STDBITS_PACKROW_TEST:
        DBF       D7,NOPACK_PACK_LOOP
        BRA.S     NOPACK_EXIT
NOPACK_NOPACK_LOOP:
        MOVE.L    A3,-(SP)
        MOVE.W    D5,-(SP)                      ; one plain row
        JSR       PutPicData(PC)
        ADDA.W    D4,A3
STDBITS_RAWROW_TEST:
        DBF       D7,NOPACK_NOPACK_LOOP
NOPACK_EXIT:
        MOVEA.L   (A4),A3                       ; the port again
STDBITS_NOTPIC:
        TST.W     pnVis(A3)
        BLT.S     STDBITS_NOTPIC_EXIT           ; the pen is hidden
        MOVE.L    stbSrcBits(A6),-(SP)
        PEA       portBits(A3)                  ; the destination is the port
        MOVE.L    stbSrcRect(A6),-(SP)
        MOVE.L    stbDstRect(A6),-(SP)
        MOVE.W    stbMode(A6),-(SP)
        MOVE.L    clipRgn(A3),-(SP)
        MOVE.L    visRgn(A3),-(SP)
        MOVE.L    stbMaskRgn(A6),-(SP)
        BNE.S     STDBITS_NOTPIC_EMPTY
        MOVE.L    wideOpen(A4),(SP)             ; no mask: a region with no limit
STDBITS_NOTPIC_EMPTY:
        JSR       StretchBits(PC)
STDBITS_NOTPIC_EXIT:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$0012,SP                     ; bitmap, two rectangles, mode and mask
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; CopyBits                                                                                  $009BA4
;
; Hides the cursor when the source is the screen, then draws. The
; destination is treated as the port when its baseAddr, and the top left
; of its bounds, match portBits. The bottom right is not compared.
; bitsProc draws that case, or StdBits when grafProcs is nil, and the
; picture is recorded there. Any other bitmap goes to StretchBits, with
; wideOpen for the clip and the vis region.
;
; In:    cbSrcBits(A6), cbDstBits(A6)  the bitmaps
;        cbSrcRect(A6), cbDstRect(A6)  the rectangles
;        cbMode(A6)                    the transfer mode
;        cbMaskRgn(A6)                 the mask, or NIL
;        (A5)                          the globals
; Out:   the arguments are removed. The cursor returns if the source
;        was the screen
; Uses:  D0, A0, A1, A3. D6, D7 and A2-A4 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Bit Transfer Operations
; Apple: QuickDraw/Classic/Bitmaps.m.a
;---------------------------------------------------------------------------------------------------
CopyBits:
        LINK.W    A6,#0
        MOVEM.L   D6-D7/A2-A4,-(SP)
        MOVEA.L   (A5),A4                       ; the globals
        MOVEA.L   (A4),A3                       ; the port
        MOVEA.L   cbSrcBits(A6),A2
        MOVE.L    baseAddr(A2),D7
        MOVE.L    screenBits(A4),D6             ; screenBits.baseAddr
        CMP.L     D6,D7
        BNE.S     STDBITS_NOTPIC_NO             ; the source is not the screen
        MOVE.L    cbSrcRect(A6),-(SP)
        MOVE.L    bounds(A2),-(SP)
        JSR       ShieldCursor(PC)              ; the cursor must not be copied
STDBITS_NOTPIC_NO:
        MOVEA.L   cbDstBits(A6),A1
        MOVE.L    portBits(A3),D0               ; portBits.baseAddr
        CMP.L     baseAddr(A1),D0
        BNE.S     NOTPORT
        MOVE.L    portBits+bounds(A3),D0        ; top and left of the port
        CMP.L     bounds(A1),D0
        BEQ.S     CallBits                      ; the destination is the port's bitmap
NOTPORT:
        MOVE.L    A2,-(SP)                      ; source bitmap
        MOVE.L    A1,-(SP)                      ; destination bitmap, not the port
        MOVE.L    cbSrcRect(A6),-(SP)
        MOVE.L    cbDstRect(A6),-(SP)
        MOVE.W    cbMode(A6),-(SP)
        MOVE.L    wideOpen(A4),-(SP)            ; no clip region
        MOVE.L    (SP),-(SP)                    ; no vis region
        MOVE.L    cbMaskRgn(A6),-(SP)
        BNE.S     NOTPORT_EMPTY
        MOVE.L    wideOpen(A4),(SP)             ; no mask either
NOTPORT_EMPTY:
        JSR       StretchBits(PC)
        BRA.S     CALLBITS_RETURN
CallBits:
        MOVE.L    A2,-(SP)                      ; StdBits takes no destination bitmap
        MOVE.L    cbSrcRect(A6),-(SP)
        MOVE.L    cbDstRect(A6),-(SP)
        MOVE.W    cbMode(A6),-(SP)
        MOVE.L    cbMaskRgn(A6),-(SP)
        MOVE.L    grafProcs(A3),D0
        LEA       StdBits(PC),A0
        BEQ.S     CALLBITS_USESTD               ; no proc record
        MOVEA.L   D0,A0
        MOVEA.L   bitsProc(A0),A0
CALLBITS_USESTD:
        JSR       (A0)
CALLBITS_RETURN:
        CMP.L     D6,D7
        BNE.S     NOTPORT_NO                    ; the source was not the screen
        JSR       ShowCursor(PC)
NOTPORT_NO:
        MOVEM.L   (SP)+,D6-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$0016,SP                     ; two bitmaps, two rectangles, mode, mask
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; ScrollRect                                                                                $009C40
;
; Moves the pixels of one rectangle in the current port. Only the part
; that is also in visRgn and clipRgn moves. updateRgn becomes the part
; of that area that the move does not cover, and a second RgnBlt fills
; it with bkPat in patCopy. Nothing is recorded in a picture.
;
; A hidden pen, or dh and dv both zero, leaves updateRgn empty.
;
; In:    srDstRect(A6)    the rectangle
;        srDhDv(A6)       dv in the high word, dh in the low word
;        srUpdateRgn(A6)  the region that receives the uncovered area
; Out:   updateRgn is filled in. The arguments are removed
; Uses:  D0, A0, A1. D6, D7, A3 and A4 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Bit Transfer Operations
; Apple: QuickDraw/Classic/Bitmaps.m.a
;---------------------------------------------------------------------------------------------------
ScrollRect:
        LINK.W    A6,#-srSrcRect                ; the rectangle the pixels come from
        MOVEM.L   D6-D7/A3-A4,-(SP)
        MOVEA.L   (A5),A4                       ; the globals
        MOVEA.L   (A4),A3                       ; the port
        TST.W     pnVis(A3)
        BLT.W     NOTPORT_EXIT                  ; the pen is hidden
        TST.L     srDhDv(A6)
        BEQ.W     NOTPORT_EXIT                  ; no distance
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        MOVE.L    (SP)+,D7                      ; the area that may change
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        MOVE.L    (SP)+,D6                      ; that area after the move
        MOVE.L    D7,-(SP)
        MOVE.L    srDstRect(A6),-(SP)
        JSR       RectRgn(PC)
        MOVE.L    D7,-(SP)
        MOVE.L    visRgn(A3),-(SP)
        MOVE.L    D7,-(SP)
        JSR       SectRgn(PC)
        MOVE.L    D7,-(SP)
        MOVE.L    clipRgn(A3),-(SP)
        MOVE.L    D7,-(SP)
        JSR       SectRgn(PC)                   ; D7 is the visible part of the rectangle
        MOVE.L    D7,-(SP)
        MOVE.L    D6,-(SP)
        JSR       CopyRgn(PC)
        MOVE.L    D6,-(SP)
        MOVE.L    srDhDv(A6),-(SP)              ; dh and dv, the two arguments of OfsetRgn
        JSR       OfsetRgn(PC)                  ; D6 is where those pixels go
        MOVEA.L   srDstRect(A6),A0
        MOVE.L    (A0)+,-srSrcRect(A6)
        MOVE.L    (A0)+,-srSrcRect+botRight(A6)
        MOVE.L    srDhDv(A6),D0
        SUB.W     D0,-srSrcRect+left(A6)        ; back by dh: the source of the moved pixels
        SUB.W     D0,-srSrcRect+right(A6)
        SWAP      D0                            ; dv
        SUB.W     D0,-srSrcRect+top(A6)
        SUB.W     D0,-srSrcRect+bottom(A6)
        MOVE.L    D7,-(SP)
        MOVE.L    D6,-(SP)
        MOVE.L    srUpdateRgn(A6),-(SP)
        JSR       DiffRgn(PC)                   ; uncovered: the old area minus the shifted area
        MOVE.L    srDstRect(A6),-(SP)
        MOVE.L    portBits+bounds(A3),-(SP)
        JSR       ShieldCursor(PC)
        PEA       portBits(A3)                  ; source and destination are the port
        MOVE.L    (SP),-(SP)
        PEA       -srSrcRect(A6)
        MOVE.L    srDstRect(A6),-(SP)
        CLR.W     -(SP)                         ; srcCopy
        CLR.L     -(SP)                         ; no pattern
        MOVE.L    D6,-(SP)                      ; where the pixels land
        MOVE.L    D7,-(SP)                      ; where they started
        MOVE.L    wideOpen(A4),-(SP)            ; no third region
        JSR       RgnBlt(PC)
        PEA       portBits(A3)
        MOVE.L    (SP),-(SP)
        MOVE.L    srDstRect(A6),-(SP)
        MOVE.L    (SP),-(SP)                    ; fill inside the same rectangle
        MOVE.W    #patCopy,-(SP)
        PEA       bkPat(A3)
        MOVE.L    srUpdateRgn(A6),-(SP)
        MOVE.L    wideOpen(A4),-(SP)
        MOVE.L    (SP),-(SP)
        JSR       RgnBlt(PC)                    ; the uncovered area gets the background
        JSR       ShowCursor(PC)
        MOVE.L    D7,-(SP)
        JSR       DisposRgn(PC)
        MOVE.L    D6,-(SP)
        JSR       DisposRgn(PC)
        BRA.S     SCROLLRECT_EXIT
NOTPORT_EXIT:
        MOVE.L    srUpdateRgn(A6),-(SP)
        JSR       SetEmptyRgn(PC)               ; nothing moved, so nothing is uncovered
SCROLLRECT_EXIT:
        MOVEM.L   (SP)+,D6-D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP                     ; rectangle, dh and dv, update region
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PackBits                                                                                  $009D42
;
; Packs one row. Three or more equal bytes become a count and the value.
; The other bytes are copied in groups, and each group has a count in
; front of it. A count from 0 to 127 means that many bytes plus one
; follow. A count from -1 to -127 means the next byte is written one
; minus the count times.
;
; The count is one byte, and a row longer than 127 is not split. Up to
; two bytes past the source are read. They do not change what UnpackBits
; writes back. A negative byte count still advances the source pointer,
; by that word taken without a sign.
;
; In:    $E(A6)  address of the source pointer
;        $A(A6)  address of the destination pointer
;        8(A6)   the number of bytes
; Out:   the source pointer is moved. The destination pointer is the
;        first free byte. The arguments are removed
; Uses:  D0-D2, A0, A1. A2 is restored
; Doc:   Inside Macintosh Vol I, Toolbox Utilities
; Apple: QuickDraw/Classic/Bitmaps.m.a
;---------------------------------------------------------------------------------------------------
PackBits:
        LINK.W    A6,#0
        MOVE.L    A2,-(SP)
        MOVEA.L   $E(A6),A0
        MOVEA.L   (A0),A0                       ; the source
        MOVEA.L   $A(A6),A1
        MOVEA.L   (A1),A1                       ; the destination
        MOVE.W    8(A6),D1
        SUBQ.W    #1,D1                         ; bytes still to read after the current one
        BLT.S     ENDFILL_EXIT                  ; no bytes
        MOVE.B    (A0)+,D0                      ; the current byte
        BRA.S     START
FILLOP:
        MOVE.B    -1(A0),D0                     ; the run ended. This byte starts the next group
        SUB.W     A0,D2
        ADDQ.W    #1,D2                         ; one minus the number of equal bytes
        MOVE.B    D2,(A2)
START:
        MOVE.W    A0,D2                         ; low word: where this group started, plus one
        MOVEA.L   A1,A2                         ; A2 points at the group's count
        CLR.B     (A1)+                         ; the count is filled in when the group ends
        CMP.B     (A0),D0
        BNE.S     START_LOOP                    ; the next byte differs
        CMP.B     1(A0),D0
        BNE.S     START_LOOP                    ; only two are equal, so this stays a copy
        BRA.S     COPYOP_LOOP                   ; three are equal: a run
START_LOOP_READ:
        MOVE.B    (A0)+,D0
        CMP.B     (A0),D0
        BNE.S     START_LOOP
        CMP.B     1(A0),D0
        BEQ.S     COPYOP                        ; three equal bytes follow: end the copy
START_LOOP:
        MOVE.B    D0,(A1)+
        DBF       D1,START_LOOP_READ
        SUB.W     A0,D2
        NEG.W     D2                            ; the copy count: bytes in the group, minus one
        MOVE.B    D2,(A2)
        BRA.S     ENDFILL_EXIT                  ; the source ended inside a copy
COPYOP:
        TST.W     D1
        BEQ.S     START_LOOP                    ; the last byte. The two ahead are not source
        SUB.W     A0,D2
        NOT.W     D2                            ; bytes already copied, minus one
        MOVE.B    D2,(A2)
        MOVE.L    A0,D2                         ; the run is a new group
        MOVEA.L   A1,A2
        CLR.B     (A1)+
COPYOP_LOOP:
        MOVE.B    D0,(A1)+                      ; the value that repeats
NXTFILL:
        CMP.B     (A0)+,D0
        DBNE      D1,NXTFILL                    ; stay in the run while the bytes match
        BEQ.S     NXTFILL_CONT                  ; the source ended on an equal byte
        SUBQ.W    #1,D1                         ; DBNE did not count the byte that differed
        BGE.S     FILLOP                        ; that byte starts the next group
NXTFILL_CONT:
        SUB.W     A0,D2
        ADDQ.W    #1,D2                         ; one minus the length of the run
        MOVE.B    D2,(A2)
ENDFILL_EXIT:
        CLR.L     D0
        MOVE.W    8(A6),D0                      ; the count, as a word without a sign
        MOVEA.L   $E(A6),A0
        ADD.L     D0,(A0)                       ; the source pointer moves by that many bytes
        MOVEA.L   $A(A6),A2
        MOVE.L    A1,(A2)                       ; the first free destination byte
        MOVEA.L   (SP)+,A2
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000A,SP                     ; two pointers and the count
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; UnpackBits                                                                                $009DD8
;
; Unpacks a row until the destination holds the given number of bytes.
; The length is checked only between groups, so a bad count can write as
; many as 128 bytes past the end. A count of $80 is ignored: NEG.B leaves
; it at $80 and sets V.
;
; In:    $E(A6)  address of the source pointer
;        $A(A6)  address of the destination pointer
;        8(A6)   the number of unpacked bytes
; Out:   the source pointer is the byte after the packed data. The
;        destination pointer is the byte after the unpacked data. The
;        arguments are removed
; Uses:  D0-D2, A0, A1
; Doc:   Inside Macintosh Vol I, Toolbox Utilities
; Apple: QuickDraw/Classic/Bitmaps.m.a
;---------------------------------------------------------------------------------------------------
UnpackBits:
        LINK.W    A6,#0
        MOVEA.L   $E(A6),A0
        MOVEA.L   (A0),A0                       ; the packed bytes
        MOVEA.L   $A(A6),A1
        MOVEA.L   (A1),A1                       ; the destination
        MOVE.W    8(A6),D2
        EXT.L     D2
        ADD.L     A1,D2                         ; the first byte past the destination
        BRA.S     UNPACKBITS_SKIP
UNPACKBITS_CONT:
        EXT.W     D1                            ; 0 to 127: copy this many bytes, plus one
UNPACKBITS_LOOP:
        MOVE.B    (A0)+,(A1)+
        DBF       D1,UNPACKBITS_LOOP
UNPACKBITS_SKIP:
        CMPA.L    D2,A1
        BCC.W     UNPACKBITS_DONE               ; the destination is full
        MOVE.B    (A0)+,D1                      ; the count
        BPL.S     UNPACKBITS_CONT               ; a copy group
        NEG.B     D1
        BVS.S     UNPACKBITS_SKIP               ; $80: there is no such run
        EXT.W     D1
        MOVE.B    (A0)+,D0                      ; the byte to repeat
UNPACKBITS_LOOP_2:
        MOVE.B    D0,(A1)+
        DBF       D1,UNPACKBITS_LOOP_2          ; one minus the count, plus the first write
        BRA.S     UNPACKBITS_SKIP
UNPACKBITS_DONE:
        MOVE.L    A0,D0
        MOVEA.L   $E(A6),A0
        MOVE.L    D0,(A0)                       ; the byte after the packed data
        MOVEA.L   $A(A6),A0
        MOVE.L    A1,(A0)
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000A,SP                     ; two pointers and the count
        JMP       (A0)
