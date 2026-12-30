; DPUTPICOP.s
; Adds an opcode to the open picture
; $020884-$0208B8
;
; The start of StdComment.s also tells about this file.
;
; FAULTS. DPUTPICOP has a fault.

;---------------------------------------------------------------------------------------------------
; DPUTPICOP                                                                                 $020884
;
; Adds an opcode to the open picture. The opcode is in D0. The routine puts it below the return
; address and continues in PUTPICOP.
;
; All 16 bits of D0 go into a picture of version 2. A caller that sets only the low byte writes a
; wrong opcode.
;
; In:    D0.W    the opcode
;        (A5).L  address of the QuickDraw globals. The port must have an open picture
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Map:   DPUTPICOP
; Apple: QuickDraw/Pictures.a:3180-3191
;---------------------------------------------------------------------------------------------------
DPUTPICOP:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVE.W    D0,-(SP)
        MOVE.L    A0,-(SP)

;---------------------------------------------------------------------------------------------------
; PUTPICOP                                                                                  $02088A
;
; Adds an opcode to the open picture. A picture of version 1 has opcodes of 1 byte, and the low byte
; goes into it. A picture of version 2 has opcodes of 2 bytes, always at an even offset.
;
; PROCEDURE PutPicOp(data: INTEGER)
;
; In:    4(SP).W  the opcode
;        (A5).L   address of the QuickDraw globals. The port must have an open picture
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Map:   PUTPICOP
; Apple: QuickDraw/Pictures.a:3192-3210
;---------------------------------------------------------------------------------------------------
PUTPICOP:
        JSR       PUTPICPAD(PC)                 ; to an even offset
PUTPICOP2:
        ; The same without the fill byte. No code of this ROM calls this entry.
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        MOVEA.L   picSave(A0),A0
        MOVEA.L   (A0),A0                       ; the state record of the picture
        MOVEQ     #2,D0                         ; version 2: a word
        LEA       4(SP),A1
        CMPI.W    #pictVersion,picVersion(A0)
        BNE.S     PUTPICOP.NEWPIC
        MOVEQ     #1,D0                         ; version 1: the low byte only
        ADDQ.W    #1,A1
PUTPICOP.NEWPIC:
        MOVE.L    A1,-(SP)                      ; write the opcode
        MOVE.W    D0,-(SP)
        JSR       PutPicData(PC)
        MOVEA.L   (SP)+,A0
        TST.W     (SP)+                         ; remove the argument
        JMP       (A0)
