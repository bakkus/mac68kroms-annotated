; SCRAPMGR.s
; Scrap Manager
; $00FCE2-$00FE82
;
; The scrap is the data a program cuts or copies. It remains
; when another program starts. It is a list of items, and each
; item starts at an even offset:
;
;     0   long    the type, such as 'TEXT'
;     4   long    the length of the data
;     8           the data, and one more byte if the length is odd
;
; The list is in a handle, or in a file. These variables start
; at ScrapSize. InfoScrap returns that address:
;
;     ScrapSize     long    the length of the list
;     ScrapHandle   long    the handle. 0 means the file
;     ScrapCount    word    changes at each ZeroScrap
;     ScrapState    word    negative: none. 0: the file.
;                           positive: memory
;     ScrapName     long    the address of the file name
;
; Every call but InfoScrap starts at the common entry. It puts
; the variables in registers. If the scrap is in the file, it
; opens the file, and the file stays open. GetScrap reads
; through one routine and PutScrap writes through another.
; ScrapState selects the handle or the file. A negative state
; makes GetScrap and PutScrap return -100.
;
; Doc:   Inside Macintosh Vol I, The Scrap Manager
; Apple: Toolbox/ScrapMgr/ScrapMgr.a
;---------------------------------------------------------------------------------------------------
; InfoScrap                                                                                 $00FCE2
;
; FUNCTION InfoScrap: PScrapStuff. The address of ScrapSize,
; whatever ScrapState is.
;
; In:    none
; Out:   4(SP).L  the address
; Uses:  A0, A1
; Doc:   Inside Macintosh Vol I, The Scrap Manager, InfoScrap
; Apple: Toolbox/ScrapMgr/ScrapMgr.a
;---------------------------------------------------------------------------------------------------
InfoScrap:
        MOVEA.L   (SP)+,A0                      ; return address
        LEA       ScrapSize,A1
        MOVE.L    A1,(SP)                       ; the result
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; XTRIMMEASURE_CONT_6_CONT_3                                                                $00FCEC
;
; The common entry. It builds the frame and puts the scrap
; variables in registers. If the scrap is in the file, it opens
; the file. The parameter block stays in the frame for the
; rest of the call.
;
; The MOVEM takes four longs. The high word of D6 is ScrapCount
; and the low word is ScrapState, so TST.W tests the state.
;
; In:    (SP).L  return into the scrap routine. Above it, the
;        program's return and the arguments
; Out:   A6  the frame
;        D4.L  ScrapSize. D5.L  ScrapHandle. D6.W  ScrapState
;        A2  ScrapName. A4  the address of ScrapHandle
;        A0, A3  the parameter block
;        D0.W  the error, with the condition codes
; Uses:  D0, D4-D6, A0-A4, A6
; Apple: Toolbox/ScrapMgr/ScrapMgr.a
;---------------------------------------------------------------------------------------------------
XTRIMMEASURE_CONT_6_CONT_3:
        MOVEA.L   (SP)+,A1                      ; return address of the BSR
        LINK.W    A6,#-scrapHdr                 ; header buffer, then the parameter block
        MOVEM.L   D2-D7/A2-A4,-(SP)
        MOVE.L    A1,-(SP)                      ; the return, above the saved registers
        MOVEM.L   ScrapSize,D4-D6/A2            ; size, handle, count and state, name
        LEA       ScrapHandle,A4
        LEA       -scrapIO(A6),A0
        MOVEA.L   A0,A3
        MOVE.L    A2,ioFileName(A0)             ; ScrapName
        CLR.W     ioVRefNum(A0)                 ; the default volume
        CLR.W     ioFileType(A0)                ; version and permission are 0
        CLR.L     ioOwnBuf(A0)                  ; the system buffer
        TST.W     D6
        BNE.S     XTRIMMEASURE_CONT_6_CONT_8    ; in memory, or no scrap: leave the file alone
;---------------------------------------------------------------------------------------------------
; XTRIMMEASURE_CONT_6_CONT_4                                                                $00FD1C
;
; Opens the scrap file. If there is no file, it makes one and
; opens that. UnloadScrap calls it again, because the entry
; skips the open when the scrap is in memory.
;
; A second open for writing returns opWrErr and puts the
; existing ioRefNum in the parameter block. That result is no
; error here. Any other error returns as it is.
;
; In:    A0  the parameter block
; Out:   D0.W  the error, with the condition codes. ioRefNum
; Uses:  D0
; Apple: Toolbox/ScrapMgr/ScrapMgr.a
;---------------------------------------------------------------------------------------------------
XTRIMMEASURE_CONT_6_CONT_4:
        _Open
        BEQ.S     XTRIMMEASURE_CONT_6_CONT_9
        CMPI.W    #$FFCF,D0                     ; opWrErr: already open for writing
        BEQ.S     XTRIMMEASURE_CONT_6_CONT_8
        CMPI.W    #$FFD5,D0                     ; fnfErr: no file
        BNE.S     XTRIMMEASURE_CONT_6_CONT_9
        _Create
        BNE.S     XTRIMMEASURE_CONT_6_CONT_9
        BRA.S     XTRIMMEASURE_CONT_6_CONT_4    ; open the new file
;---------------------------------------------------------------------------------------------------
; UnloadScrap                                                                               $00FD32
;
; FUNCTION UnloadScrap: LONGINT. Writes the scrap from memory
; to the file and releases the handle. UnlodeScrap is the same
; routine, and it is the name of the trap.
;
; In:    none
; Out:   4(SP).L  the result code
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, The Scrap Manager, UnloadScrap
; Apple: Toolbox/ScrapMgr/ScrapMgr.a
;---------------------------------------------------------------------------------------------------
UnloadScrap:
UnlodeScrap:
        BSR.S     XTRIMMEASURE_CONT_6_CONT_3
        BNE.S     XTRIMMEASURE_CONT_6_CONT_6    ; the entry failed
        TST.W     D6
        BLE.S     XTRIMMEASURE_CONT_6_CONT_5    ; in the file, or no scrap
        BSR.S     XTRIMMEASURE_CONT_6_CONT_4    ; the result of this open is ignored
        MOVE.L    D4,D0                         ; the length
        BSR.S     XTRIMMEASURE_CONT_6_CONT_10
        _Write
        BNE.S     XTRIMMEASURE_CONT_6_CONT_6    ; the handle stays
        MOVEA.L   D5,A0
        _DisposHandle
        CLR.L     (A4)+                         ; ScrapHandle = 0
        CLR.L     (A4)+                         ; ScrapCount and ScrapState. The state is the file
;---------------------------------------------------------------------------------------------------
; XTRIMMEASURE_CONT_6_CONT_5                                                                $00FD4C
;
; The exit. CONT_5 returns no error. CONT_6 sign-extends D0,
; stores it as the result of a call with no arguments, and
; drops nothing. CONT_7 restores the registers. D0 is how many
; argument bytes to drop. GetScrap and PutScrap join there,
; after they have stored their own result.
;
; In:    D0.W  the result, at CONT_6. The argument bytes, at CONT_7
; Out:   the caller's stack
; Uses:  D0, A0
; Apple: Toolbox/ScrapMgr/ScrapMgr.a
;---------------------------------------------------------------------------------------------------
XTRIMMEASURE_CONT_6_CONT_5:
        MOVEQ     #0,D0
XTRIMMEASURE_CONT_6_CONT_6:
        EXT.L     D0                            ; the word becomes the long result
        MOVE.L    D0,scpResult(A6)
        MOVEQ     #0,D0                         ; no arguments
XTRIMMEASURE_CONT_6_CONT_7:
        MOVEM.L   (SP)+,D2-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; return to the program
        ADDA.W    D0,SP
        JMP       (A0)
;---------------------------------------------------------------------------------------------------
; XTRIMMEASURE_CONT_6_CONT_8                                                                $00FD62
;
; Returns to the BSR with no error. The read from memory uses
; the same return, so its D0 is 0.
;
; In:    none
; Out:   D0.L  0, with the condition codes
; Uses:  D0
;---------------------------------------------------------------------------------------------------
XTRIMMEASURE_CONT_6_CONT_8:
        MOVEQ     #0,D0
XTRIMMEASURE_CONT_6_CONT_9:
        RTS
;---------------------------------------------------------------------------------------------------
; LodeScrap                                                                                 $00FD66
;
; FUNCTION LoadScrap: LONGINT. Reads the scrap from the file
; into a new handle. The trap name is LodeScrap.
;
; In:    none
; Out:   4(SP).L  the result code
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, The Scrap Manager, LoadScrap
; Apple: Toolbox/ScrapMgr/ScrapMgr.a
;---------------------------------------------------------------------------------------------------
LodeScrap:
        BSR.S     XTRIMMEASURE_CONT_6_CONT_3
        BNE.S     XTRIMMEASURE_CONT_6_CONT_6
        TST.W     D6
        BNE.S     XTRIMMEASURE_CONT_6_CONT_5    ; in memory, or no scrap
        MOVE.L    D4,D0                         ; the length
        _NewHandle
        BNE.S     XTRIMMEASURE_CONT_6_CONT_6
        MOVE.L    A0,(A4)+                      ; ScrapHandle
        ADDQ.L    #1,(A4)+                      ; ScrapState goes from 0 to 1
        BSR.S     XTRIMMEASURE_CONT_6_CONT_11   ; D0 is 0, the result of _NewHandle
        _Read                                   ; so this asks for no bytes
        BRA.S     XTRIMMEASURE_CONT_6_CONT_6
;---------------------------------------------------------------------------------------------------
; XTRIMMEASURE_CONT_6_CONT_10                                                               $00FD7E
;
; Fills the parameter block for a read or a write from the
; start of the scrap. CONT_10 takes the handle from D5.
; CONT_11 takes it from A0. In the file, that handle is 0, so
; the read of it uses address 0. The caller then replaces the
; buffer and the mark.
;
; In:    D0.L  the number of bytes
;        D5.L  the handle, at CONT_10. A0 the handle, at CONT_11
;        A3  the parameter block
; Out:   A0  the parameter block
; Uses:  A0
; Apple: Toolbox/ScrapMgr/ScrapMgr.a
;---------------------------------------------------------------------------------------------------
XTRIMMEASURE_CONT_6_CONT_10:
        MOVEA.L   D5,A0
XTRIMMEASURE_CONT_6_CONT_11:
        MOVE.L    (A0),ioBuffer(A3)
        MOVE.L    D0,ioReqCount(A3)
        MOVE.W    #1,ioPosMode(A3)              ; from the start of the file
        CLR.L     ioPosOffset(A3)
        MOVEA.L   A3,A0
        RTS
;---------------------------------------------------------------------------------------------------
; ZeroScrap                                                                                 $00FD96
;
; FUNCTION ZeroScrap: LONGINT. Makes the scrap empty and adds
; 8 to ScrapCount, which is how a program sees a new scrap.
; The scrap stays in memory or in the file. If there was no
; scrap, the new one is an empty handle.
;
; In:    none
; Out:   4(SP).L  the result code
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, The Scrap Manager, ZeroScrap
; Apple: Toolbox/ScrapMgr/ScrapMgr.a
;---------------------------------------------------------------------------------------------------
ZeroScrap:
        BSR.W     XTRIMMEASURE_CONT_6_CONT_3
        BNE.S     XTRIMMEASURE_CONT_6_CONT_6
        MOVE.L    D0,ScrapSize                  ; 0. The entry returned no error
        ADDQ.W    #8,ScrapCount-ScrapHandle(A4)
        TST.W     D6
        BEQ.S     XTRIMMEASURE_CONT_6_CONT_14   ; in the file
        BGT.S     XTRIMMEASURE_CONT_6_CONT_12   ; in memory
        _NewHandle                              ; no scrap: a handle of 0 bytes
        BRA.S     XTRIMMEASURE_CONT_6_CONT_13
XTRIMMEASURE_CONT_6_CONT_12:
        MOVEA.L   D5,A0
        _SetHandleSize                          ; 0 bytes
XTRIMMEASURE_CONT_6_CONT_13:
        MOVE.L    A0,(A4)+                      ; ScrapHandle, also when the call failed
        MOVE.W    (A4)+,(A4)                    ; ScrapState = ScrapCount: positive means memory
        BRA.S     XTRIMMEASURE_CONT_6_CONT_6
XTRIMMEASURE_CONT_6_CONT_14:
        CLR.L     ioLEOF(A0)                    ; the file ends at 0
        _SetEOF
        BRA.S     XTRIMMEASURE_CONT_6_CONT_6
;---------------------------------------------------------------------------------------------------
; XTRIMMEASURE_CONT_6_CONT_15                                                               $00FDC0
;
; Copies bytes from the scrap to A1. Memory uses BlockMove.
; The file reads at the offset in D3. That path calls the
; setup with a handle of 0, then replaces the mark and the
; buffer.
;
; In:    D3.L  the offset in the scrap
;        D0.L  the number of bytes
;        A1  the destination
;        D5, D6, A3  from the entry
; Out:   D0.W  the error, with the condition codes
; Uses:  D0, A0, A2
; Apple: Toolbox/ScrapMgr/ScrapMgr.a
;---------------------------------------------------------------------------------------------------
XTRIMMEASURE_CONT_6_CONT_15:
        TST.W     D6
        BEQ.S     XTRIMMEASURE_CONT_6_CONT_16   ; in the file
        MOVEA.L   D5,A2
        MOVEA.L   (A2),A0
        ADDA.L    D3,A0                         ; the source
        _BlockMove
        BRA.S     XTRIMMEASURE_CONT_6_CONT_8    ; D0 = 0
XTRIMMEASURE_CONT_6_CONT_16:
        BSR.S     XTRIMMEASURE_CONT_6_CONT_10
        MOVE.L    D3,ioPosOffset(A0)            ; replaces the 0 from the setup
        MOVE.L    A1,ioBuffer(A0)               ; replaces the read from address 0
        _Read
        RTS
;---------------------------------------------------------------------------------------------------
; GetScrap                                                                                  $00FDDC
;
; FUNCTION GetScrap (hDest: Handle; theType: ResType;
; VAR offset: LONGINT): LONGINT. Walks the list. Each item has
; a type, a length and the data, and the next item starts at
; an even offset. A handle of 0 returns the length and the
; offset and copies nothing.
;
; In:    4(SP).L  the address of the offset
;        8(SP).L  the type
;        12(SP).L  the handle, or 0
; Out:   16(SP).L  the length, noTypeErr, or another error.
;        The offset of the data is stored for the caller
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, The Scrap Manager, GetScrap
; Apple: Toolbox/ScrapMgr/ScrapMgr.a
;---------------------------------------------------------------------------------------------------
GetScrap:
        BSR.W     XTRIMMEASURE_CONT_6_CONT_3
        BNE.S     GETSCRAP_ERR
        MOVEQ     #-100,D0                      ; no scrap
        TST.W     D6
        BMI.S     GETSCRAP_ERR
        MOVEQ     #0,D3                         ; the offset in the list
GETSCRAP_SCAN:
        CMP.L     D4,D3
        BGE.S     GETSCRAP_NOTYPE               ; the end of the list
        MOVEQ     #8,D0                         ; the type and the length
        LEA       -scrapHdr(A6),A1              ; eight bytes in front of the parameter block
        BSR.S     XTRIMMEASURE_CONT_6_CONT_15
        BNE.S     GETSCRAP_ERR
        ADDQ.L    #8,D3                         ; the offset of the data
        MOVE.L    (A1)+,D7                      ; the type
        CMP.L     gsType(A6),D7
        BEQ.S     GETSCRAP_FOUND
        ADD.L     (A1)+,D3                      ; past the data
        ADDQ.L    #1,D3                         ; the next even offset
        BCLR.B    D0,D3                         ; D0 is 0, so this clears bit 0
        BRA.S     GETSCRAP_SCAN
GETSCRAP_NOTYPE:
        MOVEQ     #-102,D0                      ; noTypeErr
        BRA.S     GETSCRAP_RESULT
GETSCRAP_FOUND:
        MOVEA.L   gsOffset(A6),A2
        MOVE.L    D3,(A2)                       ; the offset of the data
        MOVE.L    (A1),D0                       ; the length
        MOVE.L    D0,gsResult(A6)               ; kept when the copy is skipped or succeeds
        MOVE.L    gsHDest(A6),D1
        BEQ.S     GETSCRAP_DONE                 ; a handle of 0: the length is enough
        MOVEA.L   D1,A0
        _SetHandleSize
        BNE.S     GETSCRAP_ERR
        MOVE.L    (A1),D0                       ; the length again
        MOVEA.L   (A0),A1                       ; the bytes of the handle
        BSR.S     XTRIMMEASURE_CONT_6_CONT_15
        BEQ.S     GETSCRAP_DONE
GETSCRAP_ERR:
        EXT.L     D0
GETSCRAP_RESULT:
        MOVE.L    D0,gsResult(A6)
GETSCRAP_DONE:
        MOVEQ     #12,D0                        ; the offset, the type and the handle
        BRA.W     XTRIMMEASURE_CONT_6_CONT_7
;---------------------------------------------------------------------------------------------------
; PutScrap                                                                                  $00FE3A
;
; FUNCTION PutScrap (length: LONGINT; theType: ResType;
; source: Ptr): LONGINT. Appends one item at the end, beside
; any item of the same type. The program calls ZeroScrap
; first. The append runs with whatever the entry returned.
;
; In:    4(SP).L  the bytes
;        8(SP).L  the type
;        12(SP).L  the length
; Out:   16(SP).L  the result code
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, The Scrap Manager, PutScrap
; Apple: Toolbox/ScrapMgr/ScrapMgr.a
;---------------------------------------------------------------------------------------------------
PutScrap:
        BSR.W     XTRIMMEASURE_CONT_6_CONT_3
        BSR.W     XTRIMMEASURE_CONT_6_CONT_10   ; ioPosMode is what the append keeps
        MOVEQ     #-100,D0
        TST.W     D6
        BMI.S     GETSCRAP_ERR                  ; no scrap
        MOVEQ     #8,D0
        LEA       psType(A6),A0                 ; the type and the length are the header
        BSR.S     SCRAP_APPEND                  ; the result of the header is ignored
        MOVEA.L   psSource(A6),A0
        MOVE.L    psLength(A6),D0
        MOVEQ     #-2,D1                        ; an even number
        ADDQ.L    #1,D0
        AND.L     D1,D0                         ; an odd length writes one more byte
        BSR.S     SCRAP_APPEND
        MOVE.L    D4,-(A4)                      ; ScrapSize, also after an error
        BRA.S     GETSCRAP_ERR
;---------------------------------------------------------------------------------------------------
; SCRAP_APPEND                                                                              $00FE64
;
; Writes bytes at the end of the scrap, in the handle or in
; the file. D4 grows by the count before the write.
;
; In:    A0  the bytes
;        D0.L  the number of bytes
;        D4.L  the size so far
;        D5, D6, A3  from the entry
; Out:   D4.L  the new size
;        D0.W  the error
; Uses:  D0, D4, A0, A1
; Apple: Toolbox/ScrapMgr/ScrapMgr.a
;---------------------------------------------------------------------------------------------------
SCRAP_APPEND:
        MOVE.L    D4,ioPosOffset(A3)            ; the end
        ADD.L     D0,D4
        TST.W     D6
        BEQ.S     SCRAP_WRITE_FILE
        MOVEA.L   D5,A1
        _PtrAndHand                             ; append to the handle
        RTS
SCRAP_WRITE_FILE:
        MOVE.L    A0,ioBuffer(A3)
        MOVE.L    D0,ioReqCount(A3)
        MOVEA.L   A3,A0
        _Write
        RTS
