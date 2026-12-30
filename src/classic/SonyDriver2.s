; SonyDriver2.s
; The second part of the disk driver .Sony, and a routine for the power-on tests (Drivers/Sony)
; $03D000-$03E000
;
; The first part of the disk driver is _DRVR_4_.Sony.s. The start of that file
; tells about the full driver, with its calls, its variables, its waits and the 2 modes of the chip.
; The first SE has all the code of its driver in one file.
;
; THE JUMPS. The file starts with 2 tables. The name eName is an entry for the other part. The last
; entry is for the self-test. The name xName is a jump to Name in the other part.
;
; READ OF A SECTOR. RdAddrSetup selects the side and turns the interrupts off. SetUpPoll prepares
; A5, A6 and the stack for the serial bytes that come during the read. RdAddr finds the next address
; mark, and RdData reads the data after it. For an MFM disk, these 2 routines go to mRdAddr and
; mRdData in the other part. For a GCR disk, they call jtRdAddr and jtRdData through RAM vectors.
;
; GCR. A disk byte has only 6 bits of data. DNib changes a disk byte to these bits. Each sector has:
;
;     address mark   D5 AA 96, track, sector, side, format, checksum, DE AA
;     data mark      D5 AA AD, sector, 12 bytes of tags and 512 bytes of data, checksum, DE AA
;
; The disk has 4 bytes for 3 bytes of data. The checksum also changes the data: see jtRdData.
;
; FORMAT. CtlFormat is control call 6. csParam selects the format:
;
;     0    MFM: the format that the disk has.
;          GCR: 2 sides, if the drive has 2 heads. On a 2 MB disk: 1440K.
;     1    400K, or 1440K on a 2 MB disk in a SuperDrive.
;     2    800K, or 400K in a drive with 1 head.
;     3    720K.
;
; The routine goes from track 0 to track 79. SpdSeek moves the head. FormatTrack writes a GCR track
; on 1 or 2 sides, and mFmtTrack in the other part writes an MFM track.
;
; For a GCR disk, a buffer on the stack has the marks of 12 sectors. FillInMarks puts the numbers of
; the track and the sectors into them, and DoFormat writes one side. Then FormatTrack reads the
; first mark that comes. This must be sector 0, with a sufficient gap before it. If not, FormatTrack
; writes the side again with smaller gaps between the sectors.
;
; VERIFY. CtlVerify is control call 5. It goes from track 79 to track 0. VerTrack, or mVerTrack for
; an MFM disk, reads each sector and does not compare the data.
;
; The format and the verify do not return before their end. A seek usually returns at its first
; wait, and an interrupt continues it. SyncCall calls the seek and then waits in a loop for its end.
;
; ICONS. A table has the icon of the disk, the icon of the drive and the type for each physical
; drive. DrvTbl is for an SE and XODrvTbl for a Classic. InitIcon selects one of them. Control calls
; 22, 21 and 23 give these to a program. For an HD20, the calls 21 and 22 go to ctlDCDIcon in the
; other part. The driver finds the table through drvTblPtr. Thus a different table can replace it.
;
; SELF-TEST. ReadRAMBanks at the end is not a part of the driver. StartTest1 in MEMTEST.s
; jumps to it before the first test of the RAM.
;
; FAULTS. CtlFormat, SpdSeek, CtlVerify and FormatTrack have faults.

ejtRdAddr:
        ; The entries for the first part of the driver. The last one is for the self-test.
        BRA.W     jtRdAddr
ejtRdData:
        BRA.W     jtRdData
ejtSetUpPoll:
        BRA.W     jtSetUpPoll
eCtlFormat:
        BRA.W     CtlFormat
eCtlVerify:
        BRA.W     CtlVerify
eRdAddrSetup:
        BRA.W     RdAddrSetup
eRdData:
        BRA.W     RdData
etoEmptyPD:
        BRA.W     toEmptyPD
eSetUpPoll:
        BRA.W     SetUpPoll
ectlPhysIcon:
        BRA.W     ctlPhysIcon
ectlLogIcon:
        BRA.W     ctlLogIcon
ectlDrvInfo:
        BRA.W     ctlDrvInfo
eInitIcon:
        BRA.W     InitIcon
eReadRAMBanks:
        BRA.W     ReadRAMBanks                  ; the self-test jumps here from $001CA0
xAdrDisk:
        ; The jumps to the first part of the driver.
        JMP       eAdrDisk.L
xGetDrv1:
        JMP       eGetDrv1.L
xmRdAddr:
        JMP       emRdAddr.L
xDskRtn:
        JMP       eDskRtn.L
xmRdData:
        JMP       emRdData.L
xSetChipMode:
        JMP       eSetChipMode.L
xDiskSelect:
        JMP       eDiskSelect.L
xAdrAndSense:
        JMP       eAdrAndSense.L
xmFmtTrack:
        JMP       emFmtTrack.L
xDskRWOff:
        JMP       eDskRWOff.L
xmVerTrack:
        JMP       emVerTrack.L
xEmptyPD:
        JMP       eEmptyPD.L
xSonySeek:
        JMP       eSonySeek.L
xRWPowerUp:
        JMP       eRWPowerUp.L
xGetFreq1:
        JMP       eGetFreq1.L
AdrMks:
        ; The bytes that start and end an address mark. jtRdAddr gets this address in A2.
        DC.B      $D5,$AA,$96,$DE,$AA,$FF       ; start: D5 AA 96. End: DE AA. No code reads the FF

;---------------------------------------------------------------------------------------------------
; SetUpPoll                                                                                 $03D098
;
; Prepares the registers and the stack to collect serial data during disk access. The work is in the
; routine at the RAM vector jSetUpPoll. In this ROM that is jtSetUpPoll.
;
; In:    D0.L  number of bytes on the stack that are not serial data, at the time of the call
; Out:   see jtSetUpPoll
; Uses:  A5, A6, SR
; Name:  Apple, SonyRead.a:139
; Apple: Drivers/Sony/SonyRead.a:139-140
;---------------------------------------------------------------------------------------------------
SetUpPoll:
        MOVE.L    jSetUpPoll,-(SP)
        RTS                                     ; jumps to the routine in the vector

;---------------------------------------------------------------------------------------------------
; jtSetUpPoll                                                                               $03D09E
;
; Prepares the registers and the stack to collect serial data during disk access. The disk needs all
; the time of the processor, thus interrupts are off while a sector goes by. The SCC can keep only 3
; received bytes. To lose no data of the modem port, the disk routines look at the SCC again and
; again. They put each received byte on the stack. When the sector is complete, EmptyPD gives the
; bytes to the routine in PollProc: PollDtaIn, if the serial driver is open.
;
; In:    D0.L  number of bytes on the stack that are not serial data
; Out:   A5         address of port A of the VIA. Bit 7 is 0 if the SCC has a byte
;        A6         address of the data register of SCC channel A
;        PollStack  the address where the serial data starts. The data grows down from there
;        SR         no interrupts
; Uses:  A5, A6, SR
; Name:  Apple, SonyRead.a:144
; Apple: Drivers/Sony/SonyRead.a:144-158, without the test of PollProc
;---------------------------------------------------------------------------------------------------
jtSetUpPoll:
        MOVEA.L   SCCRd,A6
        ADDQ.L    #6,A6                         ; the data register of channel A
        MOVEA.L   VIA,A5
        ADDA.W    #vBufA,A5                     ; port A
        ORI.W     #hiIntMask,SR
        MOVE.L    SP,PollStack
        ADD.L     D0,PollStack
        RTS

;---------------------------------------------------------------------------------------------------
; RdAddrSetup                                                                               $03D0BA
;
; Selects the side of the disk, prevents interrupts, and reads the next address mark. It continues
; into RdAddr.
;
; In:    A1  SonyVars; sideTrack = the side and the track
; Out:   see jtRdAddr, jtMRdAddr
; Uses:  D0-D5, A0, A2-A6, DskRtnAdr
; Name:  Apple, SonyRead.a:160
; Apple: Drivers/Sony/SonyRead.a:160-167
;---------------------------------------------------------------------------------------------------
RdAddrSetup:
        MOVEQ     #8,D0                         ; 2 return addresses are on the stack. They come off before the serial data
        BSR.S     SetUpPoll
        MOVEQ     #rdDtaAdr,D0                  ; the data of side 0
        BTST      #3,sideTrack(A1)              ; bit 11 of the word is the side
        BEQ.S     RdAddrSetup.select
        MOVEQ     #rdDta1Adr,D0                 ; the data of side 1
RdAddrSetup.select:
        BSR.W     xAdrDisk

;---------------------------------------------------------------------------------------------------
; RdAddr                                                                                    $03D0CE
;
; Reads the next address mark. For a GCR disk the work is in the routine at the RAM vector jRdAddr.
; In this ROM that is jtRdAddr. For an MFM disk it is mRdAddr.
;
; In:    SonyVars: drive
;        A5, A6    as from jtSetUpPoll
; Out:   see jtRdAddr, jtMRdAddr
; Uses:  D0-D5, A0-A4, DskRtnAdr
; Name:  Apple, SonyRead.a:169
; Apple: Drivers/Sony/SonyRead.a:169-177
;---------------------------------------------------------------------------------------------------
RdAddr:
        BSR.W     xGetDrv1
        TST.B     mfmDisk(A1,D1.W)
        BMI.W     xmRdAddr                      ; an MFM disk
        LEA       AdrMks(PC),A2
        MOVE.L    jRdAddr,-(SP)
        RTS                                     ; jumps to the routine in the vector

;---------------------------------------------------------------------------------------------------
; jtRdAddr                                                                                  $03D0E4
;
; Reads the next address mark that goes by under the head. Each sector starts with one. It tells
; where the head is:
;
;     D5 AA 96  track  sector  side  format  checksum  DE AA
;
; The disk cannot store all values of a byte, thus each of the 5 bytes in the middle contains only 6
; bits. The table DNib changes a disk byte into its 6 bits. The bytes come each 16 microseconds. Bit
; 7 is 1 in each disk byte, and the IWM sets bit 7 of its register only when the byte is complete.
;
; In:    A1, D1.W  SonyVars and the offset of the drive in it
;        A2        AdrMks
;        A5, A6    as from jtSetUpPoll. Interrupts are off
; Out:   D0.W      0 or more: no error. 1500 - D0 is the number of bytes before the mark. For an
;                  800K drive and a SuperDrive it is 1468 - D0 -66 = no disk data, -67 = no mark,
;                  -69 = bad checksum, -70 = bad end of the mark
;        D1.W      bit 11 = side, bits 0-10 = track
;        D2.W      sector
;        D3.B      format: bit 5 = 2 sides, bits 0-4 = interleave
;        A3        DNib - $96
;        A4        address of the IWM data register
;        SP        lower by 2 for each serial byte
;        The condition codes agree with D0.W
; Uses:  D0-D5, A0, A3, A4, DskRtnAdr
; Name:  Apple, SonyRead.a:179
; Apple: Drivers/Sony/SonyRead.a:179-289
;---------------------------------------------------------------------------------------------------
jtRdAddr:
        ; First see if any data comes. After a write, the drive gives no data for a short time
        ; (SonyRead.a:181).
        MOVEQ     #3,D3                         ; 3 bytes are sufficient
        MOVEQ     #$7F,D2                       ; the number of tries
        MOVEQ     #0,D5                         ; D5 becomes an index into the table
        MOVEA.L   IWM,A4
        ADDA.W    #q6L,A4                       ; a read of this address gives the next byte
        MOVE.L    (SP)+,DskRtnAdr               ; the stack must be free for the serial data
jtRdAddr.any:
        TST.B     (A5)                          ; serial data?
        BMI.S     jtRdAddr.anyByte
        MOVE.B    (A6),-(SP)                    ; yes: keep it. These 3 instructions come again and again below
jtRdAddr.anyByte:
        MOVE.B    (A4),D5
        DBF       D2,jtRdAddr.tested
        MOVEQ     #noNybErr,D0
        BRA.W     RdAddrXit
jtRdAddr.tested:
        BPL.S     jtRdAddr.any                  ; bit 7 = 0: no byte is complete
        SUBQ.W    #1,D3
        BNE.S     jtRdAddr.any
        ; Now look for the 3 bytes that start the mark.
        MOVE.W    #mustFindCt,D0                ; after 1500 bytes, there is no mark on the track
        TST.B     newIntf(A1,D1.W)
        BEQ.S     jtRdAddr.table
        MOVE.W    #mustFindCt-32,D0
        ; The table starts at the disk byte $96, the first legal one. Thus A3 gets the address DNib
        ; - $96, and the disk byte is the index. That address is in the middle of jtRdData.
jtRdAddr.table:
        LEA       DNibBase(PC),A3
jtRdAddr.RdAddr1:
        MOVEA.L   A2,A0                         ; the first byte of the mark again
        MOVEQ     #3,D1
jtRdAddr.find:
        MOVE.B    (A4),D5
        BPL.S     jtRdAddr.find
        TST.B     (A5)
        BMI.S     jtRdAddr.count
        MOVE.B    (A6),-(SP)
jtRdAddr.count:
        DBF       D0,jtRdAddr.compare
        MOVEQ     #noAdrMkErr,D0
        BRA.S     RdAddrXit
jtRdAddr.compare:
        CMP.B     (A0)+,D5
        BNE.S     jtRdAddr.RdAddr1              ; a different byte: start again
        SUBQ.W    #1,D1
        BNE.S     jtRdAddr.find
        ; The mark is here. Read its 5 bytes. D4 collects the checksum, the exclusive OR of all.
jtRdAddr.RdAddrMk:
        MOVE.B    (A4),D5                       ; the track byte
        BPL.S     jtRdAddr.RdAddrMk
        MOVE.B    0(A3,D5.W),D1                 ; the low 6 bits of the track
        MOVE.B    D1,D4
        ROR.W     #6,D1                         ; go to bits 10-15, thus bits 0-5 are free for the side
jtRdAddr.sector:
        MOVE.B    (A4),D5
        BPL.S     jtRdAddr.sector
        MOVE.B    0(A3,D5.W),D2
        EOR.B     D2,D4
jtRdAddr.side:
        MOVE.B    (A4),D5                       ; the side and the high bit of the track
        BPL.S     jtRdAddr.side
        MOVE.B    0(A3,D5.W),D1
        EOR.B     D1,D4
        ROL.W     #6,D1                         ; D1 = side in bit 11, track in bits 0-10
        TST.B     (A5)
        BMI.S     jtRdAddr.format
        MOVE.B    (A6),-(SP)
jtRdAddr.format:
        MOVE.B    (A4),D5
        BPL.S     jtRdAddr.format
        MOVE.B    0(A3,D5.W),D3
        EOR.B     D3,D4
jtRdAddr.sum:
        MOVE.B    (A4),D5
        BPL.S     jtRdAddr.sum
        MOVE.B    0(A3,D5.W),D5
        EOR.B     D5,D4                         ; the checksum makes the total 0
        BNE.S     jtRdAddr.BadCkSum
        ; Two more bytes must follow. If the IWM lost the bit position during the mark, they are
        ; wrong.
        MOVEQ     #1,D4
jtRdAddr.RdAddrEnd:
        MOVE.B    (A4),D5                       ; the 2 end bytes
        BPL.S     jtRdAddr.RdAddrEnd
        TST.B     (A5)
        BMI.S     jtRdAddr.endByte
        MOVE.B    (A6),-(SP)
jtRdAddr.endByte:
        CMP.B     (A0)+,D5
        BNE.S     jtRdAddr.NoSlip
        DBF       D4,jtRdAddr.RdAddrEnd
RdAddrXit:
        BRA.W     xDskRtn
jtRdAddr.BadCkSum:
        MOVEQ     #badCksmErr,D0
        BRA.S     RdAddrXit
jtRdAddr.NoSlip:
        MOVEQ     #badBtSlpErr,D0
        BRA.S     RdAddrXit
DtaMks:
        ; The bytes that start and end a data mark. jtRdData gets this address in A1.
        DC.B      $D5,$AA,$AD,$DE,$AA           ; start: D5 AA AD. End: DE AA
        DC.B      $FF                           ; the byte after the end. jtRdData does not read it

;---------------------------------------------------------------------------------------------------
; RdData                                                                                    $03D1A2
;
; Reads the data of a sector. For a GCR disk the work is in the routine at the RAM vector jRdData.
; In this ROM that is jtRdData. Copy protection programs put their own routine there
; (SonyRWT.a:654-656). The driver sees that and then does not use its track cache. For an MFM disk
; the routine is mRdData.
;
; In:    as from jtRdAddr or jtMRdAddr; A0 = buffer for 512 bytes
; Out:   see jtRdData, jtMRdData
; Uses:  D0-D7, A0-A2, DskRtnAdr
; Name:  Apple, SonyRead.a:331
; Apple: Drivers/Sony/SonyRead.a:331-339
;---------------------------------------------------------------------------------------------------
RdData:
        BSR.W     xGetDrv1
        TST.B     mfmDisk(A1,D1.W)
        BMI.W     xmRdData                      ; an MFM disk
        LEA       DtaMks(PC),A1
        MOVE.L    jRdData,-(SP)
        RTS                                     ; jumps to the routine in the vector

;---------------------------------------------------------------------------------------------------
; jtRdData                                                                                  $03D1B8
;
; Reads the data mark after an address mark. The mark has 3 start bytes, the sector number, 524 data
; bytes, a checksum of 3 bytes, and 2 end bytes. The first 12 data bytes are the file tags. They go
; to BufTgFNum. The other 512 go to the buffer, or the routine compares them with the buffer if
; DskVerify is not 0.
;
; The disk has 4 bytes for each 3 bytes of data A, B and C. The first disk byte contains the 2 high
; bits of each: 00 A7 A6 B7 B6 C7 C6. The next 3 contain the 6 low bits of A, B and C.
;
; The data is also scrambled with the checksum. The checksum has 3 parts, SA, SB and SC. For each
; group, SC first rotates left by 1 bit. Then A = byte XOR SC, SA = SA + A, B = byte XOR SA, SB = SB
; + B, C = byte XOR SB, SC = SC + C. Each addition also adds the X flag: for SA, this is the bit
; that went around in SC, for SB the carry of SA, and for SC the carry of SB.
;
; All this occurs while the sector goes by, with 16 microseconds for each disk byte. The loops do
; not test for illegal disk bytes. The checksum finds them. There is time for a test: 4 disk bytes
; are 501 clock cycles. The compare loop uses 340 of them or less for 4 bytes, without wait states.
; The 4 tests add 44.
;
; In:    A0        buffer for 512 bytes
;        A1        DtaMks
;        A3        DNib - $96
;        A4        address of the IWM data register
;        A5, A6    as from jtSetUpPoll. Interrupts are off
;        DskVerify  0 = read, other = compare
; Out:   D0.W      0, or -71 = no data mark, -72 = bad checksum, -73 = bad end of the mark, -68 =
;                  the buffer has other data
;        TagData+1  sector number, then the 12 bytes of tags
;        SP        lower by 2 for each serial byte
;        The condition codes agree with D0.W
; Uses:  D0-D7, A0-A2, DskRtnAdr
; Name:  Apple, SonyRead.a:341
; Apple: Drivers/Sony/SonyRead.a:341-604
;---------------------------------------------------------------------------------------------------
jtRdData:
        MOVE.L    (SP)+,DskRtnAdr
        MOVEQ     #$30,D2                       ; the mark must come in the next 48 bytes
        MOVEQ     #0,D3                         ; D3 becomes an index into the table
        MOVEQ     #$FFFFFFC0,D0                 ; mask for the 2 high bits of a byte
        MOVE.L    #$1FE000A,D4                  ; 2 counters: 12 tag bytes in the low word, 512 bytes in the high word
        MOVEQ     #0,D5                         ; SA
        MOVEQ     #0,D6                         ; SB
        MOVEQ     #0,D7                         ; SC
jtRdData.RdData1:
        MOVEA.L   A1,A2                         ; the first byte of the mark again
        MOVEQ     #3,D1
jtRdData.find:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.find
        TST.B     (A5)
        BMI.S     jtRdData.count
        MOVE.B    (A6),-(SP)
jtRdData.count:
        DBF       D2,jtRdData.compare
        MOVEQ     #noDtaMkErr,D0
        BRA.S     RdAddrXit
jtRdData.compare:
        CMP.B     (A2)+,D3
        BNE.S     jtRdData.RdData1
        SUBQ.W    #1,D1
        BNE.S     jtRdData.find
jtRdData.sector:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.sector
        LEA       TagData+1,A1
        MOVE.B    0(A3,D3.W),(A1)+
        ; The loop for the tags. Each pass reads 4 disk bytes and makes 3 bytes.
jtRdData.RdData2:
        TST.B     (A5)                          ; serial data?
        BMI.S     jtRdData.tagHigh
        MOVE.B    (A6),-(SP)
jtRdData.tagHigh:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.RdData2
        MOVE.B    0(A3,D3.W),D1                 ; 00 A7 A6 B7 B6 C7 C6
        ROL.B     #2,D1                         ; the bits of A go to the top
        MOVE.B    D1,D2
        AND.B     D0,D2                         ; only A7 and A6
jtRdData.tagA:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.tagA
        OR.B      0(A3,D3.W),D2                 ; the 6 low bits of A
        MOVE.B    D7,D3                         ; these 2 instructions only copy bit 7 of SC into the X flag
        ADD.B     D7,D3
        ROL.B     #1,D7                         ; SC rotates
        EOR.B     D7,D2                         ; A
        MOVE.B    D2,(A1)+
        ADDX.B    D2,D5                         ; SA = SA + A + X
        ROL.B     #2,D1                         ; the bits of B go to the top
        MOVE.B    D1,D2
        AND.B     D0,D2
jtRdData.tagB:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.tagB
        OR.B      0(A3,D3.W),D2
        EOR.B     D5,D2                         ; B
        MOVE.B    D2,(A1)+
        ADDX.B    D2,D6                         ; SB = SB + B + X
        ROL.B     #2,D1                         ; the bits of C go to the top
        AND.B     D0,D1
        TST.B     (A5)
        BMI.S     jtRdData.tagC
        MOVE.B    (A6),-(SP)
jtRdData.tagC:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.tagC
        OR.B      0(A3,D3.W),D1
        EOR.B     D6,D1                         ; C
        MOVE.B    D1,(A1)+
        ADDX.B    D1,D7                         ; SC = SC + C + X
        ; SUBQ changes the X flag. This has no effect, because the next pass sets X from bit 7 of
        ; SC.
        SUBQ.W    #3,D4
        BPL.S     jtRdData.RdData2              ; 4 passes
        SWAP      D4                            ; now the counter for the 512 bytes
        TST.B     DskVerify
        BEQ.S     jtRdData.RdData3A             ; read
        BRA.S     jtRdData.RdVer1               ; compare
        ; The loop for the 512 bytes of data. It is the same as above, but with the buffer of the
        ; caller.
jtRdData.RdData3:
        TST.B     (A5)                          ; serial data?
        BMI.S     jtRdData.RdData3A
        MOVE.B    (A6),-(SP)
jtRdData.RdData3A:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.RdData3
        MOVE.B    0(A3,D3.W),D1
        ROL.B     #2,D1
        MOVE.B    D1,D2
        AND.B     D0,D2
jtRdData.dataA:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.dataA
        OR.B      0(A3,D3.W),D2
        MOVE.B    D7,D3
        ADD.B     D7,D3
        ROL.B     #1,D7
        EOR.B     D7,D2                         ; A
        MOVE.B    D2,(A0)+
        ADDX.B    D2,D5
        ROL.B     #2,D1
        MOVE.B    D1,D2
        AND.B     D0,D2
jtRdData.dataB:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.dataB
        OR.B      0(A3,D3.W),D2
        EOR.B     D5,D2                         ; B
        MOVE.B    D2,(A0)+
        ADDX.B    D2,D6
        TST.W     D4                            ; 512 = 170 * 3 + 2
        BEQ.S     jtRdData.RdCkSum              ; the last group has no C
        ROL.B     #2,D1
        AND.B     D0,D1
        TST.B     (A5)
        BMI.S     jtRdData.dataC
        MOVE.B    (A6),-(SP)
jtRdData.dataC:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.dataC
        OR.B      0(A3,D3.W),D1
        EOR.B     D6,D1                         ; C
        MOVE.B    D1,(A0)+
        ADDX.B    D1,D7
        SUBQ.W    #3,D4
        BRA.S     jtRdData.RdData3
        ; The same loop again, but it compares the data with the buffer.
jtRdData.RVerify:
        TST.B     (A5)                          ; serial data?
        BMI.S     jtRdData.RdVer1
        MOVE.B    (A6),-(SP)
jtRdData.RdVer1:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.RVerify
        MOVE.B    0(A3,D3.W),D1
        ROL.B     #2,D1
        MOVE.B    D1,D2
        AND.B     D0,D2
jtRdData.verA:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.verA
        OR.B      0(A3,D3.W),D2
        MOVE.B    D7,D3
        ADD.B     D7,D3
        ROL.B     #1,D7
        EOR.B     D7,D2                         ; A
        CMP.B     (A0)+,D2
        BNE.S     jtRdData.toDiff               ; this branch goes to the BNE at $03D310, because the error exit is too far away
        ADDX.B    D2,D5
        ROL.B     #2,D1
        MOVE.B    D1,D2
        AND.B     D0,D2
jtRdData.verB:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.verB
        OR.B      0(A3,D3.W),D2
        EOR.B     D5,D2                         ; B
        CMP.B     (A0)+,D2
        BNE.S     jtRdData.RdVerErr
        ADDX.B    D2,D6
        TST.W     D4
        BEQ.S     jtRdData.RdCkSum
        ROL.B     #2,D1
        AND.B     D0,D1
DNibBase:
        TST.B     (A5)                          ; serial data? (The label is for jtRdAddr: this address is also DNib - $96)
        BMI.S     jtRdData.verC
        MOVE.B    (A6),-(SP)
jtRdData.verC:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.verC
        OR.B      0(A3,D3.W),D1
        EOR.B     D6,D1                         ; C
        CMP.B     (A0)+,D1
jtRdData.toDiff:
        BNE.S     jtRdData.RdVerErr             ; a different byte
        ADDX.B    D1,D7
        SUBQ.W    #3,D4
        BRA.S     jtRdData.RVerify
        ; Read the 3 parts of the checksum, again as 4 disk bytes. Here the code tests for illegal
        ; bytes: their table value is $FF.
jtRdData.RdCkSum:
        TST.B     (A5)                          ; serial data?
        BMI.S     jtRdData.sumHigh
        MOVE.B    (A6),-(SP)
jtRdData.sumHigh:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.sumHigh
        MOVE.B    0(A3,D3.W),D1
        BMI.S     jtRdData.DCkSumBad
        ROL.B     #2,D1
        MOVE.B    D1,D2
        AND.B     D0,D2
jtRdData.sumA:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.sumA
        MOVE.B    0(A3,D3.W),D3
        BMI.S     jtRdData.DCkSumBad
        OR.B      D3,D2
        CMP.B     D2,D5                         ; SA must agree
        BNE.S     jtRdData.DCkSumBad
        ROL.B     #2,D1
        MOVE.B    D1,D2
        AND.B     D0,D2
jtRdData.sumB:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.sumB
        MOVE.B    0(A3,D3.W),D3
        BMI.S     jtRdData.DCkSumBad
        OR.B      D3,D2
        CMP.B     D2,D6                         ; SB must agree
        BNE.S     jtRdData.DCkSumBad
        ROL.B     #2,D1
        AND.B     D0,D1
        TST.B     (A5)
        BMI.S     jtRdData.sumC
        MOVE.B    (A6),-(SP)
jtRdData.sumC:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.sumC
        MOVE.B    0(A3,D3.W),D3
        BMI.S     jtRdData.DCkSumBad
        OR.B      D3,D1
        CMP.B     D1,D7                         ; SC must agree
        BEQ.S     jtRdData.RdSlip
jtRdData.DCkSumBad:
        MOVEQ     #badDCksum,D0
        BRA.S     jtRdData.RdDataXit
jtRdData.RdVerErr:
        MOVEQ     #dataVerErr,D0
        BRA.S     jtRdData.RdDataXit
        ; At the end, 2 more bytes must follow.
jtRdData.RdSlip:
        MOVEQ     #1,D4
jtRdData.end:
        MOVE.B    (A4),D3
        BPL.S     jtRdData.end
        TST.B     (A5)
        BMI.S     jtRdData.endByte
        MOVE.B    (A6),-(SP)
jtRdData.endByte:
        CMP.B     (A2)+,D3
        BNE.S     jtRdData.NoDSlip
        DBF       D4,jtRdData.end
        MOVEQ     #0,D0
jtRdData.RdDataXit:
        BRA.W     xDskRtn
jtRdData.NoDSlip:
        MOVEQ     #badDBtSlp,D0
        BRA.S     jtRdData.RdDataXit
DNib:
        DC.B      $00,$01,$FF,$FF,$02,$03,$FF,$04,$05,$06 ; $96-$9F
        DC.B      $FF,$FF,$FF,$FF,$FF,$FF,$07,$08,$FF,$FF,$FF,$09,$0A,$0B,$0C,$0D ; $A0-$AF
        DC.B      $FF,$FF,$0E,$0F,$10,$11,$12,$13,$FF,$14,$15,$16,$17,$18,$19,$1A ; $B0-$BF
        DC.B      $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$1B,$FF,$1C,$1D,$1E ; $C0-$CF
        DC.B      $FF,$FF,$FF,$1F,$FF,$FF,$20,$21,$FF,$22,$23,$24,$25,$26,$27,$28 ; $D0-$DF
        DC.B      $FF,$FF,$FF,$FF,$FF,$29,$2A,$2B,$FF,$2C,$2D,$2E,$2F,$30,$31,$32 ; $E0-$EF
        DC.B      $FF,$FF,$33,$34,$35,$36,$37,$38,$FF,$39,$3A,$3B,$3C,$3D,$3E,$3F ; $F0-$FF
AdrMkTbl:
        ; The empty marks of one sector, 27 bytes. FillInMarks puts the values in the place of the
        ; zeros. DoFormat also uses the first 6 bytes as a sync group, and the bytes DE AA FF FF as
        ; the end of the data.
        DC.B      $FF,$3F,$CF,$F3,$FC,$FF       ; sync group
        DC.B      $D5,$AA,$96,0,0,0,0,0,$DE,$AA,$FF ; address mark: track, sector, side, format, checksum
        DC.B      $FF,$3F,$CF,$F3,$FC,$FF       ; sync group
        DC.B      $D5,$AA,$AD,0                 ; data mark: sector
        DC.B      0                             ; makes the length even

;---------------------------------------------------------------------------------------------------
; CtlFormat                                                                                 $03D41A
;
; Control call 6: formats the disk in a drive. csParam tells the format:
;
;     0  an MFM disk keeps its format. A GCR disk gets 2 sides if the drive has 2 heads, thus a
;        400K disk becomes an 800K disk. A 2 MB disk with a GCR format becomes a 1440K disk
;     1  400K on a 1 MB disk, or 1440K on a 2 MB disk
;     2  800K, on a 1 MB disk. A drive with 1 head makes a 400K disk
;     3  720K, on a 1 MB disk in a SuperDrive
;
; The first read or write of a disk finds its type: 1 MB or 2 MB, GCR or MFM. A format before that
; uses the type of the disk before it.
;
; Only a SuperDrive on a SWIM finds a 2 MB disk. With a different drive, 1 is always 400K.
; The data of all sectors is 0 on a GCR disk, and $F6 on an MFM disk. The routine gives wPrErr for a
; disk with write protection. The driver of the first SE does not look (SonyFormat.a:63).
;
; In:    A0        the parameter block, with the format in csParam
;        A1, D1.W  SonyVars and the offset of the drive in it
; Out:   D0.W      result. The driver ends at POffExit. A failed seek gives 0, see SpdSeek
; Uses:  D0-D7, A0-A6, and what the driver and the completion routine change
; Name:  Apple, SonyFormat.a:105
; Apple: Drivers/Sony/SonyFormat.a:105-205
;---------------------------------------------------------------------------------------------------
CtlFormat:
        SUBA.W    #512,SP                       ; the marks of all sectors: 12 * 27 = 324 bytes of the 512
        MOVE.L    SP,diskBuffer(A1)
        MOVE.W    csParam(A0),D4                ; the format that the caller wants
        BEQ.S     CtlFormat.chip                ; 0: MFM or GCR, as the disk is now
        ; D3 = the largest number that is possible for this drive and disk.
        MOVEQ     #2,D3                         ; 400K and 800K
        MOVE.B    isSWIM(A1),D0
        AND.B     mfmDrive(A1,D1.W),D0
        BPL.S     CtlFormat.range               ; no SWIM or no SuperDrive
        MOVEQ     #3,D3                         ; 720K also
        TST.B     twoMegFmt(A1,D1.W)
        BPL.S     CtlFormat.range               ; a 1 MB disk
        MOVEQ     #1,D3                         ; a 2 MB disk: only 1440K
CtlFormat.range:
        MOVEQ     #paramErr,D0
        CMP.W     D3,D4
        BHI.W     FmtVerExit                    ; not possible: paramErr
        CMPI.W    #3,D4
        SEQ       D0                            ; $FF: 720K
        OR.B      twoMegFmt(A1,D1.W),D0         ; or a 2 MB disk
        SMI       mfmDisk(A1,D1.W)              ; $FF: an MFM format
CtlFormat.chip:
        TST.B     isSWIM(A1)
        BPL.S     CtlFormat.select              ; an IWM
        BSR.W     xSetChipMode                  ; the registers for this format
        BNE.W     FmtVerExit                    ; the chip does not accept its mode
CtlFormat.select:
        BSR.W     xDiskSelect                   ; the change of the registers can remove the selection
        TST.B     mfmDisk(A1,D1.W)
        SMI       twoSided(A1)
        BMI.S     CtlFormat.sides               ; MFM: always 2 sides
        TST.B     sides(A1,D1.W)                ; bit 7 = 1: a drive with 2 heads
        SMI       twoSided(A1)
        BPL.S     CtlFormat.sides               ; a 400K drive has one side only
        SUBQ.W    #1,D4                         ; 1 = 400K
        BNE.S     CtlFormat.sides
        CLR.B     twoSided(A1)
CtlFormat.sides:
        TST.B     twoSided(A1)
        SNE       twoSideFmt(A1,D1.W)           ; reads and writes use this
        MOVE.W    #7,gapSync(A1)                ; the number of sync groups between 2 sectors, at the start
        BSR.W     FVPowerUp                     ; gives power to the motor and waits
        MOVEQ     #wrProtAdr,D0
        BSR.W     xAdrAndSense
        BMI.S     CtlFormat.fill                ; not protected
        MOVEQ     #wPrErr,D0
        BRA.S     FmtVerExit
CtlFormat.fill:
        MOVEA.L   SonyVars,A1
        MOVEA.L   diskBuffer(A1),A0
        LEA       AdrMkTbl(PC),A1
        ; Fill the buffer with 12 copies of the empty marks. No GCR track has more sectors.
        MOVEQ     #12-1,D0
CtlFormat.copy:
        MOVEQ     #27-1,D1
        MOVEA.L   A1,A2
CtlFormat.byte:
        MOVE.B    (A2)+,(A0)+
        DBF       D1,CtlFormat.byte
        DBF       D0,CtlFormat.copy
        BSR.W     xGetDrv1
        CLR.W     sideTrack(A1)                 ; track 0
        ; Format the tracks, from 0 to 79.
CtlFormat.TrackLoop:
        BSR.S     SpdSeek                       ; a seek, with a test of the speed
        BNE.S     FmtVerExit
        BSR.W     xGetDrv1
        TST.B     mfmDisk(A1,D1.W)
        BPL.S     CtlFormat.gcr                 ; a GCR disk
        BSR.W     xmFmtTrack                    ; both sides
        BRA.S     CtlFormat.tested
CtlFormat.gcr:
        BSR.W     FormatTrack                   ; both sides, if the disk has 2
CtlFormat.tested:
        BNE.S     FmtVerExit
        BSR.W     xGetDrv1
        BCLR      #3,sideTrack(A1)              ; back to side 0
        ADDQ.W    #1,sideTrack(A1)
        CMPI.W    #80,sideTrack(A1)
        BLT.S     CtlFormat.TrackLoop
        MOVEQ     #0,D0
FmtVerExit:
        ADDA.W    #512,SP                       ; release the buffer
        BRA.W     xDskRWOff
FmtFreqTbl:
        ; The speed limits for the format, as values of GetFreq1. Each pair is 1 percent above and 1
        ; percent below the correct speed of the class. For a usual access the limits are 2 percent.
        DC.W      $11BC,$1162                   ; tracks 0-15: 394 turns per minute
        DC.W      $1359,$12F7                   ; tracks 16-31: 429
        DC.W      $1549,$14DD                   ; tracks 32-47: 472
        DC.W      $17A6,$172E                   ; tracks 48-63: 525
        DC.W      $1A9A,$1A14                   ; tracks 64-79: 590

;---------------------------------------------------------------------------------------------------
; SpdSeek                                                                                   $03D512
;
; Moves the head to a track and waits until it is there. For a 400K drive, it also measures the
; speed at the first track of each speed class. It corrects the speed code until the speed is in the
; limits.
;
; This routine has a bug. If the seek fails, it returns with the condition "not equal", but D0 is 0
; from the wait in FmtVerSeek. The error code is only in the variable track. Thus CtlFormat stops
; and tells its caller that all is correct. The drivers of 1985 and 1986 have the same bug.
;
; In:    A1    SonyVars. sideTrack = the track
; Out:   D0.W  0, or spdAdjErr. The condition codes: Z = 1 if there is no error
; Uses:  D0-D2, D4-D7, A0-A6, and what the Time Manager tasks change
; Name:  Apple, SonyFormat.a:220
; Apple: Drivers/Sony/SonyFormat.a:220-230, without the part for the speed
;---------------------------------------------------------------------------------------------------
SpdSeek:
        MOVE.B    badSpdInit(A1),badSpdCnt(A1)  ; for 8 new tries
SpdSeek.CkDrift:
        MOVE.W    sideTrack(A1),D6              ; one more try
        BSR.W     FmtVerSeek
        BSR.W     xGetDrv1
        MOVE.W    0(A1,D1.W),D6                 ; the track, or a negative error code
        BMI.S     SpdSeekXit                    ; an error: D6 has the code, but D0 does not
        TST.B     newIntf(A1,D1.W)
        BMI.S     SpdSeekOK                     ; an 800K drive controls its own speed
        MOVEQ     #$F,D0                        ; 16 tracks in each class
        AND.B     D6,D0
        BNE.S     SpdSeekOK                     ; not the first track of a class
        LSR.W     #4,D6
        LSL.W     #3,D6                         ; 8 * class, for the table of the drive
        LEA       trkSpeedTbl(A1,D1.W),A2
        LEA       tSTblTicks(A2,D6.W),A2        ; A2 = time of the last speed check
        MOVE.L    Ticks,D2
        MOVE.L    D2,(A2)
        LEA       SpdSeek.measured(PC),A3       ; GetFreq1 returns to this address
        BRA.W     xGetFreq1
SpdSeek.measured:
        BMI.S     SpdSeekErr                    ; no speed pulses
        MOVE.W    -(A2),D0                      ; D0 = change of the code for 2 percent
        LSR.W     #1,D0                         ; here for 1 percent
        LEA       FmtFreqTbl(PC),A0
        LSR.W     #1,D6                         ; 4 * class
        ADDA.W    D6,A0
        CMP.W     (A0)+,D4                      ; D4 = the speed value
        BGT.S     SpdSeek.adjust                ; above the upper limit: a lower code
        NEG.W     D0                            ; the other case: a higher code
        CMP.W     (A0),D4
        BGT.S     SpdSeekOK                     ; above the lower limit: correct
SpdSeek.adjust:
        SUB.W     D0,-(A2)                      ; correct the speed code of the class
        CLR.L     tSTblTicks(A2)                ; time of the last check = 0: not valid
        SUBQ.B    #1,badSpdCnt(A1)
        BPL.S     SpdSeek.CkDrift

;---------------------------------------------------------------------------------------------------
; SpdSeekErr                                                                                $03D574
;
; The error exit of SpdSeek: the speed is not in the limits after all tries, or the drive gives no
; speed pulses.
;
; In:    none
; Out:   D0.W  spdAdjErr. The condition codes agree with it
; Uses:  D0
; Name:  ours
;---------------------------------------------------------------------------------------------------
SpdSeekErr:
        MOVEQ     #spdAdjErr,D0
        BRA.S     SpdSeekXit
SpdSeekOK:
        MOVEQ     #noErr,D0
SpdSeekXit:
        RTS

;---------------------------------------------------------------------------------------------------
; FormatTrack                                                                               $03D57C
;
; Formats a track, on one side or on 2. After the write, it reads the first address mark that comes.
; That must be sector 0. The gap before it can have one sync group less than the others, but not 2.
; If there is too little gap, the last sector can overwrite the first one. The routine then
; decreases the number of sync groups and writes this side again. The gap can also be longer than
; necessary by 2 sync groups or more for each sector. Then the next side gets one sync group more
; before each sector.
;
; In:    A1    SonyVars. sideTrack = side 0 and the track, twoSided, gapSync = sync groups before
;              each sector
; Out:   D0.W  0 or an error code, also in DskErr. The condition codes agree with it
;        gapSync  the number for the next side
; Uses:  D0-D6, A0-A6
; Name:  Apple, SonyFormat.a:241
; Apple: Drivers/Sony/SonyFormat.a:241-312
;---------------------------------------------------------------------------------------------------
FormatTrack:
        BSR.W     xGetDrv1
        MOVE.W    sideTrack(A1),D6
        MOVE.W    D6,D1
        BCLR      #11,D1                        ; remove the side
        LSR.W     #4,D1                         ; speed class, 0-4
        MOVEQ     #$C,D0                        ; 12 sectors in the tracks 0-15, then 1 less for each class
        SUB.W     D1,D0
        MOVE.W    D0,sectCnt(A1)
        BSR.W     FillInMarks                   ; put track, side and sectors into the marks
FormatTrack.FmtTrk1:
        BSR.S     DoFormat                      ; this prevents interrupts
        BEQ.S     FormatTrack.check             ; no error
        BSR.W     toEmptyPD
        ANDI.W    #$F8FF,SR                     ; let interrupts occur again
        BRA.W     FormatTrack.FTExit            ; a write error: stop
        ; Interrupts are off until here, thus this is the first mark after the end of the write.
        ; RdAddr calls GetDrv1, thus its count starts at the correct value: 1468 for an 800K drive
        ; or a SuperDrive, 1500 for a 400K drive. In the first SE, RdAddr gets an incorrect A1 and
        ; D1 here.
FormatTrack.check:
        BSR.W     RdAddr
        BMI.S     FormatTrack.checked           ; no mark, or a bad one
        TST.B     D2
        BEQ.S     FormatTrack.checked           ; sector 0: correct
        MOVEQ     #fmt1Err,D0                   ; the first mark is not there, because the last sector is in its place
FormatTrack.checked:
        BSR.W     toEmptyPD
        ANDI.W    #$F8FF,SR                     ; let interrupts occur again
        LEA       gapSync(A1),A0
        ; There is a fault here. The interrupts are on again, thus a different driver can
        ; change DskErr before this read. D0 also has the value, thus the read is not necessary
        ; (SonyPatches.a:15-18).
        MOVE.W    DskErr,D0                     ; D0 = 1468 - number of bytes before the mark
        BMI.S     FormatTrack.DecrSn1           ; an error: try again with a smaller gap
        MOVE.L    #mustFindCt+4,D2
        SUB.W     D0,D2                         ; the number of disk bytes before the mark of sector 0, plus 36
        DIVU.W    #5,D2                         ; the IWM reads a sync group as 5 bytes
        MOVE.W    #fmt2Err,DskErr               ; the error, if the gap is too small
        SUB.W     (A0),D2                       ; the difference from the usual gap
        BMI.S     FormatTrack.DecrSync
        EXT.L     D2
        DIVU.W    sectCnt(A1),D2                ; divide it by the number of sectors
        BEQ.S     FormatTrack.FTExitOK          ; no change
        SUBQ.W    #1,D2
        BEQ.S     FormatTrack.FTExitOK          ; only 1 for each sector: no change
        ADDQ.W    #1,(A0)                       ; next time 1 more
FormatTrack.FTExitOK:
        BSR.W     xGetDrv1                      ; this side is complete
        BSET      #3,sideTrack(A1)              ; bit 11 of the word: side 1
        BNE.S     FormatTrack.good              ; side 1 is complete
        TST.B     twoSided(A1)
        BNE.S     FormatTrack                   ; format side 1
FormatTrack.good:
        CLR.W     DskErr
FormatTrack.FTExit:
        MOVE.W    DskErr,D0
        RTS
FormatTrack.DecrSync:
        ADDQ.W    #1,D2
        BEQ.S     FormatTrack.FTExitOK          ; only one sync group less: good
FormatTrack.DecrSn1:
        SUBQ.W    #1,(A0)                       ; use one sync group less
        CMPI.W    #minSync,(A0)
        BLT.S     FormatTrack.FTExit            ; a smaller gap is not possible: an error
        BRA.S     FormatTrack.FmtTrk1

;---------------------------------------------------------------------------------------------------
; DoFormat                                                                                  $03D614
;
; Writes one side of a track: 200 sync groups, and then all sectors, without a stop. For each sector
; it writes the sync groups of the gap and the marks from the buffer. Then come 703 bytes of data
; and checksum for zeros, and the end bytes.
;
; In:    D6.W  side and track. the head is there and the speed is correct
;        A1    not used. SonyVars has twoSided, diskBuffer = the marks, sectCnt, gapSync
; Out:   D0.W  0, or wrUnderrun. The condition codes agree with it
;        SP    lower by 2 for each serial byte
;        SR    no interrupts
; Uses:  D0-D4, A0-A6, DskRtnAdr
; Name:  Apple, SonyFormat.a:343
; Apple: Drivers/Sony/SonyFormat.a:343-510
;---------------------------------------------------------------------------------------------------
DoFormat:
        MOVE.L    (SP)+,DskRtnAdr               ; the stack must be free for the serial data
        MOVEQ     #rdDtaAdr,D0                  ; side 0
        MOVEA.L   SonyVars,A1
        TST.B     twoSided(A1)
        BEQ.S     DoFormat.select
        BTST      #11,D6                        ; side 1?
        BEQ.S     DoFormat.select
        MOVEQ     #rdDta1Adr,D0                 ; yes
DoFormat.select:
        BSR.W     xAdrDisk
        MOVEQ     #4,D0
        BSR.W     SetUpPoll
        MOVEA.L   IWM,A4
        LEA       q6H(A4),A3
        MOVEA.L   diskBuffer(A1),A0
        MOVE.W    sectCnt(A1),D0
        MOVE.W    gapSync(A1),D1
        SUBQ.W    #2,D1                         ; 1 less for DBF, and 1 less because the marks start with a sync group
        LEA       AdrMkTbl(PC),A1
        MOVE.W    #200-1,D3
        TST.B     (A3)
        MOVE.B    D3,q7H(A4)                    ; this starts the write. The value is not important
        LEA       q6L(A4),A4                    ; bit 7 = 1: the IWM can get a byte
        ; The sync groups at the start of the track.
DoFormat.WrStrtSync:
        MOVEA.L   A1,A2
        MOVEQ     #2,D2
DoFormat.WSS1:
        MOVE.B    (A2)+,D4
DoFormat.wait1:
        TST.B     (A4)
        BPL.S     DoFormat.wait1
        MOVE.B    D4,(A3)
        MOVE.B    (A2)+,D4
        TST.B     (A5)                          ; serial data?
        BMI.S     DoFormat.wait2
        MOVE.B    (A6),-(SP)                    ; yes: keep it
DoFormat.wait2:
        TST.B     (A4)
        BPL.S     DoFormat.wait2
        MOVE.B    D4,(A3)
        DBF       D2,DoFormat.WSS1
        DBF       D3,DoFormat.WrStrtSync
        ; The gap before a sector.
DoFormat.WrNxtSect:
        MOVE.W    D1,D3
DoFormat.gap:
        MOVEA.L   A1,A2
        MOVEQ     #5,D2
DoFormat.gapByte:
        TST.B     (A4)
        BPL.S     DoFormat.gapByte
        MOVE.B    (A2)+,(A3)
        TST.B     (A5)
        BMI.S     DoFormat.gapNext
        MOVE.B    (A6),-(SP)
DoFormat.gapNext:
        DBF       D2,DoFormat.gapByte
        DBF       D3,DoFormat.gap
        ; The marks, from the buffer.
        MOVEQ     #27-1,D2
DoFormat.marks:
        TST.B     (A4)
        BPL.S     DoFormat.marks
        MOVE.B    (A0)+,(A3)
        TST.B     (A5)
        BMI.S     DoFormat.marksNext
        MOVE.B    (A6),-(SP)
DoFormat.marksNext:
        DBF       D2,DoFormat.marks
        ; The data: 699 bytes for 524 zeros and 4 bytes for the checksum. $96 is the disk byte for
        ;           0.
        MOVE.W    #703-1,D2
DoFormat.data:
        TST.B     (A4)
        BPL.S     DoFormat.data
        MOVE.B    #$96,(A3)
        TST.B     (A5)
        BMI.S     DoFormat.dataNext
        MOVE.B    (A6),-(SP)
DoFormat.dataNext:
        DBF       D2,DoFormat.data
        MOVEQ     #3,D2
        ADDQ.W    #8,A2                         ; the bytes DE AA FF FF in AdrMkTbl
DoFormat.end:
        TST.B     (A4)
        BPL.S     DoFormat.end
        MOVE.B    (A2)+,(A3)
        DBF       D2,DoFormat.end
        SUBQ.W    #1,D0
        BGT.S     DoFormat.WrNxtSect
        MOVE.B    (A4),D0                       ; the state of the IWM
        MOVEQ     #0,D2
        BTST      #6,D0                         ; bit 6 = 0: the IWM had no byte to write
        BNE.S     DoFormat.noError
        MOVEQ     #wrUnderrun,D0
        BRA.S     DoFormat.off
DoFormat.noError:
        MOVEQ     #0,D0
DoFormat.off:
        TST.B     q7L-q6H(A3)                   ; the write stops
        MOVE.L    DskRtnAdr,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; FillInMarks                                                                               $03D6F0
;
; Puts the values for one side of a track into the marks in the buffer. The sectors of the second
; half go between those of the first half: 0, 6, 1, 7, 2, 8 and so on for 12 or 11 sectors. For 10
; or 9 sectors the sequence is 0, 5, 1, 6, and for 8 it is 0, 4, 1, 5. Thus the Macintosh has the
; time of one sector to process the data before the next sector number comes.
;
; In:    D0.W  number of sectors on this track
;        D6.W  side and track
;        SonyVars  diskBuffer, twoSided
; Out:   the buffer
; Uses:  no registers
; Name:  Apple, SonyFormat.a:536
; Apple: Drivers/Sony/SonyFormat.a:536-586
;---------------------------------------------------------------------------------------------------
FillInMarks:
        MOVEM.L   D0-A1,-(SP)
        MOVEA.L   SonyVars,A1
        MOVEA.L   diskBuffer(A1),A0
        MOVEQ     #fmtByte,D3                   ; one side, interleave 2
        TST.B     twoSided(A1)
        BEQ.S     FillInMarks.format
        MOVEQ     #fmt2Byte,D3
FillInMarks.format:
        MOVEA.L   niblTbl,A1
        MOVE.B    0(A1,D3.W),D7                 ; D7 = disk byte for the format
        MOVE.B    D3,D5                         ; D5 collects the checksum
        MOVEQ     #$3F,D3
        AND.B     D6,D3                         ; the 6 low bits of the track
        MOVE.B    0(A1,D3.W),D2                 ; D2 = disk byte for the track
        EOR.B     D3,D5
        LSR.W     #6,D6                         ; the side and the high bit of the track
        EOR.B     D6,D5
        MOVE.B    0(A1,D6.W),D6                 ; D6 = disk byte for the side
        MOVE.W    D0,D1                         ; half of the sectors, up to the next integer
        SUBQ.W    #1,D1
        LSR.W     #1,D1
        ADDQ.W    #1,D1
        SWAP      D1                            ; the high word of D1 = the next sector of the second half
        CLR.W     D1                            ; the low word of D1 = the next sector of the first half
FillInMarks.sector:
        MOVE.B    0(A1,D1.W),D3                 ; D3 = disk byte for the sector
        MOVEQ     #0,D4
        MOVE.B    D5,D4
        EOR.B     D1,D4                         ; D4 = checksum
        ADDA.W    #9,A0                         ; after the sync group and the bytes D5 AA 96
        MOVE.B    D2,(A0)+
        MOVE.B    D3,(A0)+
        MOVE.B    D6,(A0)+
        MOVE.B    D7,(A0)+
        MOVE.B    0(A1,D4.W),(A0)+
        ADDA.W    #$C,A0                        ; after the end bytes, the sync group, and the bytes D5 AA AD
        MOVE.B    D3,(A0)+
        ADDQ.W    #1,D1
        SWAP      D1                            ; the other half
        SUBQ.W    #1,D0
        BNE.S     FillInMarks.sector
        MOVEM.L   (SP)+,D0-A1
        RTS

;---------------------------------------------------------------------------------------------------
; CtlVerify                                                                                 $03D75C
;
; Control call 5: reads all sectors of a disk, from track 79 to track 0, to see if the format is
; good.
;
; There is a fault here. If the position of the head is not known, as for a new disk, the first seek
; stops at track 0. VerTrack does not compare the track. Thus the routine reads track 0 and not
; track 79, and gives no error for a bad track 79 of a GCR disk. For an MFM disk, mVerTrack compares
; the track, thus a good disk gives verErr.
;
; In:    A1, D1.W  SonyVars and the offset of the drive in it
; Out:   D0.W      result. The driver ends at POffExit
; Uses:  D0-D7, A0-A6, and what the driver and the completion routine change
; Name:  Apple, SonyFormat.a:603
; Apple: Drivers/Sony/SonyFormat.a:603-650
;---------------------------------------------------------------------------------------------------
CtlVerify:
        SUBA.W    #512,SP                       ; a buffer for one sector
        MOVE.L    SP,diskBuffer(A1)
        TST.B     isSWIM(A1)
        BPL.S     CtlVerify.power               ; an IWM
        BSR.W     xSetChipMode                  ; the registers for the disk
        BNE.W     FmtVerExit                    ; the chip does not accept its mode
CtlVerify.power:
        BSR.W     FVPowerUp                     ; gives power to the motor and waits
        MOVEQ     #4,D2                         ; 5 speed classes
        MOVE.W    #$7F,D4                       ; sector map: 7 bits, but 8 after the next instructions
        MOVEQ     #79,D6
CtlVerify.NxtVClass:
        LSL.W     #1,D4                         ; one sector more for each class
        ADDQ.W    #1,D4
        MOVEQ     #$F,D3                        ; 16 tracks in a class
CtlVerify.NxtVTrk:
        MOVEM.L   D2-D6,-(SP)
        BSR.W     FmtVerSeek
        MOVEM.L   (SP)+,D2-D6
        BSR.W     xGetDrv1
        MOVE.W    0(A1,D1.W),D0                 ; the track, or the error code of the seek
        BMI.S     CtlVerify.exit                ; the seek failed: D0 = the error code
        TST.B     mfmDisk(A1,D1.W)
        BPL.S     CtlVerify.gcr                 ; a GCR disk
        BSR.W     xmVerTrack                    ; both sides
        BRA.S     CtlVerify.tested
CtlVerify.gcr:
        BSR.S     VerTrack
CtlVerify.tested:
        BNE.S     CtlVerify.exit
        SUBQ.W    #1,D6
        DBF       D3,CtlVerify.NxtVTrk
        DBF       D2,CtlVerify.NxtVClass
CtlVerify.exit:
        BRA.W     FmtVerExit

;---------------------------------------------------------------------------------------------------
; VerTrack                                                                                  $03D7B8
;
; Reads each sector of a track, on one side or on 2. It reads the sectors in the order in which they
; come, and marks each one in a bit map. The sector is good if it has no error. The routine does not
; compare the data, but RdData examines the checksum.
;
; The number of tries is 4 times the number of sectors, as one count for each side. Each sector that
; the routine finds uses one try, also a good one. A read error ends the routine immediately.
;
; In:    D2.W      12 - number of sectors
;        D4.W      a bit map with 1 for each sector
;        A1, D1.W  SonyVars and the offset of the drive in it
; Out:   D0.W      0 or an error code. The condition codes agree with it
; Uses:  D0, D1, D7, A0-A6
; Name:  Apple, SonyFormat.a:652
; Apple: Drivers/Sony/SonyFormat.a:652-718
;---------------------------------------------------------------------------------------------------
VerTrack:
        MOVEM.L   D2-D6,-(SP)
        ORI.W     #hiIntMask,SR
        LEA       sectMapSave(A1),A0
        MOVE.W    D4,(A0)                       ; the bit map for side 0
        MOVEQ     #$C,D3
        SUB.W     D2,D3                         ; number of sectors
        LSL.W     #2,D3                         ; 4 for each sector, as one count
        MOVE.W    D3,smTries(A0)                ; the number of tries for side 0
        MOVE.L    (A0)+,(A0)+                   ; the same 2 words for side 1
        BCLR      #3,sideTrack(A1)              ; side 0
VerTrack.VTLoop:
        MOVE.L    D1,D6                         ; jtRdAddr changes D1
        BSR.W     RdAddrSetup
        BPL.S     VerTrack.mark                 ; a good address mark
        BSR.S     toEmptyPD
        ANDI.W    #$F8FF,SR                     ; let interrupts occur again
        BRA.S     VerTrack.VTExit
VerTrack.mark:
        LEA       sectSave(A1),A0
        MOVE.W    D2,(A0)+
        MOVE.W    (A0)+,D0
        BCLR      D2,D0                         ; is this sector in the map?
        BNE.S     VerTrack.read                 ; yes: read it
        BSR.S     toEmptyPD
        ANDI.W    #$F8FF,SR                     ; let interrupts occur again
        LEA       sectMapSave+smTries(A1),A0
        BRA.S     VerTrack.tries                ; no: it was good before, or it is not a sector of this track. It uses a try
VerTrack.read:
        CMPI.B    #$1F,D3                       ; the format byte: more than $1F = 2 sides
        SGT       twoSideFmt(A1,D6.W)
        MOVEA.L   diskBuffer(A1),A0
        CLR.B     DskVerify                     ; read, not compare
        BSR.W     RdData
        BSR.S     toEmptyPD
        TST.W     D0
        BNE.S     VerTrack.VTExit               ; an error
        LEA       sectSave(A1),A0
        MOVE.W    (A0)+,D2
        MOVE.W    (A0),D0
        BCLR      D2,D0                         ; this sector is good
        MOVE.W    D0,(A0)+
        BEQ.S     VerTrack.VTExitOK             ; all sectors are good
VerTrack.tries:
        SUBQ.W    #1,(A0)
        BNE.S     VerTrack.VTLoop
        MOVEQ     #verErr,D0
        BRA.S     VerTrack.VTExit
VerTrack.VTExitOK:
        BSR.W     xGetDrv1                      ; this side is complete
        TST.B     twoSideFmt(A1,D1.W)
        BEQ.S     VerTrack.good                 ; a disk with one side
        BSET      #3,sideTrack(A1)              ; side 1
        BNE.S     VerTrack.good                 ; side 1 is complete
        ADDQ.W    #2,A0                         ; to the map and the tries for side 1
        MOVE.L    (A0),-(A0)                    ; copy them to the place for side 0
        BRA.S     VerTrack.VTLoop
VerTrack.good:
        MOVEQ     #0,D0
VerTrack.VTExit:
        ANDI.W    #$F8FF,SR                     ; let interrupts occur again
        MOVEM.L   (SP)+,D2-D6
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; toEmptyPD                                                                                 $03D856
;
; Saves the error code in DskErr and gives the collected serial data to its owner.
;
; In:    D0.W  error code
; Out:   SP    above the serial data
; Uses:  D1, A1, A4, and what the routine in PollProc changes, but not D0, D2, D3 and A0
; Name:  Apple, SonyFormat.a:720
; Apple: Drivers/Sony/SonyFormat.a:720-721
;---------------------------------------------------------------------------------------------------
toEmptyPD:
        MOVE.W    D0,DskErr
        BRA.W     xEmptyPD

;---------------------------------------------------------------------------------------------------
; FmtVerSeek                                                                                $03D85E
;
; Moves the head to a track and waits until it is there. The usual seek routine does not wait: it
; goes back to its caller, and a timer interrupt continues it. If the position of the head is not
; known, the head goes only to track 0.
;
; In:    D6.W  track
;        A1    SonyVars
; Out:   track(A1,D1.W) of the drive  the track, or a negative error code. D0 does not have the
;                                     error code. The caller does not get an initIWMErr from
;                                     SetParams
; Uses:  D0-D2, D4-D7, A0-A2, A4-A6, and what the Time Manager tasks change
; Name:  Apple, SonyFormat.a:723
; Apple: Drivers/Sony/SonyFormat.a:723-733
;---------------------------------------------------------------------------------------------------
FmtVerSeek:
        LEA       xSonySeek(PC),A0
SyncCall:
        ; The call has one level more than usual. The seek takes its return address ($03D874) from
        ; the stack. At its first wait it returns to the next address, $03D868, and the loop starts.
        ; A timer interrupt continues the seek. At the end, the seek jumps to $03D874, which sets
        ; the flag, and the RTS there ends the interrupt. If no wait is necessary, the same
        ; instructions are a usual return.
        ; The byte active is the flag. During a call it is $FF. Here it becomes $FE, and the VBL
        ; task continues to see an active driver. The SE FDHD uses DskErr as the flag, and an error
        ; of a different driver can end its loop too early. This is the correction of Apple
        ; (SonyPatches.a:10-13).
        SUBQ.B    #1,active(A1)                 ; $FE: not complete
        BSR.S     SyncCallGo
FmtVerSeek.wait:
        CMPI.B    #$FF,active(A1)
        BNE.S     FmtVerSeek.wait
        RTS

;---------------------------------------------------------------------------------------------------
; SyncCallGo                                                                                $03D872
;
; The inner level of SyncCall. It starts the routine at A0 and sets the flag when that routine is
; complete.
;
; In:    A0      address of a routine that waits with the timer
; Out:   active(A1)  $FF
; Uses:  none, and what the routine at A0 changes
; Name:  ours, @2 in SonyFormat.a:731
;---------------------------------------------------------------------------------------------------
SyncCallGo:
        JSR       (A0)
        ST        active(A1)                    ; here the work is complete. This can be in an interrupt
        RTS

;---------------------------------------------------------------------------------------------------
; FVPowerUp                                                                                 $03D87A
;
; Gives power to the motor for a format or a verify. If the motor was off, or the mode of a
; SuperDrive changed, the routine waits until the speed is correct. This wait has a maximum of
; approximately 1 second.
;
; In:    A1  SonyVars
; Out:   none
; Uses:  D0-D2, D4, D5, A0-A2, A4, and what the Time Manager tasks change
; Name:  Apple, SonyFormat.a:735
; Apple: Drivers/Sony/SonyFormat.a:735-736
;---------------------------------------------------------------------------------------------------
FVPowerUp:
        LEA       xRWPowerUp(PC),A0
        BRA.S     SyncCall                      ; waits, as for a seek
        ; The table for a Classic, in the form of DrvTbl below. Bit 0 of each offset is 1, thus the
        ; routines use the offset from DrvTbl. The internal drive has a different icon.
XODrvTbl:
        DC.W      DisketteIcon-DrvTbl+1,XODriveIcon-DrvTbl+1,$0003
        DC.W      DisketteIcon-DrvTbl+1,XODriveIcon-DrvTbl+1,$0803
        DC.W      DisketteIcon-DrvTbl+1,SonyExtIcon-DrvTbl+1,$0103
        DC.W      DisketteIcon-DrvTbl+1,DisketteIcon-DrvTbl+1,$0507
        DC.W      DisketteIcon-DrvTbl+1,DisketteIcon-DrvTbl+1,$0D07
        ; The table for the 3 routines below: 5 entries of 3 words, one for each physical drive. The
        ; first 2 words are the offsets of the icon of the disk and the icon of the drive. In the
        ; last word, the low byte is the type of the drive: 3 = 800K drive, 7 = HD20. The bits of
        ; the high byte are: 8 = second drive of this type, 4 = fixed disk, 1 = external
        ; (SonyIcon.a:160-188). A System can put a different table in RAM, with its address in
        ; drvTblPtr.
DrvTbl:
        DC.W      DisketteIcon-DrvTbl,SonyLowIcon-DrvTbl,$0003
        DC.W      DisketteIcon-DrvTbl,SonyHighIcon-DrvTbl,$0803
        DC.W      DisketteIcon-DrvTbl,SonyExtIcon-DrvTbl,$0103
        DC.W      DisketteIcon-DrvTbl,DisketteIcon-DrvTbl,$0507
        DC.W      DisketteIcon-DrvTbl,DisketteIcon-DrvTbl,$0D07
        ; The icon of a disk.
DisketteIcon:
        DC.L      $7FFFFFF8                     ; .############################...
        DC.L      $81000104                     ; #......#...............#.....#..
        DC.L      $81007102                     ; #......#.........###...#......#.
        DC.L      $81008901                     ; #......#........#...#..#.......#
        DC.L      $81008901                     ; #......#........#...#..#.......#
        DC.L      $81008901                     ; #......#........#...#..#.......#
        DC.L      $81008901                     ; #......#........#...#..#.......#
        DC.L      $81008901                     ; #......#........#...#..#.......#
        DC.L      $81007101                     ; #......#.........###...#.......#
        DC.L      $81000101                     ; #......#...............#.......#
        DC.L      $80FFFE01                     ; #.......###############........#
        DC.L      $80000001                     ; #..............................#
        DC.L      $80000001                     ; #..............................#
        DC.L      $80000001                     ; #..............................#
        DC.L      $80000001                     ; #..............................#
        DC.L      $80000001                     ; #..............................#
        DC.L      $80000001                     ; #..............................#
        DC.L      $80000001                     ; #..............................#
        DC.L      $87FFFFE1                     ; #....######################....#
        DC.L      $88000011                     ; #...#......................#...#
        DC.L      $88000011                     ; #...#......................#...#
        DC.L      $88000011                     ; #...#......................#...#
        DC.L      $88000011                     ; #...#......................#...#
        DC.L      $88000011                     ; #...#......................#...#
        DC.L      $88000011                     ; #...#......................#...#
        DC.L      $88000011                     ; #...#......................#...#
        DC.L      $88000011                     ; #...#......................#...#
        DC.L      $88000011                     ; #...#......................#...#
        DC.L      $88000011                     ; #...#......................#...#
        DC.L      $88000011                     ; #...#......................#...#
        DC.L      $88000011                     ; #...#......................#...#
        DC.L      $7FFFFFFE                     ; .##############################.
        ; The mask.
        DC.L      $7FFFFFF8                     ; .############################...
        DC.L      $FFFFFFFC                     ; ##############################..
        DC.L      $FFFFFFFE                     ; ###############################.
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $FFFFFFFF                     ; ################################
        DC.L      $7FFFFFFE                     ; .##############################.
        DC.W      0                             ; an empty string
        ; The icon of the external drive, to the right of a Macintosh.
SonyExtIcon:
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $7FFF8000                     ; .################...............
        DC.L      $80004000                     ; #................#..............
        DC.L      $9FFE4000                     ; #..############..#..............
        DC.L      $A0014000                     ; #.#............#.#..............
        DC.L      $A0014000                     ; #.#............#.#..............
        DC.L      $A0014000                     ; #.#............#.#..............
        DC.L      $A0014000                     ; #.#............#.#..............
        DC.L      $A0014000                     ; #.#............#.#..............
        DC.L      $A0014040                     ; #.#............#.#.......#......
        DC.L      $A0014040                     ; #.#............#.#.......#......
        DC.L      $A0014040                     ; #.#............#.#.......#......
        DC.L      $9FFE4040                     ; #..############..#.......#......
        DC.L      $800041F0                     ; #................#.....#####....
        DC.L      $800040E0                     ; #................#......###.....
        DC.L      $80004040                     ; #................#.......#......
        DC.L      $80FE4000                     ; #.......#######..#..............
        DC.L      $80005FFF                     ; #................#.#############
        DC.L      $80005001                     ; #................#.#...........#
        DC.L      $80005001                     ; #................#.#...........#
        DC.L      $800053F9                     ; #................#.#..#######..#
        DC.L      $7FFF9001                     ; .################..#...........#
        DC.L      $40009001                     ; .#..............#..#...........#
        DC.L      $7FFF9FFF                     ; .################..#############
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        ; The mask.
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $7FFF8000                     ; .################...............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFC000                     ; ##################..............
        DC.L      $FFFFDFFF                     ; ##################.#############
        DC.L      $FFFFDFFF                     ; ##################.#############
        DC.L      $FFFFDFFF                     ; ##################.#############
        DC.L      $FFFFDFFF                     ; ##################.#############
        DC.L      $7FFF9FFF                     ; .################..#############
        DC.L      $7FFF9FFF                     ; .################..#############
        DC.L      $7FFF9FFF                     ; .################..#############
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.L      $00000000                     ; ................................
        DC.W      0                             ; an empty string
        ; The icon of the lower internal drive of an SE.
SonyLowIcon:
        DC.L      $00000000                     ; ................................
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $08000010                     ; ....#......................#....
        DC.L      $08000010                     ; ....#......................#....
        DC.L      $08FFFF10                     ; ....#...################...#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09555090                     ; ....#..#.#.#.#.#.#.#....#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09550090                     ; ....#..#.#.#.#.#........#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09500090                     ; ....#..#.#.#............#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09500090                     ; ....#..#.#.#............#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09540090                     ; ....#..#.#.#.#..........#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $08FFFF10                     ; ....#...################...#....
        DC.L      $08000010                     ; ....#......................#....
        DC.L      $08000010                     ; ....#......................#....
        DC.L      $0800FF10                     ; ....#...........########...#....
        DC.L      $08100010                     ; ....#......#...............#....
        DC.L      $08180010                     ; ....#......##..............#....
        DC.L      $08FCFF10                     ; ....#...######..########...#....
        DC.L      $08180010                     ; ....#......##..............#....
        DC.L      $08100010                     ; ....#......#...............#....
        DC.L      $08000010                     ; ....#......................#....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $03FFFFC0                     ; ......####################......
        ; The mask.
        DC.L      $00000000                     ; ................................
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $03FFFFC0                     ; ......####################......
        DC.W      0                             ; an empty string
        ; The icon of the upper internal drive of an SE.
SonyHighIcon:
        DC.L      $00000000                     ; ................................
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $08000010                     ; ....#......................#....
        DC.L      $08000010                     ; ....#......................#....
        DC.L      $08FFFF10                     ; ....#...################...#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09555090                     ; ....#..#.#.#.#.#.#.#....#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09550090                     ; ....#..#.#.#.#.#........#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09500090                     ; ....#..#.#.#............#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09500090                     ; ....#..#.#.#............#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09540090                     ; ....#..#.#.#.#..........#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $08FFFF10                     ; ....#...################...#....
        DC.L      $08000010                     ; ....#......................#....
        DC.L      $08100010                     ; ....#......#...............#....
        DC.L      $08180010                     ; ....#......##..............#....
        DC.L      $08FCFF10                     ; ....#...######..########...#....
        DC.L      $08180010                     ; ....#......##..............#....
        DC.L      $08100010                     ; ....#......#...............#....
        DC.L      $0800FF10                     ; ....#...........########...#....
        DC.L      $08000010                     ; ....#......................#....
        DC.L      $08000010                     ; ....#......................#....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $03FFFFC0                     ; ......####################......
        ; The mask.
        DC.L      $00000000                     ; ................................
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $03FFFFC0                     ; ......####################......
        DC.W      0                             ; an empty string
        ; The icon of the internal drive of a Classic.
XODriveIcon:
        DC.L      $00000000                     ; ................................
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $08000010                     ; ....#......................#....
        DC.L      $08000010                     ; ....#......................#....
        DC.L      $08FFFF10                     ; ....#...################...#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09555090                     ; ....#..#.#.#.#.#.#.#....#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09550090                     ; ....#..#.#.#.#.#........#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09500090                     ; ....#..#.#.#............#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09500090                     ; ....#..#.#.#............#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09540090                     ; ....#..#.#.#.#..........#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $09000090                     ; ....#..#................#..#....
        DC.L      $08FFFF10                     ; ....#...################...#....
        DC.L      $08000010                     ; ....#......................#....
        DC.L      $08000010                     ; ....#......................#....
        DC.L      $08100010                     ; ....#......#...............#....
        DC.L      $08180010                     ; ....#......##..............#....
        DC.L      $08FCFF10                     ; ....#...######..########...#....
        DC.L      $08180010                     ; ....#......##..............#....
        DC.L      $08100010                     ; ....#......#...............#....
        DC.L      $08000010                     ; ....#......................#....
        DC.L      $08000010                     ; ....#......................#....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $04000020                     ; .....#....................#.....
        DC.L      $03FFFFC0                     ; ......####################......
        ; The mask.
        DC.L      $00000000                     ; ................................
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $0FFFFFF0                     ; ....########################....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $07FFFFE0                     ; .....######################.....
        DC.L      $03FFFFC0                     ; ......####################......
        DC.W      0                             ; an empty string
ctlLogIcon:
        ; Control call 22: gives the address of the icon for the disk in the drive, in csParam
        ; (ctlLogIcon in SonyIcon.a:228).
        BNE.S     FVPowerUp.ctlRet              ; no drive: D0 has the error
        BSR.S     getDrvTbl
        MOVE.W    (A3),D0                       ; the offset of the icon
        MOVEA.L   drvTblPtr(A1),A3              ; the offset is from the present table
        BCLR      #0,D0                         ; bit 0 = 1: it is from the table in this ROM, for an icon that a new table does not replace
        BEQ.S     FVPowerUp.ownIcon
        LEA       DrvTbl(PC),A3
FVPowerUp.ownIcon:
        ADD.L     A3,D0
        BRA.S     FVPowerUp.CtlParam
ctlPhysIcon:
        ; Control call 21: gives the address of the icon for the drive, in csParam (ctlPhysIcon in
        ; SonyIcon.a:244).
        BNE.S     FVPowerUp.ctlRet              ; no drive: D0 has the error
        BSR.S     getDrvTbl
        MOVE.W    dvtPhysIcon(A3),D0
        MOVEA.L   drvTblPtr(A1),A3
        BCLR      #0,D0                         ; bit 0 = 1: the table in this ROM, as above
        BEQ.S     FVPowerUp.ownDrv
        LEA       DrvTbl(PC),A3
FVPowerUp.ownDrv:
        ADD.L     A3,D0
        BRA.S     FVPowerUp.CtlParam
ctlDrvInfo:
        ; Control call 23: gives the type of the drive, in csParam (ctlDrvInfo in SonyIcon.a:263).
        ; See DrvTbl for the bits.
        BNE.S     FVPowerUp.ctlRet              ; no drive: D0 has the error
        BSR.S     getDrvTbl
        MOVE.W    dvtInfo(A3),D0                ; the high word of D0 is 0
        CMPI.W    #4,drive(A1)
        BGE.S     FVPowerUp.CtlParam            ; HD20
        TST.B     newIntf(A1,D1.W)
        BMI.S     FVPowerUp.newDrv              ; the new interface: a type from the table, or a SuperDrive
        MOVE.B    #2,D0                         ; type 2 = 400K drive
        BRA.S     FVPowerUp.CtlParam
FVPowerUp.newDrv:
        TST.B     mfmDrive(A1,D1.W)
        BPL.S     FVPowerUp.CtlParam            ; an 800K drive, as in the table
        MOVE.B    #4,D0                         ; type 4 = SuperDrive
FVPowerUp.CtlParam:
        MOVE.L    D0,csParam(A0)                ; give the value to the caller
        MOVEQ     #noErr,D0
FVPowerUp.ctlRet:
        BRA.W     toDiskDone

;---------------------------------------------------------------------------------------------------
; getDrvTbl                                                                                 $03DE28
;
; Finds the entry of the current drive in the table of icons and types. The driver can give a drive
; another number, thus the routine first gets the number of the physical drive from driveXlat.
; jtControl did the test of the drive number.
;
; In:    SonyVars  drive = drive number
;        A1    SonyVars
; Out:   A3    the entry
; Uses:  D0, A3
; Name:  Apple, SonyIcon.a:293
; Apple: Drivers/Sony/SonyIcon.a:293-302 (later, without driveXlat)
;---------------------------------------------------------------------------------------------------
getDrvTbl:
        MOVE.W    drive(A1),D0
        ADD.W     D0,D0                         ; 2 bytes for each number
        LEA       driveXlat(A1),A3
        MOVE.W    0(A3,D0.W),D0                 ; number of the physical drive
        SUBQ.W    #1,D0                         ; from 0
        ADD.W     D0,D0                         ; n * 2
        MOVEA.W   D0,A3
        ADD.W     D0,D0                         ; n * 4
        ADD.W     A3,D0                         ; n * 6, the size of an entry
        MOVEA.L   drvTblPtr(A1),A3              ; the table of this ROM, or one that the System has put in RAM
        ADDA.W    D0,A3
        RTS

;---------------------------------------------------------------------------------------------------
; InitIcon                                                                                  $03DE48
;
; Puts the address of an icon table of this ROM into drvTblPtr: XODrvTbl on a Classic, DrvTbl on an
; SE. DiskOpen calls it.
;
; In:    A0.L  SonyVars
; Out:   none
; Uses:  A2
; Name:  Apple, the change notes of SonyIcon.a:90-108
;---------------------------------------------------------------------------------------------------
InitIcon:
        LEA       DrvTbl(PC),A2
        CMPI.B    #boxMacClassic,BoxFlag
        BNE.S     InitIcon.table                ; an SE
        LEA       XODrvTbl(PC),A2
InitIcon.table:
        MOVE.L    A2,drvTblPtr(A0)
        RTS
toDiskDone:
        ; The end of the 3 calls.
        JMP       eDiskDone.L

;---------------------------------------------------------------------------------------------------
; ReadRAMBanks                                                                              $03DE64
;
; Reads 1 long at 0, 1 MB, 2 MB and 3 MB, and then starts DataBusTest. After a reset, these reads
; are the first accesses of the start-up code to the RAM. They go through all 4 MB that the machine
; can have. If the machine has less RAM, a higher address reads the lower RAM again. The routine
; does not use the values that it reads. It is not a part of the disk driver. The ROM of the SE FDHD
; has the same routine ($03DD36). A routine in the ROM of the Macintosh IIx reads 1 long in each of
; 128 MB at the same step of the self-test ($03F8C8).
;
; The reason for the reads is not known. It is possible that they prepare the RAM chips. A 1 Mbit
; chip must get 8 RAS cycles after power-on before it operates correctly (Toshiba TC511000 data
; sheet, note 5). The 4 longs here are 8 cycles, because the 68000 reads a long as 2 words. In the
; source of 1994, the code for a different machine reads each part of the RAM 8 times for this
; purpose (SizeMem.a:475-482). But the video hardware also reads the RAM, without the
; program.
;
; In:    A6    the address of a word in the self-test: the offset of the test from the end of the
;              word
; Out:   to DataBusTest: A6 = the end of that word, where the test returns
;        D7.W  tmErrData
; Uses:  D0-D2, D6, D7, A0, A1, A6
; Name:  ours
;---------------------------------------------------------------------------------------------------
ReadRAMBanks:
        MOVEA.W   (A6)+,A0                      ; the offset of DataBusTest
        ADDA.L    A6,A0                         ; A0 = its address
        SUBA.L    A1,A1                         ; start at address 0
        MOVEQ     #4-1,D1
ReadRAMBanks.read:
        MOVE.L    (A1),D2
        ADDA.L    #$100000,A1                   ; the next MB
        DBF       D1,ReadRAMBanks.read
        MOVE.W    #tmErrData,D7                 ; test $E: data bus
        JMP       (A0)
        DCB.W     193,0                         ; not used
