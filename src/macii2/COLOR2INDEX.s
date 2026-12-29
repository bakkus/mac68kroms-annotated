; COLOR2INDEX.s
; Changes a color to the pixel value for TheGDevice: the index of a near color in its color table
; $0256C6-$02573E
;
; The start of UPDATEPIXMAP.s also tells about this file.
;
; FAULTS. COLOR2INDEX has a fault.

;---------------------------------------------------------------------------------------------------
; COLOR2INDEX                                                                               $0256C6
;
; Changes a color to the pixel value for TheGDevice: the index of a near color in its color
; table.
;
; FUNCTION Color2Index(myColor: RGBColor): LONGINT
;
; A program can add its own routines for this to the device (ADDSEARCH). The routine calls them one
; after another, until one gives TRUE. If all give FALSE, ITABMATCH finds the color. A device with
; direct colors has no color table, thus it must have a routine.
;
; There is a fault: after an error D0 is -1, but the code then loads D0 from the local variable. If
; no routine wrote to this variable, the result is a value from the stack.
;
; In:    4(SP).L  address of the RGBColor
; Out:   8(SP).L  the index
;        QDErr    cMatchErr = no color found
; Uses:  D0-D2, A0, A1, and what the routines change
; Apple: QuickDraw/ColorMgr.a:1236-1329. Later: direct colors, and no lock of the search element
;---------------------------------------------------------------------------------------------------
COLOR2INDEX:
        LINK.W    A6,#-c2iIndex
        MOVE.L    A2,-(SP)
        CLR.W     QDErr
        MOVEA.L   ([TheGDevice.W,ZA0,ZA0.W]),A2 ; the device
        MOVE.L    gdSearchProc(A2),D0           ; its first search element
COLOR2INDEX.nextProc:
        BEQ.S     COLOR2INDEX.default           ; no more
        MOVEA.L   D0,A2                         ; A2 = the element
        MOVEA.L   D0,A0
        _HLock                                  ; it must not move during the call
        SUBQ.W    #2,SP                         ; space for the BOOLEAN. The routine must write it
        MOVE.L    c2iColor(A6),-(SP)
        PEA       -c2iIndex(A6)
        MOVEA.L   (A2),A0
        MOVEA.L   srchproc(A0),A0
        JSR       (A0)                          ; FUNCTION (VAR rgb: RGBColor; VAR position: LONGINT): BOOLEAN
        MOVEA.L   A2,A0
        _HUnlock
        TST.B     (SP)+
        BNE.S     COLOR2INDEX.result            ; TRUE: it found the color
        MOVEA.L   (A2),A0
        MOVE.L    nxtSrch(A0),D0
        BRA.S     COLOR2INDEX.nextProc
COLOR2INDEX.result:
        MOVE.L    -c2iIndex(A6),D0
        MOVE.L    D0,c2iResult(A6)
        MOVEA.L   (SP)+,A2
        UNLK      A6
        RTD       #4
        ; No routine found the color.
COLOR2INDEX.default:
        MOVEA.L   ([TheGDevice.W,ZA0,ZA0.W]),A0
        CMPI.W    #directType,gdType(A0)
        BEQ.S     COLOR2INDEX.noMatch           ; direct colors: there is no inverse table
        CLR.B     -(SP)
        MOVE.L    c2iColor(A6),-(SP)
        PEA       -c2iIndex(A6)
        JSR       ([$1C44.W,ZA0,ZA0.W])         ; trap $AB91: ITABMATCH
        TST.B     (SP)+
        BNE.S     COLOR2INDEX.toResult          ; found
COLOR2INDEX.noMatch:
        MOVE.W    #cMatchErr,QDErr
        MOVEQ     #-1,D0                        ; no effect: the code at .result loads D0 again
COLOR2INDEX.toResult:
        BRA.S     COLOR2INDEX.result
