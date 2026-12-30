; ChannelModifier.s
; Does the commands that control a channel
; $00F1C4-$00F35C
;
; The start of CallPascal.s also tells about this file.
;
; FAULTS. ChannelModifier has a fault.

;---------------------------------------------------------------------------------------------------
; ChannelModifier                                                                           $00F1C4
;
; Does the commands that control a channel. A command comes here after the last stub of the list,
; but not a nullCmd. _SndControl with the ID 0 also calls the routine, with the channel NIL. The
; routine does 9 commands and ignores all others.
;
; In:    4(SP).L  channel
;        8(SP).L  command, 8 bytes
; Out:   none
; Uses:  D0-D2, A0, A1 and what a call-back routine changes
; Doc:   Inside Macintosh V, The Sound Manager, Command Descriptions
;---------------------------------------------------------------------------------------------------
ChannelModifier:
        LINK.W    A6,#0
        MOVEM.L   D3/A3-A4,-(SP)
        MOVEA.L   8(A6),A4                      ; channel
        MOVEA.L   $C(A6),A0                     ; command
        ; Find the case: each subtraction goes from one command number to the next one.
        MOVE.W    (A0),D0
        SUBQ.W    #3,D0                         ; quietCmd = 3
        BEQ.S     ChannelModifier.quiet
        SUBQ.W    #1,D0                         ; flushCmd = 4
        BEQ.S     ChannelModifier.flush
        SUBQ.W    #6,D0                         ; waitCmd = 10
        BEQ.S     ChannelModifier.wait
        SUBQ.W    #1,D0                         ; pauseCmd = 11
        BEQ.S     ChannelModifier.pause
        SUBQ.W    #1,D0                         ; resumeCmd = 12
        BEQ.S     ChannelModifier.resume
        SUBQ.W    #1,D0                         ; callBackCmd = 13
        BEQ.W     ChannelModifier.callBack
        SUBQ.W    #1,D0                         ; syncCmd = 14
        BEQ.W     ChannelModifier.sync
        SUBQ.W    #8,D0                         ; howOftenCmd = 22
        BEQ.W     ChannelModifier.howOften
        SUBQ.W    #1,D0                         ; wakeUpCmd = 23
        BEQ.W     ChannelModifier.wakeUp
        SUBQ.W    #7,D0                         ; scaleCmd = 30: no work here
        BEQ.W     ChannelModifier.done
        SUBQ.W    #1,D0                         ; tempoCmd = 31: no work here
        BEQ.W     ChannelModifier.done
        BRA.W     ChannelModifier.done
ChannelModifier.quiet:
        ORI.W     #sfQuiet,sndFlags(A4)         ; SndDisposeChannel waits for this flag
        BRA.W     ChannelModifier.done
ChannelModifier.flush:
        MOVE.W    #-1,sndQHead(A4)              ; the queue is empty
        CLR.W     sndQTail(A4)
        ORI.W     #sfEmpty,sndFlags(A4)         ; an emptyCmd is due
        BRA.W     ChannelModifier.done
ChannelModifier.wait:
        MOVEA.L   $C(A6),A0
        MOVE.W    param1(A0),D0                 ; duration in half milliseconds, with a sign: 32767 is the longest
        EXT.L     D0
        ADD.L     D0,sndWait(A4)
        MOVE.L    sndWait(A4),-(SP)             ; wake up at the end of the wait
        JSR       WriteMinTimer(PC)
        ADDQ.L    #4,SP
        BRA.W     ChannelModifier.done
ChannelModifier.pause:
        ORI.W     #sfPause,sndFlags(A4)
        BRA.W     ChannelModifier.done
ChannelModifier.resume:
        ANDI.W    #~(sfPause+sfSync),sndFlags(A4)
        MOVEQ     #0,D0
        MOVE.L    D0,sndWait(A4)                ; no more wait
        MOVE.W    sndQHead(A4),D1
        EXT.L     D1
        MOVEQ     #-1,D2
        CMP.L     D1,D2
        BEQ.W     ChannelModifier.done          ; no command waits
        MOVEQ     #0,D0                         ; time 0: go on at the next interrupt
        MOVE.L    D0,-(SP)
        JSR       WriteMinTimer(PC)
        ADDQ.L    #4,SP
        BRA.W     ChannelModifier.done
ChannelModifier.callBack:
        TST.L     callBack(A4)
        BEQ.W     ChannelModifier.done          ; the program gave no routine
        ; MyCallBack (chan, cmd). A record of 8 bytes goes as its address.
        MOVE.L    A4,-(SP)
        MOVE.L    $C(A6),-(SP)
        MOVE.L    callBack(A4),-(SP)
        JSR       CallPascal(PC)
        BRA.W     ChannelModifier.done
        ; A syncCmd stops this channel. Then it counts down each channel of the list that waits with
        ; the same identifier, also this one. Thus the count of a channel includes the channel
        ; itself.
ChannelModifier.sync:
        MOVEA.L   $C(A6),A0
        LEA       sndCmdNow(A4),A1              ; the channel keeps its syncCmd
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        ORI.W     #sfSync,sndFlags(A4)
        JSR       SMGlobalLoc(PC)
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        MOVEA.L   (A0),A3                       ; smFirstChan
        BRA.S     ChannelModifier.check
ChannelModifier.nextChan:
        MOVEQ     #sfSync,D0
        AND.W     sndFlags(A3),D0
        BEQ.S     ChannelModifier.skip          ; this channel does not wait
        MOVEA.L   $C(A6),A0
        MOVE.L    sndCmdNow+param2(A3),D0
        CMP.L     param2(A0),D0                 ; the identifier
        BNE.S     ChannelModifier.skip          ; a different identifier
        SUBQ.W    #1,sndCmdNow+param1(A3)
        TST.W     sndCmdNow+param1(A3)
        BNE.S     ChannelModifier.skip          ; more channels must come
        ANDI.W    #~sfSync,sndFlags(A3)         ; the last one came: release this channel
        ; A4 is the channel of the command, not the released channel in A3. If the queue of A4 is
        ; empty, no alarm comes for the released channel here.
        MOVE.W    sndQHead(A4),D0
        EXT.L     D0
        MOVEQ     #-1,D1
        CMP.L     D0,D1
        BEQ.S     ChannelModifier.skip
        MOVEQ     #0,D0                         ; time 0: go on at the next interrupt
        MOVE.L    D0,-(SP)
        JSR       WriteMinTimer(PC)
        ADDQ.L    #4,SP
ChannelModifier.skip:
        MOVEA.L   (A3),A3                       ; nextChan
ChannelModifier.check:
        MOVE.L    A3,D0
        BNE.S     ChannelModifier.nextChan
        BRA.S     ChannelModifier.done
ChannelModifier.howOften:
        MOVEA.L   $C(A6),A0
        MOVEA.L   param2(A0),A3                 ; the modifier stub
        MOVEA.L   $C(A6),A0
        MOVE.W    param1(A0),D0                 ; the period, in half milliseconds
        EXT.L     D0
        MOVE.L    D0,msEvery(A3)
        MOVE.L    D0,msCount(A3)
        MOVE.L    msCount(A3),-(SP)
        JSR       WriteMinTimer(PC)
        ADDQ.L    #4,SP
        BRA.S     ChannelModifier.done
ChannelModifier.wakeUp:
        MOVEA.L   $C(A6),A0
        MOVEA.L   param2(A0),A3                 ; the modifier stub
        MOVEA.L   $C(A6),A0
        MOVE.W    param1(A0),D0                 ; time until one tickleCmd. The period of an earlier howOftenCmd stays
        EXT.L     D0
        MOVE.L    D0,msCount(A3)
        MOVE.L    msCount(A3),-(SP)
        JSR       WriteMinTimer(PC)
        ADDQ.L    #4,SP
ChannelModifier.done:
        MOVEM.L   -$C(A6),D3/A3-A4
        UNLK      A6
        RTS
        DC.B      $8F,'ChannelModifier'         ; the name of the routine, for a debugger
        DC.W      0                             ; no constants follow the name
