; FROVIDEO.s
; Starts the main screen
; $000B58-$000BA8
;
; The start of InitVidGlobals.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; FROVIDEO                                                                                  $000B58
;
; Starts the main screen. It tries the video card in the parameter RAM first. If this card does not
; operate, it tries each video card of all slots, from slot 0 up. If no card operates, it makes a
; small screen in RAM.
;
; In:    A0.L  a parameter block for _Open
; Out:   the variables of the screen and of its graphics device
; Uses:  D0-D2, A0-A2
; Apple: OS/StartMgr/StartInit.a:3520-3571
;---------------------------------------------------------------------------------------------------
FROVIDEO:
        MOVEA.L   A0,A1                         ; A1 = the parameter block for _Open
        LINK.W    A6,#-$38                      ; space for a Slot Manager block (spBlock)
        MOVEA.L   SP,A0
        BSR.W     OPNVIDDEFLT
        BEQ.S     FROVIDEO.End                  ; the card of the parameter RAM is good
        MOVE.L    #catDisplay<<16+typVideo,spCategory(A0) ; look for a video card
        MOVE.W    #drSwApple,spDrvrSW(A0)       ; with the driver calls of Apple
        MOVE.B    #1,spTBMask(A0)               ; the hardware type is of no importance
        CLR.B     spSlot(A0)                    ; start with slot 0
        CLR.B     spId(A0)
        CLR.B     spExtDev(A0)
FROVIDEO.NextVidsRsrc:
        MOVEQ     #sNextTypeSRsrc,D0            ; the next card after spSlot and spId
        _SlotManager
        BEQ.S     FROVIDEO.found
        BSR.W     INITDUMMYSCREEN               ; no more cards
        BRA.S     FROVIDEO.End
FROVIDEO.found:
        BSR.W     RDVIDPARAM
        BNE.S     FROVIDEO.NextVidsRsrc
        BSR.W     OPENSDRVR
        BNE.S     FROVIDEO.NextVidsRsrc
        BSR.W     INITVIDDEFLT
        BNE.S     FROVIDEO.NextVidsRsrc
FROVIDEO.End:
        UNLK      A6
        RTS
