; MYROM.s
; ROM header, reset entry, and hardware init (VIA, SCC, IWM, screen)
; $000000-$00059A
;
; RESET reads the first two longs while the ROM is overlaid at address 0. The first long, $28BA4E50,
; is the checksum of the 64K ROM, and the 68000 takes it as the initial SSP. The second long is
; $0040002A. The first fetch in the $400000 range drops the overlay, and that address is the test-ROM
; check below. Byte 8 is the machine type, 0. Byte 9 is the ROM version, $69. Three BRA.W instructions
; follow: the cold start, the disk path that ejects, and the phase-line read.
;
; The cold start samples three words at $F00000, sets up the VIA at $EFE1FE and the IWM at $DFE1FF,
; and beeps. A3 is $600000 until the overlay bit is cleared, and the screen buffer during that time
; is $7A700 bytes above A3. A failed test saves the registers at $67FC80 and draws the Sad Mac
; through CritErr. A test ROM whose first word is $AA55 at $F80000 is entered instead of the cold start.
;
; After the RAM test the file installs the exception vectors, sizes the RAM, and unpacks the trap
; table. The table at mnStackSize ($0400) has 512 words. Each word is a handler's offset from
; ROMBase, divided by 2. DISPATCH_READ_BYTE is the packed-table decoder. A byte with bit 7 clear
; is completed by the next byte into an absolute table word. A byte with bit 7 set adds its low 7
; bits to the previous word. A byte of $80 adds nothing and leaves that slot on Unimplemented. A
; stored word of 0 ends the table.
;
; InitSCC and InitIOMgr live in BootData.s. This file then opens a port at $FE00, draws the happy
; Mac, and reads the boot blocks.
;
; Doc:   Inside Macintosh Vol III, the startup sequence. Guide to the Macintosh Family Hardware, for the overlay, the VIA, the IWM and the SCC
; Apple: the 1994 StartInit.a is a later start and differs

VECTORS_CONT:
        DC.W      $28BA,$4E50,$0040,$002A,$0069 ; checksum, reset PC $0040002A, type 0, version $69
        BRA.W     COLD_START
        BRA.W     BOOT_READ_SETUP_RETRY        ; header entry: eject and try the disk again
        BRA.W     READ_PHASE_LINES
TEST_MODE_ENTRY:
        MOVE.B    D0,(A0)                      ; one-byte entry used by a test fixture

;---------------------------------------------------------------------------------------------------
; MEMTEST_LOOP                                                                              $000018
;
; Runs ADDRLINE_TEST once, then subtracts one from SP and repeats until SP is 0. A hardware reset
; begins at the test-ROM check, the instruction after this loop.
;
; In:    SP  number of passes. A3  RAM base. A6 is set here
; Out:   falls into the test-ROM check. Z clear from the test goes to CritErr
; Uses:  D0-D7, A0-A2, A4-A6, and what the RAM test uses
;---------------------------------------------------------------------------------------------------
MEMTEST_LOOP:
        LEA       MEMTEST_LOOP_RET(PC),A6
        BRA.W     ADDRLINE_TEST
MEMTEST_LOOP_RET:
        BNE.W     CritErr
        SUBQ.L    #1,SP
        MOVE.L    SP,D0
        BNE.S     MEMTEST_LOOP
        MOVEM.L   ($00F80000).L,D0/A0          ; signature word, then the entry address
        CMPI.W    #$AA55,D0
        BNE.S     COLD_START
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; READ_PHASE_LINES                                                                          $00003A
;
; Reads three words from $F00000 into D0-D2 and returns through A5.
;
; In:    A5  return
; Out:   D0-D2  the three phase words
;---------------------------------------------------------------------------------------------------
READ_PHASE_LINES:
        MOVEM.W   ($00F00000).L,D0-D2
        JMP       (A5)

;---------------------------------------------------------------------------------------------------
; COLD_START                                                                                $000044
;
; Masks interrupts and samples the phase lines. The low bit of each word is summed. When that sum
; is greater than 1, one extra word is read from the SCC at $9FFFF8.
;
; Out:   does not return; continues at the screen clear
; Uses:  D0-D2, D7, A5, A6
;---------------------------------------------------------------------------------------------------
COLD_START:
        MOVE.W    #$2700,SR                    ; supervisor, interrupts masked
        LEA       PHASE_TIMING_INIT(PC),A5
        BRA.S     READ_PHASE_LINES
PHASE_TIMING_INIT:
        MOVEQ     #1,D7
        LEA       ($009FFFF8).L,A6             ; SCC control read, channel B
        MOVE.B    D7,(A6)
        AND.W     D7,D0
        AND.W     D7,D1
        AND.W     D7,D2
        ADD.W     D2,D0
        ADD.W     D1,D0
        SUBQ.W    #1,D0
        BLE.S     SCREEN_BUF_INIT
        TST.W     (A6)                         ; one more SCC access when two or three low bits were set

;---------------------------------------------------------------------------------------------------
; SCREEN_BUF_INIT                                                                           $000068
;
; A3 stays $600000 until the overlay is switched off. The screen buffer is $67A700, which is
; $7A700 above that. EraseScrnBuff returns through A6.
;---------------------------------------------------------------------------------------------------
SCREEN_BUF_INIT:
        MOVEA.L   #$600000,A3
        MOVEA.L   #$67A700,A2
        LEA       VIA_INIT(PC),A6
        BRA.W     EraseScrnBuff

;---------------------------------------------------------------------------------------------------
; VIA_INIT                                                                                  $00007C
;
; A5 is the VIA at $EFE1FE. vBufA gets $7B: sound volume 3, main sound buffer, overlay on, disk
; SEL high. vDIRA gets $7F, so PA0-PA6 are outputs and PA7 (SCC W/REQ) is an input. Port B is
; written with $07, which drives the RTC data, clock and enable lines high. vDIRB gets $87, so
; those three lines and PB7 (sound enable) are outputs, and PB3-PB6 (the mouse) stay inputs.
; vIER gets $82, which enables the CA1 interrupt, vertical blanking. vPCR is cleared. D3 is 40,
; the beep length in vertical blanks.
;
; Uses:  A5, D3, A6
; Doc:   Guide to the Macintosh Family Hardware, the VIA
;---------------------------------------------------------------------------------------------------
VIA_INIT:
        MOVEA.L   #$EFE1FE,A5
        MOVE.B    #$7B,vBufA(A5)               ; volume 3, overlay still on
        MOVE.B    #$7F,vDIRA(A5)               ; PA0-PA6 out, PA7 (SCC W/REQ) in
        MOVE.B    #7,(A5)                      ; vBufB: RTC data, clock and enable high
        MOVE.B    #$87,vDIRB(A5)               ; PB0-PB2 and PB7 out; mouse bits in
        MOVE.B    #$82,vIER(A5)                ; set the CA1 (vertical blanking) enable
        CLR.B     vPCR(A5)
        MOVEQ     #40,D3
        LEA       IWM_INIT(PC),A6
        BRA.W     BootBeep

;---------------------------------------------------------------------------------------------------
; IWM_INIT                                                                                  $0000AC
;
; A0 is the IWM at $DFE1FF. The loop turns the motor off, selects the status register, and waits
; until status bit 5 is clear (no drive enable still active). Bits 0-4 of the status must read
; back as $1F. Until they do, $1F is written to the mode register. q6L then selects the read-data
; register. A4 becomes 1, the checksum phase, and the ROM checksum runs.
;
; Out:   Z clear from either test goes to CritErr. Z set continues at RAM_FILL_INIT
; Uses:  D0, D2, A0, A4, A6
; Doc:   Guide to the Macintosh Family Hardware, the IWM
;---------------------------------------------------------------------------------------------------
IWM_INIT:
        MOVEA.L   #$DFE1FF,A0
        MOVEQ     #31,D0                       ; mode $1F
IWM_INIT_LOOP:
        TST.B     mtrOff(A0)                   ; motor off, drive enables released
        TST.B     q6H(A0)                      ; L6 = 1
        MOVE.B    q7L(A0),D2                   ; L7 = 0: status register
        BTST.B    #5,D2
        BNE.S     IWM_INIT_LOOP                ; enable still active
        AND.B     D0,D2
        CMP.B     D0,D2                        ; status bits 0-4 are the mode
        BEQ.S     IWM_INIT_DONE
        MOVE.B    D0,q7H(A0)                   ; write the mode register
        TST.B     q7L(A0)
        BRA.S     IWM_INIT_LOOP
IWM_INIT_DONE:
        TST.B     q6L(A0)                      ; L6 = 0: read-data register
        SUBA.L    A4,A4
        ADDQ.W    #1,A4                        ; phase 1, the checksum
        LEA       BOOT_MEMTEST_PHASE1_RET(PC),A6
        BRA.W     ChecksumRomAndTestMemory
BOOT_MEMTEST_PHASE1_RET:
        BNE.S     CritErr
        LEA       BOOT_MEMTEST_PHASE2_RET(PC),A6
        BRA.W     ADDRLINE_TEST
BOOT_MEMTEST_PHASE2_RET:
        BEQ.W     RAM_FILL_INIT

;---------------------------------------------------------------------------------------------------
; CritErr                                                                                   $0000F4
;
; Sad Mac. The sixteen registers are saved at $67FC80, in the RAM window at $600000. The IWM
; motor-off address is read so the drives drop. The screen at offset $7A700 is erased, ShowSadMac
; draws the icon, and the error code is painted under it. A4 is the phase word and D1 is the
; other half. Six hex digits are drawn: the four digits of A4 and the high byte of D1. Each digit
; is three bytes from DT_HEX_FONT. D1 in the draw loop is $C3, ORed into every screen byte.
; Interrupts stay masked and DEAD_MAC_BLINK writes the counter forever.
;
; In:    A4  phase code. D1  low half of the code shown. A3  RAM base
; Out:   does not return
; Uses:  D0-D5, A1, A2, A5, A6
;---------------------------------------------------------------------------------------------------
CritErr:
        MOVEM.L   D0-D7/A0-A7,($0067FC80).L
        TST.B     ($00DFF1FF).L                ; IWM motor off
        LEA       ($0007A700).L,A2
        ADDA.L    A3,A2
        LEA       SADMAC_SCRN_READY(PC),A6
        BRA.W     EraseScrnBuff
SADMAC_SCRN_READY:
        MOVE.W    A4,D0
        LEA       SADMAC_DRAW_CODE(PC),A5
        BRA.W     ShowSadMac
SADMAC_DRAW_CODE:
        SWAP      D0                           ; A4 in the high word
        MOVE.W    D1,D0
        LSL.L     #$8,D0                       ; six digits: A4, then the high byte of D1
        MOVEA.L   #$7D3DD,A2
        ADDA.L    A3,A2
        MOVEQ     #5,D4                        ; six digits
HEX_DIGIT_LOOP:
        ROL.L     #$4,D0
        MOVE.W    D0,D5
        ANDI.W    #$000F,D5
        MULU.W    #3,D5                        ; three bytes per glyph
        LEA       DT_HEX_FONT(PC,D5.W),A1
        MOVEQ     #-61,D1                      ; $C3, the background bits
        MOVEQ     #2,D3
GLYPH_DRAW_LOOP:
        MOVE.B    (A1),D5
        LSR.W     #2,D5
        OR.W      D1,D5
        MOVE.B    D5,(A2)
        ADDA.W    #$0040,A2                    ; next screen row
        MOVE.B    (A1)+,D5
        LSL.W     #2,D5
        OR.W      D1,D5
        MOVE.B    D5,(A2)
        ADDA.W    #$0040,A2
        DBF       D3,GLYPH_DRAW_LOOP           ; three bytes, six rows
        SUBA.W    #$017F,A2                    ; back up six rows, one byte to the right
        DBF       D4,HEX_DIGIT_LOOP
        ADDA.W    #$01FC,A2                    ; the byte the blink loop flashes
        MOVE.W    #$2700,SR
DEAD_MAC_BLINK:
        ADDQ.L    #1,D0
        SWAP      D0
        MOVE.B    D0,(A2)
        MOVE.B    (A2),1(A2)
        SWAP      D0
        BRA.S     DEAD_MAC_BLINK
DT_HEX_FONT:
        DC.W      $9642,$69B3,$BBB1,$96ED,$B00E,$9E69,$6660,$EE07
        DC.W      $1E69,$8716,$690E,$DDBB,$9696,$6996,$68E1,$9660
        DC.W      $6616,$1661,$8777,$7816,$6661,$0717,$7007,$1777

;---------------------------------------------------------------------------------------------------
; GenExcps                                                                                  $0001AA
;
; Eleven BSR.S instructions, then the interrupt entry. ToDeepShit divides the BSR return address
; minus GenExcps by two. The bus error is 1, the address error is 2, and each following BSR is the
; next number, through 11 for the unassigned entry. IRQexception discards the status word of the
; interrupt frame and its BSR returns 13, dsIrqErr. The vector install points vectors 2 through 11
; at these BSRs one by one, vectors 12 through 24 and 32 through 63 at the unassigned BSR, and the
; seven autovector slots at IRQexception.
;---------------------------------------------------------------------------------------------------
GenExcps:
        BSR.S     ToDeepShit                   ; 1 bus error
EXCPT_ADDR_ERR:
        BSR.S     ToDeepShit                   ; 2 address error
EXCPT_ILLEGAL_INST:
        BSR.S     ToDeepShit                   ; 3 illegal instruction
EXCPT_ZERO_DIVIDE:
        BSR.S     ToDeepShit                   ; 4 divide by zero
EXCPT_CHK:
        BSR.S     ToDeepShit                   ; 5 CHK
EXCPT_TRAPV:
        BSR.S     ToDeepShit                   ; 6 TRAPV
EXCPT_PRIVILEGE:
        BSR.S     ToDeepShit                   ; 7 privilege violation
EXCPT_TRACE:
        BSR.S     ToDeepShit                   ; 8 trace
EXCPT_LINE_1010:
        BSR.S     ToDeepShit                   ; 9 line 1010
EXCPT_LINE_1111:
        BSR.S     ToDeepShit                   ; 10 line 1111
EXCPT_UNASSIGNED:
        BSR.S     ToDeepShit                   ; 11 unassigned
IRQexception:
        ADDQ.W    #2,SP                        ; drop the stacked status word
        BSR.S     ToDeepShit                   ; 13 interrupt

;---------------------------------------------------------------------------------------------------
; EraseScrnBuff                                                                             $0001C4
;
; Fills the buffer at A2 with $FFFFFFFF. D2 is $157F, so DBF stores 5504 longs, 22016 bytes.
;
; In:    A2  first byte. A6  return
; Uses:  D2, D3, A2
;---------------------------------------------------------------------------------------------------
EraseScrnBuff:
        MOVEQ     #-1,D3
        MOVE.W    #$157F,D2                    ; 5504 longs, 22016 bytes
ERASE_SCRN_LOOP:
        MOVE.L    D3,(A2)+
        DBF       D2,ERASE_SCRN_LOOP
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; ToDeepShit                                                                                $0001D2
;
; Exception entry after the vectors are live at address 0. The registers go to $7FC80. The motor
; is turned off. D0 becomes the exception number described at GenExcps, and SysErr2 continues.
;
; In:    the BSR return address on the stack
; Out:   does not return
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
ToDeepShit:
        MOVEM.L   D0-D7/A0-A7,($0007FC80).L
        TST.B     ($00DFF1FF).L                ; IWM motor off
        LEA       GenExcps(PC),A0
        MOVE.L    (SP)+,D0
        SUB.L     A0,D0
        LSR.W     #1,D0
        BRA.W     SysErr2

;---------------------------------------------------------------------------------------------------
; BootBeep                                                                                  $0001EE
;
; Plays the boot tone for D3 vertical blanks. PB7 is cleared, which enables the sound. Samples
; are the high byte of each word at $7FD00 plus A3. The long $FA40C006 supplies four sample bytes.
; Each byte is stored 20 times, and that group runs 5 times. A short filter rewrites the start of
; the buffer, then the filtered bytes are copied forward to fill it.
;
; vIFR bit 1 is the CA1 vertical-blanking flag. The wait clears it by writing $02. At the end PB7
; is set and the sound stops. Return is through A6.
;
; In:    D3  number of blanks. A3  RAM base. A6  return
; Uses:  D0-D2, A0, A1, A4, A5
; Doc:   Inside Macintosh Vol II, the sound buffer: the sample is the high byte of each word
;---------------------------------------------------------------------------------------------------
BootBeep:
        MOVEA.L   #$EFE1FE,A5
        BCLR.B    #7,(A5)                      ; PB7 clear: sound on
        LEA       ($0007FD00).L,A0
        ADDA.L    A3,A0
        MOVEA.L   A0,A4
        MOVEQ     #4,D0                        ; five passes over the four sample bytes
BEEP_FILL_REPEAT:
        MOVE.L    #$FA40C006,D1
BEEP_FILL_CYCLE:
        MOVEQ     #19,D2                       ; 20 copies of this byte
BEEP_WRITE_SAMPLE:
        MOVE.B    D1,(A0)                      ; high byte is the sample
        ADDQ.W    #2,A0
        SUBQ.W    #1,D2
        BNE.S     BEEP_WRITE_SAMPLE
        LSR.L     #$8,D1
        BNE.S     BEEP_FILL_CYCLE
        DBF       D0,BEEP_FILL_REPEAT
BEEP_SMOOTH_FILTER:
        MOVEA.L   A4,A0
        LEA       $92(A0),A1
        MOVEQ     #73,D0
BEEP_FIR_LOOP:
        MOVE.B    (A1),D2
        ADDQ.W    #4,A1
        MOVE.B    (A1),D1
        ADD.W     D1,D2
        SUBQ.W    #2,A1
        MOVE.B    (A1),D1
        ADD.W     D1,D2
        ADD.W     D1,D2                        ; center sample weighed twice
        ADDQ.W    #3,D2
        ASR.W     #2,D2
        MOVE.B    D2,(A0)
        ADDQ.W    #2,A0
        DBF       D0,BEEP_FIR_LOOP
        MOVE.W    #$0127,D0
BEEP_EXTEND_LOOP:
        MOVE.B    -$4A(A0),(A0)                ; repeat an earlier filtered sample
        ADDQ.W    #2,A0
        DBF       D0,BEEP_EXTEND_LOOP
        MOVE.W    #$157C,D0
BEEP_POLL_T1_LOOP:
        BTST.B    #1,vIFR(A5)                  ; CA1, vertical blanking
        DBNE      D0,BEEP_POLL_T1_LOOP
        MOVE.B    #2,vIFR(A5)                  ; clear the CA1 flag
        DBF       D3,BEEP_SMOOTH_FILTER
        BSET.B    #7,(A5)                      ; PB7 set: sound off
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; RAM_FILL_INIT                                                                             $00026C
;
; Writes $20000 longs of $FFFFFFFF from A3, which is 512 KB at $600000. The exception vectors are
; then stored at A3+8, as GenExcps describes. Port A is written with $68 at $EFFFFE. Bit 4 of that
; value is clear, so the overlay comes off and the RAM appears at address 0. SP is set to $FC00
; and A3 becomes 0.
;
; The long at $7FFFC is cleared. When that clear shows through at $1FFFC the machine has 128K and
; MemTop is $20000. Otherwise MemTop is $80000. SoundBase is MemTop minus $300. BufPtr, which is
; also the screen, is $5600 below SoundBase. $5600 is the 22016-byte screen.
;
; Out:   MemTop, SoundBase, BufPtr, VIA, IWM, and the vectors
; Uses:  D0, D1, A0-A2
;---------------------------------------------------------------------------------------------------
RAM_FILL_INIT:
        MOVEA.L   A3,A0
        MOVEQ     #-1,D1
        MOVEQ     #2,D0
        SWAP      D0                           ; $20000 longs
RAM_FILL_LOOP:
        MOVE.L    D1,(A0)+
        SUBQ.L    #1,D0
        BNE.S     RAM_FILL_LOOP
        MOVEA.L   A3,A0
        ADDQ.L    #8,A0                        ; vector 2, bus error
        LEA       GenExcps(PC),A1
        MOVEQ     #9,D0                        ; vectors 2 through 11
VECLOOP_UNIQUE:
        MOVE.L    A1,(A0)+
        ADDQ.L    #2,A1
        DBF       D0,VECLOOP_UNIQUE
        MOVEQ     #12,D0                       ; vectors 12 through 24
VECLOOP_UNASSIGNED:
        MOVE.L    A1,(A0)+
        DBF       D0,VECLOOP_UNASSIGNED
        LEA       IRQexception(PC),A2
        MOVEQ     #6,D0                        ; vectors 25 through 31
VECLOOP_IRQ:
        MOVE.L    A2,(A0)+
        DBF       D0,VECLOOP_IRQ
        MOVEQ     #31,D0                       ; vectors 32 through 63
VECLOOP_TRAP:
        MOVE.L    A1,(A0)+
        DBF       D0,VECLOOP_TRAP
        MOVE.B    #$68,($00EFFFFE).L           ; vBufA: overlay bit clear, RAM at address 0
        MOVEA.L   #$FC00,SP
        SUBA.L    A3,A3
        CLR.L     DSAlertTab
        MOVE.L    #$10001,OneOne
        MOVEQ     #-1,D0
        MOVE.L    D0,MinusOne
        MOVE.L    #$400000,ROMBase
        CLR.L     PollProc
        MOVE.L    #$7FD01,PWMBuf2
        LEA       ($0007FFFC).L,A0
        LEA       ($0001FFFC).L,A1
        CLR.L     (A0)+                        ; $80000 on a 512K machine, or the 128K mirror
        TST.L     (A1)+
        BNE.S     INIT_MEMORY_MAP              ; $1FFFC still $FFFFFFFF: 512K, MemTop $80000
        MOVEA.L   A1,A0                        ; the clear echoed at $1FFFC: 128K, MemTop $20000
INIT_MEMORY_MAP:
        MOVE.L    A0,MemTop
        SUBA.W    #$0300,A0
        MOVE.L    A0,SoundBase
        SUBA.W    #$5600,A0                    ; 22016-byte screen
        MOVE.L    A0,BufPtr
        CLR.L     StkLowPt
        MOVE.L    #$EFE1FE,VIA
        MOVE.L    #$DFE1FF,IWM
        LEA       INSTDISP_TAIL_PADDING(PC),A0
        LEA       JFetch,A1
        MOVEQ     #2,D1                        ; three jump vectors
        BSR.W     JmpTblInit
        CLR.L     DskVerify
        CLR.W     SysEvtMask
        CLR.L     JKybdTask
        LEA       VBLQueue,A1
        JSR       InitQueuePrim(PC)
        CLR.L     Ticks
        CLR.L     MBTicks
        MOVE.B    ($00EFE1FE).L,D0             ; vBufB
        ASL.B     #4,D0                        ; PB3, the mouse button, into the sign bit
        MOVE.B    D0,MBState
        LEA       GrafBegin,A0
        LEA       WWExist,A1
CLEAR_QD_GLOBALS:
        CLR.W     (A0)+                        ; GrafBegin through the word before WWExist
        CMPA.L    A1,A0
        BLT.S     CLEAR_QD_GLOBALS
        MOVE.L    BufPtr,ScrnBase
        MOVE.L    #$F000F,D0                   ; v = 15, h = 15
        LEA       MTemp,A0
        MOVE.L    D0,(A0)+                     ; MTemp
        MOVE.L    D0,(A0)+                     ; RawMouse
        MOVE.L    D0,(A0)+                     ; Mouse
        MOVE.L    #$10002,(A0)+                ; CrsrPin top 1, left 2
        MOVE.L    #$15401FE,(A0)               ; bottom 340, right 510
        LEA       CrsrVBLTask(PC),A0
        MOVE.L    A0,-(A1)                     ; VBL task record under WWExist
        MOVE.W    #6,-(A1)                     ; vblCount
        LEA       DT_mCRSRCore(PC),A0
        LEA       JHideCursor,A1
        MOVEQ     #7,D1                        ; eight cursor routines
        BSR.W     JmpTblInit
        MOVEQ     #-1,D0
        MOVE.W    D0,CrsrNew
        MOVE.L    D0,MouseMask
        LEA       Lvl1DT,A0
        LEA       ONESEC_DONE(PC),A1           ; an RTS, the default VIA slot
        MOVEA.L   A0,A2
        MOVEQ     #15,D0
FILL_LVL1DT_LOOP:
        MOVE.L    A1,(A0)+
        DBF       D0,FILL_LVL1DT_LOOP
        LEA       OneSecInt_VIA(PC),A0
        MOVE.L    A0,(A2)+                     ; one-second slot
        LEA       VBLInt_VIA(PC),A0
        MOVE.L    A0,(A2)                      ; vertical-blanking slot
        LEA       AutoInt1,A2
        LEA       Lvl1Int_VIA(PC),A0
        MOVE.L    A0,(A2)+                     ; level-1 autovector
        LEA       Lvl2Int_SCC(PC),A0
        MOVE.L    A0,(A2)+                     ; level-2 autovector, the SCC
        LEA       Spurious_IntVIAandSCC(PC),A0
        MOVE.L    A0,(A2)                      ; the next vector, a bare RTE
        LEA       ExtStsDT,A2
        MOVE.L    A1,(A2)+
        LEA       SCCInt_BChng_MouseV(PC),A0
        MOVE.L    A0,(A2)+                     ; channel B external status: mouse vertical
        MOVE.L    A1,(A2)+
        LEA       SCCInt_AChng_MouseH(PC),A0
        MOVE.L    A0,(A2)                      ; channel A external status: mouse horizontal
        LEA       Lvl2DT+4,A2
        LEA       ExtBInt_StatusChngSCC(PC),A0
        MOVE.L    A0,(A2)
        LEA       ExtAInt_StatusChngSCC(PC),A0
        MOVE.L    A0,$10(A2)                   ; channel A slot, four longs higher
        JSR       InitUtil(PC)
        BTST.B    #3,PCDeskPat
        SNE.B     ($08D3).W                    ; mouse-scaling byte, $FF when bit 3 is set

;---------------------------------------------------------------------------------------------------
; Trap dispatch table                                                                       $00040A
;
; mnStackSize ($0400) receives 512 words. The value stored first is the offset of Unimplemented
; from ROMBase, divided by 2. DISPATCH_READ_BYTE then overlays the packed table. Bit 7 clear: the
; next byte completes an absolute table word. Bit 7 set: add the low 7 bits to the previous word.
; $80 skips the slot, so it stays Unimplemented. A word of 0 ends the table. The line-1010 vector
; at ($0028).W receives EMT1010_TrapDispatch.
;
; Uses:  D0-D2, A0, A1
;---------------------------------------------------------------------------------------------------
        LEA       mnStackSize,A1
        LEA       Unimplemented(PC),A0
        SUBA.L    ROMBase,A0
        MOVE.L    A0,D0
        LSR.W     #1,D0
        MOVEA.L   A1,A0
        MOVE.W    #$01FF,D1                    ; 512 words
DISPATCH_FILL_LOOP:
        MOVE.W    D0,(A0)+
        DBF       D1,DISPATCH_FILL_LOOP
        LEA       DispatchOverrideTable(PC),A0
        MOVEQ     #0,D2
DISPATCH_READ_BYTE:
        MOVE.B    (A0)+,D0
        BMI.S     DISPATCH_ADJUST              ; bit 7 set: a delta, or $80 to skip
        ASL.W     #8,D0
        MOVE.B    (A0)+,D0                     ; bit 7 clear: the next byte finishes the word
DISPATCH_STORE:
        MOVE.W    D0,D2
        BEQ.S     DISPATCH_DONE                ; a stored 0 ends the table
        MOVE.W    D0,(A1)
DISPATCH_ADVANCE:
        ADDQ.W    #2,A1
        BRA.S     DISPATCH_READ_BYTE
DISPATCH_ADJUST:
        ANDI.W    #$007F,D0
        BEQ.S     DISPATCH_ADVANCE             ; $80: leave this slot on Unimplemented
        ADD.W     D2,D0
        BRA.S     DISPATCH_STORE
DISPATCH_DONE:
        LEA       EMT1010_TrapDispatch(PC),A0
        MOVE.L    A0,($0028).W                 ; line-1010 vector
        JSR       InitMemMgr(PC)
        BSR.W     InitSCC
        JSR       InitKeyboard(PC)
        BSR.W     InitIOMgr
        MOVE.W    #$2000,SR                    ; supervisor, interrupts enabled

;---------------------------------------------------------------------------------------------------
; Boot screen                                                                               $000464
;
; _InitGraf takes the globals under SP. _OpenPort opens the port at $FE00, and A2 is that port.
; _SetCursor, _PaintRect and _FillRoundRect receive pointers $6C, $74 and $18 bytes below the port.
; The happy Mac is drawn, then SHOW_QMARK puts the question mark on the disk icon.
;
; MBState positive means port B bit 3 was 0, so the mouse button is down, and the disk is ejected.
; With the button up, the boot blocks are read. Drive 1 is used, or drive 2 when bit 4 of
; PCDeskPat is set. D3 starts at 3 and is the mask later XORed into the drive number.
;---------------------------------------------------------------------------------------------------
        LEA       $190(SP),A5
        PEA       -4(A5)
        _InitGraf
        PEA       ($0000FE00).L
        _OpenPort
        MOVEA.L   (A5),A2                      ; the port at $FE00
        PEA       -$6C(A2)
        _SetCursor
        PEA       -$74(A2)
        MOVE.L    (SP),-(SP)
        _PaintRect
        MOVE.L    #$100010,-(SP)               ; oval 16 by 16
        PEA       -$18(A2)
        _FillRoundRect
        _HideCursor
        SUBA.L    A3,A3
        LEA       SHOW_QMARK(PC),A5
        BRA.W     ShowHappyMac
SHOW_QMARK:
        _ShowCursor
        LEA       DT_mQMark(PC),A0
        MOVE.L    A0,D7
        MOVEQ     #1,D6                        ; internal drive
        BTST.B    #4,PCDeskPat
        BEQ.S     SHOW_QMARK_OK
        ADDQ.W    #1,D6                        ; bit 4 set: external drive
SHOW_QMARK_OK:
        MOVEQ     #3,D3                        ; toggles the drive number
        MOVEQ     #0,D4
        TST.B     MBState
        BPL.S     BOOT_READ_SETUP_RETRY        ; button down: eject

;---------------------------------------------------------------------------------------------------
; BOOT_READ_SETUP                                                                           $0004BC
;
; Reads $400 bytes from the start of the disk into $10000, through .Sony (refNum -5). BootDrive
; is D6. A result of 0 checks for the word $4C4B, the characters LK. offLinErr ($FFBF, -65) tries
; the same drive again. noDriveErr ($FFC0, -64) XORs D3 into D6 once and then clears D3, so the
; drive number changes for the retries that follow. Any other error ejects.
;
; On the LK word, the address just past it is pushed and the happy Mac is drawn. The RTS at
; BOOT_READ_DONE continues at that boot-block code.
;
; The retry loop shifts D4 and draws the disk. When the bit shifted out is set, D7 is cleared and
; the overlay is erased. The eject path sets D5 to 8 and the overlay to the X. After D5 reaches 0
; the overlay becomes the question mark again. Each pass XORs D3 into the drive number.
;
; Uses:  D0, D3-D7, A0, A1
; Doc:   Inside Macintosh Vol II, The Device Manager and the disk driver
;---------------------------------------------------------------------------------------------------
BOOT_READ_SETUP:
        MOVEA.L   SP,A0
        MOVE.W    #$FFFB,ioRefNum(A0)          ; -5, .Sony
        MOVE.W    #1,ioPosMode(A0)             ; from the start
        CLR.L     ioPosOffset(A0)
        MOVEA.L   #$10000,A1
        MOVE.L    A1,ioBuffer(A0)
        MOVE.L    #$400,ioReqCount(A0)
        MOVE.W    D6,ioVRefNum(A0)
        MOVE.W    D6,BootDrive
        _Read
        BEQ.W     BOOT_READ_OK
        CMPI.W    #$FFBF,D0                    ; offLinErr, -65
        BEQ.S     BOOT_RETRY
        CMPI.W    #$FFC0,D0                    ; noDriveErr, -64
        BNE.S     BOOT_READ_SETUP_RETRY
        EOR.W     D3,D6
        MOVEQ     #0,D3                        ; further passes keep this drive
        BRA.S     BOOT_RETRY
BOOT_READ_SETUP_RETRY:
        MOVEA.L   SP,A0
        MOVE.W    #$FFFB,ioRefNum(A0)
        MOVE.W    #7,csCode(A0)                ; eject
        MOVE.W    D6,ioVRefNum(A0)
        _Control
        LEA       DT_mXMark(PC),A0
        MOVE.L    A0,D7
        MOVEQ     #8,D5
BOOT_RETRY:
        MOVEM.L   D3-D7,-(SP)
        LSR.W     #1,D4
        BCC.S     BOOT_DRAW_ICON
        MOVEQ     #0,D7                        ; carry set: draw the disk with no overlay
BOOT_DRAW_ICON:
        BSR.S     PlotDisk
        MOVEM.L   (SP)+,D3-D7
        MOVEQ     #4,D0
        SWAP      D0
ANIM_DELAY_LOOP:
        SUBQ.L    #1,D0
        BNE.S     ANIM_DELAY_LOOP
        ADDQ.W    #1,D4
        SUBQ.W    #1,D5
        BNE.S     NEXT_BOOT_ATTEMPT
        LEA       DT_mQMark(PC),A0
        MOVE.L    A0,D7
NEXT_BOOT_ATTEMPT:
        EOR.W     D3,D6
        BRA.W     BOOT_READ_SETUP
BOOT_READ_OK:
        CMPI.W    #$4C4B,(A1)+                 ; 'LK'
        BNE.S     BOOT_READ_SETUP_RETRY
        MOVE.L    A1,-(SP)                     ; the first word of the boot-block code
        _HideCursor
        LEA       BOOT_READ_DONE(PC),A5
        BRA.W     ShowHappyMac
BOOT_READ_DONE:
        RTS

;---------------------------------------------------------------------------------------------------
; PlotDisk                                                                                  $00055A
;
; Waits until Ticks changes, then draws the disk icon at screen offset $7CB5E. When D7 is not 0
; it is a 15-row overlay (the question mark or the X) drawn at $7CF1F through PUTSYMBOL_LOOP.
;
; In:    D7  overlay bitmap, or 0. A3  RAM base
; Uses:  D0, D2, A2, A4, A6
;---------------------------------------------------------------------------------------------------
PlotDisk:
        _HideCursor
        MOVE.L    Ticks,D0
PLOTDISK_VBL_WAIT:
        CMP.L     Ticks,D0
        BEQ.S     PLOTDISK_VBL_WAIT
        LEA       ICON_DISK(PC),A4
        MOVEA.L   #$7CB5E,A2
        LEA       DEVICE_LOOP_RETURN(PC),A6
        BRA.W     PUTICON_REBASE
DEVICE_LOOP_RETURN:
        TST.W     D7
        BEQ.S     ICON_DRAW_DONE
        MOVEA.L   #$7CF1F,A2
        MOVEA.L   D7,A4
        ADDA.L    A3,A2
        MOVEQ     #14,D2                       ; 15 rows
        LEA       ICON_DRAW_DONE(PC),A6
        BRA.W     PUTSYMBOL_LOOP
ICON_DRAW_DONE:
        _ShowCursor
        RTS

;---------------------------------------------------------------------------------------------------
; Unimplemented                                                                             $000594
;
; Default A-line trap. 12 is dsCoreErr.
;
; In:    the A-line frame
; Out:   does not return to the trap
;---------------------------------------------------------------------------------------------------
Unimplemented:
        MOVEQ     #12,D0                       ; dsCoreErr
        BRA.W     SysError
