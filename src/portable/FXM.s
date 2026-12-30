; FXM.s
; File system: file extents (OS/HFS/FXM.a)
; $00C9BA-$00CF7C
;
; The start of VSM.s also tells about this file.
;
; FAULTS. VEXTENDFILE and VTRUNCATEFILE have faults.

;---------------------------------------------------------------------------------------------------
; FXM                                                                                       $00C9BA
;
; Frees all space of a file on an HFS volume, through a vector in the OS trap table. Apple's source
; calls this entry DeallocFile. FXM is the name of the source file. In the ROM, the vector has the
; address of VDEALLOCFILE.
;
; Map:   FXM and DEALLOCFILE
; In:    as VDEALLOCFILE
; Out:   as VDEALLOCFILE
; Uses:  D0
; Apple: OS/HFS/FXM.a:135-137
;---------------------------------------------------------------------------------------------------
FXM:
DEALLOCFILE:
        MOVE.L    JDeallocFile,-(SP)
        RTS                                     ; jump to the routine

;---------------------------------------------------------------------------------------------------
; VDEALLOCFILE                                                                              $00C9C0
;
; Frees all disk space of a file on an HFS volume, for _Delete. It does the data fork first and then
; the resource fork. The first 3 extents of a fork are in its catalog record. More extents are in
; the extents tree, and the routine also deletes those records. The caller must delete the catalog
; record.
;
; In:    D0.L  the directory of the file
;        A0.L  the name of the file
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W, Z  the result code
; Uses:  D0
; Apple: OS/HFS/FXM.a:138-251
;---------------------------------------------------------------------------------------------------
VDEALLOCFILE:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-A1/A3-A4,-(A6)
        BSR.W     FXSetUp                       ; A4 = 22 bytes for a key and an extent record
        MOVEA.L   A0,A3
        MOVE.L    D0,D7
        CLR.B     D6                            ; 0 = the data fork
        ; Find the catalog record of the file and the extents of this fork.
VDEALLOCFILE.DFFkLoop:
        CLR.W     D4                            ; the first block of the file
        MOVEA.L   A3,A0
        MOVE.L    D7,D0
        MOVEQ     #0,D2                         ; the position of the record is not known
        JSR       CMGETCN(PC)                   ; A1 = the record
        BNE.W     VDEALLOCFILE.DFExit1
        CMPI.B    #cdrFilRec,(A1)
        BEQ.S     VDEALLOCFILE.isFile
        MOVEQ     #cmnotfound,D0
        BNE.W     VDEALLOCFILE.DFExit1          ; always branches: this is not a file
VDEALLOCFILE.isFile:
        MOVE.L    filFlNum(A1),D5
        LEA       fxvxkrOff(A4),A0
        CLR.W     xkrFABN(A0)                   ; 0: the extents come from the catalog
        TST.B     D6
        BNE.S     VDEALLOCFILE.resource
        LEA       filExtRec(A1),A1
        BRA.S     VDEALLOCFILE.DFCopyRec
VDEALLOCFILE.resource:
        LEA       filRExtRec(A1),A1
        BRA.S     VDEALLOCFILE.DFCopyRec
        ; The next record of this fork. Its key in the extents tree is the fork, the file number,
        ; and the number of the first block in the file (FABN).
VDEALLOCFILE.DFRecLoop:
        LEA       fxvxkrOff(A4),A0
        MOVE.B    #lenxkr-1,(A0)                ; xkrKeyLen
        MOVE.B    D6,xkrFkType(A0)
        MOVE.L    D5,xkrFNum(A0)
        MOVE.W    D4,xkrFABN(A0)
        MOVE.W    vcbXTRef(A2),D0
        MOVEQ     #0,D2
        JSR       BTSearch(PC)                  ; A1 = the extent record
        BEQ.S     VDEALLOCFILE.DFCopyRec
        CMPI.W    #btnotfound,D0
        BEQ.S     VDEALLOCFILE.DFNxtFork        ; no more extents in this fork
        BRA.S     VDEALLOCFILE.DFExit1
        ; Free the extents of the record, from a copy. The record is in a cache buffer that is not
        ; locked. But the loop uses only the cache of the bitmap, not the cache of the B*-trees.
        ; Thus
        ; the copy is not necessary in the ROM. The file system of 1985 for the Hard Disk 20 also
        ; has the
        ; copy and the 2 caches.
VDEALLOCFILE.DFCopyRec:
        LEA       fxvxdrOff(A4),A0
        MOVEQ     #lenxdr/4-1,D0
VDEALLOCFILE.copy:
        MOVE.L    (A1)+,(A0)+
        DBF       D0,VDEALLOCFILE.copy
        LEA       fxvxdrOff(A4),A1
        CLR.W     D1
VDEALLOCFILE.DFRelExt:
        MOVE.W    xdrStABN(A1,D1.W),D2
        MOVE.W    xdrNumABlks(A1,D1.W),D3
        BEQ.S     VDEALLOCFILE.DFDelRec         ; an empty extent: the end
        JSR       BLKDEALLOC(PC)
        BNE.S     VDEALLOCFILE.DFExit1
        ADD.W     D3,D4                         ; the first block after this extent
        ADDQ.W    #lenExt,D1
        CMPI.W    #maxExtOff,D1
        BLE.S     VDEALLOCFILE.DFRelExt
VDEALLOCFILE.DFDelRec:
        LEA       fxvxkrOff(A4),A0
        TST.W     xkrFABN(A0)
        BEQ.S     VDEALLOCFILE.recordDone       ; from the catalog: the caller deletes it
        MOVE.W    vcbXTRef(A2),D0
        JSR       BTDelete(PC)
        BNE.S     VDEALLOCFILE.DFExit1
VDEALLOCFILE.recordDone:
        TST.W     D3
        BNE.S     VDEALLOCFILE.DFRecLoop        ; the record was full: look for the next one
VDEALLOCFILE.DFNxtFork:
        NOT.B     D6
        BNE.W     VDEALLOCFILE.DFFkLoop         ; now the resource fork (D6 = $FF)
        CLR.W     D0
        BSR.W     XFFlush                       ; flush the extents tree (see VFLUSHCACHE)
VDEALLOCFILE.DFExit1:
        ADDA.W    #lenFXVars,A6
        MOVEM.L   (A6)+,D1-A1/A3-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; EXTENDFILE                                                                                $00CA8E
;
; Gives a file on an HFS volume more space, through a vector in the OS trap table. In the ROM, the
; vector has the address of VEXTENDFILE.
;
; In:    as VEXTENDFILE
; Out:   as VEXTENDFILE
; Uses:  D0, D6
; Apple: OS/HFS/FXM.a:279-281
;---------------------------------------------------------------------------------------------------
EXTENDFILE:
        MOVE.L    JExtendFile,-(SP)
        RTS                                     ; jump to the routine

;---------------------------------------------------------------------------------------------------
; VEXTENDFILE                                                                               $00CA94
;
; Gives a file on an HFS volume more space. It first uses the space that the extents have after the
; physical end of the file. Then it allocates new blocks, if possible directly after the last
; extent. It tries to get one piece, and takes smaller pieces only if that is not possible.
; VBLKALLOC can give full clumps, but the physical end goes only as far as the request. The extents
; keep the remainder for the next call, and FClose frees it.
;
; In:    D1.W  the refnum
;        D3.B  options: kEFAll = all bytes or none, kEFContig = only one piece
;        D4.L  the number of bytes to add
;        A1.L  the FCB table
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W, Z  0, dskFulErr, fxOvFlErr, or a GetNode, BTINSERT or disk error
;        D6.L  the number of bytes added. After an error it can be more than 0: the file keeps these
;              bytes
;        fcbPLen, fcbExtRec  the new size and extents
; Uses:  D0, D6
; Apple: OS/HFS/FXM.a:282-458
;---------------------------------------------------------------------------------------------------
VEXTENDFILE:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-D5/D7-A4,-(A6)
        BSR.W     FXSetUp                       ; A4 = 22 bytes for flags, a key and an extent record
        LEA       0(A1,D1.W),A3
        MOVE.L    fcbPLen(A3),-(A6)             ; to calculate D6 at the end
        BTST      #0,D3                         ; kEFAll: all bytes or none?
        BEQ.S     VEXTENDFILE.start
        MOVE.W    vcbFreeBks(A2),D0
        MULU.W    vcbAlBlkSiz+2(A2),D0
        CMP.L     D4,D0
        BCC.S     VEXTENDFILE.start             ; there is sufficient free space
        MOVEQ     #dskFulErr,D0
        BRA.W     VEXTENDFILE.EFExit1
VEXTENDFILE.start:
        BSET      #fxvTContig,(A4)              ; first try to get one piece
        BTST      #1,D3                         ; kEFContig
        BEQ.S     VEXTENDFILE.round
        BSET      #fxvFContig,(A4)              ; and do not try smaller pieces
        ; Round the request up to full allocation blocks. A fault: DIVU overflows for 65536
        ; blocks or more, and D4 becomes too small. _Allocate then gives dskFulErr, also if the disk
        ; has more space.
VEXTENDFILE.round:
        MOVE.L    vcbAlBlkSiz(A2),D0
        ADD.L     D0,D4
        SUBQ.L    #1,D4
        DIVU.W    D0,D4
        MULU.W    D0,D4
        ; If the extents already have the last byte of the new size, only the physical end must
        ; change.
VEXTENDFILE.EFLocExt:
        MOVE.L    fcbPLen(A3),D0
        ADD.L     D4,D0
        SUBQ.L    #1,D0
        BSR.W     XFSearch                      ; A1 + D1 = the extent, D3 = the block after it
        BNE.S     VEXTENDFILE.notMapped
        ADD.L     D4,fcbPLen(A3)
        BSET      #fcbModBit,fcbMdRByt(A3)
        BRA.W     VEXTENDFILE.EFExit
        ; First use the space that is left in the extents.
VEXTENDFILE.notMapped:
        CMPI.W    #fxRangeErr,D0
        BNE.W     VEXTENDFILE.EFExit1
        MOVE.L    D2,D7                         ; the position of the record in the tree
        MOVE.W    D3,D6                         ; D6 = the number of blocks in the extents
        MOVE.W    D6,D0
        MULU.W    vcbAlBlkSiz+2(A2),D0
        SUB.L     fcbPLen(A3),D0
        BEQ.S     VEXTENDFILE.EFAddSpace        ; no such space
        ADD.L     D0,fcbPLen(A3)
        BSET      #fcbModBit,fcbMdRByt(A3)
        SUB.L     D0,D4                         ; the bytes that new blocks must give
        ; Allocate new blocks. The best place is directly after the last extent. An empty file has 0
        ; there, and VBLKALLOC then selects the place.
VEXTENDFILE.EFAddSpace:
        MOVE.W    xdrStABN(A1,D1.W),D5
        ADD.W     xdrNumABlks(A1,D1.W),D5
VEXTENDFILE.allocate:
        MOVE.W    D5,D2
        BTST      #fxvTContig,(A4)
        SNE       D3
        JSR       VSM(PC)                       ; D2 = the first block, D3 = the number of blocks
        BEQ.S     VEXTENDFILE.EFExtExt
        CMPI.W    #dskFulErr,D0
        BNE.W     VEXTENDFILE.EFExit1
        BCLR      #fxvTContig,(A4)              ; now try smaller pieces
        BEQ.W     VEXTENDFILE.EFExit1           ; that was the second try: the disk is full
        BTST      #fxvFContig,(A4)
        BNE.W     VEXTENDFILE.EFExit1           ; the caller wants only one piece
        BRA.S     VEXTENDFILE.allocate
        ; Put the new blocks in the extents: make the last extent longer, or use the next entry of
        ; the record, or make a new record in the extents tree.
VEXTENDFILE.EFExtExt:
        CMP.W     D2,D5
        BNE.S     VEXTENDFILE.EFAddExt          ; not directly after the last extent
        ADD.W     D3,xdrNumABlks(A1,D1.W)
        BRA.S     VEXTENDFILE.EFUpdExt
VEXTENDFILE.EFAddExt:
        TST.W     xdrNumABlks(A1,D1.W)
        BEQ.S     VEXTENDFILE.useEntry          ; an empty file: use the first entry
        ADDQ.W    #lenExt,D1
        CMPI.W    #maxExtOff,D1
        BGT.S     VEXTENDFILE.EFNewRec          ; the record is full
VEXTENDFILE.useEntry:
        MOVE.W    D2,xdrStABN(A1,D1.W)
        MOVE.W    D3,xdrNumABlks(A1,D1.W)
VEXTENDFILE.EFUpdExt:
        MOVE.L    D7,D2
        BSR.W     XRUpdate
        BNE.W     VEXTENDFILE.EFExit1
        MOVE.L    D2,D7
        BRA.S     VEXTENDFILE.EFUpdFCB
        ; After an error in this part, or of XRUpdate above, the bitmap shows the new blocks as
        ; used, but they are in no extent. No file can use them.
VEXTENDFILE.EFNewRec:
        MOVE.L    (A3),D5                       ; fcbFlNm
        CMPI.L    #fsXTCNID,D5                  ; the extents tree itself?
        BNE.S     VEXTENDFILE.makeKey
        MOVEQ     #fxOvFlErr,D0                 ; it cannot keep its own extents
        BRA.S     VEXTENDFILE.EFExit1
VEXTENDFILE.makeKey:
        LEA       fxvxkrOff(A4),A0
        LEA       fxvxdrOff(A4),A1
        MOVE.B    #lenxkr-1,(A0)                ; xkrKeyLen
        CLR.B     xkrFkType(A0)                 ; 0 = the data fork
        BTST      #fcbRscBit,fcbMdRByt(A3)
        SNE       xkrFkType(A0)                 ; $FF = the resource fork
        MOVE.L    D5,xkrFNum(A0)
        MOVE.W    D6,xkrFABN(A0)                ; the first block of the new extent
        MOVE.W    #lenxdr/2-1,D0
VEXTENDFILE.clear:
        CLR.W     (A1)+
        DBF       D0,VEXTENDFILE.clear
        LEA       fxvxdrOff(A4),A1
        CLR.W     D1
        MOVE.W    D2,xdrStABN(A1,D1.W)
        MOVE.W    D3,xdrNumABlks(A1,D1.W)
        MOVE.L    D1,-(A6)
        MOVE.W    #lenxdr,D1
        MOVE.W    vcbXTRef(A2),D0
        JSR       BTINSERT(PC)
        MOVE.L    (A6)+,D1
        TST.W     D0
        BNE.S     VEXTENDFILE.EFExit1
        MOVE.L    D2,D7
VEXTENDFILE.EFUpdFCB:
        ADD.W     D3,D6
        MULU.W    vcbAlBlkSiz+2(A2),D3
        ADD.L     D3,fcbPLen(A3)
        BSET      #fcbModBit,fcbMdRByt(A3)
        SUB.L     D3,D4
        BGT.W     VEXTENDFILE.EFAddSpace        ; more bytes are necessary
        ADD.L     D4,fcbPLen(A3)                ; D4 is 0 or below: do not count the remainder of the clump
VEXTENDFILE.EFExit:
        CLR.W     D0
        BSR.W     XFFlush                       ; flush the extents tree (see VFLUSHCACHE)
        ; A bug: after XFFlush, A3 can be FCBSPtr and not the FCB (see XFFlush). Then D6 is wrong.
        ; This occurs when the FCB of the extents tree has fcbModBit set. VEXTBTFILE can keep
        ; it set: after dskFulErr with less space than fcbClmpSize, no XFFlush follows. The
        ; B-tree code ignores D6 if D0 is 0, but FILEALLOC puts D6 in ioActCount and compares
        ; it with the request. The source of 1994 has the same code.
VEXTENDFILE.EFExit1:
        MOVE.L    fcbPLen(A3),D6
        MOVE.L    (A6)+,D1
        SUB.L     D1,D6                         ; the bytes added
        ADDA.W    #lenFXVars,A6
        MOVEM.L   (A6)+,D1-D5/D7-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; FXMKeyCmp                                                                                 $00CC0A
;
; Compares two keys of the extents tree. The B-tree code calls it. The order is: file number, then
; fork (data before resource), then the first block in the file.
;
; In:    A0.L  the search key
;        A1.L  the key in the tree
; Out:   D0.W, N, Z  -1, 0 or 1: the search key is lower, equal or higher
; Uses:  D0
; Apple: OS/HFS/FXM.a:478-510
;---------------------------------------------------------------------------------------------------
FXMKeyCmp:
        MOVEM.L   A0-A1,-(SP)
        MOVE.L    xkrFNum(A0),D0
        CMP.L     xkrFNum(A1),D0
        BHI.S     FXMKeyCmp.KCIsGT
        BCS.S     FXMKeyCmp.KCIsLT
        MOVE.B    xkrFkType(A0),D0
        CMP.B     xkrFkType(A1),D0
        BHI.S     FXMKeyCmp.KCIsGT
        BCS.S     FXMKeyCmp.KCIsLT
        MOVE.W    xkrFABN(A0),D0
        CMP.W     xkrFABN(A1),D0
        BHI.S     FXMKeyCmp.KCIsGT
        BCS.S     FXMKeyCmp.KCIsLT
        CLR.W     D0
        BRA.S     FXMKeyCmp.KCExit
FXMKeyCmp.KCIsLT:
        MOVE.W    #-1,D0
        BRA.S     FXMKeyCmp.KCExit
FXMKeyCmp.KCIsGT:
        MOVE.W    #1,D0
FXMKeyCmp.KCExit:
        MOVEM.L   (SP)+,A0-A1
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; MapFBlock                                                                                 $00CC48
;
; Finds the disk blocks for a position in a file on an HFS volume, through a vector in the OS trap
; table. In the ROM, the vector has the address of VMAPFBLOCK.
;
; In:    as VMAPFBLOCK
; Out:   as VMAPFBLOCK
; Uses:  D0, D3, D6
; Apple: OS/HFS/FXM.a:535-537
;---------------------------------------------------------------------------------------------------
MapFBlock:
        MOVE.L    JMapFBlock,-(SP)
        RTS                                     ; jump to the routine

;---------------------------------------------------------------------------------------------------
; VMAPFBLOCK                                                                                $00CC4E
;
; Finds where a part of a file on an HFS volume is on the disk, and how many bytes after that are
; adjacent. The answer stops at the end of the extent, at the physical end of the file, or at the
; end of the request. In the SE, one addition here has only 16 bits. This can destroy data on a disk
; of more than 32 MB. This ROM does not have the error.
;
; In:    D1.W  the refnum
;        D4.L  the number of bytes wanted
;        D5.L  the position in the file
;        A1.L  the FCB table
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W, Z  0, fxRangeErr (no extent has the position), or an error of GetNode
;        D3.L  the first disk block
;        D6.L  the number of adjacent bytes, at most D4
; Uses:  D0, D3, D6
; Apple: OS/HFS/FXM.a:538-611
;---------------------------------------------------------------------------------------------------
VMAPFBLOCK:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-D2/D4-D5/D7-A1/A3-A4,-(A6)
        BSR.W     FXSetUp                       ; A4 = 22 bytes for a key and an extent record
        LEA       0(A1,D1.W),A3
        MOVE.L    D5,D0
        BSR.W     XFSearch                      ; A1 + D1 = the extent, D3 = the block after it
        BNE.S     VMAPFBLOCK.MFExit
        LEA       0(A1,D1.W),A1
        MOVE.W    D3,D1                         ; D1 = the first block of the extent in the file
        SUB.W     xdrNumABlks(A1),D1
        ; D2 = the end of the extent or the physical end of the file. Use the one that comes first.
        MOVE.W    D3,D2
        MULU.W    vcbAlBlkSiz+2(A2),D2
        MOVE.L    fcbPLen(A3),D0
        CMP.L     D0,D2
        BLE.S     VMAPFBLOCK.endFound
        MOVE.L    D0,D2
VMAPFBLOCK.endFound:
        DIVU.W    vcbAlBlkSiz+2(A2),D2
        ; The disk block = (allocation block * D6) + the block in the allocation block + the start
        ; of the file area (D7).
        MOVE.L    vcbAlBlkSiz(A2),D6
        DIVU.W    #512,D6                       ; disk blocks in an allocation block
        MOVEQ     #0,D7
        MOVE.W    vcbAlBlSt(A2),D7
        MOVE.L    D5,D3
        DIVU.W    vcbAlBlkSiz+2(A2),D3
        SWAP      D3                            ; the remainder: bytes in the allocation block
        MOVEQ     #0,D0
        MOVE.W    D3,D0
        LSR.L     #8,D0
        LSR.L     #1,D0                         ; D0 = the disk block in the allocation block
        SWAP      D3
        SUB.W     D1,D3                         ; the allocation block in the extent
        ADD.W     (A1),D3                       ; xdrStABN
        MULU.W    D6,D3
        ADD.L     D0,D3                         ; all 32 bits
        ADD.L     D7,D3
        MOVE.W    D2,D6                         ; the end, in full allocation blocks
        MULU.W    vcbAlBlkSiz+2(A2),D6
        SUB.L     D5,D6                         ; the adjacent bytes
        CMP.L     D4,D6
        BCS.S     VMAPFBLOCK.mFBlockOK
        MOVE.L    D4,D6                         ; not more than the caller wants
VMAPFBLOCK.mFBlockOK:
        MOVEQ     #0,D0
VMAPFBLOCK.MFExit:
        ADDA.W    #lenFXVars,A6
        MOVEM.L   (A6)+,D1-D2/D4-D5/D7-A1/A3-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; TRUNCATEFILE                                                                              $00CCCA
;
; Makes a file on an HFS volume shorter, through a vector in the OS trap table. In the ROM, the
; vector has the address of VTRUNCATEFILE.
;
; In:    as VTRUNCATEFILE
; Out:   as VTRUNCATEFILE
; Uses:  D0
; Apple: OS/HFS/FXM.a:640-642
;---------------------------------------------------------------------------------------------------
TRUNCATEFILE:
        MOVE.L    JTruncateFile,-(SP)
        RTS                                     ; jump to the routine

;---------------------------------------------------------------------------------------------------
; VTRUNCATEFILE                                                                             $00CCD0
;
; Sets a lower physical end for a file on an HFS volume and frees the blocks after it. With the
; option kTFTrunExt, it keeps the full extent that has the new end, and frees only the extents after
; it.
;
; In:    D1.W  the refnum
;        D2.B  options: kTFTrunExt
;        D3.L  the new physical end. The routine rounds it up to a full allocation block
;        A1.L  the FCB table
;        A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W, Z  0, fxRangeErr (the new end is after the last extent), or an error of GetNode
;        fcbPLen, fcbExtRec  the new size and extents
; Uses:  D0
; Apple: OS/HFS/FXM.a:643-789
;---------------------------------------------------------------------------------------------------
VTRUNCATEFILE:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1-A4,-(A6)
        BSR.W     FXSetUp                       ; A4 = 22 bytes for a key and an extent record
        LEA       0(A1,D1.W),A3
        MOVE.B    D2,D6                         ; the options
        ; Round the new end up to a full allocation block.
VTRUNCATEFILE.TFLocExt:
        MOVE.L    D3,D5
        MOVE.L    vcbAlBlkSiz(A2),D0
        ADD.L     D0,D5
        SUBQ.L    #1,D5
        DIVU.W    D0,D5
        MULU.W    D0,D5
        MOVE.L    D5,D0
        SUBQ.L    #1,D0                         ; the last byte of the file
        BGE.S     VTRUNCATEFILE.notEmpty
        ; The new size is 0: free all extents, and start with those in the FCB.
        MOVE.L    D5,fcbPLen(A3)
        BSET      #fcbModBit,fcbMdRByt(A3)
        SUBA.L    A0,A0                         ; 0 = the record is in the FCB
        MOVEQ     #0,D7
        LEA       fcbExtRec(A3),A1
        CLR.W     D4                            ; the first block of the file
        BRA.W     VTRUNCATEFILE.TFRelExt
        ; Find the extent that has the last byte.
VTRUNCATEFILE.notEmpty:
        BSR.W     XFSearch                      ; A1 + D1 = the extent, D3 = the block after it
        BNE.W     VTRUNCATEFILE.TFExit1
        MOVE.L    D2,D7                         ; the position of the record in the tree
        MOVE.W    D3,D4                         ; the first block of the next extent
        MOVE.L    D5,fcbPLen(A3)
        BSET      #fcbModBit,fcbMdRByt(A3)
        BTST      #0,D6                         ; kTFTrunExt: keep the full extent?
        BEQ.S     VTRUNCATEFILE.TFTrunPEOF
        MOVE.W    xdrNumABlks(A1,D1.W),D3       ; not 0: look at the next extents also
        BRA.W     VTRUNCATEFILE.TFRelRExt
        ; Free the blocks of this extent that are after the new end.
VTRUNCATEFILE.TFTrunPEOF:
        MOVE.L    D5,D0
        SUBQ.L    #1,D0
        DIVU.W    vcbAlBlkSiz+2(A2),D0          ; D0 = the last block of the file
        SUB.W     D0,D3
        SUBQ.W    #1,D3                         ; D3 = the blocks after it
        BEQ.S     VTRUNCATEFILE.cut             ; none
        MOVE.W    xdrStABN(A1,D1.W),D2
        ADD.W     xdrNumABlks(A1,D1.W),D2
        SUB.W     D3,D2                         ; D2 = the first of them
        JSR       BLKDEALLOC(PC)
        BNE.W     VTRUNCATEFILE.TFExit1
VTRUNCATEFILE.cut:
        MOVE.W    D3,D0
        MOVE.W    xdrNumABlks(A1,D1.W),D3       ; not 0: look at the next extents also
        SUB.W     D0,xdrNumABlks(A1,D1.W)
        BNE.S     VTRUNCATEFILE.TFRelRExt
        CLR.W     xdrStABN(A1,D1.W)
        BRA.S     VTRUNCATEFILE.TFRelRExt
        ; Get the next extent record from the extents tree, and work with a copy.
VTRUNCATEFILE.TFLoop:
        LEA       fxvxkrOff(A4),A0
        MOVE.B    #lenxkr-1,(A0)                ; xkrKeyLen
        BTST      #fcbRscBit,fcbMdRByt(A3)
        SNE       xkrFkType(A0)                 ; $FF = the resource fork
        MOVE.L    (A3),xkrFNum(A0)
        MOVE.W    D4,xkrFABN(A0)
        MOVE.W    vcbXTRef(A2),D0
        MOVEQ     #0,D2                         ; the position of the record is not known
        JSR       BTSearch(PC)
        BEQ.S     VTRUNCATEFILE.copyRecord
        CMPI.W    #btnotfound,D0
        BEQ.S     VTRUNCATEFILE.TFExit          ; no more extents
        BRA.S     VTRUNCATEFILE.TFExit1
VTRUNCATEFILE.copyRecord:
        MOVE.L    D2,D7                         ; the position of the record in the tree
        LEA       fxvxdrOff(A4),A0
        MOVEQ     #lenxdr/4-1,D0
VTRUNCATEFILE.copy:
        MOVE.L    (A1)+,(A0)+
        DBF       D0,VTRUNCATEFILE.copy
        LEA       fxvxkrOff(A4),A0
        LEA       fxvxdrOff(A4),A1
        ; Free all extents of the record from offset D1.
VTRUNCATEFILE.TFRelExt:
        CLR.W     D1
VTRUNCATEFILE.TFRelNxt:
        MOVE.W    xdrStABN(A1,D1.W),D2
        MOVE.W    xdrNumABlks(A1,D1.W),D3
        BEQ.S     VTRUNCATEFILE.TFUpdRec        ; an empty extent: the end
        JSR       BLKDEALLOC(PC)
        BNE.S     VTRUNCATEFILE.TFExit1
        CLR.L     xdrStABN(A1,D1.W)
        ADD.W     D3,D4                         ; the first block of the next extent
VTRUNCATEFILE.TFRelRExt:
        ADDQ.W    #lenExt,D1
        CMPI.W    #maxExtOff,D1
        BLE.S     VTRUNCATEFILE.TFRelNxt
        ; Write the record again, or delete it if it is empty.
VTRUNCATEFILE.TFUpdRec:
        TST.W     xdrNumABlks(A1)
        BEQ.S     VTRUNCATEFILE.emptyRecord
        MOVE.L    D7,D2
        BSR.W     XRUpdate                      ; the routine ignores an error from here
        BRA.S     VTRUNCATEFILE.more
VTRUNCATEFILE.emptyRecord:
        MOVE.L    A0,D0
        BEQ.S     VTRUNCATEFILE.more            ; the record in the FCB stays
        MOVE.W    vcbXTRef(A2),D0
        JSR       BTDelete(PC)
        BNE.S     VTRUNCATEFILE.TFExit1
VTRUNCATEFILE.more:
        TST.W     D3
        BNE.W     VTRUNCATEFILE.TFLoop          ; the record was full: look for the next one
VTRUNCATEFILE.TFExit:
        CLR.W     D0
        BSR.S     XFFlush                       ; flush the extents tree (see VFLUSHCACHE)
VTRUNCATEFILE.TFExit1:
        ADDA.W    #lenFXVars,A6
        MOVEM.L   (A6)+,D1-A4
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; FXSetUp                                                                                   $00CDFA
;
; Makes space for the variables of the extents code on the file system stack. Apple's source calls
; them FXVars: one byte of flags, the key of an extent record, and the record. The caller removes
; them with ADDA.W #lenFXVars,A6.
;
; In:    A6.L  the file system stack
; Out:   A4.L, A6.L  the variables
; Uses:  A4, A6
; Apple: OS/HFS/FXM.a:815-821
;---------------------------------------------------------------------------------------------------
FXSetUp:
        SUBA.W    #lenFXVars,A6
        MOVEA.L   A6,A4
        CLR.B     (A4)                          ; fxvFlags
        RTS

;---------------------------------------------------------------------------------------------------
; XFFlush                                                                                   $00CE04
;
; Flushes the extents tree (VFLUSHCACHE can keep the blocks in RAM). If the tree has a new size,
; it also writes the master directory block, because that block has the size and the extents of the
; tree.
;
; In:    A2.L  the VCB
;        A6.L  the file system stack
; Out:   D0.W, Z  the result code
; Uses:  D0. A3 also, if it writes the MDB: FlushMDB loads A3 with FCBSPtr and does not restore it
; Name:  Apple, FXM.a:841
; Apple: OS/HFS/FXM.a:841-865
;---------------------------------------------------------------------------------------------------
XFFlush:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1/A1,-(A6)
        MOVE.W    vcbXTRef(A2),D1
        MOVE.W    D1,D0
        JSR       BTFlush(PC)
        BNE.S     XFFlush.FFExit1
        MOVEA.L   FCBSPtr,A1
        BTST      #fcbModBit,fcbMdRByt(A1,D1.W) ; did the FCB of the tree change?
        BEQ.S     XFFlush.FFExit
        JSR       MarkVCB(PC)
        JSR       FlushMDB(PC)
        BNE.S     XFFlush.FFExit1
XFFlush.FFExit:
        CLR.W     D0
XFFlush.FFExit1:
        MOVEM.L   (A6)+,D1/A1
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; XFSearch                                                                                  $00CE38
;
; Finds the extent for a position in a file, through a vector in the OS trap table. In the ROM, the
; vector has the address of VXFSEARCH.
;
; In:    as VXFSEARCH
; Out:   as VXFSEARCH
; Uses:  D0-D3, A0, A1
; Name:  Apple, FXM.a:897
; Apple: OS/HFS/FXM.a:897-899
;---------------------------------------------------------------------------------------------------
XFSearch:
        MOVE.L    JXFSearch,-(SP)
        RTS                                     ; jump to the routine

;---------------------------------------------------------------------------------------------------
; VXFSEARCH                                                                                 $00CE3E
;
; Finds the extent that has a given byte of a file on an HFS volume. It looks in the 3 extents of
; the FCB first, and then in the extents tree. If no extent has the byte, the result is the last
; extent, with fxRangeErr. VEXTENDFILE uses that to find the end of the file.
;
; In:    D0.L  the position in the file
;        A2.L  the VCB
;        A3.L  the FCB
;        A4.L  the variables from FXSetUp
;        A6.L  the file system stack
; Out:   D0.W, Z  0, fxRangeErr, or an error of GetNode
;        D1.W  the offset of the extent in the record
;        D2.L  the position of the record in the tree (a hint for BTSearch), or 0
;        D3.W  the block of the file that comes after the extent
;        A0.L  the key of the record, or 0 = the record in the FCB
;        A1.L  the extent record
; Uses:  D0-D3, A0, A1
; Apple: OS/HFS/FXM.a:900-1005
;---------------------------------------------------------------------------------------------------
VXFSEARCH:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D4-D6,-(A6)
        MOVE.L    D0,D4
        DIVU.W    vcbAlBlkSiz+2(A2),D4          ; D4 = the allocation block in the file (FABN)
        MOVE.L    (A3),D5                       ; fcbFlNm
VXFSEARCH.FSSchFCB:
        SUBA.L    A0,A0                         ; 0 = the record in the FCB
        MOVEQ     #0,D2
        LEA       fcbExtRec(A3),A1
        MOVE.W    D4,D0
        CLR.W     D3                            ; the record starts at block 0 of the file
        BSR.W     XRSearch
        BEQ.W     VXFSEARCH.FSExit              ; found
        ; Not in the FCB. If the record in the FCB is full, the extents tree can have more.
        CMPI.W    #maxExtOff,D1
        BLT.W     VXFSEARCH.FSExit1             ; not full: fxRangeErr
        TST.W     xdrNumABlks(A1,D1.W)
        BEQ.W     VXFSEARCH.FSExit1             ; not full: fxRangeErr
        CMPI.L    #fsXTCNID,D5
        BEQ.W     VXFSEARCH.FSExit1             ; the extents tree has no extents in itself
        ; Look in the tree for a record that starts at this block. Usually it starts before, and
        ; BTSearch does not find the key. The record before that position is then the correct one,
        ; if it has the same file and fork.
VXFSEARCH.FSSchFile:
        LEA       fxvxkrOff(A4),A0
        MOVE.B    #lenxkr-1,(A0)                ; xkrKeyLen
        BTST      #fcbRscBit,fcbMdRByt(A3)
        SNE       D6
        MOVE.B    D6,xkrFkType(A0)
        MOVE.L    D5,xkrFNum(A0)
        MOVE.W    D4,xkrFABN(A0)
        MOVE.W    vcbXTRef(A2),D0
        MOVEQ     #0,D2                         ; the position of the record is not known
        JSR       BTSearch(PC)
        BEQ.S     VXFSEARCH.FSCopyRec
        CMPI.W    #btnotfound,D0
        BNE.S     VXFSEARCH.FSExit1
        MOVE.W    vcbXTRef(A2),D0
        MOVEQ     #-1,D1                        ; the record before
        JSR       BTGetRecord(PC)
        BEQ.S     VXFSEARCH.sameFile
        CMPI.W    #btnotfound,D0
        BEQ.S     VXFSEARCH.FSMissed
        BRA.S     VXFSEARCH.FSExit1
VXFSEARCH.sameFile:
        CMP.L     xkrFNum(A0),D5
        BNE.S     VXFSEARCH.FSMissed
        CMP.B     xkrFkType(A0),D6
        BEQ.S     VXFSEARCH.FSCopyRec
        ; The tree has no record for this fork. The last extent of the FCB is the last extent of the
        ; file.
VXFSEARCH.FSMissed:
        SUBA.L    A0,A0
        MOVEQ     #0,D2
        LEA       fcbExtRec(A3),A1
        MOVE.W    #maxExtOff,D1
        MOVEQ     #fxRangeErr,D0
        BRA.S     VXFSEARCH.FSExit1
        ; Copy the key and the record, because the cache can use the buffer again. Then look in the
        ; record.
VXFSEARCH.FSCopyRec:
        MOVE.L    A1,-(SP)
        LEA       fxvxkrOff(A4),A1
        MOVEQ     #lenxkr/4-1,D0
VXFSEARCH.copyKey:
        MOVE.L    (A0)+,(A1)+
        DBF       D0,VXFSEARCH.copyKey
        MOVEA.L   (SP)+,A0
        LEA       fxvxdrOff(A4),A1
        MOVEQ     #lenxdr/4-1,D0
VXFSEARCH.copyRecord:
        MOVE.L    (A0)+,(A1)+
        DBF       D0,VXFSEARCH.copyRecord
        LEA       fxvxkrOff(A4),A0
        LEA       fxvxdrOff(A4),A1
        MOVE.W    xkrFABN(A0),D3                ; the first block of the record
        MOVE.W    D4,D0
        BSR.S     XRSearch
        BNE.S     VXFSEARCH.FSExit1
VXFSEARCH.FSExit:
        CLR.W     D0
VXFSEARCH.FSExit1:
        MOVEM.L   (A6)+,D4-D6
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; XRSearch                                                                                  $00CF12
;
; Looks in one extent record for an allocation block of a file. It adds the lengths of the extents
; until the sum is larger than the number of the block.
;
; In:    D0.W  the allocation block in the file (FABN)
;        D3.W  the FABN of the first block of the record
;        A1.L  the extent record
; Out:   D0.W, Z  0, or fxRangeErr (the block is after the last extent)
;        D1.W  the offset of the extent in the record, or of the last extent that is in use
;        D3.W  the FABN after that extent
; Uses:  D0, D1, D3
; Apple: OS/HFS/FXM.a:1031-1056
;---------------------------------------------------------------------------------------------------
XRSearch:
        MOVE.L    D2,-(SP)
        MOVE.W    D0,D2
        CLR.W     D1
XRSearch.extent:
        MOVE.W    xdrNumABlks(A1,D1.W),D0
        BEQ.S     XRSearch.notFound             ; an empty extent: the end
        ADD.W     D0,D3                         ; the block after this extent
        CMP.W     D2,D3
        BHI.S     XRSearch.RSExit               ; found
        ADDQ.W    #lenExt,D1
        CMPI.W    #maxExtOff,D1
        BLE.S     XRSearch.extent
XRSearch.notFound:
        SUBQ.W    #lenExt,D1                    ; back to the last extent
        BGE.S     XRSearch.rangeErr
        CLR.W     D1                            ; an empty file: the first entry
XRSearch.rangeErr:
        MOVEQ     #fxRangeErr,D0
        BRA.S     XRSearch.RSExit1
XRSearch.RSExit:
        CLR.W     D0
XRSearch.RSExit1:
        MOVE.L    (SP)+,D2
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; XRUpdate                                                                                  $00CF3E
;
; Stores a changed extent record. An extent record shows where a part of a file is on the disk. The
; first record of a file is in its FCB. All other records are in the extents file, which is a
; B-tree.
;
; In:    A0.L  key of the record in the extents file, or 0 = the record is in the FCB
;        A2.L  VCB
;        A3.L  FCB
;        A4.L  variables of the extent manager, with the new record at fxvxdrOff
;        D2.L  node to look in first, or 0 (Apple: the hint)
;        A6.L  the file system stack
; Out:   D0.W  result code, also in the condition codes
;        D2.L  node that has the record. With A0 = 0, D2 does not change
; Uses:  D0, D2
; Apple: OS/HFS/FXM.a:1062-1112
;---------------------------------------------------------------------------------------------------
XRUpdate:
        MOVE.L    (SP)+,-(A6)                   ; the file system keeps its data on a stack at A6
        MOVEM.L   D1/A0-A1,-(A6)                ; the routine keeps D1, A0 and A1
        MOVE.L    A0,D0                         ; is there a key?
        BNE.S     XRUpdate.RUUpdFile            ; yes: the record is in the extents file
        BSET      #fcbModBit,fcbMdRByt(A3)      ; no: the caller changed the FCB, mark it
        BRA.S     XRUpdate.RUExit               ; done
XRUpdate.RUUpdFile:
        MOVE.W    vcbXTRef(A2),D0               ; the extents file
        JSR       BTSearch(PC)                  ; A1 = the record in the cache
        BNE.S     XRUpdate.RUExit1              ; not found, or an error of GetNode
        LEA       fxvxdrOff(A4),A0              ; the new record
        MOVEQ     #2,D0                         ; 3 extents of 4 bytes
XRUpdate.copy:
        MOVE.L    (A0)+,(A1)+                   ; the new record replaces it
        DBF       D0,XRUpdate.copy
        MOVE.W    vcbXTRef(A2),D0
        JSR       BTUpdate(PC)                  ; mark the node in D2 as changed
        BNE.S     XRUpdate.RUExit1
XRUpdate.RUExit:
        CLR.W     D0
XRUpdate.RUExit1:
        MOVEM.L   (A6)+,D1/A0-A1                ; D0 has the result
        MOVE.L    (A6)+,-(SP)
        TST.W     D0                            ; the caller can branch on the result
        RTS
