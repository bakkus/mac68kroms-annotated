; MFSIO.s
; MFS file I/O: open, close, read, write, allocate
; $00448C-$004B44
;
; Read, write, allocate, and the calls that move a file's mark and length. The master
; directory block is the block in DrMstrBlk, block 2. It describes one flat directory
; file. An open fork is a 30-byte file control block in the table at FCBSPtr. The volume
; control blocks sit on VCBQHdr, and these traps run one at a time from FSQHdr.
;
; A partial transfer uses the file buffer at fcbBfAdr when that pointer is set, and
; otherwise the volume buffer at vcbBufAdr. Both buffers have a
; 10-byte header. The tag is at -10 and the block number, with the dirty flag in bit 15,
; is at -2. Whole blocks are mapped through the 12-bit allocation map and moved directly.
;
; ToExtFS ($03F2) is the hook for an external file system. Nothing in this file reads it.
; A volume whose file-system id is not zero fails with extFSErr in RFNCall, before any
; bytes move. ExtFSHook runs later, from FSQUEUE_DONE.
;
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) is HFS, a different file system, and does not use this layout

;---------------------------------------------------------------------------------------------------
; GetFPos                                                                                   $00448C
;
; The trap _GetFPos. The low byte of ioPosMode is cleared, which is fsAtMark,
; and SetFPos clears ioReqCount. The read path then returns the mark and
; transfers no bytes.
;
; In:    A0.L  the parameter block. ioRefNum
; Out:   D0.W  the result. ioPosOffset is the mark
; Uses:  the registers L_mFileRead uses
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) returns an HFS mark. It is not this routine
;---------------------------------------------------------------------------------------------------
GetFPos:
        CLR.B     $2D(A0)                       ; low byte of ioPosMode: fsAtMark
;---------------------------------------------------------------------------------------------------
; SetFPos                                                                                   $004490
;
; The trap _SetFPos. ioReqCount is cleared, so the read path positions the
; mark and transfers nothing. SEEK decodes the low byte of ioPosMode.
;
; In:    A0.L  the parameter block. ioPosMode and ioPosOffset
; Out:   D0.W  the result. ioPosOffset is the new mark
; Uses:  the registers L_mFileRead uses
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) positions an HFS mark. It is not this routine
;---------------------------------------------------------------------------------------------------
SetFPos:
        CLR.L     ioReqCount(A0)                ; GetFPos and SetFPos transfer no bytes
;---------------------------------------------------------------------------------------------------
; L_mFileRead                                                                               $004494
;
; Read ioReqCount bytes at the position SEEK computed. A position past the
; logical EOF returns eofErr before a byte is copied. The count is clamped
; to the bytes that remain. Bit 0 of the high byte of ioPosMode selects
; newline mode and the copy stops when a byte equals that high byte. Bit 6
; of the low byte is rdVerify, and DOPART then compares.
;
; A partial block goes through the file or volume buffer. A run of whole
; blocks is mapped by LG2PHYS_NO and read directly. A dirty buffer whose
; block lies in that run is written first. FSIOErr holds the contiguous
; byte count across that write. A short read at the end is eofErr.
;
; In:    A0.L  the parameter block. ioBuffer, ioReqCount, ioPosMode
; Out:   D0.W  the result. ioActCount is the bytes read. ioPosOffset the mark
; Uses:  D0-D7, A1-A6
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) reads an HFS fork. It is not this routine
;---------------------------------------------------------------------------------------------------
L_mFileRead:
        BSR.W     FSQUEUE_SETUP
        BSR.W     RFNCall
        BNE.W     L_MFILEREAD_EXIT_3
        BSR.S     SEEK
        BNE.W     L_MFILEREAD_EXIT_2
        NEG.L     D2                            ; bytes until EOF, or negative when the position was past EOF
        BMI.W     L_MFILEREAD_CONT_2            ; past EOF
        CMP.L     D2,D7
        BLE.S     L_MFILEREAD_CONT
        MOVE.L    D2,D7
L_MFILEREAD_CONT:
        TST.L     D7
        BEQ.S     L_MFILEREAD_DONE
        MOVE.W    ioPosMode(A0),D2              ; ioPosMode
        LSR.W     #8,D2                         ; newline mode is bit 0 of the high byte
        BCS.W     L_MFILEREAD_CONT_3
        MOVE.W    D5,D2
        ANDI.W    #$01FF,D2
        BEQ.S     RDPART_CONT
RDPART:
        BSR.W     HFSE_RDFILEBLK
        BNE.S     L_MFILEREAD_EXIT
        BTST.B    #6,$2D(A0)                    ; rdVerify
        SNE.B     D0                            ; D0 below 0 compares
        BSR.W     DOPART
        BNE.S     L_MFILEREAD_EXIT
RDPART_CONT:
        MOVE.L    D7,D4
        BEQ.S     L_MFILEREAD_DONE
        CMPI.L    #$200,D4
        BCS.S     RDPART
        ANDI.W    #$FE00,D4
        BSR.W     LG2PHYS_NO
        MOVE.W    D3,D4
        BSR.W     FS_CUR_BUF_BLOCK
        BPL.S     RDPART_CONT_2
        CMP.W     D4,D3
        BCS.S     RDPART_CONT_2
        CMP.W     D0,D3
        BCC.S     RDPART_CONT_2
        MOVE.L    D6,FSIOErr                    ; save the contiguous count across the flush
        BSR.W     FILEOPEN_CONT_6_CONT_CONT_4
        BNE.S     L_MFILEREAD_EXIT
        MOVE.L    FSIOErr,D6
RDPART_CONT_2:
        MOVE.W    D4,D3
        MOVEA.L   ioBuffer(A0),A5
        ADDA.L    ioActCount(A0),A5
        BSR.W     FILEOPEN_CONT_6_CONT_CONT
        BNE.S     L_MFILEREAD_EXIT
        BSR.W     FILEWRITE_CONT_2
        BRA.S     RDPART_CONT
L_MFILEREAD_DONE:
        MOVEQ     #0,D0
L_MFILEREAD_EXIT:
        TST.W     D0
        BNE.S     L_MFILEREAD_EXIT_2
        MOVE.L    ioActCount(A0),D2
        CMP.L     ioReqCount(A0),D2
        BEQ.S     L_MFILEREAD_EXIT_2
L_MFILEREAD_CONT_2:
        MOVEQ     #-39,D0                       ; eofErr
L_MFILEREAD_EXIT_2:
        MOVE.L    D5,fcbCrPs(A1,D1.W)           ; the new mark
        MOVE.L    D5,ioPosOffset(A0)
L_MFILEREAD_EXIT_3:
        BRA.W     FSQUEUE_DONE
L_MFILEREAD_CONT_3:
        BSR.W     HFSE_RDFILEBLK
        BNE.S     L_MFILEREAD_EXIT
        MOVE.L    D5,D2
        ANDI.W    #$01FF,D2
        MOVEA.L   ioBuffer(A0),A3
        MOVE.L    ioActCount(A0),D4
L_MFILEREAD_LOOP:
        MOVE.B    0(A5,D2.W),D0                 ; one byte of the cached block
        MOVE.B    D0,0(A3,D4.L)
        ADDQ.L    #1,ioActCount(A0)
        ADDQ.L    #1,D4
        ADDQ.W    #1,D2
        ADDQ.L    #1,D5
        CMP.B     ioPosMode(A0),D0              ; the high byte of ioPosMode is the newline character
        BNE.S     L_MFILEREAD_NO_2
        MOVEQ     #0,D0
        BRA.S     L_MFILEREAD_EXIT_2
L_MFILEREAD_NO_2:
        SUBQ.L    #1,D7
        BEQ.S     L_MFILEREAD_DONE
        CMP.W     D6,D2
        BCS.S     L_MFILEREAD_LOOP
        BRA.S     L_MFILEREAD_CONT_3
L_MFILEREAD_LOOP_NO_CONT:
        MOVE.L    fcbBfAdr(A1,D1.W),-(SP)       ; the file buffer, or nil
        BNE.S     HFSE_GETBUF_A5_RET
        MOVE.L    vcbBufAdr(A2),(SP)            ; the volume buffer
HFSE_GETBUF_A5_RET:
        MOVEA.L   (SP)+,A5
        RTS
;---------------------------------------------------------------------------------------------------
; HFSE_RDFILEBLK                                                                            $00458A
;
; Map the one block that holds the current position, and point A5 at the
; file buffer or the volume buffer. The read below brings in 512 bytes.
;
; In:    D5.L  the position. A1/D1 the file control block. A2.L  the volume
; Out:   D0.W  the result. A5.L  the buffer. D6.L  512
; Uses:  D3, D4, D6, A6
;---------------------------------------------------------------------------------------------------
HFSE_RDFILEBLK:
        MOVEQ     #1,D4                         ; map the block that holds the position
        BSR.W     LG2PHYS_NO
        BSR.S     L_MFILEREAD_LOOP_NO_CONT
        BRA.S     HFSE_RDFILEBLK_CONT
;---------------------------------------------------------------------------------------------------
; HFSE_READ_VBM_BLOCK                                                                       $004594
;
; Read block D3 into the volume buffer. HFSE_RDFILEBLK joins below with A5
; already set. The return address is popped into A6 so a completion can
; re-enter. A buffer that already holds the block returns at once. A dirty
; buffer is written with an asynchronous _Write, and that completion reads.
; The tag at -10 is copied to BufTgFNum for the write. The read is an
; asynchronous _Read. A nonzero driver result becomes ioErr.
;
; In:    D3.W  the block. A2.L  the volume. (SP).L  where to continue
; Out:   D0.W  0 or ioErr, through the address in A6
; Uses:  D0, D3, A0, A1, A5, A6
;---------------------------------------------------------------------------------------------------
HFSE_READ_VBM_BLOCK:
        MOVEA.L   vcbBufAdr(A2),A5
HFSE_RDFILEBLK_CONT:
        MOVEQ     #2,D6                         ; shifted below to 512
        ASL.L     #$8,D6
        MOVEA.L   (SP)+,A6                      ; return address, so a completion can re-enter
        BSR.W     FILEOPEN_CONT_6_CONT_CONT_2_CONT_CONT
        BSR.W     SRCHNODE_GT_CONT_CONT_2
        CMP.W     D0,D3
        BNE.S     L_MFILEREAD_LOOP_NO_CONT_5
        MOVEQ     #0,D0
L_MFILEREAD_LOOP_NO_CONT_2:
        BSR.S     FILEOPEN_CONT_6_CONT_CONT_2_CONT
L_MFILEREAD_LOOP_NO_CONT_3:
        TST.W     D0
        BEQ.S     L_MFILEREAD_LOOP_NO_CONT_4
        MOVEQ     #-36,D0                       ; ioErr
L_MFILEREAD_LOOP_NO_CONT_4:
        JMP       (A6)
L_MFILEREAD_LOOP_NO_CONT_5:
        BCLR.B    #7,-2(A5)                     ; dirty bit. Z set means the buffer was clean
        BEQ.S     L_MFILEREAD_LOOP_NO_CONT_7
        MOVE.W    D0,D3
        LEA       L_MFILEREAD_LOOP_NO_CONT_6(PC),A1
        BSR.S     FILEOPEN_CONT_6_CONT_CONT_2_CONT_CONT_2
        MOVEM.L   -$A(A5),D0-D1
        MOVEM.L   D0-D1,BufTgFNum
        DC.W      $A403                         ; _Write, asynchronous. The _Write macro is the synchronous trap $A003
        RTS
L_MFILEREAD_LOOP_NO_CONT_6:
        BSR.S     FILEOPEN_CONT_6_CONT_CONT_2_CONT
        BNE.S     L_MFILEREAD_LOOP_NO_CONT_3
L_MFILEREAD_LOOP_NO_CONT_7:
        LEA       Params,A0
        LEA       FILEOPEN_CONT_6(PC),A1
        BSR.S     FILEOPEN_CONT_6_CONT_CONT_2_CONT_CONT_2
        DC.W      $A402                         ; _Read, asynchronous. The _Read macro is the synchronous trap $A002
        RTS
FILEOPEN_CONT_6:
        BSR.S     FILEOPEN_CONT_6_CONT_CONT_2_CONT
        BEQ.S     FILEOPEN_CONT_6_CONT
        MOVEQ     #0,D3
FILEOPEN_CONT_6_CONT:
        MOVE.W    D3,-2(A5)
        MOVE.L    BufTgFNum,-$A(A5)
        MOVE.L    BufTgFFlg,-6(A5)
        BRA.S     L_MFILEREAD_LOOP_NO_CONT_3
FILEOPEN_CONT_6_CONT_CONT:
        MOVEA.L   (SP)+,A6
        MOVE.B    $2D(A0),D0
        BSR.S     FILEOPEN_CONT_6_CONT_CONT_2_CONT_CONT
        LSL.B     #1,D0
        BPL.S     FILEOPEN_CONT_6_CONT_CONT_2
        BSET.B    #6,$2D(A0)
FILEOPEN_CONT_6_CONT_CONT_2:
        LEA       L_MFILEREAD_LOOP_NO_CONT_2(PC),A1
        BSR.S     FILEOPEN_CONT_6_CONT_CONT_2_CONT_CONT_2
        DC.W      $A402                         ; _Read, asynchronous. The _Read macro is the synchronous trap $A002
        RTS
FILEOPEN_CONT_6_CONT_CONT_2_CONT:
        MOVEM.L   ($036A).W,D1-D7/A0-A6         ; restore D1-D7/A0-A6 saved across the disk call
        RTS
FILEOPEN_CONT_6_CONT_CONT_2_CONT_CONT:
        MOVEM.L   D1-D7/A0-A6,($036A).W         ; save D1-D7/A0-A6 across the disk call
        LEA       Params,A0
        MOVE.W    vcbDRefNum(A2),ioRefNum(A0)   ; driver reference number
        MOVE.L    A5,ioBuffer(A0)
        MOVE.L    D6,ioReqCount(A0)
        MOVE.W    #1,ioPosMode(A0)              ; fsFromStart
        RTS
FILEOPEN_CONT_6_CONT_CONT_2_CONT_CONT_2:
        MOVE.L    A1,ioCompletion(A0)
        MOVEQ     #0,D6
        MOVE.W    D3,D6
        ASL.L     #$1,D6
        ASL.L     #$8,D6
        MOVE.L    D6,ioPosOffset(A0)            ; the block number times 512
        MOVE.W    vcbDrvNum(A2),ioVRefNum(A0)   ; drive number
        RTS
FILEOPEN_CONT_6_CONT_CONT_3:
        MOVEA.L   vcbBufAdr(A2),A5
FILEOPEN_CONT_6_CONT_CONT_4:
        MOVEQ     #2,D6
        ASL.L     #$8,D6
        MOVEA.L   (SP)+,A6
        BSR.S     FILEOPEN_CONT_6_CONT_CONT_2_CONT_CONT
        MOVEM.L   -$A(A5),D0-D1
        MOVEM.L   D0-D1,BufTgFNum
        LEA       FILE_WRITE_TAG_PROC(PC),A1
FILEOPEN_CONT_6_CONT_CONT_5:
        BSR.S     FILEOPEN_CONT_6_CONT_CONT_2_CONT_CONT_2
        DC.W      $A403                         ; _Write, asynchronous. The _Write macro is the synchronous trap $A003
        RTS
FILE_WRITE_TAG_PROC:
        BSR.S     FILEOPEN_CONT_6_CONT_CONT_2_CONT
        MOVE.W    D3,-2(A5)
        BRA.W     L_MFILEREAD_LOOP_NO_CONT_3
;---------------------------------------------------------------------------------------------------
; PreRdFileBlk                                                                              $004688
;
; Write a contiguous run from the caller's buffer. On entry A5 is that
; buffer, and the parameter setup copies it to ioBuffer before A5 is
; reused as the cache pointer. The file number and flags go into the disk
; tag, and the file block number is the position divided by 512. A cache
; block inside the run has its block-number word cleared. The transfer
; is the asynchronous write used by the flush path.
;
; In:    A5.L  the caller's buffer. D3.W  the first block. D6.L  the byte count
;        (SP).L  where to continue
; Out:   D0.W  the result, through that address
; Uses:  D0, D6, A0, A1, A5, A6
;---------------------------------------------------------------------------------------------------
PreRdFileBlk:
        MOVEA.L   (SP)+,A6
        BSR.S     FILEOPEN_CONT_6_CONT_CONT_2_CONT_CONT
        MOVE.L    fcbFlNm(A1,D1.W),BufTgFNum    ; file number into the tag
        MOVE.W    fcbFlags(A1,D1.W),BufTgFFlg
        MOVE.L    D5,D0
        LSR.L     #$8,D0
        LSR.L     #$1,D0
        MOVE.W    D0,BufTgFBkNum                ; position divided by 512
        BSR.W     L_MFILEREAD_LOOP_NO_CONT
        BSR.W     SRCHNODE_GT_CONT_CONT_2
        CMP.W     D3,D0
        BCS.S     FILEREAD_ISSUE
        LSR.L     #$8,D6
        LSR.L     #$1,D6
        ADD.W     D3,D6
        CMP.W     D6,D0
        BCC.S     FILEREAD_ISSUE
        CLR.W     -2(A5)                        ; the cache block is inside this write
FILEREAD_ISSUE:
        LEA       L_MFILEREAD_LOOP_NO_CONT_2(PC),A1
        BRA.S     FILEOPEN_CONT_6_CONT_CONT_5
;---------------------------------------------------------------------------------------------------
; FileWrite                                                                                 $0046C2
;
; The trap _Write. TstMod requires write permission and an unlocked volume.
; SEEK positions the mark. The new end is the mark plus the count. At or
; below the logical EOF, the lengths stay put. Within the physical EOF,
; the logical EOF is updated. Past the physical EOF, LG2PHYS_NO_3
; allocates the difference. A partial block is read, merged, and marked
; dirty. Whole blocks go through PreRdFileBlk. AdjEof copies the new
; lengths to the other file control blocks of this fork.
;
; In:    A0.L  the parameter block. ioBuffer, ioReqCount, ioPosMode
; Out:   D0.W  the result. ioActCount advances with the bytes. ioPosOffset the mark
; Uses:  D0-D7, A1-A6
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) writes an HFS fork. It is not this routine
;---------------------------------------------------------------------------------------------------
FileWrite:
        BSR.W     FSQUEUE_SETUP
        BSR.W     TstMod
        BNE.W     FILEWRITE_NO_3
        BSR.W     SEEK
        BNE.S     FILEWRITE_CONT
        TST.L     D2
        BMI.S     FILEWRITE_NO
        ADD.L     D2,D5
FILEWRITE_NO:
        MOVE.L    D5,D4
        ADD.L     D7,D4
        CMP.L     fcbEOF(A1,D1.W),D4            ; new end against the logical EOF
        BLS.S     SAMELEN
        SUB.L     fcbPLen(A1,D1.W),D4           ; bytes past the physical EOF
        BLS.S     FILEWRITE_NO_2
        BSR.W     LG2PHYS_NO_3
FILEWRITE_CONT:
        BNE.S     FILEWRITE_EXIT
FILEWRITE_NO_2:
        MOVE.L    D5,D4
        ADD.L     D7,D4
        MOVE.L    D4,fcbEOF(A1,D1.W)            ; the new logical EOF
SAMELEN:
        MOVE.W    D5,D0
        ANDI.W    #$01FF,D0
        BEQ.S     WRMAIN
WRPART:
        BSR.W     HFSE_RDFILEBLK
        BNE.S     FILEWRITE_ERR
        MOVEQ     #1,D0
        BSR.S     DOPART
        BSET.B    #7,-2(A5)                     ; the partial block is dirty
WRMAIN:
        MOVE.L    D7,D4
        BEQ.S     FILEWRITE_DONE
        CMPI.L    #$200,D4
        BCS.S     WRPART
        ANDI.W    #$FE00,D4
        BSR.W     LG2PHYS_NO
        MOVEA.L   ioBuffer(A0),A5
        ADDA.L    ioActCount(A0),A5
        BSR.W     PreRdFileBlk
        BNE.S     FILEWRITE_ERR
        BSR.S     FILEWRITE_CONT_2
        BRA.S     WRMAIN
FILEWRITE_DONE:
        MOVEQ     #0,D0
FILEWRITE_ERR:
        BSR.W     AdjEof
        MOVE.L    D5,fcbCrPs(A1,D1.W)
FILEWRITE_EXIT:
        MOVE.L    fcbCrPs(A1,D1.W),ioPosOffset(A0)
FILEWRITE_NO_3:
        BRA.W     FSQUEUE_DONE
FILEWRITE_CONT_2:
        SUB.L     D6,D7
        ADD.L     D6,ioActCount(A0)
        ADD.L     D6,D5
        RTS
;---------------------------------------------------------------------------------------------------
; DOPART                                                                                    $004754
;
; Move one partial block between the user buffer and the cache. D6 is the
; bytes left in the block, clamped to the request. D0 above 0 copies the
; user buffer into the cache. D0 of 0 copies the cache out. D0 below 0
; compares and returns ioErr on a mismatch. ioActCount and the position
; advance by D6 before the bytes move.
;
; In:    D0.B  the direction. D5.L  the position. D7.L  the bytes still wanted
;        A5.L  the cache. A0.L  the parameter block
; Out:   D0.W  0 or ioErr. D6.L  the bytes moved. D7.L  what is still left
; Uses:  D2, A0, A1, A3
;---------------------------------------------------------------------------------------------------
DOPART:
        MOVE.L    D5,D2
        ANDI.W    #$01FF,D2
        SUB.W     D2,D6
        CMP.L     D6,D7
        BCC.S     FILEWRITE_OK
        MOVE.L    D7,D6
FILEWRITE_OK:
        MOVEA.L   ioBuffer(A0),A3
        ADDA.L    ioActCount(A0),A3
        BSR.S     FILEWRITE_CONT_2
        MOVEM.L   A0-A1,-(SP)
        MOVEA.L   A3,A0
        MOVEA.L   A5,A1
        ADDA.W    D2,A1
        TST.B     D0                            ; above 0 writes, 0 reads, below 0 compares
        BGT.S     FILEWRITE_OK_2
        BMI.S     FILEWRITE_CONT_3
        EXG       A0,A1
FILEWRITE_OK_2:
        MOVE.L    D6,D0
        _BlockMove
FILEWRITE_ERR_2:
        MOVEQ     #0,D0
FILEWRITE_EXIT_2:
        MOVEM.L   (SP)+,A0-A1
        RTS
FILEWRITE_CONT_3:
        MOVEQ     #-36,D0                       ; ioErr
FILEWRITE_LOOP:
        CMPM.B    (A0)+,(A1)+
        BNE.S     FILEWRITE_EXIT_2
        SUBQ.W    #1,D6
        BNE.S     FILEWRITE_LOOP
        BRA.S     FILEWRITE_ERR_2
;---------------------------------------------------------------------------------------------------
; FlushFile                                                                                 $004796
;
; The trap _FlushFile. FlushOnly is set, so the file control block is
; kept. FileClose clears FlushOnly and joins here. volOffLinErr from
; RFNCall still flushes. FILECLOSE_NO_3 writes a dirty fork back to its
; directory entry.
;
; In:    A0.L  the parameter block. ioRefNum
; Out:   D0.W  the result
; Uses:  D0, D1, D3, A1, A2, A4, A5
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) flushes an HFS fork. It is not this routine
;---------------------------------------------------------------------------------------------------
FlushFile:
        BSR.W     FSQUEUE_SETUP
        ST.B      FlushOnly                     ; keep the file control block
        BRA.S     FILECLOSE_CONT
;---------------------------------------------------------------------------------------------------
; FileClose                                                                                 $0047A0
;
; The trap _Close. FlushOnly is clear, so a flush that succeeds releases
; the file control block. The rest is FlushFile.
;
; In:    A0.L  the parameter block. ioRefNum
; Out:   D0.W  the result
; Uses:  the registers FlushFile uses
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) closes an HFS fork. It is not this routine
;---------------------------------------------------------------------------------------------------
FileClose:
        BSR.W     FSQUEUE_SETUP
        CLR.B     FlushOnly                     ; release the file control block
FILECLOSE_CONT:
        BSR.W     RFNCall
        BEQ.S     FILECLOSE_CONT_2
        CMPI.W    #$FFCB,D0                     ; volOffLinErr still flushes
        BNE.S     FILECLOSE_ERR
FILECLOSE_CONT_2:
        BSR.S     FILECLOSE_NO_3
FILECLOSE_ERR:
        BRA.W     FSQUEUE_DONE
;---------------------------------------------------------------------------------------------------
; FS_CUR_BUF_BLOCK                                                                          $0047BA
;
; Point A5 at the file or volume buffer and return its block number in
; D3, with bit 15 cleared. N comes from the block-number word, and BCLR
; leaves N alone, so N set means the buffer was dirty.
;
; In:    A1/D1 the file control block. A2.L  the volume
; Out:   A5.L  the buffer. D3.W  the block number. N set when it was dirty
; Uses:  A5
;---------------------------------------------------------------------------------------------------
FS_CUR_BUF_BLOCK:
        BSR.W     L_MFILEREAD_LOOP_NO_CONT
        MOVE.W    -2(A5),D3                     ; block number. Bit 15 is dirty, and N follows it
        BCLR.B    #$0F,D3                       ; clear that bit. BCLR leaves N alone
        RTS
;---------------------------------------------------------------------------------------------------
; FILECLOSE_NO_3                                                                            $0047C8
;
; Write this fork back to the directory when its file control block is
; dirty. The return address is popped into A4. A dirty file or volume
; buffer is written first, then the directory block in fcbFlPos is read.
; The entry with this file number receives the fork's start, logical EOF,
; and physical EOF, and the time in flMdDat. The block is marked dirty.
;
; FlushOnly keeps the file control block. Otherwise fifteen words are
; cleared, the whole 30-byte block. The return is JMP (A4).
;
; In:    A1/D1 the file control block. A2.L  the volume. (SP).L  where to continue
; Out:   D0.W  the result, through A4
; Uses:  D0, D3, A3-A5
;---------------------------------------------------------------------------------------------------
FILECLOSE_NO_3:
        MOVEA.L   (SP)+,A4
        BCLR.B    #7,fcbMdRByt(A1,D1.W)         ; dirty bit. Z set means the fork was clean
        BEQ.S     FILECLOSE_DISPOSE
        BSR.S     FS_CUR_BUF_BLOCK
        BPL.S     FILECLOSE_WRITE_DIR
        BSR.W     FILEOPEN_CONT_6_CONT_CONT_4
        BNE.S     FILECLOSE_FLUSH_EXIT
FILECLOSE_WRITE_DIR:
        MOVE.W    fcbFlPos(A1,D1.W),D3          ; directory block of this file
        BSR.W     HFSE_READ_VBM_BLOCK
        BNE.S     FILECLOSE_FLUSH_EXIT
FILECLOSE_DIR_SCAN:
        MOVEQ     #0,D0
        MOVE.L    fcbFlNm(A1,D1.W),D3
FILECLOSE_CONT_5:
        CMP.L     flFlNum(A5,D0.W),D3
        BEQ.S     FILECLOSE_OK_4
        BSR.W     CREATE_NEXT
        BCS.S     FILECLOSE_CONT_5
        MOVEQ     #-43,D0                       ; fnfErr
        BRA.S     FILECLOSE_FLUSH_EXIT
FILECLOSE_OK_4:
        LEA       flStBlk(A5,D0.W),A3           ; this fork's start in the entry
        BSR.S     FILECLOSE_CONT_6
        MOVE.L    Time,flMdDat(A5,D0.W)         ; modification date
        BSET.B    #7,-2(A5)
FILECLOSE_DISPOSE:
        TST.B     FlushOnly
        BNE.S     FILECLOSE_KEEP_FCB
        LEA       fcbFlNm(A1,D1.W),A3
        MOVEQ     #14,D0                        ; 15 words, the whole file control block
FILECLOSE_CLR_FCB:
        CLR.W     (A3)+
        DBF       D0,FILECLOSE_CLR_FCB
FILECLOSE_KEEP_FCB:
        MOVEQ     #0,D0
FILECLOSE_FLUSH_EXIT:
        JMP       (A4)
FILECLOSE_CONT_6:
FP68K_CONT_128_LOOP_CONT_BODY:
        MOVE.L    A4,-(SP)
        LEA       fcbFlags(A1,D1.W),A4
        MOVE.W    (A4)+,D3
        LSL.W     #7,D3                         ; resource bit into C
        BCC.S     FILECLOSE_CONT_7
        ADDA.W    #$000A,A3                     ; resource fork: start, logical EOF, physical EOF
FILECLOSE_CONT_7:
        MOVE.W    (A4)+,(A3)+
        MOVE.L    (A4)+,(A3)+
        MOVE.L    (A4)+,(A3)+
        MOVEA.L   (SP)+,A4
        RTS
;---------------------------------------------------------------------------------------------------
; GetEOF                                                                                    $00483E
;
; The trap _GetEOF. ioLEOF receives fcbEOF.
;
; In:    A0.L  the parameter block. ioRefNum
; Out:   D0.W  the result. ioLEOF is the logical EOF
; Uses:  D0, D1, A1, A2
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) returns an HFS logical EOF. It is not this routine
;---------------------------------------------------------------------------------------------------
GetEOF:
        BSR.W     FSQUEUE_SETUP
        BSR.S     RFNCall
        BNE.S     GETEOF_NO
        MOVE.L    fcbEOF(A1,D1.W),ioLEOF(A0)    ; logical EOF
GETEOF_NO:
        BRA.W     FSQUEUE_DONE
;---------------------------------------------------------------------------------------------------
; RFNCall                                                                                   $004850
;
; Check ioRefNum and load that file control block. Divided by 30, the
; remainder must be 2, and the number must be below the table length.
; The first failure is rfNumErr. File number 0 is fnOpnErr. The volume
; is then checked by FNDFILNAME_CONT_4.
;
; In:    A0.L  the parameter block. ioRefNum
; Out:   D0.W  0, rfNumErr, fnOpnErr, extFSErr, or volOffLinErr
;        A1.L  the table. D1.W  the reference number. A2.L  the volume
; Uses:  D2
;---------------------------------------------------------------------------------------------------
RFNCall:
        MOVEA.L   FCBSPtr,A1
        CLR.L     D1
        MOVE.W    ioRefNum(A0),D1
        MOVE.L    D1,D2
        MOVEQ     #-51,D0                       ; rfNumErr
        DIVU.W    #$001E,D2                     ; 30 bytes per file control block
        SWAP      D2
        SUBQ.W    #2,D2                         ; a reference number is 2 modulo 30
        BNE.S     RFNCALL_CONT
        CMP.W     (A1),D1
        BCC.S     RFNCALL_CONT
        MOVEQ     #-38,D0                       ; fnOpnErr
        MOVE.L    fcbFlNm(A1,D1.W),D2           ; 0 means the slot is empty
        BEQ.S     RFNCALL_CONT
        MOVEA.L   fcbVPtr(A1,D1.W),A2
        BSR.W     FNDFILNAME_CONT_4
RFNCALL_CONT:
        TST.W     D0
        RTS
;---------------------------------------------------------------------------------------------------
; TstMod                                                                                    $004880
;
; RFNCall, then wrPermErr unless write permission is set. That is bit 0
; of fcbMdRByt, bit 8 of the flags word. A locked volume is refused.
;
; In:    A0.L  the parameter block
; Out:   D0.W  0, or the error from RFNCall, wrPermErr, vLckdErr, or wPrErr
; Uses:  D0, D1, A1, A2
;---------------------------------------------------------------------------------------------------
TstMod:
        BSR.S     RFNCall
        BNE.S     TSTMOD_EXIT
        MOVEQ     #-61,D0                       ; wrPermErr
        BTST.B    #0,fcbMdRByt(A1,D1.W)         ; write permission, bit 8 of the flags word
        BEQ.S     TSTMOD_EXIT
        BSR.W     SETVOLINFO_HFS_CONT_3
TSTMOD_EXIT:
        TST.W     D0
        RTS
;---------------------------------------------------------------------------------------------------
; Allocate                                                                                  $004896
;
; The trap _Allocate. ioReqCount is the number of bytes wanted. D0 is 0,
; so the allocator grants blocks instead of rejecting the call first.
; ioActCount receives the bytes added. Fewer than the request is
; dskFulErr. AdjEof updates the other file control blocks of this fork.
;
; In:    A0.L  the parameter block. ioReqCount
; Out:   D0.W  the result. ioActCount is the bytes added
; Uses:  D0-D7, A0-A3
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) allocates space for HFS. It is not this routine
;---------------------------------------------------------------------------------------------------
Allocate:
        BSR.W     FSQUEUE_SETUP
        BSR.S     TstMod
        BNE.S     ALLOCATE_ERR
        MOVE.L    ioReqCount(A0),D4
        MOVEQ     #0,D0                         ; grant what is free. The required count is 0
        BSR.W     LG2PHYS_CONT_2
        BNE.S     ALLOCATE_ERR
        MOVE.L    D6,ioActCount(A0)             ; bytes added
        BSR.W     AdjEof
        MOVEQ     #-34,D0                       ; dskFulErr
        CMP.L     ioReqCount(A0),D6             ; short of ioReqCount
        BCS.S     ALLOCATE_ERR
        MOVEQ     #0,D0
ALLOCATE_ERR:
        BRA.W     FSQUEUE_DONE
;---------------------------------------------------------------------------------------------------
; SetEOF                                                                                    $0048C0
;
; The trap _SetEOF. ioLEOF is the new logical EOF. Below the physical
; EOF, the tail of the chain is freed. Above it, LG2PHYS_NO_3 grows the
; file, and too few free bytes returns dskFulErr before the map is
; written. An equal physical length only stores the logical EOF. A new
; EOF below the mark pulls the mark back.
;
; In:    A0.L  the parameter block. ioLEOF
; Out:   D0.W  the result
; Uses:  D0-D7, A1-A3
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) sets an HFS logical EOF. It is not this routine
;---------------------------------------------------------------------------------------------------
SetEOF:
        BSR.W     FSQUEUE_SETUP
        BSR.S     TstMod
        BNE.S     SETEOF_EXIT
        MOVE.L    ioLEOF(A0),D7                 ; the new logical EOF
        MOVE.L    D7,D4
        SUB.L     fcbPLen(A1,D1.W),D4           ; below the physical EOF borrows. Above it, D4 is the growth
        BCS.S     ADJEOF_NO
        BHI.S     SETEOF_CONT_3
SETEOF_NO:
        MOVEQ     #0,D0
        MOVE.L    D7,fcbEOF(A1,D1.W)
        CMP.L     fcbCrPs(A1,D1.W),D7
        BCC.S     SETEOF_OK_2
        MOVE.L    D7,fcbCrPs(A1,D1.W)           ; the new EOF is below the mark
SETEOF_OK_2:
        BSR.S     AdjEof
SETEOF_EXIT:
        BRA.W     FSQUEUE_DONE
ADJEOF_NO:
        MOVEQ     #0,D6
        MOVE.W    fcbSBlk(A1,D1.W),D3           ; start block
        MOVE.L    vcbAlBlkSiz(A2),D2
        MOVE.L    D7,D4
        BNE.S     ADJEOF_CONT_2
        CLR.W     fcbSBlk(A1,D1.W)              ; the new EOF is 0
        BRA.S     ADJEOF_CONT_3
ADJEOF_CONT:
        MOVE.W    D5,D3
ADJEOF_CONT_2:
        ADD.L     D2,D6
        BSR.W     LG2PHYS_NEXT_2
        SUB.L     D2,D4
        BHI.S     ADJEOF_CONT
        CMP.L     fcbPLen(A1,D1.W),D6
        BCC.S     SETEOF_NO
        MOVE.W    D5,-(SP)
        MOVEQ     #1,D5                         ; entry 1 is the last block
        BSR.W     LG2PHYS_CONT_9
        MOVE.W    (SP)+,D3
ADJEOF_CONT_3:
        BSR.W     LG2PHYS_CONT_10
        MOVE.L    D6,fcbPLen(A1,D1.W)
        BRA.S     SETEOF_NO
SETEOF_CONT_3:
        BSR.W     LG2PHYS_NO_3
        BNE.S     SETEOF_EXIT
        BRA.S     SETEOF_NO
;---------------------------------------------------------------------------------------------------
; AdjEof                                                                                    $00492E
;
; Mark this file control block dirty and copy its start, logical EOF,
; and physical EOF into every other block of the same file number on
; this volume whose resource bit matches. The mark is left alone. LSL #7
; moves bit 9, the resource fork, into C.
;
; In:    A1/D1 this file control block. A2.L  the volume
; Out:   the matching blocks updated. This block's dirty bit set
; Uses:  D0-D6 and A0-A2 are saved
;---------------------------------------------------------------------------------------------------
AdjEof:
        MOVEM.L   D0-D6/A0-A2,-(SP)
        ADDA.W    D1,A1
        MOVE.L    (A1)+,D2
        BSET.B    #7,(A1)                       ; dirty. A1 points at the flags byte
        MOVE.W    (A1),D0
        MOVEM.L   (A1)+,D3-D6/A2
        MOVE.W    D0,D6
        BSR.W     HFSE_NEXT_CONT
        BNE.S     ADJEOF_FOUND_2
ADJEOF_FOUND:
        LEA       fcbFlags(A1,D1.W),A0
        MOVE.W    (A0)+,D0
        EOR.W     D6,D0
        LSL.W     #7,D0                         ; resource bit into C
        BCS.S     ADJEOF_SKIP
        MOVE.W    D3,(A0)+
        MOVE.L    D4,(A0)+
        MOVE.L    D5,(A0)+
ADJEOF_SKIP:
        BSR.W     HFSE_ERR_9
        BEQ.S     ADJEOF_FOUND
ADJEOF_FOUND_2:
        MOVEM.L   (SP)+,D0-D6/A0-A2
        RTS
;---------------------------------------------------------------------------------------------------
; LG2PHYS_NO                                                                                $004966
;
; Map D4 bytes from the current position onto one contiguous run of
; physical blocks. Allocation-block numbers start at 2. The physical
; block is (allocation block - 2) times the blocks in one allocation
; block, plus the byte offset within it, plus vcbAlBlSt. The next map
; entry has to be this block plus one.
;
; D3 returns the first physical block. D0 returns that block plus the
; number of contiguous blocks, before the byte count is clamped. D6
; returns the contiguous bytes, clamped to D4. A block before vcbAlBlSt,
; or an end past the volume, is system error 27.
;
; In:    D4.L  the byte count. D5.L  the position. A1/D1 the file. A2.L  the volume
; Out:   D3.W  the first block. D0.W  the end block. D6.L  the contiguous bytes
; Uses:  D0, D2, D3, D6. D1 is restored
;---------------------------------------------------------------------------------------------------
LG2PHYS_NO:
        MOVEM.L   D1-D2/D4-D5/D7,-(SP)
        MOVE.L    vcbAlBlkSiz(A2),D7
        MOVE.W    fcbSBlk(A1,D1.W),D3
        ADD.L     D5,D4
        SUBQ.L    #1,D4
        MOVEQ     #9,D1
        MOVEQ     #0,D6
        LSR.L     D1,D4
        LSR.L     D1,D7
        MOVE.L    D5,D2
        LSR.L     D1,D2
        BRA.S     LG2PHYS_CONT
LG2PHYS_NEXT:
        BSR.S     LG2PHYS_NEXT_2
        MOVE.W    D5,D3
        SUB.W     D7,D4
        SUB.W     D7,D2
LG2PHYS_CONT:
        CMP.W     D7,D2
        BCC.S     LG2PHYS_NEXT
        MOVE.W    D3,D0
        SUBQ.W    #2,D0
        MULU.W    D7,D0
        ADD.W     D2,D0
        ADD.W     vcbAlBlSt(A2),D0              ; first allocation block on the volume
        MOVE.W    D0,-(SP)
LG2PHYS_OK:
        MOVE.W    D7,D0
        SUB.W     D2,D0
        ADD.W     D0,D6
        SUB.W     D0,D4
        BMI.S     LG2PHYS_DONE
        BSR.S     LG2PHYS_NEXT_2
        MOVEQ     #0,D2
        ADDQ.W    #1,D3
        CMP.W     D3,D5
        BEQ.S     LG2PHYS_OK
LG2PHYS_DONE:
        MOVE.W    (SP)+,D3
        MOVE.W    D3,D0
        ADD.W     D6,D0
        MOVE.W    vcbAlBlSt(A2),D4
        MULU.W    vcbNmAlBlks(A2),D7
        ADD.W     D4,D7
        CMP.W     D7,D0
        BHI.S     LG2PHYS_ERR
        CMP.W     D4,D3
        BCS.S     LG2PHYS_ERR
        ASL.L     D1,D6
        MOVEM.L   (SP)+,D1-D2/D4-D5/D7
        CMP.L     D4,D6
        BLS.S     LG2PHYS_NO_2
        MOVE.L    D4,D6
LG2PHYS_NO_2:
        RTS
LG2PHYS_ERR:
        MOVEQ     #27,D0                        ; system error 27
        _SysError
;---------------------------------------------------------------------------------------------------
; LG2PHYS_NEXT_2                                                                            $0049DC
;
; Read one allocation-map entry. The entries are 12 bits, packed at
; vcbMAdr. ANDI #$0FFF sets Z and the RTS leaves it, so BNE means the
; entry is nonzero. 0 is free. 1 is the last block of a file. Any
; other value is the next allocation-block number.
;
; In:    D3.W  the allocation-block number. A2.L  the volume
; Out:   D5.W  the entry. Z set when it is zero
; Uses:  D0. A2 is restored
;---------------------------------------------------------------------------------------------------
LG2PHYS_NEXT_2:
        MOVEM.L   D0/A2,-(SP)
        MOVEA.L   vcbMAdr(A2),A2
        MOVE.W    D3,D0
        SUBQ.W    #2,D0
        MULU.W    #$000C,D0
        ROR.L     #$4,D0
        ASL.W     #1,D0
        MOVE.L    0(A2,D0.W),D5                 ; one long of the 12-bit allocation map
        CLR.W     D0
        ROL.L     #$4,D0
        ADDI.W    #$000C,D0
        ROL.L     D0,D5
        ANDI.W    #$0FFF,D5                     ; the entry. 0 is free, 1 is the last block
        MOVEM.L   (SP)+,D0/A2
        RTS
;---------------------------------------------------------------------------------------------------
; LG2PHYS_NO_3                                                                              $004A08
;
; Add allocation blocks to this fork. Allocate enters at LG2PHYS_CONT_2
; with D0 already 0. D0 is the number of bytes that must be obtained.
; Free bytes are the block size times vcbFreeBks. Below D4, D4 shrinks
; to the free bytes. A result still below D0 is dskFulErr, with the map
; left unchanged. D0 of 0 lets the call grant
; what it can.
;
; A file with no start block is given a first block and map entry 1.
; Further blocks extend the chain. Each new block decreases vcbFreeBks.
; The volume is marked dirty. D6 is the bytes added.
;
; In:    D4.L  the bytes wanted. D0.L  the bytes required. A1/D1 the file
;        A2.L  the volume
; Out:   D0.W  0 or dskFulErr. D6.L  the bytes added. fcbPLen and fcbSBlk updated
; Uses:  D2-D7 and A0-A3 are saved
;---------------------------------------------------------------------------------------------------
LG2PHYS_NO_3:
        MOVE.L    D4,D0
LG2PHYS_CONT_2:
        MOVEM.L   D1-D5/D7/A0-A3,-(SP)
        MOVE.L    vcbAlBlkSiz(A2),D7
        MOVE.L    D7,D6
        MULU.W    vcbFreeBks(A2),D6             ; free bytes. The block size is a long; this uses its low word
        CMP.L     D6,D4
        BLS.S     LG2PHYS_NO_4
        MOVE.L    D6,D4
LG2PHYS_NO_4:
        CMP.L     D0,D4
        BCC.S     LG2PHYS_OK_2
        MOVEQ     #-34,D0                       ; dskFulErr. D0 is the bytes required, and 0 for Allocate
LG2PHYS_EXIT:
        MOVEM.L   (SP)+,D1-D5/D7/A0-A3
        RTS
LG2PHYS_OK_2:
        MOVE.L    fcbPLen(A1,D1.W),D2
        MOVEQ     #0,D6
        MOVE.W    fcbSBlk(A1,D1.W),D3
        BNE.S     LG2PHYS_CONT_3
        BSR.S     LG2PHYS_NEXT_3
        MOVE.W    D5,fcbSBlk(A1,D1.W)
        MOVE.W    D5,D3
        MOVEQ     #1,D5
        BSR.W     LG2PHYS_CONT_9
        BRA.S     LG2PHYS_CONT_5
LG2PHYS_ERR_2:
        MOVE.W    D5,D3
LG2PHYS_CONT_3:
        BSR.S     LG2PHYS_NEXT_2
        CMPI.W    #1,D5                         ; entry 1 is the last block
        BNE.S     LG2PHYS_ERR_2
LG2PHYS_NO_5:
        CMP.W     vcbNmAlBlks(A2),D3
        BHI.S     LG2PHYS_OK_3
        ADDQ.W    #1,D3
        BSR.S     LG2PHYS_NEXT_2
        SUBQ.W    #1,D3
        TST.W     D5
        BNE.S     LG2PHYS_OK_3
        MOVE.W    D3,D5
        ADDQ.W    #1,D5
LG2PHYS_CONT_4:
        BSR.W     LG2PHYS_CONT_9
        MOVE.W    D5,D3
        MOVEQ     #1,D5
        BSR.S     LG2PHYS_CONT_9
LG2PHYS_CONT_5:
        ADD.L     D7,D6
        ADD.L     D7,D2
        SUBQ.W    #1,vcbFreeBks(A2)             ; one fewer free block
        CMP.L     D6,D4
        BHI.S     LG2PHYS_NO_5
        MOVE.L    D2,fcbPLen(A1,D1.W)
        ST.B      vcbFlags(A2)                  ; the volume is dirty
        MOVEQ     #0,D0
        BRA.S     LG2PHYS_EXIT
LG2PHYS_OK_3:
        BSR.S     LG2PHYS_NEXT_3
        BRA.S     LG2PHYS_CONT_4
;---------------------------------------------------------------------------------------------------
; LG2PHYS_NEXT_3                                                                            $004A8A
;
; Find a contiguous run of free allocation blocks. The run has to cover
; the bytes still needed, and it is at least vcbClpSiz. D5 is the first
; block of the run.
;
; In:    D4.L  the bytes still needed. D6.L  the bytes already added. A2.L  the volume
; Out:   D5.W  the first free allocation block
; Uses:  D0-D4, D6, A1, A3 are saved
;---------------------------------------------------------------------------------------------------
LG2PHYS_NEXT_3:
        MOVEM.L   D0-D4/D6/A1/A3,-(SP)
        SUB.L     D6,D4
        CMP.L     vcbClpSiz(A2),D4              ; at least a clump
        BCC.S     LG2PHYS_OK_4
        MOVE.L    vcbClpSiz(A2),D4
LG2PHYS_OK_4:
        MOVEA.L   vcbMAdr(A2),A1
        MOVEA.W   vcbNmAlBlks(A2),A3
        ADDQ.W    #1,A3
        MOVEQ     #0,D5
        MOVEQ     #2,D0
        MOVEQ     #2,D2
        MOVEQ     #0,D3
        MOVEQ     #0,D6
        CLR.W     -(SP)
LG2PHYS_NO_6:
        MOVE.B    (A1)+,D1
        LSL.W     #8,D1
        BCHG.B    #0,D5
        BNE.S     LG2PHYS_ERR_3
        MOVE.B    (A1),D1
        LSR.W     #4,D1
        BRA.S     LG2PHYS_CONT_6
LG2PHYS_ERR_3:
        MOVE.B    (A1)+,D1
        ANDI.W    #$0FFF,D1
LG2PHYS_CONT_6:
        BNE.S     LG2PHYS_NO_8
        ADD.L     D7,D3
        CMP.L     D6,D3
        BLS.S     LG2PHYS_NO_7
        MOVE.L    D3,D6
        MOVE.W    D2,(SP)
        CMP.L     D4,D3
        BCC.S     LG2PHYS_CONT_8
LG2PHYS_NO_7:
        ADDQ.W    #1,D0
        BRA.S     LG2PHYS_CONT_7
LG2PHYS_NO_8:
        ADDQ.W    #1,D0
        MOVE.W    D0,D2
        MOVEQ     #0,D3
LG2PHYS_CONT_7:
        CMP.W     A3,D0
        BLS.S     LG2PHYS_NO_6
LG2PHYS_CONT_8:
        MOVE.W    (SP)+,D5
        MOVEM.L   (SP)+,D0-D4/D6/A1/A3
        RTS
;---------------------------------------------------------------------------------------------------
; LG2PHYS_CONT_9                                                                            $004AEC
;
; Write D5 into allocation-map entry D3. The entry is 12 bits inside
; the longword at vcbMAdr.
;
; In:    D3.W  the allocation-block number. D5.W  the new entry. A2.L  the volume
; Out:   that map longword
; Uses:  D0, D6. A2 is restored
;---------------------------------------------------------------------------------------------------
LG2PHYS_CONT_9:
        MOVEM.L   D0/D6/A2,-(SP)
        MOVEA.L   vcbMAdr(A2),A2
        MOVE.W    D3,D0
        SUBQ.W    #2,D0
        MULU.W    #$000C,D0
        ROR.L     #$4,D0
        ASL.W     #1,D0
        MOVE.L    0(A2,D0.W),D6                 ; the map longword
        SWAP      D0
        LSR.W     #8,D0
        LSR.W     #4,D0
        ADDI.W    #$000C,D0
        ROL.L     D0,D6
        ANDI.W    #$F000,D6
        OR.W      D5,D6
        ROR.L     D0,D6
        SWAP      D0
        MOVE.L    D6,0(A2,D0.W)                 ; store the packed entry
        MOVEM.L   (SP)+,D0/D6/A2
        RTS
;---------------------------------------------------------------------------------------------------
; LG2PHYS_CONT_10                                                                           $004B24
;
; Free the chain that starts at D3. Each entry is read, written as 0,
; and vcbFreeBks increases. Entry 1 ends the chain. A start of 0 does
; nothing. The volume is marked dirty.
;
; In:    D3.W  the first allocation block, or 0. A2.L  the volume
; Out:   the chain is free. vcbFreeBks includes the released blocks
; Uses:  D3, D5
;---------------------------------------------------------------------------------------------------
LG2PHYS_CONT_10:
        TST.W     D3                            ; a start block of 0 is an empty fork
        BEQ.S     LG2PHYS_CONT_11
LG2PHYS_NO_9:
        BSR.W     LG2PHYS_NEXT_2
        MOVE.W    D5,-(SP)
        CLR.W     D5
        BSR.S     LG2PHYS_CONT_9
        ADDQ.W    #1,vcbFreeBks(A2)             ; one more free block
        MOVE.W    (SP)+,D3
        CMPI.W    #1,D3                         ; stop after the last block
        BNE.S     LG2PHYS_NO_9
        ST.B      vcbFlags(A2)                  ; the volume is dirty
LG2PHYS_CONT_11:
        RTS
