; Screen.s
; The driver .Screen for the brightness, and the jumps to the code that is new in this ROM
; $03E000-$03E1BE
;
; This is the first of 4 files in sequence with code that only the Macintosh Classic has. The others
; are EDisk.s, BurnIn.s and XOPatches.s. The network start, from
; NetBoot.s to BootGlue.s, is also only in this ROM.
;
; THE JUMPS. Other modules call the new code through the 6 jumps at the start:
;
;     eBurnInCheck      MEMTEST.s              the burn-in
;     eSetXOBox         InitGlobalVars.s       the type of the machine
;     eCkIntf           _DRVR_4_.Sony.s        is the drive one that the machine can use?
;     ePWMStore         _DRVR_4_.Sony.s        the disk speed, not in a Classic
;     eDriveSel         _DRVR_4_.Sony.s        the internal drive, not in a Classic
;     eOpenXODrivers    InitIOMgr.s            the drivers .Screen, .netBOOT and .EDisk
;
; The 6 jumps after them, from xoGetDrv1 to xoInvalTrkCache, go back to the disk driver.
;
; THE BRIGHTNESS. The hardware of the Classic and of the SE reads one word from the sound buffer
; for each line of a picture. In an SE, the low byte of the word controls the motor speed of a
; 400K drive. In the Classic the same signal controls the brightness. Thus ScreenPutBright writes
; a value into the 370 low bytes of the sound buffer.
;
; .SCREEN. In a Classic, OpenXODrivers opens the driver at the start, with reference number -52. The
; control panel Brightness calls it. The driver has no read, no write and no close.
;
;     open             sets the brightness from byte $80 of the parameter RAM
;     status  $5301    ScreenGetBright     the brightness, 0 to 255
;             $5302    ScreenGetOnOff      $FF = bit 4 of VIA register A is 0
;     control $4301    ScreenSetBright     set the brightness
;             $4302    ScreenSaveBright    write it to the parameter RAM
;             $4303    ScreenOff           bit 4 of VIA register A = 1
;             $4304    ScreenOn            bit 4 of VIA register A = 0
;
; The hardware of the Classic does not turn the screen on and off (Patches/BrightnessPatches.a:5-10
; of Apple). Thus the calls $5302, $4303 and $4304 only read and write the bit. A patch of Apple from
; 1991 gives statusErr for the call $5302. A list of Apple from February 1991 gives this bit one
; name for the SE and the Classic: HI.DRIVE. In the SE, it selects one of the 2 internal drives.
;
; The Developer Note of the Macintosh Color Classic has Apple's names for 3 of these codes: $4301
; CtrlScrnBright, $4302 CtrlSaveBright and $5301 StatScrnBright. The driver there turns the screen
; off and on with the codes $4309 and $4310. A patch of Apple has the name StatScrnOnOff for $5302
; (BrightnessPatches.a:43).
;
; The 2 tables have the csCodes and the offsets of the routines. The variables of the driver have 2
; positions for code. A patch can put a jump there. The driver then calls it before each status or
; control call whose csCode is in the table.
;
; FAULTS. ScreenOpen reads the saved brightness from a part of the stack that is free again.

;---------------------------------------------------------------------------------------------------
; eBurnInCheck                                                                              $03E000
;
; The first of 6 jumps to the code that is new in this ROM. StartTest1 comes here if PA0 of
; the VIA is 0.
;
; In:    A6.L  return address
; Out:   none
; Uses:  D0-D7, A0-A6
; Name:  ours
;---------------------------------------------------------------------------------------------------
eBurnInCheck:
        BRA.W     BurnInCheck

;---------------------------------------------------------------------------------------------------
; eSetXOBox                                                                                 $03E004
;
; A jump. InitGlobalVars calls it.
;
; Out:   BoxFlag, HWCfgFlags  see SetXOBox
; Uses:  A2
; Name:  ours
;---------------------------------------------------------------------------------------------------
eSetXOBox:
        BRA.W     SetXOBox

;---------------------------------------------------------------------------------------------------
; eCkIntf                                                                                   $03E008
;
; A jump for the disk driver. ChkNewIntf calls it through xCkIntf.
;
; In:    A1, D1  as from GetDrive
; Out:   see CkIntf
; Uses:  D0, D1, A0-A2
; Name:  ours
;---------------------------------------------------------------------------------------------------
eCkIntf:
        BRA.W     CkIntf

;---------------------------------------------------------------------------------------------------
; ePWMStore                                                                                 $03E00C
;
; A jump for the disk driver. SetASpeed calls it through xPWMStore.
;
; Out:   none
; Uses:  D2, D3
; Name:  ours
;---------------------------------------------------------------------------------------------------
ePWMStore:
        BRA.W     PWMStore

;---------------------------------------------------------------------------------------------------
; eDriveSel                                                                                 $03E010
;
; A jump for the disk driver. jtDiskSel and mDiskSelect call it through xDriveSel.
;
; Out:   none
; Uses:  none
; Name:  ours
;---------------------------------------------------------------------------------------------------
eDriveSel:
        BRA.W     DriveSel

;---------------------------------------------------------------------------------------------------
; eOpenXODrivers                                                                            $03E014
;
; A jump. InitIOMgr calls it in the place where the SE opens the driver .Sound.
;
; In:    A0.L  a parameter block
;        A1.L  the name '.Sound'
; Out:   none
; Uses:  D0, A0-A2, and what the open routines of the drivers change
; Name:  ours
;---------------------------------------------------------------------------------------------------
eOpenXODrivers:
        BRA.W     OpenXODrivers

;---------------------------------------------------------------------------------------------------
; xoGetDrv1                                                                                 $03E018
;
; The first of 6 jumps to the disk driver. The disk driver has a table of entries for its 2 parts,
; and these jumps go to the same table.
;
; Out:   see GetDrv1
; Uses:  D1, A1
; Name:  ours
;---------------------------------------------------------------------------------------------------
xoGetDrv1:
        JMP       eGetDrv1.L

;---------------------------------------------------------------------------------------------------
; xoSetChipMode                                                                             $03E01E
;
; A jump to the disk driver.
;
; Out:   see SetChipMode
; Uses:  D0-D2, A0-A2
; Name:  ours
;---------------------------------------------------------------------------------------------------
xoSetChipMode:
        JMP       eSetChipMode.L

;---------------------------------------------------------------------------------------------------
; xoAdrAndSense                                                                             $03E024
;
; A jump to the disk driver.
;
; Out:   see AdrAndSense
; Uses:  D0, D1, A0-A2
; Name:  ours
;---------------------------------------------------------------------------------------------------
xoAdrAndSense:
        JMP       eAdrAndSense.L

;---------------------------------------------------------------------------------------------------
; xoSonySeek                                                                                $03E02A
;
; A jump to the disk driver.
;
; Out:   see Seek_Sony
; Uses:  D0-D2, D4-D7, A0-A2, A4-A6
; Name:  ours
;---------------------------------------------------------------------------------------------------
xoSonySeek:
        JMP       eSonySeek.L

;---------------------------------------------------------------------------------------------------
; xoRWPowerUp                                                                               $03E030
;
; A jump to the disk driver.
;
; Out:   see RWPowerUp
; Uses:  D0-D2, D4, D5, A0-A2, A4
; Name:  ours
;---------------------------------------------------------------------------------------------------
xoRWPowerUp:
        JMP       eRWPowerUp.L

;---------------------------------------------------------------------------------------------------
; xoInvalTrkCache                                                                           $03E036
;
; A jump to the disk driver.
;
; Out:   see InvalTrkCache
; Uses:  D0
; Name:  ours
;---------------------------------------------------------------------------------------------------
xoInvalTrkCache:
        JMP       eInvalTrkCache.L
ScreenDRVR:
        ; The header of the driver .Screen. InstallScreen puts its address into a DCE.
        DC.W      $4C00                         ; drvrFlags: lock in memory, and accept Status and Control calls
        DC.W      0,0,0                         ; no drvrDelay, no events, no menu
        DC.W      ScreenOpen-ScreenDRVR         ; open
        DC.W      ScreenPrime-ScreenDRVR        ; prime
        DC.W      ScreenControl-ScreenDRVR      ; control
        DC.W      ScreenStatus-ScreenDRVR       ; status
        DC.W      ScreenClose-ScreenDRVR        ; close
ScreenName:
        DC.B      7,'.Screen'
ScreenStatTbl:
        ; The status calls. Each row has the offset of the routine from the end of the row, and the
        ; csCode. A negative long ends the table, and its low word is the error code.
        DC.W      ScreenGetBright-ScreenStatTbl-4,$5301 ; get the brightness
        DC.W      ScreenGetOnOff-ScreenStatTbl-8,$5302 ; read the bit for 'screen off'
        DC.W      -1,statusErr
ScreenCtlTbl:
        ; The control calls, in the same form.
        DC.W      ScreenSetBright-ScreenCtlTbl-4,$4301 ; set the brightness
        DC.W      ScreenSaveBright-ScreenCtlTbl-8,$4302 ; save the brightness for the next start
        DC.W      ScreenOff-ScreenCtlTbl-12,$4303 ; set the bit for 'screen off'
        DC.W      ScreenOn-ScreenCtlTbl-16,$4304 ; clear the bit for 'screen off'
        DC.W      -1,controlErr

;---------------------------------------------------------------------------------------------------
; ScreenOpen                                                                                $03E076
;
; The open routine of .Screen. It gets memory for the variables, and sets the brightness that the
; user saved. A value that is too dark for a start becomes $A6: with it the user can find the
; control panel.
;
; Two faults. There is no test of the result of NewPtr: without memory, the variables are at
; address 0, the position of the exception vectors. And the code removes the 2 bytes of the
; buffer from the stack before it reads the saved value there. An interrupt between these 2
; instructions puts its return address into the same place. Then the byte is $E0, from the address
; $43E09C or $43E09E, and the brightness is $E0. The saved value does not change.
;
; In:    A1.L  the DCE
; Out:   D0.L  0, no error
; Uses:  D0, D1, A0, A2, A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
ScreenOpen:
        MOVEQ     #ScreenGlobSize,D0
        _NewPtrSysClear
        MOVE.L    A0,dCtlStorage(A1)
        MOVE.W    ScreenOpen.rts(PC),StatusPatch(A0) ; an RTS: there is no patch yet
        MOVE.W    ScreenOpen.rts(PC),ControlPatch(A0) ; the same for the control calls
        CLR.W     -(SP)                         ; space for the byte
        MOVEA.L   SP,A0
        MOVE.L    #scPRAMByte,D0
        MOVE.L    A1,-(SP)
        _ReadXPRam
        MOVEA.L   (SP)+,A1
        ADDQ.L    #2,SP                         ; a fault: the byte is now below the stack pointer
        MOVEQ     #0,D0
        MOVE.B    (A0),D0                       ; an interrupt can write here
        CMPI.B    #scTooDark,D0
        BHI.S     ScreenOpen.set                ; it is bright enough
        MOVE.W    #scDefault,D0
ScreenOpen.set:
        MOVEA.L   dCtlStorage(A1),A2
        BSR.W     ScreenPutBright
        MOVEQ     #0,D0
ScreenOpen.rts:
        RTS                                     ; also the word that goes into the 2 patch places

;---------------------------------------------------------------------------------------------------
; ScreenClose                                                                               $03E0B6
;
; The close routine of .Screen. The driver cannot close.
;
; Out:   D0.L  closErr
; Uses:  D0
; Name:  ours
;---------------------------------------------------------------------------------------------------
ScreenClose:
        MOVEQ     #closErr,D0
        RTS

;---------------------------------------------------------------------------------------------------
; ScreenPrime                                                                               $03E0BA
;
; The prime routine of .Screen. There is nothing to read or write: the result is always an error.
;
; In:    A0.L  the parameter block
;        A1.L  the DCE
; Out:   D0.W  readErr or writErr, for IODone
; Uses:  D0, D1, A0
; Name:  ours
;---------------------------------------------------------------------------------------------------
ScreenPrime:
        MOVEQ     #readErr,D0
        CMPI.B    #aWrCmd,ioTrap+1(A0)          ; the low byte of the trap word
        BNE.S     ScreenPrime.done              ; a read
        MOVEQ     #writErr,D0
ScreenPrime.done:
        MOVE.L    JIODone,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; ScreenStatus                                                                              $03E0CC
;
; The status routine of .Screen. It finds the csCode in ScreenStatTbl and calls the routine for it.
; Before that it calls StatusPatch in the variables, which is only an RTS. A patch can put a JMP
; there. The patch must keep D0 and A0 to A3.
;
; In:    A0.L  the parameter block
;        A1.L  the DCE
; Out:   D0.W  the result for IODone: 0, or statusErr if the csCode is not in the table
; Uses:  D0, D1, A0, A2, A3, and what the code in StatusPatch changes
; Name:  Apple, BrightnessPatches.a:123. Only a comment there has the name
;---------------------------------------------------------------------------------------------------
ScreenStatus:
        LEA       ScreenStatTbl(PC),A3          ; the table of status calls
        MOVE.W    csCode(A0),D1
ScreenStatus.next:
        MOVE.L    (A3)+,D0                      ; the offset and the csCode of a row
        BMI.S     ScreenStatus.done             ; the end of the table: D0 is the error code
        CMP.W     D0,D1
        BNE.S     ScreenStatus.next
        SWAP      D0                            ; the offset
        MOVEA.L   dCtlStorage(A1),A2
        JSR       StatusPatch(A2)
        JSR       0(A3,D0.W)                    ; A3 is at the end of the row
        MOVEQ     #0,D0
ScreenStatus.done:
        MOVE.L    JIODone,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; ScreenGetBright                                                                           $03E0F2
;
; Status call $5301: gets the brightness. The value is that of the start, or of the last call $4301.
; It can be different from the saved one.
;
; In:    A0.L  the parameter block
;        A2.L  the variables of the driver
; Out:   csParam.W  the brightness, 0 to 255
; Uses:  none
; Name:  ours
;---------------------------------------------------------------------------------------------------
ScreenGetBright:
        MOVE.W    setValue(A2),csParam(A0)
        RTS

;---------------------------------------------------------------------------------------------------
; ScreenGetOnOff                                                                            $03E0F8
;
; Status call $5302: reads the bit for 'screen off'. The hardware of the Classic does not use this
; bit.
;
; In:    A0.L  the parameter block
; Out:   csParam.W  $00FF = the bit is 0 ('screen on'), 0 = the bit is 1
; Uses:  A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
ScreenGetOnOff:
        CLR.W     csParam(A0)
        MOVEA.L   VIA,A3
        BTST      #scBlank,vBufA(A3)
        SEQ       csParam+1(A0)                 ; the bit is 0: 'screen on'
        RTS

;---------------------------------------------------------------------------------------------------
; ScreenControl                                                                             $03E10C
;
; The control routine of .Screen. It operates as ScreenStatus, with the table ScreenCtlTbl and the
; position ControlPatch for a patch. Thus the driver does not support KillIO.
;
; In:    A0.L  the parameter block
;        A1.L  the DCE
; Out:   D0.W  the result for IODone: 0, or controlErr if the csCode is not in the table
; Uses:  D0, D1, A0, A2, A3, and what the code in ControlPatch changes
; Name:  ours
;---------------------------------------------------------------------------------------------------
ScreenControl:
        LEA       ScreenCtlTbl(PC),A3
        MOVE.W    csCode(A0),D1
ScreenControl.next:
        MOVE.L    (A3)+,D0                      ; the offset and the csCode of a row
        BMI.S     ScreenControl.done            ; the end of the table: D0 is the error code
        CMP.W     D0,D1
        BNE.S     ScreenControl.next
        SWAP      D0                            ; the offset
        MOVEA.L   dCtlStorage(A1),A2
        JSR       ControlPatch(A2)
        JSR       0(A3,D0.W)                    ; A3 is at the end of the row
        MOVEQ     #0,D0
ScreenControl.done:
        MOVE.L    JIODone,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; ScreenSetBright                                                                           $03E132
;
; Control call $4301: sets the brightness. The routine continues into ScreenPutBright.
;
; In:    A0.L  the parameter block. csParam.W is the brightness, 0 to 255
;        A2.L  the variables of the driver
; Out:   none
; Uses:  D0, D1, A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
ScreenSetBright:
        MOVE.W    csParam(A0),D0

;---------------------------------------------------------------------------------------------------
; ScreenPutBright                                                                           $03E136
;
; Sets the brightness of the screen. The Classic uses the signal that controls the motor speed of a
; 400K drive in the SE. The sound hardware reads one word from a buffer in RAM for each of the 370
; lines of a picture. The high byte is for sound, and the low byte gives the length of a pulse. The
; power supply board makes a voltage from the pulses, and the voltage controls the brightness. This
; routine puts the same value into all 370 low bytes.
;
; There are 44 steps. The counter for the pulse is a shift register of 6 bits, thus the 44 values
; are in an unusual sequence. In each value, bit 5 is the XOR of bits 0 and 1 of the value before,
; and the other bits move to the right. SetASpeed in the disk driver calculates the same sequence.
; Here it is a table.
;
; The address of the buffer is a constant, and not SoundBase.
;
; In:    D0.W  the brightness. Only the low byte counts
;        A2.L  the variables of the driver
; Out:   none
; Uses:  D0, D1, A3
; Name:  ours
; Doc:   Macintosh Classic Developer Note, chapter 1, "Brightness control"
;---------------------------------------------------------------------------------------------------
ScreenPutBright:
        ANDI.W    #$FF,D0
        MOVE.W    D0,setValue(A2)
        MULU.W    #scSteps,D0
        LSR.W     #8,D0                         ; 0 to 43
        LEA       ScreenPutBright.values(PC),A3 ; the value for the step
        MOVE.B    0(A3,D0.W),D0
        LEA       PWMBuffer,A3
        MOVE.W    #370-1,D1
ScreenPutBright.fill:
        MOVE.B    D0,(A3)
        ADDQ.L    #2,A3
        DBF       D1,ScreenPutBright.fill
        RTS
ScreenPutBright.values:
        DC.B      $1E,$2F,$17,$0B,$05,$22,$31,$38,$1C,$0E,$27 ; steps 0 to 10, from dark to bright
        DC.B      $13,$09,$24,$12,$29,$34,$1A,$2D,$36,$3B,$1D ; 11 to 21
        DC.B      $2E,$37,$1B,$0D,$26,$33,$19,$2C,$16,$2B,$15 ; 22 to 32
        DC.B      $2A,$35,$3A,$3D,$3E,$3F,$1F,$0F,$07,$03,$01 ; 33 to 43

;---------------------------------------------------------------------------------------------------
; ScreenSaveBright                                                                          $03E18A
;
; Control call $4302: writes the brightness to byte $80 of the parameter RAM. ScreenOpen reads it at
; the next start.
;
; In:    A2.L  the variables of the driver
; Out:   none. The routine ignores the result of WriteXPRam
; Uses:  D0
; Name:  ours
;---------------------------------------------------------------------------------------------------
ScreenSaveBright:
        MOVEM.L   A0-A1,-(SP)
        SUBQ.W    #2,SP                         ; space for the byte
        MOVEA.L   SP,A0
        MOVE.W    setValue(A2),D0
        MOVE.B    D0,(A0)
        MOVE.L    #scPRAMByte,D0
        _WriteXPRam
        ADDQ.L    #2,SP
        MOVEM.L   (SP)+,A0-A1
        RTS

;---------------------------------------------------------------------------------------------------
; ScreenOff                                                                                 $03E1A6
;
; Control call $4303: sets the bit for 'screen off'. The hardware of the Classic does not use this
; bit. The control panel Brightness on the ROM disk makes this call if the
; user selects a brightness less than 80. For 80 and more it makes the call $4304.
;
; Out:   none
; Uses:  A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
ScreenOff:
        MOVEA.L   VIA,A3
        BSET      #scBlank,vBufA(A3)
        RTS

;---------------------------------------------------------------------------------------------------
; ScreenOn                                                                                  $03E1B2
;
; Control call $4304: clears the bit for 'screen off'.
;
; Out:   none
; Uses:  A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
ScreenOn:
        MOVEA.L   VIA,A3
        BCLR      #scBlank,vBufA(A3)
        RTS
