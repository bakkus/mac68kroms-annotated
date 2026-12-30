; DELSEARCH.s
; Removes a routine that ADDSEARCH added to TheGDevice
; $025C76-$025CA2
;
; The start of UPDATEPIXMAP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; DELSEARCH                                                                                 $025C76
;
; Removes a routine that ADDSEARCH added to TheGDevice. If the list does not have it, the list does
; not change.
;
; PROCEDURE DelSearch(searchProc: ProcPtr)
;
; In:    4(SP).L  address of the routine
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/ColorMgr.a:2278-2314
;---------------------------------------------------------------------------------------------------
DELSEARCH:
        MOVE.L    4(SP),D1
        MOVEA.L   ([TheGDevice.W,ZA0,ZA0.W]),A1
        LEA       gdSearchProc(A1),A1           ; A1 = where the handle of the element is
        MOVE.L    (A1),D2                       ; D2 = the element
DELSEARCH.next:
        BEQ.S     DELSEARCH.DSrchDone           ; end of the list
        MOVEA.L   D2,A0
        MOVEA.L   (A0),A0
        CMP.L     srchproc(A0),D1
        BEQ.S     DELSEARCH.RmvSrch
        LEA       (A0),A1
        MOVE.L    nxtSrch(A0),D2
        BRA.S     DELSEARCH.next
DELSEARCH.RmvSrch:
        MOVE.L    nxtSrch(A0),(A1)              ; the element before it points to the next one
        MOVEA.L   D2,A0
        _DisposHandle
DELSEARCH.DSrchDone:
        RTD       #4
