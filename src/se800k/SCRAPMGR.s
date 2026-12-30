; SCRAPMGR.s
; Scrap Manager (Toolbox/ScrapMgr/ScrapMgr.a)
; $0125F6-$0127DA
;
; This introduction is about the 2 files SCRAPMGR.s and PrGlue.s.
;
; The 2 files do not use each other. SCRAPMGR.s is the Scrap Manager, and PrGlue.s is for print
; calls.
;
; THE SCRAP keeps the data that the user cuts or copies, also when a different program starts. It is
; a list of items one after the other, and each starts at an even offset:
;
;     0   long    the type, for example 'TEXT'
;     4   long    the length of the data
;     8           the data, and 1 more byte if the length is odd
;
; The scrap is in a block of memory or in a file on the startup disk. The boot blocks give the name
; of the file. These variables start at ScrapVars, and InfoScrap gives their address to a program:
;
;     ScrapSize     long    the length of the list
;     ScrapHandle   long    the block, or 0 if the scrap is in the file
;     ScrapCount    word    changes at each ZeroScrap, thus a program can find a new scrap
;     ScrapState    word    negative = no scrap, 0 = in the file, positive = in memory
;     ScrapName     long    address of the file name
;
; HOW A CALL WORKS. StdEntry_SCRAPMGR puts the variables in registers. If the scrap is in the file,
; it also opens the file, and the file stays open. GetScrap and PutScrap have the same code for
; memory and file. They read through DoGet and write through DoPut, which use ScrapState to select
; the block or the file. If there is no scrap, FailSafe makes an empty one in memory. UnloadScrap
; moves the scrap to the file, and LoadScrap moves it back to memory. The block is usually in the
; heap of the program. _Launch keeps a copy on the stack while it makes a new heap (LOADER.s).
;
; PRINTING. This ROM has no code for a printer. A program uses the trap _PrGlue for all calls to
; print, and a long on the stack selects the call:
;
;     selectors 0-15     documents, pages and dialogs. PrGlue calls a routine in a 'PDEF' resource
;                        of the printer file
;     selectors 16-26    the driver .Print, the error in PrintErr, and PrOpen and PrClose
;
; PrOpen opens the driver and the printer file. String -8192 is the name of this file. The long also
; has the lengths of the arguments and the result. Thus PrGlue can copy them without their types.
; The description of PrGlue has the bits.
;
; FAULTS. StdOpen, ZeroScrap, FailSafe, PutScrap, UnloadScrap and LoadScrap have faults.

;---------------------------------------------------------------------------------------------------
; InfoScrap                                                                                 $0125F6
;
; Gives the address of the scrap variables in low memory: ScrapSize, ScrapHandle, ScrapCount,
; ScrapState and ScrapName. If there is no scrap until now, the routine first makes an empty one.
;
; FUNCTION InfoScrap: PScrapStuff
;
; In:    none
; Out:   4(SP).L  the address
; Uses:  D0, A0, A1
; Apple: Toolbox/ScrapMgr/ScrapMgr.a:188-199
; Map:   TE68KEND, SCRAPMGR and INFOSCRAP
;---------------------------------------------------------------------------------------------------
InfoScrap:
SCRAPMGR:
        ; ScrapState: negative = no scrap, 0 = in the file, positive = in memory.
        TST.W     ScrapState
        BGE.S     InfoScrap.exists              ; there is a scrap
        SUBQ.W    #4,SP
        _ZeroScrap
        ADDQ.W    #4,SP                         ; ignore the result
InfoScrap.exists:
        MOVEA.L   (SP)+,A0                      ; return address
        LEA       ScrapVars,A1
        MOVE.L    A1,(SP)                       ; the result
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; StdEntry_SCRAPMGR                                                                         $01260C
;
; Starts all calls of the Scrap Manager except InfoScrap. It makes the stack frame and puts the
; scrap variables in registers. If the scrap is in the file, it opens the file. No routine of the
; Scrap Manager closes the file again.
;
; Name:  Apple, ScrapMgr.a:223 (StdEntry)
; In:    (SP).L  return address to the routine, above that of the program
; Out:   A6  the frame, with the registers of the program
;        D4.L  ScrapSize
;        D5.L  ScrapHandle
;        D6.W  ScrapState
;        A0, A3  the parameter block
;        A4  address of ScrapHandle
;        D0.W  error, with the condition codes
; Uses:  D0, D4-D6, A0-A4, A6
; Apple: Toolbox/ScrapMgr/ScrapMgr.a:223-227
;---------------------------------------------------------------------------------------------------
StdEntry_SCRAPMGR:
        MOVEA.L   (SP)+,A1
        LINK.W    A6,#-scrapHdr
        MOVEM.L   D2-D7/A2-A4,-(SP)
        MOVE.L    A1,-(SP)                      ; return above the frame

;---------------------------------------------------------------------------------------------------
; StdSetup                                                                                  $012618
;
; Puts the scrap variables in registers, and opens the file if the scrap is there. FailSafe calls it
; again after it makes a new scrap.
;
; Name:  Apple, ScrapMgr.a:228
; In:    A6  the frame
; Out:   as StdEntry_SCRAPMGR
; Uses:  D0, D4-D6, A0, A2-A4
; Apple: Toolbox/ScrapMgr/ScrapMgr.a:228-241
;---------------------------------------------------------------------------------------------------
StdSetup:
        ; The registers get 4 longs. Thus the high word of D6 is ScrapCount, and the low word is
        ; ScrapState.
        MOVEM.L   ScrapVars,D4-D6/A2
        LEA       ScrapHandle,A4                ; for the routines that change the variables
        LEA       -scrapIO(A6),A0
        MOVEA.L   A0,A3
        MOVE.L    A2,ioFileName(A0)             ; ScrapName
        MOVE.W    BootDrive,ioVRefNum(A0)       ; always the startup volume or directory
        CLR.W     ioFileType(A0)                ; also ioPermssn: fsCurPerm
        CLR.L     ioOwnBuf(A0)                  ; use the system buffer
        TST.W     D6
        BNE.S     goHome0                       ; not in the file: no error

;---------------------------------------------------------------------------------------------------
; StdOpen                                                                                   $01263E
;
; Opens the scrap file. If there is no file, the routine makes one with the type 'CLIP' and the
; creator 'MACS'.
;
; In:    A0  the parameter block
; Out:   ioRefNum  the open file
;        D0.W  error, with the condition codes
; Uses:  D0
; Apple: Toolbox/ScrapMgr/ScrapMgr.a:245-263
;---------------------------------------------------------------------------------------------------
StdOpen:
        _Open
        BEQ.S     goHome_SCRAPMGR
        ; The file is usually open from a previous call. A second open for write gives opWrErr, but
        ; also puts the number of the open file in ioRefNum. Thus this error is not a problem.
        ; There is a fault if the file has a lock: each call opens it one more time.
        CMPI.W    #opWrErr,D0
        BEQ.S     goHome0
        CMPI.W    #fnfErr,D0
        BNE.S     goHome_SCRAPMGR               ; a different error
        _Create                                 ; no file: make one
        BNE.S     goHome_SCRAPMGR
        _GetFileInfo
        MOVE.L    #'CLIP',ioFlUsrWds+fdType(A0)
        MOVE.L    #'MACS',ioFlUsrWds+fdCreator(A0)
        BSET      #4,ioFlUsrWds+fdFlags(A0)     ; bit 12 of the word. Apple's comment calls it the system bit
        _SetFileInfo
        BNE.S     goHome_SCRAPMGR
        BRA.S     StdOpen                       ; open the new file

;---------------------------------------------------------------------------------------------------
; UnloadScrap                                                                               $012670
;
; Writes the scrap from memory to the file and releases the memory.
;
; FUNCTION UnloadScrap: LONGINT
;
; In:    none
; Out:   4(SP).L  result code
; Uses:  D0, A0, A1
; Apple: Toolbox/ScrapMgr/ScrapMgr.a:279-315. The source has a check after the call of StdOpen that
;        this ROM does not have.
;---------------------------------------------------------------------------------------------------
UnloadScrap:
        BSR.S     StdEntry_SCRAPMGR
        BNE.S     err0Exit                      ; error
        TST.W     D6
        BLE.S     ok0Exit                       ; in the file, or no scrap: no operation
        BSR.S     StdOpen                       ; the code ignores an error here. ioRefNum is then 0, and _Write gives rfNumErr
        MOVE.L    D4,D0                         ; length
        BSR.S     SetupRW                       ; write all from the start
        _Write
        BNE.S     err0Exit                      ; error: the scrap stays in memory
        MOVEA.L   D5,A0
        _DisposHandle                           ; ignore an error
        CLR.L     (A4)+                         ; ScrapHandle = 0
        ; ScrapState = 0: in the file. This long also clears ScrapCount. Thus a program that keeps
        ; ScrapCount, to find a new scrap, sees a change here, if the count was not 0.
        CLR.L     (A4)+
ok0Exit:
        MOVEQ     #0,D0                         ; no error
err0Exit:
        EXT.L     D0                            ; D0.W = error
        MOVE.L    D0,scpResult(A6)              ; the function result
        MOVEQ     #0,D0                         ; no arguments
StdExit_SCRAPMGR:
        MOVEM.L   (SP)+,D2-D7/A2-A4             ; D0.W = length of the arguments
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; return address
        ADDA.W    D0,SP                         ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; goHome0                                                                                   $0126A0
;
; Returns to the caller with no error.
;
; Name:  Apple, ScrapMgr.a:318
; In:    none
; Out:   D0.L  0, with the condition codes
; Uses:  D0
; Apple: Toolbox/ScrapMgr/ScrapMgr.a:318-321
;---------------------------------------------------------------------------------------------------
goHome0:
        MOVEQ     #0,D0
goHome_SCRAPMGR:
        RTS                                     ; D0 and the condition codes are the result

;---------------------------------------------------------------------------------------------------
; LoadScrap                                                                                 $0126A4
;
; Reads the scrap from the file into memory.
;
; FUNCTION LoadScrap: LONGINT
;
; In:    none
; Out:   4(SP).L  result code
; Uses:  D0, A0, A1
; Apple: Toolbox/ScrapMgr/ScrapMgr.a:323-340
;---------------------------------------------------------------------------------------------------
LoadScrap:
        BSR.W     StdEntry_SCRAPMGR
        BNE.S     err0Exit                      ; error
        TST.W     D6
        BNE.S     ok0Exit                       ; in memory, or no scrap: no operation
        MOVE.L    D4,D0                         ; length
        _NewHandle
        BNE.S     err0Exit
        MOVE.L    A0,(A4)+                      ; ScrapHandle
        ; This adds 1 to the long of ScrapCount and ScrapState. ScrapState changes from 0 to 1: in
        ; memory. It stays 1 also if the _Read after it gives an error.
        ADDQ.L    #1,(A4)+
        MOVE.L    D4,D0
        BSR.S     SetupRW2                      ; read all from the start
        _Read
        BRA.S     err0Exit

;---------------------------------------------------------------------------------------------------
; SetupRW                                                                                   $0126C0
;
; Prepares the parameter block to read or write the scrap file from its start.
;
; Name:  Apple, ScrapMgr.a:359
; In:    D0.L  number of bytes
;        D5.L  handle of the memory
;        A3  the parameter block
; Out:   A0  the parameter block
; Uses:  A0
; Apple: Toolbox/ScrapMgr/ScrapMgr.a:359-368
;
;---------------------------------------------------------------------------------------------------
SetupRW:
        MOVEA.L   D5,A0

;---------------------------------------------------------------------------------------------------
; SetupRW2                                                                                  $0126C2
;
; Does the same for a handle in A0.
;
; Name:  Apple, ScrapMgr.a:361
; In:    D0.L  number of bytes
;        A0  handle of the memory
;        A3  the parameter block
; Out:   A0  the parameter block
; Uses:  A0
; Apple: Toolbox/ScrapMgr/ScrapMgr.a:361-368
;---------------------------------------------------------------------------------------------------
SetupRW2:
        MOVE.L    (A0),ioBuffer(A3)
        MOVE.L    D0,ioReqCount(A3)
        MOVE.W    #fsFromStart,ioPosMode(A3)
        CLR.L     ioPosOffset(A3)
        MOVEA.L   A3,A0
        RTS

;---------------------------------------------------------------------------------------------------
; ZeroScrap                                                                                 $0126D8
;
; Makes the scrap empty, or makes the first scrap. The scrap stays where it is: in memory or in the
; file. ScrapCount changes, which tells the programs that there is a new scrap.
;
; FUNCTION ZeroScrap: LONGINT
;
; In:    none
; Out:   4(SP).L  result code
; Uses:  D0, A0, A1
; Apple: Toolbox/ScrapMgr/ScrapMgr.a:382-411
;---------------------------------------------------------------------------------------------------
ZeroScrap:
        BSR.W     StdEntry_SCRAPMGR
        BNE.S     err0Exit                      ; error
        MOVE.L    D0,ScrapSize                  ; 0: StdEntry_SCRAPMGR gave no error
        ; The count must stay positive, because ScrapState gets this value below. NEG corrects all
        ; values but $8000, which stays negative. A scrap in memory then counts as no scrap,
        ; until the next ZeroScrap.
        ADDQ.W    #8,ScrapCount-ScrapHandle(A4)
        BPL.S     ZeroScrap.positive
        NEG.W     ScrapCount-ScrapHandle(A4)
ZeroScrap.positive:
        TST.W     D6
        BEQ.S     ZeroScrap.zeroDisk            ; in the file
        BGT.S     ZeroScrap.zeroMem             ; in memory
        _NewHandle                              ; no scrap: make a block of 0 bytes
        BRA.S     ZeroScrap.zsExit
ZeroScrap.zeroMem:
        MOVEA.L   D5,A0
        _SetHandleSize                          ; 0 bytes
        ; This is a bug: the code after this does not examine the result of _NewHandle. If there is
        ; no memory, ScrapHandle is 0, but ScrapState tells that the scrap is in memory. Then each
        ; subsequent ZeroScrap changes the size of handle 0 and gives nilHandleErr, also when there
        ; is memory again. UnloadScrap ends this. The source of 1994 has the same code.
ZeroScrap.zsExit:
        MOVE.L    A0,(A4)+                      ; ScrapHandle
        MOVE.W    (A4)+,(A4)                    ; ScrapState = ScrapCount: positive = in memory
        BRA.S     err0Exit
ZeroScrap.zeroDisk:
        CLR.L     ioLEOF(A0)
        _SetEOF
        BRA.S     err0Exit

;---------------------------------------------------------------------------------------------------
; DoGet                                                                                     $012708
;
; Copies some bytes of the scrap from memory or from the file.
;
; In:    D3.L  offset in the scrap
;        D0.L  number of bytes
;        A1  the destination
;        D5, D6, A3  from StdEntry_SCRAPMGR
; Out:   D0.W  error, with the condition codes
; Uses:  D0, A0, A2
; Apple: Toolbox/ScrapMgr/ScrapMgr.a:436-453
;---------------------------------------------------------------------------------------------------
DoGet:
        TST.W     D6
        BEQ.S     DoGet.getDisk                 ; in the file
        MOVEA.L   D5,A2
        MOVEA.L   (A2),A0
        ADDA.L    D3,A0                         ; the source
        _BlockMove
        BRA.S     goHome0
        ; The next call uses D5 as a handle, but D5 is 0 here. The two values that are incorrect get
        ; new values below.
DoGet.getDisk:
        BSR.S     SetupRW
        MOVE.L    D3,ioPosOffset(A0)
        MOVE.L    A1,ioBuffer(A0)
        _Read
        RTS

;---------------------------------------------------------------------------------------------------
; GetScrap                                                                                  $012724
;
; Looks for an item of a type in the scrap, and copies its data to a handle. The scrap is a list of
; items. Each has a type, a length and the data, and starts at an even offset.
;
; FUNCTION GetScrap(hDest: Handle; theType: ResType; VAR offset: LONGINT): LONGINT
;
; In:    4(SP).L  address of the variable for the offset
;        8(SP).L  the type
;        12(SP).L  a handle for the data. The routine changes its size. 0 = do not copy.
; Out:   16(SP).L  length of the data, or an error: noTypeErr if there is no such item
;        the variable  offset of the data in the scrap
; Uses:  D0-D7, A0-A4. D2-D7 and A2-A4 change only if ZeroScrap gives an error in FailSafe
; Apple: Toolbox/ScrapMgr/ScrapMgr.a:457-535
;---------------------------------------------------------------------------------------------------
GetScrap:
        BSR.W     StdEntry_SCRAPMGR
        BNE.S     err12Exit                     ; error
        BSR.W     FailSafe                      ; make an empty scrap if there is none
        BMI.S     err12Exit
        MOVEQ     #0,D3                         ; D3 = offset in the scrap
GetScrap.readNext:
        CMP.L     D4,D3                         ; the end of the scrap?
        BGE.S     GetScrap.notFound
        MOVEQ     #scrapHdrSize,D0              ; read the header of the item
        LEA       -scrapHdr(A6),A1
        BSR.S     DoGet
        BNE.S     err12Exit
GetScrap.okRead:
        ADDQ.L    #scrapHdrSize,D3              ; now the offset of the data
        MOVE.L    (A1)+,D7                      ; type
        CMP.L     gsType(A6),D7
        BEQ.S     GetScrap.foundIt              ; A1 = the address of the length
        ADD.L     (A1)+,D3                      ; go after the data
        ADDQ.L    #1,D3                         ; the next even offset
        ; D0 is 0 here, because DoGet gave no error. Thus the instruction clears bit 0.
        BCLR      D0,D3
        BRA.S     GetScrap.readNext
GetScrap.notFound:
        MOVEQ     #noTypeErr,D0
        BRA.S     GetScrap.err12LExit
GetScrap.foundIt:
        MOVEA.L   gsOffset(A6),A2
        MOVE.L    D3,(A2)
        MOVE.L    (A1),D0
        MOVE.L    D0,gsResult(A6)               ; the length, if there is no error after this
        MOVE.L    gsHDest(A6),D1
        BEQ.S     GetScrap.go12Exit             ; 0: only the length and the offset are necessary
        MOVEA.L   D1,A0
        _SetHandleSize
        BNE.S     err12Exit
        MOVE.L    (A1),D0                       ; length
        MOVEA.L   (A0),A1                       ; the destination
        BSR.S     DoGet
        BEQ.S     GetScrap.go12Exit             ; no error
err12Exit:
        EXT.L     D0                            ; D0.W = the result of GetScrap or PutScrap
GetScrap.err12LExit:
        MOVE.L    D0,gsResult(A6)
GetScrap.go12Exit:
        MOVEQ     #$C,D0                        ; length of the arguments
        BRA.W     StdExit_SCRAPMGR

;---------------------------------------------------------------------------------------------------
; FailSafe                                                                                  $012782
;
; Makes an empty scrap if there is none. GetScrap and PutScrap call it.
;
; In:    D4-D6, A3, A4, A6  from StdEntry_SCRAPMGR
; Out:   D4-D6, A3, A4  new values. The condition code N is 0.
; Uses:  D0, D4-D6, A0-A4. The exit to the program after an error also changes D2, D3, D7, A6
; Apple: Toolbox/ScrapMgr/ScrapMgr.a:543-553
;---------------------------------------------------------------------------------------------------
FailSafe:
        TST.W     D6
        BGE.S     FailSafe.done                 ; there is a scrap
        SUBQ.W    #4,SP
        _ZeroScrap
        MOVE.L    (SP)+,D0
        ; This is a bug: this goes to the exit of the caller, but the return address of FailSafe is
        ; still on the stack. Thus the MOVEM at the exit starts 4 bytes too low, and the program
        ; gets incorrect values in D2-D7 and A2-A4. UNLK corrects the stack pointer. The result code
        ; is correct. This occurs only if ZeroScrap gives an error, for example when the memory is
        ; full. It has no effect on TextEdit. TECopy calls ZeroScrap first, and then ScrapState is
        ; positive also after an error. TEPaste gets the registers again from its frame.
        BMI.S     err12Exit
        BSR.W     StdSetup                      ; the variables changed: put them in the registers again
FailSafe.done:
        RTS

;---------------------------------------------------------------------------------------------------
; PutScrap                                                                                  $012794
;
; Adds an item to the end of the scrap. The routine does not look for an item of the same type. The
; program must call ZeroScrap first.
;
; FUNCTION PutScrap(length: LONGINT; theType: ResType; source: Ptr): LONGINT
;
; In:    4(SP).L  address of the data
;        8(SP).L  the type
;        12(SP).L  length of the data
; Out:   16(SP).L  result code
; Uses:  D0-D7, A0-A4. D2-D7 and A2-A4 change only if ZeroScrap gives an error in FailSafe
; Apple: Toolbox/ScrapMgr/ScrapMgr.a:576-601
;---------------------------------------------------------------------------------------------------
PutScrap:
        BSR.W     StdEntry_SCRAPMGR
        ; There is no check of the error from StdEntry_SCRAPMGR. _Write then gives rfNumErr.
        BSR.S     FailSafe                      ; make an empty scrap if there is none
        BMI.S     err12Exit
        BSR.W     SetupRW                       ; only ioPosMode is important
        ; The type and the length on the stack have the same form as the header of an item. Thus the
        ; routine writes the 2 arguments directly.
        MOVEQ     #scrapHdrSize,D0
        LEA       psType(A6),A0
        BSR.S     DoPut                         ; the code after this ignores an error here. The result is that of the second call
        MOVEA.L   psSource(A6),A0
        MOVE.L    psLength(A6),D0
        MOVEQ     #-2,D1                        ; mask: an even number
        ADDQ.L    #1,D0                         ; an odd length: also write the byte after the data
        AND.L     D1,D0
        BSR.S     DoPut
        ; This is a bug: the routine changes ScrapSize also after an error. If the memory is full,
        ; ScrapSize is larger than the block. A subsequent GetScrap can then read after the end of
        ; the block. Apple corrected this later.
        MOVE.L    D4,-(A4)                      ; ScrapSize is before ScrapHandle
        BRA.S     err12Exit

;---------------------------------------------------------------------------------------------------
; DoPut                                                                                     $0127BC
;
; Writes bytes to the end of the scrap, in memory or in the file.
;
; Name:  Apple, ScrapMgr.a:603
; In:    A0  address of the bytes
;        D0.L  number of bytes
;        D4.L  size of the scrap
;        D5, D6, A3  from StdEntry_SCRAPMGR
; Out:   D4.L  the new size, also after an error
;        D0.W  error
; Uses:  D0-D2, D4, A0, A1
; Apple: Toolbox/ScrapMgr/ScrapMgr.a:603-648. This ROM does not have the correction after an error.
;---------------------------------------------------------------------------------------------------
DoPut:
        MOVE.L    D4,ioPosOffset(A3)            ; the end of the file
        ADD.L     D0,D4
        TST.W     D6
        BEQ.S     DoPut.putDisk                 ; in the file
        MOVEA.L   D5,A1
        _PtrAndHand
        RTS
DoPut.putDisk:
        MOVE.L    A0,ioBuffer(A3)
        MOVE.L    D0,ioReqCount(A3)
        MOVEA.L   A3,A0
        _Write
        RTS
