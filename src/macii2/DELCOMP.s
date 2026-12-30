; DELCOMP.s
; Removes a routine that ADDCOMP added to TheGDevice
; $025CA2-$025CCE
;
; The start of UPDATEPIXMAP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; DELCOMP                                                                                   $025CA2
;
; Removes a routine that ADDCOMP added to TheGDevice. If the list does not have it, the list does
; not change.
;
; PROCEDURE DelComp(compProc: ProcPtr)
;
; In:    4(SP).L  address of the routine
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/ColorMgr.a:2324-2346
;---------------------------------------------------------------------------------------------------
DELCOMP:
        MOVE.L    4(SP),D1
        MOVEA.L   ([TheGDevice.W,ZA0,ZA0.W]),A1
        LEA       gdCompProc(A1),A1             ; A1 = where the handle of the element is
        MOVE.L    (A1),D2                       ; D2 = the element
DELCOMP.next:
        BEQ.S     DELCOMP.DCompDone             ; end of the list
        MOVEA.L   D2,A0
        MOVEA.L   (A0),A0
        CMP.L     compProc(A0),D1
        BEQ.S     DELCOMP.RmvComp
        LEA       (A0),A1
        MOVE.L    nxtComp(A0),D2
        BRA.S     DELCOMP.next
DELCOMP.RmvComp:
        MOVE.L    nxtComp(A0),(A1)              ; the element before it points to the next one
        MOVEA.L   D2,A0
        _DisposHandle
DELCOMP.DCompDone:
        RTD       #4
