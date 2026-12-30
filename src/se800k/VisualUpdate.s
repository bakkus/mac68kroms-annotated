; VisualUpdate.s
; Changes the disk icon in the center of the screen. EnableXFlash tells it to show the X
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; VisualUpdate
;
; Changes the disk icon in the center of the screen one time each second. The icon alternates
; between the empty disk and a disk with a mark. The mark is a question mark, or an X for the first
; 3 times after a bad floppy disk.
;
; In:    D6.W  the state of the icon:
;              bit 10    a floppy disk was bad: start to show the X
;              bit 9     the icon has no mark: the next change draws a mark
;              bit 8     the first call is done
;              bits 7-0  how many more times to show the X
;        A4.L  the time of the next change
; Out:   D6, A4  the new state and time
; Uses:  D0, D6, A0, A1, A4, and D2 in the SE, D1 and D2 in the Mac II, D1 in the Portable
; Apple: OS/StartMgr/StartSearch.a:1111-1143
;---------------------------------------------------------------------------------------------------
VisualUpdate:
        ; The first call draws no icon. Thus there is no icon if the first or second drive is good.
        BSET      #8,D6
        BEQ.S     VisualUpdate.DoneDisk
        CMPA.L    Ticks,A4
        BHI.S     VisualUpdate.DoneDisk         ; too early
        MOVEA.L   Ticks,A4
        ADDA.W    #60,A4                        ; 1 second after this change
        BCLR      #10,D6
        BEQ.S     VisualUpdate.NoSwitch
        MOVE.B    #3,D6                         ; a bad floppy disk: show the X 3 times
VisualUpdate.NoSwitch:
        BCHG      #9,D6
        BNE.S     VisualUpdate.XorQ             ; it is time for a mark
        BSR.W     ShowPlainDisk
        BRA.S     VisualUpdate.DoneDisk
VisualUpdate.XorQ:
        TST.B     D6
        BEQ.S     VisualUpdate.ShowQ            ; no X necessary
        BSR.W     ShowDiskX
        SUBQ.B    #1,D6
        BRA.S     VisualUpdate.DoneDisk
VisualUpdate.ShowQ:
        BSR.W     ShowDiskQ
VisualUpdate.DoneDisk:
        RTS

;---------------------------------------------------------------------------------------------------
; EnableXFlash
;
; Tells VisualUpdate to show the X.
;
; Out:   D6    bit 10 set
; Uses:  D6
;---------------------------------------------------------------------------------------------------
EnableXFlash:
        BSET      #10,D6
        RTS
