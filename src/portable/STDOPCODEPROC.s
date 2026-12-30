; STDOPCODEPROC.s
; The standard routine for the opcodes that this QuickDraw does not know, $0100 to $FFFF
; $0257B2-$025800
;
; The start of GetUByte.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; STDOPCODEPROC                                                                             $0257B2
;
; The standard routine for the opcodes that this QuickDraw does not know, $0100 to $FFFF. It skips
; the data of the opcode. The opcode itself tells the size, thus an old system can play a picture
; with new opcodes:
;
;     $0100-$7FFF   2 bytes for each number in the high byte: 2 to 254 bytes
;     $8000-$80FF   no data
;     $8100-$FFFF   a long word with the size, then the data
;
; The header of a picture of version 2 ($0C00) also comes here, and the routine skips its 24 bytes.
; The result is not in the arguments: the reads move the position in the picture. PicItem of this
; ROM always calls this routine, because a port without color has no place for the routine of a
; program.
;
; PROCEDURE StdOpcodeProc(fromRect, toRect: Rect; opcode, version: INTEGER)
;
; In:    12(SP).L  the address of the frame of the picture. The routine does not use it
;        8(SP).L  the address of the destination. The routine does not use it
;        6(SP).W  the opcode
;        4(SP).W  the version of the picture. The routine does not use it
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine removes the arguments
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:761-814
;---------------------------------------------------------------------------------------------------
STDOPCODEPROC:
        LINK.W    A6,#0
        MOVEM.L   D6-D7,-(SP)
        MOVE.L    #$100,D6                      ; D6 = 256, the size of the buffer
        SUBA.L    D6,SP
        MOVE.W    sopOpcode(A6),D0
        BMI.S     STDOPCODEPROC.GETSIZE         ; $8000 or more
        LSR.W     #8,D0                         ; the high byte * 2 = the size
        ADD.W     D0,D0
        EXT.L     D0
        BRA.S     STDOPCODEPROC.SHARE
STDOPCODEPROC.GETSIZE:
        ANDI.W    #$7F00,D0
        BEQ.S     STDOPCODEPROC.DONE            ; $80xx: no data
        JSR       GetLong(PC)                   ; the size
STDOPCODEPROC.SHARE:
        MOVE.L    D0,D7                         ; D7 = the bytes that remain
STDOPCODEPROC.NXTCHNK:
        MOVE.W    D6,D0                         ; at most 256 bytes in one call
        CMP.L     D6,D7
        BGE.S     STDOPCODEPROC.SIZEOK
        MOVE.W    D7,D0                         ; the last part
STDOPCODEPROC.SIZEOK:
        MOVE.L    SP,-(SP)                      ; the data goes into the buffer, and no code looks at it
        MOVE.W    D0,-(SP)
        JSR       GETPICDATA(PC)
        SUB.L     D6,D7
        BGT.S     STDOPCODEPROC.NXTCHNK
STDOPCODEPROC.DONE:
        ADDA.L    D6,SP                         ; remove the buffer
        MOVEM.L   (SP)+,D6-D7
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$C,SP
        JMP       (A0)
