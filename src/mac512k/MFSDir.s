; MFSDir.s
; MFS catalog: create, delete, rename, file info
; $003F04-$00448C
;
; Create, delete, rename, and the calls that read and write a directory entry. MFS keeps
; one directory file on the volume, starting at block vcbDirSt for vcbBlLn blocks. The
; master directory block is the block in DrMstrBlk, which is block 2, and it names that
; file. An entry is in use when bit 7 of flFlags is set. Bit 0 is the file lock. The name
; is a Pascal string at flNam. Entries are packed on even boundaries, and a zero flFlags
; ends the entries in a block.
;
; An open fork is a 30-byte file control block in the table at FCBSPtr. The volume control
; blocks sit on VCBQHdr. These traps run one at a time from the file-system queue FSQHdr.
;
; ToExtFS ($03F2) is the hook for an external file system. Nothing in this file reads it.
; A volume whose file-system id is not zero fails with extFSErr before the directory is
; touched. ExtFSHook runs later, from FSQUEUE_DONE.
;
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) is HFS, a different file system, and does not use this layout

;---------------------------------------------------------------------------------------------------
; OpenRF                                                                                    $003F04
;
; The trap _OpenRF. RegRsrc is cleared, and FileOpen's path opens the resource
; fork. FileOpen itself sets RegRsrc and opens the data fork.
;
; In:    A0.L  the parameter block. D1.W  the trap word
; Out:   D0.W  the result, from the shared open path
; Uses:  the registers FileOpen uses
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) opens an HFS resource fork. It is not this routine
;---------------------------------------------------------------------------------------------------
OpenRF:
        BSR.W     FSQUEUE_SETUP
        CLR.B     RegRsrc                       ; resource fork: RegRsrc clear
        BRA.S     FILEOPEN_CONT
;---------------------------------------------------------------------------------------------------
; FileOpen                                                                                  $003F0E
;
; The trap _Open. A free file control block has file number 0. A full table is
; tmfoErr, and a failure clears ioRefNum. FndFilName leaves A5 on the entry.
; The block number in the buffer, with bit 15 cleared, is stored as fcbFlPos.
;
; ioOwnBuf may be nil. A buffer is advanced 10 bytes, the same header the volume
; buffer uses, and the stored pointer is the data. The entry's first word has
; flFlags in the high byte, so the lock bit lands in bit 8. Bit 9 is set for the
; resource fork, and the start, logical EOF, and physical EOF then come from the
; resource-fork fields. fsRdPerm clears bit 8. Otherwise bit 8 is toggled, and a
; lock that was set returns permErr.
;
; A second open of the same file and fork, with the same write bit, returns
; opWrErr and that existing reference number. The new block receives the file
; number, flags, start, both lengths, a mark of 0, the volume, the buffer, and
; the directory block.
;
; In:    A0.L  the parameter block. ioPermssn, ioOwnBuf, and the file name
; Out:   D0.W  the result. ioRefNum is the new slot, or the existing one
;        on opWrErr
; Uses:  D0-D7, A1-A5
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) opens an HFS file. It is not this routine
;---------------------------------------------------------------------------------------------------
FileOpen:
        BSR.W     FSQUEUE_SETUP
        ST.B      RegRsrc                       ; data fork: RegRsrc set
FILEOPEN_CONT:
        BSR.S     SETVOLINFO_HFS_CONT_3_CONT
FILEOPEN_CONT_2:
        TST.L     fcbFlNm(A1,D1.W)              ; a free slot has file number 0
        BEQ.S     FILEOPEN_CONT_2_CONT_3
        BSR.S     HFSE_NEXT
        BCS.S     FILEOPEN_CONT_2
        MOVEQ     #-42,D0                       ; tmfoErr
FILEOPEN_CONT_2_CONT:
        CLR.W     ioRefNum(A0)                  ; failure: no reference number
FILEOPEN_CONT_2_CONT_2:
        BRA.W     FSQUEUE_DONE
FILEOPEN_CONT_2_CONT_3:
        MOVE.W    D1,ioRefNum(A0)               ; the free slot
        ADD.L     A1,D1
        BSR.W     FndFilName
        BNE.S     FILEOPEN_CONT_2_CONT
        MOVEA.L   D1,A3
        MOVE.W    -2(A1),D7                     ; directory block. Bit 15 is the buffer's dirty flag
        BCLR.B    #$0F,D7                       ; fcbFlPos keeps the block number
        MOVE.W    (A5),D3                       ; flFlags in the high byte, the version in the low byte
        ANDI.W    #$01FF,D3                     ; the lock bit is left in bit 8
        MOVE.L    ioOwnBuf(A0),D0               ; ioOwnBuf, or nil
        MOVEA.L   D0,A4
        BEQ.S     FILEOPEN_CONT_2_CONT_4
        ADDQ.L    #8,A4                         ; eight bytes of the 10-byte buffer header
        CLR.W     (A4)+                         ; the block-number word. A4 is now the data
FILEOPEN_CONT_2_CONT_4:
        LEA       flFlNum(A5),A5                ; file number, then this fork's start and lengths
        MOVE.L    (A5)+,D2                      ; flFlNum
        MOVE.W    (A5)+,D4                      ; flStBlk
        MOVE.L    (A5)+,D5                      ; data logical EOF
        MOVE.L    (A5)+,D6                      ; data physical EOF
        TST.B     RegRsrc                       ; set: keep the data fork
        BNE.S     FILEOPEN_CONT_2_CONT_5
        BSET.B    #9,D3                         ; fcbFlgRBit: resource fork
        MOVE.W    (A5)+,D4                      ; flRStBlk
        MOVE.L    (A5)+,D5                      ; resource logical EOF
        MOVE.L    (A5)+,D6                      ; resource physical EOF
FILEOPEN_CONT_2_CONT_5:
        CMPI.B    #1,ioPermssn(A0)              ; fsRdPerm
        BNE.S     FILEOPEN_CONT_2_NO
        BCLR.B    #8,D3                         ; read-only clears write permission
        BRA.S     FILEOPEN_CONT_2_CONT_8
FILEOPEN_CONT_2_NO:
        MOVEQ     #-54,D0                       ; permErr
        BCHG.B    #8,D3                         ; a lock becomes no write permission. Branch if it was locked
        BNE.S     FILEOPEN_CONT_2_CONT
        BSR.W     HFSE_NEXT_CONT
        BNE.S     FILEOPEN_CONT_2_CONT_8
FILEOPEN_CONT_2_CONT_6:
        MOVE.W    fcbFlags(A1,D1.W),D0          ; flags of an open fork
        EOR.W     D3,D0
        ANDI.W    #$0300,D0                     ; write and resource bits
        BNE.S     FILEOPEN_CONT_2_CONT_7
        MOVE.W    D1,ioRefNum(A0)
        MOVEQ     #-49,D0                       ; opWrErr
        BRA.S     FILEOPEN_CONT_2_CONT_2
FILEOPEN_CONT_2_CONT_7:
        BSR.W     HFSE_ERR_9
        BEQ.S     FILEOPEN_CONT_2_CONT_6
FILEOPEN_CONT_2_CONT_8:
        MOVE.L    D2,(A3)+                      ; fcbFlNm
        MOVE.W    D3,(A3)+                      ; fcbFlags
        MOVE.W    D4,(A3)+                      ; fcbSBlk
        MOVE.L    D5,(A3)+                      ; fcbEOF
        MOVE.L    D6,(A3)+                      ; fcbPLen
        CLR.L     (A3)+                         ; fcbCrPs = 0
        MOVE.L    A2,(A3)+                      ; fcbVPtr
        MOVE.L    A4,(A3)+                      ; fcbBfAdr
        MOVE.W    D7,(A3)                       ; fcbFlPos, the directory block
        MOVEQ     #0,D0
        BRA.S     CREATE_ERR_2
;---------------------------------------------------------------------------------------------------
; Create                                                                                    $003FBC
;
; The trap _Create. FndFilName must return fnfErr. An empty file name is
; bdNamErr, and a locked volume is refused. CREATE_CONT_8 finds an even gap.
; The new entry is cleared, marked in use, and given the version byte, the next
; file number, and the time as both dates. The name is copied, vcbNmFls grows
; by one, and the volume is marked dirty.
;
; In:    A0.L  the parameter block. The name, and ioFileType as the version
; Out:   D0.W  the result
; Uses:  D0-D6, A1, A2, A4, A5
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) creates an HFS file. It is not this routine
;---------------------------------------------------------------------------------------------------
Create:
        BSR.W     FSQUEUE_SETUP
        BSR.W     FndFilName
        BNE.S     CREATE_ERR
        MOVEQ     #-48,D0                       ; dupFNErr
CREATE_ERR:
        CMPI.W    #$FFD5,D0                     ; fnfErr: the name is free
        BEQ.S     CREATE_NO_7
CREATE_ERR_2:
        BRA.W     FSQUEUE_DONE
CREATE_NO_7:
        MOVEQ     #-37,D0                       ; bdNamErr: the file name is empty
        TST.W     D2
        BEQ.S     CREATE_ERR_2
        BSR.W     SETVOLINFO_HFS_CONT_3
        BNE.S     CREATE_ERR_2
        BSR.S     CREATE_CONT_8
        BNE.S     CREATE_ERR_2
        MOVE.W    D5,D0
        MOVEA.L   A5,A1
CREATE_CONT_6:
        CLR.W     (A1)+
        SUBQ.W    #2,D0
        BHI.S     CREATE_CONT_6
        BSET.B    #7,(A5)                       ; flFlags bit 7: the entry is in use
        MOVE.B    ioFileType(A0),flTyp(A5)      ; version byte
        MOVE.L    vcbNxtFNum(A2),flFlNum(A5)
        ADDQ.L    #1,vcbNxtFNum(A2)             ; the next file number
        LEA       flCrDat(A5),A5
        MOVE.L    Time,(A5)                     ; creation date
        MOVE.L    (A5)+,(A5)+                   ; the same time as the modification date
        MOVE.B    D2,(A5)+
        BEQ.S     CREATE_EMPTY
CREATE_LOOP:
        MOVE.B    (A4)+,(A5)+
        SUBQ.B    #1,D2
        BHI.S     CREATE_LOOP
CREATE_EMPTY:
        ST.B      vcbFlags(A2)                  ; the volume is dirty
        ADDQ.W    #1,vcbNmFls(A2)               ; one more file
        MOVEQ     #0,D0
        BRA.S     CREATE_ERR_2
;---------------------------------------------------------------------------------------------------
; CREATE_CONT_8                                                                             $004020
;
; Find a free directory slot for this name. The return address is popped into
; A3 and jumped to at the end, so a disk completion can come back into the
; search. D5 is 52 plus the name length, made even: the fixed fields, the
; length byte, and a pad. A zero flFlags ends the entries in the block.
; CREATE_NEXT returns C set while another entry could still fit. A slot that
; would pass byte 512 reads the next directory block.
;
; In:    D2.W  the name length. A2.L  the volume. (SP).L  where to continue
; Out:   D0.W  0 and A5.L the slot, or an error. Continues through A3
; Uses:  D0, D4-D6, A5
;---------------------------------------------------------------------------------------------------
CREATE_CONT_8:
        MOVEA.L   (SP)+,A3                      ; return address, so a completion can re-enter
        MOVEQ     #52,D5                        ; fixed fields plus the length byte, before the pad
        ADD.W     D2,D5
        BCLR.B    #0,D5                         ; even
        BSR.W     FILEFILETFSETCATINFO_HFS_CONT_2_CONT
        BRA.S     CREATE_CONT_9
CREATE_NO_8:
        BSR.W     FILEWRITE_NEXT
CREATE_CONT_9:
        BNE.S     CREATE_ERR_5
        MOVEQ     #0,D0
CREATE_CONT_10:
        TST.B     flFlags(A5,D0.W)              ; 0 ends the entries in this block
        BEQ.S     CREATE_FOUND
        BSR.S     CREATE_NEXT
        BCS.S     CREATE_CONT_10
CREATE_FOUND:
        MOVE.W    D0,D4
        ADD.W     D5,D4
        CMPI.W    #$0200,D4                     ; past the end of the 512-byte block
        BCC.S     CREATE_NO_8
        BSET.B    #7,-2(A5)                     ; the directory block is dirty
        LEA       flFlags(A5,D0.W),A5
        CLR.L     vcbDirIndex(A2)               ; vcbDirIndex and vcbDirBlk
        MOVEQ     #0,D0
CREATE_ERR_5:
        JMP       (A3)
;---------------------------------------------------------------------------------------------------
; CREATE_NEXT                                                                               $00405E
;
; Step from one directory entry to the next. The name length at flNam is added,
; then 52, and bit 0 is cleared so the next entry stays even. C is set when the
; result is still below 460, leaving room for a minimum entry in the block.
;
; In:    D0.W  the offset of this entry. A5.L  the block
; Out:   D0.W  the next offset. C set when another entry could fit
; Uses:  D6
;---------------------------------------------------------------------------------------------------
CREATE_NEXT:
        MOVEQ     #0,D6
        MOVE.B    flNam(A5,D0.W),D6             ; name length
        ADD.W     D6,D0
        ADDI.W    #$0034,D0                     ; 52 bytes of fixed fields plus the name
        BCLR.B    #0,D0                         ; even
        CMPI.W    #$01CC,D0                     ; 460 leaves room for a minimum entry. C set means it fits
        RTS
;---------------------------------------------------------------------------------------------------
; CREATE_OK_5                                                                               $004074
;
; fBsyErr when this file number is already open on the volume. ioRefNum is
; that slot. Delete refuses in that case. GetFileInfo uses the same test and
; then returns 0 either way.
;
; In:    A5.L  the directory entry. A2.L  the volume. A0.L  the parameter block
; Out:   D0.W  0, or fBsyErr. A1 is preserved
; Uses:  D0-D2, A1
;---------------------------------------------------------------------------------------------------
CREATE_OK_5:
        MOVE.L    A1,-(SP)
        MOVE.L    flFlNum(A5),D2
        BSR.W     HFSE_NEXT_CONT
        BEQ.S     CREATE_FOUND_3
        MOVEQ     #0,D0
CREATE_CONT_17:
        MOVEA.L   (SP)+,A1
        RTS
CREATE_FOUND_3:
        MOVE.W    D1,ioRefNum(A0)
        MOVEQ     #-47,D0                       ; fBsyErr
        BRA.S     CREATE_CONT_17
;---------------------------------------------------------------------------------------------------
; Delete                                                                                    $00408E
;
; The trap _Delete. Bit 0 of flFlags set is fLckdErr, and an open file is
; fBsyErr. Both fork chains are freed. HFSCATMOVE_CONT_3 slides the rest of
; the block down over this entry and zeros the tail. vcbNmFls decreases by
; one, and the volume is marked dirty.
;
; In:    A0.L  the parameter block
; Out:   D0.W  the result
; Uses:  D0-D3, A0, A1, A5
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) deletes an HFS file. It is not this routine
;---------------------------------------------------------------------------------------------------
Delete:
        BSR.W     FSQUEUE_SETUP
        BSR.W     FILEFILETFSETCATINFO_HFS_CONT_2
        MOVEQ     #-45,D0                       ; fLckdErr
        BTST.B    #0,(A5)                       ; flFlags bit 0: locked
        BNE.S     HFSCATMOVE_OK_5
        BSR.S     CREATE_OK_5
        BNE.S     HFSCATMOVE_OK_5
        SUBQ.W    #1,vcbNmFls(A2)               ; one fewer file
        ST.B      vcbFlags(A2)                  ; the volume is dirty
        MOVE.W    flStBlk(A5),D3                ; data fork start
        BSR.W     LG2PHYS_CONT_10
        MOVE.W    flRStBlk(A5),D3               ; resource fork start
        BSR.W     LG2PHYS_CONT_10
        BSR.S     HFSCATMOVE_CONT_3
        MOVEQ     #0,D0
HFSCATMOVE_OK_5:
        BRA.W     FSQUEUE_DONE
HFSCATMOVE_CONT_2:
        MOVEQ     #0,D0
        MOVE.B    flNam(A5),D0                  ; name length
        ADDI.W    #$0034,D0                     ; 52 bytes of fixed fields plus the name
        BCLR.B    #0,D0
        RTS
;---------------------------------------------------------------------------------------------------
; HFSCATMOVE_CONT_3                                                                         $0040D2
;
; Remove the entry at A5 from this directory block. The block is marked dirty,
; and vcbDirIndex and vcbDirBlk are cleared. HFSCATMOVE_CONT_2 returns the
; entry's even size. The following words are slid down to A5, and the bytes
; after the last word copied are zeroed through the end of the 512-byte block.
;
; In:    A5.L  the entry. A1.L  the block buffer. A2.L  the volume
; Out:   the block is packed. D0, A0, A1, and A5 are restored
; Uses:  D0, A0, A5
;---------------------------------------------------------------------------------------------------
HFSCATMOVE_CONT_3:
        MOVEM.L   D0/A0-A1/A5,-(SP)
        BSET.B    #7,-2(A1)                     ; the directory block is dirty
        CLR.L     vcbDirIndex(A2)               ; vcbDirIndex and vcbDirBlk
        MOVEA.L   A5,A0
        BSR.S     HFSCATMOVE_CONT_2
        ADDA.L    D0,A5
        ADDA.W    #$0200,A1                     ; the end of the 512-byte block
HFSCATMOVE_CONT_4:
        CMPA.L    A1,A5
        BCC.S     HFSCATMOVE_DONE
        MOVE.W    (A5)+,(A0)+
        BRA.S     HFSCATMOVE_CONT_4
HFSCATMOVE_DONE:
        CLR.W     (A0)+
        CMPA.L    A1,A0
        BCS.S     HFSCATMOVE_DONE
        MOVEM.L   (SP)+,D0/A0-A1/A5
        RTS
;---------------------------------------------------------------------------------------------------
; RENAME_FINDSLOT                                                                           $0040FE
;
; Find a directory slot while a read may complete in between. ($03A2).W is
; set to 1 before CREATE_CONT_8 pops its return address. The search stores
; its result in that word and the slot in FSIOErr. Until the word is no
; longer positive, RENAME_FINDSLOT_RETRY spins. An asynchronous read returns
; to that spin, and the completion comes back into the search.
;
; In:    D2.W  the name length. A2.L  the volume
; Out:   D0.W  the search result. A5.L  the slot when one was stored
; Uses:  A3
;---------------------------------------------------------------------------------------------------
RENAME_FINDSLOT:
        BSR.S     RENAME_FINDSLOT_SEARCH
RENAME_FINDSLOT_RETRY:
        MOVE.W    ($03A2).W,D0                  ; 1 until the search stores a result
        MOVEA.L   FSIOErr,A5                    ; FSIOErr holds the slot
        MOVEA.L   A5,A3
        BGT.S     RENAME_FINDSLOT_RETRY
        RTS
RENAME_FINDSLOT_SEARCH:
        MOVE.W    #1,($03A2).W                  ; set before the search pops its return
        BSR.W     CREATE_CONT_8
        MOVE.W    D0,($03A2).W
        MOVE.L    A5,FSIOErr
        RTS
;---------------------------------------------------------------------------------------------------
; Rename                                                                                    $004122
;
; The trap _Rename. ioNewName is parsed first. A file part on a different
; volume is bdNamErr. FSTemp8 holds the new name while the current name is
; parsed. The same name, apart from case, skips the duplicate check. Any
; other name already in the directory is dupFNErr.
;
; The old entry is copied onto the stack and removed. RENAME_FINDSLOT looks
; for a slot of the new length. Twenty-five words are written back and the
; new name is copied. Open file control blocks of this file number are given
; the directory block now in the volume buffer. When the new entry runs past
; the end of the block, the saved entry is written back. fsRnErr means that
; write-back failed. dirFulErr means the old entry is back and the new name
; still needs a larger slot.
;
; A new name with no file part renames the volume selected by ioFileName.
; The characters of ioNewName except the last, the colon, are stored in
; vcbVN, at most 27 of them. vcbDrvNum of 0 leaves the name unchanged.
; A rename that stores the name marks the volume dirty.
;
; In:    A0.L  the parameter block. ioNewName and ioFileName
; Out:   D0.W  the result
; Uses:  D0-D3, D7, A1-A5
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) renames an HFS file. It is not this routine
;---------------------------------------------------------------------------------------------------
Rename:
        BSR.W     FSQUEUE_SETUP
        MOVE.L    ioNewName(A0),D2
        BSR.W     DTRMV1_CONT_7
        BNE.W     RENAME_ERR_5
        TST.W     D2
        BEQ.W     RENAME_NO_3
        MOVEA.L   A2,A1
        MOVE.W    D3,D7
        MOVEM.L   D2/A4,FSTemp8                 ; new-name length and pointer
        BSR.W     DTRMV1_NO_4
        BNE.S     RENAME_EXIT
        CMPA.L    A1,A2
        BEQ.S     RENAME_SAMEVOL
        TST.W     D7
        BEQ.S     RENAME_SAMEVOL
RENAME_BADNAME:
        MOVEQ     #-37,D0                       ; bdNamErr: the new file is on another volume
RENAME_EXIT:
        BRA.W     FSQUEUE_DONE
RENAME_SAMEVOL:
        BSR.W     SETVOLINFO_HFS_CONT_3
        BNE.S     RENAME_EXIT
        MOVE.L    A0,-(SP)
        MOVE.W    D2,D0
        MOVEA.L   A4,A0
        MOVEM.L   FSTemp8,D2/A4
        SWAP      D0
        MOVE.W    D2,D0
        MOVEA.L   A4,A1
        _CmpString
        MOVEA.L   (SP)+,A0
        BEQ.S     RENAME_MOVE
        BSR.W     FNDFILNAME_OK
        BNE.S     RENAME_CHKERR
        MOVEQ     #-48,D0                       ; dupFNErr
RENAME_CHKERR:
        CMPI.W    #$FFD5,D0                     ; fnfErr: the new name is free
        BNE.S     RENAME_EXIT
RENAME_MOVE:
        BSR.W     FndFilName
        BNE.S     RENAME_EXIT
        MOVEA.L   SP,A4
        MOVEA.L   A5,A3
        BSR.W     HFSCATMOVE_CONT_2
RENAME_PUSH_LOOP:
        MOVE.W    -2(A3,D0.W),-(SP)
        SUBQ.W    #2,D0
        BGT.S     RENAME_PUSH_LOOP
        BSR.W     HFSCATMOVE_CONT_3
        MOVE.L    FSTemp8,D2
        BSR.W     RENAME_FINDSLOT
        BNE.S     HFSCATMOVE_ERR_5
        MOVEQ     #24,D0                        ; 25 words of the saved entry
HFSCATMOVE_LOOP_2:
        MOVE.W    (SP)+,(A5)+
        DBF       D0,HFSCATMOVE_LOOP_2
        MOVEA.L   A4,SP
        MOVEM.L   FSTemp8,D2/A4
        MOVE.B    D2,(A5)+
HFSCATMOVE_OK_6:
        MOVE.B    (A4)+,(A5)+
        SUBQ.W    #1,D2
        BGT.S     HFSCATMOVE_OK_6
        BSR.S     HFSCATMOVE_CONT_6
HFSCATMOVE_OK_6_CONT:
        MOVEQ     #0,D0
HFSCATMOVE_ERR_4:
        BRA.S     RENAME_EXIT
HFSCATMOVE_ERR_5:
        MOVE.B    flNam(SP),D2                  ; name length of the saved entry
        BSR.W     RENAME_FINDSLOT
        BEQ.S     HFSCATMOVE_NO_5
        MOVEA.L   A4,SP
        MOVEQ     #-59,D0                       ; fsRnErr: restoring the old entry failed
        BRA.S     HFSCATMOVE_ERR_4
HFSCATMOVE_NO_5:
        MOVE.W    (SP)+,(A5)+
        CMPA.L    SP,A4
        BNE.S     HFSCATMOVE_NO_5
        BSR.S     HFSCATMOVE_CONT_6
        MOVEQ     #-33,D0                       ; dirFulErr: the old entry is back, and the new name needs a larger slot
        BRA.S     HFSCATMOVE_ERR_4
HFSCATMOVE_CONT_6:
        MOVE.L    flFlNum(A3),D2
        BSR.W     SRCHNODE_GT_CONT_CONT
        BSR.W     HFSE_NEXT_CONT
        BNE.S     HFSCATMOVE_ERR_6
HFSCATMOVE_OK_7:
        MOVE.W    D0,fcbFlPos(A1,D1.W)          ; directory block now in the volume buffer
        BSR.W     HFSE_ERR_9
        BEQ.S     HFSCATMOVE_OK_7
HFSCATMOVE_ERR_6:
        RTS
RENAME_ERR_5:
        CMPI.W    #$FFDD,D0                     ; nsvErr
        BNE.S     HFSCATMOVE_ERR_4
        TST.W     D2
        BNE.W     RENAME_BADNAME
RENAME_NO_3:
        TST.W     D3
        BEQ.S     HFSCATMOVE_ERR_4
        BSR.W     DTRMV1_NO_4
        BNE.S     HFSCATMOVE_ERR_4
        BSR.W     SETVOLINFO_HFS_CONT_3
        BNE.S     HFSCATMOVE_ERR_4
        TST.W     vcbDrvNum(A2)
        BEQ.S     HFSCATMOVE_ERR_4
        ST.B      vcbFlags(A2)                  ; the volume is dirty
        LEA       vcbVN(A2),A2
        MOVEA.L   ioNewName(A0),A1
        MOVE.B    (A1)+,D0
        SUBQ.B    #1,D0                         ; drop the trailing colon
        CMPI.B    #$1B,D0                       ; 27 characters
        BLS.S     HFSCATMOVE_NO_5_ERR_CONT
        MOVEQ     #27,D0                        ; vcbVN holds 27 characters
HFSCATMOVE_NO_5_ERR_CONT:
        MOVE.B    D0,(A2)+
HFSCATMOVE_NO_5_ERR_CONT_2:
        MOVE.B    (A1)+,(A2)+
        SUBQ.B    #1,D0
        BHI.S     HFSCATMOVE_NO_5_ERR_CONT_2
        BRA.S     HFSCATMOVE_OK_6_CONT
;---------------------------------------------------------------------------------------------------
; SetFilType                                                                                $00423E
;
; The trap _SetFilType. The byte at $1C is the new version. It is copied
; into ioFileType and the name is searched. A hit is dupFNErr. fnfErr means
; that version is free: ioFileType is restored, the entry is found again,
; and flTyp receives the new version.
;
; In:    A0.L  the parameter block. $1C is the new version, a byte
; Out:   D0.W  the result
; Uses:  D0, D1, A1, A5
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) is HFS, a different file system, and is not this routine
;---------------------------------------------------------------------------------------------------
SetFilType:
        BSR.W     FSQUEUE_SETUP
        MOVE.B    ioFileType(A0),D1             ; the version now on the file
        MOVE.B    $1C(A0),ioFileType(A0)        ; the new version, a byte
        BSR.W     FndFilName
        BNE.S     SETFILTYPE_NO
        MOVEQ     #-48,D0                       ; dupFNErr
SETFILTYPE_NO:
        MOVE.B    D1,ioFileType(A0)             ; restore the version byte
        CMPI.W    #$FFD5,D0                     ; fnfErr: that version and name are free
        BNE.S     RSTFILLOCK_ERR
        BSR.S     FILEFILETFSETCATINFO_HFS_CONT_2
        MOVE.B    $1C(A0),flTyp(A5)             ; store the new version
        BRA.W     RSTFILLOCK_CONT_3
;---------------------------------------------------------------------------------------------------
; SetFilLock                                                                                $00426A
;
; The trap _SetFilLock. FLckUnlck is set. RstFilLock clears it and joins
; RSTFILLOCK_CONT. Bit 0 of flFlags is set or cleared. The directory block
; is marked dirty when the bit changes.
;
; In:    A0.L  the parameter block
; Out:   D0.W  the result
; Uses:  D0, A1, A5
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) locks an HFS file. It is not this routine
;---------------------------------------------------------------------------------------------------
SetFilLock:
        BSR.W     FSQUEUE_SETUP
        ST.B      FLckUnlck                     ; set the lock
        BRA.S     RSTFILLOCK_CONT
;---------------------------------------------------------------------------------------------------
; RstFilLock                                                                                $004274
;
; The trap _RstFilLock. FLckUnlck is cleared and SetFilLock's path clears
; bit 0 of flFlags.
;
; In:    A0.L  the parameter block
; Out:   D0.W  the result
; Uses:  D0, A1, A5
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) unlocks an HFS file. It is not this routine
;---------------------------------------------------------------------------------------------------
RstFilLock:
        BSR.W     FSQUEUE_SETUP
        CLR.B     FLckUnlck                     ; clear the lock
RSTFILLOCK_CONT:
        BSR.S     FILEFILETFSETCATINFO_HFS_CONT_2
        TST.B     FLckUnlck
        BEQ.S     RSTFILLOCK_CONT_2
        BSET.B    #0,(A5)                       ; flFlags bit 0
        BNE.S     RSTFILLOCK_OK
        BRA.S     RSTFILLOCK_CONT_3
RSTFILLOCK_CONT_2:
        BCLR.B    #0,(A5)                       ; flFlags bit 0
        BEQ.S     RSTFILLOCK_OK
RSTFILLOCK_CONT_3:
        BSET.B    #7,-2(A1)                     ; the directory block is dirty
RSTFILLOCK_OK:
        MOVEQ     #0,D0
RSTFILLOCK_ERR:
        BRA.W     FSQUEUE_DONE
;---------------------------------------------------------------------------------------------------
; SetFileInfo                                                                               $00429E
;
; The trap _SetFileInfo. Sixteen bytes at ioFlUsrWds are copied into
; flUsrWds, and the directory block is marked dirty.
;
; In:    A0.L  the parameter block. ioFlUsrWds holds the Finder bytes
; Out:   D0.W  the result
; Uses:  D1-D4, A5
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) writes HFS file information. It is not this routine
;---------------------------------------------------------------------------------------------------
SetFileInfo:
        BSR.W     FSQUEUE_SETUP
        BSR.S     FILEFILETFSETCATINFO_HFS_CONT_2
        MOVEM.L   ioFlUsrWds(A0),D1-D4          ; 16 Finder bytes
        MOVEM.L   D1-D4,flUsrWds(A5)
        BRA.S     RSTFILLOCK_CONT_3
;---------------------------------------------------------------------------------------------------
; FILEFILETFSETCATINFO_HFS_CONT_2                                                           $0042B2
;
; Find the file and continue at the address this routine pops. That address
; is kept in FSIOErr so a disk completion can enter it. An error branches
; to FSQUEUE_DONE and leaves the address in FSIOErr.
;
; In:    A0.L  the parameter block. (SP).L  where to continue
; Out:   A5.L  the entry. A2.L  the volume. D0.W  0, through A3
; Uses:  A3
;---------------------------------------------------------------------------------------------------
FILEFILETFSETCATINFO_HFS_CONT_2:
        MOVE.L    (SP)+,FSIOErr                 ; return address, so a completion can re-enter
        BSR.S     FndFilName
        BNE.S     RSTFILLOCK_ERR
        BSR.W     SETVOLINFO_HFS_CONT_3
        BNE.S     RSTFILLOCK_ERR
        MOVEA.L   FSIOErr,A3
        JMP       (A3)
;---------------------------------------------------------------------------------------------------
; FILEFILETFSETCATINFO_HFS_CONT_2_CONT                                                      $0042C6
;
; Set the directory cursors. FSCallAsync receives vcbDirSt, the next block
; to read. MaxDB receives vcbDirSt plus vcbBlLn, the first block past the
; directory. CurDB receives the block already in the volume buffer when
; that block is inside the directory, and 0 otherwise. A CurDB of 0 falls
; into FILEWRITE_NEXT. A block already in range returns with D0 = 0.
;
; In:    A2.L  the volume. A5.L  the volume buffer
; Out:   D0.W  0 when the buffer already holds a directory block
; Uses:  D0, D3, D4
;---------------------------------------------------------------------------------------------------
FILEFILETFSETCATINFO_HFS_CONT_2_CONT:
        MOVE.W    vcbBlLn(A2),D4
        MOVE.W    vcbDirSt(A2),D3
        ADD.W     D3,D4
        BSR.S     SRCHNODE_GT_CONT_CONT
        CMP.W     D3,D0
        BCS.S     FILEFILETFSETCATINFO_HFS_CONT_2_CONT_2
        CMP.W     D4,D0
        BCS.S     FILEFILETFSETCATINFO_HFS_CONT_2_CONT_3
FILEFILETFSETCATINFO_HFS_CONT_2_CONT_2:
        MOVEQ     #0,D0
FILEFILETFSETCATINFO_HFS_CONT_2_CONT_3:
        MOVE.W    D3,FSCallAsync                ; next directory block
        MOVE.W    D4,MaxDB                      ; first block past the directory
        MOVE.W    D0,CurDB                      ; block already in the volume buffer, or 0
        BEQ.S     FILEWRITE_NEXT
        MOVEQ     #0,D0
        RTS
;---------------------------------------------------------------------------------------------------
; FILEWRITE_NEXT                                                                            $0042EE
;
; Read the next directory block. FSCallAsync advances. Once the block in
; D3, captured before that advance, has reached MaxDB, the result is
; dirFulErr. CurDB is skipped because that block is
; already in the buffer. Any other block is read by HFSE_READ_VBM_BLOCK,
; which returns through the address it pops.
;
; In:    the three cursors. (SP).L  where to continue after the read
; Out:   D0.W  0, or dirFulErr. A5.L  the buffer when a block was read
; Uses:  D3, A6
;---------------------------------------------------------------------------------------------------
FILEWRITE_NEXT:
        MOVE.W    FSCallAsync,D3
        ADDQ.W    #1,FSCallAsync                ; the following read uses the next block
        CMP.W     MaxDB,D3
        BCC.S     SRCHNODE_GT_CONT              ; this block is past the directory
        CMP.W     CurDB,D3
        BEQ.S     FILEWRITE_NEXT                ; CurDB is already in the buffer
        BRA.W     HFSE_READ_VBM_BLOCK
SRCHNODE_GT_CONT:
        MOVEQ     #-33,D0                       ; dirFulErr
        RTS
SRCHNODE_GT_CONT_CONT:
        MOVEA.L   vcbBufAdr(A2),A5
SRCHNODE_GT_CONT_CONT_2:
        MOVE.W    -2(A5),D0
        ANDI.W    #$7FFF,D0
        RTS
;---------------------------------------------------------------------------------------------------
; FndFilName                                                                                $004318
;
; Find the directory entry for the parameter block's file name. On success
; the return address is popped and jumped to, with A5 the entry and A1 the
; block buffer. On failure it returns with D0 nonzero.
;
; FNDFILNAME_CONT_4 returns extFSErr when vcbFSID is not 0, and volOffLinErr
; when vcbDrvNum is 0. A mounted MFS volume returns 0. The scan compares
; flTyp with ioFileType and the Pascal name at flNam. The end of the
; directory is fnfErr.
;
; In:    A0.L  the parameter block. (SP).L  where to continue on success
; Out:   success jumps with A5.L the entry, A1.L the buffer, D0.W  0
;        failure returns D0.W  the error
; Uses:  D0-D7, A1-A5
;---------------------------------------------------------------------------------------------------
FndFilName:
        BSR.W     DTRMV1_NO_4
        BEQ.S     FNDFILNAME_OK
FNDFILNAME_CONT:
        RTS
FNDFILNAME_OK:
        BSR.S     FNDFILNAME_CONT_4
        BNE.S     FNDFILNAME_CONT
        MOVEA.L   (SP)+,A3
        MOVE.W    vcbNmFls(A2),D7
        BEQ.S     GETFILEINFO_OK_8
        BSR.S     FILEFILETFSETCATINFO_HFS_CONT_2_CONT
GETFILEINFO_CONT_8:
        BEQ.S     GETFILEINFO_OK_9
        CMPI.W    #$FFDF,D0                     ; dirFulErr: the directory is exhausted
        BNE.S     GETFILEINFO_ERR_7
GETFILEINFO_OK_8:
        MOVEQ     #-43,D0                       ; fnfErr
        BRA.S     GETFILEINFO_ERR_7
GETFILEINFO_OK_9:
        MOVEQ     #0,D0
        MOVEA.L   A4,A1
GETFILEINFO_CONT_9:
        MOVE.W    D0,D4
        TST.B     flFlags(A5,D4.W)              ; 0 ends this block
        BEQ.S     GETFILEINFO_NO_9
        MOVE.B    flTyp(A5,D4.W),D6             ; version byte
        CMP.B     ioFileType(A0),D6
        BNE.S     GETFILEINFO_SKIP_3
        MOVE.L    A0,-(SP)
        LEA       flNam(A5,D4.W),A0
        MOVEQ     #0,D0
        MOVE.B    (A0)+,D0
        SWAP      D0
        MOVE.W    D2,D0
        _CmpString
        MOVEA.L   (SP)+,A0
        BEQ.S     GETFILEINFO_FOUND_3
GETFILEINFO_SKIP_3:
        SUBQ.W    #1,D7
        BEQ.S     GETFILEINFO_OK_8
        MOVE.W    D4,D0
        BSR.W     CREATE_NEXT
        BCS.S     GETFILEINFO_CONT_9
GETFILEINFO_NO_9:
        BSR.W     FILEWRITE_NEXT
        BRA.S     GETFILEINFO_CONT_8
GETFILEINFO_FOUND_3:
        MOVEA.L   A5,A1
        LEA       flFlags(A5,D4.W),A5
GETFILEINFO_ERR_7:
        JMP       (A3)
FNDFILNAME_CONT_4:
        BSR.W     HFSE_NO_9_CONT_3
        BNE.S     FNDFILNAME_ERR_3
        TST.W     vcbDrvNum(A2)                 ; 0: the volume is off line
        BNE.S     FNDFILNAME_ERR_3
        MOVEQ     #-53,D0                       ; volOffLinErr
FNDFILNAME_ERR_3:
        TST.W     D0
        RTS
;---------------------------------------------------------------------------------------------------
; GetFileInfo                                                                               $004390
;
; The trap _GetFileInfo. ioFDirIndex 0 searches by name. Any other value
; is a file index, from 1 through vcbNmFls. vcbDirIndex is the index of
; the first file in the cached block, and vcbDirBlk is that block. A
; cached index of 0 means the cache is empty.
;
; The name is copied when ioFileName is not nil, the length byte included.
; Twenty-five words, from flFlags through the byte before the name, are
; copied to ioFlAttrib. CREATE_OK_5 checks for an open fork. No open fork
; clears bit 7 of ioFlAttrib. An open fork leaves that bit set, and
; FILECLOSE_CONT_6 writes that fork's start and lengths from the file
; control block. Either way the result is 0.
;
; In:    A0.L  the parameter block. ioFDirIndex, the name, and ioFileType
; Out:   D0.W  the result. The entry image begins at ioFlAttrib
; Uses:  D0-D7, A1-A5
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) reads HFS file information. It is not this routine
;---------------------------------------------------------------------------------------------------
GetFileInfo:
        BSR.W     FSQUEUE_SETUP
        MOVE.W    ioFDirIndex(A0),D1            ; 0 searches by name. Any other value is an index
        BNE.S     GETFILEINFO_CONT_2
        BSR.W     FndFilName
        BNE.S     GETFILEINFO_ERR_2
        BRA.S     GETFILEINFO_CONT_11_CONT_NO
GETFILEINFO_CONT_2:
        BSR.W     DTRMV1
        BNE.S     GETFILEINFO_ERR_2
        BSR.S     FNDFILNAME_CONT_4
        BNE.S     GETFILEINFO_ERR_2
        CMP.W     vcbNmFls(A2),D1               ; an index above the file count
        BHI.S     GETFILEINFO_ERR_8
        MOVE.W    vcbBlLn(A2),D5
        MOVE.W    vcbDirSt(A2),D3
        ADD.W     D3,D5
        MOVE.W    vcbDirIndex(A2),D7            ; index of the first file in the cached block. 0 means none
        BEQ.S     GETFILEINFO_OK_11
        CMP.W     D7,D1
        BCS.S     GETFILEINFO_OK_11
        MOVE.W    vcbDirBlk(A2),D3
        BRA.S     GETFILEINFO_CONT_10
GETFILEINFO_OK_11:
        MOVEQ     #1,D7
GETFILEINFO_CONT_10:
        CMP.W     D5,D3
        BCC.S     GETFILEINFO_ERR_8
        MOVE.W    D3,vcbDirBlk(A2)
        MOVE.W    D7,vcbDirIndex(A2)
        BSR.W     HFSE_READ_VBM_BLOCK
        BNE.S     GETFILEINFO_ERR_8
        MOVEQ     #0,D0
GETFILEINFO_CONT_11:
        MOVEQ     #0,D6
        TST.B     flFlags(A5,D0.W)
        BEQ.S     GETFILEINFO_OK_12
        CMP.W     D7,D1
        BEQ.S     GETFILEINFO_OK_13
        ADDQ.W    #1,D7
        BSR.W     CREATE_NEXT
        BCS.S     GETFILEINFO_CONT_11
GETFILEINFO_OK_12:
        ADDQ.W    #1,D3
        BRA.S     GETFILEINFO_CONT_10
GETFILEINFO_ERR_8:
        MOVEQ     #-43,D0                       ; fnfErr
GETFILEINFO_ERR_2:
        BRA.W     FSQUEUE_DONE
GETFILEINFO_OK_13:
        LEA       flFlags(A5,D0.W),A5
        LEA       flNam(A5),A3
        MOVE.L    ioFileName(A0),D0
        BEQ.S     GETFILEINFO_CONT_11_CONT_NO
        MOVEA.L   D0,A4
        MOVE.B    (A3),D0
GETFILEINFO_CONT_12:
        MOVE.B    (A3)+,(A4)+
        SUBQ.B    #1,D0
        BCC.S     GETFILEINFO_CONT_12
GETFILEINFO_CONT_11_CONT_NO:
        LEA       ioFlAttrib(A0),A4
        MOVEQ     #24,D0                        ; 25 words, flags through the byte before the name
        LEA       (A5),A3                       ; flFlags
GETFILEINFO_LOOP_6:
        MOVE.W    (A3)+,(A4)+
        DBF       D0,GETFILEINFO_LOOP_6
        BSR.W     CREATE_OK_5
        BNE.S     GETFILEINFO_ERR_3
        BCLR.B    #7,ioFlAttrib(A0)             ; the file is closed: clear the in-use bit
GETFILEINFO_FOUND_2:
        MOVEQ     #0,D0
        BRA.S     GETFILEINFO_ERR_2
GETFILEINFO_ERR_3:
        LEA       ioFlStBlk(A0),A3              ; data-fork start in the returned info
        MOVEA.L   FCBSPtr,A1
        BSR.W     FILECLOSE_CONT_6
        BSR.W     HFSE_ERR_9
        BEQ.S     GETFILEINFO_ERR_3
        BRA.S     GETFILEINFO_FOUND_2
;---------------------------------------------------------------------------------------------------
; SEEK                                                                                      $00444A
;
; Position the mark. ioReqCount below 0 is paramErr, and ioActCount is
; cleared. The low byte of ioPosMode is rotated twice: C becomes bit 1
; and N becomes bit 0. Bit 1 clear is fsAtMark, which keeps the mark, or
; fsFromStart, which takes the offset. Bit 1 set is fsFromLEOF, or
; fsFromMark when bit 0 is also set. A negative position is posErr. Past
; the logical EOF, the position is clamped to that EOF. D2 is the
; position minus the EOF, from before the clamp.
;
; In:    A0.L  the parameter block. A1.L and D1.W  the file control block
; Out:   D0.W  0, paramErr, or posErr. D5.L  the position. D7.L  the count
;        D2.L  the position minus the logical EOF, before a clamp
; Uses:  D0, D2, D4, D5
;---------------------------------------------------------------------------------------------------
SEEK:
        CLR.L     ioActCount(A0)                ; no bytes transferred
        MOVEQ     #-50,D0                       ; paramErr
        MOVE.L    ioReqCount(A0),D7             ; a negative count is paramErr
        BMI.S     SEEK_EXIT
        MOVE.L    ioPosOffset(A0),D2
        MOVE.L    fcbCrPs(A1,D1.W),D5           ; the mark
        MOVE.L    fcbEOF(A1,D1.W),D4            ; logical EOF
        MOVE.B    $2D(A0),D0                    ; low byte of ioPosMode
        ROXR.B    #2,D0                         ; C is bit 1, N is bit 0
        BCC.S     SEEK_MODE_AT_OR_START         ; bit 1 clear: fsAtMark or fsFromStart
        BMI.S     SEEK_ADD_OFFSET               ; bit 0 set: fsFromMark. D5 is already the mark
        MOVE.L    D4,D5                         ; fsFromLEOF
SEEK_ADD_OFFSET:
        ADD.L     D2,D5
        BRA.S     SEEK_CHECK
SEEK_MODE_AT_OR_START:
        BPL.S     SEEK_CHECK                    ; bit 0 clear: fsAtMark, keep the mark
        MOVE.L    D2,D5                         ; fsFromStart
SEEK_CHECK:
        BPL.S     SEEK_CHECK_EOF
        MOVEQ     #-40,D0                       ; posErr
        BRA.S     SEEK_EXIT
SEEK_CHECK_EOF:
        MOVE.L    D5,D2
        SUB.L     D4,D2
        BLE.S     SEEK_OK                       ; at or before the logical EOF
        MOVE.L    D4,D5                         ; clamp to the logical EOF
SEEK_OK:
        MOVE.L    D5,fcbCrPs(A1,D1.W)
        MOVEQ     #0,D0
SEEK_EXIT:
        RTS
