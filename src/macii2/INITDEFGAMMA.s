; INITDEFGAMMA.s
; Gives the gamma table of the ROM to the driver of a screen
; $000A4E-$000AA0
;
; The start of InitVidGlobals.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; INITDEFGAMMA                                                                              $000A4E
;
; Gives the gamma table of the ROM to the driver of a screen. The table corrects the brightness of
; the colors. It is the resource 'gama' 0. The routine does not examine errors.
;
; In:    A0.L  the handle of the graphics device
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: OS/StartMgr/StartInit.a:3835-3952 (the later routine looks in the card first)
;---------------------------------------------------------------------------------------------------
INITDEFGAMMA:
        LINK.W    A6,#-$4C
        MOVEM.L   A2,-(SP)
        MOVEA.L   A0,A2                         ; A2 = the handle of the device
        SUBQ.W    #4,SP                         ; space for the result of _GetResource
        MOVE.L    #'gama',-(SP)
        CLR.W     -(SP)                         ; ID 0
        MOVE.W    #-1,RomMapInsert              ; look in the ROM. The byte after it also becomes $FF: load the resource
        _GetResource
        MOVEA.L   (SP),A0
        _HLock
        LEA       igGammaRec(A6),A1
        MOVE.L    (A0),csGTable(A1)             ; the address of the table
        LEA       igParams(A6),A0               ; A0 = the parameter block
        MOVE.L    A1,csParam(A0)                ; the address of the record
        MOVE.W    #cscSetGamma,csCode(A0)
        CLR.L     ioCompletion(A0)
        CLR.W     ioVRefNum(A0)
        MOVEA.L   (A2),A1
        MOVE.W    gdRefNum(A1),ioRefNum(A0)     ; the video driver
        _Control  +$200                         ; at once, not in a queue
        MOVEA.L   (SP),A0
        _HUnlock
        _ReleaseResource                        ; its argument is the handle, which is still on the stack
        MOVEM.L   (SP)+,A2
        UNLK      A6
        RTS
