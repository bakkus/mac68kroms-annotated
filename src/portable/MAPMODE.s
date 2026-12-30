; MAPMODE.s
; Changes a transfer mode of Color QuickDraw to an old one
; $02606C-$026096
;
; The start of GetUByte.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; MAPMODE                                                                                   $02606C
;
; Changes a transfer mode of Color QuickDraw to an old one. All other modes stay the same. The modes
; from $20 to $2F, the highlight mode $32 and $3A change, by their low 3 bits. An average becomes a
; copy, and a maximum becomes srcBic, for example.
;
; In:    D0.W  the mode
; Out:   D0.W  the mode for this QuickDraw
; Uses:  D0
; Map:   MAPMODE
; Apple: QuickDraw/Classic/Pictures.m.a:1975-1998
;---------------------------------------------------------------------------------------------------
MAPMODE:
        CMPI.W    #$1F,D0                       ; an old mode, or one that is not known
        BLS.S     MAPMODE.DONEMODE
        CMPI.W    #$2F,D0
        BLS.S     MAPMODE.MAPIT                 ; $20 to $2F
        CMPI.W    #$32,D0                       ; the highlight mode
        BEQ.S     MAPMODE.MAPIT
        CMPI.W    #$3A,D0                       ; the highlight mode with bit 3
        BNE.S     MAPMODE.DONEMODE
MAPMODE.MAPIT:
        ANDI.W    #7,D0                         ; the kind of the mode
        MOVE.B    MAPMODE.arithMode(PC,D0.W),D0
MAPMODE.DONEMODE:
        RTS
MAPMODE.arithMode:
        DC.B      srcCopy                       ; $20 and $28: average
        DC.B      srcBic                        ; add with a limit
        DC.B      srcXor                        ; add without a limit, highlight, and $3A
        DC.B      srcOr                         ; subtract with a limit
        DC.B      srcOr                         ; transparent
        DC.B      srcBic                        ; maximum
        DC.B      srcXor                        ; subtract without a limit
        DC.B      srcOr                         ; minimum
