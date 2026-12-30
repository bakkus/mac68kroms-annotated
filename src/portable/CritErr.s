; CritErr.s
; Critical error screen (OS/StartMgr/StartFail.a)
; $00353A-$00371E
;
; CritErr shows a fatal error of the start: a black screen, the Sad Mac and 2 hexadecimal numbers.
; Then it goes to the serial Test Manager (TMRestart) and does not return. The first number is D7 of
; the caller, and the second one is D6. These parts of the ROM go to CritErr:
;
;     ERROR2HANDLER    a critical error of StartTest1, or an exception (STARTTEST.s)
;     ERROR3HANDLER    an error of RamTest, the test of the RAM for programs
;     DSErrorHandler   a system error, but there is no table for the usual alert: DSAlertTab is 0
;     Critical         the entry at $000026 in the header of the ROM
;
; ERROR4HANDLER also has a jump to it, but no code of this ROM goes there.
;
; THE NUMBERS. The low word of the first number tells the type of the error. The high word has the
; flags of the Test Manager.
;
;     first      second
;     0000       the size of the RAM disk, second read: the error of the power chip
;     0001       0000FFFF: the sum of the ROM is incorrect
;     0003       RAM for programs, at a cold start: a mask of the bad data lines
;     0005       address lines of the RAM: the bits that are different
;     0008       data bus, at the end of the RAM for programs: a mask of the bad data lines
;     000E       data bus, at address 0: the same mask
;     000F       system error: its number, for example 1 = bus error
;     0010       self-test of the power chip: the error of the transfer, not a bad result
;     0011       size of the RAM: 0 = no RAM, or a mask of the bad data lines of the first 1 KB.
;                Also the size of the RAM disk, first read: the size of the RAM
;     0014       the power of the chips: the error of the power chip
;     0082       data of the screen memory: a mask of the bad data lines
;     0083       address lines of the screen memory: the offset, the written and the read byte
;
; An exception in StartTest1 sets bit 24 of the first number, and puts its code into bits 8 to 15.
; The low byte tells the test in which it occurred. It can also be 6 (VIA), $0B (SCSI chip), $0C
; (SWIM) or $84 to $8A. The second number is the address of the exception frame.
;
; NO STACK. The RAM can be defective, thus the code draws with registers only. It does not use
; QuickDraw. The caller puts the return address into A6, and not on the stack. The address and the
; size of the screen are constants in the code. SEVarBase gets all registers first: TMRestart sets
; D6 and D7 to 0.
;
; DrawMacFace draws the Macintosh and a face. This ROM uses it only with SadFace, and no code uses
; HappyFace. The Happy Mac of the boot is an icon in HAPPYICON.s.

;---------------------------------------------------------------------------------------------------
; CritErr                                                                                   $00353A
;
; Shows the Sad Mac with 2 error codes on a black screen, and then starts the serial Test
; Manager. It draws with registers only and does not use the stack or QuickDraw. Each routine
; returns with JMP (A6). SEVarBase keeps the values of all registers.
;
; In:    D7.L  the first error code: flags in the high word, the major code in the low word
;        D6.L  the other error code, the minor code
; Out:   does not return
; Uses:  all
; Apple: OS/StartMgr/StartFail.a:97-346 (CritErr)
;---------------------------------------------------------------------------------------------------
CritErr:
        MOVEM.L   D0-SP,SEVarBase               ; keep all registers for a programmer
        ; The values of the screen of this machine: address, rows, pixels, bytes in a row, and bytes
        ; for the picture. The code does not read the low-memory variables, because they can be bad.
        LEA       HcVideoStart,A2
        MOVE.W    #$190,D0                      ; 400 rows
        MOVE.W    #$280,D1                      ; 640 pixels in a row
        MOVE.W    #$50,D2                       ; 80 bytes in a row
        MOVE.L    #$7D00,D3                     ; 32,000 bytes
        ; A3 = the middle of the screen. The positions of the 2 numbers come from it.
        MOVEA.L   A2,A3
        LSR.W     #1,D0                         ; rows to the center
        MULU.W    D2,D0
        ADDA.L    D0,A3                         ; the row in the middle
        LSR.W     #4,D1                         ; pixels / 8 / 2 = bytes to the center
        ADDA.W    D1,A3
        ; Make the full screen black.
        MOVEQ     #-1,D0                        ; 1 = black
        LSR.L     #2,D3                         ; bytes to long words
CritErr.FillLoop:
        MOVE.L    D0,(A2)+
        SUBQ.L    #1,D3
        BHI.S     CritErr.FillLoop
        ; Draw the major code, 24 rows below the center. 8 digits of 8 pixels are 64 pixels. Thus
        ; the number starts 4 bytes to the left.
        MOVEA.L   A3,A2
        MOVE.L    D2,D0
        MULU.W    #$18,D0
        ADDA.L    D0,A2
        SUBQ.W    #4,A2                         ; 32 pixels to the left
        MOVE.L    D7,D0                         ; D0 = the first code
        MOVEQ     #7,D4                         ; 8 digits
        LEA       CritErr.minor(PC),A6          ; A6 = return address
        JMP       FailData(PC)
        ; Draw the minor code below it, 36 rows below the center.
CritErr.minor:
        MOVEA.L   A3,A2
        MOVE.L    D2,D0
        MULU.W    #$24,D0
        ADDA.L    D0,A2
        SUBQ.W    #4,A2
        MOVE.L    D6,D0                         ; D0 = the other code
        MOVEQ     #7,D4                         ; 8 digits
        LEA       CritErr.icon(PC),A6
        JMP       FailData(PC)
CritErr.icon:
        LEA       CritErr.test(PC),A6           ; A6 = return address
        JMP       DeadMac(PC)                   ; the Sad Mac
CritErr.test:
        JMP       TMRestart(PC)                 ; the Test Manager, with commands from the serial port
FailData:
        ROL.L     #4,D0                         ; next digit to the lowest 4 bits
        MOVE.W    D0,D5
        ANDI.W    #$F,D5
        MULU.W    #3,D5                         ; 3 bytes for a digit
        LEA       CritErr.numFont(PC,D5.W),A1   ; A1 = the dots of the digit
        MOVEQ     #-$3D,D1                      ; the mask $C3: 2 black columns on each side
        MOVEQ     #2,D3                         ; 3 bytes = 6 rows
        ; One byte of the font has 2 rows of the digit. The high 4 bits are the first row.
CritErr.chLoop:
        MOVE.B    (A1),D5
        LSR.W     #2,D5                         ; first row to bits 5-2
        OR.W      D1,D5
        MOVE.B    D5,(A2)
        ADDA.W    D2,A2
        MOVE.B    (A1)+,D5
        LSL.W     #2,D5                         ; next row to bits 5-2
        OR.W      D1,D5
        MOVE.B    D5,(A2)
        ADDA.W    D2,A2
        DBF       D3,CritErr.chLoop
        MOVE.W    D2,D1                         ; 6 rows up again
        MULU.W    #6,D1
        SUBA.L    D1,A2
        ADDQ.W    #1,A2                         ; one column to the right
        DBF       D4,FailData
        JMP       (A6)
        ; The font. A 0 bit is white, because the screen is black. The comments show the 6 rows of
        ; each digit from top to bottom.
CritErr.numFont:
        DC.B      $96,$42,$69                   ; 0  .##. #..# #.## ##.# #..# .##.
        DC.B      $B3,$BB,$B1                   ; 1  .#.. ##.. .#.. .#.. .#.. ###.
        DC.B      $96,$ED,$B0                   ; 2  .##. #..# ...# ..#. .#.. ####
        DC.B      $0E,$9E,$69                   ; 3  #### ...# .##. ...# #..# .##.
        DC.B      $66,$60,$EE                   ; 4  #..# #..# #..# #### ...# ...#
        DC.B      $07,$1E,$69                   ; 5  #### #... ###. ...# #..# .##.
        DC.B      $87,$16,$69                   ; 6  .### #... ###. #..# #..# .##.
        DC.B      $0E,$DD,$BB                   ; 7  #### ...# ..#. ..#. .#.. .#..
        DC.B      $96,$96,$69                   ; 8  .##. #..# .##. #..# #..# .##.
        DC.B      $96,$68,$E1                   ; 9  .##. #..# #..# .### ...# ###.
        DC.B      $96,$60,$66                   ; A  .##. #..# #..# #### #..# #..#
        DC.B      $16,$16,$61                   ; B  ###. #..# ###. #..# #..# ###.
        DC.B      $87,$77,$78                   ; C  .### #... #... #... #... .###
        DC.B      $16,$66,$61                   ; D  ###. #..# #..# #..# #..# ###.
        DC.B      $07,$17,$70                   ; E  #### #... ###. #... #... ####
        DC.B      $07,$17,$77                   ; F  #### #... ###. #... #... #...
DeadMac:
        ; DeadMac. Draws the Sad Mac in the middle of the screen. In: A6 = the return address.
        LEA       SadFace(PC),A0                ; the sad face
DrawMacFace:
        MOVEA.L   A6,A5                         ; A6 is necessary for the 2 steps below
        LEA       MacIcon(PC),A4                ; the Macintosh, compressed
        MOVE.L    A0,D5                         ; D5 = the face, because PutIcon changes A0
        MOVEA.L   #$FAB956,A2                   ; row 183, pixel 304
        LEA       CritErr.face(PC),A6           ; A6 = return address
        JMP       PutIcon(PC)
CritErr.face:
        MOVEA.L   #$FABB37,A2                   ; row 189, pixel 312
        MOVEA.L   D5,A4
        MOVEQ     #9,D2                         ; 10 rows
        LEA       CritErr.done(PC),A6
        JMP       PUTSYMBOL(PC)
CritErr.done:
        JMP       (A5)                          ; to the address that the caller had in A6

;---------------------------------------------------------------------------------------------------
; PUTSYMBOL                                                                                 $003644
;
; Copies a small picture, 16 pixels wide, to the screen. DeadMac puts the face on the Macintosh with
; it.
;
; In:    D2.W  number of rows - 1
;        A2    screen address
;        A4    the picture, 2 bytes for each row
;        A6    return address
; Out:   A2, A4  after the last row
; Uses:  D2, A2, A4
;---------------------------------------------------------------------------------------------------
PUTSYMBOL:
        MOVE.B    (A4)+,(A2)+                   ; by bytes: the screen address can be odd
        MOVE.B    (A4)+,(A2)+
        ADDA.W    #$50,A2                       ; 80 bytes in a row
        SUBQ.W    #2,A2                         ; back to the left side
        DBF       D2,PUTSYMBOL
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; PutIcon                                                                                   $003654
;
; Draws a compressed icon of 32 by 32 pixels on the screen. The compressed data has 16 groups, each
; for 8 bytes of the icon (2 rows). A group starts with a byte of 8 flags, the lowest bit first. A
; flag of 1 is a zero byte of the icon. A flag of 0 means that the next data byte is the byte of the
; icon. The data of each row is the exclusive OR of the row and the row above it. Thus 2 equal rows
; give zero bytes. At the end the routine changes the rows on the screen back.
;
; In:    A2    screen address
;        A4    the compressed icon
;        A6    return address
; Out:   A4    after the compressed icon
; Uses:  D2-D4, A0-A2, A4
; Apple: OS/StartMgr/StartFail.a:486-534 (Apple calls this the bitmap compression of Steve Capps)
;---------------------------------------------------------------------------------------------------
PutIcon:
        MOVEQ     #$F,D3                        ; 16 groups
        MOVEA.L   A2,A0                         ; A0 = first row, for the last step
        MOVEQ     #3,D2                         ; 4 bytes on a row
        ; Bit 8 of D4 is an end mark. D4 becomes zero only when the 8 flags and the mark are out.
        ; Thus no counter is necessary.
PutIcon.UILOOP:
        MOVE.W    #$100,D4
        MOVE.B    (A4)+,D4                      ; the 8 flags
PutIcon.MLOOP:
        LSR.W     #1,D4                         ; the next flag
        BEQ.S     PutIcon.DONE                  ; the mark went out: the group is complete
        BCC.S     PutIcon.IBLACK                ; 0: a data byte
        CLR.B     (A2)+                         ; 1: a zero byte
        BRA.S     PutIcon.CHECK
PutIcon.IBLACK:
        MOVE.B    (A4)+,(A2)+                   ; a data byte
PutIcon.CHECK:
        DBF       D2,PutIcon.MLOOP              ; the row is not full
        ADDA.W    #$50,A2                       ; 80 bytes in a row
        SUBQ.W    #4,A2
        MOVEQ     #3,D2
        BRA.S     PutIcon.MLOOP
PutIcon.DONE:
        DBF       D3,PutIcon.UILOOP             ; the group is complete
        ; Remove the exclusive OR: XOR each row with the correct row above it, from row 1 to row 31.
        MOVEA.L   A0,A1
        MOVEQ     #$1E,D3                       ; 31 rows
PutIcon.XLOOP:
        ADDA.W    #$50,A1
        MOVE.L    (A0),D4
        EOR.L     D4,(A1)
        MOVEA.L   A1,A0
        DBF       D3,PutIcon.XLOOP
        JMP       (A6)
MacIcon:
        ; The Macintosh without a face, 32 by 32 pixels. The pixels around it are a gray pattern.
        DC.B      $00,$57,$FF,$FF,$D5,$FF,$FF,$FF,$FF,$06,$F8,$3F,$E1,$FF,$FF,$0F
        DC.B      $60,$E3,$FF,$FF,$8F,$E0,$0F,$66,$E0,$0F,$E0,$0F,$66,$E0,$0F,$E0
        DC.B      $0F,$66,$E0,$0F,$E0,$0F,$66,$E0,$0F,$E0,$0F,$66,$E0,$0F,$E0,$0F
        DC.B      $06,$E0,$0F,$E3,$FF,$FF,$8F,$60,$E1,$FF,$FF,$0F,$E0,$0F,$66,$E0
        DC.B      $0F,$E0,$0F,$22,$E3,$3F,$0F,$E3,$3F,$0F,$66,$E0,$0F,$E0,$0F,$06
        DC.B      $E0,$0F,$FF,$FF,$FF,$FF,$60,$F7,$FF,$FF,$DF,$F0,$1F,$06,$F0,$1F
        DC.B      $F7,$FF,$FF,$DF
HappyFace:
        DC.W      $0000                         ; ................
        DC.W      $1110                         ; ...#...#...#....
        DC.W      $1110                         ; ...#...#...#....
        DC.W      $0100                         ; .......#........
        DC.W      $0100                         ; .......#........
        DC.W      $0300                         ; ......##........
        DC.W      $0000                         ; ................
        DC.W      $0840                         ; ....#....#......
        DC.W      $0780                         ; .....####.......
        DC.W      $0000                         ; ................
SadFace:
        DC.W      $2828                         ; ..#.#.....#.#...
        DC.W      $1010                         ; ...#.......#....
        DC.W      $2828                         ; ..#.#.....#.#...
        DC.W      $0000                         ; ................
        DC.W      $0480                         ; .....#..#.......
        DC.W      $0300                         ; ......##........
        DC.W      $0000                         ; ................
        DC.W      $0FC0                         ; ....######......
        DC.W      $1030                         ; ...#......##....
        DC.W      $0008                         ; ............#...
