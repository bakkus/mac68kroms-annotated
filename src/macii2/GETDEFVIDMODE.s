; GETDEFVIDMODE.s
; Gives the video mode that the user selected for a card
; $0009F6-$000A4E
;
; The start of InitVidGlobals.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GETDEFVIDMODE                                                                             $0009F6
;
; Gives the video mode that the user selected for a card. Each slot has a record of 8 bytes in the
; parameter RAM, and byte 2 of it is the mode. If the record is not good for this card, the mode is
; $80, 1 bit for each pixel, and the routine writes this into the record.
;
; In:    A0.L  a Slot Manager block (spBlock) with spSlot and spId of the video sResource
; Out:   D0.L  the ID of the mode: byte 2 of the record, or $80
; Uses:  D0
; Apple: OS/StartMgr/StartInit.a:3786-3832
;---------------------------------------------------------------------------------------------------
GETDEFVIDMODE:
        MOVE.L    spSPointer(A0),-(SP)          ; keep the values that the calls change
        MOVE.B    spId(A0),-(SP)
        MOVE.L    A1,-(SP)
        SUBQ.W    #8,SP                         ; space for the record
        MOVEA.L   SP,A1                         ; A1 = the record
        MOVE.L    A1,spResult(A0)
        MOVEQ     #sReadPRAMRec,D0              ; reads the record of the slot
        _SlotManager
        BNE.S     GETDEFVIDMODE.oneBit
        CLR.B     spExtDev(A0)                  ; no external device
        MOVEQ     #sRsrcInfo,D0                 ; the address of the sResource list
        _SlotManager
        BNE.W     GETDEFVIDMODE.oneBit
        MOVE.B    2(A1),spId(A0)                ; does the list have this mode?
        MOVEQ     #sFindStruct,D0
        _SlotManager
        BNE.S     GETDEFVIDMODE.oneBit          ; no
        MOVEQ     #0,D0
        MOVE.B    2(A1),D0
        BRA.S     GETDEFVIDMODE.done
GETDEFVIDMODE.oneBit:
        MOVE.B    #oneBitMode,2(A1)
        MOVE.L    A1,spSPointer(A0)
        MOVEQ     #sPutPRAMRec,D0               ; corrects the record
        _SlotManager
        MOVE.L    #oneBitMode,D0
GETDEFVIDMODE.done:
        ADDQ.W    #8,SP
        MOVEA.L   (SP)+,A1
        MOVE.B    (SP)+,spId(A0)
        MOVE.L    (SP)+,spSPointer(A0)
        RTS
