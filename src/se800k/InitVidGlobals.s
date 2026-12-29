; InitVidGlobals.s
; Puts the data of the screen into low memory
; $0005CA-$0005E6
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitVidGlobals                                                                            $0005CA
;
; Puts the data of the screen into low memory. The screen has 512 by 342 pixels, and its
; memory starts at BufPtr.
;
; In:    BufPtr      the end of the memory for programs
; Out:   ScrnBase, ScreenRow, VertRRate, ScrVRes, ScrHRes
; Uses:  none
;---------------------------------------------------------------------------------------------------
InitVidGlobals:
        MOVE.L    BufPtr,ScrnBase
        MOVE.W    #64,ScreenRow                 ; bytes in a row
        MOVE.W    #60,VertRRate                 ; Hz
        MOVE.L    #$00480048,ScrVRes            ; 72 pixels for each inch, vertical and horizontal
        RTS
