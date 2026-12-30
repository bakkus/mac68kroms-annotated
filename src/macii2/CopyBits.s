; CopyBits.s
; Copies a rectangle of pixels from one bitmap to a different one
; $024A1E-$024B08
;
; The start of StdBits.s also tells about this file.
;
; FAULTS. CopyBits has faults.

;---------------------------------------------------------------------------------------------------
; CopyBits                                                                                  $024A1E
;
; Copies a rectangle of pixels from one bitmap to a different one. It can change the size, the depth
; and the colors.
;
; PROCEDURE CopyBits(srcBits, dstBits: BitMap; srcRect, dstRect: Rect; mode: INTEGER; maskRgn:
; RgnHandle)
;
; There are 3 ways, and the destination decides:
;
;     the current port                 the bitsProc of the port, or StdBits. It clips, and records a
;     picture
;     a different one, no screen       StretchBits directly
;     a different one, and source      DEVLOOP through GODEVLOOP, because the screen can be more
;     than one card
;     or destination is the screen
;
; A bitmap belongs to the current port if its base address and the top left of its bounds are those
; of the port.
;
; There is a fault: if a program prints and gives screenBits as the destination, the port of the
; printer is not that bitmap. The copy then goes to the screen. A patch of Apple changes such a
; destination to the port (Patches/PatchIIROM.a:614-616).
;
; In:    22(SP).L  address of the source: a BitMap, a PixMap, or the bits field of a color port
;        18(SP).L  address of the destination, as the source
;        14(SP).L  address of the source rectangle
;        10(SP).L  address of the destination rectangle
;        8(SP).W   mode
;        4(SP).L   maskRgn, or NIL
; Out:   HiliteMode  bit 7 = 1 if the copy gets to StretchBits
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/BitMaps.a:1279-1532. Later: a copy for an old port with its own bitsProc, and the
;        printer case
;---------------------------------------------------------------------------------------------------
CopyBits:
        LINK.W    A6,#-$10
        MOVEM.L   D6-D7/A2-A4,-(SP)
        MOVEA.L   (A5),A4                       ; A4 = the QuickDraw globals
        MOVEA.L   (A4),A3                       ; A3 = thePort
        MOVEA.L   cbSrcBits(A6),A0
        JSR       ([$1A04.W,ZA0,ZA0.W])         ; trap $AB01: BITSTOMAP
        MOVEA.L   A0,A2                         ; A2 = the source
        MOVE.L    screenBits+baseAddr(A4),D6    ; D6 = address of the main screen, also that of all screens together
        MOVE.L    baseAddr(A2),D7               ; D7 = address of the source
        ; If the source is the screen, the cursor can be in the source rectangle. Hide it, so that
        ; it does not get into the copy.
        CMP.L     D6,D7
        BNE.S     CopyBits.SRCOK                ; not the screen
        MOVE.L    cbSrcRect(A6),-(SP)
        MOVE.L    bounds(A2),-(SP)              ; topLeft, to change srcRect to global coordinates
        JSR       ([$F54.W,ZA0,ZA0.W])          ; _ShieldCursor
CopyBits.SRCOK:
        MOVEA.L   cbDstBits(A6),A0
        JSR       ([$1A04.W,ZA0,ZA0.W])         ; trap $AB01: BITSTOMAP
        MOVEA.L   A0,A1                         ; A1 = the destination
        MOVE.L    A3,D0
        BEQ.S     CopyBits.NOTPORT              ; no current port
        BTST      #0,D0
        BNE.S     CopyBits.NOTPORT              ; an odd address is not a port
        MOVEA.L   A3,A0
        JSR       ([$1A5C.W,ZA0,ZA0.W])         ; trap $AB17: PORTTOMAP
        MOVE.L    baseAddr(A1),D1
        CMP.L     baseAddr(A0),D1
        BNE.S     CopyBits.NOTPORT              ; a different bitmap
        MOVE.L    bounds(A0),D0
        CMP.L     bounds(A1),D0
        BEQ.S     CopyBits.TOPORT               ; the same bitmap: use the port
        ; Not the current port. Without a port, D1 is not set, and its test looks at a value of the
        ; caller.
CopyBits.NOTPORT:
        CMP.L     D6,D7                         ; is the source the screen?
        BEQ.S     CopyBits.UseDevLoop
        CMP.L     D6,D1                         ; is the destination the screen?
        BEQ.S     CopyBits.UseDevLoop
        ; The destination is not the current port. Call StretchBits directly. The clip regions of
        ; the port do not apply, and wideOpen takes their place.
        MOVE.L    A2,-(SP)
        CLR.L     -(SP)                         ; no mask
        MOVE.L    A1,-(SP)
        MOVE.L    cbSrcRect(A6),-(SP)
        CLR.L     -(SP)
        MOVE.L    cbDstRect(A6),-(SP)
        MOVE.W    cbMode(A6),-(SP)
        ANDI.W    #$FFF7,(SP)                   ; no pattern mode, also if the program set its bit
        CLR.L     -(SP)                         ; no pattern
        MOVE.L    wideOpen(A4),-(SP)            ; first clip region
        MOVE.L    (SP),-(SP)                    ; second clip region: the same
        MOVE.L    cbMaskRgn(A6),-(SP)           ; third clip region
        BNE.S     CopyBits.MASKOK               ; the caller gave a region
        MOVE.L    wideOpen(A4),(SP)             ; NIL: no limit
CopyBits.MASKOK:
        CLR.W     -(SP)                         ; the source is no color font
        JSR       ([$1A9C.W,ZA0,ZA0.W])         ; trap $AB27: StretchBits
        BRA.S     CopyBits.CLEANUP
        ; The screen, but not the current port. A1 = the destination for GODEVLOOP.
CopyBits.UseDevLoop:
        MOVE.L    A2,-(SP)
        MOVE.L    cbSrcRect(A6),-(SP)
        MOVE.L    cbDstRect(A6),-(SP)
        MOVE.W    cbMode(A6),-(SP)
        MOVE.L    cbMaskRgn(A6),-(SP)
        JSR       GODEVLOOP(PC)
        BRA.S     CopyBits.CLEANUP
        ; The destination is the current port. The bitsProc gets no destination bitmap, because it
        ; draws in the port.
CopyBits.TOPORT:
        MOVE.L    A2,-(SP)
        MOVE.L    cbSrcRect(A6),-(SP)
        MOVE.L    cbDstRect(A6),-(SP)
        MOVE.W    cbMode(A6),-(SP)
        MOVE.L    cbMaskRgn(A6),-(SP)
        MOVE.L    grafProcs(A3),D0              ; the port's own drawing procedures, or NIL
        ; The MOVEA does not change the condition codes. The branch still sees grafProcs.
        MOVEA.L   ToolTable+4*$EB,A0            ; entry of the trap _StdBits ($A8EB), so a patch of that trap also works here
        BEQ.S     CopyBits.USESTD               ; no own procedures
        MOVEA.L   D0,A0
        MOVEA.L   bitsProc(A0),A0
CopyBits.USESTD:
        JSR       (A0)
        ; D6 and D7 are still equal if the source was the screen. Then ShowCursor cancels the
        ; ShieldCursor above.
CopyBits.CLEANUP:
        CMP.L     D6,D7
        BNE.S     CopyBits.DONE
        JSR       ([$F4C.W,ZA0,ZA0.W])          ; _ShowCursor
CopyBits.DONE:
        MOVEM.L   (SP)+,D6-D7/A2-A4
        UNLK      A6
        RTD       #$16
