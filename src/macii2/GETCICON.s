; GETCICON.s
; Gets a color icon from a resource 'cicn'
; $01F7C4-$01F886
;
; The start of GETCCURSOR.s also tells about this file.
;
; FAULTS. GETCICON has faults.

;---------------------------------------------------------------------------------------------------
; GETCICON                                                                                  $01F7C4
;
; Gets a color icon from a resource 'cicn'. The resource has these parts, one after another:
;
;     iconPMap    a PixMap record
;     iconMask    a BitMap record for the mask
;     iconBMap    a BitMap record for the icon in black and white
;     iconData    a long word for the handle of the pixels
;     then        the mask, the black and white icon, the color table and the pixels
;
; The routine makes separate blocks for the color table and for the pixels. The first block starts
; as a copy of the full resource, and gets smaller at the end: it keeps the mask and the black and
; white icon. The 3 images have the same height.
;
; There are 2 faults. The size of the pixels is rowBytes * height, but the routine also multiplies
; by the depth. Thus a color icon of 8 bits takes 8 times the memory, and the block has bytes from
; after the resource. Apple calls this a silly mistake and corrects it later (Patterns.a:65, 2226).
;
; If there is no memory for the color table or the pixels, the result is NIL, but the blocks before
; it stay in memory. The first of them also stays locked.
;
; In:    4(SP).W  the resource ID
; Out:   6(SP).L  the handle of the color icon, or NIL after an error, for example no resource or no
;                 memory. The routine removes the argument
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Patterns.a:2126-2246
;---------------------------------------------------------------------------------------------------
GETCICON:
        LINK.W    A6,#0
        MOVEM.L   D3-D4/A2-A4,-(SP)
        CLR.L     gciResult(A6)                 ; NIL, until all parts are there
        SUBQ.W    #4,SP                         ; space for the result
        MOVE.L    #'cicn',-(SP)
        MOVE.W    gciID(A6),-(SP)
        JSR       ([$1480.W,ZA0,ZA0.W])         ; _GetResource
        MOVEA.L   (SP)+,A4
        MOVE.L    A4,D0
        BEQ.W     GETCICON.NoGetNew             ; no resource, or an error of its load
        MOVEQ     #2,D0                         ; a small block, because COPYHANDLE sets the size
        _NewHandle
        BNE.W     GETCICON.NoGetNew             ; no memory
        EXG       A0,A4                         ; A0 = the resource, A4 = the new block
        MOVE.L    A0,-(SP)
        MOVE.L    A4,-(SP)
        JSR       ([$1A14.W,ZA0,ZA0.W])         ; trap $AB05: COPYHANDLE
        MOVEA.L   A4,A0
        _HLock                                  ; A3 and A2 are addresses in the block
        MOVEA.L   (A4),A3                       ; A3 = the copy of the resource
        MOVE.W    iconPMap+bounds+bottom(A3),D4
        SUB.W     iconPMap+bounds+top(A3),D4    ; D4 = the height
        ; Find the color table: it comes after the 2 images of 1 bit.
        LEA       iconRec(A3),A2                ; the mask
        MOVE.W    iconMask+rowBytes(A3),D0
        MULU.W    D4,D0
        ADDA.W    D0,A2                         ; the black and white icon
        MOVE.W    iconBMap+rowBytes(A3),D0
        MULU.W    D4,D0
        ADDA.W    D0,A2                         ; A2 = the color table
        CLR.L     -(SP)
        JSR       ([$16A0.W,ZA0,ZA0.W])         ; _GetCTSeed
        MOVE.L    (SP)+,(A2)                    ; ctSeed
        MOVEA.L   A2,A0
        MOVE.W    ctSize(A2),D0                 ; the number of the last entry
        ADDQ.W    #1,D0
        MULU.W    #ctEntrySize,D0
        ADDQ.W    #ctRec,D0                     ; the header
        EXT.L     D0
        MOVE.L    D0,D3                         ; D3 = the size of the color table
        JSR       ([$158C.W,ZA0,ZA0.W])         ; _PtrToHand
        BNE.W     GETCICON.NoGetNew             ; no memory
        MOVE.L    A0,iconPMap+pmTable(A3)
        MOVEA.L   A2,A0
        ADDA.L    D3,A0                         ; the pixels
        MOVE.W    iconPMap+rowBytes(A3),D0
        ANDI.W    #rbMask,D0
        MULU.W    D4,D0                         ; rowBytes * height: the correct size
        MULU.W    iconPMap+pixelSize(A3),D0     ; the fault: 2, 4 or 8 times too large
        JSR       ([$158C.W,ZA0,ZA0.W])         ; _PtrToHand
        BNE.W     GETCICON.NoGetNew             ; no memory
        MOVE.L    A0,iconData(A3)
        MOVEA.L   A4,A0
        _HUnlock
        MOVE.L    A2,D0                         ; the size of all parts before the color table
        SUB.L     A3,D0
        MOVEA.L   A4,A0
        JSR       RSETHSIZE(PC)                 ; cut off the color table and the pixels
        MOVE.L    A4,gciResult(A6)
GETCICON.NoGetNew:
        MOVEM.L   (SP)+,D3-D4/A2-A4
        UNLK      A6
        RTD       #2
