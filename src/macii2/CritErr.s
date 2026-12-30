; CritErr.s
; Critical error screen (OS/StartMgr/StartFail.a)
; $001DF8-$00201C
;
; CritErr shows a fatal error of the start-up: a black screen, the Sad Mac and 2 hexadecimal
; numbers. Then it goes to the serial Test Manager (TMRestart) and does not return. The first number
; is D7 of the caller, and the second one is D6. These parts of the ROM go to CritErr:
;
;     RamTest          an error in the RAM above $400 (MEMTEST.s).
;     DSErrorHandler   a system error, but there is no table for the usual alert: DSAlertTab is 0.
;     INITSLOTS        an error of the slots, through the entry Critical in the header of the ROM.
;
; THE NUMBERS. The low word of the first number tells the type of the error. The high word has the
; flags of the Test Manager, and is usually 0.
;
;     first      second
;     00000003   RAM bank A: a mask of the bad data lines.
;     00000004   RAM bank B: the same mask.
;     0000000F   exception or system error: its number, for example 1 = bus error.
;     0000001F   slots: 1 = no queues for the slot interrupts, 2 = no queues for the vertical
;                blanks, 3 = no table with the order of the slots. Other numbers are errors of the
;                Slot Manager.
;
; The errors of StartTest1 do not come here. Error1Handler plays a sound and starts the Test Manager.
;
; THE SCREEN is on a card. CritErr draws only if VideoInfoOK has the value videoMagic. RDVIDPARAM
; writes it when it reads the data of the main screen (RDVIDPARAM.s). In a start, this occurs
; after RamTest and INITSLOTS. Thus an error in these gives no picture after power-on. The Test
; Manager starts, and its command *R sends the 2 numbers through the modem port.
;
; HOW IT DRAWS. The code is for a screen with 1 bit for each pixel. Thus CritErr first
; executes the start code of all cards again (sPrimaryInit), and the cards go back to their first
; state. The Slot Manager uses the stack and the RAM for this. The other code draws with registers
; only, and does not use QuickDraw. Each routine returns with JMP (A6), and the caller puts the
; address into A6 first. SEVarBase gets the values of all registers before all this.
;
; The code that looks for a start-up disk does not use these routines. It draws the Happy Mac
; and the disk icons with QuickDraw (FindStartupDevice.s).

;---------------------------------------------------------------------------------------------------
; CritErr                                                                                   $001DF8
;
; Shows the Sad Mac with 2 error codes, and then starts the Test Manager. If no video card is
; ready, it only starts the Test Manager. It keeps all registers in SEVarBase first.
;
; In:    D7.L  the first error code
;        D6.L  the other error code
;        VideoInfoOK, ScrnBase, ScreenRow, ScreenBytes, ColLines, RowBits, IconTLAddr   from
;                                                                                       RDVIDPARAM
; Out:   does not return
; Uses:  all
;---------------------------------------------------------------------------------------------------
CritErr:
        MOVEM.L   D0-SP,SEVarBase
        LEA       $50F16000,A2                  ; the disk chip (IWM) on a board of revision 8 or later
        LEA       $50F00000,A0                  ; VIA1
        BTST      #vRev8Bd,vBufA(A0)
        BEQ.S     CritErr.haveIWM
        LEA       $50F1C000,A2                  ; the disk chip on a board before revision 8
CritErr.haveIWM:
        TST.B     mtrOff(A2)                    ; stop the motor of the disk drive
        CMPI.L    #videoMagic,VideoInfoOK
        BNE.W     CritErr.test                  ; no video card is ready
        ; Execute the first start code of all cards again, as at a cold start. Thus the video cards
        ; go back to their first state.
        SUBA.W    #$38,SP                       ; space for a Slot Manager block (spBlock)
        MOVEA.L   SP,A0
        BCLR      #fWarmStart,spFlags(A0)       ; not a warm start
        MOVEQ     #sPrimaryInit,D0
        _SlotManager
        ADDA.W    #$38,SP
        MOVEA.L   ScrnBase,A2                   ; the first pixel
        MOVE.W    ColLines,D0                   ; the height
        MOVE.W    RowBits,D1                    ; the width
        MOVE.W    ScreenRow,D2                  ; the bytes in a row
        MOVE.L    ScreenBytes,D3                ; the bytes of the full screen
        ; A3 = the middle of the screen. The positions of the 2 numbers come from it. The
        ; calculation is for a screen with 1 bit for each pixel.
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
        ; DeadMac: draws the Sad Mac in the middle of the screen. It uses no QuickDraw. A6 =
        ;          the return address.
        LEA       SadFace(PC),A0                ; the sad face
        MOVEA.L   A6,A5                         ; A6 is necessary for the 2 steps below
        LEA       MacIcon(PC),A4                ; the Macintosh, compressed
        MOVE.L    A0,D5                         ; D5 = the face, because PutIcon changes A0
        MOVEA.L   IconTLAddr,A2                 ; the place of the icon
        LEA       CritErr.face(PC),A6           ; A6 = return address
        JMP       PutIcon(PC)
CritErr.face:
        MOVEA.L   IconTLAddr,A2
        ; 6 rows and 8 pixels into the icon: its screen.
        MOVEQ     #6,D2
        MULU.W    ScreenRow,D2
        ADDA.L    D2,A2
        ADDQ.W    #1,A2
        MOVEA.L   D5,A4
        MOVEQ     #9,D2                         ; 10 rows
        LEA       CritErr.done(PC),A6
        JMP       PUTSYMBOL(PC)
CritErr.done:
        JMP       (A5)                          ; to the address that the caller had in A6

;---------------------------------------------------------------------------------------------------
; PUTSYMBOL                                                                                 $001F42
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
        ADDA.W    ScreenRow,A2                  ; next row
        SUBQ.W    #2,A2                         ; back to the left side
        DBF       D2,PUTSYMBOL
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; PutIcon                                                                                   $001F52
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
        ADDA.W    ScreenRow,A2                  ; next row
        SUBQ.W    #4,A2                         ; back to the left side
        MOVEQ     #3,D2
        BRA.S     PutIcon.MLOOP
PutIcon.DONE:
        DBF       D3,PutIcon.UILOOP
        ; Remove the exclusive OR: XOR each row with the correct row above it, from row 1 to row 31.
        MOVEA.L   A0,A1
        MOVEQ     #$1E,D3                       ; 31 rows
PutIcon.XLOOP:
        ADDA.W    ScreenRow,A1                  ; the next row of the icon
        MOVE.L    (A0),D4                       ; the correct row above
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
        ; The happy face. No code of this ROM uses it, because HappyMac draws a full icon.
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
