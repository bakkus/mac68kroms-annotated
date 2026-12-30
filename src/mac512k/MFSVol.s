; MFSVol.s
; MFS volumes: mount, unmount, flush, get/set vol
; $0039B8-$003F04
;
; Mount, eject, unmount, and flush, and the calls that name the default volume. A volume
; is one master directory block, the block in DrMstrBlk, which is block 2. The block
; begins with the MFS signature $D2D7. It describes one flat directory file and the start
; of the allocation map.
;
; A mounted volume is a 94-byte volume control block on VCBQHdr. The first volume is
; DefVCBPtr. An open fork is a 30-byte file control block in the table at FCBSPtr. Every
; trap in this file is one element of the file-system queue FSQHdr, and finishes at
; FSQUEUE_DONE.
;
; ToExtFS ($03F2) is the hook for an external file system. Nothing in this file reads it.
; A drive or a volume whose file-system id is not zero returns extFSErr from here, and
; the external system is not entered. ExtFSHook runs afterwards, from FSQUEUE_DONE.
;
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) is HFS, a different file system, and does not use this layout

;---------------------------------------------------------------------------------------------------
; MountVol                                                                                  $0039B8
;
; The trap _MountVol. ioVRefNum is a drive number and must be positive. A drive that
; already has a volume control block returns volOnLinErr. FindDrive returns nsDrvErr
; when the drive is not in the drive queue, and extFSErr when its file-system id is
; not zero.
;
; The new volume control block is 94 bytes. Its reference number is the first negative
; number that GetVCBRFN does not find. The volume buffer is 522 bytes, a 10-byte header
; plus a 512-byte block. vcbBufAdr points 10 bytes in. The block's tag lives at -10
; and its block number, with the dirty flag in bit 15, lives at -2.
;
; DrMstrBlk is read into that buffer. The first word must be $D2D7, and drAlBlkSiz
; must be a non-zero multiple of 512. The first 64 bytes are copied in at vcbSigWord.
; If an off-line volume has those same 64 bytes, it is put back on line: the low byte
; of vcbAtrb is copied onto the new block first so that byte is not part of the match,
; vcbDrvNum of the old block must be 0, and the new drive number, driver reference,
; and buffer are stored in the old block. The new block is disposed and NewMount is
; cleared. A failure disposes a block this call created, and leaves a rematch alone.
;
; The allocation map is 12-bit entries, one for each allocation block. Its byte length
; is (3 * vcbNmAlBlks + 1) / 2, saved in vcbMLen. The map starts at byte 64 of the
; master directory block and spills into the following blocks. An entry of 0 is free.
; Allocation-block numbers start at 2. The walk reads vcbNmAlBlks entries, so the last
; number it reads is vcbNmAlBlks+1, and badMDBErr results unless that many zeros equal
; vcbFreeBks.
;
; The directory file is then read from vcbDirSt for vcbBlLn blocks. HFSE_OK_4_CONT_3
; recomputes each fork's physical length from its chain. The highest file number is
; pushed up so vcbNxtFNum stays above it, and a file count that differs from vcbNmFls
; is stored. Any of those changes sets the dirty flag in the high byte of vcbFlags.
; A driver status call with csCode 8 sets bit 7 of the low byte of vcbAtrb when the
; disk is write-protected. The same byte also receives the repair flags from D7.
;
; A volume that was not a rematch is queued on VCBQHdr, and the first one is stored
; in DefVCBPtr. ioVRefNum of the parameter block returns the negative reference number.
;
; In:    A0.L  the parameter block. ioVRefNum is the drive number
; Out:   D0.W  the result. On success ioVRefNum is the volume reference number
; Uses:  D1-D3, D7, A1-A3, A5
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) mounts an HFS volume, which is not this routine
;---------------------------------------------------------------------------------------------------
MountVol:
        BSR.W     FSQUEUE_CLR_OFFLINE
        ST.B      NewMount                      ; a new block, until an off-line volume matches
        MOVEQ     #-50,D0                       ; paramErr
        MOVE.W    ioVRefNum(A0),D2
        BLE.S     MOUNTVOL_ERR
        MOVE.W    D2,D0
        BSR.W     FindVCBDrv
        BNE.S     MOUNTVOL_HAVEDRIVE
        MOVEQ     #-55,D0                       ; volOnLinErr: the drive is already mounted
MOUNTVOL_ERR:
        BRA.S     FSQUEUE_DONE
MOUNTVOL_HAVEDRIVE:
        BSR.W     FindDrive
        BNE.S     MOUNTVOL_ERR
        MOVEA.L   A0,A2
        MOVEQ     #94,D0                        ; MFSVCBLen
        _NewPtrSysClear
        BNE.S     MOUNTVOL_ERR
        EXG       A0,A2
        MOVE.W    D2,vcbDrvNum(A2)
        MOVE.W    D1,vcbDRefNum(A2)
MOUNTVOL_INIT_LOOP:
        SUBQ.W    #1,D0
        MOVEM.L   D0/A2,-(SP)
        BSR.W     GetVCBRFN
        MOVEM.L   (SP)+,D0/A2
        BEQ.S     MOUNTVOL_INIT_LOOP
        MOVE.W    D0,vcbVRefNum(A2)
        MOVE.L    #$20A,D0                      ; 522 bytes: a 10-byte header and a 512-byte block
        _NewPtrSysClear
        BNE.S     MOUNTVOL_CLEANUP
        ADDA.W    #$000A,A0                     ; vcbBufAdr points past the header
        MOVE.L    A0,vcbBufAdr(A2)
        MOVE.W    DrMstrBlk,D3
        BSR.W     HFSE_READ_VBM_BLOCK
        BNE.S     MOUNTVOL_ERR_DISP_BUF
        MOVEQ     #-57,D0                       ; noMacDskErr
        CMPI.W    #$D2D7,(A5)                   ; MFS signature
        BNE.S     MOUNTVOL_ERR_DISP_BUF
        MOVEQ     #-60,D0                       ; badMDBErr
        MOVE.L    drAlBlkSiz(A5),D1
        BEQ.S     MOUNTVOL_ERR_DISP_BUF
        ANDI.W    #$01FF,D1                     ; drAlBlkSiz must be a multiple of 512
        BNE.S     MOUNTVOL_ERR_DISP_BUF
        MOVEQ     #31,D0                        ; 32 words, the first 64 bytes of the master directory block
        MOVEA.L   A5,A1
        LEA       vcbSigWord(A2),A0
MOUNTVOL_COPY_MDB:
        MOVE.W    (A1)+,(A0)+
        DBF       D0,MOUNTVOL_COPY_MDB
        MOVE.L    ($0358).W,D0                  ; head of VCBQHdr. The address stays raw
MOUNTVOL_CHK_QUEUE:
        BEQ.S     MOUNTVOL_REGISTER
        MOVEA.L   D0,A0
        MOVE.B    $13(A0),$13(A2)               ; low byte of vcbAtrb, kept out of the compare
        LEA       vcbSigWord(A0),A1
        LEA       vcbSigWord(A2),A3
        MOVEQ     #15,D0
MOUNTVOL_CMP_NAME:
        CMPM.L    (A1)+,(A3)+
        BNE.S     MOUNTVOL_NEXT_VCB
        DBF       D0,MOUNTVOL_CMP_NAME
        TST.W     (A1)                          ; vcbDrvNum: only an off-line volume matches
        BNE.S     MOUNTVOL_NEXT_VCB
        CLR.B     NewMount
        MOVE.L    (A3)+,(A1)+                   ; vcbDrvNum and vcbDRefNum from the new block
        MOVE.L    vcbBufAdr(A2),vcbBufAdr(A0)
        EXG       A0,A2
        _DisposPtr
        BRA.S     MOUNTVOL_REGISTER
MOUNTVOL_NEXT_VCB:
        MOVE.L    (A0),D0                       ; qLink
        BRA.S     MOUNTVOL_CHK_QUEUE
MOUNTVOL_ERR_DISP_MDB:
        BSR.S     DISPOSE_VCB_MDB
MOUNTVOL_ERR_DISP_BUF:
        BSR.S     DISPOSE_VCB_BUF
MOUNTVOL_CLEANUP:
        TST.B     NewMount                      ; cleared on a rematch, so the adopted volume is not disposed
        BEQ.S     MOUNTVOL_RETURN
        BSR.S     DISPOSE_VCB_VCB
MOUNTVOL_RETURN:
        BRA.W     MOUNTVOL_ERR
DISPOSE_VCB_MDB:
        MOVE.W    D0,-(SP)
        MOVEA.L   vcbMAdr(A2),A0
        _DisposPtr
        BRA.S     DISPOSE_VCB_RETURN
DISPOSE_VCB_BUF:
        MOVE.W    D0,-(SP)
        MOVEA.L   vcbBufAdr(A2),A0              ; the buffer pointer is 10 bytes past the block NewPtr returned
        SUBQ.W    #8,A0
        SUBQ.W    #2,A0
        _DisposPtr
        BRA.S     DISPOSE_VCB_RETURN
DISPOSE_VCB_VCB:
        MOVE.W    D0,-(SP)
        MOVEA.L   A2,A0
        _DisposPtr
DISPOSE_VCB_RETURN:
        MOVE.W    (SP)+,D0
        RTS
MOUNTVOL_REGISTER:
        MOVEQ     #3,D2
        MULU.W    vcbNmAlBlks(A2),D2            ; map bytes = (3 * vcbNmAlBlks + 1) / 2
        ADDQ.L    #1,D2
        LSR.L     #$1,D2
        MOVE.W    D2,vcbMLen(A2)
        MOVEQ     #64,D7                        ; the map begins at byte 64 of the master directory block
        MOVE.L    D2,D0
        _NewPtrSys
        BNE.S     MOUNTVOL_ERR_DISP_BUF
        MOVE.L    A0,vcbMAdr(A2)
HFSE_NO:
        MOVE.W    0(A5,D7.W),(A0)+              ; one word of the map. D7 is a running offset, not a field
        ADDQ.W    #2,D7
        SUBQ.W    #2,D2
        BLE.S     HFSE_NO_2
        CMPI.W    #$0200,D7                     ; the next master-directory block holds the rest of the map
        BCS.S     HFSE_NO
        ADDQ.W    #1,D3
        BSR.W     HFSE_READ_VBM_BLOCK
        BNE.S     MOUNTVOL_ERR_DISP_MDB
        MOVEQ     #0,D7
        BRA.S     HFSE_NO
HFSE_NO_2:
        MOVEQ     #2,D3                         ; allocation-block numbers start at 2
        MOVEQ     #0,D1
HFSE_NO_CONT:
        BSR.W     LG2PHYS_NEXT_2
        BNE.S     HFSE_NO_3                     ; a non-zero entry is in use
        ADDQ.W    #1,D1
HFSE_NO_3:
        CMP.W     vcbNmAlBlks(A2),D3
        BHI.S     HFSE_NO_OK                    ; D3 has passed vcbNmAlBlks+1
        ADDQ.W    #1,D3
        BRA.S     HFSE_NO_CONT
HFSE_NO_OK:
        MOVEQ     #-60,D0                       ; badMDBErr unless the free count matches vcbFreeBks
        CMP.W     vcbFreeBks(A2),D1
        BNE.W     MOUNTVOL_ERR_DISP_MDB
        MOVEQ     #0,D1
        MOVEQ     #0,D2
        MOVEQ     #0,D7
        BSR.W     FILEFILETFSETCATINFO_HFS_CONT_2_CONT
        BNE.W     MOUNTVOL_ERR_DISP_MDB
HFSE_NO_CONT_2:
        MOVEQ     #0,D0
HFSE_CONT_5:
        TST.B     flFlags(A5,D0.W)              ; flFlags = 0: no more entries in this block
        BEQ.S     HFSE_OK_4
        ADDQ.W    #1,D1
        CMP.L     flFlNum(A5,D0.W),D2
        BHI.S     HFSE_CONT_5_NEWMAX
        MOVE.L    flFlNum(A5,D0.W),D2
HFSE_CONT_5_NEWMAX:
        LEA       flStBlk(A5,D0.W),A3
        BSR.W     HFSE_OK_4_CONT_3
        LEA       flRStBlk(A5,D0.W),A3
        BSR.S     HFSE_OK_4_CONT_3
        BSR.W     CREATE_NEXT
        BCS.S     HFSE_CONT_5
HFSE_OK_4:
        BSR.W     FILEWRITE_NEXT
        BEQ.S     HFSE_NO_CONT_2
        CMPI.W    #$FFDF,D0                     ; dirFulErr (-33): the directory file has no further block
        BNE.W     MOUNTVOL_ERR_DISP_MDB
        CMP.L     vcbNxtFNum(A2),D2             ; D2 is the highest file number seen
        BCS.S     HFSE_OK_4_CONT
        ADDQ.L    #1,D2
        MOVE.L    D2,vcbNxtFNum(A2)
        ADDQ.B    #1,D7                         ; bit 0 of D7: the next file number was raised
HFSE_OK_4_CONT:
        CMP.W     vcbNmFls(A2),D1
        BEQ.S     HFSE_OK_4_OK
        MOVE.W    D1,vcbNmFls(A2)
        ADDQ.B    #2,D7                         ; bit 1 of D7: the file count was rewritten
HFSE_OK_4_OK:
        TST.B     D7
        SNE.B     vcbFlags(A2)                  ; any repair sets the dirty flag, bit 15 of vcbFlags
        LEA       Params,A0
        MOVE.W    #8,csCode(A0)                 ; csCode 8: ask the driver whether the disk is write-protected
        _Status
        TST.B     $1E(A0)                       ; csParam+2. Bit 7 set means write-protected
        BPL.S     HFSE_OK_4_SKIP_BSET
        BSET.B    #7,D7                         ; bit 7 of D7: the hardware lock
HFSE_OK_4_SKIP_BSET:
        MOVE.B    D7,$13(A2)                    ; low byte of vcbAtrb. The repair bits in D7 are stored with it
        MOVEA.L   FSQHead,A0
        MOVE.W    vcbVRefNum(A2),ioVRefNum(A0)
        TST.B     NewMount
        BEQ.S     HFSE_OK_4_CONT_2
        MOVEA.L   A2,A0
        LEA       VCBQHdr,A1
        TST.L     qHead(A1)                     ; queue empty: this is the default volume
        BNE.S     HFSE_OK_4_SKIP_DEFVCB
        MOVE.L    A2,DefVCBPtr
HFSE_OK_4_SKIP_DEFVCB:
        JSR       Enqueue(PC)
HFSE_OK_4_CONT_2:
        MOVEQ     #0,D0
        BRA.W     MOUNTVOL_ERR
;---------------------------------------------------------------------------------------------------
; HFSE_OK_4_CONT_3                                                                          $003BAA
;
; Follow one fork's allocation chain and correct the directory entry when the physical
; length on the disk does not match the chain. A3 points at the fork's start block,
; which is followed by the logical length and the physical length.
;
; The start block in D3 is an allocation-block number. The next map entry is read into
; D5. An entry of 0 ends the chain and is not counted. Any other entry counts one
; allocation block. An entry of 1 is the last block, so the walk stops after counting
; it. A computed length of 0 also clears the start block. A logical length past the
; computed length is clamped down to it. A change marks the directory block dirty and
; sets bit 2 of D7.
;
; In:    A3.L  the fork: start block, logical length, physical length
;        A2.L  the volume control block. A5.L  the directory block
;        D7.B  repair flags for MountVol
; Out:   the fork fields, when the physical length differed. D7 bit 2 if it did
; Uses:  D2-D6
;---------------------------------------------------------------------------------------------------
HFSE_OK_4_CONT_3:
        MOVEM.L   D2-D6,-(SP)
        MOVEQ     #0,D6
        MOVE.L    vcbAlBlkSiz(A2),D2
        MOVE.W    (A3),D3                       ; start allocation block of the fork
        BEQ.S     HFSE_NO_5
HFSE_OK_4_CONT_4:
        BSR.W     LG2PHYS_NEXT_2
        MOVE.W    D5,D3
        BEQ.S     HFSE_NO_5                     ; next entry is 0: stop, and do not count a block
        ADD.L     D2,D6
        CMPI.W    #1,D3                         ; entry 1: this block is the last one
        BNE.S     HFSE_OK_4_CONT_4
HFSE_NO_5:
        MOVE.W    (A3)+,D3                      ; start block, then the logical length, then the physical length
        MOVE.L    (A3)+,D4
        MOVE.L    (A3)+,D5
        CMP.L     D5,D6
        BEQ.S     HFSE_NO_5_OK                  ; computed length matches the physical length
        MOVE.L    D6,-(A3)
        BNE.S     HFSE_NO_5_CONT                ; a non-zero physical length keeps the start block
        CLR.W     D3                            ; physical length 0: clear the start block
HFSE_NO_5_CONT:
        CMP.L     D6,D4
        BLS.S     HFSE_NO_5_CONT_2
        MOVE.L    D6,D4                         ; logical length past the chain is clamped to the chain
HFSE_NO_5_CONT_2:
        MOVE.L    D4,-(A3)
        MOVE.W    D3,-(A3)
        BSET.B    #7,-2(A5)                     ; dirty bit of the directory block in the volume buffer
        BSET.B    #2,D7                         ; bit 2 of D7: a directory entry was repaired
HFSE_NO_5_OK:
        MOVEM.L   (SP)+,D2-D6
        RTS
;---------------------------------------------------------------------------------------------------
; QueueSearch                                                                               $003BF2
;
; Walk a queue looking for a word. D0 is the value and D1 is the byte offset of the
; word in each element. The search starts at qHead. A match returns that element.
;
; D2 is saved and restored. The queue header in A0 is not.
;
; In:    A0.L  the queue header. D0.W  the key. D1.W  the offset of the word
; Out:   Z set and D0.W = 0, A0.L = the element. Z clear and D0.W = -1 if none
; Uses:  A0
;---------------------------------------------------------------------------------------------------
QueueSearch:
        MOVE.L    D2,-(SP)
        MOVE.L    qHead(A0),D2                  ; qHead
QSEARCH_LOOP:
        BEQ.S     QSEARCH_NOTFOUND
        MOVEA.L   D2,A0
        CMP.W     0(A0,D1.W),D0                 ; the word at the caller's offset
        BEQ.S     QSEARCH_FOUND
        MOVE.L    (A0),D2                       ; qLink
        BRA.S     QSEARCH_LOOP
QSEARCH_FOUND:
        MOVEQ     #0,D0
QSEARCH_RET:
        MOVE.L    (SP)+,D2
        TST.W     D0                            ; Z set: the element was found and D0 is 0
        RTS
QSEARCH_NOTFOUND:
        MOVEQ     #-1,D0
        BRA.S     QSEARCH_RET
;---------------------------------------------------------------------------------------------------
; FindDrive                                                                                 $003C12
;
; Look up a drive number in DrvQHdr. The drive-queue element holds the driver reference
; at dQRefNum and the file-system id at dQFSID. An id of 0 is MFS. The branch to
; FINDDRIVE_FOUND is the path where the drive is not in the queue.
;
; In:    D2.W  the drive number. A0.L  preserved
; Out:   D0.W  0, extFSErr, or nsDrvErr. D1.W  the driver reference on success
; Uses:  D0, D1, A0
;---------------------------------------------------------------------------------------------------
FindDrive:
        MOVE.L    A0,-(SP)
        MOVE.W    D2,D0
        LEA       DrvQHdr,A0
        MOVEQ     #6,D1                         ; dQDrive
        BSR.S     QueueSearch
        BNE.S     FINDDRIVE_FOUND               ; not in the drive queue
        MOVE.W    dQRefNum(A0),D1
        MOVE.W    dQFSID(A0),D0
        BEQ.S     FINDDRIVE_EMPTY
        MOVEQ     #-58,D0                       ; extFSErr: the drive's file-system id is not MFS
FINDDRIVE_EMPTY:
        MOVEA.L   (SP)+,A0
        RTS
FINDDRIVE_FOUND:
        MOVEQ     #-56,D0                       ; nsDrvErr
        BRA.S     FINDDRIVE_EMPTY
;---------------------------------------------------------------------------------------------------
; Eject                                                                                     $003C34
;
; The trap _Eject. _FlushVol runs to completion first. DTRMV3 then selects the volume.
; A mounted MFS volume is taken off line: vcbDrvNum is cleared, the drive number is
; saved over vcbDRefNum, and the map and the volume buffer are disposed. The volume
; control block stays on VCBQHdr so a later mount can match it by name.
;
; When the volume is not found, the drive number in ioVRefNum is ejected instead, if
; FindDrive accepts it. The driver call is asynchronous. Its csCode is 7 and its
; completion is FSQUEUE_DONE, which is what finishes this file call.
;
; In:    A0.L  the parameter block
; Out:   D0.W  the result, through FSQUEUE_DONE or the control completion
; Uses:  D1, D2, A1, A2
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) ejects an HFS volume. That source is not this routine
;---------------------------------------------------------------------------------------------------
Eject:
        _FlushVol
        BSR.W     FSQUEUE_SETUP
        BSR.W     DTRMV3
        BEQ.S     FINDDRIVE_CONT_2
        MOVE.W    ioVRefNum(A0),D2              ; no mounted volume: eject the drive number in ioVRefNum
        BSR.S     FindDrive
        BEQ.S     EJECT_NO_3
FINDDRIVE_NO_2:
        BRA.W     FSQUEUE_DONE
FINDDRIVE_CONT_2:
        BSR.W     HFSE_NO_9_CONT_3
        BNE.S     FINDDRIVE_NO_2
        LEA       vcbDrvNum(A2),A1
        MOVE.W    (A1),D2
        BEQ.S     FINDDRIVE_NO_2                ; drive number 0: the volume is already off line
        CLR.W     (A1)+                         ; clear vcbDrvNum. A1 now points at vcbDRefNum
        MOVE.W    (A1),D1                       ; the driver reference number
        MOVE.W    D2,(A1)+                      ; keep the drive number where the driver reference was
        ADDQ.W    #4,A1                         ; A1 now points at vcbMAdr
        BSR.W     DISPOSE_VCB_MDB
        CLR.L     (A1)+                         ; vcbMAdr = nil
        BSR.W     DISPOSE_VCB_BUF
        CLR.L     (A1)                          ; vcbBufAdr = nil
EJECT_NO_3:
        LEA       Params,A0
        LEA       ioVRefNum(A0),A1
        MOVE.W    D2,(A1)+
        MOVE.W    D1,(A1)+
        MOVE.W    #7,(A1)                       ; csCode = 7, eject
        LEA       FSQUEUE_DONE(PC),A1
        MOVE.L    A1,ioCompletion(A0)
        DC.W      $A404                         ; _Control, asynchronous. The _Control macro is the synchronous trap $A004
        RTS
;---------------------------------------------------------------------------------------------------
; UnmountVol                                                                                $003C8A
;
; The trap _UnmountVol. FlushOnly is cleared so the shared flush path disposes the
; volume control block after it has written the volume back. The call is synchronous.
;
; In:    A0.L  the parameter block
; Out:   D0.W  the result
; Uses:  D0-D3, D7, A0-A2, A5
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) unmounts an HFS volume. That source is not this routine
;---------------------------------------------------------------------------------------------------
UnmountVol:
        BSR.W     FSQUEUE_CLR_OFFLINE
        CLR.B     FlushOnly                     ; unmount disposes the volume after the flush
        BRA.S     EJECT_NO_3_CONT
;---------------------------------------------------------------------------------------------------
; FlushVol                                                                                  $003C94
;
; The trap _FlushVol. FlushOnly is set so the volume stays mounted. UnmountVol joins
; at EJECT_NO_3_CONT with the flag clear.
;
; Every open file on the volume is flushed. A dirty volume buffer is written. If the
; volume itself is dirty and still on line, vcbLsMod is stamped with Time and the
; first 64 bytes plus the allocation map are written back to DrMstrBlk and the blocks
; that follow it. The high byte of vcbFlags is then cleared.
;
; With FlushOnly clear, the map and the buffer are disposed unless the volume is
; already off line, the block is removed from VCBQHdr, DefVCBPtr is cleared if it
; pointed here, and the block is disposed.
;
; In:    A0.L  the parameter block
; Out:   D0.W  the result
; Uses:  D0-D3, D7, A0-A2, A5
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) flushes an HFS volume. That source is not this routine
;---------------------------------------------------------------------------------------------------
FlushVol:
        BSR.W     FSQUEUE_SETUP
        ST.B      FlushOnly                     ; flush keeps the volume mounted
EJECT_NO_3_CONT:
        BSR.W     DTRMV3
        BNE.S     EJECT_NO_3_CONT_2
        BSR.W     HFSE_NO_9_CONT_3
        BNE.S     EJECT_NO_3_CONT_2
        BSR.W     SETVOLINFO_HFS_CONT_3_CONT
UNMOUNTVOL_CONT_2:
        TST.L     fcbFlNm(A1,D1.W)
        BEQ.S     EJECT_NO_3_NO
        CMPA.L    fcbVPtr(A1,D1.W),A2
        BNE.S     EJECT_NO_3_NO
        BSR.W     FILECLOSE_NO_3
EJECT_NO_3_CONT_2:
        BNE.S     HFSE_LOOP_NO
EJECT_NO_3_NO:
        BSR.W     HFSE_NEXT
        BCS.S     UNMOUNTVOL_CONT_2
        TST.W     vcbDrvNum(A2)                 ; off line: there is no master directory block to write
        BEQ.S     HFSE_NO_9
        MOVEA.L   vcbBufAdr(A2),A5
        MOVE.W    -2(A5),D3                     ; block number in the volume buffer. Bit 15 is the dirty flag
        BCLR.B    #$0F,D3                       ; Z set: the buffer was clean. BCLR leaves N alone and clears the bit in D3
        BEQ.S     EJECT_NO_3_CONT_3
        BSR.W     FILEOPEN_CONT_6_CONT_CONT_3
        BNE.S     HFSE_LOOP_NO
EJECT_NO_3_CONT_3:
        TST.W     vcbFlags(A2)                  ; bit 15 of vcbFlags clear: the volume does not need a new master block
        BPL.S     HFSE_NO_9
        MOVE.W    DrMstrBlk,D3
        CLR.L     -$A(A5)                       ; clear the eight-byte tag in front of the buffer
        CLR.L     -6(A5)
        MOVEQ     #31,D0
        MOVEA.L   A5,A1
        LEA       vcbSigWord(A2),A0
        MOVE.L    Time,vcbLsMod(A2)             ; vcbLsMod, also the field a flush uses as the backup time
HFSE_LOOP:
        MOVE.W    (A0)+,(A1)+
        DBF       D0,HFSE_LOOP
        MOVEA.L   vcbMAdr(A2),A0
        MOVE.W    vcbMLen(A2),D2
        MOVEQ     #64,D7
HFSE_LOOP_CONT:
        MOVE.W    (A0)+,0(A5,D7.W)              ; store the map. D7 is a running offset into the block
        ADDQ.W    #2,D7
        SUBQ.W    #2,D2
        BLE.S     HFSE_LOOP_CONT_2
        CMPI.W    #$0200,D7
        BCS.S     HFSE_LOOP_CONT
        BSR.W     FILEOPEN_CONT_6_CONT_CONT_3
        BNE.S     HFSE_LOOP_NO
        ADDQ.W    #1,D3
        CLR.L     D7
        BRA.S     HFSE_LOOP_CONT
HFSE_LOOP_NO:
        BRA.W     FSQUEUE_DONE
HFSE_LOOP_CONT_2:
        CMPI.W    #$0200,D7
        BCS.S     HFSE_LOOP_CONT_3
        CLR.W     0(A5,D7.W)                    ; pad the rest of this master-directory block with zeros
        ADDQ.W    #2,D7
        BRA.S     HFSE_LOOP_CONT_2
HFSE_LOOP_CONT_3:
        BSR.W     FILEOPEN_CONT_6_CONT_CONT_3
        BNE.S     HFSE_LOOP_NO
HFSE_NO_9:
        CLR.B     vcbFlags(A2)                  ; the volume is clean
        TST.B     FlushOnly
        BNE.S     HFSE_NO_9_CONT_2
        TST.W     vcbDrvNum(A2)
        BEQ.S     BMCHK_NO                      ; already off line: eject disposed the map and the buffer
        BSR.W     DISPOSE_VCB_MDB
        BSR.W     DISPOSE_VCB_BUF
BMCHK_NO:
        MOVEA.L   A2,A0
        LEA       VCBQHdr,A1
        JSR       Dequeue(PC)
        CMPA.L    DefVCBPtr,A2
        BNE.S     HFSE_NO_9_CONT
        CLR.L     DefVCBPtr                     ; the default volume is being unmounted
HFSE_NO_9_CONT:
        _DisposPtr
HFSE_NO_9_CONT_2:
        MOVEQ     #0,D0
        BRA.S     HFSE_LOOP_NO
;---------------------------------------------------------------------------------------------------
; HFSE_NO_9_CONT_3                                                                          $003D74
;
; Reject a volume that is not MFS. vcbFSID is 0 for a volume this file system mounted.
;
; In:    A2.L  the volume control block
; Out:   D0.W  0, or extFSErr. Z follows D0
; Uses:  D0
;---------------------------------------------------------------------------------------------------
HFSE_NO_9_CONT_3:
        MOVE.W    vcbFSID(A2),D0                ; 0 is MFS
        BEQ.S     HFSE_NO_9_CONT_4
        MOVEQ     #-58,D0                       ; extFSErr
HFSE_NO_9_CONT_4:
        RTS
;---------------------------------------------------------------------------------------------------
; GetVCBRFN                                                                                 $003D7E
;
; Find a volume control block on VCBQHdr. GetVCBRFN matches vcbVRefNum. FindVCBDrv
; matches vcbDrvNum. Both keys are the word in D0.
;
; In:    D0.W  the reference number, or the drive number for FindVCBDrv
; Out:   A2.L  the block and D0.W = 0, or D0.W = nsvErr. D1 and A0 are preserved
; Uses:  A2
;---------------------------------------------------------------------------------------------------
GetVCBRFN:
        MOVEM.L   D1/A0,-(SP)
        MOVEQ     #78,D1                        ; offset of vcbVRefNum
        BRA.S     GETVCBRFN_SCAN
FindVCBDrv:
        MOVEM.L   D1/A0,-(SP)
        MOVEQ     #72,D1                        ; offset of vcbDrvNum
GETVCBRFN_SCAN:
        LEA       VCBQHdr,A0
        BSR.W     QueueSearch
        BNE.S     GETVCBRFN_NSVERR
        MOVEA.L   A0,A2
GETVCBRFN_RET:
        MOVEM.L   (SP)+,D1/A0
        RTS
GETVCBRFN_NSVERR:
        MOVEQ     #-35,D0                       ; nsvErr
        BRA.S     GETVCBRFN_RET
;---------------------------------------------------------------------------------------------------
; DTRMV3                                                                                    $003DA2
;
; Choose the volume for a call. With no file name, DTRMV1 uses ioVRefNum: 0 is
; DefVCBPtr, a negative value is a volume reference number, and a positive value is a
; drive number. No default volume is paramErr.
;
; A name is a Pascal string. The scan walks backward to a colon. The characters before
; the colon are the volume name and are compared with vcbVN; both pointers passed to
; _CmpString are past the length byte. The characters after the colon are the file
; name: A4 points at them and D2 is their length. D3 is the volume-name length, not
; counting the colon. No colon leaves the volume to DTRMV1 and the whole string is
; the file name. An empty string is bdNamErr. A name that matches no volume is nsvErr.
;
; On success A2 is the volume, ReqstVol is set, and D0 is 0.
;
; In:    A0.L  the parameter block. D2.L  the name pointer, for DTRMV1_CONT_7
; Out:   A2.L  the volume. A4.L and D2.W the file name, when a name was parsed
;        D3.W  the volume-name length when the string contained a colon
; Uses:  D0, D2-D4, A1, A4
;---------------------------------------------------------------------------------------------------
DTRMV3:
        TST.L     ioFileName(A0)
        BNE.S     DTRMV1_NO_4
DTRMV1:
        MOVE.W    ioVRefNum(A0),D0
        BEQ.S     DTRMV1_EMPTY                  ; ioVRefNum 0: DefVCBPtr
        BMI.S     DTRMV1_CONT                   ; negative: a volume reference number
        BSR.S     FindVCBDrv
DTRMV1_CONT_2:
        BNE.S     DTRMV1_FOUND
        MOVE.L    A2,ReqstVol
        TST.W     D0
DTRMV1_FOUND:
        RTS
DTRMV1_CONT:
        BSR.S     GetVCBRFN
        BRA.S     DTRMV1_CONT_2
DTRMV1_EMPTY:
        MOVE.L    DefVCBPtr,D0
        BEQ.S     DTRMV1_NO
        MOVEA.L   D0,A2
        MOVEQ     #0,D0
        BRA.S     DTRMV1_CONT_2
DTRMV1_NO:
        MOVEQ     #-50,D0                       ; paramErr: there is no default volume
        RTS
DTRMV1_NO_4:
        MOVE.L    ioFileName(A0),D2
DTRMV1_CONT_7:
        MOVEM.L   D4-D6/A0-A1/A3/A6,-(SP)
        BEQ.S     DTRMV1_EMPTY_2
        MOVEA.L   D2,A4
        MOVEQ     #0,D2
        MOVE.B    (A4)+,D2                      ; length byte, then the characters
        MOVE.L    D2,D3
        BEQ.S     DTRMV1_EMPTY_2
DTRMV1_NO_5:
        MOVE.B    -1(A4,D3.W),D4
        CMPI.B    #$3A,D4                       ; ':'
        BEQ.S     DTRMV1_FOUND_3
        SUBQ.W    #1,D3
        BNE.S     DTRMV1_NO_5
        BSR.S     DTRMV1                        ; no colon: the volume comes from ioVRefNum
DTRMV1_CONT_8:
        MOVEM.L   (SP)+,D4-D6/A0-A1/A3/A6
        TST.W     D0
        RTS
DTRMV1_EMPTY_2:
        MOVEQ     #-37,D0                       ; bdNamErr: the name is empty
        BRA.S     DTRMV1_CONT_8
DTRMV1_FOUND_3:
        SUB.L     D3,D2                         ; D2 becomes the length of the file name
        MOVEA.L   A4,A1
        ADDA.L    D3,A4                         ; A4 points at the file name, past the colon
        SUBQ.W    #1,D3                         ; volume name length, excluding the colon
        MOVE.L    ($0358).W,D0                  ; head of VCBQHdr
DTRMV1_CONT_9:
        BEQ.S     DTRMV1_CONT_10
        MOVEA.L   D0,A2
        LEA       vcbVN(A2),A0
        MOVEQ     #0,D0
        MOVE.B    (A0)+,D0
        SWAP      D0
        MOVE.W    D3,D0
        _CmpString
        BNE.S     DTRMV1_FOUND_5
        MOVE.L    A2,ReqstVol
        BRA.S     DTRMV1_CONT_8
DTRMV1_FOUND_5:
        MOVE.L    (A2),D0
        BNE.S     DTRMV1_CONT_9
DTRMV1_CONT_10:
        MOVEQ     #-35,D0                       ; nsvErr
        BRA.S     DTRMV1_CONT_8
;---------------------------------------------------------------------------------------------------
; SetVol                                                                                    $003E2E
;
; The trap _SetVol. The volume selected by DTRMV3 becomes DefVCBPtr.
;
; In:    A0.L  the parameter block
; Out:   D0.W  the result
; Uses:  D0, A2
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) sets the default volume for HFS. It is not this routine
;---------------------------------------------------------------------------------------------------
SetVol:
        BSR.W     FSQUEUE_SETUP
        BSR.W     DTRMV3
        BNE.S     SETVOL_ERR
        MOVE.L    A2,DefVCBPtr
SETVOL_ERR:
        BRA.W     FSQUEUE_DONE
;---------------------------------------------------------------------------------------------------
; GetVol                                                                                    $003E40
;
; The trap _GetVol. DefVCBPtr is copied into ioVRefNum. When ioFileName is not nil,
; vcbVN is copied there, the length byte included. No default volume is nsvErr.
; GETVOL_CONT_2 is also the tail of GetVolInfo.
;
; In:    A0.L  the parameter block
; Out:   D0.W  the result. ioVRefNum and, when a name buffer was passed, the name
; Uses:  D0, D1, A1, A2
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) returns an HFS default volume. It is not this routine
;---------------------------------------------------------------------------------------------------
GetVol:
        BSR.W     FSQUEUE_SETUP
        MOVE.L    DefVCBPtr,D1
        BEQ.S     GETVOL_NO
        MOVEA.L   D1,A2
        BSR.S     GETVOL_CONT_2
GETVOL_CONT:
        BRA.W     FSQUEUE_DONE
GETVOL_NO:
        MOVEQ     #-35,D0
        BRA.S     GETVOL_CONT
GETVOL_CONT_2:
        MOVE.W    vcbVRefNum(A2),ioVRefNum(A0)
        LEA       vcbVN(A2),A2
        MOVE.L    ioFileName(A0),D0
        BEQ.S     GETVOL_SKIP
        MOVEA.L   D0,A1
        MOVE.B    (A2),D0
GETVOL_LOOP:
        MOVE.B    (A2)+,(A1)+                   ; copy the length byte and the characters
        SUBQ.B    #1,D0
        BCC.S     GETVOL_LOOP
GETVOL_SKIP:
        MOVEQ     #0,D0
        RTS
;---------------------------------------------------------------------------------------------------
; GetVolInfo                                                                                $003E74
;
; The trap _GetVolInfo. ioVolIndex above 0 walks VCBQHdr from the head, one-based.
; Zero uses DTRMV1, so ioVRefNum or the default. Below zero uses DTRMV3, so a name
; can select the volume. An index past the end of the queue is nsvErr.
;
; Bit 6 of the low byte of vcbAtrb is set when any file control block points at this
; volume, and cleared when none does. Seventeen words, from vcbCrDate through
; vcbFreeBks, are copied to ioVCrDate. The reference number and the volume name are
; then copied the same way GetVol copies them.
;
; In:    A0.L  the parameter block. ioVolIndex selects the volume
; Out:   D0.W  the result. The volume information begins at ioVCrDate
; Uses:  D0-D2, A1, A2
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) returns HFS volume information. It is not this routine
;---------------------------------------------------------------------------------------------------
GetVolInfo:
        BSR.W     FSQUEUE_SETUP
        MOVE.W    ioVolIndex(A0),D2
        BGT.S     GETVOLINFO_CONT_2
        BEQ.S     GETVOLINFO_EMPTY
        BSR.W     DTRMV3
        BRA.S     GETVOLINFO_CONT
GETVOLINFO_EMPTY:
        BSR.W     DTRMV1
GETVOLINFO_CONT:
        BNE.S     HFSE_CONT_13_CONT
        BRA.S     GETVOLINFO_EXIT
GETVOLINFO_CONT_2:
        MOVE.L    ($0358).W,D1                  ; head of VCBQHdr
GETVOLINFO_CONT_3:
        BEQ.S     GETVOL_NO
        SUBQ.W    #1,D2
        MOVEA.L   D1,A2
        BEQ.S     GETVOLINFO_EXIT               ; one-based: D2 has reached the requested volume
        MOVE.L    (A2),D1                       ; qLink
        BRA.S     GETVOLINFO_CONT_3
GETVOLINFO_EXIT:
        BSET.B    #6,$13(A2)                    ; bit 6 of the low byte of vcbAtrb: assume a file is open
        BSR.S     SETVOLINFO_HFS_CONT_3_CONT
HFSE_CONT_13:
        CMPA.L    fcbVPtr(A1,D1.W),A2
        BEQ.S     HFSE_CONT_13_OK
        BSR.S     HFSE_NEXT
        BCS.S     HFSE_CONT_13
        BCLR.B    #6,$13(A2)                    ; no file control block points at this volume
HFSE_CONT_13_OK:
        MOVEQ     #32,D0                        ; 17 words, from vcbCrDate through vcbFreeBks
HFSE_CONT_13_OK_2:
        MOVE.W    vcbCrDate(A2,D0.W),ioVCrDate(A0,D0.W)
        SUBQ.W    #2,D0
        BPL.S     HFSE_CONT_13_OK_2
        BSR.S     GETVOL_CONT_2
HFSE_CONT_13_CONT:
        BRA.W     FSQUEUE_DONE
;---------------------------------------------------------------------------------------------------
; SETVOLINFO_HFS_CONT_3                                                                     $003EC8
;
; Refuse a write to a locked volume. Bit 15 of vcbAtrb is the software lock. Bit 7
; of the low byte is the hardware write-protect bit recorded at mount.
;
; In:    A2.L  the volume control block
; Out:   D0.W  0, vLckdErr, or wPrErr
; Uses:  D0
;---------------------------------------------------------------------------------------------------
SETVOLINFO_HFS_CONT_3:
        MOVEQ     #-46,D0                       ; vLckdErr
        TST.W     vcbAtrb(A2)                   ; bit 15 is the software lock
        BMI.S     SETVOLINFO_HFS_CONT_3_OK
        MOVEQ     #-44,D0                       ; wPrErr
        TST.B     $13(A2)                       ; bit 7 of the low byte is the hardware lock
        BMI.S     SETVOLINFO_HFS_CONT_3_OK
        MOVEQ     #0,D0
SETVOLINFO_HFS_CONT_3_OK:
        RTS
SETVOLINFO_HFS_CONT_3_CONT:
        MOVEA.L   FCBSPtr,A1
        MOVEQ     #2,D1
        RTS
;---------------------------------------------------------------------------------------------------
; HFSE_NEXT                                                                                 $003EE4
;
; Step D1 to the next file control block. Each block is 30 bytes. The first word of
; the table at A1 is the table's length in bytes. C is set when D1 is still inside it.
;
; In:    D1.W  the reference number. A1.L  the file-control-block table
; Out:   D1.W  the next reference number. C set when that number is in the table
; Uses:  D1
;---------------------------------------------------------------------------------------------------
HFSE_NEXT:
        ADDI.W    #$001E,D1                     ; 30 bytes to the next file control block
        CMP.W     (A1),D1                       ; C set when D1 is still below the table length
        RTS
;---------------------------------------------------------------------------------------------------
; HFSE_NEXT_CONT                                                                            $003EEC
;
; Find an open file control block with file number D2 on the volume in A2. The first
; match returns with Z set. MOVE.W #0,CCR clears C so a failed search does not look
; like another block.
;
; In:    D2.L  the file number. A2.L  the volume
; Out:   Z set, D1.W  the reference number, A1.L  the table. Z clear if none
; Uses:  D0, D1, A1
;---------------------------------------------------------------------------------------------------
HFSE_NEXT_CONT:
        BSR.S     SETVOLINFO_HFS_CONT_3_CONT
HFSE_NEXT_CONT_2:
        CMP.L     fcbFlNm(A1,D1.W),D2
        BNE.S     HFSE_ERR_9
        CMPA.L    fcbVPtr(A1,D1.W),A2
        BEQ.S     HFSE_NEXT_MATCH
HFSE_ERR_9:
        BSR.S     HFSE_NEXT
        BCS.S     HFSE_NEXT_CONT_2
        MOVE.W    #0,CCR                        ; not found. C is clear, so the caller stops
HFSE_NEXT_MATCH:
        RTS
