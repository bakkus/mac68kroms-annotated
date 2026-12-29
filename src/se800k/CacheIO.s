; CacheIO.s
; File system: disk access (OS/HFS/CacheIO.a)
;
; The start of CACHE.s also tells about this file.
;
; FAULTS. VBASICIO has a fault.

;---------------------------------------------------------------------------------------------------
; CacheIO
;
; Reads a disk block into a cache buffer or into a private buffer. In the Mac II and the Portable,
; no file has a private buffer.
; In:    A4.L  the cache buffer header, with the disk block in cbhDBlk
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W  0 = no error, offLinErr = the disk is not in the drive, ioErr = all other errors. The
;        flags agree with D0.W
; Uses:  D0
; Name:  Apple, map: the name of the module
; Map:   CACHEIO, READOWNBUF and READBLOCK. The last 2 are in CacheIO.a:108-109. TFSRFN1.a has a
;        different routine, ReadBlock. The assembler reads READBLOCK and ReadBlock as 2 names
; Apple: OS/HFS/CacheIO.a:108-114 and 157-176
;---------------------------------------------------------------------------------------------------
CacheIO:
READOWNBUF:
READBLOCK:
        MOVE.L    (SP)+,-(A6)                   ; VBASICIO gets the return address and D1-A5 from the stack at A6
        MOVEM.L   D1-A5,-(A6)
        MOVEQ     #0,D1                         ; 0 = read
        BRA.S     SetUpIO

;---------------------------------------------------------------------------------------------------
; WriteOwnBuf
;
; Writes the private buffer of a file to the disk. In the Mac II and the Portable the routine is
; dead code: only FlushOwnBuf calls it, after a BEQ that always goes to the exit.
; In:    A4.L  the address of the data - lenCBH
;        D1.W  the reference number of the file
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W  as CacheIO
; Uses:  D0
; Apple: OS/HFS/CacheIO.a:132-135
;
;---------------------------------------------------------------------------------------------------
WriteOwnBuf:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-A5,-(A6)
        BRA.S     WriteFBlk

;---------------------------------------------------------------------------------------------------
; WriteBlock
;
; Writes a cache buffer to its disk block. It does not change the dirty flag: the callers do that.
; In:    A4.L  the cache buffer header
;        A6.L  the file system stack
; Out:   D0.W  as CacheIO
; Uses:  D0
; Apple: OS/HFS/CacheIO.a:137-176
;---------------------------------------------------------------------------------------------------
WriteBlock:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-A5,-(A6)
        MOVEA.L   cbhVCBPtr(A4),A2
        MOVE.L    cbhDBlk(A4),D0                ; for a volume block: the tag has the disk block
        MOVE.W    cbhFRefNum(A4),D1
        BEQ.S     WriteBlock.tags               ; no file
WriteFBlk:
        ; In Apple's source this is WrBlkCom (CacheIO.a:148).
        MOVEA.L   FCBSPtr,A1
        MOVE.L    cbhFlBlk(A4),D0               ; for a file: the tag has the file block
WriteBlock.tags:
        BSR.W     SetUpTags
        MOVEQ     #1,D1                         ; 1 = write
SetUpIO:
        ; In Apple's source this is RWSetUp (CacheIO.a:157).
        ; Fill the parameter block of the File Manager. There is only one, because the File Manager
        ; does one call at a time.
        LEA       Params,A0
        MOVE.W    vcbDrvNum(A2),ioDrvNum(A0)
        MOVE.W    vcbDRefNum(A2),ioRefNum(A0)
        LEA       cbhData(A4),A1
        MOVE.L    A1,ioBuffer(A0)
        MOVE.W    #1,ioPosMode(A0)              ; from the start of the disk
        MOVE.L    #bufSiz,ioByteCount(A0)
        MOVE.L    cbhDBlk(A4),D0
        LSL.L     #8,D0
        ADD.L     D0,D0                         ; block * 512
        MOVE.L    D0,ioPosOffset(A0)
CallBasicIO:
        ; All disk access of the File Manager goes through this vector. A0 = the parameter block,
        ; D1.B = 0 for a read.
        MOVE.L    JBasicIO,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; VBASICIO
;
; Calls the disk driver for the File Manager, and continues the File Manager when the driver is
; ready. All disk access of the File Manager comes here.
;
; This is the reason for the stack at A6. Each File Manager routine that can come here moves its
; return address and registers from the usual stack to the stack at A6. Thus, when VBASICIO has
; started the driver, the usual stack is the same as at the start of the call to the File Manager.
; One RTS then goes back to the program, and the File Manager waits. When the driver is done, it
; calls RWIOComp, usually in an interrupt. RWIOComp loads A6 again and continues the File Manager
; after the read or write. The File Manager code has no special parts for this.
; In:    A0.L  the parameter block, complete but for ioCompletion
;        D1.B  0 = read, other = write
;        FSCallAsync  0 = wait for the driver
;        (A6)  D1-D7/A0-A5 of the caller, then its return address
; Out:   D0.W  0 = no error, offLinErr = the disk is not in the drive, ioErr = all other errors. The
;        flags agree with D0.W
;        FSIOErr  the error of the driver, if D0.W is ioErr
;        D1-D7, A0-A5 from the stack at A6
; Uses:  D0-D7, A0-A6. D1-D7 and A0-A5 get the values of the caller again
; Apple: Patches/PatchPlusROM.a:2822-2882, the repaired version for the Macintosh Plus: the same
;        code. OS/HFS/CacheIO.a:183-317 also has a test of the SCSI bus, keeps all registers at
;        RWCont, and gives notEnoughMemoryErr to the caller
;---------------------------------------------------------------------------------------------------
VBASICIO:
        MOVE.L    A6,HFSStkPtr                  ; for the completion routine
        TST.B     FSCallAsync
        BNE.S     VBASICIO.async
        TST.B     D1
        BNE.S     VBASICIO.syncWrite
        _Read
        BRA.S     RWGetStack
VBASICIO.syncWrite:
        _Write
        BRA.S     RWGetStack
VBASICIO.async:
        LEA       RWIOComp(PC),A1
        MOVE.L    A1,ioCompletion(A0)
        ; The driver can be done before the trap returns, or after. The code after the trap and the
        ; completion routine each set hfsContd. The one that finds the bit set is the last of the 2,
        ; and it continues the File Manager. The first one only returns.
        BCLR      #hfsContd,HFSFlags
        TST.B     D1
        BNE.S     VBASICIO.asyncWrite
        DC.W      $A402                         ; _Read ,ASYNC
        BRA.S     VBASICIO.started
VBASICIO.asyncWrite:
        DC.W      $A403                         ; _Write ,ASYNC
VBASICIO.started:
        BEQ.S     VBASICIO.wait                 ; no error from the driver
        TST.W     ioResult(A0)
        BLE.S     RWCont                        ; an error: do not wait, continue the file call here
VBASICIO.wait:
        BSET      #hfsContd,HFSFlags
        BNE.S     RWGetStack                    ; the driver is ready: continue here. D0 comes from the trap, not from the driver, thus an error of the driver is lost
RWReturn:
        ; In Apple's source this is RWRTS (CacheIO.a:287).
        ; This RTS goes back to the program. If RWIOComp continued the File Manager, the RTS goes to
        ; .restore. After the BEQ in RWIOComp, it ends the completion routine.
        RTS

;---------------------------------------------------------------------------------------------------
; RWIOComp
;
; The completion routine for an asynchronous disk access. It usually runs in an interrupt, and
; continues the File Manager there. The File Manager can call VBASICIO again for the next block:
; then that RTS comes back here.
; In:    D0.W  the result of the driver
;        HFSStkPtr  the stack at A6, from VBASICIO
; Out:   as VBASICIO, for the File Manager routine that waits
; Uses:  D0-D3, A0-A3
; Apple: Patches/PatchPlusROM.a:2859-2882, OS/HFS/CacheIO.a:291-317
;---------------------------------------------------------------------------------------------------
RWIOComp:
        BSET      #hfsContd,HFSFlags
        BEQ.S     RWReturn                      ; the trap did not return: VBASICIO continues
RWCont:
        MOVEM.L   D4-D7/A4-A6,-(SP)             ; an interrupt routine must not change these registers
        PEA       RWIOComp.restore(PC)          ; the RTS of the File Manager comes to .restore
RWGetStack:
        ; In Apple's source this is RWCont1 (CacheIO.a:299).
        MOVEA.L   HFSStkPtr,A6
        MOVEM.L   (A6)+,D1-A5                   ; the registers of the File Manager routine
        MOVE.L    (A6)+,-(SP)                   ; its return address
        TST.W     D0
        BEQ.S     RWIOComp.setFlags             ; no error
        CMPI.W    #-$41,D0                      ; offLinErr = -65
        BEQ.S     RWIOComp.setFlags             ; this error goes to the caller without a change
        MOVE.W    D0,FSIOErr                    ; keep the error of the driver
        MOVEQ     #-$24,D0                      ; ioErr = -36
RWIOComp.setFlags:
        TST.W     D0
        RTS
RWIOComp.restore:
        MOVEM.L   (SP)+,D4-D7/A4-A6
        RTS

;---------------------------------------------------------------------------------------------------
; RdBlocks
;
; Reads blocks from the disk into the buffer of the program. This is only the jump through the
; vector JRdBlocks, and a patch can replace the routine there. VRDBLOCKS is the routine in the ROM,
; and it has the inputs and the outputs.
; In:    JRdBlocks  address of the routine
; Out:   as VRDBLOCKS
; Uses:  D0
; Apple: OS/HFS/CacheIO.a:342-344
;---------------------------------------------------------------------------------------------------
RdBlocks:
        MOVE.L    JRdBlocks,-(SP)               ; jump to the vector and change no register
        RTS

;---------------------------------------------------------------------------------------------------
; VRDBLOCKS
;
; Reads blocks that are together on the disk into the buffer of the program. VWRBLOCKS uses the same
; code for a write.
; In:    A0.L  the parameter block of the program. The data goes to ioBuffer + ioActCount
;        A2.L  the VCB
;        A6.L  the file system stack
;        D3.L  the first disk block
;        D6.L  the number of bytes
; Out:   D0.W  as VBASICIO
; Uses:  D0
; Apple: OS/HFS/CacheIO.a:345-375
;---------------------------------------------------------------------------------------------------
VRDBLOCKS:
        MOVEQ     #0,D0                         ; 0 = read
RdWrBlocks:
        ; In Apple's source this is RWBlksSub (CacheIO.a:351).
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-A5,-(A6)
        MOVEA.L   ioBuffer(A0),A5
        ADDA.L    ioActCount(A0),A5             ; after the bytes of earlier parts
        MOVE.W    D0,D1
        MOVEQ     #rdVerify,D0                  ; keep only the verify bit of the position mode
        AND.B     ioPosMode+1(A0),D0
        LEA       Params,A0                     ; the parameter block of the File Manager
        MOVE.W    vcbDRefNum(A2),ioRefNum(A0)
        MOVE.W    vcbDrvNum(A2),ioDrvNum(A0)
        MOVE.L    A5,ioBuffer(A0)
        MOVE.L    D6,ioReqCount(A0)
        MOVE.W    #1,ioPosMode(A0)              ; from the start of the disk
        OR.B      D0,ioPosMode+1(A0)            ; the driver can do a verify
        MOVE.L    D3,D0
        LSL.L     #8,D0
        ADD.L     D0,D0                         ; block * 512
        MOVE.L    D0,ioPosOffset(A0)
        BRA.W     CallBasicIO

;---------------------------------------------------------------------------------------------------
; WrBlocks
;
; Writes blocks from the buffer of the program to the disk. This is only the jump through the vector
; JWrBlocks, and a patch can replace the routine there. VWRBLOCKS is the routine in the ROM, and it
; has the inputs and the outputs.
; In:    JWrBlocks  address of the routine
; Out:   as VWRBLOCKS
; Uses:  D0
; Apple: OS/HFS/CacheIO.a:377-379
;---------------------------------------------------------------------------------------------------
WrBlocks:
        MOVE.L    JWrBlocks,-(SP)               ; jump to the vector and change no register
        RTS

;---------------------------------------------------------------------------------------------------
; VWRBLOCKS
;
; Writes blocks that are together on the disk from the buffer of the program.
; In:    A0.L  the parameter block of the program. The data comes from ioBuffer + ioActCount
;        A1.L, D1.W  the FCB table and the reference number of the file
;        A2.L  the VCB
;        D3.L  the first disk block
;        D5.L  the byte position in the file, for the tag
;        D6.L  the number of bytes
;        A6.L  the file system stack
; Out:   D0.W  as VBASICIO
; Uses:  D0
; Apple: OS/HFS/CacheIO.a:380-388
;---------------------------------------------------------------------------------------------------
VWRBLOCKS:
        MOVE.L    D5,D0
        LSR.L     #8,D0
        LSR.L     #1,D0                         ; D0 = the first file block
        BSR.S     SetUpTags
        MOVEQ     #1,D0                         ; 1 = write
        BRA.S     RdWrBlocks

;---------------------------------------------------------------------------------------------------
; SetUpTags
;
; Makes the tag bytes for a disk write. This is only the jump through the vector JSetUpTags, and a
; patch can replace the routine there. VSETUPTAGS is the routine in the ROM, and it has the inputs.
; In:    JSetUpTags  address of the routine
; Out:   as VSETUPTAGS
; Uses:  D0
; Name:  Apple, CacheIO.a:390
; Apple: OS/HFS/CacheIO.a:390-392
;---------------------------------------------------------------------------------------------------
SetUpTags:
        MOVE.L    JSetUpTags,-(SP)              ; jump to the vector and change no register
        RTS

;---------------------------------------------------------------------------------------------------
; VSETUPTAGS
;
; Makes the tag bytes for a disk write in low memory. A tag says which file a disk block belongs to,
; so that a repair program can put a damaged disk together again. A 720K or 1440K disk (MFM) has no
; tags.
; In:    D0.L  the file block, or the disk block for a volume block
;        D1.W  the reference number of the file, 0 = a volume block
;        A1.L  the FCB table
;        A2.L  the VCB
; Out:   BufTgFNum.L  the file number
;        BufTgFFlg.W  the file flags in the high byte, for a volume block bits 24-31 of the block
;        number. The low byte is bits 16-23 of the block number
;        BufTgFBkNum.W  the low word of the block number
;        BufTgDate.L  HFS: the write count of the volume, MFS: the time
;        HFSTagData  two long words: the Finder type and the directory of the file, or 0
; Uses:  D0
; Apple: OS/HFS/CacheIO.a:393-424
;---------------------------------------------------------------------------------------------------
VSETUPTAGS:
        TST.W     D1
        BEQ.S     VSETUPTAGS.volume
        MOVE.L    fcbFlNm(A1,D1.W),BufTgFNum
        MOVE.L    D0,BufTgFFlg                  ; also writes BufTgFBkNum
        MOVE.B    fcbMdRByt(A1,D1.W),BufTgFFlg  ; writes the flags over the high byte of the block number
        MOVE.L    fcbFType(A1,D1.W),HFSTagData
        MOVE.L    fcbDirID(A1,D1.W),HFSTagData+4
VSETUPTAGS.date:
        JSR       TFSVCBTst(PC)                 ; HFS?
        BNE.S     VSETUPTAGS.mfs
        MOVE.L    vcbWrCnt(A2),BufTgDate        ; the order of the writes
        ADDQ.L    #1,vcbWrCnt(A2)
        RTS
VSETUPTAGS.volume:
        MOVE.L    D0,BufTgFFlg
        MOVEQ     #fsRtParID,D0                 ; the file number of a volume block
        MOVE.L    D0,BufTgFNum
        CLR.L     HFSTagData
        CLR.L     HFSTagData+4
        BRA.S     VSETUPTAGS.date
VSETUPTAGS.mfs:
        MOVE.L    Time,BufTgDate
        RTS
