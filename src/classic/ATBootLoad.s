; ATBootLoad.s
; Control calls of .ATBOOT, and the start of the LAP Manager (OS/NetBoot/ATBoot.c, NetBootlmgr.a)
; $0218A2-$021DF0
;
; This module has 2 parts of the driver .ATBOOT, and the header is in ATBoot.s. The first
; part is the C code for the Control calls. The second part is assembler code from a later version
; of AppleTalk. The Open routine of the driver calls it if there is a resource 'lmgr'.
;
; THE IMAGE. DOATCONTROL gets the calls from .netBOOT (NetBoot.s). Code 1 loads the image:
;
;     1. get_image finds the server and loads the image into the system heap.
;     2. generate_hash makes the hash value of the image without its last 64 bytes.
;     3. compare_signature compares the first 8 bytes of the value.
;     4. The routine calls the image at its first byte, with the command 1.
;     5. DOATCONTROL copies the boot blocks from the reply of the server.
;
; For the codes 2 and 3 the image gets a call with the command 2 or 3. It has the code for the
; system volume. The ROM has only the code that loads the image.
;
; THE HASH VALUE. The parameter RAM can have the value that the image must have. If it has the text
; 'PWD ' two times, the last 16 bytes of the image are the value. This test finds an error in the
; image, but not a different image. PWD are the initials of Patrick Dyson.
;
; VARIABLES. The at names are fields of the .ATBOOT variables, a block of $272 bytes. The bv names
; are fields of the copy of the parameter RAM, at the address in atPRAM.
;
; THE LAP MANAGER. DoOpenLap is for a subsequent version of AppleTalk, which has a resource 'lmgr'.
; The parameter RAM has the ID of a resource 'atlk', and this resource has the code for the network.
; This ROM has no 'lmgr' and no 'atlk', and its .MPP has no LAP Manager. Thus .ATBOOT does not call
; DoOpenLap, and uses LocalTalk.
;
; STRANGE. compare_signature has 7 instructions with no use. They write the new value into the copy
; of the parameter RAM.
;
; FAULTS. lapLoadDriver has a fault if a driver is not there. get_the_image can lose the memory
; of an image, and DOATCONTROL copies more bytes than the server gives.

;---------------------------------------------------------------------------------------------------
; compare_signature                                                                         $0218A2
;
; Compares the hash value of the image with a stored value. Only the first 8 of the 16 bytes count.
; The stored value in the parameter RAM can be 'PWD PWD ', which means that no value is known. Then
; the image must contain its own hash value, in its last 16 bytes. A second call of the routine
; compares these. If these are also 'PWD PWD ', the result is an error.
;
; In:    4(SP).L    address of the hash value of the image
;        8(SP).L    address of the stored value
;        $C(SP).L   address of the image, or 0 in the call from this routine
;        $10(SP).L  size of the image
; Out:   D0.W       0, or atBadHash (-5)
; Uses:  D0-D2, A0, A1
; Name:  Apple, ATBoot.c:78
; Apple: OS/NetBoot/ATBoot.c:78-119
;---------------------------------------------------------------------------------------------------
compare_signature:
        LINK.W    A6,#0
        MOVEM.L   D6-D7/A3-A4,-(SP)
        MOVE.L    atImageSize(A6),D6
        MOVEA.L   atGenSig(A6),A4               ; A4 = value of the image
        MOVEA.L   atStoredSig(A6),A3            ; A3 = the stored value
        ; Is the stored value 'PWD PWD '?
        CLR.W     D7
        BRA.S     compare_signature.testAny
compare_signature.nextAny:
        ADDQ.W    #1,D7
compare_signature.testAny:
        CMPI.W    #2,D7                         ; 2 longs
        BGE.S     compare_signature.anyDone
        EXT.L     D7
        MOVE.L    D7,D0
        ASL.L     #2,D0
        ADD.L     A3,D0
        MOVEA.L   D0,A0
        CMPI.L    #atAnyHash,(A0)
        BEQ.S     compare_signature.nextAny
compare_signature.anyDone:
        CMPI.W    #2,D7
        BLT.S     compare_signature.compare     ; no: compare it
        TST.L     atImagePtr(A6)
        BEQ.S     compare_signature.bad1        ; the value in the image is 'PWD PWD ' too
        ; Compare with the last 16 bytes of the image. The 0 for the image stops a second such call.
        MOVE.L    D6,-(SP)
        MOVEQ     #0,D0
        MOVE.L    D0,-(SP)
        MOVE.L    D6,D1
        ADD.L     atImagePtr(A6),D1
        MOVEQ     #$10,D2
        SUB.L     D2,D1
        MOVE.L    D1,-(SP)
        MOVE.L    A4,-(SP)
        JSR       compare_signature(PC)
        LEA       $10(SP),SP
        BRA.S     compare_signature.exit
compare_signature.bad1:
        MOVEQ     #atBadHash,D0
        BRA.S     compare_signature.exit
        ; These lines have no use: all branches above go to .exit. In Apple's source, they write the
        ; new value into the copy of the parameter RAM. The ROM thus does not keep the value. With
        ; 'PWD PWD ', each start compares the image only with the value that is in the image.
compare_signature.store:
        MOVE.L    A4,-(SP)
        MOVE.L    A3,-(SP)
        MOVEQ     #8,D0
        MOVE.L    D0,-(SP)                      ; 8 bytes
        JSR       glBlockMove(PC)
        MOVEQ     #0,D0
        BRA.S     compare_signature.exit
compare_signature.compare:
        CLR.W     D7
        BRA.S     compare_signature.testLong
compare_signature.nextLong:
        ADDQ.W    #1,D7
compare_signature.testLong:
        CMPI.W    #2,D7
        BGE.S     compare_signature.compared
        EXT.L     D7
        MOVE.L    D7,D0
        ASL.L     #2,D0
        ADD.L     A3,D0
        MOVEA.L   D0,A0
        EXT.L     D7
        MOVE.L    D7,D0
        ASL.L     #2,D0
        ADD.L     A4,D0
        MOVEA.L   D0,A1
        MOVE.L    (A0),D0
        CMP.L     (A1),D0
        BEQ.S     compare_signature.nextLong
compare_signature.compared:
        CMPI.W    #2,D7
        BLT.S     compare_signature.bad2        ; a long is different
        MOVEQ     #0,D0
        BRA.S     compare_signature.exit
compare_signature.bad2:
        MOVEQ     #atBadHash,D0
compare_signature.exit:
        MOVEM.L   -$10(A6),D6-D7/A3-A4
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; copy_userName                                                                             $02194E
;
; Makes a Pascal string from the C string with the name of the user. The name has a maximum of 31
; characters.
;
; In:    4(SP).L  address of the C string
;        8(SP).L  address of the Pascal string
; Out:   the string
; Uses:  D0, D1, A0, A1
; Name:  Apple, ATBoot.c:121
; Apple: OS/NetBoot/ATBoot.c:121-131
;---------------------------------------------------------------------------------------------------
copy_userName:
        LINK.W    A6,#0
        MOVEM.L   D7/A3-A4,-(SP)
        MOVEA.L   8(A6),A4
        CLR.B     D7                            ; D7 = length
        MOVEA.L   A4,A3                         ; A3 = the start of the name
copy_userName.count:
        TST.B     (A4)+
        BEQ.S     copy_userName.counted
        MOVE.B    D7,D0
        ADDQ.B    #1,D7
        CMPI.B    #$1F,D0                       ; stop after 32 characters. The length becomes 31 below
        BLT.S     copy_userName.count
copy_userName.counted:
        CMPI.B    #$1F,D7
        BLT.S     copy_userName.lengthOK
        MOVEQ     #$1F,D7
copy_userName.lengthOK:
        MOVE.L    A3,-(SP)
        MOVE.L    $C(A6),D0                     ; the characters start after the length byte
        ADDQ.L    #1,D0
        MOVE.L    D0,-(SP)
        EXT.W     D7
        EXT.L     D7
        MOVE.L    D7,-(SP)
        JSR       glBlockMove(PC)
        MOVEA.L   $C(A6),A0
        MOVE.B    D7,(A0)                       ; the length byte
        MOVEM.L   -$C(A6),D7/A3-A4
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; get_the_image                                                                             $021998
;
; Gets the image from a server, makes sure that it is the correct image, and starts it. The image is
; code. get_image finds a server and loads the image into the system heap. generate_hash makes the
; hash value of all bytes except the last 64, and compare_signature compares it. The image then gets
; a call with the command 1 (getBootBlocks). The hash function needs 32 KB in the current heap for
; the rotated S-boxes, and the routine releases them. If the server gives a size of less
; than 128 bytes, generate_hash goes through 4 GB of addresses before it ends. For less than 64
; bytes it is 256 MB. A second read of the boot blocks loads a new image, and the routine does not
; release the first one.
;
; In:    4(SP).L  address of the .ATBOOT variables
; Out:   D0.W     0, the error of get_image, of the Memory Manager or of the image, atBadHash (-5)
;                 or atNoImage (-6)
;        atImage, atHash, atServerAddr, atUserReply
; Uses:  D0-D2, D4, A0, A1, and what the code of the image changes. After an error of .MPP also A5
; Name:  Apple, ATBoot.c:159
; Apple: OS/NetBoot/ATBoot.c:159-224
;---------------------------------------------------------------------------------------------------
get_the_image:
        LINK.W    A6,#-$36
        MOVEM.L   D7/A3,-(SP)
        MOVEA.L   8(A6),A3                      ; A3 = the .ATBOOT variables
        MOVEA.L   atPRAM(A3),A0
        MOVE.B    (A0),D0                       ; bvOSType
        EXT.W     D0
        MOVE.W    D0,atReqMachine(A6)
        PEA       atReqName(A6)
        MOVEA.L   atPRAM(A3),A0
        PEA       bvUserName(A0)
        JSR       copy_userName(PC)
        ; A time of 0 seconds means 2 seconds.
        MOVEA.L   atPRAM(A3),A0
        TST.B     bvTimeout(A0)
        ADDQ.L    #8,SP
        BNE.S     get_the_image.timeOK
        MOVEA.L   atPRAM(A3),A0
        MOVE.B    #2,bvTimeout(A0)
        ; Find a server and load the image. The arguments, from the last to the first: the reply,
        ; the address of the server, the image, bvNbpVars, the request, the server number and the
        ; time.
get_the_image.timeOK:
        PEA       atUserReply(A3)
        PEA       atServerAddr(A3)
        PEA       atImage(A3)
        MOVEA.L   atPRAM(A3),A0
        MOVEQ     #0,D0
        MOVE.B    bvNbpVars(A0),D0
        MOVE.L    D0,-(SP)
        PEA       atRequest(A6)
        MOVEA.L   atPRAM(A3),A0
        MOVE.W    bvServerNum(A0),D0
        EXT.L     D0
        MOVE.L    D0,-(SP)
        MOVEA.L   atPRAM(A3),A0
        MOVEQ     #0,D0
        MOVE.B    bvTimeout(A0),D0
        MULS.W    #60,D0                        ; seconds to ticks
        EXT.L     D0
        MOVE.L    D0,-(SP)
        JSR       get_image(PC)
        MOVE.W    D0,D7
        LEA       $1C(SP),SP
        BNE.W     get_the_image.end             ; an error. After atTimedOut, the image that is not complete stays in memory
        ; Make the hash value of the image without its last 64 bytes. They have the hash value of
        ; the image itself.
        MOVEQ     #0,D0
        MOVE.L    D0,atBoxes(A6)                ; generate_hash makes the boxes
        SUBQ.L    #4,SP
        MOVE.L    atImage(A3),-(SP)
        JSR       glGetPtrSize(PC)
        MOVE.L    (SP)+,D0
        MOVEQ     #64,D1
        SUB.L     D1,D0
        MOVE.L    D0,-(SP)
        PEA       atHash(A3)
        MOVE.L    atImage(A3),-(SP)
        PEA       atBoxes(A6)
        JSR       GetsBoxBase(PC)
        MOVE.L    D0,-(SP)
        JSR       generate_hash(PC)
        MOVE.W    D0,D7
        LEA       $14(SP),SP
        BEQ.S     get_the_image.hashDone
        MOVE.W    D7,D0
        BRA.S     get_the_image.exit            ; no memory for the boxes. The image stays in memory
get_the_image.hashDone:
        MOVE.L    atBoxes(A6),-(SP)
        JSR       glDisposPtr(PC)
        ; Compare the hash value with the value from the parameter RAM.
        SUBQ.L    #4,SP
        MOVE.L    atImage(A3),-(SP)
        JSR       glGetPtrSize(PC)
        MOVE.L    atImage(A3),-(SP)
        MOVEA.L   atPRAM(A3),A0
        PEA       bvSignature(A0)
        PEA       atHash(A3)
        JSR       compare_signature(PC)
        MOVE.W    D0,D7
        LEA       $10(SP),SP
        BEQ.S     get_the_image.imageOK
        MOVE.L    atImage(A3),-(SP)             ; not the correct image: release it
        JSR       glDisposPtr(PC)
        MOVEQ     #0,D0
        MOVE.L    D0,atImage(A3)
        MOVE.W    D7,D0
        BRA.S     get_the_image.exit
        ; Start the image at its first byte. The arguments: a command, the variables, 2 results.
get_the_image.imageOK:
        TST.L     atImage(A3)
        BEQ.S     get_the_image.noImage
        PEA       atVal2(A6)
        PEA       atVal1(A6)
        MOVE.L    A3,-(SP)
        MOVEQ     #1,D0                         ; command: get the boot blocks
        MOVE.L    D0,-(SP)
        MOVEA.L   atImage(A3),A0
        JSR       (A0)
        MOVE.W    D0,D7
        LEA       $10(SP),SP
        BRA.S     get_the_image.result
get_the_image.noImage:
        MOVEQ     #atNoImage,D7
get_the_image.result:
        TST.W     D7
        BEQ.S     get_the_image.end
        MOVE.W    D7,D0
        BRA.S     get_the_image.exit
get_the_image.end:
        MOVE.W    D7,D0
get_the_image.exit:
        MOVEM.L   -$3E(A6),D7/A3
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; DOATCONTROL                                                                               $021AD0
;
; The Control calls of the driver .ATBOOT. Code 1 loads the image from a server. Codes 2 and 3 go to
; the code of the image, which mounts the system volume. The routine also counts the errors, if the
; server number is not 0 and bvNoGuest is 0. After 6 errors it clears the server number and the name
; of the user, and writes 'PWD PWD ' for the hash value. The next search then has no server number
; and no user name. The parameter RAM does not change, only the copy in memory. Code 1 copies
; ioReqCount bytes to ioBuffer. The reply has only the first 428 of them.
;
;     csCode  name in Apple's source  work
;     1       getBootBlocks           load and start the image, copy the boot blocks to ioBuffer
;     2       getSysVol               the image gets the system volume
;     3       mountSysVol             the image mounts it, and gives the VCB and the drive queue
;                                     element
;     4       goodBye                 paramErr
;     5       getDriverGlobals        give the address of the .ATBOOT variables
;
; In:    4(SP).L  the parameter block
;        8(SP).L  address of the .ATBOOT variables
; Out:   D0.W     0 or an error. After code 5: the error in atError
;        atReturnVCB of the parameter block for codes 3 and 5, atReturnDrvQ for code 3
; Uses:  D0-D2, D4, A0, A1, and what the code of the image changes. After an error of .MPP also A5
; Name:  Apple, ATBoot.c:238
; Apple: OS/NetBoot/ATBoot.c:238-293
;---------------------------------------------------------------------------------------------------
DOATCONTROL:
        LINK.W    A6,#-8
        MOVEM.L   D7/A3-A4,-(SP)
        MOVEA.L   8(A6),A4                      ; A4 = the parameter block
        MOVEA.L   $C(A6),A3                     ; A3 = the .ATBOOT variables
        MOVE.W    atError(A3),D7                ; D7 = the error
        TST.L     atPRAM(A3)
        BNE.S     DOATCONTROL.havePRAM
        PEA       atPRAM(A3)                    ; the first call: read the parameter RAM
        JSR       get_PRAM(PC)
        MOVE.W    D0,D7
        ADDQ.L    #4,SP
        BEQ.S     DOATCONTROL.havePRAM
        MOVE.W    D7,D0
        BRA.W     DOATCONTROL.exit
DOATCONTROL.havePRAM:
        MOVE.W    csCode(A4),D0
        SUBQ.W    #1,D0
        BMI.W     DOATCONTROL.badCode
        CMPI.W    #4,D0
        BGT.W     DOATCONTROL.badCode
        ADD.W     D0,D0
        MOVE.W    DOATCONTROL.cases(PC,D0.W),D0
DOATCONTROL.jump:
        DC.W      $4EFB,$0000                   ; JMP *+2(PC,D0.W)
DOATCONTROL.cases:
        DC.W      DOATCONTROL.getBootBlocks-DOATCONTROL.cases+2,DOATCONTROL.getSysVol-DOATCONTROL.cases+2,DOATCONTROL.mountSysVol-DOATCONTROL.cases+2,DOATCONTROL.goodBye-DOATCONTROL.cases+2,DOATCONTROL.getGlobals-DOATCONTROL.cases+2
        ; Code 1: the image, and then the boot blocks from the reply of the server.
DOATCONTROL.getBootBlocks:
        MOVE.L    A3,-(SP)
        JSR       get_the_image(PC)
        MOVE.W    D0,D7
        ADDQ.L    #4,SP
        BNE.S     DOATCONTROL.count
        PEA       atBootBlocks(A3)
        MOVE.L    ioBuffer(A4),-(SP)
        MOVE.L    ioReqCount(A4),-(SP)
        JSR       glBlockMove(PC)
        BRA.S     DOATCONTROL.count
        ; Code 2: the image gets the system volume.
DOATCONTROL.getSysVol:
        TST.L     atImage(A3)
        BEQ.S     DOATCONTROL.noImage2
        PEA       atVal2(A6)
        PEA       atVal1(A6)
        MOVE.L    A3,-(SP)
        MOVEQ     #2,D0                         ; command
        MOVE.L    D0,-(SP)
        MOVEA.L   atImage(A3),A0
        JSR       (A0)
        MOVE.W    D0,D7
        LEA       $10(SP),SP
        BRA.S     DOATCONTROL.count
DOATCONTROL.noImage2:
        MOVEQ     #atNoImage,D7
        BRA.S     DOATCONTROL.count
        ; Code 3: the image mounts the system volume.
DOATCONTROL.mountSysVol:
        TST.L     atImage(A3)
        BEQ.S     DOATCONTROL.noImage3
        PEA       atVal2(A6)
        PEA       atVal1(A6)
        MOVE.L    A3,-(SP)
        MOVEQ     #3,D0                         ; command
        MOVE.L    D0,-(SP)
        MOVEA.L   atImage(A3),A0
        JSR       (A0)
        MOVE.W    D0,D7
        LEA       $10(SP),SP
        BNE.S     DOATCONTROL.count
        MOVE.L    atVal1(A6),atReturnVCB(A4)
        MOVE.L    atVal2(A6),atReturnDrvQ(A4)
        BRA.S     DOATCONTROL.count
DOATCONTROL.noImage3:
        MOVEQ     #atNoImage,D7
        BRA.S     DOATCONTROL.count
DOATCONTROL.goodBye:
        MOVEQ     #paramErr,D7
        BRA.S     DOATCONTROL.count
DOATCONTROL.getGlobals:
        MOVE.L    A3,atReturnVCB(A4)            ; code 5
        BRA.S     DOATCONTROL.count
DOATCONTROL.badCode:
        MOVEQ     #paramErr,D7
        ; Count the errors of a start with a server number. After 6 errors, remove the server and
        ; the user.
DOATCONTROL.count:
        MOVEA.L   atPRAM(A3),A0
        MOVEQ     #bvNoGuest,D0
        AND.B     bvFlags(A0),D0
        BNE.S     DOATCONTROL.return
        MOVEA.L   atPRAM(A3),A0
        TST.W     bvServerNum(A0)
        BEQ.S     DOATCONTROL.return            ; no server number
        TST.W     D7
        BEQ.S     DOATCONTROL.return            ; no error
        MOVE.W    atAttempts(A3),D0
        ADDQ.W    #1,atAttempts(A3)
        CMPI.W    #5,D0
        BLT.S     DOATCONTROL.return
        MOVEA.L   atPRAM(A3),A0
        ADDQ.L    #bvSignature,A0
        MOVE.L    A0,atVal1(A6)
        ADDQ.L    #4,atVal1(A6)
        MOVE.L    #atAnyHash,(A0)
        MOVEA.L   atVal1(A6),A0
        MOVE.L    #atAnyHash,(A0)
        MOVEA.L   atPRAM(A3),A0
        CLR.W     bvServerNum(A0)
        MOVEA.L   atPRAM(A3),A0
        CLR.B     bvUserName(A0)                ; no name
        CLR.W     atAttempts(A3)
        MOVE.W    D7,atBigError(A3)
DOATCONTROL.return:
        MOVE.W    D7,D0
DOATCONTROL.exit:
        MOVEM.L   -$14(A6),D7/A3-A4
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; DoOpenLap                                                                                 $021C12
;
; Installs the LAP Manager. This is code of a later version of AppleTalk that connects .MPP to the
; hardware of the selected network: LocalTalk, or a card such as EtherTalk. The routine installs the
; drivers .ATP and .MPP, but does not open them. It makes the variables of the LAP Manager, puts its
; address into AtalkHk2, and installs the code for the network ('atlk' resource). The code of the
; LAP Manager is part of the later versions of .MPP. The word before its open routine gives the
; offset. In the .MPP of this ROM, version 48, this word is 0. The driver .ATBOOT calls this routine
; only if there is a resource 'lmgr' 0, and the ROM has none. Apple's source tells that this file is
; a copy from the source of AppleTalk, of the resource 'lmgr'.
;
; In:    none
; Out:   none. After an error, the routine stops with no message
; Uses:  D0-D4, A0-A3, and what the LAP Manager and the 'atlk' code change
; Name:  Apple, NetBootlmgr.a:56
; Apple: OS/NetBoot/NetBootlmgr.a:89-151
;---------------------------------------------------------------------------------------------------
DoOpenLap:
        BSR.W     InstallDRVRs
        BNE.W     DoOpenLap.InitRTS             ; a driver is not there
        BSR.W     lapReadPRAM                   ; D1 = the selected network
        MOVEQ     #1,D2                         ; one port
        MOVEQ     #lapPortSize,D0
        ADDI.W    #lapPorts,D0                  ; the variables, and the entry of the port
        _NewPtrSysClear
        BNE.W     DoOpenLap.InitRTS             ; no memory
        MOVE.W    D2,lapNumPorts(A0)
        MOVEA.L   ExpandMem,A1
        LEA       emLMgrGlobals(A1),A1
        MOVE.L    A0,(A1)
        MOVE.L    D1,-(SP)                      ; keep the parameter RAM value
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emLMgrGlobals(A0),A0
        ; Find the LAP Manager in .MPP: the word before the open routine has its offset.
        LEA       AtalkHk2,A1
        MOVEA.L   UTableBase,A2
        MOVEQ     #mppUnitNum*4,D1              ; .MPP
        MOVEA.L   0(A2,D1.W),A2                 ; its DCE handle
        MOVEA.L   (A2),A2
        MOVEA.L   dCtlDriver(A2),A2             ; A2 = the driver
        MOVE.W    drvrOpen(A2),D1
        MOVE.W    -2(A2,D1.W),D1
        LEA       0(A2,D1.W),A3                 ; A3 = the LAP Manager
        MOVE.L    A3,D0
        _StripAddress
        MOVE.L    D0,(A1)                       ; .MPP calls it for each frame that it sends
        MOVEQ     #LInit,D0
        JSR       LAPMgrCall(A3)
        MOVEA.L   ExpandMem,A3
        MOVEA.L   emLMgrGlobals(A3),A3          ; A3 = the variables, for the next calls
        MOVE.L    (SP)+,D1
        ; The low byte of the value is the ID of the 'atlk' resource. 0 is the printer port.
        TST.B     D1
        BNE.S     DoOpenLap.DoAltATlk
        BSR.W     InstallPrintAtlk
        BRA.S     DoOpenLap.FinishUp
DoOpenLap.DoAltATlk:
        BSR.W     ATlkInit
DoOpenLap.FinishUp:
        LEA       lapPorts(A3),A3
        TST.L     lapPRAM(A3)
        BNE.S     DoOpenLap.InitRTS             ; not the printer port
        BSET      #LWSrvrWks,lapFlags(A3)       ; LocalTalk: use different node numbers for servers
DoOpenLap.InitRTS:
        RTS

;---------------------------------------------------------------------------------------------------
; ATlkInit                                                                                  $021C96
;
; Installs the code for a network that is not the printer port. If this gives an error, it goes back
; to the printer port.
;
; In:    D1.L  the value from the parameter RAM
;        A3.L  the variables of the LAP Manager
; Out:   lapPRAM of the port has the value, or 0 after an error
; Uses:  D0-D3, A0, A3, and what the 'atlk' code changes
; Name:  Apple, NetBootlmgr.a:163
; Apple: OS/NetBoot/NetBootlmgr.a:163-175
;---------------------------------------------------------------------------------------------------
ATlkInit:
        MOVE.L    D4,-(SP)
        MOVEQ     #-1,D4                        ; this Macintosh is not a bridge
        BSR.W     InstallADEV
        MOVE.L    D1,lapPorts+lapPRAM(A3)
        TST.W     D0
        BEQ.S     ATlkInit.ATlkIDone
        BSR.W     InstallE
ATlkInit.ATlkIDone:
        MOVE.L    (SP)+,D4
        RTS

;---------------------------------------------------------------------------------------------------
; InstallE                                                                                  $021CAE
;
; Goes back to the printer port after an error. It also writes 0 into the parameter RAM, so that the
; next start does not try the bad network again.
;
; In:    none
; Out:   none
; Uses:  D0, D1, D4, A0, A3, and what the 'atlk' code changes
; Name:  Apple, NetBootlmgr.a:186
; Apple: OS/NetBoot/NetBootlmgr.a:186-194
;---------------------------------------------------------------------------------------------------
InstallE:
        MOVEQ     #0,D1
        BSR.W     lapWritePRAM
        BSR.W     InstallPrintAtlk
        MOVEA.L   ExpandMem,A3
        MOVEA.L   emLMgrGlobals(A3),A3
        CLR.L     lapPorts+lapPRAM(A3)
        MOVE.W    #1,lapNumPorts(A3)
        RTS

;---------------------------------------------------------------------------------------------------
; InstallPrintAtlk                                                                          $021CCA
;
; Installs the 'atlk' resource 1, which is the code for LocalTalk at the printer port. If there is
; no such resource, the code in .MPP does the work.
;
; In:    none
; Out:   none
; Uses:  D0, D1, D4, A0, and what the 'atlk' code changes
; Name:  Apple, NetBootlmgr.a:214
; Apple: OS/NetBoot/NetBootlmgr.a:214-225
;---------------------------------------------------------------------------------------------------
InstallPrintAtlk:
        MOVE.W    #1,D0                         ; ID of the printer port
        BSR.S     GetRomAtlk
        MOVE.L    A0,D0
        BEQ.S     InstallPrintAtlk.Xit          ; no resource
        ; The 'atlk' code gets a special value for the printer port: 'SC' and $0101.
        MOVE.L    #$53432020,D1                 ; 'SC  '
        MOVE.W    #$101,D1
        MOVE.W    #-1,D4                        ; not a bridge
        BSR.S     InstallTheAtlk
InstallPrintAtlk.Xit:
        RTS

;---------------------------------------------------------------------------------------------------
; GetRomAtlk                                                                                $021CE6
;
; Gets an 'atlk' resource, from the ROM or from an open resource file.
;
; In:    D0.W  ID of the resource
; Out:   A0.L  its handle, or 0
; Uses:  D0, A0, and what ResErrProc changes
; Name:  Apple, NetBootlmgr.a:239
; Apple: OS/NetBoot/NetBootlmgr.a:239-248
;---------------------------------------------------------------------------------------------------
GetRomAtlk:
        MOVE.L    D2,-(SP)
        MOVE.W    #-1,RomMapInsert              ; also look in the ROM
        SUBQ.W    #4,SP                         ; for the handle
        MOVE.L    #'atlk',-(SP)
        MOVE.W    D0,-(SP)
        _GetResource
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D2
        RTS

;---------------------------------------------------------------------------------------------------
; InstallTheAtlk                                                                            $021D00
;
; Calls the code in an 'atlk' resource with the command to install itself.
;
; In:    A0.L  handle of the resource
;        D1.L  the value from the parameter RAM
;        D4.W  number of the port, or -1 if this Macintosh is not a bridge
; Out:   D0.W  0 or an error, and the condition codes for it
;        D1.L  the value for the parameter RAM, maybe changed
; Uses:  D0, and what the 'atlk' code changes
; Name:  Apple, NetBootlmgr.a:267
; Apple: OS/NetBoot/NetBootlmgr.a:267-279
;---------------------------------------------------------------------------------------------------
InstallTheAtlk:
        MOVEM.L   D2-D4/A0/A2-A3,-(SP)
        MOVEA.L   A0,A3                         ; the code gets its handle in A3
        MOVEA.L   (A0),A0
        TST.W     D4
        BPL.S     InstallTheAtlk.InstallIt      ; a bridge gives the port
        MOVEQ     #0,D4                         ; no bridge: port 0
InstallTheAtlk.InstallIt:
        MOVEQ     #AInstall,D0
        JSR       atlkCall(A0)
        MOVEM.L   (SP)+,D2-D4/A0/A2-A3
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; InstallADEV                                                                               $021D1C
;
; Installs the 'atlk' resource whose ID is the low byte of D1. If the code gives a new value in D1,
; the routine writes it into the parameter RAM. If there is no such resource, the result is 0, the
; same as for no error. ATlkInit then does not go back to the printer port.
;
; In:    D1.L  the value from the parameter RAM
;        D4.W  number of the port, or -1 if this Macintosh is not a bridge
; Out:   D0.W  0 or an error, and the condition codes for it
;        D1.L  the value. If D0 is 0, the parameter RAM has it now
;        D2.W  the same value as D0.W
; Uses:  D0-D3, A0, and what the 'atlk' code changes
; Name:  Apple, NetBootlmgr.a:300
; Apple: OS/NetBoot/NetBootlmgr.a:300-325
;---------------------------------------------------------------------------------------------------
InstallADEV:
        MOVEQ     #0,D2
        CLR.W     D0
        MOVE.B    D1,D0
        BSR.S     GetRomAtlk
        MOVE.L    A0,D0
        BEQ.S     InstallADEV.done              ; not there: the result is 0
        MOVE.L    D1,D3                         ; D3 = the value before the call
        BSR.S     InstallTheAtlk
        BEQ.S     InstallADEV.checkRomAtlk
InstallADEV.installFailed:
        MOVE.W    D0,D2
        BRA.S     InstallADEV.done
InstallADEV.checkRomAtlk:
        BSR.S     CheckPramVal
        BNE.S     InstallADEV.installFailed
        CMP.L     D1,D3
        BEQ.S     InstallADEV.okRomAtlk         ; no new value
        BSR.W     lapWritePRAM
InstallADEV.okRomAtlk:
        MOVEQ     #0,D0
        NOP                                     ; no function
InstallADEV.done:
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; CheckPramVal                                                                              $021D46
;
; Examines the value that the 'atlk' code gives back. In a bridge each port has its own value, and
; the code must not change it. Then the routine stops the code again. All calls in this ROM come
; with D4 = -1. The routine then only puts the ID back into the low byte.
;
; In:    D1.L  the value from the 'atlk' code
;        D3.L  the value before the call
;        D4.W  number of the port, or -1 if this Macintosh is not a bridge
;        A0.L  handle of the 'atlk' resource
; Out:   D0.W  0, or -1 if the code changed the value in a bridge. The condition codes are for it
;        D1.L  the value, with the ID in the low byte
; Uses:  D0, D1, A0
; Name:  Apple, NetBootlmgr.a:342
; Apple: OS/NetBoot/NetBootlmgr.a:342-354
;---------------------------------------------------------------------------------------------------
CheckPramVal:
        MOVEQ     #0,D0
        MOVE.B    D3,D1                         ; the ID stays the same
        TST.W     D4
        BMI.S     CheckPramVal.letsRts          ; not a bridge
        CMP.L     D1,D3
        BEQ.S     CheckPramVal.letsRts
        MOVEA.L   (A0),A0
        BSR.W     DoAShutdown
        MOVEQ     #-1,D0                        ; ChangedPRAMErr of Apple
CheckPramVal.letsRts:
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; DoAShutdown                                                                               $021D5E
;
; Calls the code in an 'atlk' resource with the command to stop.
;
; In:    A0.L  address of the code
; Out:   none
; Uses:  none, and what the 'atlk' code changes
; Name:  Apple, NetBootlmgr.a:359
; Apple: OS/NetBoot/NetBootlmgr.a:359-363
;---------------------------------------------------------------------------------------------------
DoAShutdown:
        MOVEM.L   D0-D3/A0-A3,-(SP)
        MOVEQ     #AShutdown,D0
        JSR       atlkCall(A0)
        MOVEM.L   (SP)+,D0-D3/A0-A3
        RTS

;---------------------------------------------------------------------------------------------------
; InstallDRVRs                                                                              $021D6E
;
; Installs the drivers .ATP and .MPP, and does not open them.
;
; In:    none
; Out:   D0.L  0 or -1, and the condition codes for it
; Uses:  D0, D1, D3, A0, A1
; Name:  Apple, NetBootlmgr.a:369
; Apple: OS/NetBoot/NetBootlmgr.a:369-383
;---------------------------------------------------------------------------------------------------
InstallDRVRs:
        MOVEQ     #-(atpUnitNum+1),D3           ; .ATP
        BSR.S     lapLoadDriver
        BNE.S     BadInstall
        MOVEQ     #-(mppUnitNum+1),D3           ; .MPP
        BSR.S     lapLoadDriver
        BNE.S     BadInstall
        MOVEQ     #0,D0
        RTS
BadInstall:
        MOVEQ     #-1,D0
        RTS

;---------------------------------------------------------------------------------------------------
; lapLoadDriver                                                                             $021D82
;
; Gets a driver from the ROM or from an open resource file, and fills its device control entry. The
; entry has the address of the driver, not its handle, as for a driver in the ROM. The branch for no
; driver has a fault: the handle 0 stays on the stack, and the RTS at BadInstall jumps to address 0.
; The ROM has .ATP and .MPP. Thus the branch has no effect here.
;
; In:    D3.W  reference number of the driver
; Out:   D0.L  0, and the condition codes for it
; Uses:  D0, D1, D3, A0, A1
; Name:  Apple, @LoadAndLock in NetBootlmgr.a:384
; Apple: OS/NetBoot/NetBootlmgr.a:384-414
;---------------------------------------------------------------------------------------------------
lapLoadDriver:
        MOVE.W    #-1,RomMapInsert              ; also look in the ROM
        SUBQ.W    #4,SP
        MOVE.L    #'DRVR',-(SP)
        MOVE.W    D3,-(SP)
        NOT.W     (SP)                          ; the ID is the unit number
        _GetResource
        MOVEA.L   (SP)+,A0
        MOVE.L    A0,-(SP)                      ; keep the handle
        MOVE.L    A0,D0
        BEQ.S     BadInstall                    ; no driver. The handle stays on the stack
        MOVE.W    D3,D0
        _DrvrInstall +$400                      ; make the device control entry
        MOVEA.L   UTableBase,A0
        NOT.W     D3                            ; unit number
        LSL.W     #2,D3
        MOVEA.L   0(A0,D3.W),A0
        MOVEA.L   (A0),A0                       ; A0 = the device control entry
        MOVEA.L   (SP)+,A1
        MOVE.L    (A1),dCtlDriver(A0)           ; the address, not the handle
        MOVEA.L   (A0),A1
        MOVE.B    drvrFlags(A1),dCtlFlags(A0)
        BCLR      #dRAMBased,dCtlFlags+1(A0)    ; as for a driver in the ROM: dCtlDriver is an address
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; lapReadPRAM                                                                               $021DC4
;
; Reads the value for the selected network from the parameter RAM. The low byte is the ID of the
; 'atlk' resource. The other 3 bytes are for its code.
;
; In:    none
; Out:   D1.L  the value, or 0 if the clock chip has only 20 bytes of parameter RAM
; Uses:  D0, D1, A0
; Name:  Apple, ReadPRAM in NetBootlmgr.a:424
; Apple: OS/NetBoot/NetBootlmgr.a:424-432
;---------------------------------------------------------------------------------------------------
lapReadPRAM:
        CLR.L     -(SP)
        BTST      #hwCbClock,HWCfgFlags         ; in a byte in memory this is bit 6: 256 bytes of parameter RAM
        BEQ.S     lapReadPRAM.noChip
        MOVEA.L   SP,A0
        MOVE.L    #lapPRAMRequest,D0
        _ReadXPRam
lapReadPRAM.noChip:
        MOVE.L    (SP)+,D1
        RTS

;---------------------------------------------------------------------------------------------------
; lapWritePRAM                                                                              $021DDC
;
; Writes the value for the selected network into the parameter RAM. It does not look at the type of
; the clock chip.
;
; In:    D1.L  the value
; Out:   none
; Uses:  D0
; Name:  Apple, WritePRAM in NetBootlmgr.a:442
; Apple: OS/NetBoot/NetBootlmgr.a:442-449
;---------------------------------------------------------------------------------------------------
lapWritePRAM:
        MOVE.L    A0,-(SP)
        MOVE.L    D1,-(SP)
        MOVEA.L   SP,A0
        MOVE.L    #lapPRAMRequest,D0
        _WriteXPRam
        ADDQ.W    #4,SP
        MOVEA.L   (SP)+,A0
        RTS
