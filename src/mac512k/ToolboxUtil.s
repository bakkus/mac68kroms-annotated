; ToolboxUtil.s
; Munger and Toolbox utilities
; $00EE32-$00EF2A
;
; Munger searches the block of a handle and replaces one run of
; bytes. The five copy routines put bytes into a handle. BlockMove
; does that copy: A0 is the source, A1 the destination and D0 the
; count. An OS trap restores the registers it saved, so a count
; kept in D1 is still there after NewHandle or SetHandleSize.
;
; A zero argument changes Munger's work:
;
;     len1 = 0     insert the new bytes at the offset
;     ptr1 = 0     do not search: the len1 bytes at the offset go
;     ptr2 = 0     only report the offset of the pattern
;     len2 = 0     delete, and insert nothing
;
; A negative len1 means the bytes from the offset to the end of
; the block. The result is that offset, or -1 when the pattern is
; not found. It is also -1 when the pattern is longer than the
; block. A pattern that would run past the end is shortened to
; the bytes that remain, and the search uses that length.
;
; Doc:   Inside Macintosh Vol I, The Toolbox Utilities
; Apple: Toolbox/Munger/Munger.a
;---------------------------------------------------------------------------------------------------
; Munger                                                                                    $00EE32
;
; Finds len1 bytes from ptr1, starting at offset, and puts len2
; bytes from ptr2 in their place. The result is the offset of the
; match or of the insertion.
;
; In:    mungHandle(A6).L  the handle
;        mungOffset(A6).L  where to start
;        mungP1(A6).L  the pattern, or 0
;        mungP1Len(A6).L  its length
;        mungP2(A6).L  the new bytes, or 0 to leave the block
;        mungP2Len(A6).L  their length
; Out:   mungResult(A6).L  the offset, or -1
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, The Toolbox Utilities, Munger
; Apple: Toolbox/Munger/Munger.a
;---------------------------------------------------------------------------------------------------
Munger:
        LINK.W    A6,#0
        MOVEM.L   D2-D7/A2-A4,-(SP)
        MOVEA.L   mungHandle(A6),A2
        MOVEA.L   A2,A0
        _GetHandleSize
        MOVE.L    D0,D5                     ; the size of the block
        MOVE.L    mungOffset(A6),D2
        MOVEA.L   mungP1(A6),A3
        MOVEA.L   mungP2(A6),A4
        MOVE.L    mungP1Len(A6),D3
        BEQ.S     MUNGER_NO_2               ; length 0: insert, and do not search
        BPL.S     MUNGER_OK
MUNGER_CONT_2:
        MOVE.L    D5,D3
        SUB.L     D2,D3                     ; negative, or past the end: the rest of the block
MUNGER_OK:
        MOVE.L    D5,D0
        SUB.L     D3,D0
        BLT.S     MUNGER_FOUND              ; longer than the block
        SUB.L     D2,D0
        BLT.S     MUNGER_CONT_2             ; it runs past the end
        MOVE.L    A3,D0
        BEQ.S     MUNGER_EMPTY              ; no pattern: the range at the offset is the match
        MOVE.L    (A2),D6
        MOVE.L    D5,D7
        ADD.L     D6,D7                     ; one past the last byte
        ADD.L     D2,D6                     ; the first byte to try
MUNGER_RETRY:
        MOVE.L    D3,D1
        MOVEA.L   D6,A0
        MOVEA.L   A3,A1
MUNGER_LOOP:
        CMP.L     D6,D7
        BCS.S     MUNGER_FOUND              ; this start is past the end
        CMPM.B    (A0)+,(A1)+
        BNE.S     MUNGER_NEXT
        SUBQ.L    #1,D1
        BNE.S     MUNGER_LOOP
        MOVE.L    D6,D2
        SUB.L     (A2),D2                   ; the offset of the match
        BRA.S     MUNGER_CONT_6
MUNGER_NEXT:
        ADDQ.L    #1,D6
        BRA.S     MUNGER_RETRY
MUNGER_FOUND:
        MOVEQ     #-1,D2
        BRA.S     ENTRY_5_CONT_13
MUNGER_CONT_6:
        MOVE.L    A4,D0
        BEQ.S     ENTRY_5_CONT_13           ; no new bytes: return the offset
MUNGER_EMPTY:
        MOVE.L    D5,D0
        SUB.L     D3,D0
        MOVE.L    D0,D5                     ; the size once the range is removed
        SUB.L     D2,D0                     ; the bytes that follow the range
        MOVEA.L   (A2),A1
        ADDA.L    D2,A1                     ; the start of the range
        MOVEA.L   A1,A0
        ADDA.L    D3,A0                     ; the first byte after it
        _BlockMove                          ; close the gap
        MOVEA.L   A2,A0
        MOVE.L    D5,D0
        _SetHandleSize
MUNGER_NO_2:
        MOVE.L    mungP2Len(A6),D4
        BEQ.S     ENTRY_5_CONT_13           ; nothing to insert
        MOVE.L    D5,D0
        ADD.L     D4,D0
        MOVEA.L   A2,A0
        _SetHandleSize
        BNE.S     ENTRY_5_CONT_13           ; no room: the new bytes are not written
        MOVEA.L   (A2),A1
        ADDA.L    D2,A1
        MOVEA.L   A1,A0
        ADDA.L    D4,A1                     ; the tail moves up by the new length
        MOVE.L    D5,D0
        SUB.L     D2,D0
        _BlockMove
        MOVEA.L   (A2),A1
        ADDA.L    D2,A1
        MOVEA.L   A4,A0
        MOVE.L    D4,D0
        _BlockMove                          ; the new bytes
ENTRY_5_CONT_13:
        MOVE.L    D2,mungResult(A6)
        MOVEM.L   (SP)+,D2-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$0018,SP                 ; the six long arguments
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; HandToHand                                                                                $00EEE8
;
; Makes a new handle and copies the source handle into it. The
; source address is read after NewHandle, which can move the block.
;
; In:    A0.L  the source handle
; Out:   A0.L  the new handle, or 0 when NewHandle fails
;        D0.W  0, or the error
; Uses:  D1, D2, A1
; Doc:   Inside Macintosh Vol II, The Memory Manager, HandToHand
; Apple: Toolbox/Munger/Munger.a
;---------------------------------------------------------------------------------------------------
HandToHand:
        MOVEA.L   A0,A1
        _GetHandleSize
        MOVE.L    D0,D1                     ; the number of bytes
        _NewHandle
        MOVEA.L   (A1),A1                   ; the source bytes, after the block may have moved
        BRA.S     PTRTOHAND_CONT
;---------------------------------------------------------------------------------------------------
; PtrToXHand                                                                                $00EEF4
;
; Gives an existing handle a new size and copies bytes into it.
;
; In:    D0.L  the number of bytes
;        A0.L  the bytes
;        A1.L  the destination handle
; Out:   A0.L  the destination handle
;        D0.W  0, or the error from SetHandleSize
; Uses:  D1, D2, A1
; Doc:   Inside Macintosh Vol II, The Memory Manager, PtrToXHand
; Apple: Toolbox/Munger/Munger.a
;---------------------------------------------------------------------------------------------------
PtrToXHand:
        EXG       A0,A1                     ; A0 is the handle, A1 the bytes
        MOVE.L    D0,D1
        _SetHandleSize
        BRA.S     PTRTOHAND_CONT
;---------------------------------------------------------------------------------------------------
; PtrToHand                                                                                 $00EEFC
;
; Makes a new handle and copies bytes into it.
;
; In:    D0.L  the number of bytes
;        A0.L  the bytes
; Out:   A0.L  the new handle, or 0 when NewHandle fails
;        D0.W  0, or the error
; Uses:  D1, D2, A1
; Doc:   Inside Macintosh Vol II, The Memory Manager, PtrToHand
; Apple: Toolbox/Munger/Munger.a
;---------------------------------------------------------------------------------------------------
PtrToHand:
        MOVEA.L   A0,A1
        MOVE.L    D0,D1
        _NewHandle
;---------------------------------------------------------------------------------------------------
; PTRTOHAND_CONT                                                                            $00EF02
;
; Copies to the start of the destination when the memory call
; returned no error. PTRTOHAND_CONT_2 copies at the offset in D2.
;
; In:    Z from NewHandle or SetHandleSize
;        D1.L  the number of bytes. D2.L  the offset, at CONT_2
;        A0.L  the destination handle. A1.L  the bytes
; Out:   A0.L  the destination handle. D0.W  0, or the error
; Uses:  D0, D2, A1
;---------------------------------------------------------------------------------------------------
PTRTOHAND_CONT:
        BNE.S     PTRTOHAND_ERR             ; the memory call failed
        MOVEQ     #0,D2                     ; the start of the block
PTRTOHAND_CONT_2:
        MOVE.L    A0,-(SP)
        MOVEA.L   (A0),A0
        ADDA.L    D2,A0                     ; the destination byte
        EXG       A0,A1
        MOVE.L    D1,D0
        _BlockMove
        MOVEA.L   (SP)+,A0
PTRTOHAND_ERR:
        RTS
;---------------------------------------------------------------------------------------------------
; HandAndHand                                                                               $00EF16
;
; Appends one handle to another. The source address is read before
; the destination grows.
;
; In:    A0.L  the source handle
;        A1.L  the destination handle
; Out:   A0.L  the destination handle
;        D0.W  0, or the error from SetHandleSize
; Uses:  D1, D2, A1
; Doc:   Inside Macintosh Vol II, The Memory Manager, HandAndHand
; Apple: Toolbox/Munger/Munger.a
;---------------------------------------------------------------------------------------------------
HandAndHand:
        _GetHandleSize
        MOVEA.L   (A0),A0                   ; the source bytes
;---------------------------------------------------------------------------------------------------
; PtrAndHand                                                                                $00EF1A
;
; Appends bytes to a handle.
;
; In:    D0.L  the number of bytes
;        A0.L  the bytes
;        A1.L  the destination handle
; Out:   A0.L  the destination handle
;        D0.W  0, or the error from SetHandleSize
; Uses:  D1, D2, A1
; Doc:   Inside Macintosh Vol II, The Memory Manager, PtrAndHand
; Apple: Toolbox/Munger/Munger.a
;---------------------------------------------------------------------------------------------------
PtrAndHand:
        MOVE.L    D0,D1
        EXG       A1,A0                     ; A0 is the handle, A1 the bytes
        _GetHandleSize
        MOVE.L    D0,D2                     ; the old size is the offset
        ADD.L     D1,D0
        _SetHandleSize
        BNE.S     PTRTOHAND_ERR
        BRA.S     PTRTOHAND_CONT_2
