; NextDQEntry.s
; Goes to the next element of the drive queue
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; NextDQEntry
;
; Goes to the next element of the drive queue.
;
; In:    A2.L  the current element, or 0 to start
; Out:   A2.L  the next element, or 0 at the end
;        Z     set: at the end
; Uses:  D0, A2
; Apple: OS/StartMgr/StartSearch.a:803-808
;---------------------------------------------------------------------------------------------------
NextDQEntry:
        MOVE.L    A2,D0
        BNE.S     NextDQEntry.NextEntry
        MOVEA.L   DrvQHdr+qHead,A2              ; the first element
        BRA.S     NextDQEntry.exit
NextDQEntry.NextEntry:
        MOVEA.L   qLink(A2),A2
NextDQEntry.exit:
        MOVE.L    A2,D0
        RTS
