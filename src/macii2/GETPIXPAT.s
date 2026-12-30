; GETPIXPAT.s
; Gets a pixel pattern from a resource 'ppat'
; $01ED3A-$01EE44
;
; The start of GETCCURSOR.s also tells about this file.
;
; FAULTS. GETPIXPAT has a fault.

;---------------------------------------------------------------------------------------------------
; GETPIXPAT                                                                                 $01ED3A
;
; Gets a pixel pattern from a resource 'ppat'. PATSHARE is the entry of GETCCURSOR, for a color
; cursor. The first fields of the 2 records are the same: a type, the pixel map, the pixels, and the
; pixels at the depth of the screen.
;
; The resource has all parts one after another. In its fields, an offset from the start of the
; resource is in place of each handle:
;
;     the PixPat or color cursor   its fields for the pixel map and the pixels have offsets
;     the PixMap                   pmTable has the offset of the color table
;     the pixels
;     the color table
;
; The routine makes a separate block for each part, and puts the handles in place of the offsets.
; The resource does not change. The first block starts as a copy of the full resource. At the end it
; gets the size of the record only. If there is no memory for this copy, the system stops.
;
; The color table and the cursor each get a new seed. Thus QuickDraw does not use old expanded data
; for them.
;
; There is a fault. If there is no memory for one of the blocks, the result is NIL, but the blocks
; before it stay in memory. The first of them also stays locked.
;
; In:    4(SP).W  the resource ID
;        PATSHARE: D0.W  the resource ID
;        PATSHARE: D1.L  the resource type
;        PATSHARE: D2.L  the size of the record
; Out:   6(SP).L  the handle, or NIL after an error, for example no resource or no memory. The
;                 routine removes the argument
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Patterns.a:126-266
;---------------------------------------------------------------------------------------------------
GETPIXPAT:
        MOVE.W    4(SP),D0
        MOVE.L    #'ppat',D1
        MOVEQ     #ppRec,D2
PATSHARE:
        LINK.W    A6,#0
        MOVEM.L   D3/A2-A4,-(SP)
        MOVE.L    D2,D3                         ; D3 = the size of the record
        CLR.L     gppResult(A6)                 ; NIL, until all parts are there
        SUBQ.W    #4,SP                         ; space for the result
        MOVE.L    D1,-(SP)
        MOVE.W    D0,-(SP)
        JSR       ([$1480.W,ZA0,ZA0.W])         ; _GetResource
        MOVEA.L   (SP)+,A3
        MOVE.L    A3,D0
        BEQ.W     GETPIXPAT.NoGetNew            ; no resource, or an error of its load
        MOVEQ     #2,D0                         ; a small block, because COPYHANDLE sets the size
        _NewHandle
        BNE.W     GETPIXPAT.NoGetNew            ; no memory
        EXG       A0,A3                         ; A0 = the resource, A3 = the new block
        MOVE.L    A0,-(SP)
        MOVE.L    A3,-(SP)
        JSR       ([$1A14.W,ZA0,ZA0.W])         ; trap $AB05: COPYHANDLE
        MOVEA.L   A3,A0
        _HLock                                  ; A2 is an address in the block
        MOVEA.L   (A3),A2                       ; A2 = the copy of the resource
        ; The pixel map gets its own block.
        MOVEA.L   A2,A0
        ADDA.L    patMap(A2),A0                 ; an offset now
        MOVEQ     #pmRec,D0
        JSR       ([$158C.W,ZA0,ZA0.W])         ; _PtrToHand
        BNE.W     GETPIXPAT.NoGetNew            ; no memory
        MOVEA.L   A0,A4                         ; A4 = the pixel map
        ; The color table gets its own block. Its size comes from the number of its entries.
        MOVEA.L   A2,A0
        MOVEA.L   A2,A1
        ADDA.L    patMap(A2),A1                 ; A1 = the pixel map in the copy
        ADDA.L    pmTable(A1),A0                ; an offset from the start
        MOVE.W    ctSize(A0),D0                 ; the number of the last entry
        ADDQ.W    #1,D0
        MULU.W    #ctEntrySize,D0
        ADDQ.W    #ctRec,D0                     ; the header
        EXT.L     D0
        JSR       ([$158C.W,ZA0,ZA0.W])         ; _PtrToHand
        BNE.W     GETPIXPAT.NoGetNew            ; no memory
        MOVEA.L   (A4),A1
        MOVE.L    A0,pmTable(A1)
        CLR.L     -(SP)
        JSR       ([$16A0.W,ZA0,ZA0.W])         ; _GetCTSeed: it does not change A0
        MOVEA.L   (A0),A0
        MOVE.L    (SP)+,(A0)                    ; ctSeed
        ; The pixels get their own block. They end where the color table starts.
        MOVEA.L   A2,A0
        MOVEA.L   A2,A1
        ADDA.L    patMap(A2),A1
        MOVE.L    pmTable(A1),D0
        SUB.L     patData(A2),D0                ; D0 = the size of the pixels
        ADDA.L    patData(A2),A0
        JSR       ([$158C.W,ZA0,ZA0.W])         ; _PtrToHand
        BNE.W     GETPIXPAT.NoGetNew            ; no memory
        MOVE.L    A0,patData(A2)
        ; The block for the pixels at the depth of the screen is small at the start. PatExpand and
        ; PATCONVERT make it larger.
        MOVEQ     #2,D0
        _NewHandle
        BNE.W     GETPIXPAT.NoGetNew            ; no memory
        MOVE.L    A0,patXData(A2)
        CMPI.W    #crsrRec,D3
        BEQ.S     GETPIXPAT.cursor              ; a cursor has no record about the expanded pixels
        MOVEQ     #ppXInfo,D0
        _NewHandle
        BNE.W     GETPIXPAT.NoGetNew            ; no memory
        MOVE.L    A0,patXMap(A2)
GETPIXPAT.cursor:
        MOVE.L    A4,patMap(A2)                 ; last, because the steps above need the offset here
        MOVEA.L   A3,A0
        _HUnlock
        MOVE.L    D3,D0                         ; cut off all that is now in other blocks
        JSR       RSETHSIZE(PC)
        CMPI.W    #crsrRec,D3
        BNE.S     GETPIXPAT.IsPat
        CLR.L     -(SP)
        JSR       ([$16A0.W,ZA0,ZA0.W])         ; _GetCTSeed: a number for this cursor
        MOVEA.L   (A3),A0
        MOVE.L    (SP)+,crsrID(A0)
        BRA.S     GETPIXPAT.done
GETPIXPAT.IsPat:
        MOVE.W    #-1,patXValid(A2)             ; -1: the expanded pixels are not valid
GETPIXPAT.done:
        MOVE.L    A3,gppResult(A6)
GETPIXPAT.NoGetNew:
        MOVEM.L   (SP)+,D3/A2-A4
        UNLK      A6
        RTD       #2
