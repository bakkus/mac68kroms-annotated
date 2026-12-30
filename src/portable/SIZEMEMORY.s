; SIZEMEMORY.s
; Size of the RAM (OS/StartMgr/SizeMem.a)
; $003EA6-$004014
;
; StartTest1 calls SIZEMEMORY at each start, before the test of the RAM. It is also test 0 of the
; Test Manager. The return address is in a register. StartTest1 has its stack in the screen memory,
; and SIZEMEMORY moves it to the first RAM, after a test of 1 KB there.
;
; The code knows only the end of the address space for RAM. This is $500000 if bit 3 of the word at
; $FC0200 is 1, and $900000 if not. It examines this space in units of 1 MB:
;
;     1. find the first unit that keeps a pattern, for the stack
;     2. save the first long of each unit, and write the number of the unit there, from the top down
;     3. read the numbers back. The correct number shows that the RAM is there, and that it is not
;        an image of RAM at a lower address. Make a table of the blocks
;     4. put the saved longs back
;
; The table has the start and the size of each block, and -1 at its end. StartTest1 uses only the
; size of the first block, which is in D6.
;
; An address without RAM can give back the last value on the data bus. Thus the code reads or writes
; ones at a different address before it compares a pattern.
;
; ProbeRAM, the last part, is a routine of the SE. No instruction of this ROM uses it.

;---------------------------------------------------------------------------------------------------
; SIZEMEMORY                                                                                $003EA6
;
; Finds the RAM of the self-test: where each block starts and how large it is. RAM comes in units of
; 1 MB from address 0. The end of the area is $900000, or $500000 if a memory card is in the
; machine. The routine writes a number into the first long of each megabyte and reads all of them
; back. If it finds no RAM, it goes to the Sad Macintosh. The variables from address 0 keep their
; values, but the first long of the lowest RAM does not. With the special value in D0, the first 1
; KB does not keep its values. MonkeyLives always gets -1.
;
; In:    A6.L  return address
;        D0.L  $22BBF0E1: test the first 1 KB of the RAM, and use it for the stack.
;              With other values, the caller must have a stack that works. Command 0 of TestManager
;              calls the routine in this way, as test 0 of the Test Manager.
;        D7.W  the code of the test, for the Sad Macintosh
; Out:   A1.L  address of the table: start and size of each block of RAM (2 longs), and then -1
;        D6.L  size of the first block
;        SP    the first RAM + $400, if D0 was $22BBF0E1
; Uses:  D0-D6, A0-A4, SP
;---------------------------------------------------------------------------------------------------
SIZEMEMORY:
        MOVEA.L   A6,A4                         ; keep the return address
        MOVE.L    D0,D2                         ; keep the special value
        MOVEA.L   #$500000,A3                   ; the end of the RAM with a card
        MOVEQ     #1<<SLIMinserted,D0
        AND.W     AccessBase,D0                 ; bit 3: is a card in the machine?
        BNE.S     SIZEMEMORY.haveEnd            ; yes
        ADDA.L    #$400000,A3                   ; no: the end is $900000
        ; Step 1. Find the first megabyte with RAM.
SIZEMEMORY.haveEnd:
        SUBA.L    A0,A0
SIZEMEMORY.findRAM:
        MOVE.L    (A0),D0                       ; not in use after this
        MOVE.L    #$1E0FBB22,(A0)               ; write a pattern
        ; Read ones from the ROM 2 times. Without RAM, the lines of the data bus can keep the last
        ; value for a short time. The pattern then looks as if it came from RAM.
        LEA       SIZEMEMORY.ones(PC),A1
        MOVE.L    (A1),D1
        MOVE.L    (A1),D1
        BRA.S     SIZEMEMORY.look
SIZEMEMORY.ones:
        DC.W      $FFFF,$FFFF                   ; the ones
SIZEMEMORY.look:
        CMPI.L    #$1E0FBB22,(A0)
        BEQ.S     SIZEMEMORY.found              ; there is RAM at A0
        ADDA.L    #$100000,A0
        CMPA.L    A3,A0
        BNE.S     SIZEMEMORY.findRAM
        BRA.W     ERROR2HANDLER                 ; no RAM at all: the Sad Macintosh
SIZEMEMORY.found:
        CMPI.L    #$22BBF0E1,D2
        BNE.S     SIZEMEMORY.haveStack          ; the caller has a stack
        ; Test the first 1 KB of this RAM, and put the stack at its end.
        MOVEA.L   A0,A1
        ADDA.W    #$400,A1
        MOVEA.L   A1,SP
        MOVEQ     #0,D6                         ; no error
        LEA       SIZEMEMORY.tested(PC),A6
        JMP       Mod3Test(PC)
SIZEMEMORY.tested:
        TST.L     D6                            ; D6 = a mask of the bad bits
        BNE.W     ERROR2HANDLER
        ; Step 2. Write into each megabyte its number, from the top down. Some addresses can be the
        ; same RAM, if the RAM shows again at a higher address. The lowest one writes last, and its
        ; number stays.
SIZEMEMORY.haveStack:
        MOVE.L    A3,D0
        SUBI.L    #$100000,D0
SIZEMEMORY.mark:
        MOVEA.L   D0,A0
        SWAP      D0                            ; the high word of the address is the number of the block
        MOVE.W    D0,D1                         ; the number into the 2 words of D1
        SWAP      D1
        MOVE.W    D0,D1
        MOVE.L    (A0),-(SP)                    ; save the previous value
        MOVE.L    D1,(A0)
        MOVE.L    D1,(A0)                       ; one more time: the cause is not known
        SWAP      D0
        SUBI.L    #$100000,D0
        CMPI.L    #0,D0                         ; address 0 has a different procedure
        BNE.S     SIZEMEMORY.mark
        MOVE.L    $0000,-(SP)                   ; the number of the first megabyte is 0
        CLR.L     $0000
        ; Step 3. Make the table, 128 bytes below the stack. Only the lowest address of a piece of
        ; RAM gives its number back.
        MOVE.L    SP,D6
        SUBI.L    #$80,D6
        MOVEA.L   D6,A1
        MOVEA.L   A1,A2                         ; A2 = the next free place in the table
        CLR.B     D3                            ; D3 = 0: not in a block of RAM
        MOVEQ     #0,D0                         ; from address 0
SIZEMEMORY.check:
        MOVEA.L   D0,A0
        SWAP      D0
        MOVE.W    D0,D1
        SWAP      D1
        MOVE.W    D0,D1
        MOVE.L    #-1,MonkeyLives               ; put ones on the data bus, as in step 1
        MOVE.L    #-1,MonkeyLives
        MOVE.L    (A0),D2                       ; what is there?
        CMP.W     D1,D2
        BEQ.S     SIZEMEMORY.itsNumber
        SWAP      D1
        SWAP      D2
        CMP.W     D1,D2
        BNE.S     SIZEMEMORY.bad
        ; One of the 2 words is sufficient. Thus one bad chip does not hide the RAM, and the RAM
        ; test can tell which chip it is.
SIZEMEMORY.itsNumber:
        TST.B     D3                            ; in a block?
        BNE.S     SIZEMEMORY.addMB              ; yes: it becomes larger
        MOVEQ     #-1,D3
        MOVE.L    A0,(A2)+                      ; start of a new block
        CLR.L     (A2)                          ; its size
SIZEMEMORY.addMB:
        ADDI.L    #$100000,(A2)
        BRA.S     SIZEMEMORY.next
SIZEMEMORY.bad:
        TST.B     D3
        BEQ.S     SIZEMEMORY.next               ; not in a block
        CLR.B     D3                            ; the block ends here
        ADDQ.L    #4,A2                         ; to the next entry
SIZEMEMORY.next:
        ADDI.W    #$10,D0                       ; the next megabyte. The high word of the address is in the low word of D0
        SWAP      D0
        CMP.L     A3,D0
        BEQ.S     SIZEMEMORY.end
        BRA.S     SIZEMEMORY.check
SIZEMEMORY.end:
        TST.B     D3
        BEQ.S     SIZEMEMORY.mark2
        ADDQ.L    #4,A2                         ; close the last block
SIZEMEMORY.mark2:
        MOVE.L    #-1,(A2)                      ; the end of the table
        MOVE.L    4(A1),D6                      ; size of the first block
        ; Step 4. Give the previous values back, from address 0 up. This is the opposite order of
        ; step 2. Thus RAM that has 2 addresses gets the value from before the test last.
        SUBA.L    A0,A0
SIZEMEMORY.restore:
        MOVE.L    (SP)+,(A0)
        ADDA.L    #$100000,A0
        CMPA.L    A3,A0
        BNE.S     SIZEMEMORY.restore
        MOVEA.L   A4,A6
        JMP       SIZEMEMORY.done(PC)
SIZEMEMORY.done:
        JMP       (A6)
ProbeRAM:
        ; ProbeRAM. No instruction of this ROM uses it: it is a copy from the ROM of the SE. It
        ; looks for RAM at the address D0.B * 64 KB. It writes 8 patterns there and reads them back.
        ; If the pattern also shows at the address in A4, the RAM is only an image of other RAM.
        ; One good byte of the 4 is sufficient, thus one bad chip does not hide the RAM. Out: D6.L =
        ; the address if there is RAM. If not, D6 does not change. A1 = the address. It returns
        ; through A5.
        MOVEQ     #-1,D3                        ; all ones, for the data bus
        ; Make the first pattern: the same byte 4 times.
        MOVEQ     #0,D2
        MOVE.B    D0,D2
        LSL.L     #8,D2
        MOVE.B    D0,D2
        LSL.L     #8,D2
        MOVE.B    D0,D2
        LSL.L     #8,D2
        MOVE.B    D0,D2
        ; Make the address.
        LSL.L     #8,D0
        LSL.L     #8,D0
        MOVEA.L   D0,A1
        MOVEQ     #7,D0                         ; 8 patterns
        CLR.L     (A4)                          ; the image address starts at zero
SIZEMEMORY.nextPattern:
        MOVE.L    D2,(A1)                       ; write the pattern
        TST.L     (A4)                          ; does it show at the address in A4 too?
        BNE.S     SIZEMEMORY.noRAM              ; yes: only an image, no RAM
        ; Write ones to a different address. If there is no RAM, the lines of the data bus can keep
        ; the last value for a short time. The source of 1994 writes ones for the same cause
        ; (SizeMem.a:216-218, 1063).
        MOVE.L    D3,$0004
        MOVE.L    D3,$0004
        MOVE.L    (A1),D1                       ; read the pattern back
        ; Compare the 4 bytes, one at a time. D2 has 4 equal bytes, thus its rotations have no
        ; effect.
        CMP.B     D1,D2
        BEQ.S     SIZEMEMORY.good
        ROR.L     #8,D1
        ROR.L     #8,D2
        CMP.B     D1,D2
        BEQ.S     SIZEMEMORY.good
        ROR.L     #8,D1
        ROR.L     #8,D2
        CMP.B     D1,D2
        BEQ.S     SIZEMEMORY.good
        ROR.L     #8,D1
        ROR.L     #8,D2
        CMP.B     D1,D2
        BNE.S     SIZEMEMORY.noRAM              ; all 4 bytes are bad: no RAM
SIZEMEMORY.good:
        ROL.L     #1,D2                         ; the next pattern: each bit moves one position
        DBF       D0,SIZEMEMORY.nextPattern
        MOVE.L    A1,D6                         ; 8 good patterns: there is RAM
SIZEMEMORY.noRAM:
        JMP       (A5)
