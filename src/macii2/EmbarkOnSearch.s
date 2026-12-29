; EmbarkOnSearch.s
; Sets the registers for the search in FindStartupDevice
; $0015BE-$0015EA
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; EmbarkOnSearch                                                                            $0015BE
;
; Sets the registers for the search in FindStartupDevice.
;
; Out:   D3.W, D4, D6, A2-A4  as in FindStartupDevice
;        D3, high word        a reserved byte and the type of the operating system, from
;                             _GetOSDefault
; Uses:  D0, D3, D4, D6, A0, A2-A4
; Apple: OS/StartMgr/StartSearch.a:377 (the same purpose)
;---------------------------------------------------------------------------------------------------
EmbarkOnSearch:
        SUBQ.L    #4,SP                         ; space for the default startup disk
        MOVEA.L   SP,A0
        _GetDefaultStartup
        MOVE.W    (SP)+,D3                      ; the drive number. For a card: a device and a partition
        MOVE.W    (SP)+,D4                      ; the driver. Positive for a card: its slot and the ID of its sResource
        SUBQ.L    #2,SP                         ; space for the type of the operating system
        MOVEA.L   SP,A0
        _GetOSDefault
        SWAP      D3
        MOVE.W    (SP)+,D3                      ; into the high word of D3
        SWAP      D3
        SUBA.L    A2,A2                         ; start at the first drive
        LEA       IsItFlopOrDef(PC),A3          ; accept only floppy drives and all drives of the default driver
        TST.W     D4
        BNE.S     EmbarkOnSearch.haveTest       ; there is a default disk
        LEA       IsItAnything(PC),A3
EmbarkOnSearch.haveTest:
        MOVEA.L   Ticks,A4                      ; the icon can change immediately
        CLR.W     D6
        RTS
