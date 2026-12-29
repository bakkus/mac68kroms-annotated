; DPutPicByte.s
; Adds one byte to the open picture
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; DPutPicByte
;
; Adds one byte to the open picture. The byte is in D0: this is shorter for the many callers that
; add an opcode. The routine puts the byte below the return address and continues in PutPicByte. In
; the Mac II, most opcodes go through DPUTPICOP, because a picture of version 2 has opcodes of 2
; bytes.
;
; In:    D0.B    the byte
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:2523-2532
;
;---------------------------------------------------------------------------------------------------
DPutPicByte:
        MOVEA.L   (SP)+,A0
        MOVE.B    D0,-(SP)
        MOVE.L    A0,-(SP)

;---------------------------------------------------------------------------------------------------
; PutPicByte
;
; Adds one byte to the open picture.
;
; PROCEDURE PutPicByte(data: Byte)
;
; In:    4(SP).B  the byte, in the high half of a word
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:2533-2539
;---------------------------------------------------------------------------------------------------
PutPicByte:
        PEA       4(SP)                         ; the argument on the stack is the data
        MOVE.W    #1,-(SP)
        JSR       PutPicData(PC)
        MOVEA.L   (SP)+,A0
        TST.B     (SP)+                         ; remove the argument: 2 bytes, because SP stays even
        JMP       (A0)
