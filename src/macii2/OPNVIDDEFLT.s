; OPNVIDDEFLT.s
; Tries to start the video card that the user selected as the main screen
; $000928-$000974
;
; The start of InitVidGlobals.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; OPNVIDDEFLT                                                                               $000928
;
; Tries to start the video card that the user selected as the main screen. The parameter RAM has its
; slot and its ID.
;
; In:    A0.L  a Slot Manager block (spBlock)
;        A1.L  a parameter block for _Open
; Out:   D0.L  0 = the card operates, 1 = an error. The condition codes agree with it
; Uses:  D0, A2
; Apple: OS/StartMgr/StartInit.a:3574-3614
;---------------------------------------------------------------------------------------------------
OPNVIDDEFLT:
        MOVEA.L   A0,A2
        SUBQ.W    #2,SP                         ; 2 bytes: the slot and the ID
        MOVEA.L   SP,A0
        _GetVideoDefault
        MOVE.B    (A0),spSlot(A2)
        MOVE.B    1(A0),spId(A2)
        ADDQ.W    #2,SP
        MOVEA.L   A2,A0
        CLR.B     spExtDev(A0)                  ; no external device
        MOVEQ     #sRsrcInfo,D0                 ; gets the type of the sResource
        _SlotManager
        BNE.S     OPNVIDDEFLT.error             ; no card in this slot, or not this ID
        CMPI.L    #catDisplay<<16+typVideo,spCategory(A0) ; is it a video card
        BNE.S     OPNVIDDEFLT.error
        CMPI.W    #drSwApple,spDrvrSW(A0)       ; with the driver calls of Apple?
        BNE.S     OPNVIDDEFLT.error             ; no
        BSR.W     RDVIDPARAM
        BNE.S     OPNVIDDEFLT.error
        BSR.W     OPENSDRVR
        BNE.S     OPNVIDDEFLT.error
        BSR.W     INITVIDDEFLT
        BNE.S     OPNVIDDEFLT.error
        MOVEQ     #0,D0
        RTS
OPNVIDDEFLT.error:
        MOVEQ     #1,D0
        RTS
