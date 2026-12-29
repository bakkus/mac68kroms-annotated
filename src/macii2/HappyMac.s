; HappyMac.s
; Draws one of the 4 icons of the start in the middle of the screen
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; HappyMac
;
; Draws the Happy Mac in the middle of the screen, on a gray square.
;
; In:    A5.L  the QuickDraw globals, with an open port
;        A6.L  the return address
; Out:   none
; Uses:  D0-D2, A0, A1 in the Mac II. D0, D1, A0, A1 in the Portable
;---------------------------------------------------------------------------------------------------
HappyMac:
        BSR.W     ERASEMYICON
        LEA       HAPPYICON(PC),A0
        JSR       PLOTMYICON(PC)
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; ShowPlainDisk
;
; Draws the disk icon without a mark.
;
; In:    A5.L  the QuickDraw globals, with an open port
; Out:   none
; Uses:  D0-D2, A0, A1 in the Mac II. D0, D1, A0, A1 in the Portable
;---------------------------------------------------------------------------------------------------
ShowPlainDisk:
        LEA       DISKICON(PC),A0
        JMP       PLOTMYICON(PC)

;---------------------------------------------------------------------------------------------------
; ShowDiskQ
;
; Draws the disk icon with a question mark.
;
; In:    A5.L  the QuickDraw globals, with an open port
; Out:   none
; Uses:  D0-D2, A0, A1 in the Mac II. D0, D1, A0, A1 in the Portable
;---------------------------------------------------------------------------------------------------
ShowDiskQ:
        LEA       QDISKICON(PC),A0
        JMP       PLOTMYICON(PC)

;---------------------------------------------------------------------------------------------------
; ShowDiskX
;
; Draws the disk icon with an X.
;
; In:    A5.L  the QuickDraw globals, with an open port
; Out:   none
; Uses:  D0-D2, A0, A1 in the Mac II. D0, D1, A0, A1 in the Portable
;---------------------------------------------------------------------------------------------------
ShowDiskX:
        LEA       XDISKICON(PC),A0
        JMP       PLOTMYICON(PC)
