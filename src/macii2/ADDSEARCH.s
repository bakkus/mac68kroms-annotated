; ADDSEARCH.s
; Adds a search routine of a program to TheGDevice. ADDCOMP adds one for the opposite of a color
; $025C1A-$025C76
;
; The start of UPDATEPIXMAP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ADDSEARCH                                                                                 $025C1A
;
; Adds a routine of a program to TheGDevice. COLOR2INDEX calls it to find the pixel value for a
; color. The new routine comes first in the list.
;
; PROCEDURE AddSearch(searchProc: ProcPtr)
;
; An element of the list is a relocatable block of 8 bytes: the handle of the next element, and the
; address of the routine. ADDCOMP uses the same element.
;
; In:    4(SP).L  address of the routine, or NIL: no change
; Out:   QDErr  0, or cNoMemErr
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/ColorMgr.a:2202-2239
;---------------------------------------------------------------------------------------------------
ADDSEARCH:
        CLR.W     QDErr
        MOVE.L    (SP)+,D2                      ; return address
        MOVE.L    (SP)+,D1                      ; the routine
        BEQ.S     ADDSEARCH.exit                ; NIL
        MOVEQ     #8,D0                         ; size of an element
        _NewHandle
        BNE.S     AddProcNoMem
        MOVEA.L   ([TheGDevice.W,ZA0,ZA0.W]),A1
        MOVE.L    gdSearchProc(A1),D0           ; the element that was first
        MOVE.L    A0,gdSearchProc(A1)
        MOVEA.L   (A0),A0
        MOVE.L    D1,srchproc(A0)
        MOVE.L    D0,nxtSrch(A0)
ADDSEARCH.exit:
        JMP       (ZA0,D2.L)
AddProcNoMem:
        ; In Apple's source this is ProcMemFailure (ColorMgr.a:2237).
        MOVE.W    #cNoMemErr,QDErr
        BRA.S     ADDSEARCH.exit

;---------------------------------------------------------------------------------------------------
; ADDCOMP                                                                                   $025C4C
;
; Adds a routine of a program to TheGDevice. INVERTCOLOR calls it to find the opposite of a color.
; The new routine comes first in the list.
;
; PROCEDURE AddComp(compProc: ProcPtr)
;
; In:    4(SP).L  address of the routine, or NIL: no change
; Out:   QDErr  0, or cNoMemErr
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/ColorMgr.a:2248-2267
;---------------------------------------------------------------------------------------------------
ADDCOMP:
        CLR.W     QDErr
        MOVE.L    (SP)+,D2                      ; return address
        MOVE.L    (SP)+,D1                      ; the routine
        BEQ.S     ADDCOMP.exit                  ; NIL
        MOVEQ     #8,D0                         ; size of an element
        _NewHandle
        BNE.S     AddProcNoMem
        MOVEA.L   ([TheGDevice.W,ZA0,ZA0.W]),A1
        MOVE.L    gdCompProc(A1),D0             ; the element that was first
        MOVE.L    A0,gdCompProc(A1)
        MOVEA.L   (A0),A0
        MOVE.L    D1,compProc(A0)
        MOVE.L    D0,nxtComp(A0)
ADDCOMP.exit:
        JMP       (ZA0,D2.L)
