; OPENCPICTURE.s
; Starts the record of a picture of version 2, also if the current port is an old one
; $01FA8A-$01FA98
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; OPENCPICTURE                                                                              $01FA8A
;
; Starts the record of a picture of version 2, also if the current port is an old one. OpenPicture
; does the work, from OPSHARE on.
;
; FUNCTION OpenCPicture(picFrame: Rect): PicHandle
;
; In:    4(SP).L  address of picFrame
;        (A5).L   address of the QuickDraw globals
; Out:   8(SP).L  the picture, as from OpenPicture. That routine removes the argument
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Pictures.a:497-574. That routine has a different argument
;---------------------------------------------------------------------------------------------------
OPENCPICTURE:
        LINK.W    A6,#-2                        ; the same frame as OpenPicture
        MOVE.W    #npicVersion,opSaveVersion(A6)
        JMP       OPSHARE(PC)
