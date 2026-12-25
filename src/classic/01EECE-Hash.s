; 01EECE-Hash.s
; The hash function Snefru, for the check of a boot image (OS/NetBoot/Hash/Hash.c, Hash.a)
; $01EECE-$0218A2
;
; This module makes the hash value of the image that .ATBOOT gets from a server: 16 bytes that
; change if a bit of the data changes. The data is the image without its last 64 bytes, and only
; full blocks of 64 bytes. get_the_image in 0218A2-ATBootLoad.s is the only caller, and
; compare_signature there compares the value. The function is Snefru of Ralph C. Merkle, of Xerox.
; Apple's source has it with small changes by Patrick Dyson.
;
; ROUTINES. generate_hash goes through the data and calls Hash512 for each block of 64 bytes.
; Hash512 is the function: 64 bytes and 3 keys give 16 bytes. generate_boxes makes the tables that
; Hash512 reads, and GetsBoxBase gives the address of the tables in the ROM.
;
; TABLES. The ROM has 8 S-boxes of 256 longs. A byte of the data is the index of a long. In each
; box, each of the 4 columns of bytes has all values from 0 to $FF, in a mixed sequence. The
; function also uses each long with a rotation of 8, 16 and 24 bits. To make Hash512 faster,
; generate_boxes writes 4 full copies into RAM, 32 KB.
;
; THE CHAIN. The results of 4 blocks fill a buffer of 64 bytes. Hash512 makes 16 bytes from it, and
; these stay as the first part of the buffer, with space for the results of 3 more blocks. Key 2 is
; the size of the data in bits, and increases by 1 with each call.
;
; STRANGE. Hash512 uses only the first 2 of the 8 boxes: it makes one pass of 4 rounds. In Apple's
; source, only a test version has the loop that uses the other boxes (Hash.c:126-128). Thus
; 6 KB of the table in the ROM and 24 KB of the copy in RAM have no use. The code of Hash512 has no
; loop: the 64 steps are one after the other.
;
; FAULTS. generate_hash has a fault for data of less than 64 bytes.

;---------------------------------------------------------------------------------------------------
; Hash512                                                                                   $01EECE
;
; Makes 16 bytes from a block of 64 bytes and 3 keys. This is the core of the hash function Snefru.
; The 16 words of the block are a ring. A byte of a word selects a long of an S-box. The routine
; XORs this long into the word after it and the word before it. It does this for each word in 4
; rounds, one for each byte of a word. The first 4 words of the input XOR the last 4 words of the
; ring are the result. The routine uses only 2 of the 8 S-boxes.
;
; In:    8(SP).L   address of the 16 longs of data
;        4(SP).L   address of the 4 longs for the result, can be the same as the data
;        $C(SP).L  key 0
;        $10(SP).L key 1
;        $14(SP).L key 2
;        $18(SP).L address of the S-boxes in their 4 rotations (generate_boxes)
; Out:   the 4 longs at the address in 4(SP)
; Uses:  D0, D1, A0
; Name:  Apple, Hash.c:67
; Apple: OS/NetBoot/Hash/Hash.c:67-403
;---------------------------------------------------------------------------------------------------
Hash512:
        LINK.W    A6,#-$34
        MOVEM.L   D4-D7/A3-A4,-(SP)
        ; Copy the 16 words. Words 12, 13 and 14 are in D4, D5 and D6, the others are in the frame.
        MOVEA.L   hsInput(A6),A0
        MOVE.L    (A0),hsWord0(A6)
        MOVEA.L   hsInput(A6),A0
        MOVE.L    4(A0),hsWord1(A6)
        MOVEA.L   hsInput(A6),A0
        MOVE.L    8(A0),hsWord2(A6)
        MOVEA.L   hsInput(A6),A0
        MOVE.L    $C(A0),hsWord3(A6)
        MOVEA.L   hsInput(A6),A0
        MOVE.L    $10(A0),hsWord4(A6)
        MOVEA.L   hsInput(A6),A0
        MOVE.L    $14(A0),hsWord5(A6)
        MOVEA.L   hsInput(A6),A0
        MOVE.L    $18(A0),hsWord6(A6)
        MOVEA.L   hsInput(A6),A0
        MOVE.L    $1C(A0),hsWord7(A6)
        MOVEA.L   hsInput(A6),A0
        MOVE.L    $20(A0),hsWord8(A6)
        MOVEA.L   hsInput(A6),A0
        MOVE.L    $24(A0),hsWord9(A6)
        MOVEA.L   hsInput(A6),A0
        MOVE.L    $28(A0),hsWord10(A6)
        MOVEA.L   hsInput(A6),A0
        MOVE.L    $2C(A0),hsWord11(A6)
        MOVEA.L   hsInput(A6),A0
        MOVE.L    $30(A0),D4
        MOVEA.L   hsInput(A6),A0
        MOVE.L    $34(A0),D5
        MOVEA.L   hsInput(A6),A0
        MOVE.L    $38(A0),D6
        MOVEA.L   hsInput(A6),A0
        MOVE.L    $3C(A0),hsWord15(A6)
        ; The keys change the first 3 words. Keys 0 and 1 are always 0.
        MOVE.L    hsP0(A6),D0
        EOR.L     D0,hsWord0(A6)
        MOVE.L    hsP1(A6),D0
        EOR.L     D0,hsWord1(A6)
        MOVE.L    hsP2(A6),D0
        EOR.L     D0,hsWord2(A6)
        ; Round 1: bits 0-7 of each word, and the boxes with no rotation. A3 is box 0, A4 is box 1.
        ; Two words use box 0, and the next two use box 1.
        MOVEA.L   hsRotBoxes(A6),A0
        LEA       (A0),A3
        MOVEA.L   A3,A4
        ADDA.L    #hsBoxSize,A4
        MOVE.L    #$FF,D0
        AND.L     hsWord0(A6),D0
        ASL.L     #2,D0                         ; 4 bytes for each entry
        MOVE.L    0(A3,D0.L),D7                 ; box 0, byte of word 0
        EOR.L     D7,hsWord1(A6)                ; into the next word
        EOR.L     D7,hsWord15(A6)               ; into the word before it: word 15
        MOVE.L    #$FF,D0
        AND.L     hsWord1(A6),D0
        ASL.L     #2,D0
        MOVE.L    0(A3,D0.L),D7                 ; box 0, byte of word 1
        EOR.L     D7,hsWord2(A6)
        EOR.L     D7,hsWord0(A6)
        MOVE.L    #$FF,D0
        AND.L     hsWord2(A6),D0
        ASL.L     #2,D0
        MOVE.L    0(A4,D0.L),D7                 ; box 1, byte of word 2
        EOR.L     D7,hsWord3(A6)
        EOR.L     D7,hsWord1(A6)
        MOVE.L    #$FF,D0
        AND.L     hsWord3(A6),D0
        ASL.L     #2,D0
        MOVE.L    0(A4,D0.L),D7                 ; box 1, byte of word 3
        EOR.L     D7,hsWord4(A6)
        EOR.L     D7,hsWord2(A6)
        MOVE.L    #$FF,D0
        AND.L     hsWord4(A6),D0
        ASL.L     #2,D0
        MOVE.L    0(A3,D0.L),D7                 ; box 0, byte of word 4
        EOR.L     D7,hsWord5(A6)
        EOR.L     D7,hsWord3(A6)
        MOVE.L    #$FF,D0
        AND.L     hsWord5(A6),D0
        ASL.L     #2,D0
        MOVE.L    0(A3,D0.L),D7                 ; box 0, byte of word 5
        EOR.L     D7,hsWord6(A6)
        EOR.L     D7,hsWord4(A6)
        MOVE.L    #$FF,D0
        AND.L     hsWord6(A6),D0
        ASL.L     #2,D0
        MOVE.L    0(A4,D0.L),D7                 ; box 1, byte of word 6
        EOR.L     D7,hsWord7(A6)
        EOR.L     D7,hsWord5(A6)
        MOVE.L    #$FF,D0
        AND.L     hsWord7(A6),D0
        ASL.L     #2,D0
        MOVE.L    0(A4,D0.L),D7                 ; box 1, byte of word 7
        EOR.L     D7,hsWord8(A6)
        EOR.L     D7,hsWord6(A6)
        MOVE.L    #$FF,D0
        AND.L     hsWord8(A6),D0
        ASL.L     #2,D0
        MOVE.L    0(A3,D0.L),D7                 ; box 0, byte of word 8
        EOR.L     D7,hsWord9(A6)
        EOR.L     D7,hsWord7(A6)
        MOVE.L    #$FF,D0
        AND.L     hsWord9(A6),D0
        ASL.L     #2,D0
        MOVE.L    0(A3,D0.L),D7                 ; box 0, byte of word 9
        EOR.L     D7,hsWord10(A6)
        EOR.L     D7,hsWord8(A6)
        MOVE.L    #$FF,D0
        AND.L     hsWord10(A6),D0
        ASL.L     #2,D0
        MOVE.L    0(A4,D0.L),D7                 ; box 1, byte of word 10
        EOR.L     D7,hsWord11(A6)
        EOR.L     D7,hsWord9(A6)
        MOVE.L    #$FF,D0
        AND.L     hsWord11(A6),D0
        ASL.L     #2,D0
        MOVE.L    0(A4,D0.L),D7                 ; box 1, byte of word 11
        EOR.L     D7,D4
        EOR.L     D7,hsWord10(A6)
        MOVE.L    #$FF,D0
        AND.L     D4,D0
        ASL.L     #2,D0
        MOVE.L    0(A3,D0.L),D7                 ; box 0, byte of word 12
        EOR.L     D7,D5
        EOR.L     D7,hsWord11(A6)
        MOVE.L    #$FF,D0
        AND.L     D5,D0
        ASL.L     #2,D0
        MOVE.L    0(A3,D0.L),D7                 ; box 0, byte of word 13
        EOR.L     D7,D6
        EOR.L     D7,D4
        MOVE.L    #$FF,D0
        AND.L     D6,D0
        ASL.L     #2,D0
        MOVE.L    0(A4,D0.L),D7                 ; box 1, byte of word 14
        EOR.L     D7,hsWord15(A6)
        EOR.L     D7,D5
        MOVE.L    #$FF,D0
        AND.L     hsWord15(A6),D0
        ASL.L     #2,D0
        MOVE.L    0(A4,D0.L),D7                 ; box 1, byte of word 15
        EOR.L     D7,hsWord0(A6)
        EOR.L     D7,D6
        ; Round 2: bits 16-23, and the boxes with a rotation of 16 bits.
        ADDA.W    #2*hsRotSize,A3
        MOVEA.L   A3,A4
        ADDA.L    #hsBoxSize,A4
        MOVEQ     #$10,D0
        MOVE.L    hsWord0(A6),D1
        LSR.L     D0,D1
        MOVE.L    #$FF,D0
        AND.L     D1,D0
        ASL.L     #2,D0
        MOVE.L    0(A3,D0.L),D7                 ; box 0, byte of word 0
        EOR.L     D7,hsWord1(A6)
        EOR.L     D7,hsWord15(A6)
        MOVEQ     #$10,D0
        MOVE.L    hsWord1(A6),D1
        LSR.L     D0,D1
        MOVE.L    #$FF,D0
        AND.L     D1,D0
        ASL.L     #2,D0
        MOVE.L    0(A3,D0.L),D7                 ; box 0, byte of word 1
        EOR.L     D7,hsWord2(A6)
        EOR.L     D7,hsWord0(A6)
        MOVEQ     #$10,D0
        MOVE.L    hsWord2(A6),D1
        LSR.L     D0,D1
        MOVE.L    #$FF,D0
        AND.L     D1,D0
        ASL.L     #2,D0
        MOVE.L    0(A4,D0.L),D7                 ; box 1, byte of word 2
        EOR.L     D7,hsWord3(A6)
        EOR.L     D7,hsWord1(A6)
        MOVEQ     #$10,D0
        MOVE.L    hsWord3(A6),D1
        LSR.L     D0,D1
        MOVE.L    #$FF,D0
        AND.L     D1,D0
        ASL.L     #2,D0
        MOVE.L    0(A4,D0.L),D7                 ; box 1, byte of word 3
        EOR.L     D7,hsWord4(A6)
        EOR.L     D7,hsWord2(A6)
        MOVEQ     #$10,D0
        MOVE.L    hsWord4(A6),D1
        LSR.L     D0,D1
        MOVE.L    #$FF,D0
        AND.L     D1,D0
        ASL.L     #2,D0
        MOVE.L    0(A3,D0.L),D7                 ; box 0, byte of word 4
        EOR.L     D7,hsWord5(A6)
        EOR.L     D7,hsWord3(A6)
        MOVEQ     #$10,D0
        MOVE.L    hsWord5(A6),D1
        LSR.L     D0,D1
        MOVE.L    #$FF,D0
        AND.L     D1,D0
        ASL.L     #2,D0
        MOVE.L    0(A3,D0.L),D7                 ; box 0, byte of word 5
        EOR.L     D7,hsWord6(A6)
        EOR.L     D7,hsWord4(A6)
        MOVEQ     #$10,D0
        MOVE.L    hsWord6(A6),D1
        LSR.L     D0,D1
        MOVE.L    #$FF,D0
        AND.L     D1,D0
        ASL.L     #2,D0
        MOVE.L    0(A4,D0.L),D7                 ; box 1, byte of word 6
        EOR.L     D7,hsWord7(A6)
        EOR.L     D7,hsWord5(A6)
        MOVEQ     #$10,D0
        MOVE.L    hsWord7(A6),D1
        LSR.L     D0,D1
        MOVE.L    #$FF,D0
        AND.L     D1,D0
        ASL.L     #2,D0
        MOVE.L    0(A4,D0.L),D7                 ; box 1, byte of word 7
        EOR.L     D7,hsWord8(A6)
        EOR.L     D7,hsWord6(A6)
        MOVEQ     #$10,D0
        MOVE.L    hsWord8(A6),D1
        LSR.L     D0,D1
        MOVE.L    #$FF,D0
        AND.L     D1,D0
        ASL.L     #2,D0
        MOVE.L    0(A3,D0.L),D7                 ; box 0, byte of word 8
        EOR.L     D7,hsWord9(A6)
        EOR.L     D7,hsWord7(A6)
        MOVEQ     #$10,D0
        MOVE.L    hsWord9(A6),D1
        LSR.L     D0,D1
        MOVE.L    #$FF,D0
        AND.L     D1,D0
        ASL.L     #2,D0
        MOVE.L    0(A3,D0.L),D7                 ; box 0, byte of word 9
        EOR.L     D7,hsWord10(A6)
        EOR.L     D7,hsWord8(A6)
        MOVEQ     #$10,D0
        MOVE.L    hsWord10(A6),D1
        LSR.L     D0,D1
        MOVE.L    #$FF,D0
        AND.L     D1,D0
        ASL.L     #2,D0
        MOVE.L    0(A4,D0.L),D7                 ; box 1, byte of word 10
        EOR.L     D7,hsWord11(A6)
        EOR.L     D7,hsWord9(A6)
        MOVEQ     #$10,D0
        MOVE.L    hsWord11(A6),D1
        LSR.L     D0,D1
        MOVE.L    #$FF,D0
        AND.L     D1,D0
        ASL.L     #2,D0
        MOVE.L    0(A4,D0.L),D7                 ; box 1, byte of word 11
        EOR.L     D7,D4
        EOR.L     D7,hsWord10(A6)
        MOVEQ     #$10,D0
        MOVE.L    D4,D1
        LSR.L     D0,D1
        MOVE.L    #$FF,D0
        AND.L     D1,D0
        ASL.L     #2,D0
        MOVE.L    0(A3,D0.L),D7                 ; box 0, byte of word 12
        EOR.L     D7,D5
        EOR.L     D7,hsWord11(A6)
        MOVEQ     #$10,D0
        MOVE.L    D5,D1
        LSR.L     D0,D1
        MOVE.L    #$FF,D0
        AND.L     D1,D0
        ASL.L     #2,D0
        MOVE.L    0(A3,D0.L),D7                 ; box 0, byte of word 13
        EOR.L     D7,D6
        EOR.L     D7,D4
        MOVEQ     #$10,D0
        MOVE.L    D6,D1
        LSR.L     D0,D1
        MOVE.L    #$FF,D0
        AND.L     D1,D0
        ASL.L     #2,D0
        MOVE.L    0(A4,D0.L),D7                 ; box 1, byte of word 14
        EOR.L     D7,hsWord15(A6)
        EOR.L     D7,D5
        MOVEQ     #$10,D0
        MOVE.L    hsWord15(A6),D1
        LSR.L     D0,D1
        MOVE.L    #$FF,D0
        AND.L     D1,D0
        ASL.L     #2,D0
        MOVE.L    0(A4,D0.L),D7                 ; box 1, byte of word 15
        EOR.L     D7,hsWord0(A6)
        EOR.L     D7,D6
        ; Round 3: bits 24-31, and the boxes with a rotation of 8 bits.
        SUBA.W    #hsRotSize,A3
        MOVEA.L   A3,A4
        ADDA.L    #hsBoxSize,A4
        MOVEQ     #$18,D0
        MOVE.L    hsWord0(A6),D1
        LSR.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A3,D1.L),D7                 ; box 0, byte of word 0
        EOR.L     D7,hsWord1(A6)
        EOR.L     D7,hsWord15(A6)
        MOVEQ     #$18,D0
        MOVE.L    hsWord1(A6),D1
        LSR.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A3,D1.L),D7                 ; box 0, byte of word 1
        EOR.L     D7,hsWord2(A6)
        EOR.L     D7,hsWord0(A6)
        MOVEQ     #$18,D0
        MOVE.L    hsWord2(A6),D1
        LSR.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A4,D1.L),D7                 ; box 1, byte of word 2
        EOR.L     D7,hsWord3(A6)
        EOR.L     D7,hsWord1(A6)
        MOVEQ     #$18,D0
        MOVE.L    hsWord3(A6),D1
        LSR.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A4,D1.L),D7                 ; box 1, byte of word 3
        EOR.L     D7,hsWord4(A6)
        EOR.L     D7,hsWord2(A6)
        MOVEQ     #$18,D0
        MOVE.L    hsWord4(A6),D1
        LSR.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A3,D1.L),D7                 ; box 0, byte of word 4
        EOR.L     D7,hsWord5(A6)
        EOR.L     D7,hsWord3(A6)
        MOVEQ     #$18,D0
        MOVE.L    hsWord5(A6),D1
        LSR.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A3,D1.L),D7                 ; box 0, byte of word 5
        EOR.L     D7,hsWord6(A6)
        EOR.L     D7,hsWord4(A6)
        MOVEQ     #$18,D0
        MOVE.L    hsWord6(A6),D1
        LSR.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A4,D1.L),D7                 ; box 1, byte of word 6
        EOR.L     D7,hsWord7(A6)
        EOR.L     D7,hsWord5(A6)
        MOVEQ     #$18,D0
        MOVE.L    hsWord7(A6),D1
        LSR.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A4,D1.L),D7                 ; box 1, byte of word 7
        EOR.L     D7,hsWord8(A6)
        EOR.L     D7,hsWord6(A6)
        MOVEQ     #$18,D0
        MOVE.L    hsWord8(A6),D1
        LSR.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A3,D1.L),D7                 ; box 0, byte of word 8
        EOR.L     D7,hsWord9(A6)
        EOR.L     D7,hsWord7(A6)
        MOVEQ     #$18,D0
        MOVE.L    hsWord9(A6),D1
        LSR.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A3,D1.L),D7                 ; box 0, byte of word 9
        EOR.L     D7,hsWord10(A6)
        EOR.L     D7,hsWord8(A6)
        MOVEQ     #$18,D0
        MOVE.L    hsWord10(A6),D1
        LSR.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A4,D1.L),D7                 ; box 1, byte of word 10
        EOR.L     D7,hsWord11(A6)
        EOR.L     D7,hsWord9(A6)
        MOVEQ     #$18,D0
        MOVE.L    hsWord11(A6),D1
        LSR.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A4,D1.L),D7                 ; box 1, byte of word 11
        EOR.L     D7,D4
        EOR.L     D7,hsWord10(A6)
        MOVEQ     #$18,D0
        MOVE.L    D4,D1
        LSR.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A3,D1.L),D7                 ; box 0, byte of word 12
        EOR.L     D7,D5
        EOR.L     D7,hsWord11(A6)
        MOVEQ     #$18,D0
        MOVE.L    D5,D1
        LSR.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A3,D1.L),D7                 ; box 0, byte of word 13
        EOR.L     D7,D6
        EOR.L     D7,D4
        MOVEQ     #$18,D0
        MOVE.L    D6,D1
        LSR.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A4,D1.L),D7                 ; box 1, byte of word 14
        EOR.L     D7,hsWord15(A6)
        EOR.L     D7,D5
        MOVEQ     #$18,D0
        MOVE.L    hsWord15(A6),D1
        LSR.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A4,D1.L),D7                 ; box 1, byte of word 15
        EOR.L     D7,hsWord0(A6)
        EOR.L     D7,D6
        ; Round 4: bits 8-15, and the boxes with a rotation of 24 bits. The compiler left out
        ;          most XORs whose result has no later use, so most steps change only the next word.
        ;          The XOR from word 1 into word 0 also has no use, but it is there.
        ADDA.W    #2*hsRotSize,A3
        MOVEA.L   A3,A4
        ADDA.L    #hsBoxSize,A4
        MOVE.L    hsWord0(A6),D0
        LSR.L     #8,D0
        MOVE.L    #$FF,D1
        AND.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A3,D1.L),D7                 ; box 0, byte of word 0
        EOR.L     D7,hsWord1(A6)
        EOR.L     D7,hsWord15(A6)
        MOVE.L    hsWord1(A6),D0
        LSR.L     #8,D0
        MOVE.L    #$FF,D1
        AND.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A3,D1.L),D7                 ; box 0, byte of word 1
        EOR.L     D7,hsWord2(A6)
        EOR.L     D7,hsWord0(A6)
        MOVE.L    hsWord2(A6),D0
        LSR.L     #8,D0
        MOVE.L    #$FF,D1
        AND.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A4,D1.L),D7                 ; box 1, byte of word 2
        EOR.L     D7,hsWord3(A6)
        MOVE.L    hsWord3(A6),D0
        LSR.L     #8,D0
        MOVE.L    #$FF,D1
        AND.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A4,D1.L),D7                 ; box 1, byte of word 3
        EOR.L     D7,hsWord4(A6)
        MOVE.L    hsWord4(A6),D0
        LSR.L     #8,D0
        MOVE.L    #$FF,D1
        AND.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A3,D1.L),D7                 ; box 0, byte of word 4
        EOR.L     D7,hsWord5(A6)
        MOVE.L    hsWord5(A6),D0
        LSR.L     #8,D0
        MOVE.L    #$FF,D1
        AND.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A3,D1.L),D7                 ; box 0, byte of word 5
        EOR.L     D7,hsWord6(A6)
        MOVE.L    hsWord6(A6),D0
        LSR.L     #8,D0
        MOVE.L    #$FF,D1
        AND.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A4,D1.L),D7                 ; box 1, byte of word 6
        EOR.L     D7,hsWord7(A6)
        MOVE.L    hsWord7(A6),D0
        LSR.L     #8,D0
        MOVE.L    #$FF,D1
        AND.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A4,D1.L),D7                 ; box 1, byte of word 7
        EOR.L     D7,hsWord8(A6)
        MOVE.L    hsWord8(A6),D0
        LSR.L     #8,D0
        MOVE.L    #$FF,D1
        AND.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A3,D1.L),D7                 ; box 0, byte of word 8
        EOR.L     D7,hsWord9(A6)
        MOVE.L    hsWord9(A6),D0
        LSR.L     #8,D0
        MOVE.L    #$FF,D1
        AND.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A3,D1.L),D7                 ; box 0, byte of word 9
        EOR.L     D7,hsWord10(A6)
        MOVE.L    hsWord10(A6),D0
        LSR.L     #8,D0
        MOVE.L    #$FF,D1
        AND.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A4,D1.L),D7                 ; box 1, byte of word 10
        EOR.L     D7,hsWord11(A6)
        MOVE.L    hsWord11(A6),D0
        LSR.L     #8,D0
        MOVE.L    #$FF,D1
        AND.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A4,D1.L),D7                 ; box 1, byte of word 11
        EOR.L     D7,D4
        MOVE.L    D4,D0
        LSR.L     #8,D0
        MOVE.L    #$FF,D1
        AND.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A3,D1.L),D7                 ; box 0, byte of word 12
        EOR.L     D7,D5
        MOVE.L    D5,D0
        LSR.L     #8,D0
        MOVE.L    #$FF,D1
        AND.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A3,D1.L),D7                 ; box 0, byte of word 13
        EOR.L     D7,D6
        EOR.L     D7,D4
        MOVE.L    D6,D0
        LSR.L     #8,D0
        MOVE.L    #$FF,D1
        AND.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A4,D1.L),D7                 ; box 1, byte of word 14
        EOR.L     D7,hsWord15(A6)
        EOR.L     D7,D5
        MOVE.L    hsWord15(A6),D0
        LSR.L     #8,D0
        MOVE.L    #$FF,D1
        AND.L     D0,D1
        ASL.L     #2,D1
        MOVE.L    0(A4,D1.L),D7                 ; box 1, byte of word 15
        EOR.L     D7,D6
        ; The keys change words 14, 13 and 12. The result is input XOR ring, from the last word
        ; back.
        MOVE.L    hsP0(A6),D0
        EOR.L     D0,D6
        MOVE.L    hsP1(A6),D0
        EOR.L     D0,D5
        MOVE.L    hsP2(A6),D0
        EOR.L     D0,D4
        MOVEA.L   hsInput(A6),A0
        MOVE.L    hsWord15(A6),D0               ; word 15
        MOVE.L    (A0),D1
        EOR.L     D0,D1                         ; with word 0 of the input
        MOVEA.L   hsOutput(A6),A0
        MOVE.L    D1,(A0)
        MOVEA.L   hsInput(A6),A0
        MOVE.L    D6,D0
        MOVE.L    4(A0),D1
        EOR.L     D0,D1
        MOVEA.L   hsOutput(A6),A0
        MOVE.L    D1,4(A0)
        MOVEA.L   hsInput(A6),A0
        MOVE.L    D5,D0
        MOVE.L    8(A0),D1
        EOR.L     D0,D1
        MOVEA.L   hsOutput(A6),A0
        MOVE.L    D1,8(A0)
        MOVEA.L   hsInput(A6),A0
        MOVE.L    D4,D0
        MOVE.L    $C(A0),D1
        EOR.L     D0,D1
        MOVEA.L   hsOutput(A6),A0
        MOVE.L    D1,$C(A0)
        MOVEM.L   -$4C(A6),D4-D7/A3-A4
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; generate_boxes                                                                            $01F62A
;
; Makes 4 copies of the 8 S-boxes in RAM, with the longs rotated right by 0, 8, 16 and 24 bits.
; Hash512 then does not have to rotate. The copies use 32 KB. Hash512 reads only boxes 0 and 1 of
; each copy, so it has no use for 24 KB of them.
;
; In:    4(SP).L  address of the 8 S-boxes
;        8(SP).L  address of the variable for the pointer to the copies
; Out:   D0.W     0 or the error of the Memory Manager
;        the variable has the pointer, or 0 after an error
; Uses:  D0-D2, A0, A1
; Name:  Apple, Hash.c:439
; Apple: OS/NetBoot/Hash/Hash.c:439-482
;---------------------------------------------------------------------------------------------------
generate_boxes:
        LINK.W    A6,#0
        MOVEM.L   D3-D7/A3-A4,-(SP)
        SUBQ.L    #4,SP                         ; for the result
        MOVE.L    #4*hsRotSize,-(SP)
        JSR       glNewPtr(PC)
        MOVEA.L   hsRotVar(A6),A0
        MOVE.L    (SP)+,(A0)
        MOVEA.L   hsRotVar(A6),A0
        TST.L     (A0)
        BNE.S     generate_boxes.makeBoxes      ; there is memory
        SUBQ.L    #2,SP                         ; a call of the C function MemError, in line
        MOVE.W    MemErr,(SP)
        MOVE.W    (SP)+,D0
        BRA.W     generate_boxes.exit
generate_boxes.makeBoxes:
        MOVEQ     #0,D4                         ; D4 = number of the box
        MOVEQ     #8,D3                         ; 8 boxes
        ; Copy with no rotation. The compiler multiplies the long D4 by $400 in two halves, also
        ; before each of the 3 other copies.
generate_boxes.nextBox:
        MOVEA.L   hsSrcBoxes(A6),A0
        MOVE.L    D4,D0
        MOVE.L    D0,D1
        MULU.W    #hsBoxSize,D0
        SWAP      D1
        MULU.W    #hsBoxSize,D1
        SWAP      D1
        CLR.W     D1
        ADD.L     D1,D0
        LEA       0(A0,D0.L),A3                 ; A3 = the box in the ROM
        MOVEA.L   hsRotVar(A6),A0
        MOVEA.L   (A0),A0
        MOVE.L    D4,D0
        MOVE.L    D0,D1
        MULU.W    #hsBoxSize,D0
        SWAP      D1
        MULU.W    #hsBoxSize,D1
        SWAP      D1
        CLR.W     D1
        ADD.L     D1,D0
        LEA       0(A0,D0.L),A4                 ; A4 = the box in the copy
        CLR.W     D7
        MOVE.W    #$100,D2                      ; longs in a box
generate_boxes.copy0:
        MOVE.L    (A3)+,(A4)+
        ADDQ.W    #1,D7
        CMP.W     D7,D2
        BGT.S     generate_boxes.copy0
        ; Copy with a rotation of 8 bits to the right.
        MOVEA.L   hsSrcBoxes(A6),A0
        MOVE.L    D4,D0
        MOVE.L    D0,D1
        MULU.W    #hsBoxSize,D0
        SWAP      D1
        MULU.W    #hsBoxSize,D1
        SWAP      D1
        CLR.W     D1
        ADD.L     D1,D0
        LEA       0(A0,D0.L),A3
        MOVEA.L   hsRotVar(A6),A0
        MOVEA.L   (A0),A0
        MOVE.L    D4,D0
        MOVE.L    D0,D1
        MULU.W    #hsBoxSize,D0
        SWAP      D1
        MULU.W    #hsBoxSize,D1
        SWAP      D1
        CLR.W     D1
        ADD.L     D1,D0
        LEA       hsRotSize(A0),A0
        LEA       0(A0,D0.L),A4
        MOVEQ     #$18,D5                       ; shift left
        MOVEQ     #8,D6                         ; shift right
        CLR.W     D7
        MOVE.W    #$100,D2
generate_boxes.copy8:
        MOVE.L    (A3),D0
        LSR.L     D6,D0
        MOVE.L    (A3)+,D1
        LSL.L     D5,D1
        OR.L      D0,D1                         ; the two shifts together are the rotation
        MOVE.L    D1,(A4)+
        ADDQ.W    #1,D7
        CMP.W     D7,D2
        BGT.S     generate_boxes.copy8
        ; Copy with a rotation of 16 bits.
        MOVEA.L   hsSrcBoxes(A6),A0
        MOVE.L    D4,D0
        MOVE.L    D0,D1
        MULU.W    #hsBoxSize,D0
        SWAP      D1
        MULU.W    #hsBoxSize,D1
        SWAP      D1
        CLR.W     D1
        ADD.L     D1,D0
        LEA       0(A0,D0.L),A3
        MOVEA.L   hsRotVar(A6),A0
        MOVEA.L   (A0),A0
        MOVE.L    D4,D0
        MOVE.L    D0,D1
        MULU.W    #hsBoxSize,D0
        SWAP      D1
        MULU.W    #hsBoxSize,D1
        SWAP      D1
        CLR.W     D1
        ADD.L     D1,D0
        LEA       2*hsRotSize(A0),A0
        LEA       0(A0,D0.L),A4
        MOVEQ     #$10,D6
        MOVE.B    D6,D5
        CLR.W     D7
        MOVE.W    #$100,D2
generate_boxes.copy16:
        MOVE.L    (A3),D0
        LSR.L     D6,D0
        MOVE.L    (A3)+,D1
        LSL.L     D5,D1
        OR.L      D0,D1
        MOVE.L    D1,(A4)+
        ADDQ.W    #1,D7
        CMP.W     D7,D2
        BGT.S     generate_boxes.copy16
        ; Copy with a rotation of 24 bits to the right.
        MOVEA.L   hsSrcBoxes(A6),A0
        MOVE.L    D4,D0
        MOVE.L    D0,D1
        MULU.W    #hsBoxSize,D0
        SWAP      D1
        MULU.W    #hsBoxSize,D1
        SWAP      D1
        CLR.W     D1
        ADD.L     D1,D0
        LEA       0(A0,D0.L),A3
        MOVEA.L   hsRotVar(A6),A0
        MOVEA.L   (A0),A0
        MOVE.L    D4,D0
        MOVE.L    D0,D1
        MULU.W    #hsBoxSize,D0
        SWAP      D1
        MULU.W    #hsBoxSize,D1
        SWAP      D1
        CLR.W     D1
        ADD.L     D1,D0
        LEA       3*hsRotSize(A0),A0
        LEA       0(A0,D0.L),A4
        MOVEQ     #8,D5
        MOVEQ     #$18,D6
        CLR.W     D7
        MOVE.W    #$100,D2
generate_boxes.copy24:
        MOVE.L    (A3),D0
        LSR.L     D6,D0
        MOVE.L    (A3)+,D1
        LSL.L     D5,D1
        OR.L      D0,D1
        MOVE.L    D1,(A4)+
        ADDQ.W    #1,D7
        CMP.W     D7,D2
        BGT.S     generate_boxes.copy24
        ADDQ.L    #1,D4
        CMP.L     D4,D3
        BGT.W     generate_boxes.nextBox
        MOVEQ     #0,D0                         ; no error
generate_boxes.exit:
        MOVEM.L   -$1C(A6),D3-D7/A3-A4
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; generate_hash                                                                             $01F7C6
;
; Makes the hash value of a boot image: 16 bytes. Hash512 makes 16 bytes from each 64 bytes of the
; data, and a buffer of 64 bytes collects them. If the buffer is full, Hash512 makes 16 bytes from
; it, and they become the start of the next buffer. At the end Hash512 makes the result from the
; buffer. The third key starts as the number of bits and increases by 1 with each call. The same
; blocks in a different order thus give a different result. The routine does not use the bytes after
; the last full block of 64. If the size is less than 64, the loop does not end correctly. From
; 0 to 63 bytes, the size goes below 0, and the loop continues for 4 GB of addresses. A negative size
; becomes a number near 256 MB. The caller subtracts 64 from the size of the image, thus the size can
; be negative.
;
; In:    4(SP).L    address of the 8 S-boxes
;        8(SP).L    address of a variable: 0, or the pointer to the rotated boxes
;        $C(SP).L   address of the data
;        $10(SP).L  address for the 16 bytes of the result
;        $14(SP).L  size of the data in bytes, at least 64
; Out:   D0.W       0 or the error of the Memory Manager
;        the variable has the pointer to the rotated boxes. The caller releases them
; Uses:  D0-D2, A0, A1
; Name:  Apple, Hash.c:505
; Apple: OS/NetBoot/Hash/Hash.c:505-547
;---------------------------------------------------------------------------------------------------
generate_hash:
        LINK.W    A6,#-$40
        MOVEM.L   D3-D7/A3-A4,-(SP)
        MOVEA.L   hsRotVar(A6),A4
        LEA       hsTemp(A6),A3                 ; A3 = the buffer
        MOVE.L    hsSize(A6),D4                 ; no use: the next line writes D4 again
        MOVEQ     #0,D4                         ; key 0
        MOVEQ     #0,D5                         ; key 1
        MOVE.L    hsSize(A6),D0
        ASL.L     #3,D0
        MOVE.L    D0,D6                         ; key 2 = number of bits
        MOVE.L    #$FFFFFC0,D0                  ; only full blocks, and less than 256 MB
        AND.L     hsSize(A6),D0
        MOVE.L    D0,hsSize(A6)
        TST.L     (A4)
        BNE.S     generate_hash.clear           ; the rotated boxes are there
        MOVE.L    A4,-(SP)
        MOVE.L    hsSrcBoxes(A6),-(SP)
        JSR       generate_boxes(PC)
        MOVE.W    D0,D7
        ADDQ.L    #8,SP
        BEQ.S     generate_hash.clear
        MOVE.W    D7,D0
        BRA.W     generate_hash.exit            ; no memory
generate_hash.clear:
        MOVEQ     #0,D7
        MOVEQ     #$10,D3
generate_hash.clearNext:
        MOVE.L    D7,D0
        ASL.W     #2,D0
        MOVEQ     #0,D1
        MOVE.L    D1,0(A3,D0.W)
        ADDQ.L    #1,D7
        CMP.L     D7,D3
        BGT.S     generate_hash.clearNext
        MOVEQ     #0,D7
        ; Hash the next 64 bytes into the next free 16 bytes of the buffer. D7 = index of this long.
generate_hash.nextBlock:
        MOVE.L    (A4),-(SP)
        MOVE.L    D6,-(SP)
        MOVE.L    D5,-(SP)
        MOVE.L    D4,-(SP)
        MOVE.L    hsData(A6),-(SP)
        MOVE.L    D7,D0
        ASL.W     #2,D0
        PEA       0(A3,D0.W)
        JSR       Hash512(PC)
        ADDQ.L    #1,D6                         ; key 2 is different in each call
        SUBI.L    #$40,hsSize(A6)
        ADDI.L    #$40,hsData(A6)
        ADDQ.L    #4,D7
        MOVEQ     #$10,D0
        CMP.L     D7,D0
        LEA       $18(SP),SP
        BGT.S     generate_hash.bufferOK        ; the buffer has space
        ; The buffer is full. Hash it into its own first 16 bytes.
        MOVE.L    (A4),-(SP)
        MOVE.L    D6,-(SP)
        MOVE.L    D5,-(SP)
        MOVE.L    D4,-(SP)
        MOVE.L    A3,-(SP)
        MOVE.L    A3,-(SP)
        JSR       Hash512(PC)
        MOVEQ     #4,D7                         ; the next free long
        ADDQ.L    #1,D6
        LEA       $18(SP),SP
generate_hash.bufferOK:
        TST.L     hsSize(A6)
        BHI.S     generate_hash.nextBlock
        ; Hash the buffer into the result. It can have old data after the last 16 bytes.
        MOVE.L    (A4),-(SP)
        MOVE.L    D6,-(SP)
        MOVE.L    D5,-(SP)
        MOVE.L    D4,-(SP)
        MOVE.L    A3,-(SP)
        MOVE.L    hsResult(A6),-(SP)
        JSR       Hash512(PC)
        MOVEQ     #0,D0
        LEA       $18(SP),SP
generate_hash.exit:
        MOVEM.L   -$5C(A6),D3-D7/A3-A4
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; GetsBoxBase                                                                               $01F89A
;
; Returns the address of the S-boxes of the hash function.
;
; In:    none
; Out:   D0.L  address of the 8 boxes
; Uses:  D0, A0
; Name:  Apple, Hash.a:49
; Apple: OS/NetBoot/Hash/Hash.a:49-2130
;---------------------------------------------------------------------------------------------------
GetsBoxBase:
        LEA       GetsBoxBase.sBoxBase(PC),A0
        MOVE.L    A0,D0                         ; the result for C
        RTS
        ; The 'Tables For the Xerox Secure Hash Function', by Ralph C. Merkle (Hash.a:4-37).
        ; They have 8 boxes of 256 longs. A byte of the data selects a long of a box.
        ; Box 0
GetsBoxBase.sBoxBase:
        DC.L      $64F9001B,$FEDDCDF6,$7C8FF1E2,$11D71514,$8B8C18D3,$DDDF881E,$6EAB5056,$88CED8E1
        DC.L      $49148959,$69C56FD5,$B7994F03,$0FBCEE3E,$3C264940,$21557E58,$E14B3FC2,$2E5CF591
        DC.L      $DCEFF8CE,$092A1648,$BE812936,$FF7B0C6A,$D5251037,$AFA448F1,$7DAFC95A,$1EA69C3F
        DC.L      $A417ABE7,$5890E423,$B0CB70C0,$C85025F7,$244D97E3,$1FF3595F,$C4EC6396,$59181E17
        DC.L      $E635B477,$354E7DBF,$796F7753,$66EB52CC,$77C3F995,$32E3A927,$80CCAED6,$4E2BE89D
        DC.L      $375BBD28,$AD1A3D05,$2B1B42B3,$16C44C71,$4D54BFA8,$E57DDC7A,$EC6D8144,$5A71046B
        DC.L      $D8229650,$87FC8F24,$CBC60E09,$B6390366,$D9F76092,$D393A70B,$1D31A08A,$9CD971C9
        DC.L      $5C1EF445,$86FAB694,$FDB44165,$8EAAFCBE,$4BCAC6EB,$FB7A94E5,$5789D04E,$FA13CF35
        DC.L      $236B8DA9,$4133F000,$6224261C,$F412F23B,$E75E56A4,$30022116,$BAF17F1F,$D09872F9
        DC.L      $C1A3699C,$F1E802AA,$0DD145DC,$4FDCE093,$8D8412F0,$6CD0F376,$3DE6B73D,$84BA737F
        DC.L      $B43A30F2,$44569F69,$00E4EACA,$B58DE3B0,$959113C8,$D62EFEE9,$90861F83,$CED69874
        DC.L      $2F793CEE,$E8571C30,$483665D1,$AB07B031,$914C844F,$15BF3BE8,$2C3F2A9A,$9EB95FD4
        DC.L      $92E7472D,$2297CC5B,$EE5F2782,$5377B562,$DB8EBBCF,$F961DEDD,$C59B5C60,$1BD3910D
        DC.L      $26D206AD,$B28514D8,$5ECF6B52,$7FEA78BB,$504879AC,$ED34A884,$36E51D3C,$1753741D
        DC.L      $8C47CAED,$9D0A40EF,$3145E221,$DA27EB70,$DF730BA3,$183C8789,$739AC0A6,$9A58DFC6
        DC.L      $54B134C1,$AC3E242E,$CC493902,$7B2DDA99,$8F15BC01,$29FD38C7,$27D5318F,$604AAFF5
        DC.L      $F29C6818,$C38AA2EC,$1019D4C3,$A8FB936E,$20ED7B39,$0B686119,$89A0906F,$1CC7829E
        DC.L      $9952EF4B,$850E9E8C,$CD063A90,$67002F8E,$CFAC8CB7,$EAA24B11,$988B4E6C,$46F066DF
        DC.L      $CA7EEC08,$C7BBA664,$831D17BD,$63F575E6,$9764350E,$47870D42,$026CA4A2,$8167D587
        DC.L      $61B6ADAB,$AA6564D2,$70DA237B,$25E1C74A,$A1C901A0,$0EB0A5DA,$7670F741,$51C05AEA
        DC.L      $933DFA32,$0759FF1A,$56010AB8,$5FDECB78,$3F32EDF8,$AEBEDBB9,$39F8326D,$D20858C5
        DC.L      $9B638BE4,$A572C80A,$28E0A19F,$432099FC,$3A37C3CD,$BF95C585,$B392C12A,$6AA707D7
        DC.L      $52F66A61,$12D483B1,$96435B5E,$3E75802B,$3BA52B33,$A99F51A5,$BDA1E157,$78C2E70C
        DC.L      $FCAE7CE0,$D1602267,$2AFFAC4D,$4A510947,$0AB2B83A,$7A04E579,$340DFD80,$B916E922
        DC.L      $E29D5E9B,$F5624AF4,$4CA9D9AF,$6BBD2CFE,$E3B7F620,$C2746E07,$5B42B9B6,$A06919BC
        DC.L      $F0F2C40F,$72217AB5,$14C19DF3,$F3802DAE,$E094BEB4,$A2101AFF,$0529575D,$55CDB27C
        DC.L      $A33BDDB2,$6528B37D,$740C05DB,$E96A62C4,$40782846,$6D30D706,$BBF48E2C,$BCE2D3DE
        DC.L      $049E37FA,$01B5E634,$2D886D8D,$7E5A2E7E,$D7412013,$06E90F97,$E45D3EBA,$B8AD3386
        DC.L      $13051B25,$0C035354,$71C89B75,$C638FBD0,$197F11A1,$EF0F08FB,$F8448651,$38409563
        DC.L      $452F4443,$5D464D55,$03D8764C,$B1B8D638,$A70BBA2F,$94B3D210,$EB6692A7,$D409C2D9
        DC.L      $68838526,$A6DB8A15,$751F6C98,$DE769A88,$C9EE4668,$1A82A373,$0896AA49,$42233681
        DC.L      $F62C55CB,$9F1C5404,$F74FB15C,$C06E4312,$6FFE5D72,$8AA8678B,$337CD129,$8211CEFD
        ; Box 1
        DC.L      $61B0B02F,$00E27716,$BF32D884,$6FA356FF,$35842720,$54607261,$7828C5AE,$294211CF
        DC.L      $4E81528B,$DD5457A7,$0D9D32BE,$AF55B23F,$3F8699A0,$DBB4AF42,$D744DC65,$0C93ECF0
        DC.L      $E359680B,$046DF2EF,$1BF24487,$595146D2,$8BDFD42B,$2B0D38EA,$AC18A09F,$73AF8D78
        DC.L      $68AEBA06,$C5FFA500,$8DB36B2D,$A040D9B7,$8583C012,$B5FC22E3,$239714D5,$A795C69A
        DC.L      $B43FBCDB,$628D4AE0,$187A5941,$A9491C34,$77CB9482,$14530C67,$478A1253,$754AE323
        DC.L      $7EA8C1E7,$9087BFAF,$D219BBE5,$608500CB,$3E6940A4,$3B7D5F5B,$B95E86F7,$08CDC2E1
        DC.L      $02F7AD77,$40B5DAF1,$8E725492,$740FA82C,$3094F8E8,$C925810A,$89FA96C6,$7C4375D1
        DC.L      $2F36B383,$A461C74F,$4426906D,$20093EDA,$2C41DFD8,$D8E06097,$D08B1A03,$5EBBEA72
        DC.L      $AD560825,$795B1388,$7D6F4DFE,$E7D9F74E,$EC8919A1,$82F0B55F,$0B70FCD4,$C433D7C7
        DC.L      $0305C3B8,$9CCC826E,$9B0A5848,$B3A47130,$633D24ED,$3DDCE217,$B8376E76,$0139FDAC
        DC.L      $5CA23769,$6BBE5B59,$883BAEBB,$21D6E605,$53B623CD,$F5F1CB80,$4ACF04C2,$4C3A91B4
        DC.L      $DA45E998,$B15F7B24,$57A74CBC,$674E0B1D,$B0D18A3D,$E9D0677B,$382F9DC0,$34031701
        DC.L      $1A9B1B02,$E5DE7DA9,$33C4A173,$4D1B8B0F,$376E2F6F,$247E2EEE,$27F6CFA8,$2814E04D
        DC.L      $155AE77E,$2592483C,$17473143,$9923CD46,$DF1A06D9,$724F69E6,$B76B70FA,$B6A536FB
        DC.L      $F4EE0951,$EE357EEC,$874DB952,$52579C1F,$FEE40F32,$5D4B3009,$BC71EF8A,$FDAC884B
        DC.L      $4B9C50CC,$F72BB88E,$7B0B974C,$ABD3CC8C,$58C961C5,$2D734228,$5AFB05BF,$AA766227
        DC.L      $76E8BDF9,$C70E291E,$FB48189D,$CAF40A79,$0F298C9E,$9F1CF3D3,$658E7470,$C2CE3B26
        DC.L      $6D04D3DF,$8CC7808D,$92BD43C9,$A88CB490,$5B52840D,$32D8FF58,$D9B27FC8,$0ED22C15
        DC.L      $7A636F5A,$56999E18,$F050DBF2,$42675129,$A23C2A1A,$98669B19,$1E881540,$D3F589F3
        DC.L      $D164F55C,$13CAD545,$F3AAF0AB,$5FA1D0B6,$9AEC4908,$A5E53AA2,$E212A254,$9D6CF60E
        DC.L      $2E901E6B,$12796C36,$C8C283AD,$411D2163,$07D7E435,$4611DE74,$A6965A93,$E4342660
        DC.L      $26C3E57F,$F11095F5,$93A98F91,$BA2EB74A,$C365EE04,$5538A7E9,$1D75DD3E,$CC3153E4
        DC.L      $BB77E821,$91B70E44,$0691D65E,$DE165CA6,$A378C968,$CD1334D0,$CE006694,$710C283A
        DC.L      $E62DC87A,$1C1EF97D,$E0AB92AA,$B246792E,$4FB9FADE,$5174AC1C,$69682557,$E8985537
        DC.L      $45A66DA3,$961F4B99,$DC7F3CF8,$4902020C,$6E17FB7C,$C0FD8747,$CB8FEB6A,$8458CEB9
        DC.L      $64BCF196,$1021AAD6,$50C01FB3,$AEC5D175,$864C9A22,$7FE3851B,$3CB8AB33,$319A4EFD
        DC.L      $EBC66513,$E1E9E164,$48B13585,$8FDDA3E2,$36D41D07,$70E19F5D,$C1273F39,$836A98B1
        DC.L      $A1303371,$3A2C7881,$0A5D1686,$D5060150,$05C8B68F,$BEF8A6C1,$2A820311,$80BA4F10
        DC.L      $EA9F76CA,$EF80CA3B,$D47C4755,$BD07ED89,$FAC17A95,$399E2B56,$16DAD26C,$CF2A41A5
        DC.L      $6AADB1EB,$81DB5EF6,$6CE62D9B,$9EEF07FC,$666210BD,$94202049,$F95C3962,$19A0F4B0
        DC.L      $F2F963B2,$97EB7314,$43086466,$1FED0DCE,$F83EFEDC,$C6E7A431,$8ABF8E38,$22F345B5
        DC.L      $957B5DDD,$FC1593BA,$1101A9C3,$F622BE2A,$EDFE7CC4,$09EA3D9C,$FF24C4D7,$D6D56AF4
        ; Box 2: Hash512 does not use it
        DC.L      $487600CE,$425C8FFA,$BEC67996,$D0CC610C,$B2A1D01D,$ADAE8C7A,$0AB5D392,$020B2E45
        DC.L      $30325588,$8B630249,$927320E4,$2E98A92D,$B70817DF,$EB6858AA,$203186A6,$225D0823
        DC.L      $3F66BABE,$7E4853BF,$6E96684E,$E63BD63D,$D46EC4F8,$4B2E89A7,$0CA5AD9D,$F0C39E2E
        DC.L      $6D866DFB,$1927FE8A,$A4DB62D2,$F4C06E25,$8A1DB2F9,$AB7E0F9E,$FBCB5A79,$132B6A2A
        DC.L      $78344DA3,$08077B50,$A378DA3F,$B0E5A681,$94EF414F,$AF8894C2,$52374B69,$45173E46
        DC.L      $6AA66044,$2FBF64FC,$9185FFC3,$BC8C07E2,$DC11196F,$C2DE9B41,$76F006B9,$DB393172
        DC.L      $679750DB,$CA655204,$79B1AA01,$6B7F1DB1,$AA834C35,$9B121507,$6959335A,$B66FC3D5
        DC.L      $1F7D56ED,$F274F294,$5D491602,$77B2DBE8,$3E92EF61,$E0D5DDA0,$14EEC07F,$BB0C3B3E
        DC.L      $BF9A46B8,$EE513ACF,$C577F6BC,$D162DFD9,$0795B718,$EC1A3895,$68A81EB7,$7C3F3C47
        DC.L      $9D1FEC76,$C3B61132,$A733BDA9,$983AD434,$93D799BB,$9ED26670,$00FADC1C,$56BE4843
        DC.L      $094CA491,$6FF2B9C4,$A293C933,$2D4228EB,$1EF4BB77,$069BB65C,$A9A02CDA,$8F1691D4
        DC.L      $B44F0E5E,$8CE7A52B,$9F61E45F,$492DEE16,$D9D927C5,$DA711A09,$47A92AC0,$A5227215
        DC.L      $1B10011A,$FAEA5F7D,$54195DE0,$90CE638D,$C4F798EA,$81D62F38,$1D14D521,$AE231465
        DC.L      $38D3E126,$353EA748,$E1C875D3,$7BBBB4E7,$0FFBE50E,$EF289ABA,$BA997F7C,$50C2D887
        DC.L      $C95B909A,$6CB9FCF0,$DDE9D158,$62ED7156,$04550467,$EA3D807B,$E56AE7AD,$FF571C54
        DC.L      $E4C1D2B3,$152FA2FF,$2101A3F3,$7A26F9CC,$CFC91280,$2C67CBCA,$FC243224,$FE2A78D8
        DC.L      $B86937A8,$74A2F0A2,$99470D8B,$18E2C8C6,$F7607E0B,$F6ADBC85,$58C54E74,$CBF1C214
        DC.L      $0E8FB14A,$C0B84500,$C8A75462,$645FCF5D,$4AB48466,$D6A3E3FE,$95F57A20,$4C4DB0A1
        DC.L      $430DC782,$85A444BD,$885E7DE9,$AC3CAFEC,$634B0A39,$C1EC3903,$D58AE2AB,$4FF65B71
        DC.L      $B381952F,$175347F6,$E7523F97,$E9F97C89,$DF9413DD,$72B3692C,$9740CA84,$80D170F7
        DC.L      $0B4E3012,$A056B39C,$CC151BE1,$37E6CC60,$E29D6F52,$0DBC8D3C,$3C1B188E,$39CA23AE
        DC.L      $D705B831,$89DCEA36,$A8F37763,$4D4A51EF,$5E02FDF2,$5F09FAFD,$36AA356C,$719EE617
        DC.L      $5AE19F1E,$3DDF4973,$4EB0AC83,$7F3597F4,$318EA153,$32D0F8A5,$16469319,$FDAB74CD
        DC.L      $1CFE8340,$26891F59,$517A87EE,$668740DE,$44FDAE4C,$55FFC61B,$70F88E90,$A103ED29
        DC.L      $B18B9DE6,$B9AF26C8,$128459F1,$CD29BF27,$4138039B,$F5ACAB05,$404443CB,$F882A010
        DC.L      $7572736A,$46508811,$D270214D,$61E40B55,$23905ED6,$60210C22,$290A8568,$D8C75CC9
        DC.L      $B591346D,$591EB5E5,$10252DAF,$96EB65DC,$A61C3699,$83186728,$11417664,$DEDAD7AC
        DC.L      $337B9CB0,$87BA2B8F,$735AF375,$C66BE857,$E3DD296B,$3445C14B,$C70E3D7E,$24FCE03B
        DC.L      $86E8EB08,$25CFFB93,$CED48A9F,$D36DF5B4,$3AD810C1,$570F82D0,$8EE3D9C7,$BD6CCD8C
        DC.L      $2B20DE98,$E8134AE3,$288042B2,$2AB7C530,$1A549237,$F3438106,$0130BE6E,$F9004F5B
        DC.L      $5BBDF7D7,$03588B0D,$F12C05B5,$8DCDA842,$53360913,$9A64F178,$27066C51,$050457B6
        DC.L      $9CE0E91F,$5C759686,$659CCE0F,$827C240A,$3BC4253A,$ED8DF4D1,$7D7922A4,$849F6BF5
        ; Box 3: Hash512 does not use it
        DC.L      $3A13DB47,$0FA73FED,$F59774B2,$A82D2E39,$1B01C668,$BA41E59E,$696D3AEE,$973F5F48
        DC.L      $E1E9E028,$90237B57,$6467E6C7,$E080FBA8,$3C771A13,$BF9DF688,$2C3EB876,$E4EAC142
        DC.L      $D8240C0F,$31CEFD5C,$8BF376DA,$CDEC51AB,$4D4919C6,$C35F2904,$EDBFEB08,$DD7C0A6F
        DC.L      $74D33B98,$D7D5B0C0,$E30084FD,$B861A6D5,$3BCC8C91,$BBB717A6,$575C5D74,$F1DDF1A4
        DC.L      $4B3D5C64,$1508DDBB,$76ED5317,$52E0C463,$10144197,$EB5BA202,$4160B1F0,$BC946A7C
        DC.L      $AC4B70D8,$4AB4A424,$9B6AC0AC,$35DCD9A5,$AA302BC9,$D6EBFEEB,$065EEAB7,$55B99035
        DC.L      $683A010E,$421F10D0,$21C6A980,$C86378C1,$7DEEB734,$B1C8301F,$C52F2D2C,$862BFF7D
        DC.L      $A9629441,$A3D97F59,$1718BD01,$C6835582,$B0FE00FF,$190C9F73,$5BD756EC,$8847F2D4
        DC.L      $11C4DF51,$B288068C,$AE2E28B3,$56B63610,$5A123EBA,$6E0F8906,$03BC6649,$28093C14
        DC.L      $7E488685,$4338E49F,$FBE71358,$D571E30C,$081612F1,$820AC972,$9999228F,$A633DE9A
        DC.L      $C7D2464C,$845273BF,$7B3616DB,$1FAF02AA,$B99CA0B4,$D1D4F7D9,$E7A3D060,$651B50F2
        DC.L      $7272AA69,$B3DA9753,$EFE40D1E,$9443779D,$33FA8F1A,$47BA8EDD,$F7899965,$3F5557C2
        DC.L      $C99E3526,$44AAD554,$1E10F3D6,$EE9A0BB6,$8D799DD2,$B5ACCF7E,$9F215E05,$D0542A5F
        DC.L      $F37DD6FE,$66916C36,$045D1E4A,$9C1EEF1B,$37577120,$803CCB19,$96CD593A,$F968A7CE
        DC.L      $22CB60EA,$EC7B6803,$26A41855,$D2A5CA15,$F4042FA2,$1806CD87,$9EABBEB1,$584095FC
        DC.L      $2AB84071,$38EFF83F,$61A1C812,$142A61C5,$FFA80F8A,$45118A9C,$29657262,$FDE62786
        DC.L      $50F8A50A,$D94F7CA1,$CA02E8C4,$F06FE9F5,$5FE81C0B,$858A5277,$B4E34DA7,$E9CFE7CA
        DC.L      $8AFCCCFA,$8FE17E50,$A7BDB97A,$530BC7DE,$818C67E2,$A2D8442D,$36461D93,$91F6982A
        DC.L      $01933D2B,$2D51BF38,$EA87B678,$398B7909,$5C2C0366,$CBAE31FB,$6A19343D,$FC1A42DF
        DC.L      $7856AF37,$7FFFACCC,$635026D1,$5D84FA46,$E2590ECD,$62F2F423,$B6BBBC32,$9D8F4C96
        DC.L      $C464374E,$4E69838D,$5E9BBB94,$02C1435A,$BEE52190,$B7DE246C,$40FB6D99,$6FADD84B
        DC.L      $3495E143,$6CB31B07,$CE255B5E,$798E49C3,$321D8B8E,$3D53C3E7,$D303D3E4,$DC0D936A
        DC.L      $30F56FDC,$C0A24ED7,$499809B9,$2774B4B5,$A1E29EE6,$A007DCE0,$0E314AAD,$1D82E21C
        DC.L      $984E9B2F,$E87AAD25,$6D17EC2E,$AFF1116D,$C258CEA3,$2B45A161,$87FD45F9,$C1906944
        DC.L      $2EB1D275,$4CA0A392,$1CC2FC29,$6B8D1F6E,$4F4D7AC8,$DF5AF9E1,$093996F8,$DA9F87B0
        DC.L      $E6BE80E9,$73783340,$162665EF,$5428F545,$71CAB55D,$AD6B4B52,$F632B3E5,$D43BED3C
        DC.L      $92F9C2AE,$A57F6B1D,$0A056E84,$20F7634D,$7CC7B230,$05359A33,$89761522,$12D1644F
        DC.L      $CC27A883,$48B08D18,$131CD431,$1A4CD789,$0D705ABC,$25B23879,$E5F47D56,$246CBA27
        DC.L      $678182F7,$4644AB3B,$7A157595,$0729540D,$23A985D3,$5166C55B,$00854F6B,$0B86DABD
        DC.L      $75F00711,$F2DFD1B8,$BDC5EEF4,$8EB5929B,$0C9608AF,$DE7525CB,$FE3747E8,$ABDB587F
        DC.L      $9AD048F3,$F842043E,$8C732070,$2F2291A9,$CFD60516,$FA34818B,$772014A0,$3E6E3200
        DC.L      $83A662E3,$707E9C81,$600E2C7B,$A44A88BE,$59C3F0F6,$95C92321,$939239CF,$DBC0AE67
        ; Box 4: Hash512 does not use it
        DC.L      $7F19B458,$E0C3EBFB,$6D3705F2,$2F95D838,$5E6E1A99,$A1555BA3,$35ED5DB1,$E8B890EC
        DC.L      $3E2E0767,$1606476F,$848FE1AA,$8D0EA0C7,$F8298704,$FAE6BCBD,$97E159D8,$82EFB64C
        DC.L      $B0D076AF,$20724D94,$6B272980,$6F168F44,$24D63BD5,$6A3CA1A4,$3F4C8917,$B2A13556
        DC.L      $EF26CAC8,$EC02845F,$E6FEE650,$4E77387C,$142F85FC,$B16F3DC4,$54FCC6D6,$78B0A702
        DC.L      $4548D6F5,$0A694BAD,$2BA21BE4,$680AE09B,$1E3AB1F8,$6E366CE6,$9F8D324F,$9B5E8C89
        DC.L      $395C06F0,$BB53DA09,$E763D196,$DA6A0AF1,$0870E477,$CB405E22,$EB44B890,$D13E7442
        DC.L      $03656BD0,$C23B1E23,$D9DD8BDB,$43750EB7,$0B7340EE,$ACA44A07,$1DE2A6CA,$2AEC4E0E
        DC.L      $A52B4927,$615A7A72,$CD6201CF,$CEFFB3A8,$8EC7E735,$918E4254,$EE9F128C,$882008EA
        DC.L      $E21FF474,$0DE5BEF6,$8FC4ABD7,$A7DB5830,$87C60D18,$7E9B0B4A,$B3AF3775,$8BD3730F
        DC.L      $D6B37088,$9A7B9655,$F2A830C1,$86964161,$D7ADFD3C,$23355C73,$94C1C25B,$1ABA5ADA
        DC.L      $D0F17D06,$9CF88081,$2E077586,$A91B036C,$119E7119,$80B90945,$C3D2B09D,$B5A0DD66
        DC.L      $E1C9FC1B,$3094A484,$2688EA8E,$92A763C0,$A62CF637,$2D5697EB,$5C66025E,$17F4672C
        DC.L      $25BBED11,$369152E8,$CC4E3FD4,$DDDED33D,$B4C0C34E,$44906D93,$50CF2DD2,$311C7EA6
        DC.L      $6728EE1E,$60E957CC,$37B4A346,$ED09D53F,$4014B9AC,$AE41D047,$63112CBC,$F146B700
        DC.L      $66F29B2B,$6C85AE6E,$AB0478ED,$526B3EA0,$7B7CC0FE,$004FB260,$FECEBD34,$F959FBB8
        DC.L      $B947101F,$8CC239BA,$BA74158F,$F31E6936,$DCF53152,$E9DAC810,$F023D4CB,$3D30DBCD
        DC.L      $997E4FFA,$B8C5F382,$BF08E9EF,$E40B942F,$74BCDC97,$FF9979CE,$3CEBF179,$29A56068
        DC.L      $A2E46812,$2C5B2EBE,$FC867239,$1952AD71,$90B71C6D,$C6CDAC03,$C539BFA2,$F66020A5
        DC.L      $C84A647B,$69DC1691,$5951191D,$D4386670,$8576AF41,$E34D88A9,$72E7A87E,$D33192C6
        DC.L      $286C560D,$5D811F51,$0542FE85,$C0B62321,$38A3817F,$5B0F279C,$898C62B4,$A3176F2E
        DC.L      $34AA9595,$E51DD29A,$21D5B5F4,$F5F324F7,$4880C4B2,$9D57A54B,$B600D7D3,$DFF6E29E
        DC.L      $1F9336F3,$AD7AD9B0,$753F340B,$A07F3CE9,$554B8313,$C7B12A3E,$81F7E332,$0F124429
        DC.L      $7D250CB3,$96670F8A,$766133A1,$8AAB9D8B,$CA8AF06B,$DB13CCFF,$AF97E8DE,$41101DF9
        DC.L      $4B019125,$71DFF81A,$182DDE87,$4245F7DF,$DEEE7F31,$4FBDFA16,$019A5020,$9354464D
        DC.L      $151854E3,$FB649A62,$1CB22805,$BE848A83,$3B49CD76,$770DAA92,$732ABB24,$FDD19E98
        DC.L      $D2E80043,$4789A92D,$58587BC9,$490C3A78,$7C9D453A,$7998BA57,$A4B56A7D,$95E39FB9
        DC.L      $27AEC7D9,$98874CDC,$53AC7C59,$6405438D,$C4242149,$126D2226,$1B71CBC2,$338B86B6
        DC.L      $C992F9FD,$4CFBF564,$BC9C8D5A,$627D5FBB,$D53D2B14,$5F6898B5,$2221250A,$F4D965E1
        DC.L      $3AE048E0,$C1BF6E9F,$02A99C2A,$4DF9827A,$0CF014E7,$13D7180C,$57322F63,$4650FFAB
        DC.L      $0EFDC5E2,$061A13D1,$07FA55DD,$F7CCC1AE,$7A03EC48,$70781128,$CFCA9340,$BD345153
        DC.L      $9E838EBF,$6522613B,$565F5333,$1015CEC5,$4A79EFC3,$5AA6A25D,$09822615,$D8D87765
        DC.L      $B75D9908,$A8EADF5C,$51331769,$EACBCFA7,$04BEF26A,$32C80401,$AAD4C9E5,$8343E51C
        ; Box 5: Hash512 does not use it
        DC.L      $B98FD895,$BD668A92,$B89ABB2E,$FA0A5642,$DE5B9B33,$1E376359,$F33AFD57,$A71EB7F9
        DC.L      $91AA4213,$E7CE2415,$D0A3670D,$CB80A1AE,$C43C6E9A,$34527F29,$9A9FDA8A,$1B88A685
        DC.L      $0CF9E49D,$E26D6AA6,$1F4E4CEB,$A0903CC1,$7CCC43E7,$46200708,$76082BB6,$DAF51132
        DC.L      $7E26B08E,$21B5EE04,$3967D13E,$9DD846DC,$3717ACD9,$8A937A2C,$841F9452,$4B35146D
        DC.L      $5EF1EB70,$3B6B8490,$78A1BDBC,$1DAE9AB8,$075EA424,$2A423DFC,$7003B181,$9694D7B1
        DC.L      $949BF531,$E64D2745,$B591C6C2,$0989C23B,$25ADB2DE,$FD1CA88B,$CF50374D,$D8166830
        DC.L      $52841F00,$3EB199DA,$FC8C1E26,$AD7AAFBA,$F938CCA7,$2912D5C0,$11253A79,$28F393ED
        DC.L      $267B10F8,$F406012A,$EA0F60F5,$43A83F20,$0232821D,$83EA9893,$352A890C,$E8DA5734
        DC.L      $7A295DE6,$44EE6C0F,$7D63F1F1,$5A4C3E62,$CE925036,$81F7CF09,$54DE17D4,$4DFD0D63
        DC.L      $03FB2022,$73C19676,$8E414782,$3D5A8C53,$E3CD09A1,$042E2EFD,$19570EB0,$C3E4FBEE
        DC.L      $AB148384,$B2BC1205,$4E5C778F,$5B97DFF2,$E4779DFB,$FB59A255,$0F769E69,$41624950
        DC.L      $F810E1D3,$851519D7,$2F54B97E,$93E7855E,$599DAD4C,$2D58F07F,$D1CA26A0,$0D2BC9EF
        DC.L      $458E36A5,$68409CB3,$6F7EE7A2,$F6CFB3A8,$0EDFF3A4,$2CC372CE,$9F69DB49,$63A0E87D
        DC.L      $7B5DB888,$C5477171,$36055F60,$A6E51516,$3171FF98,$12F44DC8,$CAD7751F,$DFACB6CD
        DC.L      $7F310AB7,$D56C38E3,$66D041C5,$6A180BF0,$0833FAEA,$47EF1A6F,$16002174,$A8E15C77
        DC.L      $F52F30CA,$D621E99F,$E13F51B9,$8BF67DF7,$487D9510,$4298ECBD,$01DDA7FF,$BA3E083C
        DC.L      $DD3D32D8,$E5B6D61A,$1CDCD2E4,$50D2D975,$53FFAAF6,$AF687BB4,$6595293A,$5160C7DD
        DC.L      $5DF286AB,$D2A297C9,$13D5BAE1,$156F7007,$0A1B28BB,$88B04F9C,$DC274AE9,$234964E8
        DC.L      $40A92D17,$6C9CB561,$5CE68106,$0BFE4037,$BFB78B4B,$67CBDE41,$B0012519,$C17804D1
        DC.L      $EB451C97,$69B2FC28,$33E8556A,$CD099265,$9579C49B,$E9C48ECB,$BB4A9F8D,$B16EEA73
        DC.L      $D773F958,$6011D33F,$9E87A354,$182CB486,$98225296,$A46AE5FA,$3C618D5F,$BC815340
        DC.L      $3AD4BF66,$EC707EE0,$62347C1B,$566406C7,$C0AB5A51,$1A1ADC18,$AEC945A9,$10D1915B
        DC.L      $6D23CB0E,$A5FCCEB5,$FFBE4899,$FEBBDD1C,$B60E61EC,$279E447B,$570BA0BF,$77078778
        DC.L      $6BC01638,$4C4B1802,$F0A48087,$8C3BE60A,$D3E25467,$55741D0B,$714FC59E,$4A0CE2AF
        DC.L      $9B8D35DF,$49D33143,$38BD7603,$6EEDF794,$24485823,$89D9884F,$20F0628C,$82F8ABAA
        DC.L      $DB28D056,$EF191BE2,$EDC82F4E,$F2EB2AD5,$9CD60C39,$AA55595C,$BE86BE12,$A9BFF272
        DC.L      $E0A5FE5A,$5F824B46,$C256C114,$F753786C,$3013D4FE,$79A7652B,$327FF64A,$C7C5E07A
        DC.L      $99C64E68,$2265A92D,$2E7C6BC3,$61E90247,$97E08FCC,$80C774D6,$B436A5F3,$8FC239A3
        DC.L      $AC46F825,$06DB79C4,$758305D0,$F1A6E37C,$B799BCB2,$D4305E6E,$90B83B11,$C60266DB
        DC.L      $92AFCA91,$648AC06B,$CC516948,$A14323F4,$58447321,$3F0D5B64,$7204CD83,$D9721389
        DC.L      $C9B42CCF,$A375EF80,$A2EC6D35,$17BAC32F,$87E303E5,$148534BE,$00B9AE27,$4F1D903D
        DC.L      $EE39F45D,$052DEDD2,$745F6F44,$86FAC801,$8DB322AC,$B3240FC6,$2B9633AD,$C88B001E
        ; Box 6: Hash512 does not use it
        DC.L      $D93B928F,$15FCCA5F,$1FEEC53E,$780A03EB,$C2EA8AD0,$5465EE0D,$483FEDAA,$9DAF59F1
        DC.L      $B877B015,$595C8F9B,$7CB671DB,$EB800ECB,$0421C47A,$02B97B8C,$BAB4D553,$ADC745BA
        DC.L      $7DDAF8B1,$D5CFB16C,$5338AF82,$D0478D81,$8D9B344D,$44074BC5,$4CC51188,$000F6DA7
        DC.L      $BBE44DD7,$9C4BD055,$B062B296,$5D416BAC,$9334EBBF,$8A9FA94F,$D6255C6A,$7BF588E4
        DC.L      $A64E533C,$B958FAF6,$56D51E9D,$5275E669,$87E6A8A2,$5CC01061,$BFF22B60,$C811BAC4
        DC.L      $AC1A6832,$A1B3D459,$E9C2138E,$1B18EC64,$C6FD1422,$DA989842,$FD303658,$F7DD9FA0
        DC.L      $C3932695,$9F81ABAE,$603962C0,$64166949,$A0370B18,$4FF438D2,$996D1F00,$3D64DB4C
        DC.L      $1E675AD6,$CFD01D47,$901E3F57,$C9A541E9,$92088213,$756FFF3A,$21510AB8,$8357A4B9
        DC.L      $17F3DE8B,$34712730,$DEBCE78A,$BE2D5E20,$CEF7C039,$97FBF79F,$0BF96197,$86824768
        DC.L      $AEF8350B,$2988E1EF,$43F02D34,$4B3E8E78,$D74A676D,$7F76F0BE,$2FD31CFD,$7073D97C
        DC.L      $011F000F,$6E9AB3C6,$B66B7A09,$4D1D17AF,$57BF312D,$72A277FF,$4229568D,$5F50EA26
        DC.L      $1CB0E854,$EA95E9BB,$2DEFE340,$207BB41B,$25CAFC2E,$14C4B602,$F17906BD,$3B52A135
        DC.L      $0A89A094,$ECB77523,$F6C8A648,$6F708BB4,$3CFE1AE1,$05361680,$58D23767,$396A7373
        DC.L      $504515CF,$802A40A4,$45409CD8,$18E7707D,$6BBBD2E0,$D290095E,$B3B22117,$66CD843F
        DC.L      $89047FB0,$A98F3E71,$FAA1D1DE,$0D26B96E,$5159CC04,$F0C3CEFA,$3F0E6F14,$FC9404C1
        DC.L      $F20395E7,$11AB97ED,$76C1CD19,$2620199E,$302B0711,$36FFFBCE,$CB7D3212,$8878A2AB
        DC.L      $AB24579C,$388D12DF,$DDD89601,$63C6AC90,$22E1BE05,$3EAA054A,$9E5483A1,$1AD10CD5
        DC.L      $6A1948B5,$4A9E6C52,$B1A9C843,$943120AD,$19DBE5FB,$AAA7661D,$F40624B2,$F5AE9056
        DC.L      $CA1C65CA,$035B7D46,$A72239E8,$072E3C29,$4E842F75,$BCACA303,$162C9A4B,$BDF644F3
        DC.L      $6C35DC86,$2E92F536,$EF4F2537,$06E86EF9,$8F68A5E5,$D35A426B,$5BF15B50,$E33DBD31
        DC.L      $C71BAAB7,$77E5D76F,$98CB4A91,$27EC28F0,$9A17D3A6,$68A3870E,$3515FD77,$914D3AC3
        DC.L      $339DE425,$84FABCEC,$F9995F10,$0EA83D27,$FBB1897E,$DB28552A,$C561C3E3,$E710C993
        DC.L      $326EDF51,$1043D8D1,$239C0DA8,$2B55BB08,$2C0CDD5C,$28913B5D,$553C0F45,$C14464CC
        DC.L      $40AD79A9,$4101937F,$3A975D87,$0C63C144,$82EBB5C9,$738785F2,$D4695466,$C0A6C6A5
        DC.L      $B77A5838,$7AD92ADA,$B4134641,$69857862,$E88B8CF7,$71BD7C33,$5E0D9EBC,$ED668192
        DC.L      $318C02FE,$A8A46306,$CD0B8070,$08B84FF5,$4912EFEA,$0F324C21,$5A235299,$C474FEF8
        DC.L      $6DD71B2B,$E5CE081F,$DC46B72C,$E086F1DC,$7E4C915A,$13DC5072,$8133F376,$A3D6F4D4
        DC.L      $95DE6A1A,$E1429DE2,$A427F283,$79E2863D,$8BD4E007,$CC7FB824,$F3CC519A,$E6DFF984
        DC.L      $B5962274,$B27E721C,$3709491E,$24B5C7B3,$9614AE98,$6256DACD,$A5BAC2C2,$F853BFD9
        DC.L      $FF602CDD,$D800F665,$47EDCF28,$9B6C4363,$8502CB79,$E248A7C7,$EE057EE6,$655D23F4
        DC.L      $1DBED63B,$FE8329B6,$8C7C990C,$AF499BFC,$DF72742F,$123A30A3,$D12F76EE,$E48EAD16
        DC.L      $46A0E20A,$618A945B,$09E3604E,$A2C92ED3,$745F4E7B,$675E3385,$8EE918C8,$2AE00189
        ; Box 7: Hash512 does not use it
        DC.L      $E43BC2FC,$1229ED8E,$4F743AF7,$A1D90A44,$D51F3652,$6C2B5151,$48456E63,$608E1EE6
        DC.L      $CB68533F,$0DF3FFB6,$9806480E,$D4FC0B8A,$6744FD20,$05A41439,$AF81F716,$6142D23B
        DC.L      $86BEAB77,$24804C36,$347931F4,$F94F39E9,$AD0FC8D4,$EC12FABD,$D80D62FF,$78701FFD
        DC.L      $6676D69A,$9E8D43A3,$13579784,$2F954559,$58AF1273,$1499DD05,$1AFAE57C,$0F7FA44D
        DC.L      $09CCA09E,$30A09955,$51FFF0DC,$BE94927D,$183111BB,$4E260EDA,$97D78392,$32522899
        DC.L      $F47C3BCD,$FFE7B89F,$E8AB9B7E,$6F8A4BCF,$2BE5CDA0,$D1B1F9A9,$7A16C13E,$B269DC5B
        DC.L      $B072D90A,$C6A5F5E5,$DBB9A2F1,$7F25698C,$82B26702,$72EA8FD3,$B6DF3C33,$BF202C2E
        DC.L      $E5515296,$F50081D7,$8F3C9E62,$C4871CEB,$B1BB1372,$46C87A23,$EB14B204,$876F9D74
        DC.L      $420808AD,$8D4DFCF2,$93F122C0,$555BE932,$5BB06B4E,$4190ACC9,$A922754A,$10361AB2
        DC.L      $CEED636E,$7418C40C,$BBDE01FE,$11AA09F5,$52070491,$73B6666A,$62CB8690,$361920D9
        DC.L      $164CA1A1,$FD6CEA08,$1D3D823C,$3EC96AAB,$4A1B7380,$6A1A0F67,$A05DE7FB,$83E876E7
        DC.L      $759B5C8F,$3728062A,$7ED64630,$20B416CC,$40D3B6C4,$0BBCE834,$C7B82454,$351C9C4F
        DC.L      $08A1F409,$FC7B93D0,$31408882,$B59FBAAA,$F6750349,$5CD85BEF,$D2AD960F,$394BB9E0
        DC.L      $5D9E5693,$BDBACFDB,$765AF321,$EAEEF6B4,$AC98A831,$2562218D,$5FC6405D,$E7FDEBD8
        DC.L      $F2B777C5,$57B52713,$5666C09C,$0C2F41B3,$3DE115E8,$1CCD6C41,$68678D1E,$5458F271
        DC.L      $8A39E440,$BA7AAF24,$DE1E711F,$69EB4406,$2A96336C,$9954385E,$AAE226BA,$92382E60
        DC.L      $91E957B0,$8E888CF9,$17837218,$1E853F12,$44D5BFC3,$FAA85961,$E35E78D5,$C92E3410
        DC.L      $9A6A5DA2,$C88B4F86,$6EBDAD1A,$00054975,$94F0A5BC,$23DB6F07,$27498498,$7013A64C
        DC.L      $ED5FE3AE,$282CCC83,$77F47B88,$E6CF29DE,$DDE6D146,$C33EAA2C,$F0350DC7,$D6332AD2
        DC.L      $E0532343,$64022BF3,$0327DB94,$636D05EC,$2D8461ED,$066EFEB5,$3F1760D1,$AEC7B501
        DC.L      $F8591797,$3BA75E03,$C06B1D26,$659C425F,$38A9192B,$4BF7BB22,$882D6427,$F724D7BE
        DC.L      $DC0B65AC,$A83790E2,$CF5C473A,$D9099117,$15D05AC8,$B365D5D6,$C201CEB7,$45C3DF58
        DC.L      $95C48BE1,$2C862D0B,$A256559D,$964AD376,$9D9DE689,$498C32A8,$AB73B368,$02FEE0A5
        DC.L      $7BC110E3,$4382A748,$590E4DAF,$A70A30EE,$47AE94C1,$33557D53,$FE1D35FA,$1F9A50BF
        DC.L      $7DF8E128,$6B30CB5A,$9B0318CB,$F3A26D81,$53217450,$073A9F19,$85604A38,$F1F67CA6
        DC.L      $9F4EAE56,$7CEFEC79,$0115EE70,$FBCA25B9,$D732E225,$4D47C6CA,$0EE40747,$2E502FEA
        DC.L      $B4777FF6,$0AFBD064,$5E973E1C,$04717E15,$CDDAD8A7,$A4DD5469,$DF61C314,$84C5C766
        DC.L      $22AC683D,$80239A6B,$71D102F8,$DA7E9587,$4C89C9DF,$B70C0085,$CAB3D411,$19A63D57
        DC.L      $9CEC807B,$3CDCDADD,$8CE08A35,$D093A98B,$5A784E45,$E13F87B8,$C548F829,$817DBD6F
        DC.L      $BCBF707F,$790479E4,$3A11B437,$89CE376D,$CC10894B,$21F5A365,$C192BC78,$A3A30C9B
        DC.L      $B9C0B12D,$E92AF100,$A534581D,$A6F9FBCE,$8B41CA1B,$50D41BC2,$EFE38E5C,$29C25F0D
        DC.L      $B864EFC6,$9063B77A,$6D4398B1,$EE91DE95,$1B46B0A4,$D3D2C52F,$26F2BEF0,$E28F8542
