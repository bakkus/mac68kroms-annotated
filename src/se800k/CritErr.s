; CritErr.s
; Critical error screen, Happy Mac, and the routines for the disk icon (OS/StartMgr/StartFail.a)
; $001092-$001284
;
; CritErr shows a fatal error of the start-up: a black screen, the Sad Mac and 2 hexadecimal
; numbers. Then it goes to the serial Test Manager (TMRestart) and does not return. The first number
; is D7 of the caller, and the second one is D6. CritErr has 3 callers:
;
;     Error1Handler    a test of the start-up found an error
;     DSErrorHandler   a system error, but there is no table for the usual alert (DSAlertTab is 0)
;     $000026          the entry in the header of the ROM
;
; THE NUMBERS. The low word of the first number tells the type of the error. The high word has the
; flags of the Test Manager, and is usually 0.
;
;     first      second
;     00000001   0000FFFF: the checksum of the ROM is incorrect
;     00000002   RAM below $400: a mask of the bad data lines
;     00000003   RAM bank A: the same mask
;     00000004   RAM bank B: the same mask
;     00000005   address lines: the bits that are different
;     0000000E   data bus: a mask of the bad data lines
;     0000000F   exception or system error: its number, for example 1 = bus error
;     0300FF16   interrupt level 7 before SysErrInit (CritErr). The second number has no meaning
;
; NO STACK. The RAM can be defective, thus the code draws with registers only. It does not use
; QuickDraw. Each routine returns with JMP (A6), and the caller puts the address into A6 first.
; CritErr writes only to the screen and to seRegs, directly above the screen. seRegs gets all
; registers first.
;
; ICONS. The code that looks for a start-up disk uses the same routines. HappyMac draws the Happy
; Mac, PutIcon the disk icon, and PUTSYMBOL the mark on it.

;---------------------------------------------------------------------------------------------------
; CritErr                                                                                   $001092
;
; Shows the Sad Mac and 2 error codes after a fatal hardware error, then starts the Test Manager.
; The code uses no stack and no subroutine call, because the RAM can be defective. Each subroutine
; returns through A6. The code writes only to the screen and to the register save area, which is
; directly above the screen.
;
; The high word of the first number has the flags of the Test Manager, for example tmExcp and tmNMI.
; After an error in a power-on test, or an error before the system has its alert table, it is
; usually 0. Interrupt level 7 can give a different value. After StartTest1, but before
; SysErrInit writes the vectors, IntLevel7 gets control. Then the first number is $0300FF16: tmExcp,
; tmNMI and the number of the exception. The programmer's button alone makes level 4. SR = $2700
; stops that level there.
;
; In:    D7.L  major code, the first number on the screen: flags of the Test Manager in the high
;        word, number of the test or error in the low word
;        D6.L  minor code, the second number: more data about the error, for example the defective
;        RAM bits
;        All other registers go to the save area for a debugger
; Out:   does not return
; Uses:  all registers
; Apple: OS/StartMgr/StartFail.a:97-346
;---------------------------------------------------------------------------------------------------
CritErr:
        MOVEM.L   D0-SP,seRegs                  ; for a debugger
        ; Stop the disk drive motor. In the SWIM mode, the SWIM has a data register at this address
        ; (rData, MPW HardwareEqu.a:177). Its motor bit is in the mode register.
        TST.B     IwmMotorOff
        LEA       ScreenLow,A2                  ; A2 = start of the screen
        MOVE.W    #ScrRows,D0
        MOVE.W    #ScrPixels,D1
        MOVE.W    #ScrRow,D2
        MOVE.L    #ScrSize,D3
        ; A3 = the center of the screen: 171 rows down, 32 bytes to the right. The positions of the
        ; 2 numbers come from it.
        MOVEA.L   A2,A3
        LSR.W     #1,D0                         ; rows to the center
        MULU.W    D2,D0
        ADDA.L    D0,A3
        LSR.W     #4,D1                         ; pixels / 8 / 2 = bytes to the center
        ADDA.W    D1,A3
        ; Make the full screen black. The last long word ends at seRegs, thus the saved registers
        ; stay.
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
        MOVE.L    D7,D0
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
        MOVE.L    D6,D0
        MOVEQ     #7,D4                         ; 8 digits
        LEA       CritErr.icon(PC),A6
        JMP       FailData(PC)
CritErr.icon:
        LEA       CritErr.test(PC),A6
        JMP       DeadMac(PC)
CritErr.test:
        JMP       TMRestart(PC)                 ; the Test Manager, with commands from the serial port

;---------------------------------------------------------------------------------------------------
; FailData                                                                                  $00110A
;
; Draws hexadecimal digits directly into the screen memory, as white digits on black. Each digit is
; 4 pixels wide and 6 rows high, in a column of 8 pixels. The routine uses no RAM other than the
; screen.
;
; In:    D0.L  the number, its first digit in the highest 4 bits
;        D2.W  bytes of one screen row
;        D4.W  number of digits - 1
;        A2    screen address of the first digit. The screen must be black
;        A6    return address
; Out:   A2    screen address after the last digit
; Uses:  D0, D1, D3-D5, A1, A2
; Name:  Apple, StartFail.a:372
; Apple: OS/StartMgr/StartFail.a:357-441
;---------------------------------------------------------------------------------------------------
FailData:
        ROL.L     #4,D0                         ; next digit to the lowest 4 bits
        MOVE.W    D0,D5
        ANDI.W    #$F,D5
        MULU.W    #3,D5                         ; 3 bytes for a digit
        LEA       FailData.numFont(PC,D5.W),A1  ; A1 = the dots of the digit
        MOVEQ     #-$3D,D1                      ; mask $C3: 2 black columns on each side
        MOVEQ     #2,D3                         ; 3 bytes = 6 rows
        ; One byte of the font has 2 rows of the digit. The high 4 bits are the first row.
FailData.chLoop:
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
        DBF       D3,FailData.chLoop
        MOVE.W    D2,D1                         ; 6 rows up again
        MULU.W    #6,D1
        SUBA.L    D1,A2
        ADDQ.W    #1,A2                         ; one column to the right
        DBF       D4,FailData
        JMP       (A6)
        ; The font. A 0 bit is white, because the screen is black.
        ; The comments show the 6 rows of each digit from top to bottom.
FailData.numFont:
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

;---------------------------------------------------------------------------------------------------
; HappyMac                                                                                  $001176
;
; Draws the Happy Mac in the center of the screen: the picture of a Macintosh, then a happy face on
; its screen. `HappyMac` and `DeadMac` use the same picture and the same code. They are different
; only in the face. The code draws directly into the screen memory, not through QuickDraw.
;
; In:    A6    return address
; Out:   none
; Uses:  D2-D5, A0-A2, A4-A6
;---------------------------------------------------------------------------------------------------
HappyMac:
        LEA       HappyFace(PC),A0              ; the happy face
        BRA.S     DrawMacFace

;---------------------------------------------------------------------------------------------------
; DeadMac                                                                                   $00117C
;
; Draws the Sad Mac in the center of the screen. `HappyMac` also continues at `DrawMacFace`. The
; code uses no stack, because `CritErr` calls it when the RAM can be defective.
;
; In:    A6    return address
; Out:   none
; Uses:  D2-D5, A0-A2, A4-A6
; Name:  Apple, StartFail.a:457. That version is newer. It has 1 full icon, not a picture and a face
;---------------------------------------------------------------------------------------------------
DeadMac:
        LEA       SadFace(PC),A0                ; the sad face
DrawMacFace:
        MOVEA.L   A6,A5                         ; A6 is necessary for the 2 steps below
        LEA       MacIcon(PC),A4                ; the Macintosh, compressed
        MOVE.L    A0,D5                         ; D5 = the face, because PutIcon changes A0
        MOVEA.L   #ScreenLow+145*ScrRow+30,A2   ; row 145, pixel 240: the icon is in the center
        LEA       DeadMac.face(PC),A6
        JMP       PutIcon(PC)
DeadMac.face:
        MOVEA.L   #ScreenLow+151*ScrRow+31,A2   ; 6 rows and 8 pixels into the icon: its screen
        MOVEA.L   D5,A4
        MOVEQ     #9,D2                         ; 10 rows
        LEA       DeadMac.done(PC),A6
        JMP       PUTSYMBOL(PC)
DeadMac.done:
        JMP       (A5)                          ; to the address that the caller had in A6

;---------------------------------------------------------------------------------------------------
; PUTSYMBOL                                                                                 $0011AA
;
; Copies a small picture, 16 pixels wide, to the screen. The startup code puts a face on the
; Macintosh icon with it, or a question mark or an X on the disk icon.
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
        ADDA.W    #ScrRow,A2                    ; next row
        SUBQ.W    #2,A2                         ; back to the left side
        DBF       D2,PUTSYMBOL
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; PutIcon                                                                                   $0011BA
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
        ADDA.W    #ScrRow,A2                    ; next row of the icon
        SUBQ.W    #4,A2
        MOVEQ     #3,D2
        BRA.S     PutIcon.MLOOP
PutIcon.DONE:
        DBF       D3,PutIcon.UILOOP             ; the group is complete
        ; Remove the exclusive OR: XOR each row with the correct row above it, from row 1 to row 31.
        MOVEA.L   A0,A1
        MOVEQ     #$1E,D3                       ; 31 rows
PutIcon.XLOOP:
        ADDA.W    #ScrRow,A1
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
