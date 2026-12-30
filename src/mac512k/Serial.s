; Serial.s
; SCC serial drivers .AIn, .AOut, .BIn and .BOut
; $002552-$002AB0
;
; Four ROM drivers for the Z8530. Channel A is the modem port and channel B is the printer
; port. The output driver is opened first. It allocates a 112-byte block, keeps the handle
; in dCtlStorage, and stores the block pointer in SerialVars or ABusVars. The input driver
; stores its DCE in the next long: SerialVars+4 for .AIn, and ABusDCE for .BIn.
;
; The block belongs to the output driver. Its fields, as this file uses them:
;
;     0      the output DCE
;     4      2 for channel A, 0 for channel B. Added to the SCC base to pick the channel
;     6      the input-buffer pointer
;     $A     the buffer size
;     $C     the low-water mark, and $E the high-water mark. Both start as size/4
;     $10    XOn/XOff output enable, $11 CTS flow, $12 the XOn byte, $13 the XOff byte
;     $14    the error bits that abort a read, $15 the external-status bits that post an event
;     $16    input flow control, $17 a flow byte waiting to be sent
;     $18    latched error bits, $19 bit 7 set once XOff has been sent
;     $1A    a read is waiting in the driver, $1B a write is waiting
;     $1C    CTS is holding the output, $1D XOff is holding it
;     $20    the WR9 reset image, then the other register images through $29
;     $2A    the SerConfig word
;     $2C    the input index, $2E the output index
;     $30    the built-in 64-byte buffer
;
; SCCRd and SCCWr are the channel B bases, $9FFFF8 and $BFFFF9. Adding 2 reaches channel A.
; The data register is 4 past the control register. Writing a register is the register
; number, a delay, then the value. Level-2 dispatch leaves A0 as the read pointer and A1
; as the write pointer for the channel that interrupted.
;
; .AOut installs PollProc. The disk driver calls it while the interrupts are masked, with
; bytes it pushed from channel A sitting between PollStack and the stack pointer.
;
; Doc:   Inside Macintosh Vol II, the Serial Driver
;        Guide to the Macintosh Family Hardware, the SCC
; Apple: Drivers/SerialDrvr.a. The later driver does not use this ROM's PollProc path

;---------------------------------------------------------------------------------------------------
; Driver_AIn                                                                                $002552
;
; .AIn and .BIn have flag word $4D00: read, control, status, and dNeedLock. .AOut and .BOut
; have $4E00: write instead of read. Open for an input driver only stores the DCE.
;
; In:    A1    the DCE
; Out:   the DCE pointer saved for that channel
;---------------------------------------------------------------------------------------------------
Driver_AIn:
        DC.W      $4D00,$0000,$0000,$0000,$0060,$036A,$0232,$01F6
        DC.W      $01F4
        DC.B      4,'.AIn'
        DC.B      $20
Driver_AOut:
        DC.W      $4E00,$0000,$0000,$0000,$0054,$02A4,$021A,$01DE
        DC.W      $019C
        DC.B      5,'.AOut'
Driver_BIn:
        DC.W      $4D00,$0000,$0000,$0000,$0036,$0340,$0208,$01CC
        DC.W      $01C4
        DC.B      4,'.BIn'
        DC.B      $20
Driver_BOut:
        DC.W      $4E00,$0000,$0000,$0000,$0050,$027A,$01F0,$01B4
        DC.W      $017E
        DC.B      5,'.BOut'
E_AIn_Open:
        MOVE.L    A1,SerialVars+4               ; the .AIn DCE
        RTS
E_BIn_Open:
        MOVE.L    A1,ABusDCE
        RTS

;---------------------------------------------------------------------------------------------------
; E_AOut_Open                                                                               $0025BE
;
; Opens an output channel and programs the SCC. D0 is the external-status slot, 8 for
; channel A and 0 for channel B, then doubled for the level-2 table. D1 is the SCC offset,
; 2 or 0. D2 is the WR1 image: -9 is $F7 and includes the wait/request pin that the disk
; driver watches, and 23 is $17. D3 is the WR9 reset, $80 for channel A and $40 for
; channel B. D4 is SPPortA or SPPortB, the SerConfig word.
;
; The transmit, external/status, receive and special-condition handlers are stored in
; Lvl2DT and ExtStsDT. Channel A also installs PollProc.
;
; In:    A1    the output DCE
; Out:   D0.W  0
; Uses:  D1-D4, A0, A2-A6
;---------------------------------------------------------------------------------------------------
E_AOut_Open:
        MOVEQ     #8,D0                         ; ExtStsDT slot for channel A
        LEA       SerialVars,A2
        LEA       SERD_TXINT_A(PC),A3
        LEA       SERD_EXTINT_A(PC),A4
        LEA       SERD_RXINT_A(PC),A5
        LEA       SERD_SPINT_A(PC),A6
        MOVEQ     #2,D1                         ; channel A is two bytes up from channel B
        MOVEQ     #-9,D2                        ; WR1, $F7, with the wait/request output
        MOVEQ     #-128,D3                      ; WR9, reset channel A
        MOVE.W    SPPortA,D4
        BSR.S     SERD_OUTOPEN
        PEA       SERD_POLLPROC(PC)
        MOVE.L    (SP)+,PollProc
        RTS
E_BOut_Open:
        MOVEQ     #0,D0
        LEA       ABusVars,A2
        LEA       SERD_TXINT_B(PC),A3
        LEA       SERD_EXTINT_B(PC),A4
        LEA       SERD_RXINT_B(PC),A5
        LEA       SERD_SPINT_B(PC),A6
        MOVEQ     #0,D1                         ; channel B
        MOVEQ     #23,D2                        ; WR1, $17
        MOVEQ     #64,D3                        ; WR9, reset channel B
        MOVE.W    SPPortB,D4
SERD_OUTOPEN:
        LEA       ExtStsDT,A0
        MOVE.L    A4,0(A0,D0.W)                 ; external/status handler
        LEA       Lvl2DT,A0
        ADD.W     D0,D0                         ; the level-2 slots are twice as far apart
        MOVE.L    A3,0(A0,D0.W)                 ; transmit
        MOVEM.L   A5-A6,8(A0,D0.W)              ; receive, then special condition
        MOVEQ     #112,D0
        DC.W      $A722                         ; _NewHandleClear, system heap
        BSET.B    #7,(A0)                       ; lock the block
        MOVE.L    A0,dCtlStorage(A1)
        MOVE.L    (A0),(A2)                     ; the block pointer, in SerialVars or ABusVars
        MOVEA.L   (A0),A2
        MOVEA.L   A2,A3
        MOVE.L    A1,(A3)+                      ; output DCE
        MOVE.W    D1,(A3)+                      ; channel offset
        BSR.W     SERD_DEFAULTBUF
        ST.B      $11(A2)                       ; CTS flow starts enabled
        ST.B      $14(A2)                       ; every error bit aborts a read
        MOVE.B    D3,$20(A2)                    ; WR9 reset image
        MOVE.B    D2,$29(A2)                    ; WR1 image
SERD_SETCONFIG:
        MOVE.W    D4,$2A(A2)
        LEA       $21(A2),A3                    ; register images after the WR9 byte
        LEA       SERD_CONFIG_TBL(PC),A4
        MOVEQ     #7,D0
SERD_SETCONFIG_LOOP:
        MOVE.B    (A4)+,D1                      ; rotate the SerConfig word by this count
        MOVE.W    D4,D3
        ROL.W     D1,D3
        AND.B     (A4)+,D3
        OR.B      (A4)+,D3
        MOVE.B    D3,(A3)+
        DBF       D0,SERD_SETCONFIG_LOOP
        MOVEQ     #100,D1
        AND.B     (A3),D1
        MOVE.B    D1,$22(A2)
        BSR.S     SERD_INITSCC
        MOVEQ     #0,D0
        RTS
SERD_CONFIG_TBL:
        DC.W      $040F,$4000,$0000,$0CC0,$000B,$6002,$00FF,$0008
        DC.W      $0300,$0CC0,$010B,$600A

; The words below are SCC register writes, not instructions. The low byte is the register
; number and the high byte is the value. A low byte with bit 7 set means the value comes
; from the image at $20 instead. _Get1IxType is the word $A80F: register 15, value $A8.
; It is not a call. $A8 enables break, CTS and DCD in WR15.
SERD_INIT_REGS:
        DC.W      $09FF,$04FF,$01FF,$0002,$03FF,$05FF,$0209,$500B
        DC.W      $0CFF,$0DFF,$03FF,$05FF,$010E
        _Get1IxType
        DC.W      $4000,$4000,$01FF,$0A09

;---------------------------------------------------------------------------------------------------
; SERD_INITSCC                                                                              $0026B4
;
; Writes the register list with interrupts masked. A0 is the read side and A1 the write
; side. The first read drops whatever register was selected. After the list, RR0 is
; shifted and bit 7 of the result is stored at $1C, the CTS-hold flag. $20 in the list
; count walks 36 bytes, one word at a time.
;
; In:    A2    the channel block
;        A3    the register list
;        D1.W  the number of bytes to consume
; Out:   the SCC programmed. $1C set from the CTS bit
; Uses:  D0, D2, A0, A1
;---------------------------------------------------------------------------------------------------
SERD_INITSCC:
        LEA       SERD_INIT_REGS(PC),A3
        MOVEQ     #36,D1
SERD_WRITEREGS:
        MOVE.W    SR,-(SP)
        MOVEM.L   A0-A2,-(SP)
        MOVE.W    4(A2),D2                      ; 0 or 2, the channel
        MOVEM.L   SCCRd,A0-A1                   ; read base, then write base
        ADDA.W    D2,A0
        ADDA.W    D2,A1
        ORI.W     #$0300,SR
        MOVE.B    (A0),D2                       ; back to register 0
        LEA       $20(A2),A2                    ; the register images
SERD_WRITEREGS_LOOP:
        MOVE.W    (A3)+,D0
        TST.B     D0
        BPL.S     SERD_WRITEREGS_PAIR           ; a value of $80 or more comes from the image
        MOVE.B    (A2)+,D0
        ROR.W     #8,D0
SERD_WRITEREGS_PAIR:
        MOVE.B    D0,(A1)                       ; register number
        ROR.W     #8,D0
        MOVE.L    (SP),(SP)                     ; the recover time between the two writes
        MOVE.B    D0,(A1)                       ; value
        SUBQ.W    #2,D1
        BGT.S     SERD_WRITEREGS_LOOP
        MOVE.B    (A0),D2                       ; RR0
        LSL.B     #2,D2                         ; CTS was bit 5; it is now the sign bit
        MOVEM.L   (SP)+,A0-A2
        SMI.B     $1C(A2)
        RTE
SERD_CLOSE_REGS:
        DC.W      $09FF,$080F,$4000,$4000,$0101

;---------------------------------------------------------------------------------------------------
; E_AOut_Close                                                                              $002706
;
; .AOut clears PollProc. A4 points at ($01C2), the channel A transmit slot, Lvl2DT plus
; $10. A5 points at ExtStsDT+8, the channel A external/status slot. .BOut uses the start
; of Lvl2DT and ExtStsDT, which are the channel B slots. An RTS is stored over the
; transmit, external/status, receive and special-condition entries. The storage handle is
; disposed. The first long of the block A2 points at is cleared; that block is the one
; SerialVars or ABusVars still names.
;
; In:    A1    the output DCE
; Out:   the channel quiet, D0 unchanged by the final RTS
; Uses:  D1, A0, A2-A5
;---------------------------------------------------------------------------------------------------
E_AOut_Close:
        CLR.L     PollProc
        LEA       ($01C2).W,A4                  ; channel A transmit, Lvl2DT+$10
        LEA       ExtStsDT+8,A5                 ; channel A external/status
        MOVEA.L   SerialVars,A2
        BRA.S     SERD_OUTCLOSE
E_BOut_Close:
        LEA       Lvl2DT,A4
        LEA       ExtStsDT,A5
        MOVEA.L   ABusVars,A2
SERD_OUTCLOSE:
        LEA       SERD_CLOSE_REGS(PC),A3
        MOVEQ     #10,D1
        BSR.S     SERD_WRITEREGS
        LEA       E_ABIn_Close(PC),A3           ; an RTS
        MOVE.L    A3,(A4)
        MOVE.L    A3,(A5)
        ADDQ.L    #8,A4
        MOVE.L    A3,(A4)+                      ; receive
        MOVE.L    A3,(A4)                       ; special condition
        MOVEA.L   dCtlStorage(A1),A0
        _DisposHandle
        CLR.L     dCtlStorage(A1)
        CLR.L     (A2)
E_ABIn_Close:
        RTS

;---------------------------------------------------------------------------------------------------
; E_AInOut_Status                                                                           $002748
;
; csCode 2 returns the number of bytes in the input buffer and a zero word in front of it.
; csCode 8 returns the word at $18 and the long at $1A, then clears the byte at $18.
; Anything else returns -18 through JIODone. The RTS under SERD_IODONE jumps through the
; vector it pushed.
;
; In:    A0    the parameter block
;        A1    the DCE
; Out:   D0.W  the result
; Uses:  D0-D3, A0, A2, A3
; Doc:   Inside Macintosh Vol II, the Serial Driver
;---------------------------------------------------------------------------------------------------
E_AInOut_Status:
        MOVEA.L   SerialVars,A2
        BRA.S     SERD_STATUS
E_BInOut_Status:
        MOVEA.L   ABusVars,A2
SERD_STATUS:
        LEA       csCode(A0),A0
        MOVEQ     #-18,D0                       ; statusErr
        MOVEQ     #2,D1
        SUB.W     (A0)+,D1                      ; csCode 2: bytes waiting in the input buffer
        BNE.S     SERD_STATUS_CS8
        BSR.W     SERD_GETBUF
        BSR.W     SERD_BUFCOUNT
        CLR.W     (A0)+
        MOVE.W    D0,(A0)
        BRA.S     SERD_STATUS_NOERR
SERD_STATUS_CS8:
        ADDQ.W    #6,D1                         ; csCode 8
        BNE.S     SERD_IODONE
        MOVE.W    $18(A2),(A0)+                 ; latched errors, and the byte after them
        CLR.B     $18(A2)
        MOVE.L    $1A(A2),(A0)+                 ; read-pending through the hold flags
SERD_STATUS_NOERR:
        MOVEQ     #0,D0
SERD_IODONE:
        MOVE.L    JIODone,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; E_AInOut_Control                                                                          $002784
;
; csCode 1 clears a pending read and both buffer indexes, and returns without JIODone.
; csCode 8 reconfigures from the SerConfig word in csParam when it differs. csCode 9
; installs the buffer in csParam; a zero length selects the 64 bytes at $30. csCode 10
; copies the handshake bytes to $10. csCode 11 writes the WR5 image. csCode 12 sets bit 4
; of that image first, which is the SCC break bit. Any other code is -17.
;
; In:    A0    the parameter block
;        A1    the DCE
; Out:   D0.W  the result
; Uses:  D0, D1, D4, A0, A2-A4
;---------------------------------------------------------------------------------------------------
E_AInOut_Control:
        MOVEA.L   SerialVars,A2
        BRA.S     SERD_CONTROL
E_BInOut_Control:
        MOVEA.L   ABusVars,A2
SERD_CONTROL:
        LEA       csCode(A0),A0
        MOVE.W    (A0)+,D1
        SUBQ.W    #1,D1                         ; csCode 1
        BNE.S     SERD_CTL_CS8
        CLR.W     $1A(A2)                       ; no read pending, and the byte at $1B
        CLR.L     $2C(A2)                       ; both indexes
        RTS
SERD_CTL_CS8:
        SUBQ.W    #7,D1                         ; csCode 8
        BNE.S     SERD_CTL_CS9
        MOVE.W    (A0)+,D4
        CMP.W     $2A(A2),D4
        BEQ.S     SERD_CTL_NOERR
        BSR.W     SERD_SETCONFIG
SERD_CTL_NOERR:
        MOVEQ     #0,D0
SERD_CTL_EXIT:
        BRA.S     SERD_IODONE
SERD_CTL_CS9:
        SUBQ.W    #1,D1                         ; csCode 9
        BNE.S     SERD_CTL_CS10
        PEA       SERD_CTL_NOERR(PC)
        CLR.L     $2C(A2)
        MOVEA.L   (A0)+,A4                      ; the new buffer
        MOVE.W    (A0),D1
        BNE.S     SERD_SETBUF
SERD_DEFAULTBUF:
        LEA       $30(A2),A4
        MOVEQ     #64,D1
SERD_SETBUF:
        LEA       6(A2),A3
        MOVE.L    A4,(A3)+                      ; buffer pointer
        MOVE.W    D1,(A3)+                      ; size
        LSR.W     #2,D1
        MOVE.W    D1,(A3)+                      ; low water
        MOVE.W    D1,(A3)+                      ; high water
        RTS
SERD_CTL_CS10:
        SUBQ.W    #1,D1                         ; csCode 10, the handshake bytes
        BNE.S     SERD_CTL_CS11
        ADDA.W    #$0010,A2
        MOVE.L    (A0)+,(A2)+
        MOVE.W    (A0)+,(A2)+
        MOVE.B    (A0)+,(A2)
        BRA.S     SERD_CTL_NOERR
SERD_CTL_CS11:
        MOVE.B    $28(A2),D0                    ; WR5 image
        SUBQ.W    #1,D1                         ; csCode 11, break off
        BEQ.S     SERD_WRITEWR5
        BSET.B    #4,D0                         ; break on
        SUBQ.W    #1,D1                         ; csCode 12
        BNE.S     SERD_CTL_BADCODE
SERD_WRITEWR5:
        BSR.S     SERD_TXREADY
        MOVE.B    #5,(A3)                       ; WR5
        MOVE.L    (SP),(SP)
        MOVE.B    D0,(A3)
        BRA.S     SERD_CTL_NOERR
SERD_CTL_BADCODE:
        MOVEQ     #-17,D0                       ; controlErr
SERD_CTL_EXIT2:
        BRA.S     SERD_CTL_EXIT

;---------------------------------------------------------------------------------------------------
; E_AOut_Prime                                                                              $00280E
;
; Writes the output buffer. Interrupts are masked, and the routine returns by RTE. A byte
; at $17 is sent first; that is a flow-control byte queued by the receiver. Otherwise
; JFetch takes the next byte of the request. Bit 15 of D0 ends the write. The byte goes
; to the data register, 4 past the control pointer left by SERD_TXREADY.
;
; In:    A1    the output DCE, still set for JFetch
; Out:   D0.W  0. $1B set while bytes remain
; Uses:  D0, A0, A2, A3
;---------------------------------------------------------------------------------------------------
E_AOut_Prime:
        MOVEA.L   SerialVars,A2
        BRA.S     SERD_WRITE
E_BOut_Prime:
        MOVEA.L   ABusVars,A2
SERD_WRITE:
        MOVE.W    SR,-(SP)
        ORI.W     #$0300,SR
        BSR.S     SERD_OUTHELD
        BNE.S     SERD_XMIT_EXIT                ; held: leave $1B set and return
SERD_XMIT:
        BSR.S     SERD_TXREADY
        BEQ.S     SERD_XMIT_EXIT                ; transmitter buffer not empty
        MOVE.B    $17(A2),D0
        CLR.B     $17(A2)
        ANDI.W    #$00FF,D0
        BNE.S     SERD_XMIT_CHAR
        MOVEA.L   JFetch,A0
        JSR       (A0)
SERD_XMIT_CHAR:
        MOVE.B    D0,4(A3)                      ; data register
        TST.W     D0
        BMI.S     SERD_XMIT_LAST                ; bit 15: JFetch has no more bytes
SERD_XMIT_EXIT:
        ST.B      $1B(A2)                       ; a write is still in progress
        MOVEQ     #0,D0
        RTE
SERD_XMIT_LAST:
        CLR.B     $1B(A2)
        MOVE.W    (SP)+,SR
SERD_DONE_NOERR:
        MOVEQ     #0,D0
        BRA.S     SERD_CTL_EXIT2
SERD_TXREADY:
        MOVEA.L   SCCRd,A3
        ADDA.W    4(A2),A3                      ; this channel's RR0
        BTST.B    #2,(A3)                       ; transmit buffer empty
        ADDA.L    #$200001,A3                   ; the matching write address, SCCWr-SCCRd
        RTS
SERD_OUTHELD:
        TST.B     $10(A2)                       ; XOn/XOff on output
        BEQ.S     SERD_OUTHELD_CTS
        TST.B     $1D(A2)                       ; held by XOff
        BNE.S     SERD_OUTHELD_YES
SERD_OUTHELD_CTS:
        TST.B     $11(A2)                       ; CTS flow
        BEQ.S     SERD_OUTHELD_NO
        TST.B     $1C(A2)
        BEQ.S     SERD_OUTHELD_NO
SERD_OUTHELD_YES:
        MOVEQ     #1,D0
        RTS
SERD_OUTHELD_NO:
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; SERD_TXINT_B                                                                              $002888
;
; Transmit interrupt. A byte waiting at $17, or a write in progress that is not held,
; sends the next byte. Otherwise WR0 is set to $28, which resets the transmit interrupt.
;
; In:    A1    the SCC write pointer for this channel
; Out:   one byte sent, or the interrupt reset
; Uses:  D0, A0-A3
;---------------------------------------------------------------------------------------------------
SERD_TXINT_B:
        MOVEA.L   ABusVars,A2
        BRA.S     SERD_TXINT
SERD_TXINT_A:
        MOVEA.L   SerialVars,A2
SERD_TXINT:
        TST.B     $17(A2)
        BNE.S     SERD_TXRESUME
        TST.B     $1B(A2)
        BEQ.S     SERD_TXINT_IDLE
        BSR.S     SERD_OUTHELD
        BNE.S     SERD_TXINT_IDLE
SERD_TXRESUME:
        MOVEA.L   (A2),A1                       ; the output DCE, for JFetch
        MOVE.W    SR,-(SP)
        BRA.W     SERD_XMIT
SERD_TXINT_IDLE:
        MOVE.B    #$28,(A1)                     ; reset the transmit interrupt
        RTS
SERD_CLRXOFF:
        CLR.B     $1D(A2)
SERD_CHECKRESUME:
        TST.B     $1B(A2)
        BNE.S     SERD_TXRESUME
        RTS

;---------------------------------------------------------------------------------------------------
; E_AIn_Prime                                                                               $0028BC
;
; Reads bytes from the input buffer into the request through JStash. The indexes are the
; output index in D2 and the input index in D1. An empty buffer sets $1A and returns; the
; receive interrupt finishes the read. At the end, input flow control is checked. The
; count compared with the low water mark is the number of bytes still in the buffer.
;
; In:    A1    the input DCE
; Out:   D0.W  0 when the read completed
; Uses:  D0-D3, A0, A2, A3
;---------------------------------------------------------------------------------------------------
E_AIn_Prime:
        MOVEA.L   SerialVars,A2
        BRA.S     SERD_READ
E_BIn_Prime:
        MOVEA.L   ABusVars,A2
SERD_READ:
        BSR.S     SERD_GETBUF
SERD_READ_LOOP:
        MOVE.W    SR,-(SP)
        ORI.W     #$0300,SR
        CMP.W     $2C(A2),D2                    ; input index against the output index
        BEQ.S     SERD_READ_PEND
        MOVE.B    0(A3,D2.W),D0
        ADDQ.W    #1,D2
        CMP.W     D3,D2
        BNE.S     SERD_READ_STASH
        MOVEQ     #0,D2                         ; wrapped
SERD_READ_STASH:
        MOVE.W    D2,$2E(A2)
        BSR.S     SERD_STASH
        MOVE.W    (SP)+,SR
        TST.W     D0
        BPL.S     SERD_READ_LOOP
        BSR.S     SERD_INFLOW
        BRA.W     SERD_DONE_NOERR
SERD_READ_PEND:
        ST.B      $1A(A2)                       ; the read waits for the receiver
        BRA.S     SERD_INFLOW_MASKED
SERD_INFLOW:
        MOVE.W    SR,-(SP)
        ORI.W     #$0300,SR
SERD_INFLOW_MASKED:
        TST.B     $16(A2)                       ; input XOn/XOff
        BEQ.S     SERD_INFLOW_EXIT
        BSR.S     SERD_GETBUF
        BSR.S     SERD_BUFCOUNT
        CMP.W     $C(A2),D0                     ; bytes present against the low water mark
        BHI.S     SERD_INFLOW_EXIT
        BCLR.B    #7,$19(A2)                    ; XOff was sent
        BEQ.S     SERD_INFLOW_EXIT
        MOVE.B    $12(A2),D0                    ; the XOn byte
        BSR.S     SERD_QUEUEFLOW
SERD_INFLOW_EXIT:
        MOVEQ     #0,D0
        RTE
SERD_STASH:
        MOVE.L    JStash,-(SP)
        RTS
SERD_QUEUEFLOW:
        LEA       $17(A2),A0                    ; a byte waiting for the transmitter
        TST.B     (A0)
        BEQ.S     SERD_SENDFLOW
SERD_QUEUEFLOW_CLR:
        CLR.B     (A0)
SERD_QUEUEFLOW_RTS:
        RTS
SERD_SENDFLOW:
        MOVE.B    D0,(A0)
        BSR.W     SERD_TXREADY
        BEQ.S     SERD_QUEUEFLOW_RTS            ; leave it at $17 if the buffer is full
        MOVE.B    D0,4(A3)
        BRA.S     SERD_QUEUEFLOW_CLR
SERD_GETBUF:
        MOVEA.L   6(A2),A3
        MOVE.W    $A(A2),D3                     ; size
        MOVEM.W   $2C(A2),D1-D2                 ; input index, output index
        RTS
SERD_BUFCOUNT:
        MOVE.W    D1,D0
        SUB.W     D2,D0
        BCC.W     SERD_BUFCOUNT_RTS
        ADD.W     D3,D0                         ; the input index wrapped
SERD_BUFCOUNT_RTS:
        RTS

;---------------------------------------------------------------------------------------------------
; SERD_POLLPROC                                                                             $00295C
;
; Called by the disk driver with interrupts masked. A5 is VIA port A and A6 is the SCC
; channel A data register, both set by the disk poll setup. Bytes already pushed are
; between PollStack and the stack pointer. While port A bit 7 is clear, another channel A
; byte is pushed. Each byte taken off that range is given to the channel A receiver.
; The return address is parked in DskRtnAdr and the stack is put back to PollStack.
;
; In:    A5    VIA port A
;        A6    SCC channel A data, the read side
; Out:   the pushed bytes delivered or left for the next call
; Uses:  D0, A0, A1, A3, A4
;---------------------------------------------------------------------------------------------------
SERD_POLLPROC:
        MOVEA.L   PollStack,A4
        MOVE.L    (SP)+,DskRtnAdr
SERD_POLLPROC_POLL:
        TST.B     (A5)
        BMI.S     SERD_POLLPROC_NEXT            ; port A bit 7 set: no byte waiting
        MOVE.B    (A6),-(SP)
        BRA.S     SERD_POLLPROC_POLL
SERD_POLLPROC_NEXT:
        CMPA.L    SP,A4
        BEQ.S     SERD_POLLPROC_EXIT
        SUBQ.W    #2,A4
        MOVE.B    (A4),D0
        LEA       SerialVars,A3
        LEA       ($009FFFFA).L,A0              ; channel A control, read
        LEA       ($00BFFFFB).L,A1              ; channel A control, write
        BSR.S     SERD_RXCHAR
        BRA.S     SERD_POLLPROC_POLL
SERD_POLLPROC_EXIT:
        MOVEA.L   PollStack,SP
        MOVE.L    DskRtnAdr,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; SERD_RXINT_B                                                                              $002992
;
; Receive interrupt. The data register is 4 past the control pointer. When $10 is set, an
; XOn byte clears the hold at $1D and an XOff byte sets it; the low 7 bits are compared.
; A read that is waiting in $1A gets the byte through JStash. JStash sets bit 15 on the
; last byte, and the read is then completed. Otherwise the byte goes into the ring buffer.
; If the two indexes meet, bit 0 of $18 is set and the byte is not stored. With input flow
; control, the bytes present are compared with the mark at $E. The free count is computed
; and not used for that compare. Crossing the mark queues the XOff byte once.
;
; In:    A0    SCC read
;        A1    SCC write
; Out:   the byte stored, or the read completed
; Uses:  D0-D3, A2, A3
;---------------------------------------------------------------------------------------------------
SERD_RXINT_B:
        LEA       ABusVars,A3
        BRA.S     SERD_RXINT
SERD_RXINT_A:
        LEA       SerialVars,A3
SERD_RXINT:
        MOVE.B    4(A0),D0                      ; received byte
SERD_RXCHAR:
        MOVEA.L   (A3)+,A2                      ; the channel block
        MOVEA.L   (A3),A3                       ; the input DCE
        TST.B     $10(A2)
        BEQ.S     SERD_RXSTORE
        MOVEQ     #127,D1
        AND.B     D0,D1
        CMP.B     $12(A2),D1                    ; XOn
        BEQ.W     SERD_CLRXOFF
        CMP.B     $13(A2),D1                    ; XOff
        BNE.S     SERD_RXSTORE
        ST.B      $1D(A2)
        BRA.S     SERD_RXINT_RTS
SERD_RXSTORE:
        TST.B     $1A(A2)
        BEQ.S     SERD_RXBUFFER
        MOVEA.L   A3,A1                         ; JStash wants the DCE in A1
        BSR.W     SERD_STASH
        BPL.S     SERD_RXINT_RTS
        CLR.B     $1A(A2)
        BRA.W     SERD_DONE_NOERR
SERD_RXBUFFER:
        BSR.W     SERD_GETBUF
        MOVE.B    D0,0(A3,D1.W)
        ADDQ.W    #1,D1
        CMP.W     D3,D1
        BNE.S     SERD_RXBUFFER_CHK
        MOVEQ     #0,D1
SERD_RXBUFFER_CHK:
        CMP.W     D2,D1                         ; the buffer is full
        BNE.S     SERD_RXBUFFER_STORED
        BSET.B    #0,$18(A2)
        RTS
SERD_RXBUFFER_STORED:
        MOVE.W    D1,$2C(A2)
        TST.B     $16(A2)
        BEQ.S     SERD_RXINT_RTS
        BSR.W     SERD_BUFCOUNT
        SUB.W     D0,D3                         ; bytes free; the compare uses D0, the bytes present
        CMP.W     $E(A2),D0
        BCC.S     SERD_RXINT_RTS
        BSET.B    #7,$19(A2)
        BNE.S     SERD_RXINT_RTS                ; XOff already sent
        MOVE.B    $13(A2),D0
        BSR.W     SERD_QUEUEFLOW
SERD_RXINT_RTS:
        RTS

;---------------------------------------------------------------------------------------------------
; SERD_SPINT_B                                                                              $002A1C
;
; Special condition. WR0 is set to 1, which points the next read at RR1. Bits 6 to 4 of
; that status are merged into $18. WR0 is then $30, the error reset. Those bits are
; exclusive-ored with the mask at $14, and bits 6 to 4 of the result are kept. A nonzero
; result aborts a waiting read with -89. Otherwise the data byte is stored as a normal
; receive.
;
; In:    A0    SCC read
;        A1    SCC write
; Out:   the byte stored, or the read aborted
; Uses:  D0-D3, A2, A3
;---------------------------------------------------------------------------------------------------
SERD_SPINT_B:
        LEA       ABusVars,A3
        BRA.S     SERD_SPINT
SERD_SPINT_A:
        LEA       SerialVars,A3
SERD_SPINT:
        MOVE.B    #1,(A1)                       ; RR1
        MOVEA.L   (A3)+,A2
        MOVEA.L   (A3),A3
        MOVE.B    (A0),D1
        MOVEQ     #112,D3                       ; bits 6 to 4
        AND.B     D3,D1
        OR.B      D1,$18(A2)
        MOVE.B    4(A0),D0                      ; the byte that came with the error
        MOVE.B    $14(A2),D2
        EOR.B     D1,D2
        MOVE.B    #$30,(A1)                     ; error reset
        AND.B     D3,D2
        BEQ.W     SERD_RXSTORE
        TST.B     $1A(A2)
        BEQ.S     SERD_RXINT_RTS
        MOVEQ     #-89,D0
SERD_ABORTREAD:
        MOVEA.L   A3,A1
        CLR.B     $1A(A2)
        BRA.W     SERD_IODONE

;---------------------------------------------------------------------------------------------------
; SERD_EXTINT_B                                                                             $002A5E
;
; External/status change. ExtAInt and ExtBInt pass the new RR0 in D0 and the bits that
; changed in D1. Bits of D1 selected by $15 are posted as event $B. The low word of the
; high half is the new RR0 over the changed bits, and the low word is dCtlRefNum.
; Bit 7 of D1 means break changed. Bit 7 of D0 means break is present now: a waiting
; read is aborted with -90. If that bit is clear, the data register is read and
; discarded. Otherwise bit 5 of the new RR0 is shifted up and stored at $1C, the CTS
; hold, and a write that is not held is resumed.
;
; In:    A0    SCC read
;        A1    SCC write
;        D0    the previous RR0
;        D1    the new RR0
; Out:   an event, a resumed write, or an aborted read
; Uses:  D0, D2, A2, A3
;---------------------------------------------------------------------------------------------------
SERD_EXTINT_B:
        LEA       ABusVars,A3
        BRA.S     SERD_EXTINT
SERD_EXTINT_A:
        LEA       SerialVars,A3
SERD_EXTINT:
        MOVEA.L   (A3)+,A2
        MOVEA.L   (A3),A3                       ; the input DCE
        MOVE.B    D1,D2
        AND.B     $15(A2),D2
        BEQ.S     SERD_EXTINT_NOEVT
        MOVEM.L   D0/A0,-(SP)
        MOVEA.W   #$000B,A0                     ; external-status event
        ASL.W     #8,D0
        MOVE.B    D1,D0
        SWAP      D0
        MOVE.W    dCtlRefNum(A3),D0
        _PostEvent
        MOVEM.L   (SP)+,D0/A0
SERD_EXTINT_NOEVT:
        TST.B     D1
        BMI.S     SERD_EXTINT_BREAK             ; RR0 bit 7, break
        LSL.B     #2,D0
        SMI.B     $1C(A2)                       ; CTS hold from the previous RR0
        BPL.W     SERD_CHECKRESUME
        RTS
SERD_EXTINT_BREAK:
        TST.B     D0
        BMI.S     SERD_EXTINT_BRKRECD
        MOVE.B    4(A0),D0                      ; discard the byte that ended the break
        RTS
SERD_EXTINT_BRKRECD:
        MOVEQ     #-90,D0
        TST.B     $1A(A2)
        BNE.S     SERD_ABORTREAD
        RTS
