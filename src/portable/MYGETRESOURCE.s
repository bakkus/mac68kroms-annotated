; MYGETRESOURCE.s
; Gets a resource for _SndAddModifier and _SndControl with _RGetResource
; $00EF9C-$00F026
;
; The start of CallPascal.s also tells about this file.
;
; FAULTS. MYGETRESOURCE has a fault.

;---------------------------------------------------------------------------------------------------
; MYGETRESOURCE                                                                             $00EF9C
;
; Gets a resource for _SndAddModifier and _SndControl with _RGetResource. It has a special
; case for the 'snth' 5, the sampled sound synthesizer. If the resource file of the application has
; a resource 'WILD' 0, the search starts in the System file. Thus an 'snth' 5 of the application has
; no effect. 'WILD' is the signature of HyperCard.
;
; In:    4(SP).W  ID
;        6(SP).L  type
; Out:   $A(SP).L handle, or 0. The last _UseResFile sets ResErr to 0: the routine loses an error
; Uses:  D0-D2, A0, A1
; Doc:   ProcessMgr/Processes.c:464-468 (the signature)
;---------------------------------------------------------------------------------------------------
MYGETRESOURCE:
        LINK.W    A6,#0
        MOVEM.L   D4-D7/A3,-(SP)
        MOVE.W    8(A6),D5                      ; ID
        MOVE.L    $A(A6),D6                     ; type
        SUBQ.L    #2,SP
        _CurResFile
        MOVE.W    (SP)+,D7                      ; D7 = the current resource file, to put back
        MOVEQ     #0,D0
        MOVE.B    ResLoad,D0
        MOVE.W    D0,D4                         ; D4 = the old ResLoad
        CMPI.W    #sampledSynth,D5
        BNE.S     MYGETRESOURCE.get
        CMPI.L    #synthCodeRsrc,D6
        BNE.S     MYGETRESOURCE.get
        ; An 'snth' 5: look for 'WILD' 0 in the file of the application only, and do not load it.
        MOVE.W    CurApRefNum,-(SP)
        _UseResFile
        MOVEQ     #0,D0
        MOVE.B    D0,-(SP)
        _SetResLoad
        SUBQ.L    #4,SP
        MOVE.L    #'WILD',-(SP)
        MOVEQ     #0,D0
        MOVE.W    D0,-(SP)
        _Get1Resource
        TST.L     (SP)+
        BEQ.S     MYGETRESOURCE.notWild
        MOVE.W    SysMap,-(SP)                  ; start the search in the System file
        _UseResFile
        BRA.S     MYGETRESOURCE.restoreLoad
MYGETRESOURCE.notWild:
        MOVE.W    D7,-(SP)                      ; start it in the current file, as usual
        _UseResFile
MYGETRESOURCE.restoreLoad:
        MOVE.B    D4,-(SP)
        _SetResLoad
MYGETRESOURCE.get:
        SUBQ.L    #4,SP
        MOVE.L    D6,-(SP)
        MOVE.W    D5,-(SP)
        _RGetResource                           ; the search ends with the resources in the ROM
        MOVEA.L   (SP)+,A3
        MOVE.W    D7,-(SP)
        _UseResFile                             ; the current file is as before
        MOVE.L    A3,$E(A6)
        MOVEM.L   -$14(A6),D4-D7/A3
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDQ.W    #6,SP                         ; remove the arguments
        JMP       (A0)
        DC.B      $8D,'MYGETRESOURCE'           ; the name of the routine, for a debugger
        DC.W      0                             ; no constants follow the name
