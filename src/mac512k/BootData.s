; BootData.s
; SCC reset table, jump-table expander, and the ROM drivers' install
; $00059A-$00067A
;
; InitSCC writes the Z8530 table below. JmpTblInit turns a list of word offsets into absolute
; addresses. InitIOMgr allocates the unit table and installs the six ROM drivers.
;
; Doc:   Inside Macintosh Vol II, The Device Manager. Zilog Z8530 SCC Technical Manual, write registers.
; Apple: the 1994 InitSCC.a and InitIOMgr.a are later code and differ

;---------------------------------------------------------------------------------------------------
; DT_SCC_INIT_DATA                                                                          $00059A
;
; Pairs of (register, value), written as raw bytes. The first 16 bytes go to channel B and the next
; 16 to channel A.
;
; Channel B: WR9 $40 resets channel B. WR4 $4C is the x16 clock, 2 stop bits, parity off. WR2 $00
; is the interrupt vector. WR3 $C0 is 8 bits per character with the receiver off. WR15 $08 enables
; the DCD external-status interrupt. WR0 $10 resets external status, and it is sent twice. WR1 $01
; enables that interrupt.
;
; Channel A: WR9 $80 resets channel A. WR4, WR3, WR15, the two WR0 bytes and WR1 repeat the channel B
; values. The last pair, WR9 $0A, sets the master interrupt enable and the no-vector bit.
;---------------------------------------------------------------------------------------------------
DT_SCC_INIT_DATA:
        DC.W      $0940,$044C,$0200,$03C0,$0F08,$0010,$0010,$0101
        DC.W      $0980,$044C,$03C0,$0F08,$0010,$0010,$0101,$090A

;---------------------------------------------------------------------------------------------------
; InitSCC                                                                                   $0005BA
;
; Stores the SCC addresses and writes DT_SCC_INIT_DATA. SCCWr is the control write of channel B,
; $BFFFF9. SCCRd is the control read, $9FFFF8. Channel A is two bytes higher.
;
; Out:   SCCWr, SCCRd
; Uses:  D1, D2, A0-A2
;---------------------------------------------------------------------------------------------------
InitSCC:
        MOVEA.L   #$BFFFF9,A0                  ; channel B control write
        MOVEA.L   #$9FFFF8,A1                  ; channel B control read
        MOVE.L    A0,SCCWr
        MOVE.L    A1,SCCRd
        LEA       DT_SCC_INIT_DATA(PC),A2
        MOVEQ     #16,D1                       ; 16 bytes: the DBF below counts this many stores
        BSR.S     SCC_WRITE_REGS
        ADDQ.L    #2,A0                        ; channel A control write
        ADDQ.L    #2,A1                        ; channel A control read
        MOVEQ     #16,D1
SCC_WRITE_REGS:
        MOVE.B    (A1),D2                      ; a read points the SCC back at WR0
        BRA.S     SCC_WRITE_ENTER
SCC_WRITE_LOOP:
        MOVE.L    (SP),(SP)                    ; settle between register bytes
        MOVE.L    (SP),(SP)
        MOVE.B    (A2)+,(A0)
SCC_WRITE_ENTER:
        DBF       D1,SCC_WRITE_LOOP            ; D1 starts at 16 and the first test is before a store
        RTS

;---------------------------------------------------------------------------------------------------
; JmpTblInit                                                                                $0005EC
;
; Expands a table of words into longs. D0 is the address of the first word. Each word is added to
; D0 and stored at (A1)+.
;
; In:    A0  first word offset
;        A1  where the longs go
;        D1  number of words, minus one
; Out:   A0, A1 past the tables
; Uses:  D0, D2
;---------------------------------------------------------------------------------------------------
JmpTblInit:
        MOVE.L    A0,D0
L_mJmpTbl2:
        MOVEQ     #0,D2
        MOVE.W    (A0)+,D2
        ADD.L     D0,D2
        MOVE.L    D2,(A1)+
        DBF       D1,L_mJmpTbl2
        RTS

; Six JMP instructions. InitIOMgr reads each one: the word after the opcode is the distance from
; that word to the driver header. The headers are .Sound, .Sony, .AIn, .AOut, .BIn and .BOut.
DRVR_INSTALL_TABLE:
        JMP       DRVR_Sound(PC)
        JMP       DRVR_Sony(PC)
        JMP       Driver_AIn(PC)
        JMP       Driver_AOut(PC)
        JMP       Driver_BIn(PC)
        JMP       Driver_BOut(PC)

;---------------------------------------------------------------------------------------------------
; InitIOMgr                                                                                 $000614
;
; Builds a unit table of 32 handles and installs the six drivers at units 3 through 8. The refNum
; is the unit number with the bits inverted, which is -(unit+1): -4 .Sound, -5 .Sony, -6 .AIn,
; -7 .AOut, -8 .BIn, -9 .BOut.
;
; _DrvrInstall and _Status (csCode 1) run for every unit. csParam comes back as the DCE handle.
; The DCE's dCtlDriver is then the ROM header. The high byte of dCtlFlags is the high byte of the
; header, and the low byte is left 0, so dRAMBased is clear. _Open scans for that and compares the
; Pascal name at drvrName.
;
; D7 starts at 3 and the loop runs while D1 counts down from 5. CMPI.W #5,D7 / BCC skips _Open
; once D7 is 5 or higher. .Sound and .Sony are opened. .AIn, .AOut, .BIn and .BOut stay closed.
;
; Out:   UTableBase, the six DCEs
; Uses:  D0, D1, D7, A0-A3
; Doc:   Inside Macintosh Vol II, The Device Manager
;---------------------------------------------------------------------------------------------------
InitIOMgr:
        MOVEQ     #32,D0
        MOVE.W    D0,UnitNtryCnt
        ASL.L     #$2,D0                       ; 32 handles
        _NewPtrSysClear
        MOVE.L    A0,UTableBase
        LEA       DRVR_INSTALL_TABLE(PC),A2
        MOVEQ     #5,D1                        ; six drivers
        MOVEQ     #3,D7                        ; unit 3, .Sound
INITIOMGR_LOOP:
        ADDQ.W    #2,A2                        ; the displacement word of this JMP
        MOVEA.L   A2,A1
        MOVEQ     #0,D0
        MOVE.W    (A2)+,D0
        ADDA.L    D0,A1                        ; A1 = that word plus its displacement: the driver header
        MOVE.W    D7,D0
        NOT.W     D0                           ; refNum = -(unit+1)
        SUBA.W    #$0032,SP                    ; 50-byte parameter block
        MOVE.W    D0,ioRefNum(SP)
        _DrvrInstall
        MOVE.W    #1,csCode(SP)                ; return the DCE handle
        MOVEA.L   SP,A0
        _Status
        MOVEA.L   csParam(A0),A3
        MOVEA.L   (A3),A3                      ; the DCE
        MOVE.L    A1,(A3)+                     ; dCtlDriver, a pointer into the ROM
        CLR.W     (A3)                         ; dCtlFlags, both bytes
        MOVE.B    (A1),(A3)                    ; high byte of the header; dRAMBased in the low byte stays 0
        CMPI.W    #5,D7
        BCC.S     INITIOMGR_NEXT               ; units 5..8: installed, left closed
        LEA       drvrName(A1),A1              ; Pascal name
        MOVE.L    A1,ioFileName(SP)
        CLR.B     ioPermssn(SP)
        MOVEA.L   SP,A0
        _Open                                  ; .Sound (unit 3) and .Sony (unit 4)
INITIOMGR_NEXT:
        ADDA.W    #$0032,SP
        ADDQ.W    #1,D7
        DBF       D1,INITIOMGR_LOOP
        RTS
