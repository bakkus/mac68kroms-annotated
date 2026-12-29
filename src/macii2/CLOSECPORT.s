; CLOSECPORT.s
; Closes a port
; $01EA00-$01EA64
;
; The start of OPENCPORT.s also tells about this file.
;
; FAULTS. CLOSECPORT has a fault.

;---------------------------------------------------------------------------------------------------
; CLOSECPORT                                                                                $01EA00
;
; Closes a port. It takes the port out of PortList and frees the memory of its regions. For a color
; port it also frees the pixel map, the record grafVars, and the patterns of the old kind. The port
; record itself belongs to the program.
;
; A pattern with patType 0 is one that OLDPATTONEW made from 8 bytes, thus it belongs to the port.
; All others belong to the program. The color table belongs to the device, and it stays.
;
; There is a fault. DISPOSCCURSOR puts NIL into the field of a pattern that the program freed. This
; routine does not look for NIL. It then takes the long word at address 0 as the address of the
; pattern. If the word there is 0, it calls _DisposPixPat with NIL. A patch of Apple corrects this
; (PatchIIROM.a:3355-3357, 3376-3415).
;
; Map:   CLOSECPORT and CLOSEPORT
; In:    4(SP).L  the port, old or color
; Out:   none. The routine removes the argument
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/ColorAsm.a:336-407
;---------------------------------------------------------------------------------------------------
CLOSECPORT:
ClosePort:
        MOVE.L    4(SP),-(SP)
        JSR       DELPORTLIST(PC)
        MOVEA.L   4(SP),A0
        MOVEA.L   clipRgn(A0),A0
        _DisposHandle
        MOVEA.L   4(SP),A0
        MOVEA.L   visRgn(A0),A0
        _DisposHandle
        MOVEA.L   4(SP),A0
        TST.W     portVersion(A0)               ; bit 15 = a color port
        BPL.S     CLOSECPORT.done               ; an old port has no more blocks
        ; Free the patterns that belong to the port.
        MOVE.L    bkPixPat(A0),-(SP)
        MOVE.L    pnPixPat(A0),-(SP)
        MOVE.L    fillPixPat(A0),-(SP)
        MOVEQ     #2,D0                         ; 3 patterns
CLOSECPORT.pattern:
        MOVEA.L   (SP)+,A0                      ; the last one first
        TST.W     ([A0,ZA0.W])                  ; patType. The code does not look for NIL
        BNE.S     CLOSECPORT.next               ; not 0: a pattern of the program
        MOVE.W    D0,-(SP)                      ; keep the counter
        MOVE.L    A0,-(SP)
        JSR       ([$1620.W,ZA0,ZA0.W])         ; _DisposPixPat
        MOVE.W    (SP)+,D0
CLOSECPORT.next:
        DBF       D0,CLOSECPORT.pattern
        MOVEA.L   4(SP),A0
        MOVEA.L   portPixMap(A0),A0             ; without its color table, which belongs to the device
        _DisposHandle
        MOVEA.L   4(SP),A0
        MOVEA.L   grafVars(A0),A0
        _DisposHandle
CLOSECPORT.done:
        RTD       #4
