; InitVidGlobals.s
; Writes the address and the size of the screen into low memory
; $000836-$00087A
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitVidGlobals                                                                            $000836
;
; Writes the address and the size of the screen into low memory. The screen of the machine has 640
; by 400 pixels, and its memory of 32 KB is separate from the RAM. For a television (NTSC is 2) the
; picture has only 512 pixels in a row, and it starts 8 bytes later in each row. Thus it is in the
; middle.
;
; In:    NTSC   the kind of screen: 0 or 1 = 640 pixels, 2 = a television with 512 pixels
; Out:   ScrnBase, ScreenBytes, RowBits, ColLines, ScreenRow, VertRRate, ScrVRes, ScrHRes
; Uses:  none
;---------------------------------------------------------------------------------------------------
InitVidGlobals:
        MOVE.L    #HcVideoStart,ScrnBase
        MOVE.L    #hcVideoSize,ScreenBytes      ; all 32 KB. The picture uses only 32,000 bytes
        MOVE.W    #$280,RowBits                 ; 640 pixels in a row
        MOVE.W    #$190,ColLines                ; 400 rows
        CMPI.B    #NTSCmode,NTSC
        BNE.S     InitVidGlobals.haveSize       ; no television
        MOVE.W    #NTSCMaxX,RowBits
        ADDQ.L    #NTSCOffset,ScrnBase
InitVidGlobals.haveSize:
        MOVE.W    #$50,ScreenRow                ; 80 bytes in a row, also for a television
        MOVE.W    #60,VertRRate                 ; Hz
        MOVE.L    #$00480048,ScrVRes            ; 72 pixels for each inch, vertical and horizontal
        RTS
