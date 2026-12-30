; SREADDRVRNAME.s
; Makes the name of the driver of an sResource
; $004020-$00408E
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SREADDRVRNAME                                                                             $004020
;
; Makes the name of the driver of an sResource. The name is that of the sResource with a period
; before it, as a Pascal string. The caller can open the driver with this name.
;
; In:    A0           the parameter block (SpBlock)
;        spSlot, spId the sResource
;        spResult     a buffer for the name, 256 bytes
; Out:   D0           0, or smGetDrvrNamErr
;        spSize       the length of the name with its period
;        spSPointer   not valid
; Uses:  D0-D2
; Apple: OS/SlotMgr/SlotMgr.a:714-809 (ReadSlotDrvrName)
; Doc:   Inside Macintosh V-444
;---------------------------------------------------------------------------------------------------
SREADDRVRNAME:
        MOVEM.L   A2-A3,-(SP)
        MOVE.B    spId(A0),D2                   ; D2 = the sResource
        MOVEA.L   (A0),A3                       ; A3 = the buffer
        MOVE.L    A3,-(SP)
        MOVEQ     #sFindSRsrcPtr,D0             ; spSPointer = the list of this sResource
        _SlotManager
        BNE.S     SREADDRVRNAME.Err2
        MOVE.B    #sRsrcName,spId(A0)
        MOVEQ     #sGetCString,D0               ; spResult = a new block with the name
        _SlotManager
        BNE.S     SREADDRVRNAME.Err2
        MOVEA.L   (A0),A2                       ; A2 = the block
        MOVE.L    spSize(A0),D1
        SUBQ.B    #1,D1                         ; without the 0 at the end
        CMPI.L    #$FE,D1                       ; the period and 254 characters are the longest Pascal string
        BHI.S     SREADDRVRNAME.Err1
        MOVE.B    spSize+3(A0),(A3)+            ; the length byte. The period takes the place of the 0 in this number
        MOVE.B    #'.',(A3)+
        MOVEM.L   A0-A1,-(SP)
        MOVEA.L   A2,A0
        MOVEA.L   A3,A1
        MOVE.L    D1,D0
        _BlockMove
        MOVEM.L   (SP)+,A0-A1
        BNE.S     SREADDRVRNAME.Err1            ; MOVEM does not change the condition codes: an error of _BlockMove
        MOVE.L    A2,spSPointer(A0)
        MOVEQ     #sDisposePtr,D0
        _SlotManager
        MOVEQ     #0,D0
        BRA.S     SREADDRVRNAME.EndGetDrvrName
SREADDRVRNAME.Err1:
        MOVE.L    A2,spSPointer(A0)             ; the name is too long, or the copy gave an error
        MOVEQ     #sDisposePtr,D0
        _SlotManager
SREADDRVRNAME.Err2:
        MOVE.L    #smGetDrvrNamErr,D0
SREADDRVRNAME.EndGetDrvrName:
        MOVE.L    (SP)+,(A0)                    ; the buffer
        MOVE.B    D2,spId(A0)
        MOVEM.L   (SP)+,A2-A3
        RTS
