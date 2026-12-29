; ShowPlainDisk.s
; Draws the disk icon: without a mark, with a question mark, or with an X
; $000F1E-$000F34
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ShowPlainDisk                                                                             $000F1E
;
; Draws the disk icon without a mark.
;
; Out:   none
; Uses:  D0, D2, A0, A1
;---------------------------------------------------------------------------------------------------
ShowPlainDisk:
        SUBA.L    A0,A0                         ; no mark
        JMP       PlotDisk(PC)

;---------------------------------------------------------------------------------------------------
; ShowDiskQ                                                                                 $000F24
;
; Draws the disk icon with a question mark.
;
; Out:   none
; Uses:  D0, D2, A0, A1
;
;---------------------------------------------------------------------------------------------------
ShowDiskQ:
        LEA       QMARK(PC),A0
        JMP       PlotDisk(PC)

;---------------------------------------------------------------------------------------------------
; ShowDiskX                                                                                 $000F2C
;
; Draws the disk icon with an X.
;
; Out:   none
; Uses:  D0, D2, A0, A1
;
;---------------------------------------------------------------------------------------------------
ShowDiskX:
        LEA       XMARK(PC),A0
        JMP       PlotDisk(PC)
