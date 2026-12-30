; PUTPICPAD.s
; Adds a byte 0 to the open picture if its size is odd
; $0208D2-$0208F8
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PUTPICPAD                                                                                 $0208D2
;
; Adds a byte 0 to the open picture if its size is odd. Thus the next opcode of a version 2 picture
; starts at an even offset. For version 1 it does nothing.
;
; In:    (A5).L  address of the QuickDraw globals. The port must have an open picture
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Map:   PUTPICPAD
; Apple: QuickDraw/Pictures.a:3232-3253
;---------------------------------------------------------------------------------------------------
PUTPICPAD:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        MOVEA.L   picSave(A0),A0
        MOVEA.L   (A0),A0                       ; the state record of the picture
        CMPI.W    #pictVersion,picVersion(A0)
        BEQ.S     PUTPICPAD.DONE                ; version 1 has no fill bytes
        MOVEA.L   (A0),A0                       ; thePic, a handle
        MOVEA.L   (A0),A0
        MOVE.W    (A0),D0                       ; picSize, the low word of the size
        BTST      #0,D0
        BEQ.S     PUTPICPAD.DONE                ; even
        MOVEQ     #0,D0
        JSR       DPutPicByte(PC)
PUTPICPAD.DONE:
        RTS
