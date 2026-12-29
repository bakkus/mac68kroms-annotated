; ChannelModifier.s
; Does the commands that control a channel
; $005232-$00538C
;
; The start of CallPascal.s also tells about this file.
;
; FAULTS. ChannelModifier has a fault.

;---------------------------------------------------------------------------------------------------
; ChannelModifier                                                                           $005232
;
; Does the commands that control a channel. A command comes here after the last stub of the list,
; but not a nullCmd. The jump table has the commands 3 to 31. The channel itself uses only 9 of
; them, and ignores all others.
;
; In:    4(SP).L  channel
;        8(SP).L  command, 8 bytes
; Out:   none
; Uses:  D0, D1, A0, A1 and what a call-back routine changes
; Doc:   Inside Macintosh V, The Sound Manager, Command Descriptions
;---------------------------------------------------------------------------------------------------
ChannelModifier:
        MOVEM.L   D2-D4/A2-A3,-(SP)
        MOVEA.L   $18(SP),A2                    ; channel
        MOVEA.L   $1C(SP),A3                    ; command
        MOVE.W    cmd(A3),D0
        CMPI.W    #quietCmd,D0
        BLT.W     ChannelModifier.done
        CMPI.W    #tempoCmd,D0                  ; the last command in the table
        BGT.W     ChannelModifier.done
        ADD.W     D0,D0
        MOVE.W    0(PC,D0.W),D0                 ; the table has offsets from its own start
        JMP       ChannelModifier.table(PC,D0.W)
ChannelModifier.table:
        DC.W   ChannelModifier.quiet-ChannelModifier.table ; 3 quietCmd
        DC.W   ChannelModifier.flush-ChannelModifier.table ; 4 flushCmd
        DC.W   ChannelModifier.done-ChannelModifier.table,ChannelModifier.done-ChannelModifier.table,ChannelModifier.done-ChannelModifier.table,ChannelModifier.done-ChannelModifier.table,ChannelModifier.done-ChannelModifier.table ; 5 to 9
        DC.W   ChannelModifier.wait-ChannelModifier.table ; 10 waitCmd
        DC.W   ChannelModifier.pause-ChannelModifier.table ; 11 pauseCmd
        DC.W   ChannelModifier.resume-ChannelModifier.table ; 12 resumeCmd
        DC.W   ChannelModifier.callBack-ChannelModifier.table ; 13 callBackCmd
        DC.W   ChannelModifier.sync-ChannelModifier.table ; 14 syncCmd
        DC.W   ChannelModifier.done-ChannelModifier.table,ChannelModifier.done-ChannelModifier.table,ChannelModifier.done-ChannelModifier.table,ChannelModifier.done-ChannelModifier.table ; 15 to 18, 15 = emptyCmd
        DC.W   ChannelModifier.done-ChannelModifier.table,ChannelModifier.done-ChannelModifier.table,ChannelModifier.done-ChannelModifier.table ; 19 to 21: 20 = tickleCmd, 21 = requestNextCmd
        DC.W   ChannelModifier.howOften-ChannelModifier.table ; 22 howOftenCmd
        DC.W   ChannelModifier.wakeUp-ChannelModifier.table ; 23 wakeUpCmd
        DC.W   ChannelModifier.done-ChannelModifier.table,ChannelModifier.done-ChannelModifier.table,ChannelModifier.done-ChannelModifier.table,ChannelModifier.done-ChannelModifier.table ; 24 to 27
        DC.W   ChannelModifier.done-ChannelModifier.table,ChannelModifier.done-ChannelModifier.table,ChannelModifier.done-ChannelModifier.table,ChannelModifier.done-ChannelModifier.table ; 28 to 31
ChannelModifier.quiet:
        ORI.W     #sfQuiet,sndFlags(A2)         ; SndDisposeChannel waits for this flag
        BRA.W     ChannelModifier.done
ChannelModifier.flush:
        MOVE.W    #-1,sndQHead(A2)              ; the queue is empty
        CLR.W     sndQTail(A2)
        ORI.W     #sfEmpty,sndFlags(A2)         ; an emptyCmd is due
        BRA.W     ChannelModifier.done
ChannelModifier.wait:
        MOVE.W    param1(A3),D0                 ; duration in half milliseconds, with a sign: 32767 is the longest
        EXT.L     D0
        ADD.L     D0,sndWait(A2)
        MOVE.L    sndWait(A2),-(SP)
        BRA.W     ChannelModifier.setAlarm      ; wake up at the end of the wait
ChannelModifier.pause:
        ORI.W     #sfPause,sndFlags(A2)
        BRA.W     ChannelModifier.done
ChannelModifier.resume:
        ANDI.W    #~(sfPause+sfSync),sndFlags(A2)
        CLR.L     sndWait(A2)                   ; no more wait
        CMPI.W    #-1,sndQHead(A2)
        BEQ.W     ChannelModifier.done          ; no command waits
        CLR.L     -(SP)                         ; time 0: go on at the next interrupt
        BRA.W     ChannelModifier.setAlarm
ChannelModifier.callBack:
        TST.L     callBack(A2)
        BEQ.W     ChannelModifier.done          ; the program gave no routine
        MOVE.L    A2,-(SP)
        MOVE.L    A3,-(SP)
        MOVE.L    callBack(A2),-(SP)            ; MyCallBack (chan, cmd). A record of 8 bytes goes as its address
        JSR       CallPascal(PC)
        BRA.W     ChannelModifier.done
        ; A syncCmd stops this channel. Then it counts down each channel of the list that waits with
        ; the same identifier, also this one. Thus the count of a channel includes the channel
        ; itself.
ChannelModifier.sync:
        MOVEQ     #~sfSync,D2
        MOVEQ     #-1,D3                        ; sndQHead of an empty queue
        MOVEA.L   A3,A0
        LEA       sndCmdNow(A2),A1              ; the channel keeps its syncCmd
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        ORI.W     #sfSync,sndFlags(A2)
        MOVEA.L   SMGlobals,A0                  ; smFirstChan is at 0, as nextChan is
        BRA.S     ChannelModifier.getNext
ChannelModifier.nextChan:
        MOVEA.L   D4,A0
        BTST      #3,sndFlags+1(A0)             ; bit of sfSync
        BEQ.S     ChannelModifier.skip          ; this channel does not wait
        MOVE.L    param2(A3),D0                 ; the identifier
        MOVEA.L   D4,A0
        CMP.L     sndCmdNow+param2(A0),D0
        BNE.S     ChannelModifier.skip          ; a different identifier
        MOVEA.L   D4,A0
        SUBQ.W    #1,sndCmdNow+param1(A0)
        BNE.S     ChannelModifier.skip          ; more channels must come
        MOVE.W    D2,D0
        MOVEA.L   D4,A0
        AND.W     D0,sndFlags(A0)               ; the last one came: release this channel
        ; A2 is the channel of the command, not the released channel in D4. If the queue of A2 is
        ; empty, no alarm comes for the released channel here.
        MOVE.W    sndQHead(A2),D0
        EXT.L     D0
        CMP.L     D3,D0
        BEQ.W     ChannelModifier.skip
        CLR.L     -(SP)                         ; time 0: go on at the next interrupt
        JSR       WriteMinTimer(PC)
        ADDQ.L    #4,SP
ChannelModifier.skip:
        MOVEA.L   D4,A0
ChannelModifier.getNext:
        MOVE.L    nextChan(A0),D4
        TST.L     D4
        BEQ.S     ChannelModifier.done          ; end of the list
        BRA.S     ChannelModifier.nextChan
ChannelModifier.howOften:
        MOVEA.L   param2(A3),A0                 ; the modifier stub
        MOVE.W    param1(A3),D0                 ; the period, in half milliseconds
        EXT.L     D0
        MOVE.L    D0,msEvery(A0)
        BRA.S     ChannelModifier.setCount
ChannelModifier.wakeUp:
        MOVEA.L   param2(A3),A0                 ; the modifier stub
        MOVE.W    param1(A3),D0                 ; time until one tickleCmd. The period of an earlier howOftenCmd stays
        EXT.L     D0
ChannelModifier.setCount:
        MOVE.L    D0,msCount(A0)
        MOVE.L    msCount(A0),-(SP)
ChannelModifier.setAlarm:
        JSR       WriteMinTimer(PC)
        ADDQ.L    #4,SP
ChannelModifier.done:
        MOVEM.L   (SP)+,D2-D4/A2-A3
        RTS
