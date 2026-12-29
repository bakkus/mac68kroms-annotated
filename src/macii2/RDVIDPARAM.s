; RDVIDPARAM.s
; Reads the data of a video card and writes them into the low-memory variables of the screen
; $0007E8-$0008D0
;
; The start of InitVidGlobals.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; RDVIDPARAM                                                                                $0007E8
;
; Reads the data of a video card and writes them into the low-memory variables of the screen. The
; Slot Manager gets the data from the declaration ROM of the card: the address of the screen, its
; size and the parameters of the default video mode.
;
; In:    A0.L  a Slot Manager block (spBlock) with spSlot and spId of the video sResource
; Out:   D0.L  0 = good, 1 = an error. The condition codes agree with it
;        ScrnBase, CRSRBASE, ScreenBytes, ScreenRow, CRSRROW, ColLines, RowBits, ScrHRes, ScrVRes
;        VideoInfoOK  the constant videoMagic: CritErr can use the screen
; Uses:  D0
; Apple: OS/StartMgr/StartInit.a:3617-3694
;---------------------------------------------------------------------------------------------------
RDVIDPARAM:
        MOVEM.L   D3/A1-A2,-(SP)
        MOVE.B    spId(A0),D3                   ; D3 = the ID of the sResource
        CLR.B     spExtDev(A0)                  ; no external device
        MOVEQ     #sRsrcInfo,D0                 ; the address of the sResource list goes into spSPointer
        _SlotManager
        BNE.W     RDVIDPARAM.error
        MOVEQ     #sFindDevBase,D0              ; the 32-bit address of the device
        _SlotManager
        BNE.W     RDVIDPARAM.error
        MOVE.L    spResult(A0),ScrnBase
        ; Version 1 of this ROM has 16 more bytes of code here. It adds an offset from the
        ; declaration ROM to the high 12 bits of the address of the sResource list.
        ; This version uses sFindDevBase. The zeros keep the subsequent code at the same address.
        BRA.S     RDVIDPARAM.haveBase
        DC.W      $0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000 ; not used
RDVIDPARAM.haveBase:
        MOVE.B    #minorLength,spId(A0)         ; the list has the number of bytes of the screen
        MOVEQ     #sReadLong,D0
        _SlotManager
        BNE.W     RDVIDPARAM.error
        MOVE.L    spResult(A0),ScreenBytes
        MOVE.B    D3,spId(A0)
        BSR.W     GETDEFVIDMODE                 ; D0.B = the ID of the default video mode
        MOVE.B    D0,spId(A0)
        MOVEQ     #sFindStruct,D0               ; find the list of this mode
        _SlotManager
        BNE.W     RDVIDPARAM.error              ; the card does not have this mode
        MOVE.B    #mVidParams,spId(A0)          ; the parameters of the mode
        MOVEQ     #sGetBlock,D0                 ; copies them to a new block in the heap
        _SlotManager
        BNE.W     RDVIDPARAM.error
        MOVEA.L   spResult(A0),A1               ; A1 = the parameters (vpBlock)
        MOVE.W    vpBounds+bottom(A1),ColLines  ; the height in pixels
        MOVE.W    vpBounds+right(A1),RowBits    ; the width in pixels
        MOVE.W    vpRowBytes(A1),D0
        MOVE.W    D0,ScreenRow
        MOVE.W    D0,CRSRROW
        MOVE.W    vpVRes(A1),ScrVRes            ; the integer part: pixels per inch
        MOVE.W    vpHRes(A1),ScrHRes
        MOVE.L    vpBaseOffset(A1),D0           ; from the start of the device to the first pixel
        ADD.L     D0,ScrnBase
        MOVE.L    ScrnBase,CRSRBASE
        MOVEQ     #0,D0
        MOVE.B    spSlot(A0),D0
        _AttachVBL                              ; the cursor now moves at the vertical blank of this card
        ; IconTLAddr: the place of a picture of 32 x 32 pixels in the middle of the screen, for the
        ;             Sad Mac of CritErr. The calculation is for a screen with 1 bit for each pixel.
        MOVEA.L   ScrnBase,A2
        MOVE.W    ColLines,D0
        LSR.W     #1,D0                         ; half the height
        SUBI.W    #$16,D0                       ; 22 rows above the middle
        BSET      #0,D0                         ; an odd row. The reason is not known
        MULU.W    ScreenRow,D0
        ADDA.L    D0,A2
        MOVE.W    RowBits,D0
        LSR.W     #4,D0                         ; half the width, in bytes
        SUBQ.W    #2,D0                         ; the picture has 4 bytes in each row: go back by half
        ADDA.W    D0,A2
        MOVE.L    A2,IconTLAddr
        MOVE.L    #videoMagic,VideoInfoOK
        MOVE.L    A1,spSPointer(A0)
        MOVEQ     #sDisposePtr,D0               ; releases the block with the parameters
        _SlotManager
        MOVEQ     #0,D0                         ; no error
        BRA.S     RDVIDPARAM.done
RDVIDPARAM.error:
        MOVEQ     #1,D0
RDVIDPARAM.done:
        MOVE.B    D3,spId(A0)                   ; the ID of the caller
        MOVEM.L   (SP)+,D3/A1-A2
        TST.W     D0
        RTS
