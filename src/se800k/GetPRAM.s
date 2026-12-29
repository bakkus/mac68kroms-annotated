; GetPRAM.s
; Reads the parameter RAM, and gets the times for the keys, the mouse button and the caret
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GetPRAM
;
; Reads the parameter RAM, which is in the clock chip, and in the Portable in the power chip. It
; gets the times for the keys, the mouse button and the caret from it. Each time has 4 bits.
;
; Out:   KeyRepThresh  the time between repeats of a key, in ticks
;        KeyThresh     the time before the first repeat, in ticks
;        CaretTime     the time between flashes of the caret, in ticks
;        DoubleTime    the maximum time for a double click, in ticks
; Uses:  D0, D1
; Apple: OS/StartMgr/StartInit.a:2633-2665
;---------------------------------------------------------------------------------------------------
GetPRAM:
        _InitUtil                               ; copies the parameter RAM to low memory
        MOVEQ     #0,D1
        MOVE.B    SPKbd,D1                      ; high 4 bits = the delay, low 4 bits = the rate
        MOVEQ     #$F,D0
        AND.W     D1,D0
        BNE.S     GetPRAM.haveRate
        MOVEQ     #$48,D0                       ; rate 0: 144 ticks, very slow
GetPRAM.haveRate:
        ADD.W     D0,D0                         ; the unit is 2 ticks
        MOVE.W    D0,KeyRepThresh
        LSR.W     #4,D1
        BNE.S     GetPRAM.haveDelay
        MOVE.W    #$1FFF,D1                     ; delay 0: 9 minutes, thus almost never
GetPRAM.haveDelay:
        LSL.W     #2,D1                         ; the unit is 4 ticks
        MOVE.W    D1,KeyThresh
        MOVE.B    SPClikCaret,D1                ; high 4 bits = double click, low 4 bits = caret
        MOVEQ     #$F,D0
        AND.B     D1,D0
        LSL.B     #2,D0                         ; the unit is 4 ticks
        MOVE.L    D0,CaretTime
        LSR.B     #2,D1                         ; the high 4 bits, times 4, in one shift
        MOVEQ     #$3C,D0
        AND.B     D1,D0
        MOVE.L    D0,DoubleTime
        RTS
