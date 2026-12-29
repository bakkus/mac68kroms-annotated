; EmbarkOnSearch.s
; Sets the registers for the search in FindStartupDevice
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; EmbarkOnSearch
;
; Sets the registers for the search in FindStartupDevice.
;
; Out:   D3.W  the default drive number, or -1 = all drives of the driver
;        D4.W  the driver of the default startup disk, or 0
;        D6.W  0: the state of the disk icon, see VisualUpdate
;        A2.L  0: the search starts at the first drive
;        A3.L  the test that accepts or rejects a drive
;        A4.L  the time of the next change of the icon: now
; Uses:  D0, D3, D4, D6, A0, A2-A4
; Apple: OS/StartMgr/StartSearch.a:377 (the same purpose)
;---------------------------------------------------------------------------------------------------
EmbarkOnSearch:
        SUBQ.L    #4,SP                         ; space for the default startup disk
        MOVEA.L   SP,A0
        _GetDefaultStartup
        MOVE.W    (SP)+,D3                      ; the drive number
        MOVE.W    (SP)+,D4                      ; the driver
        SUBA.L    A2,A2                         ; start at the first drive
        LEA       IsItFlopOrDef(PC),A3          ; accept only floppy drives and the default disk
        TST.W     D4
        BNE.S     EmbarkOnSearch.haveTest       ; there is a default disk
        LEA       IsItAnything(PC),A3
EmbarkOnSearch.haveTest:
        MOVEA.L   Ticks,A4                      ; the icon can change immediately
        CLR.W     D6
        RTS
