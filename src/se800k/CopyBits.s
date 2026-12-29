; CopyBits.s
; Copies a rectangle of a bitmap to a rectangle of the same or a different bitmap
;
; This introduction is about the 7 files from CopyBits.s to SetupStretch.s.
;
; These routines copy bitmaps, change their size, make masks from them, scroll them and pack them.
; Programs call them through traps. The ROM also uses CopyBits, for example in the Menu Manager, the
; Window Manager and the standard window definition functions.
;
; HOW COPYBITS WORKS. It looks if the destination is the bitmap of the current port:
;
;     yes    It calls the bitsProc of the port, or StdBits. StdBits records the bits in an open
;            picture. If the pen is visible, it calls StretchBits with clipRgn, visRgn and maskRgn.
;     no     It calls StretchBits directly. The clip regions of the port have no effect.
;
; If the 2 rectangles have the same size, StretchBits gives the work to RgnBlt. It also does this if
; ColorMap changes the mode to one with a pattern. In the other cases, it stretches. CopyMask does
; not use these routines. It cannot stretch, and no picture records it.
;
; HOW STRETCHBITS WORKS. It does one row at a time, with 3 buffers on the stack: the source row, the
; stretched row and the mask row. A counter tells when to go to the next source row. It adds the
; destination height for each source row, and subtracts the source height for each destination row.
; DrText also calls StretchBits, for text that it does not write directly into the bitmap.
;
; If the image becomes higher, the same row goes to the destination again. If it becomes lower, the
; code puts source rows together with OR. Thus a thin black line stays.
;
; SetupStretch selects the loop that changes the width. The ratio is the smaller width divided by
; the larger one, as a fraction of 65536. There are special loops for 1.5, 2, 3, 4, 6, 8 and 16
; times wider, and for 24, 32 and so on. There are 3 more for 3/4, 1/2 and 1/4. For all other
; ratios, StretchAny (wider) and SHRINK (less wide) do one dot at a time. If a clip region is not a
; rectangle, SeekRgn makes the mask row, as in RgnBlt.
;
; SEEDFILL AND CALCMASK. They use the same code, MakeMask. It starts with a destination that is all
; 1. A 0 is paint, and black dots of the source stop it. The paint moves until a cycle through the
; image makes no change. For CalcMask, the paint comes from all sides of the image. For SeedFill, it
; starts at one dot, and at the end the routine inverts the result.
;
; PACKED ROWS. PackBits makes groups. A count of 0 to 127 comes before count + 1 bytes to copy. A
; count of -1 to -127 comes before one byte, and the result has 1 - count copies of that byte.
; StdBits packs the rows of a bitmap in a picture with it, if a row has 8 bytes or more. PicItem
; uses UnpackBits, in the Portable in GETPM1DEEP.
;
; SCROLLRECT. It calculates 2 regions: the dots before the move and after it. Then it calls RgnBlt 2
; times. The first call moves the dots. The second call fills the area without new dots with bkPat.
; The caller gets this area as updateRgn.
;
; WHERE TO START. Read CopyBits, then StretchBits up to the call of RgnBlt, and its loop from
; .nextSrc to .done. Half and Double are the easiest loops for the width.

;---------------------------------------------------------------------------------------------------
; CopyBits
;
; Copies a rectangle of a bitmap to a rectangle of the same or a different bitmap. If the 2
; rectangles have different sizes, the image changes its size. If the destination is the current
; port, the port's bitsProc does the work. Thus a picture can record it, and the port can clip it.
;
; PROCEDURE CopyBits(srcBits, dstBits: BitMap; srcRect, dstRect: Rect; mode: INTEGER; maskRgn:
; RgnHandle)
;
; In:    22(SP).L  address of the source bitmap
;        18(SP).L  address of the destination bitmap
;        14(SP).L  address of the source rectangle
;        10(SP).L  address of the destination rectangle
;        8(SP).W   transfer mode
;        4(SP).L   region that limits the copy, or NIL
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Bitmaps.a:189-275
;---------------------------------------------------------------------------------------------------
CopyBits:
        LINK.W    A6,#0
        MOVEM.L   D6-D7/A2-A4,-(SP)
        MOVEA.L   (A5),A4                       ; A4 = the QuickDraw globals
        MOVEA.L   (A4),A3                       ; A3 = thePort
        MOVEA.L   cbSrcBits(A6),A2
        MOVE.L    (A2),D7                       ; baseAddr of the source
        MOVE.L    screenBits(A4),D6
        ; If the source is the screen, the cursor can be in the source rectangle. Hide it, so that
        ; it does not get into the copy.
        CMP.L     D6,D7
        BNE.S     CopyBits.srcReady             ; not the screen
        MOVE.L    cbSrcRect(A6),-(SP)
        MOVE.L    bounds(A2),-(SP)              ; topLeft, to change srcRect to global coordinates
        JSR       ShieldCursor(PC)
        ; Find if the destination is the current port. The test compares only the address of the
        ; dots and the top left corner of the bitmap.
CopyBits.srcReady:
        MOVEA.L   cbDstBits(A6),A1
        MOVE.L    A3,D0
        BEQ.S     CopyBits.notPort              ; no current port
        BTST      #0,D0
        BNE.S     CopyBits.notPort              ; an odd address is not a port
        MOVE.L    portBits+baseAddr(A3),D0
        CMP.L     (A1),D0
        BNE.S     CopyBits.notPort              ; a different bitmap
        MOVE.L    portBits+bounds(A3),D0
        CMP.L     bounds(A1),D0
        BEQ.S     CopyBits.toPort               ; the same bitmap: use the port
        ; The destination is not the current port. Call StretchBits directly. The clip regions of
        ; the port do not apply, and wideOpen takes their place.
CopyBits.notPort:
        MOVE.L    A2,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    cbSrcRect(A6),-(SP)
        MOVE.L    cbDstRect(A6),-(SP)
        MOVE.W    cbMode(A6),-(SP)
        MOVE.L    wideOpen(A4),-(SP)            ; first clip region
        MOVE.L    (SP),-(SP)                    ; second clip region: the same
        MOVE.L    cbMaskRgn(A6),-(SP)           ; third clip region
        BNE.S     CopyBits.stretch              ; the caller gave a region
        MOVE.L    wideOpen(A4),(SP)             ; NIL: no limit
CopyBits.stretch:
        JSR       StretchBits(PC)
        BRA.S     CopyBits.cleanUp
        ; The destination is the current port. The bitsProc gets no destination bitmap, because it
        ; draws in the port.
CopyBits.toPort:
        MOVE.L    A2,-(SP)
        MOVE.L    cbSrcRect(A6),-(SP)
        MOVE.L    cbDstRect(A6),-(SP)
        MOVE.W    cbMode(A6),-(SP)
        MOVE.L    cbMaskRgn(A6),-(SP)
        MOVE.L    grafProcs(A3),D0              ; the port's own drawing procedures, or NIL
        ; The MOVEA does not change the condition codes. The branch still sees grafProcs.
        MOVEA.L   ToolTable+4*$EB,A0            ; entry of the trap _StdBits ($A8EB), so a patch of that trap also works here
        BEQ.S     CopyBits.callProc             ; no own procedures
        MOVEA.L   D0,A0
        MOVEA.L   bitsProc(A0),A0
CopyBits.callProc:
        JSR       (A0)
        ; D6 and D7 are still equal if the source was the screen. Then ShowCursor cancels the
        ; ShieldCursor above.
CopyBits.cleanUp:
        CMP.L     D6,D7
        BNE.S     CopyBits.exit
        JSR       ShowCursor(PC)
CopyBits.exit:
        MOVEM.L   (SP)+,D6-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$16,SP                       ; remove the arguments
        JMP       (A0)
