; NMFILTER.s
; The filter procedure for the alert of DoDialog
; $015D3C-$015DE8
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; NMFILTER                                                                                  $015D3C
;
; The filter procedure for the alert of DoDialog. Return and Enter are the same as a click on the
; button, as in the usual filter. The special work is at the end: if _NMRemove removed the request
; of this alert, the filter ends the alert.
;
; Name:  Apple, NotificationMgr.c:516
; In:    $C(SP).L  the dialog
;        8(SP).L  the event
;        4(SP).L  address of a word for the item number
; Out:   $10(SP).B  1 = end the dialog, 0 = the Dialog Manager processes the event
;        the word at 4(SP).L  1 for Return or Enter
; Uses:  D0-D2, A0, A1, and what the control definition and ResErrProc change
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:512-543
;---------------------------------------------------------------------------------------------------
NMFILTER:
        LINK.W    A6,#-$E
        MOVEM.L   D7/A3-A4,-(SP)
        MOVEA.L   $10(A6),A4                    ; A4 = the dialog
        MOVEA.L   $C(A6),A3                     ; A3 = the event
        MOVEQ     #keyDwnEvt,D0
        CMP.W     evtNum(A3),D0
        BNE.S     NMFILTER.noKey
        MOVE.L    #$FF,D7
        AND.L     evtMessage(A3),D7             ; D7 = the character
        CMPI.B    #3,D7                         ; Enter
        BEQ.S     NMFILTER.endKey
        CMPI.B    #$D,D7                        ; Return
        BNE.S     NMFILTER.noKey
NMFILTER.endKey:
        MOVE.L    A4,-(SP)
        MOVEQ     #1,D0                         ; item 1: the button
        MOVE.W    D0,-(SP)
        PEA       -$E(A6)
        PEA       -$C(A6)
        PEA       -8(A6)
        _GetDItem
        MOVEQ     #ctrlItem+btnCtrl,D0
        CMP.W     -$E(A6),D0
        BNE.S     NMFILTER.hit                  ; not an enabled button: no flash
        MOVE.L    -$C(A6),-(SP)
        MOVEQ     #inButton,D0                  ; invert the button for 8 ticks
        MOVE.W    D0,-(SP)
        _HiliteControl
        PEA       -8(A6)                        ; an address for the time that Delay gives. Delay does not use it
        MOVEQ     #8,D0
        MOVE.L    D0,-(SP)
        JSR       Delay(PC)
        MOVE.L    -$C(A6),-(SP)
        MOVEQ     #0,D0
        MOVE.W    D0,-(SP)
        _HiliteControl                          ; the usual state
        ADDQ.L    #8,SP
NMFILTER.hit:
        MOVEA.L   8(A6),A0
        MOVE.W    #1,(A0)                       ; item 1
        MOVE.B    #1,$14(A6)
        BRA.S     NMFILTER.done
NMFILTER.noKey:
        MOVEA.L   BNMQHd,A0
        MOVEQ     #nmfAlertOff,D0
        AND.W     (A0),D0
        BEQ.S     NMFILTER.pass                 ; the request is in the queue: no work
        MOVE.B    #1,$14(A6)                    ; the request is not in the queue: end the alert
        BRA.S     NMFILTER.done
NMFILTER.pass:
        CLR.B     $14(A6)
NMFILTER.done:
        MOVEM.L   -$1A(A6),D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$C,SP
        JMP       (A0)
        DC.B      $80+8,'NMFILTER',0            ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
