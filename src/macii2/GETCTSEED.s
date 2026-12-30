; GETCTSEED.s
; Gives a new seed for a color table
; $01EAD8-$01EAFE
;
; The start of OPENCPORT.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GETCTSEED                                                                                 $01EAD8
;
; Gives a new seed for a color table. Each change of a table needs a new seed, because QuickDraw
; compares only the seeds to know if 2 tables are the same.
;
; The numbers below minSeed ($3FF) are for tables from resources, whose seed is the resource ID.
; Thus the routine never gives one of them.
;
; In:    TableSeed  the last seed
; Out:   4(SP).L  the new seed. The caller makes the space for it before the call
;        TableSeed  the same value
; Uses:  no registers
; Apple: QuickDraw/ColorAsm.a:466-484
;---------------------------------------------------------------------------------------------------
GETCTSEED:
        MOVE.L    D0,-(SP)
        MOVE.L    TableSeed,D0
        ADDQ.L    #1,D0
        BMI.S     GETCTSEED.SeedOK              ; from $80000000 on, the number is large enough
        CMPI.L    #minSeed,D0
        BGT.S     GETCTSEED.SeedOK
        MOVE.L    #minSeed,D0                   ; the first seed after the start of the machine
GETCTSEED.SeedOK:
        MOVE.L    D0,TableSeed
        MOVE.L    (SP)+,D0
        MOVE.L    TableSeed,4(SP)
        RTS
