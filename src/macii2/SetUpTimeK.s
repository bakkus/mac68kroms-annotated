; SetUpTimeK.s
; Measures the speed of the machine
; $000560-$000634
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SetUpTimeK                                                                                $000560
;
; Measures the speed of the machine. It counts how many times each of 3 small loops operates in one
; millisecond. An interrupt from timer 2 of VIA1 stops the loop. The drivers use the results to
; wait. The first loop is empty, the next one reads the SCC, and the last one reads the SCSI chip.
;
; In:    SR    supervisor state. Only timer 2 can interrupt
; Out:   TimeDBRA    the count of an empty DBF loop in 1 ms
;        TimeSCCDB   the count of a loop with an SCC read in 1 ms
;        TimeSCSIDB  the count of a loop with a SCSI read in 1 ms
; Uses:  D0, D1, A0, A1
; Apple: OS/StartMgr/StartInit.a:2032-2143 (the same method with a table of loops)
;---------------------------------------------------------------------------------------------------
SetUpTimeK:
        MOVE.W    SR,-(SP)
        MOVE.L    AutoInt1,-(SP)                ; the last lines put the vector and SR back
        MOVEA.L   #$50F00000,A1                 ; VIA1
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
        ; This branch goes to a branch that comes back to the next line. The purpose is not known.
        ; The 2 branches put the long after the loop into the processor cache, but not the loop.
        ; For the cache, the source of 1994 first operates the loop 3 times (StartInit.a:2123-2126).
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
TimeDBRADone:
        TST.B     vT2C(A1)                      ; the read clears the interrupt
        NOT.W     D0                            ; the count
        MOVE.W    D0,TimeDBRA
        MOVEA.L   D1,SP                         ; discards the exception frame
        ANDI.W    #$F8FF,SR
        LEA       TimeSCCDBDone(PC),A0
        MOVE.L    A0,AutoInt1
        MOVEA.L   #$50F04000,A0                 ; the SCC
        MOVEQ     #-1,D0                        ; the counter starts at $FFFF
        ; The same 2 branches as at $00058E.
        BRA.S     SetUpTimeK.beginSCC
SetUpTimeK.timeSCC:
        MOVE.B    #$F,vT2C(A1)                  ; $030F = 783 clock pulses of the VIA = 1 ms
        MOVE.B    #3,vT2CH(A1)                  ; starts the timer
SetUpTimeK.countSCC:
        BTST      #0,(A0)                       ; a read of the SCC
        ; The interrupt stops this loop, with the count in D0.
        DBF       D0,SetUpTimeK.countSCC
        BRA.S     TimeSCCDBDone                 ; only a very fast processor gets here
SetUpTimeK.beginSCC:
        BRA.S     SetUpTimeK.timeSCC
TimeSCCDBDone:
        TST.B     vT2C(A1)                      ; the read clears the interrupt
        NOT.W     D0
        MOVE.W    D0,TimeSCCDB
        MOVEA.L   D1,SP                         ; discards the exception frame
        ANDI.W    #$F8FF,SR
        LEA       SetUpTimeK.timeSCSIDone(PC),A0
        MOVE.L    A0,AutoInt1
        MOVEA.L   #$50F10000,A0                 ; the SCSI chip
        MOVEQ     #-1,D0                        ; the counter starts at $FFFF
        ; The same 2 branches as at $00058E.
        BRA.S     SetUpTimeK.beginSCSI
SetUpTimeK.timeSCSI:
        MOVE.B    #$F,vT2C(A1)                  ; $030F = 783 clock pulses of the VIA = 1 ms
        MOVE.B    #3,vT2CH(A1)                  ; starts the timer
SetUpTimeK.countSCSI:
        BTST      #0,sCSR(A0)                   ; a read of the SCSI chip
        ; The interrupt stops this loop, with the count in D0.
        DBF       D0,SetUpTimeK.countSCSI
        BRA.S     SetUpTimeK.timeSCSIDone       ; only a very fast processor gets here
SetUpTimeK.beginSCSI:
        BRA.S     SetUpTimeK.timeSCSI
SetUpTimeK.timeSCSIDone:
        TST.B     vT2C(A1)                      ; the read clears the interrupt
        NOT.W     D0
        MOVE.W    D0,TimeSCSIDB
        MOVEA.L   D1,SP                         ; discards the exception frame
        MOVE.B    #$20,vIER(A1)                 ; disable the interrupt of timer 2
        MOVE.L    (SP)+,AutoInt1                ; the initial vector
        MOVE.W    (SP)+,SR
        RTS
