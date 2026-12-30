; FindNextCandidate.s
; Finds the next drive that the search can use
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; FindNextCandidate
;
; Finds the next drive that the search can use. BootMask must permit it, and the test in A3 must
; accept it.
;
; In:    A2.L  the last drive, or 0 to start
;        A3.L  the test. It sets Z if the drive in A2 is acceptable
; Out:   A2.L  the drive, or 0 = no more drives
;        Z     set: no more drives
; Uses:  D0, D1, A2
; Apple: OS/StartMgr/StartSearch.a:761-784
;---------------------------------------------------------------------------------------------------
FindNextCandidate:
        BSR.W     NextDQEntry
        BEQ.S     FindNextCandidate.DoneLooking ; no more drives
        BSR.W     IsReject
        BEQ.S     FindNextCandidate             ; BootMask rejects this drive
        JSR       (A3)
        BNE.S     FindNextCandidate             ; the test rejects it
FindNextCandidate.DoneLooking:
        MOVE.L    A2,D0                         ; sets Z
        RTS
