; Random.s
; Gives a pseudorandom integer from -32767 to 32767
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; Random
;
; Gives a pseudorandom integer from -32767 to 32767. The routine multiplies randSeed by 16807 and
; keeps the remainder of a division by 2^31 - 1. The result is the low word of the new seed.
;
; The product has 46 bits, and the 68000 has no division for that. The 68020 has one, but this code
; does not use it. But 2^31 is 1 modulo 2^31 - 1. Thus the routine adds the bits above bit 30 to the
; bits below them, and no division is necessary.
;
; In:    randSeed  the seed, from 1 to 2^31 - 2
;        (A5).L  address of the QuickDraw globals
; Out:   4(SP).W  the result, in the space that the caller made
;        randSeed  the new seed
; Uses:  D0-D2, A0
; Apple: QuickDraw/Classic/Util.m.a:165-224
;---------------------------------------------------------------------------------------------------
Random:
        MOVEA.L   GrafGlobals(A5),A0
        MOVE.W    #$41A7,D0                     ; 16807 = 7^5
        ; Multiply the seed by 16807 in 2 parts.
        MOVE.W    D0,D2
        MULU.W    randSeed+2(A0),D0             ; D0 = low product
        MOVE.L    D0,D1
        CLR.W     D1
        SWAP      D1
        MULU.W    randSeed(A0),D2
        ADD.L     D1,D2                         ; D2 = the product without its low 16 bits
        ; Divide the product into the bits above bit 30 and the bits below.
        MOVE.L    D2,D1
        ADD.L     D1,D1                         ; with the SWAP, a shift by 15 to the right
        CLR.W     D1
        SWAP      D1                            ; D1 = the bits from bit 31 up
        ; Add the 2 parts modulo 2^31 - 1.
        ANDI.L    #$FFFF,D0                     ; bits 0-15
        SUBI.L    #$7FFFFFFF,D0                 ; subtract 2^31 - 1 first, thus the sum has no overflow
        ANDI.L    #$7FFF,D2                     ; bits 16-30
        SWAP      D2
        ADD.L     D1,D2
        ADD.L     D2,D0                         ; D0 = the sum - (2^31 - 1)
        BPL.S     Random.update                 ; the subtraction was correct
        ADDI.L    #$7FFFFFFF,D0
Random.update:
        MOVE.L    D0,randSeed(A0)
        CMPI.W    #-$8000,D0
        BNE.S     Random.result                 ; not -32768
        CLR.W     D0                            ; -32768 becomes 0: the range is symmetrical
Random.result:
        MOVE.W    D0,4(SP)
        RTS
