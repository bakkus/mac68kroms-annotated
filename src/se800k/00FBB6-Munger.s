; 00FBB6-Munger.s
; Munger, copies of handles, MacApp method calls and fixed-point numbers (Toolbox/Munger/Munger.a)
; $00FBB6-$01021C
;
; This module has 4 groups of small routines. Each routine for a program is a trap. The groups do
; not use each other.
;
; MUNGER finds a pattern (ptr1, len1) in the block of a handle and puts other bytes (ptr2, len2) in
; its position. TextEdit, the Menu Manager and the Dialog Manager use it to change text and lists.
; A 0 in an argument changes the work. MungeGuts examines them in this order:
;
;     len1 = 0    put the new bytes in at the offset
;     ptr1 = 0    do not look for a pattern: replace the len1 bytes at the offset
;     ptr2 = 0    only find the pattern. The result is its offset
;     len2 = 0    remove the pattern, or the bytes at the offset
;
; The result is the offset after the new bytes, or -1 if the pattern is not there. It does not tell
; that there was no memory for the change. XMunger does the same in a block with free bytes at its
; end. Read MungeGuts, which finds the pattern, and then MungeTryDelete, which moves the bytes.
;
; COPIES OF HANDLES. The 5 routines are different only in their source and destination:
;
;     HandToHand     from a handle     to a new handle
;     PtrToHand      from an address   to a new handle
;     PtrToXHand     from an address   to a handle of the caller, in place of its data
;     HandAndHand    from a handle     to the end of a different handle
;     PtrAndHand     from an address   to the end of a handle
;
; Each routine first gets the memory, which can move blocks, and then copies in clone2Common.
; The routines with a handle as the source read its address only after that. If the source is an
; address in a relocatable block, the caller must lock this block.
;
; METHODDISPATCH calls a method of an object for programs of the MacApp library. A table after the
; trap word has the classes that have the method. The first entry is a cache for the last class.
;
; NUMBERS. The last group calculates with these formats:
;
;     Fixed      32 bits    16 bits for the integer, 16 bits for the fraction
;     Fract      32 bits    2 bits for the integer, 30 bits for the fraction
;     Extended   80 bits    the floating-point format of SANE
;
; QuickDraw and the Font Manager use FixMul and FixRatio. The routines that start with
; StdEntry change only A0. The multiply and divide routines work on positive numbers, keep the sign
; in D6, and put it back at the end.
; FixMul has the multiply code for LongMul and FracMul too, and D5 tells it which bits of the
; product are the result. FixDiv has the divide code for FracDiv. FracSin, FracCos and FixATan2
; use FracMul to calculate their result.
; Most results are the nearest value, but FixRatio cuts off the bits after its result. After an
; overflow, most of the routines give the largest value with the correct sign, $7FFFFFFF or
; $80000000.
;
; FAULTS. MethodDispatch, Munger, FracMul, FixDiv, FixRatio and FixATan2 have faults.

;---------------------------------------------------------------------------------------------------
; Munger                                                                                    $00FBB6
;
; Finds bytes in the block of a handle and puts other bytes in their place. With a zero for some
; arguments, it only finds, adds or removes bytes. This entry only prepares the frame. MungeGuts
; does the work.
;
; FUNCTION Munger(h: Handle; offset: LONGINT; ptr1: Ptr; len1: LONGINT; ptr2: Ptr; len2: LONGINT):
; LONGINT
;
; In:    24(SP).L  the handle
;        20(SP).L  the offset where the routine starts to look
;        16(SP).L  address of the pattern, or 0: do not look for it
;        12(SP).L  length of the pattern, 0: only put bytes in, negative: all bytes to the end
;        8(SP).L  address of the new bytes, or 0: only find. With no pattern address or length 0,
;        0 does not stop the change: the range at the offset gets the new bytes or goes away
;        4(SP).L  length of the new bytes, 0: remove the pattern
; Out:   28(SP).L  the offset after the new bytes, or of the pattern if ptr2 is 0. It is -1 if the
;        routine does not find the pattern.
; Uses:  D0, D1, A0, A1
; Name:  Apple, Munger.a:129
; Apple: Toolbox/Munger/Munger.a:129-150
; Map:   DMGREND, BYTES and MUNGER
;---------------------------------------------------------------------------------------------------
Munger:
DMGREND:
BYTES:
        LINK.W    A6,#-mungPhysical
        MOVEM.L   D2-D7/A2-A4,-(SP)
        MOVEA.L   mungHandle(A6),A2             ; A2 = the handle, for all routines below
        MOVEA.L   A2,A0
        _GetHandleSize
        MOVE.L    D0,D5                         ; D5 = number of bytes in use: the full block
        MOVE.L    D0,-mungPhysical(A6)
        CLR.L     -mungSloppy(A6)               ; no free bytes: the block always gets its accurate size
        BSR.S     MungeGuts
        MOVE.L    D2,mungResult(A6)
        MOVEQ     #$18,D1                       ; bytes of arguments: 6 longs
MungeBye:
        ; The same exit. D1 is the number of argument bytes that it removes.
        MOVEM.L   (SP)+,D2-D7/A2-A4             ; XMunger also ends here, with 32 in D1
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    D1,SP                         ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; XMunger                                                                                   $00FBE4
;
; Does the same work as Munger on a block that has free bytes at its end. The caller gives the
; number of bytes in use and the number of free bytes. Thus the block does not change its size at
; each call. No code in this ROM calls it. TextEdit uses Munger.
;
; FUNCTION XMunger(logical, slop: LONGINT; h: Handle; offset: LONGINT; ptr1: Ptr; len1: LONGINT;
; ptr2: Ptr; len2: LONGINT): LONGINT
;
; In:    32(SP).L  number of bytes in use
;        28(SP).L  number of free bytes
;        4(SP) to 24(SP)  the same six arguments as for Munger
; Out:   36(SP).L  the same result as from Munger
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/Munger/Munger.a:152-177
;---------------------------------------------------------------------------------------------------
XMunger:
        LINK.W    A6,#-mungPhysical
        MOVEM.L   D2-D7/A2-A4,-(SP)
        MOVEA.L   mungHandle(A6),A2
        MOVEA.L   A2,A0
        _GetHandleSize
        MOVE.L    D0,-mungPhysical(A6)          ; size of the block
        MOVE.L    xmungLogical(A6),D5           ; D5 = number of bytes in use
        MOVE.L    xmungSlop(A6),-mungSloppy(A6)
        BSR.S     MungeGuts
        MOVE.L    D2,xmungResult(A6)
        MOVEQ     #$20,D1                       ; bytes of arguments: 8 longs
        BRA.S     MungeBye

;---------------------------------------------------------------------------------------------------
; MungeGuts                                                                                 $00FC0C
;
; Does the work of Munger and XMunger: finds the pattern, then goes to the part that adds, removes
; or replaces.
;
; If fewer bytes than the pattern length stay after the offset, the routine makes the pattern
; shorter and continues. Thus the first bytes of a pattern at the end of the block are sufficient.
;
; There are 2 faults. The routine does not examine if the offset is in the block. With pattern
; length 0, the new bytes then go to memory after the block. The compare loop counts with DBF, which
; uses only 16 bits. For a pattern of more than 65536 bytes, the loop compares only a part of it.
;
; In:    D5.L  number of bytes in use
;        A2.L  the handle
;        A6    the frame of Munger or XMunger
; Out:   D2.L  the result for the caller
; Uses:  D0-D7, A0, A1, A3, A4
; Name:  Apple, Munger.a:191
; Apple: Toolbox/Munger/Munger.a:191-259
;---------------------------------------------------------------------------------------------------
MungeGuts:
        MOVE.L    mungOffset(A6),D2             ; D2 = offset
        MOVEA.L   mungP1(A6),A3                 ; A3 = pattern
        MOVEA.L   mungP2(A6),A4                 ; A4 = new bytes
        MOVE.L    mungP1Len(A6),D3              ; D3 = length of the pattern
        BEQ.W     mungeInsert                   ; length 0: only put bytes in
        BPL.S     MungeGuts.checkLength         ; a usual length
MungeGuts.toEnd:
        MOVE.L    D5,D3                         ; length = all bytes from the offset to the end
        SUB.L     D2,D3
MungeGuts.checkLength:
        MOVE.L    D5,D0
        SUB.L     D3,D0
        BLT.S     MungeGuts.notFound            ; pattern longer than the data: not found
        SUB.L     D2,D0
        BLT.S     MungeGuts.toEnd               ; pattern goes after the end: make it shorter
        MOVE.L    A3,D0
        BEQ.S     mungeDelete                   ; no pattern: replace the range at the offset
        ; D6 = first address to examine, D7 = last address where the pattern fits. There is no trap
        ; in the loop, thus the block does not move.
        MOVE.L    (A2),D6
        MOVE.L    D5,D7
        SUB.L     D3,D7
        ADD.L     D6,D7
        ADD.L     D2,D6
MungeGuts.nextPlace:
        MOVE.L    D3,D1
        SUBQ.L    #1,D1                         ; DBF counts to -1
        MOVEA.L   D6,A0
        MOVEA.L   A3,A1
MungeGuts.nextByte:
        CMP.L     D6,D7
        BCS.S     MungeGuts.notFound            ; after the last place: not found
        CMPM.B    (A0)+,(A1)+
        BNE.S     MungeGuts.differ              ; not equal: try the next address
        DBF       D1,MungeGuts.nextByte
        MOVE.L    D6,D2                         ; found: D2 = its offset in the block
        SUB.L     (A2),D2
        BRA.S     MungeTryDelete
MungeGuts.differ:
        ADDQ.L    #1,D6
        BRA.S     MungeGuts.nextPlace
MungeGuts.notFound:
        MOVEQ     #-1,D2
        BRA.S     mungeGoHome

;---------------------------------------------------------------------------------------------------
; bm                                                                                        $00FC60
;
; Copies bytes for Munger. It copies 0 or 1 bytes without a trap, and calls _BlockMove only for
; more. The cause, in the source of Apple: TextEdit makes many small moves.
;
; In:    D0.L  number of bytes
;        A0.L  source
;        A1.L  destination
; Out:   D0.W  0, or the result of _BlockMove
;        Z     set: no error
; Uses:  D0
; Name:  Apple, Munger.a:264
; Apple: Toolbox/Munger/Munger.a:264-277
;---------------------------------------------------------------------------------------------------
bm:
        CMPA.L    A0,A1
        BEQ.S     mungeZeroErr                  ; same address: no work
        SUBQ.L    #1,D0
        BLE.S     bm.small                      ; 1 byte or less
        ADDQ.L    #1,D0                         ; the full count again
        _BlockMove
        RTS
bm.small:
        BLT.S     mungeZeroErr                  ; 0 or less: no work
        MOVE.B    (A0),(A1)
mungeZeroErr:
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; shs                                                                                       $00FC76
;
; Sets the size of the block for Munger, but only if it is necessary. A block that is too large by
; no more than the free bytes stays as it is. A block that must change gets the free bytes added to
; its new size.
;
; In:    D0.L  the number of bytes that the data needs
;        A0.L  the handle
;        A6    the frame of Munger or XMunger
; Out:   D0.W  0, or the error from _SetHandleSize
;        Z     set: no error
; Uses:  D0
; Name:  Apple, Munger.a:284
; Apple: Toolbox/Munger/Munger.a:284-299
;---------------------------------------------------------------------------------------------------
shs:
        MOVE.L    D0,-(SP)
        SUB.L     -mungPhysical(A6),D0
        BEQ.S     shs.keep                      ; same size
        BGT.S     shs.setSize                   ; the data does not fit
        NEG.L     D0
        CMP.L     -mungSloppy(A6),D0
        BGT.S     shs.setSize                   ; more free bytes than permitted: make it smaller
shs.keep:
        ADDQ.W    #4,SP
        BRA.S     mungeZeroErr                  ; no error
shs.setSize:
        MOVE.L    (SP)+,D0
        ADD.L     -mungSloppy(A6),D0            ; free bytes for the next calls
        _SetHandleSize
        RTS

;---------------------------------------------------------------------------------------------------
; MungeTryDelete                                                                            $00FC96
;
; Changes the block when MungeGuts has the offset. Part 1 removes a range. Part 2 adds bytes. Part 3
; replaces a range with bytes of a different length. The order of the steps keeps the data safe. A
; block that gets larger first gets its new size. A block that gets smaller first moves its data.
;
; If there is no memory, the block does not change. D2 then still holds the offset, and the caller
; of Munger does not see the error in the result.
;
; In:    D2.L  offset of the range
;        D3.L  length of the range
;        D5.L  number of bytes in use
;        A2.L  the handle
;        A4.L  address of the new bytes, 0: change no data. A range without pattern address
;        comes in at mungeDelete, after this test
;        A6    the frame of Munger or XMunger
; Out:   D2.L  the offset after the new bytes
; Uses:  D0, D1, D2, D4, D5, A0, A1
; Name:  Apple, Munger.a:306 (tryDelete)
; Apple: Toolbox/Munger/Munger.a:306-401
;---------------------------------------------------------------------------------------------------
MungeTryDelete:
        MOVE.L    A4,D0
        BEQ.S     mungeGoHome                   ; only a search: go home
mungeDelete:
        MOVE.L    mungP2Len(A6),D4              ; D4 = length of the new bytes
        BNE.S     MungeTryDelete.replace        ; replace the range
        ; Remove the range: move the bytes after it down, then make the block smaller.
        MOVE.L    D5,D0
        SUB.L     D3,D0
        MOVE.L    D0,D5                         ; D5 = new length
        SUB.L     D2,D0                         ; number of bytes after the range
        MOVEA.L   (A2),A1
        ADDA.L    D2,A1                         ; destination: the start of the range
        MOVEA.L   A1,A0
        ADDA.L    D3,A0                         ; source: the end of the range
        BSR.S     bm
        MOVEA.L   A2,A0
        MOVE.L    D5,D0
        BSR.S     shs                           ; its result does not go to the caller
mungeGoHome:
        BRA.S     MungeTryDelete.goHome
mungeInsert:
        ; Insert: make the block larger, then move the bytes after the offset up.
        MOVE.L    mungP2Len(A6),D4
        BEQ.S     MungeTryDelete.goHome         ; no new bytes
        MOVE.L    D5,D0
        ADD.L     D4,D0
        MOVEA.L   A2,A0
        BSR.S     shs
        BNE.S     MungeTryDelete.goHome         ; no memory
        MOVEA.L   (A2),A1                       ; read the address again: the block can be at a new position
        ADDA.L    D2,A1
        MOVEA.L   A1,A0
        ADDA.L    D4,A1
        MOVE.L    D5,D0
        SUB.L     D2,D0                         ; number of bytes after the offset
        BSR.S     bm
        ; Copy the new bytes into the space. A replacement also comes here.
MungeTryDelete.putNew:
        MOVEA.L   (A2),A1
        ADDA.L    D2,A1
        MOVEA.L   A4,A0
        MOVE.L    D4,D0
        BSR.W     bm
        ADD.L     D4,D2                         ; result: the offset after the new bytes
MungeTryDelete.goHome:
        RTS
        ; Replace a range by a longer or shorter one. D1 = change of the length.
MungeTryDelete.replace:
        MOVE.L    D4,D1
        SUB.L     D3,D1
        BEQ.S     MungeTryDelete.putNew         ; same length: only copy
        BGT.S     MungeTryDelete.resize         ; longer: get the memory first
        BSR.S     MoveTail                      ; shorter: move the tail down first
MungeTryDelete.resize:
        MOVEA.L   A2,A0
        MOVE.L    D5,D0
        ADD.L     D1,D0
        BSR.W     shs
        BNE.S     MungeTryDelete.goHome         ; no memory
        TST.L     D1
        BMI.S     MungeTryDelete.putNew         ; shorter: the tail is already in its position
        BSR.S     MoveTail                      ; longer: now there is space for the tail
        BRA.S     MungeTryDelete.putNew

;---------------------------------------------------------------------------------------------------
; MoveTail                                                                                  $00FD06
;
; Moves the bytes after the initial range to the position after the new range. It ends in bm.
;
; In:    D2.L  offset of the range
;        D3.L  initial length
;        D4.L  new length
;        D5.L  number of bytes in use before the change
;        A2.L  the handle
; Out:   none
; Uses:  D0, A0, A1
; Name:  Apple, Munger.a:402
; Apple: Toolbox/Munger/Munger.a:402-414
;---------------------------------------------------------------------------------------------------
MoveTail:
        MOVEA.L   (A2),A1
        ADDA.L    D2,A1
        MOVEA.L   A1,A0
        ADDA.L    D3,A0                         ; source: after the initial range
        ADDA.L    D4,A1                         ; destination: after the new range
        MOVE.L    D5,D0
        SUB.L     D3,D0
        SUB.L     D2,D0                         ; number of bytes after the initial range
        BRA.W     bm

;---------------------------------------------------------------------------------------------------
; HandToHand                                                                                $00FD1A
;
; Makes a new block with a copy of the data of a handle. The source cannot be purged during the
; copy, and gets its initial state flags back at the end.
;
; In:    A0.L  the source handle
; Out:   D0.W  0, or an error code
;        A0.L  the new handle
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/Munger/Munger.a:438-462
;---------------------------------------------------------------------------------------------------
HandToHand:
        _HGetState
        MOVE.B    D0,-(SP)                      ; keep the state flags for the exit
        MOVE.L    A0,-(SP)
        _HNoPurge
        MOVEA.L   A0,A1
        _GetHandleSize
        TST.L     D0                            ; a size is a long: the flags of the trap are only for a word
        BMI.S     handRest                      ; error, for example a purged handle
        MOVE.L    D0,D1
        _NewHandle
        ; The address comes from the handle only at this step, because _NewHandle can move the
        ; source. MOVEA and BSR keep the flags from _NewHandle for the test in cloneCommon.
        MOVEA.L   (A1),A1
        BSR.S     cloneCommon
handRest:
        ; The same exit of HandToHand and HandAndHand. It gives the source its state flags again,
        ; and keeps the result in D1 and A1.
        MOVE.L    D0,D1
        MOVEA.L   A0,A1
        MOVEA.L   (SP)+,A0
        MOVE.B    (SP)+,D0                      ; the initial state flags
        _HSetState
        MOVE.L    D1,D0
        MOVEA.L   A1,A0
        RTS

;---------------------------------------------------------------------------------------------------
; PtrToXHand                                                                                $00FD42
;
; Copies bytes into a block that already exists, and gives the block the size of the data.
;
; In:    D0.L  number of bytes
;        A0.L  address of the bytes
;        A1.L  the destination handle
; Out:   D0.W  0, or an error code
;        A0.L  the destination handle
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/Munger/Munger.a:464-468
;---------------------------------------------------------------------------------------------------
PtrToXHand:
        EXG       A0,A1                         ; A0 = the handle, A1 = the bytes
        MOVE.L    D0,D1
        _SetHandleSize                          ; the flags show the error in cloneCommon
        BRA.S     cloneCommon

;---------------------------------------------------------------------------------------------------
; PtrToHand                                                                                 $00FD4A
;
; Makes a new block with a copy of some bytes. It continues in cloneCommon.
;
; In:    D0.L  number of bytes
;        A0.L  address of the bytes
; Out:   D0.W  0, or an error code
;        A0.L  the new handle
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/Munger/Munger.a:469-472
;---------------------------------------------------------------------------------------------------
PtrToHand:
        MOVEA.L   A0,A1
        MOVE.L    D0,D1
        _NewHandle                              ; the flags show the error in cloneCommon

;---------------------------------------------------------------------------------------------------
; cloneCommon                                                                               $00FD50
;
; Copies the bytes to the start of the destination block, if the memory call before it had no error.
;
; In:    Z     clear: the memory call had an error, D0 has its code
;        D0.W  the error code
;        D1.L  number of bytes
;        A0.L  the destination handle
;        A1.L  address of the bytes
; Out:   D0.W  0, or the error code
;        A0.L  the destination handle
; Uses:  D0, D2, A1
; Name:  Apple, Munger.a:477
; Apple: Toolbox/Munger/Munger.a:477-479
;---------------------------------------------------------------------------------------------------
cloneCommon:
        BNE.S     cloneNoRoom                   ; no memory
        MOVEQ     #0,D2                         ; offset 0: the start of the block

;---------------------------------------------------------------------------------------------------
; clone2Common                                                                              $00FD54
;
; Copies bytes into a block at an offset. All the copy routines here end in it.
;
; In:    D1.L  number of bytes
;        D2.L  offset in the destination block
;        A0.L  the destination handle
;        A1.L  address of the bytes
; Out:   D0.W  0, the result of _BlockMove
;        A0.L  the destination handle
; Uses:  D0, A1
; Name:  Apple, Munger.a:480
; Apple: Toolbox/Munger/Munger.a:480-490
;---------------------------------------------------------------------------------------------------
clone2Common:
        MOVE.L    A0,-(SP)
        MOVEA.L   (A0),A0
        ADDA.L    D2,A0
        EXG       A0,A1                         ; A0 = source, A1 = destination
        MOVE.L    D1,D0
        _BlockMove
        MOVEA.L   (SP)+,A0
cloneNoRoom:
        RTS

;---------------------------------------------------------------------------------------------------
; HandAndHand                                                                               $00FD64
;
; Adds the data of one handle to the end of the block of a different handle. The source cannot be
; purged during the work.
;
; The exit is the one of HandToHand. It puts back the source flags. If the source has an error, A0
; is the source handle at the end, not the destination.
;
; In:    A0.L  the source handle
;        A1.L  the destination handle
; Out:   D0.W  0, or an error code
;        A0.L  the destination handle
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/Munger/Munger.a:494-518
;---------------------------------------------------------------------------------------------------
HandAndHand:
        _HGetState
        MOVE.B    D0,-(SP)                      ; keep the state flags for the exit
        MOVE.L    A0,-(SP)
        _HNoPurge
        _GetHandleSize
        TST.L     D0                            ; a long test, as in HandToHand
        BMI.S     handRest                      ; error in the source
        MOVE.L    D0,D1                         ; D1 = number of bytes to add
        EXG       A1,A0
        _GetHandleSize
        MOVE.L    D0,D2                         ; D2 = initial length = offset of the copy
        BMI.S     handRest                      ; error in the destination
        ADD.L     D1,D0
        _SetHandleSize
        BNE.S     handRest                      ; no memory
        MOVEA.L   (A1),A1                       ; read the address after the calls that move memory
        BSR.S     clone2Common
        BRA.S     handRest

;---------------------------------------------------------------------------------------------------
; PtrAndHand                                                                                $00FD88
;
; Adds bytes to the end of the block of a handle. The routine does not test the result of
; _GetHandleSize, as HandAndHand does.
;
; In:    D0.L  number of bytes
;        A0.L  address of the bytes. The block that holds them must be locked, if they are in a
;        block that can move.
;        A1.L  the destination handle
; Out:   D0.W  0, or an error code
;        A0.L  the destination handle
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/Munger/Munger.a:520-529
;---------------------------------------------------------------------------------------------------
PtrAndHand:
        MOVE.L    D0,D1
        EXG       A1,A0                         ; A0 = the destination handle
        _GetHandleSize
        MOVE.L    D0,D2                         ; D2 = initial length = offset of the copy
        ADD.L     D1,D0
        _SetHandleSize
        BNE.S     cloneNoRoom                   ; no memory
        BRA.S     clone2Common

;---------------------------------------------------------------------------------------------------
; MethodDispatch                                                                            $00FD98
;
; Calls the correct method of an object, for programs of the MacApp library. Trap $A9F8. A method
; table follows the trap word. The dispatcher puts the address after the trap word on the stack.
; This routine takes that address as the address of the table. The routine jumps to the method
; of the class of the object, or to the method of the nearest superclass that has one.
;
; The table starts with a count word. Then comes one entry that is a cache: the class of the last
; call and its method. The other entries follow, with the class number and the method offset of each
; implementation. The class numbers go from high to low. A superclass has a lower number, so the
; search continues from the same position in the table and does not start again.
;
; If bit 0 of a method offset is 0, the offset is relative to A5: an entry of the jump table. If it
; is 1, the offset is relative to the offset word. The second form has a fault. The routine copies
; the offset into the cache without a change, and at the next call it adds it to the cache address.
; The result is a different address from the first call. No table that we found has bit 0
; set.
;
; Some programs of MacApp do not use the trap word. They get the address of this routine, and each
; table starts with a JSR that goes to it. They do this only if the machine type of SysEnvirons is
; env512KE or envMacPlus. On the SE they use a copy of the routine that is in the program.
;
; In:    0(SP).L  address of the method table. The routine removes it.
;        4(SP).L  return address for the method
;        8(SP).L  handle of the object. Its first word is the class number.
;        MASuperTab  handle to a table with the superclass of each class, 0 = none
;        MAErrProc  routine for a method that does not exist
; Out:   none. The method gets the stack with its return address and the object.
; Uses:  D0-D2, A0, A1, and what the method or the routine in MAErrProc changes
; Apple: Toolbox/Munger/Munger.a:541-586
;---------------------------------------------------------------------------------------------------
MethodDispatch:
        MOVEA.L   (SP)+,A0                      ; A0 = the method table
        MOVEA.L   4(SP),A1
        MOVEA.L   (A1),A1
        MOVE.W    (A1),D0                       ; D0 = class of the object
        MOVE.W    (A0)+,D1                      ; D1 = number of implementations - 1
        CMP.W     (A0),D0                       ; A0 = the cache entry
        BNE.S     MethodDispatch.search         ; a different class from the last call
MethodDispatch.jumpMethod:
        MOVE.W    mtOffset(A0),D0
        BCLR      #0,D0                         ; bit 0 selects the base
        BNE.S     MethodDispatch.relative
        JMP       0(A5,D0.W)                    ; relative to A5: the jump table
MethodDispatch.relative:
        JMP       mtOffset(A0,D0.W)             ; relative to the offset word
        ; Not in the cache. Examine the entries until one has the class number, or a lower one.
MethodDispatch.search:
        MOVE.W    D0,(A0)                       ; the cache gets the class here, its method after that
        MOVE.L    A0,D2                         ; D2 = address of the cache entry
MethodDispatch.nextEntry:
        ADDQ.L    #4,A0
        CMP.W     (A0),D0
        DBCC      D1,MethodDispatch.nextEntry   ; DBCC stops when the class is not lower than the entry
        BEQ.S     MethodDispatch.found          ; the class has its own method
        MOVEA.L   MASuperTab,A1
        MOVEA.L   (A1),A1
        BRA.S     MethodDispatch.superclass
        ; Continue the search with the superclass. At the end of the table D1 is -1, and the DBCC
        ; then goes on after the end of the table. The tables of the programs that use this
        ; routine have a class number of 0 there, and it stops this loop.
MethodDispatch.nextSuper:
        ADDQ.L    #4,A0
MethodDispatch.compareSuper:
        CMP.W     (A0),D0
        DBCC      D1,MethodDispatch.nextSuper
        BEQ.S     MethodDispatch.found
MethodDispatch.superclass:
        MOVE.W    0(A1,D0.W),D0                 ; D0 = superclass. The class number is the byte offset
        BNE.S     MethodDispatch.compareSuper   ; 0: no more superclasses
        ; No class has the method. Clear the cache entry and go to the error routine.
        MOVEA.L   D2,A1
        CLR.L     (A1)
        MOVEA.L   MAErrProc,A1
        JMP       (A1)
MethodDispatch.found:
        MOVEA.L   D2,A1
        MOVE.W    mtOffset(A0),mtOffset(A1)     ; the cache gets the method
        BRA.S     MethodDispatch.jumpMethod

;---------------------------------------------------------------------------------------------------
; LongMul                                                                                   $00FDF4
;
; Multiplies 2 signed longs and gives the full product of 64 bits. It uses the multiply code of
; FixMul, with D5 = 1 as a flag for "no scale".
;
; PROCEDURE LongMul(a, b: LONGINT; VAR dest: Int64Bit)
;
; In:    12(SP).L  a
;        8(SP).L  b
;        4(SP).L  address for the product, 8 bytes
; Out:   the product, high long first
; Uses:  A0
; Apple: Toolbox/Munger/Munger.a:708-731 (the 1994 code uses MULS.L of the 68020)
;---------------------------------------------------------------------------------------------------
LongMul:
        BSR.W     StdEntry
        MOVEQ     #1,D5                         ; flag: LongMul
        MOVEM.L   lmlArgs(A6),D1-D2             ; the arguments, 4 bytes higher than in the other routines
        BSR.W     fixArg1
        BRA.S     mulLongs
longMulStore:
        ; FixMul comes back here with the size of the product in D0 and D4.
        TST.B     D6
        BPL.S     LongMul.store                 ; the signs of a and b are the same
        NEG.L     D4
        NEGX.L    D0
LongMul.store:
        MOVEA.L   lmlDest(A6),A0                ; address for the product
        MOVE.L    D0,(A0)+
        MOVE.L    D4,(A0)
        MOVE.W    #$C,fxmRemove(A6)             ; number of argument bytes to remove
        BRA.W     fixExit

;---------------------------------------------------------------------------------------------------
; FracMul                                                                                   $00FE20
;
; Multiplies 2 Fract numbers. A Fract has 2 integer bits and 30 fraction bits. Thus the product has
; 60 fraction bits, and a shift of 2 to the left puts the result in the high long. The work is in
; FixMul, with D5 = -1 as the flag.
;
; FUNCTION FracMul(x, y: Fract): Fract
;
; In:    8(SP).L  x
;        4(SP).L  y
; Out:   12(SP).L  the product, with the largest value of the correct sign at an overflow
; Uses:  A0
; Apple: Toolbox/Munger/Munger.a:740-742 and 756-821 (the 1994 code is different)
;---------------------------------------------------------------------------------------------------
FracMul:
        BSR.W     StdEntry
        MOVEQ     #-1,D5                        ; flag: FracMul
        BRA.S     mulCommon

;---------------------------------------------------------------------------------------------------
; FixMul                                                                                    $00FE28
;
; Multiplies 2 Fixed numbers. This is also the multiply code of LongMul and FracMul. The 68000 can
; only multiply words, thus the routine adds 4 products of words to get 64 bits. It works on
; positive numbers and puts the sign back at the end.
;
; The result is the nearest value. At an overflow it is the largest value of the correct sign.
; FracMul has 1 fault here: -2 times -2 gives 0. The shift to the left removes the only bit of the
; product.
;
; FUNCTION FixMul(a, b: Fixed): Fixed
;
; In:    8(SP).L  a
;        4(SP).L  b
; Out:   12(SP).L  the product
; Uses:  A0
; Apple: Toolbox/Munger/Munger.a:747-829 (the 1994 code is different)
;---------------------------------------------------------------------------------------------------
FixMul:
        BSR.W     StdEntry
        MOVEQ     #0,D5                         ; flag: FixMul
mulCommon:
        BSR.W     fixArgs                       ; D1, D2 = sizes of the arguments, D6 = sign of the product
mulLongs:
        ; A fast procedure for an argument of $10000, the Fixed number 1. The product is the other
        ; argument, 16 bits to the left.
        MOVEQ     #1,D4
        SWAP      D4                            ; D4 = $10000
        CMP.L     D4,D1
        BNE.S     FixMul.notOne
        MOVE.L    D2,D1
        BRA.S     FixMul.byOne
FixMul.notOne:
        CMP.L     D4,D2
        BNE.S     FixMul.multiply
FixMul.byOne:
        MOVEQ     #0,D0                         ; D0 = high long, D4 = low long
        MOVEQ     #0,D4
        MOVE.W    D1,D4
        SWAP      D4
        SWAP      D1
        MOVE.W    D1,D0
        BRA.S     FixMul.product
        ; The 4 products of words. The high words are not larger than $8000, thus the sum of the 2
        ; middle products has no overflow.
FixMul.multiply:
        MOVE.W    D2,D4                         ; low * low
        MULU.W    D1,D4
        SWAP      D2
        MOVE.W    D2,D3                         ; high of D2 * low of D1
        MULU.W    D1,D3
        SWAP      D1
        MOVE.W    D2,D0                         ; high * high
        MULU.W    D1,D0
        SWAP      D2
        MULU.W    D1,D2                         ; low of D2 * high of D1
        ADD.L     D3,D2                         ; D2 = the 2 middle products
        ; Put the middle sum between the high and the low long: its low word goes to D3, its high
        ; word to D2.
        MOVEQ     #0,D3
        MOVE.W    D2,D3
        SWAP      D3
        MOVE.W    D3,D2
        SWAP      D2
        ADD.L     D3,D4
        ADDX.L    D2,D0                         ; the product is in D0 (high) and D4 (low)
        ; Select the bits of the result from the product.
FixMul.product:
        TST.L     D5
        BEQ.S     FixMul.middle                 ; FixMul
        BPL.S     longMulStore                  ; LongMul: all 64 bits
        ADD.L     D4,D4                         ; FracMul: shift 2 to the left
        ADDX.L    D0,D0
        ADD.L     D4,D4
        ADDX.L    D0,D0
        BRA.S     FixMul.round
FixMul.middle:
        SWAP      D0                            ; FixMul: the result is the middle 32 bits
        TST.W     D0
        BNE.S     fixOver                       ; the top word is not 0: overflow
        SWAP      D4
        MOVE.W    D4,D0
        ; Bit 31 of D4 is the first bit after the result. If it is 1, add 1 to the result.
FixMul.round:
        TST.L     D4
        BPL.S     fixPutSign
        ADDQ.L    #1,D0
        BCS.S     fixOver                       ; overflow from the addition
fixPutSign:
        ; Put the sign back. Bit 31 of the size must be 0.
        TST.L     D0
        BMI.S     fixOver                       ; too large
        TST.B     D6
        BEQ.S     twoParmExit                   ; positive
        NEG.L     D0
twoParmExit:
        ; The exit for routines with 2 arguments. They all write the number of argument bytes into
        ; the argument at 8(A6), and fixExit reads it there.
        MOVE.W    #8,fxmRemove(A6)              ; number of argument bytes to remove
        MOVE.L    D0,fxmResult2(A6)             ; the function result is above the 2 arguments
        BRA.S     fixExit

;---------------------------------------------------------------------------------------------------
; OneParmExit                                                                               $00FEAC
;
; The exit for the functions with 4 bytes of arguments: 1 long, or the 2 words of FixRatio. The last
; part, fixExit, is the end of all routines that start with StdEntry.
;
; In:    D0.L  the function result
;        A6    the frame from StdEntry
; Out:   the result in the space that the caller keeps for it
; Uses:  D0-D6, A0, A1, A6. All but A0 get the values that StdEntry saved
; Apple: Toolbox/Munger/Munger.a:849-863
;---------------------------------------------------------------------------------------------------
OneParmExit:
        MOVE.W    #4,fxmRemove(A6)              ; number of argument bytes to remove
        MOVE.L    D0,fxmResult1(A6)             ; the function result is above the argument
fixExit:
        MOVEM.L   (SP)+,D0-D6/A1                ; the registers from StdEntry
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; return address
        ; A special method: SP points to the argument that was at 8(A6). Its first word is the number of bytes
        ; to remove. No register is necessary for it.
        ADDA.W    (SP),SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; StdEntry                                                                                  $00FEC2
;
; Starts each function of this group. It makes the stack frame and saves the registers. Only A0
; changes for the caller.
;
; In:    4(SP)  the return address of the function. Its arguments are above it.
; Out:   A6    the frame. The last argument is at 8(A6).
; Uses:  A0, A6
; Name:  Apple, Munger.a:870
; Apple: Toolbox/Munger/Munger.a:866-874
;---------------------------------------------------------------------------------------------------
StdEntry:
        MOVEA.L   (SP)+,A0                      ; A0 = where the function continues
        LINK.W    A6,#0
        MOVEM.L   D0-D6/A1,-(SP)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; fixArgs                                                                                   $00FECE
;
; Reads the 2 arguments of a function, then continues in fixArg1.
;
; In:    A6    the frame from StdEntry
; Out:   D1.L  size of the last argument
;        D2.L  size of the first argument
;        D6.B  $FF if the signs are different, if not 0
; Uses:  D1, D2, D6
; Name:  Apple, Munger.a:882
; Apple: Toolbox/Munger/Munger.a:882-883
;
;---------------------------------------------------------------------------------------------------
fixArgs:
        MOVEM.L   fxmLast(A6),D1-D2

;---------------------------------------------------------------------------------------------------
; fixArg1                                                                                   $00FED4
;
; Makes 2 numbers positive and keeps the sign of their product or quotient.
;
; In:    D1.L, D2.L  2 signed numbers
; Out:   D1.L, D2.L  their sizes. The size of $80000000 stays $80000000, thus the callers use them
;        without a sign.
;        D6.B  $FF if the signs are different, if not 0
; Uses:  D1, D2, D6
; Apple: Toolbox/Munger/Munger.a:884-895
;---------------------------------------------------------------------------------------------------
fixArg1:
        TST.L     D1
        SMI       D6                            ; D6 = $FF if the number is negative
        BPL.S     fixArg1.testD2
        NEG.L     D1
fixArg1.testD2:
        TST.L     D2
        BPL.S     fixArg1.done
        NEG.L     D2
        NOT.B     D6                            ; the sign changes again
fixArg1.done:
        RTS

;---------------------------------------------------------------------------------------------------
; fixOver                                                                                   $00FEE6
;
; Gives the largest value as the result of a function with 2 arguments, after an overflow or a
; division by 0.
;
; In:    D6.B  $FF: negative result, 0: positive result
; Out:   the function result is $7FFFFFFF or $80000000
; Uses:  D0-D6, A0, A1, A6. All but A0 get the values that StdEntry saved
; Name:  Apple, Munger.a:902
; Apple: Toolbox/Munger/Munger.a:898-908
;---------------------------------------------------------------------------------------------------
fixOver:
        MOVEQ     #1,D0
        ROR.L     #1,D0                         ; D0 = $80000000
        TST.B     D6
        BNE.S     twoParmExit
        SUBQ.L    #1,D0                         ; D0 = $7FFFFFFF
        BRA.S     twoParmExit

;---------------------------------------------------------------------------------------------------
; FracDiv                                                                                   $00FEF2
;
; Divides 2 Fract numbers. The work is in FixDiv. Only the number of quotient bits is different.
;
; FUNCTION FracDiv(x, y: Fract): Fract
;
; In:    8(SP).L  x
;        4(SP).L  y
; Out:   12(SP).L  x / y, rounded. It is the largest value at an overflow or if y is 0.
; Uses:  A0
; Apple: Toolbox/Munger/Munger.a:927-930
;---------------------------------------------------------------------------------------------------
FracDiv:
        BSR.S     StdEntry
        MOVEQ     #$1F,D3                       ; bits: 1 integer, 30 fraction, 1 more, less 1 for DBF
        BRA.S     divCommon

;---------------------------------------------------------------------------------------------------
; FixDiv                                                                                    $00FEF8
;
; Divides 2 Fixed numbers, 1 bit at a time. First it shifts the 2 numbers to the left until bit 31
; of each is 1. This removes the steps that can only give 0 bits, and it shows most overflows before
; the division starts. If x / y is less than the last bit, 0 can replace the nearest value.
;
; FUNCTION FixDiv(x, y: Fixed): Fixed
;
; In:    8(SP).L  x
;        4(SP).L  y
; Out:   12(SP).L  x / y, rounded. It is the largest value at an overflow or if y is 0.
; Uses:  A0
; Apple: Toolbox/Munger/Munger.a:931-1017
;---------------------------------------------------------------------------------------------------
FixDiv:
        BSR.S     StdEntry
        MOVEQ     #$11,D3                       ; bits: 1 integer, 16 fraction, 1 more, less 1 for DBF
divCommon:
        BSR.S     fixArgs                       ; D1 = y, D2 = x, D6 = sign
        MOVEQ     #0,D0                         ; D0 = quotient
        TST.L     D1
        BNE.S     FixDiv.testY
        BRA.S     fixOver                       ; division by 0
        ; Shift y to the left until its bit 31 is 1. Each shift makes the quotient 1 bit longer.
FixDiv.shiftY:
        ADDQ.W    #1,D3
        ADD.L     D1,D1
FixDiv.testY:
        BPL.S     FixDiv.shiftY
        TST.L     D2
        BEQ.S     twoParmExit                   ; x is 0: the result is 0
        BRA.S     FixDiv.testX
        ; Shift x in the same procedure. Each shift makes the quotient 1 bit shorter.
FixDiv.shiftX:
        SUBQ.W    #1,D3
        ADD.L     D2,D2
FixDiv.testX:
        BPL.S     FixDiv.shiftX
        ; D3 + 1 is the number of quotient bits. One of them is the bit after the result.
        TST.W     D3
        BLE.S     twoParmExit                   ; no bit, or only the bit after the result: 0
        CMPI.W    #$20,D3
        BLT.S     FixDiv.compare                ; 32 bits or less: they fit in D0
        BGT.S     fixOver                       ; more than 33 bits: overflow
        ; There are 33 bits. They fit only if the first bit is 0, that is, if x is less than y.
        CMP.L     D1,D2
        BCS.S     FixDiv.count                  ; first bit is 0: start with the next bit
        BRA.S     fixOver
FixDiv.nextBit:
        ADD.L     D0,D0
        ADD.L     D2,D2
        BCS.S     FixDiv.one                    ; a 1 bit went out: x is larger than y
FixDiv.compare:
        CMP.L     D1,D2
        BCS.S     FixDiv.count                  ; quotient bit 0
FixDiv.one:
        SUB.L     D1,D2                         ; quotient bit 1
        ADDQ.W    #1,D0
FixDiv.count:
        DBF       D3,FixDiv.nextBit
        LSR.L     #1,D0                         ; the last bit tells if the result gets 1 more
        BCC.W     fixPutSign
        ADDQ.L    #1,D0                         ; add 1 to the result
        BRA.W     fixPutSign

;---------------------------------------------------------------------------------------------------
; FracSqrt                                                                                  $00FF48
;
; Calculates the square root of a Fract. The argument has no sign, and is from 0 to 4. The method is
; the usual one for work by hand, with 2 bits of the number for each bit of the root. Thus it uses
; only shifts, additions and subtractions.
;
; FUNCTION FracSqrt(x: Fract): Fract
;
; In:    4(SP).L  x, without a sign
; Out:   8(SP).L  the root, rounded
; Uses:  A0
; Apple: Toolbox/Munger/Munger.a:1019-1080
;---------------------------------------------------------------------------------------------------
FracSqrt:
        BSR.W     StdEntry
        MOVE.L    fxmLast(A6),D3                ; D2:D3 = the remainder of 64 bits
        MOVEQ     #0,D0                         ; D0 = the root
        MOVEQ     #1,D1                         ; D0:D1 = the number to subtract: the root, then the bits 01
        ROR.L     #2,D1
        MOVEQ     #0,D2
        MOVEQ     #$1F,D4                       ; 32 bits: the root and 1 last bit
        ; Try to subtract. If there is no borrow, the next root bit is 1. If there is one, put the
        ; number back.
FracSqrt.nextBit:
        SUB.L     D1,D3
        SUBX.L    D0,D2
        BCC.S     FracSqrt.rootBit              ; it fits
        ADD.L     D1,D3
        ADDX.L    D0,D2
        ; A special method: X is 0 for a root bit 1. Change X, and ADDX shifts the bit into the
        ; root.
FracSqrt.rootBit:
        EORI.B    #$10,CCR
        ADDX.L    D0,D0
        ADD.L     D3,D3                         ; the next 2 bits of x
        ADDX.L    D2,D2
        ADD.L     D3,D3
        ADDX.L    D2,D2
        DBF       D4,FracSqrt.nextBit
        LSR.L     #1,D0                         ; the last bit tells if the result gets 1 more
        BCC.W     OneParmExit
        ADDQ.L    #1,D0                         ; add 1 to the result
        BRA.W     OneParmExit

;---------------------------------------------------------------------------------------------------
; FixRatio                                                                                  $00FF82
;
; Divides 2 integers and gives a Fixed number. The result is not rounded. If the 2 numbers are
; equal, the result is 1, also for 0 / 0.
;
; -32768 / -1 is too large for a Fixed number. The routine does not test this, and the result is
; $80000000, which is negative.
;
; FUNCTION FixRatio(numer, denom: INTEGER): Fixed
;
; In:    6(SP).W  numer
;        4(SP).W  denom
; Out:   8(SP).L  the quotient. If the second number is 0: $7FFFFFFF, with the sign of the first
; Uses:  A0
; Apple: Toolbox/Munger/Munger.a:1087-1130 (the 1994 code is different)
;---------------------------------------------------------------------------------------------------
FixRatio:
        BSR.W     StdEntry
        MOVEM.W   fxmLast(A6),D1-D2             ; D1 = denom, D2 = numer, as longs
        CMP.W     D1,D2
        BEQ.S     FixRatio.one
        BSR.W     fixArg1                       ; make them positive, D6 = sign
        TST.L     D1
        BNE.S     FixRatio.divide
        MOVEQ     #-1,D0                        ; division by 0: $7FFFFFFF
        LSR.L     #1,D0
        BRA.S     FixRatio.putSign
FixRatio.divide:
        DIVS.W    D1,D2                         ; integer part
        MOVE.W    D2,D0
        SWAP      D0                            ; to the high word
        CLR.W     D2                            ; D2 = the remainder * 65536
        DIVU.W    D1,D2                         ; fraction part
        MOVE.W    D2,D0
FixRatio.putSign:
        TST.B     D6
        BEQ.S     FixRatio.exit
        NEG.L     D0
FixRatio.exit:
        BRA.W     OneParmExit                   ; 4 bytes of arguments, as 1 long
FixRatio.one:
        MOVEQ     #1,D0                         ; D0 = $10000, the Fixed number 1
        SWAP      D0
        BRA.W     OneParmExit

;---------------------------------------------------------------------------------------------------
; LoWord                                                                                    $00FFBC
;
; Gives the low word of a long.
;
; FUNCTION LoWord(x: LONGINT): INTEGER
;
; In:    4(SP).L  x
; Out:   8(SP).W  the low word
; Uses:  none
; Apple: Toolbox/Munger/Munger.a:1140-1143
;
;---------------------------------------------------------------------------------------------------
LoWord:
        MOVE.W    6(SP),8(SP)
        BRA.S     wordExit

;---------------------------------------------------------------------------------------------------
; HiWord                                                                                    $00FFC4
;
; Gives the high word of a long.
;
; FUNCTION HiWord(x: LONGINT): INTEGER
;
; In:    4(SP).L  x
; Out:   8(SP).W  the high word
; Uses:  none
; Apple: Toolbox/Munger/Munger.a:1147-1156
;---------------------------------------------------------------------------------------------------
HiWord:
        MOVE.W    4(SP),8(SP)
wordExit:
        MOVE.L    (SP)+,(SP)                    ; the return address replaces x
        RTS

;---------------------------------------------------------------------------------------------------
; FixRound                                                                                  $00FFCE
;
; Changes a Fixed number into the nearest integer. A fraction of 0.5 goes away from 0: 1.5 gives 2,
; and -1.5 gives -2. To get this, the routine adds 0.5 to a positive number, but adds less than 0.5
; to a negative number.
;
; FUNCTION FixRound(x: Fixed): INTEGER
;
; In:    4(SP).L  x
; Out:   8(SP).W  the integer, at most 32767
; Uses:  D0, D1, A0
; Apple: Toolbox/Munger/Munger.a:1160-1191
;---------------------------------------------------------------------------------------------------
FixRound:
        MOVEA.L   (SP)+,A0
        MOVEQ     #1,D1
        ROR.W     #1,D1                         ; D1 = $8000, that is 0.5
        MOVE.L    (SP)+,D0
        BPL.S     FixRound.add
        NOT.W     D1                            ; negative: $7FFF
FixRound.add:
        ADD.L     D1,D0
        BVC.S     FixRound.store
        MOVEQ     #-2,D0                        ; too large: $7FFFFFFF
        ROR.L     #1,D0
FixRound.store:
        SWAP      D0                            ; the high word is the integer
        MOVE.W    D0,(SP)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; FracCos                                                                                   $00FFE8
;
; Calculates the cosine of an angle. It is the sine of the angle plus 90 degrees. Thus it starts
; with 2 in D6 and uses the code of FracSin.
;
; FUNCTION FracCos(x: Fixed): Fract
;
; In:    4(SP).L  x, in radians
; Out:   8(SP).L  the cosine
; Uses:  A0
; Apple: Toolbox/Munger/Munger.a:1234-1237
;---------------------------------------------------------------------------------------------------
FracCos:
        BSR.W     StdEntry
        MOVEQ     #2,D6                         ; 2 octants
        BRA.S     sinCosCommon

;---------------------------------------------------------------------------------------------------
; FracSin                                                                                   $00FFF0
;
; Calculates the sine of an angle. The routine divides the angle by pi/4. The quotient, modulo 8, is
; the octant of the angle. The remainder is an angle from 0 to pi/4. For this small angle, a short
; polynomial gives the sine or the cosine, and the octant selects which one and the sign.
;
; With u = (x/2) * (x/2), the polynomials are as follows.
;   sin(x) = (x/2) * (s0 + u * (s1 + u * s2))
;   cos(x) = c0 + u * (c1 + u * (c2 + u * c3))
;
; FUNCTION FracSin(x: Fixed): Fract
;
; In:    4(SP).L  x, in radians
; Out:   8(SP).L  the sine
; Uses:  A0
; Apple: Toolbox/Munger/Munger.a:1239-1322
;---------------------------------------------------------------------------------------------------
FracSin:
        BSR.W     StdEntry
        MOVEQ     #0,D6                         ; D6 = the octant
sinCosCommon:
        MOVE.L    fxmLast(A6),D3
        BPL.S     FracSin.reduce
        TST.L     D6                            ; a negative angle
        BNE.S     FracSin.negate                ; cos(-x) = cos(x)
        ADDQ.W    #4,D6                         ; sin(-x) = -sin(x): add 180 degrees
FracSin.negate:
        NEG.L     D3
FracSin.reduce:
        MOVE.L    #$C910,D5                     ; pi/4 as a Fixed number
        DIVU.W    D5,D3
        ADD.L     D3,D6                         ; the code uses only bits 0-2 of D6
        CLR.W     D3                            ; D3 = the remainder
        SWAP      D3
        ; In each octant with an odd number, the angle goes back from pi/4 to 0.
        BTST      #0,D6
        BEQ.S     FracSin.scale
        SUB.W     D5,D3                         ; D3 = pi/4 - D3
        NEG.W     D3
FracSin.scale:
        SWAP      D3
        LSR.L     #3,D3                         ; D3 = x/2 as a Fract
        MOVE.L    A2,-(SP)
        ; Space for 4 results of FracMul. Each call removes its 2 arguments and leaves its result on
        ; top, where it is an argument of the next call.
        SUBA.W    #$10,SP
        MOVE.L    D3,-(SP)
        MOVE.L    D3,-(SP)
        BSR.W     FracMul
        MOVE.L    (SP)+,D5                      ; D5 = u
        ; A special method: BTST on a byte in memory uses the bit number modulo 8. Bits 1, 2, 5 and
        ; 6 of $66 are the octants that use the cosine.
        MOVE.B    #$66,-(SP)
        BTST      D6,(SP)+
        BNE.S     FracSin.cosine                ; cosine
        LEA       FracSin.sinTable(PC),A2
        MOVEQ     #4,D4                         ; index of the last constant but one
        BRA.S     FracSin.polynomial
FracSin.cosine:
        LEA       FracSin.cosTable(PC),A2
        MOVEQ     #8,D4
        ; The polynomial, from the last constant to the first.
FracSin.polynomial:
        MOVE.L    4(A2,D4.W),-(SP)              ; the last constant
FracSin.nextTerm:
        MOVE.L    D5,-(SP)                      ; times u
        BSR.W     FracMul
        MOVE.L    0(A2,D4.W),D0                 ; plus the next constant
        ADD.L     D0,(SP)
        SUBQ.W    #4,D4
        BPL.S     FracSin.nextTerm
        MOVE.B    #$66,-(SP)
        BTST      D6,(SP)+
        BNE.S     FracSin.sign                  ; cosine: complete
        MOVE.L    D3,-(SP)                      ; sine: times x/2
        JSR       FracMul(PC)
FracSin.sign:
        MOVE.L    (SP)+,D0                      ; D0 = the result
        MOVEA.L   (SP)+,A2
        MOVE.B    #$F0,-(SP)                    ; octants 4-7 are negative
        BTST      D6,(SP)+
        BEQ.S     FracSin.exit
        NEG.L     D0
FracSin.exit:
        BRA.W     OneParmExit
FracSin.9:
FracSin.sinTable:
        DC.L    $7FFFD609                       ; s0, near 2
        DC.L    $AAB3314D                       ; s1, near -4/3
        DC.L    $10A208E5                       ; s2, near 4/15
FracSin.10:
FracSin.cosTable:
        DC.L    $40000000                       ; c0 = 1
        DC.L    $800011A7                       ; c1, near -2
        DC.L    $2AA7F29A                       ; c2, near 2/3
        DC.L    $FA6E2A42                       ; c3, near -4/45

;---------------------------------------------------------------------------------------------------
; FixATan2                                                                                  $010096
;
; Calculates the angle of the point (x, y), from -pi to pi. It divides the smaller size by the
; larger one, thus the ratio is from 0 to 1. A polynomial gives the angle of the ratio, from 0 to
; pi/4. Then 3 flags in D6 tell how to get the full angle.
;
; D6:    bit 0: y is negative. Bit 1: x is negative. Bit 2: y has the larger size.
;
; There is a fault for the argument $80000000. The routine wants to change its size to $7FFFFFFF,
; but subtracts 1 only from the low word. The result is $8000FFFF, which is negative. The compare
; after it and FracDiv then get a negative number.
;
; FUNCTION FixATan2(x, y: LONGINT): Fixed
;
; In:    8(SP).L  x
;        4(SP).L  y
; Out:   12(SP).L  the angle in radians. It is 0 for the point (0, 0).
; Uses:  A0
; Apple: Toolbox/Munger/Munger.a:1339-1437
;---------------------------------------------------------------------------------------------------
FixATan2:
        BSR.W     StdEntry
        MOVEQ     #0,D6
        MOVE.L    fxmFirst(A6),D3               ; D3 = size of x
        BPL.S     FixATan2.getY
        ADDQ.W    #2,D6
        NEG.L     D3
        BPL.S     FixATan2.getY                 ; usual: the size is positive
        SUBQ.W    #1,D3                         ; $80000000: the fault
FixATan2.getY:
        MOVE.L    fxmLast(A6),D0                ; D0 = size of y
        BPL.S     FixATan2.compare
        ADDQ.W    #1,D6
        NEG.L     D0
        BPL.S     FixATan2.compare              ; usual: the size is positive
        SUBQ.W    #1,D0                         ; $80000000: the fault
        ; Space for 8 results: FracDiv and 7 times FracMul. As in FracSin, each result is an
        ; argument of the next call.
FixATan2.compare:
        MOVE.L    A2,-(SP)
        SUBA.W    #$20,SP
        CMP.L     D3,D0
        BLE.S     FixATan2.smallY               ; y is not larger
        ADDQ.W    #4,D6
        MOVE.L    D3,-(SP)                      ; larger y: the ratio is x / y
        BEQ.S     FixATan2.zero                 ; x is 0: the angle of the ratio is 0
        MOVE.L    D0,-(SP)
        BRA.S     FixATan2.divide
FixATan2.zero:
        MOVE.L    D3,D0
FixATan2.noRatio:
        ADDA.W    #$24,SP                       ; remove the space and the argument
        BRA.S     FixATan2.quadrant
FixATan2.smallY:
        MOVE.L    D0,-(SP)                      ; the ratio is y / x
        BEQ.S     FixATan2.noRatio              ; y is 0: the angle of the ratio is 0
        MOVE.L    D3,-(SP)
FixATan2.divide:
        BSR.W     FracDiv
        MOVE.L    (SP),D3                       ; D3 = the ratio t
        MOVE.L    (SP),-(SP)                    ; the result is argument 1, its copy is argument 2
        BSR.W     FracMul
        MOVE.L    (SP)+,D5                      ; D5 = t * t
        ; angle = t * (a0 + tt * (a1 + tt * (a2 + tt * (a3 + tt * (a4 + tt * a5))))), with tt = t *
        ; t.
        LEA       FixATan2.atanTable(PC),A2
        MOVE.L    $14(A2),-(SP)                 ; a5
        MOVEQ     #$10,D4
FixATan2.nextTerm:
        MOVE.L    D5,-(SP)
        BSR.W     FracMul
        MOVE.L    0(A2,D4.W),D0
        ADD.L     D0,(SP)
        SUBQ.W    #4,D4
        BPL.S     FixATan2.nextTerm
        MOVE.L    D3,-(SP)                      ; times t
        JSR       FracMul(PC)
        MOVE.L    (SP)+,D0                      ; the angle as a Fract
        MOVEQ     #$E,D2
        LSR.L     D2,D0                         ; from a Fract to a Fixed number
        BCC.S     FixATan2.quadrant
        ADDQ.L    #1,D0                         ; add 1 to the result
FixATan2.quadrant:
        MOVEA.L   (SP)+,A2
        MOVE.L    #$19220,D5                    ; pi/2 as a Fixed number
        BTST      #2,D6
        BEQ.S     FixATan2.testX                ; x has the larger size
        SUB.L     D5,D0                         ; angle = pi/2 - angle
        NEG.L     D0
FixATan2.testX:
        BTST      #1,D6
        BEQ.S     FixATan2.testY
        LSL.L     #1,D5                         ; pi
        SUB.L     D5,D0                         ; x is negative: angle = pi - angle
        NEG.L     D0
FixATan2.testY:
        BTST      #0,D6
        BEQ.S     FixATan2.exit
        NEG.L     D0                            ; y is negative: the angle is below the x axis
FixATan2.exit:
        BRA.W     twoParmExit
FixATan2.12:
FixATan2.atanTable:
        DC.L    $3FFFA073                       ; a0, near 1
        DC.L    $EAB64EBE                       ; a1, near -1/3
        DC.L    $0C62F72C                       ; a2, near 1/5
        DC.L    $F88C77F2                       ; a3, near -1/9
        DC.L    $035E92FE                       ; a4
        DC.L    $FF3FFE62                       ; a5

;---------------------------------------------------------------------------------------------------
; Fix2X                                                                                     $010154
;
; Changes a Fixed number into an Extended number of 80 bits, for the SANE package.
;
; FUNCTION Fix2X(x: Fixed): Extended
;
; In:    4(SP).L  x
;        8(SP).L  address for the result. It stays on the stack.
; Out:   the Extended number, 10 bytes: sign and exponent, then the fraction
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/Munger/Munger.a:1446-1448
;---------------------------------------------------------------------------------------------------
Fix2X:
        MOVE.W    #$400E,D1                     ; exponent of 2^15, the value of bit 31
        BRA.S     toExtended

;---------------------------------------------------------------------------------------------------
; Frac2X                                                                                    $01015A
;
; Changes a Fract into an Extended number of 80 bits. The second part is also the code of Fix2X.
;
; FUNCTION Frac2X(x: Fract): Extended
;
; In:    4(SP).L  x
;        8(SP).L  address for the result. It stays on the stack.
; Out:   the Extended number, 10 bytes
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/Munger/Munger.a:1449-1471
;---------------------------------------------------------------------------------------------------
Frac2X:
        MOVE.W    #$4000,D1                     ; exponent of 2^1, the value of bit 31
toExtended:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        BNE.S     Frac2X.notZero
        MOVEQ     #0,D1                         ; 0: exponent 0 and fraction 0
        BRA.S     Frac2X.store
Frac2X.notZero:
        BPL.S     Frac2X.shift
        ADDI.W    #-$8000,D1                    ; set the sign bit
        NEG.L     D0
        BMI.S     Frac2X.store                  ; $80000000: bit 31 is already 1
        ; Shift to the left until bit 31 is 1, as an Extended number must have it.
Frac2X.shift:
        SUBQ.W    #1,D1
        LSL.L     #1,D0
        BPL.S     Frac2X.shift
Frac2X.store:
        MOVEA.L   (SP),A1                       ; the address stays on the stack
        MOVE.W    D1,(A1)
        MOVE.L    D0,fpSigHi(A1)
        CLR.L     fpSigLo(A1)                   ; the low 32 bits of the fraction
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; X2Fix                                                                                     $010186
;
; Changes an Extended number into a Fixed number. The work is in X2Frac.
;
; FUNCTION X2Fix(x: Extended): Fixed
;
; In:    4(SP).L  address of the Extended number
; Out:   8(SP).L  the Fixed number, rounded, or the largest value at an overflow
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/Munger/Munger.a:1482-1484
;---------------------------------------------------------------------------------------------------
X2Fix:
        MOVE.W    #$400E,D1                     ; exponent of 2^15, the value of bit 31
        BRA.S     fromExtended

;---------------------------------------------------------------------------------------------------
; X2Frac                                                                                    $01018C
;
; Changes an Extended number into a Fract. The shift is the difference of the exponents. A fraction
; of 0.5 goes away from 0.
;
; FUNCTION X2Frac(x: Extended): Fract
;
; In:    4(SP).L  address of the Extended number
; Out:   8(SP).L  the Fract, rounded, or the largest value at an overflow
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/Munger/Munger.a:1485-1532
;---------------------------------------------------------------------------------------------------
X2Frac:
        MOVE.W    #$4000,D1                     ; exponent of 2^1, the value of bit 31
fromExtended:
        MOVEM.L   (SP)+,A0-A1                   ; A0 = return address, A1 = the number
        MOVE.W    (A1),D0
        BCLR      #$F,D0                        ; the exponent without the sign
        SUB.W     D0,D1                         ; D1 = number of bits to shift to the right
        BLT.S     X2Frac.tooLarge               ; too large
        MOVE.L    fpSigHi(A1),D0                ; the high 32 bits of the fraction
        TST.W     D1
        BNE.S     X2Frac.shifted
        ; No shift. The first bit after the result is in the low part of the fraction.
        TST.W     fpSigLo(A1)
        BRA.S     X2Frac.testHalf
X2Frac.shifted:
        CMPI.W    #$20,D1
        BLT.S     X2Frac.shift
        BNE.S     X2Frac.zero                   ; more than 32: the result is 0
        MOVEQ     #0,D0                         ; 32: bit 31 tells if the result gets 1 more
        TST.W     fpSigHi(A1)
X2Frac.testHalf:
        BMI.S     X2Frac.roundUp
        BRA.S     X2Frac.putSign
X2Frac.shift:
        LSR.L     D1,D0                         ; C = the last bit that goes out
        BCC.S     X2Frac.putSign
X2Frac.roundUp:
        ADDQ.L    #1,D0
        BCS.S     X2Frac.tooLarge
X2Frac.putSign:
        TST.W     (A1)
        BMI.S     X2Frac.negate
        TST.L     D0
        BMI.S     X2Frac.tooLarge               ; positive with bit 31 set: too large
fixResult:
        MOVE.L    D0,(SP)
        JMP       (A0)
X2Frac.zero:
        MOVEQ     #0,D0
X2Frac.negate:
        NEG.L     D0
        ; A correct negative result is 0 or less. $80000000 sets N and V, and BLE does not take it.
        ; It goes to the overflow code, which gives $80000000 again.
        BLE.S     fixResult
X2Frac.tooLarge:
        TST.W     (A1)
fixLargest:
        ; The largest value. The N flag has the sign. The code rotates 1 to $80000000, or $FFFFFFFE
        ; to $7FFFFFFF.
        BPL.S     X2Frac.positive
        MOVEQ     #1,D0
        BRA.S     X2Frac.rotate
X2Frac.positive:
        MOVEQ     #0,D0
        SUBQ.L    #2,D0
X2Frac.rotate:
        ROR.L     #1,D0
        BRA.S     fixResult

;---------------------------------------------------------------------------------------------------
; Fix2Long                                                                                  $0101E8
;
; Changes a Fixed number into the nearest long. The work is in Frac2Fix.
;
; FUNCTION Fix2Long(x: Fixed): LONGINT
;
; In:    4(SP).L  x
; Out:   8(SP).L  the integer. A fraction of 0.5 goes away from 0.
; Uses:  D0, D1, A0
; Apple: Toolbox/Munger/Munger.a:1543-1545
;---------------------------------------------------------------------------------------------------
Fix2Long:
        MOVEQ     #$10,D1                       ; 16 fraction bits go away
        BRA.S     shiftRight

;---------------------------------------------------------------------------------------------------
; Frac2Fix                                                                                  $0101EC
;
; Changes a Fract into a Fixed number. A fraction of 0.5 goes away from 0.
;
; FUNCTION Frac2Fix(x: Fract): Fixed
;
; In:    4(SP).L  x
; Out:   8(SP).L  the Fixed number
; Uses:  D0, D1, A0
; Apple: Toolbox/Munger/Munger.a:1547-1562
;---------------------------------------------------------------------------------------------------
Frac2Fix:
        MOVEQ     #$E,D1                        ; 30 fraction bits become 16
shiftRight:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        BPL.S     Frac2Fix.positive
        NEG.L     D0                            ; negative: shift the size
        LSR.L     D1,D0
        BCC.S     Frac2Fix.negate               ; C = the last bit that goes out
        ADDQ.L    #1,D0
Frac2Fix.negate:
        NEG.L     D0
        BRA.S     fixResult
Frac2Fix.positive:
        LSR.L     D1,D0
        BCC.S     fixResult
        ADDQ.L    #1,D0
        BRA.S     fixResult

;---------------------------------------------------------------------------------------------------
; Long2Fix                                                                                  $010208
;
; Changes a long into a Fixed number. The work is in Fix2Frac.
;
; FUNCTION Long2Fix(x: LONGINT): Fixed
;
; In:    4(SP).L  x
; Out:   8(SP).L  the Fixed number, or the largest value at an overflow
; Uses:  D0, D1, A0
; Apple: Toolbox/Munger/Munger.a:1564-1566
;---------------------------------------------------------------------------------------------------
Long2Fix:
        MOVEQ     #$10,D1                       ; 16 fraction bits
        BRA.S     shiftLeft

;---------------------------------------------------------------------------------------------------
; Fix2Frac                                                                                  $01020C
;
; Changes a Fixed number into a Fract. ASL sets V if the sign bit changes at a step of the shift.
; This shows the overflow.
;
; FUNCTION Fix2Frac(x: Fixed): Fract
;
; In:    4(SP).L  x
; Out:   8(SP).L  the Fract, or the largest value at an overflow
; Uses:  D0, D1, A0
; Apple: Toolbox/Munger/Munger.a:1568-1577
;---------------------------------------------------------------------------------------------------
Fix2Frac:
        MOVEQ     #$E,D1                        ; 16 fraction bits become 30
shiftLeft:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,(SP)                    ; x moves to the position of the result
        MOVE.L    (SP),D0
        ASL.L     D1,D0
        BVC.S     fixResult                     ; no overflow
        MOVE.L    (SP),D1                       ; N = the sign of x
        BRA.S     fixLargest
