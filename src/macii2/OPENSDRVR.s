; OPENSDRVR.s
; Opens the driver of a card
; $0008D0-$000928
;
; The start of InitVidGlobals.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; OPENSDRVR                                                                                 $0008D0
;
; Opens the driver of a card. The Slot Manager gives the name of the driver, and _Open reads the
; driver from the declaration ROM if it is not in memory.
;
; In:    A0.L  a Slot Manager block (spBlock) with spSlot and spId of the sResource
;        A1.L  a parameter block for _Open
; Out:   D0.W  the error of the Slot Manager or of _Open, 0 = good. The condition codes agree with
;              it
;        ioRefNum(A1)  the reference number of the driver
; Uses:  D0
; Apple: OS/StartMgr/StartInit.a:3697-3740
;---------------------------------------------------------------------------------------------------
OPENSDRVR:
        MOVEM.L   A2,-(SP)
        SUBA.W    #$18,SP                       ; space for a block with the data of the card (seBlock)
        MOVEA.L   SP,A2
        MOVE.L    A2,spSExecPBlk(A0)
        SUBA.W    #$100,SP                      ; space for the name
        MOVE.L    SP,spResult(A0)
        MOVEQ     #sReadDrvrName,D0             ; the name starts with a period, and is a Pascal string
        _SlotManager
        BNE.S     OPENSDRVR.done
        MOVE.L    spResult(A0),seIOFileName(A2)
        MOVE.B    spSlot(A0),seSlot(A2)
        MOVE.B    spId(A0),seSRsrcId(A2)
        CLR.B     seDevice(A2)                  ; no external device
        MOVE.L    seIOFileName(A2),ioFileName(A1)
        CLR.L     ioMix(A1)
        CLR.W     ioFlags(A1)
        BSET      #fMulti,ioFlags+1(A1)         ; one driver can serve more than one card
        MOVE.L    A2,ioSEBlkPtr(A1)             ; _Open finds the card with this block
        CLR.B     ioPermssn(A1)
        EXG       A0,A1
        _HOpen                                  ; this is _Open with the flag IMMED: not in a queue
        EXG       A0,A1
        ; From here to the RTS, no instruction changes the condition codes. The caller sees the
        ; result.
OPENSDRVR.done:
        ADDA.W    #$118,SP                      ; removes the name and the seBlock
        MOVEM.L   (SP)+,A2
        RTS
