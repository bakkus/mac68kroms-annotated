; GETCTABLE.s
; Gets a copy of a color table from a resource 'clut'
; $01EA78-$01EAC0
;
; The start of OPENCPORT.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GETCTABLE                                                                                 $01EA78
;
; Gets a color table from a resource 'clut'. The result is a copy that belongs to the caller, thus
; the caller can change it and free it. The resource stays in memory.
;
; If the first _GetResource gives NIL, the routine looks a second time, and includes the resources
; of the ROM.
;
; In:    4(SP).W  the resource ID
; Out:   (SP).L  the handle of the color table, or NIL after an error, for example no resource or no
;                memory
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/ColorMgr.a:2500, a later version
;---------------------------------------------------------------------------------------------------
GETCTABLE:
        SUBQ.W    #4,SP                         ; space for the result
        MOVE.L    #'clut',-(SP)
        MOVE.W    $C(SP),-(SP)                  ; the ID, above the return address, the result and the type
        JSR       ([$1480.W,ZA0,ZA0.W])         ; _GetResource
        MOVE.L    (SP)+,D0
        BNE.S     GETCTABLE.copy                ; found
        SUBQ.W    #4,SP
        MOVE.L    #'clut',-(SP)
        MOVE.W    $C(SP),-(SP)
        MOVE.W    #-1,RomMapInsert              ; look in the ROM too, for one call. The low byte, TmpResLoad, lets the call load the data
        JSR       ([$1480.W,ZA0,ZA0.W])         ; _GetResource
        MOVE.L    (SP)+,D0
        BEQ.S     GETCTABLE.exit                ; no resource, or an error of its load: NIL
GETCTABLE.copy:
        MOVEA.L   D0,A0
        JSR       ([$1584.W,ZA0,ZA0.W])         ; _HandToHand: A0 = a copy
        BEQ.S     GETCTABLE.copied
        SUBA.L    A0,A0                         ; an error, for example no memory: NIL
GETCTABLE.copied:
        MOVE.L    A0,D0
GETCTABLE.exit:
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDQ.W    #2,SP                         ; remove the ID
        MOVE.L    D0,(SP)                       ; the result
        JMP       (A0)
