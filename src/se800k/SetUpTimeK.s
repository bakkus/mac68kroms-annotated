; SetUpTimeK.s
; Measures the speed of the processor
; $00041C-$0004B4
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SetUpTimeK                                                                                $00041C
;
; Measures the speed of the processor. It counts how many times a small loop operates in one
; millisecond. An interrupt from timer 2 of the VIA stops the loop. The drivers use the results to
; wait. The first loop is empty. The other loop reads the SCC.
;
; In:    SR    supervisor state. The VIA has no other interrupt enabled
; Out:   TimeDBRA    the count of an empty DBF loop in 1 ms, 785 on an SE (see LAPTimes)
;        TimeSCCDB   the count of a loop with an SCC read in 1 ms
; Uses:  D0, D1, A0, A1
; Apple: OS/StartMgr/StartInit.a:2050-2143 (the same method with a table of loops)
;---------------------------------------------------------------------------------------------------
SetUpTimeK:
        MOVE.W    SR,-(SP)
        MOVE.L    AutoInt1,-(SP)                ; TimeSCCDBDone puts the vector and SR back
        MOVEA.L   #VBase,A1
        ; Timer 2 counts clock pulses. The $FF in the high byte makes sure that it does not
        ; interrupt too early.
        BCLR      #5,vACR(A1)
        MOVE.B    #$FF,vT2CH(A1)
        MOVE.B    #$A0,vIER(A1)                 ; enable the interrupt of timer 2
        ANDI.W    #$F8FF,SR
        MOVE.L    SP,D1                         ; the interrupt routines go back to this stack
        LEA       TimeDBRADone(PC),A0
        MOVE.L    A0,AutoInt1
        MOVEQ     #-1,D0                        ; the counter starts at $FFFF
        ; This branch goes to a branch that comes back to the next line. It has no function in this
        ; ROM. The Mac II has the same bytes at $00058E. On its 68020, the 2 branches put the long
        ; after the loop into the cache of the processor, but not the loop. The Classic II ($000836)
        ; does not have them. It first operates the loop with a count of 2, for the cache
        ; (StartInit.a:2123 of 1994). This branch possibly has the same purpose.
        BRA.S     SetUpTimeK.begin
SetUpTimeK.time:
        MOVE.B    #$F,vT2C(A1)                  ; $030F = 783 clock pulses of the VIA = 1 ms
        MOVE.B    #3,vT2CH(A1)                  ; starts the timer
        ; The interrupt stops this loop, with the count in D0.
SetUpTimeK.count:
        DBF       D0,SetUpTimeK.count
        BRA.S     TimeDBRADone                  ; only a very fast processor gets here
SetUpTimeK.begin:
        BRA.S     SetUpTimeK.time

;---------------------------------------------------------------------------------------------------
; TimeDBRADone                                                                              $000460
;
; The interrupt routine for the first loop of SetUpTimeK. It keeps the count, and starts the loop
; that reads the SCC. It does not use RTE: it discards the exception frame and continues the work of
; SetUpTimeK.
;
; In:    D0.W  $FFFF less the count
;        D1.L  the stack of SetUpTimeK
;        A1.L  the VIA
; Out:   continues at TimeSCCDBDone
; Uses:  D0, A0
; Name:  ours
;---------------------------------------------------------------------------------------------------
TimeDBRADone:
        TST.B     vT2C(A1)                      ; the read clears the interrupt
        NOT.W     D0                            ; the count
        MOVE.W    D0,TimeDBRA
        MOVEA.L   D1,SP                         ; discards the exception frame
        ANDI.W    #$F8FF,SR
        LEA       TimeSCCDBDone(PC),A0
        MOVE.L    A0,AutoInt1
        MOVEA.L   #SCCRBase,A0
        MOVEQ     #-1,D0
        BRA.S     TimeDBRADone.begin
TimeDBRADone.time:
        MOVE.B    #$F,vT2C(A1)                  ; 1 ms again
        MOVE.B    #3,vT2CH(A1)
TimeDBRADone.count:
        BTST      #0,(A0)                       ; a read of the SCC
        DBF       D0,TimeDBRADone.count
        BRA.S     TimeSCCDBDone
TimeDBRADone.begin:
        BRA.S     TimeDBRADone.time

;---------------------------------------------------------------------------------------------------
; TimeSCCDBDone                                                                             $00049A
;
; The interrupt routine for the loop that reads the SCC. It keeps the count, puts the vector and SR
; back, and returns to the caller of SetUpTimeK.
;
; In:    D0.W  $FFFF less the count
;        D1.L  the stack of SetUpTimeK
;        A1.L  the VIA
; Out:   none
; Uses:  D0
; Name:  ours
;---------------------------------------------------------------------------------------------------
TimeSCCDBDone:
        TST.B     vT2C(A1)                      ; the read clears the interrupt
        NOT.W     D0
        MOVE.W    D0,TimeSCCDB
        MOVEA.L   D1,SP                         ; discards the exception frame
        MOVE.B    #$20,vIER(A1)                 ; disable the interrupt of timer 2
        MOVE.L    (SP)+,AutoInt1
        MOVE.W    (SP)+,SR
        RTS
