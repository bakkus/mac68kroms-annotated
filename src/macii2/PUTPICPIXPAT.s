; PUTPICPIXPAT.s
; Adds a color pattern to the open picture
; $020D2A-$020DB0
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PUTPICPIXPAT                                                                              $020D2A
;
; Adds a color pattern to the open picture: its type, its 8 bytes for an old port, and then its
; PixMap, colors and pixels. A pattern of type ditherPat has only its RGB color in place of the last
; 3.
;
; PROCEDURE PutPicPixPat(pat: PixPatHandle)
;
; In:    4(SP).L  the PixPat
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Map:   PUTPICPIXPAT
; Apple: QuickDraw/Pictures.a:3881-3999
;---------------------------------------------------------------------------------------------------
PUTPICPIXPAT:
        MOVE.L    A2,-(SP)
        MOVEA.L   8(SP),A0
        _HLock                                  ; the calls can move memory
        MOVEA.L   (A0),A2                       ; A2 = the PixPat
        MOVEA.L   patMap(A2),A0                 ; A0 has no use here
        MOVEA.L   (A0),A0
        MOVE.W    patType(A2),-(SP)
        JSR       PutPicWord(PC)
        MOVE.L    pat1Data(A2),-(SP)
        JSR       PutPicLong(PC)
        MOVE.L    pat1Data+4(A2),-(SP)
        JSR       PutPicLong(PC)
        CMPI.W    #ditherPat,patType(A2)
        BNE.S     PUTPICPIXPAT.PutMap
        ; The RGB color is in entry 4 of the color table. The blue part goes on the stack first,
        ; because the picture gets it last.
        MOVEA.L   patMap(A2),A0
        MOVEA.L   (A0),A0
        MOVEA.L   pmTable(A0),A0
        MOVEA.L   (A0),A0
        LEA       ctTable+4*ctEntrySize(A0),A0
        MOVE.W    rgb+blue(A0),-(SP)
        MOVE.L    rgb+red(A0),-(SP)             ; red and green
        JSR       PutPicLong(PC)
        JSR       PutPicWord(PC)
        BRA.S     PUTPICPIXPAT.NoData
PUTPICPIXPAT.PutMap:
        MOVE.L    patMap(A2),-(SP)              ; a pattern with a PixMap
        JSR       PUTPICPIXMAP(PC)
        MOVEA.L   patData(A2),A0
        _HLock
        MOVEA.L   patMap(A2),A1
        MOVEA.L   (A1),A1
        MOVE.L    A1,-(SP)                      ; the PixMap
        MOVE.L    (A0),-(SP)                    ; the pixels
        MOVE.W    pmRowBytes(A1),D0
        ANDI.W    #$1FFF,D0                     ; without the flag bits
        MOVE.W    D0,-(SP)                      ; the rows in memory have no space between them
        JSR       PUTPMDATA(PC)
        MOVEA.L   patData(A2),A0
        _HUnlock
PUTPICPIXPAT.NoData:
        MOVEA.L   8(SP),A0
        _HUnlock
        MOVEA.L   (SP)+,A2
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
