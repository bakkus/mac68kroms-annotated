; POSTPROC.s
; RamTest, the end of the power-on tests, and what comes after an error
; $000E88-$000FB0
;
; The start of STARTTEST.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; POSTPROC                                                                                  $000E88
;
; The end of the self-test if the test jumper is there and no critical test found an error. The
; result goes to the Test Manager with a special minor code.
;
; Map:   POSTPROC and GOTM
; In:    D7    the flags. D7.W = 0
; Out:   does not return: continues at ERROR2HANDLER with D6.L = $87654321
; Uses:  all
; Apple: OS/StartMgr/USTPostProc.a:129-135 (goTM). The call is at USTStartUp.a:1350-1351
;---------------------------------------------------------------------------------------------------
POSTPROC:
GOTM:
        TST.W     D7
        BNE.S     POSTPROC.toManager            ; does not occur: StartTest1 clears D7.W before
        MOVE.L    #$87654321,D6                 ; the minor code for "good"
POSTPROC.toManager:
        BRA.W     ERROR2HANDLER                 ; the result goes to the test computer

;---------------------------------------------------------------------------------------------------
; RamTest                                                                                   $000E96
;
; Tests a part of the RAM, with the code 3. StartInit1 calls it 2 times at a cold start: for each
; half of the RAM for programs. After an error there is a sound and the Sad Mac, and no
; return.
;
; In:    A0    start
;        A1    end
; Out:   none
; Uses:  none
; Apple: OS/StartMgr/USTStartUp.a:1196-1217 (the same test there)
;---------------------------------------------------------------------------------------------------
RamTest:
        MOVEM.L   D0-A6,-(SP)
        MOVE.W    SR,-(SP)
        MOVEQ     #0,D6                         ; no error
        MOVEQ     #0,D7                         ; no flags
        MOVE.W    #tmErrRAMA,D7                 ; the code of RAM bank A. Here it is for all the RAM
        ORI.W     #$300,SR                      ; no interrupts of levels 1 to 3
        LEA       RamTest.tested(PC),A6
        JMP       Mod3Test(PC)
RamTest.tested:
        TST.L     D6
        BNE.W     ERROR3HANDLER                 ; D6 = a bit mask of the bad data lines
        MOVE.W    (SP)+,SR
        MOVEM.L   (SP)+,D0-A6
        RTS

;---------------------------------------------------------------------------------------------------
; ERROR2HANDLER                                                                             $000EBE
;
; The end of the self-test after a critical error or an exception, and also if the test jumper is
; there. Without the jumper it plays the first error sound and shows the Sad Mac. With it, it
; goes to the Test Manager, which sends the result to a test computer.
;
; Map:   ERROR2HANDLER and ERROR1HANDLER
; In:    D6.L  the minor code
;        D7    the flags, and the major code in the low word
; Out:   does not return
; Uses:  all
;---------------------------------------------------------------------------------------------------
ERROR2HANDLER:
Error1Handler:
        ; The chips that the sound, the screen and the test computer use must have power. An error
        ; of the power chip has no effect here.
        LEA       $F70000,A1
        BSET      #vPMreq,vBufB(A1)             ; no request to the power chip
        MOVE.B    #$B9,vDIRB(A1)
        BCLR      #vSync,vBufB(A1)
        LEA       ERROR2HANDLER.powerOn(PC),A6
        MOVE.W    #powerCntl*256+1,D0
        MOVE.L    #-$9000000,D1                 ; $F7: switch on all but the modem
        JMP       QUASIPWRMGR(PC)
ERROR2HANDLER.powerOn:
        BTST      #tmTest,D7
        BNE.S     ERROR2HANDLER.toManager       ; the jumper is there
        MOVEA.L   D7,A0                         ; USP keeps D7, because the sound changes it
        MOVE.L    A0,USP
        LEA       SndBase,A3
        LEA       ERROR2HANDLER.beepDone(PC),A6
        JMP       ERRORBEEP1(PC)
ERROR2HANDLER.beepDone:
        MOVE.L    USP,A0
        MOVE.L    A0,D7
        JMP       CritErr(PC)
        ; The Test Manager sends the first message, then one more each second.
ERROR2HANDLER.toManager:
        BSET      #tmNoSleep,D7                 ; the Test Manager does not put the machine to sleep
        BSET      #tmMsgQ,D7
        BSET      #tmTimer,D7
        MOVE.W    #tmSecond,D4                  ; the count for 1 second, in the high word of D4
        SWAP      D4
        LEA       ERROR2HANDLER.started(PC),A6
        JMP       STARTTIMER(PC)
ERROR2HANDLER.started:
        BRA.W     TMENTRY1

;---------------------------------------------------------------------------------------------------
; ERROR3HANDLER                                                                             $000F22
;
; The end of the start after an error of RamTest. It plays the second error sound and shows the sad
; Macintosh.
;
; In:    D6.L  a bit mask of the bad data lines
;        D7    the major code
; Out:   does not return
; Uses:  all
;---------------------------------------------------------------------------------------------------
ERROR3HANDLER:
        MOVEA.L   D7,A0                         ; USP keeps D7, because the sound changes it
        MOVE.L    A0,USP
        LEA       SndBase,A3
        LEA       ERROR3HANDLER.beepDone(PC),A6
        JMP       ERRORBEEP2(PC)
ERROR3HANDLER.beepDone:
        MOVE.L    USP,A0
        MOVE.L    A0,D7
        JMP       CritErr(PC)

;---------------------------------------------------------------------------------------------------
; ERROR4HANDLER                                                                             $000F3C
;
; The same as ERROR3HANDLER, with the third error sound. No code of this ROM comes here.
;
; In:    D6.L, D7  the minor code and the major code
; Out:   does not return
; Uses:  all
;---------------------------------------------------------------------------------------------------
ERROR4HANDLER:
        MOVEA.L   D7,A0                         ; USP keeps D7, because the sound changes it
        MOVE.L    A0,USP
        LEA       SndBase,A3
        LEA       ERROR4HANDLER.beepDone(PC),A6
        JMP       ErrorBeep3(PC)
ERROR4HANDLER.beepDone:
        MOVE.L    USP,A0
        MOVE.L    A0,D7
        JMP       CritErr(PC)

;---------------------------------------------------------------------------------------------------
; NCERRORHANDLER                                                                            $000F56
;
; Keeps the result of a test that is not critical, and lets the start continue. It sets bit 0 of a
; flag byte in the parameter RAM, and then writes the 8 bytes of D6 and D7 there. These bytes stay
; after the start, until the next such error.
;
; In:    A6    the next step of StartTest1
;        D6.L  the minor code. -1 = no error to keep
;        D7.L  the flags and the major code
; Out:   D6.L  0
; Uses:  D0-D3, D5, D6, A0, A1, A3-A6
; Apple: OS/StartMgr/USTPostProc.a:315-394 (later). The comment there has the bytes of this ROM,
;        but the code writes only D6 and a list of 8 test numbers (OS/StartMgr/STEqu.a:105-110)
;---------------------------------------------------------------------------------------------------
NCERRORHANDLER:
        CMPI.L    #-1,D6
        BNE.S     NCERRORHANDLER.keep           ; an error
        MOVEQ     #0,D6
        JMP       (A6)
        ; The addresses are those of the power chip: $70 and $78-$7F. For _ReadXPRam they are $F0
        ; and $F8-$FF.
NCERRORHANDLER.keep:
        MOVEA.L   A6,A4                         ; A6 is for the calls below
        MOVEQ     #$70,D1
        LEA       NCERRORHANDLER.haveFlag(PC),A6
        JMP       RDXBYTE(PC)
NCERRORHANDLER.haveFlag:
        BSET      #0,D1                         ; bit 0 = there is an error of a test
        MOVE.B    D1,D2
        MOVEQ     #$70,D1
        LEA       NCERRORHANDLER.flagDone(PC),A6
        JMP       WrXByte(PC)
NCERRORHANDLER.flagDone:
        MOVEQ     #$78,D3                       ; the address of the first of the 4 bytes of D6
NCERRORHANDLER.minorByte:
        ROL.L     #8,D6                         ; first the high byte
        MOVE.B    D6,D2
        MOVE.B    D3,D1
        LEA       NCERRORHANDLER.minorDone(PC),A6
        JMP       WrXByte(PC)
NCERRORHANDLER.minorDone:
        ADDQ.W    #1,D3
        CMPI.W    #$7C,D3
        BLT.S     NCERRORHANDLER.minorByte
NCERRORHANDLER.majorByte:
        ROL.L     #8,D7                         ; the 4 bytes of D7. After 4 rotations D6 and D7 have their values again
        MOVE.B    D7,D2
        MOVE.B    D3,D1
        LEA       NCERRORHANDLER.majorDone(PC),A6
        JMP       WrXByte(PC)
NCERRORHANDLER.majorDone:
        ADDQ.W    #1,D3
        CMPI.W    #$80,D3
        BLT.S     NCERRORHANDLER.majorByte
        MOVEQ     #0,D6                         ; this error has no effect on the next test
        JMP       (A4)
