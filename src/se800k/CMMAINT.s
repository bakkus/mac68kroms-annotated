; CMMAINT.s
; File system: keys and searches of the catalog (OS/HFS/CMMAINT.a)
;
; The start of CMSVCS.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; BuildKey
;
; Makes a key for the catalog: the length of the key, a zero byte, the ParID and the name. A key
; without a name is the key of a thread record. Then the ParID field has the DirID of the directory.
;
; In:    D0.L  ParID, or a DirID for a thread
;        A0.L  name, or 0
;        A1.L  space for the key
; Out:   none
; Uses:  none
; Name:  Apple, CMMAINT.a:88, and the map
; Map:   BUILDKEY and CMMAINT
; Apple: OS/HFS/CMMAINT.a:75-108
;---------------------------------------------------------------------------------------------------
BuildKey:
CMMAINT:
        MOVEM.L   D0/A0-A1,-(SP)
        MOVE.B    #6,(A1)                       ; ckrKeyLen: the zero byte, the ParID and the length byte of the name
        CLR.B     ckrResrv1(A1)
        MOVE.L    D0,ckrParID(A1)
        CLR.B     ckrCName(A1)                  ; an empty name
        MOVE.L    A0,D0                         ; is there a name?
        BEQ.S     BuildKey.BKExit               ; no
        MOVE.L    A1,-(SP)
        LEA       ckrCName(A1),A1
        BSR.W     UpdCName                      ; copies not more than 31 characters
        MOVE.B    (A1),D0                       ; the length after the copy
        MOVEA.L   (SP)+,A1
        ADD.B     D0,(A1)                       ; the key gets longer by the name
BuildKey.BKExit:
        MOVEM.L   (SP)+,D0/A0-A1
        RTS

;---------------------------------------------------------------------------------------------------
; CMFlush
;
; Flushes the catalog file of a volume. If the size of the file changed, its size and its extents in
; the MDB are not correct. Then the routine writes the MDB also.
;
; In:    A2.L  VCB
;        A6.L  the file system stack
; Out:   D0.W  result code of BTFlush, also in the condition codes
; Uses:  D0. A3 also, if it writes the MDB: FlushMDB loads A3 with FCBSPtr and does not restore it
; Apple: OS/HFS/CMMAINT.a:114-150
;---------------------------------------------------------------------------------------------------
CMFlush:
        MOVE.L    (SP)+,-(A6)
        MOVEM.L   D1/A1,-(A6)
        MOVE.W    vcbCTRef(A2),D1               ; D1 = refnum = offset of the FCB
        MOVE.W    D1,D0
        JSR       BTFlush(PC)
        BNE.S     CMFlush.CFExit1               ; an error of BTFlush
        MOVEA.L   FCBSPtr,A1
        BTST      #fcbModBit,fcbMdRByt(A1,D1.W) ; did the size or the extents change?
        BEQ.S     CMFlush.CFExit                ; no
        JSR       MarkVCB(PC)                   ; this also sets the date in the VCB
        JSR       FlushMDB(PC)                  ; writes the MDB and clears the bit
        ; FlushMDB gives no error: it puts back the D0 of its caller, which is 0 here. The branch
        ; has no effect.
        BNE.S     CMFlush.CFExit1
CMFlush.CFExit:
        CLR.W     D0
CMFlush.CFExit1:
        MOVEM.L   (A6)+,D1/A1
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; CMKeyCmp
;
; Compares two keys of the catalog. This gives the catalog its sequence: first the ParID, then the
; name. Thus all items of a directory are together, and the thread is before them, because its name
; is empty. The B-tree code calls the routine through btcKeyCR.
;
; In:    A0.L  first key
;        A1.L  key to compare it with
; Out:   D0.W  1, 0 or -1: the first key is larger, equal or smaller. Also in the condition codes
; Uses:  D0
; Apple: OS/HFS/CMMAINT.a:156-210
;---------------------------------------------------------------------------------------------------
CMKeyCmp:
        MOVEM.L   D1-D2/A0-A3,-(SP)
        MOVEA.L   A0,A2                         ; A2 = first key
        MOVEA.L   A1,A3                         ; A3 = the other key
        MOVE.L    ckrParID(A2),D0
        CMP.L     ckrParID(A3),D0
        BHI.S     CMKeyCmp.KCIsGT               ; an unsigned compare: a ParID is not negative
        BCS.S     CMKeyCmp.KCIsLT
CMKeyCmp.KCCmpName:
        LEA       ckrCName(A2),A0               ; the same ParID: compare the names
        LEA       ckrCName(A3),A1
        MOVEQ     #0,D0                         ; D0 = both lengths, one in each word
        MOVE.B    (A0)+,D0                      ; A0 = the characters of the name
        SWAP      D0
        MOVE.B    (A1)+,D0
        _RelString                              ; `a` and `A` are equal
        BEQ.S     CMKeyCmp.KCIsEQ
        BGT.S     CMKeyCmp.KCIsGT
CMKeyCmp.KCIsLT:
        MOVEQ     #-1,D0
        BRA.S     CMKeyCmp.KCExit
CMKeyCmp.KCIsEQ:
        MOVEQ     #0,D0
        BRA.S     CMKeyCmp.KCExit
CMKeyCmp.KCIsGT:
        MOVEQ     #1,D0
CMKeyCmp.KCExit:
        MOVEM.L   (SP)+,D1-D2/A0-A3
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; LOCCNODE
;
; Finds the record of a file or a directory. If the caller gives only a DirID, LOCCREC finds the
; thread. The thread contains the ParID and the name of the directory, and with these the routine
; finds the directory record.
;
; In:    D0.L  ParID of the item, or the DirID of a directory
;        A0.L  name, or 0 if D0 is a DirID
;        D2.L  node to look in first, or 0
;        A2.L  VCB
;        A4.L  catalog variables from CMSetUp
;        A6.L  the file system stack
; Out:   D0.W  result code, also in the condition codes: cmnotfound($30) or an error of GetNode
;        A0.L  key of the record, in the cache
;        A1.L  data of the record, in the cache
;        D1.W  length of the data
;        D2.L  node that has the record
;        (A4)  the key of the record that the routine found
; Uses:  D0-D2, A0, A1
; Apple: OS/HFS/CMMAINT.a:216-263
;---------------------------------------------------------------------------------------------------
LOCCNODE:
        MOVE.L    (SP)+,-(A6)
        JSR       LOCCREC(PC)
        BNE.S     LOCCNODE.LCExit               ; not found, or an error of GetNode
        CMPI.B    #cdrThdRec,(A1)
        BNE.S     LOCCNODE.LCExit               ; a file or directory record: complete
        LEA       thdCName(A1),A0
        MOVE.L    thdParID(A1),D0
        BSR.W     LOCCREC                       ; D2 = the node of the thread: look there first
LOCCNODE.LCExit:
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; LOCCREC
;
; Goes to the routine in the low-memory vector JLocCRec. In this ROM it is VLOCCREC.
;
; In:    as for VLOCCREC
; Out:   as from VLOCCREC
; Uses:  D0-D2, A0, A1
; Apple: OS/HFS/CMMAINT.a:269-298
;---------------------------------------------------------------------------------------------------
LOCCREC:
        MOVE.L    JLocCRec,-(SP)                ; push the address of the routine
        RTS                                     ; and jump to it: no register changes

;---------------------------------------------------------------------------------------------------
; VLOCCREC
;
; Finds one record in the catalog. With a name it is a file or directory record. Without a name it
; is the thread of a directory.
;
; In:    D0.L  ParID, or a DirID for a thread
;        A0.L  name, or 0
;        D2.L  node to look in first, or 0. The routine uses it only with a name
;        A2.L  VCB
;        A4.L  catalog variables from CMSetUp
;        A6.L  the file system stack
; Out:   D0.W  result code, also in the condition codes: cmnotfound($30) or an error of GetNode
;        A0.L  key of the record, in the cache
;        A1.L  data of the record, in the cache
;        D1.W  length of the data
;        D2.L  node that has the record
;        (A4)  the key that the routine made
; Uses:  D0-D2, A0, A1
; Apple: OS/HFS/CMMAINT.a:299-327
;---------------------------------------------------------------------------------------------------
VLOCCREC:
        MOVE.L    (SP)+,-(A6)
        LEA       (A4),A1                       ; the key goes to the start of the variables
        JSR       BuildKey(PC)
        MOVE.L    A0,D0                         ; is there a name?
        BNE.S     VLOCCREC.find
        MOVEQ     #0,D2                         ; no: do not use the node number
VLOCCREC.find:
        LEA       (A4),A0
        MOVE.W    vcbCTRef(A2),D0
        JSR       BTSearch(PC)
        BEQ.S     VLOCCREC.LRExit
        CMPI.W    #btnotfound,D0
        BNE.S     VLOCCREC.LRExit               ; an error of GetNode
        MOVEQ     #cmnotfound,D0
VLOCCREC.LRExit:
        MOVE.L    (A6)+,-(SP)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; UpdCName
;
; Copies a name into a record of the catalog. It cuts a name that is longer than 31 characters. It
; does not clear the remaining bytes of the field.
;
; In:    A0.L  name
;        A1.L  field for the name, 32 bytes
; Out:   none
; Uses:  none
; Apple: OS/HFS/CMMAINT.a:334-359
;---------------------------------------------------------------------------------------------------
UpdCName:
        MOVEM.L   D0-D1/A0-A1,-(SP)
        MOVEQ     #0,D0                         ; D0 = length of the name
        MOVE.B    (A0)+,D0
        MOVEQ     #cmMaxCName,D1
        CMP.W     D1,D0
        BLE.S     UpdCName.copy
        MOVE.W    D1,D0                         ; too long: cut it
UpdCName.copy:
        MOVE.B    D0,(A1)+                      ; the length byte
        _BlockMove                              ; the characters
        MOVEM.L   (SP)+,D0-D1/A0-A1
        RTS
