; _DRVR_40_.XPP.s
; DRVR 40: the AppleTalk driver .XPP
; $037020-$037A28
;
; This driver connects a program to a file server. It has the workstation side of the AppleTalk
; Session Protocol (ASP), and one call for the commands of AFP, the protocol of the file server. It
; sends and receives only through the driver .ATP (_DRVR_10_.ATP.s). XPPOpen gives an error if
; AppleTalk does not have the printer port.
;
; CALLS. All are Control calls. Read, Write and Status calls have no function. The driver has no
; work for KillIO, but then the Device Manager ends the calls in the driver queue with abortErr.
;
;     255, 254   openSess, closeSess
;     253, 252   userCommand, userWrite: send a command, without or with data for the server
;     251        getStatus: gets the status of a server without a session
;     250        afpCall: an AFP command. The driver makes the ASP calls for it
;     249        getParms: gets the limits of the driver
;     248, 247   abortOS stops an openSess, and closeAll closes all sessions
;
; VARIABLES. AGBHandle has the handle of a block of 16 bytes for AppleTalk. XPPOpen makes this block
; if there is none. Its first long points to the variables of .XPP, a block of 48 bytes:
;
;     0      the DCE
;     4      xvCount, a counter. It gives the high byte of the session number
;     6      xvMaxSess, 10
;     8      xvSessions, 10 pointers to session control blocks
;
; The program supplies the session control block (SCB) in openSess or in an AFP login. These are its
; fields:
;
;     0      the code of the last attention from the server
;     2      scbState: opening, open, aborted, closing or lost. scbServID is at 3
;     4      scbRefNum, the session number. scbSocket is at 6
;     8      scbServer, the address of the server. scbSeqNum is at $C
;     $10    scbTickler, an ATP parameter block for the tickle packets and for the close
;     $42    scbListener, an ATP parameter block for the requests of the server
;     $74    scbTimer, a VBL task
;     $82    scbRequests, the queue of the calls that wait in this session
;     $86    scbTemp, 50 bytes for a buffer data structure (BDS) or a parameter block
;     $B8    scbAttn, the attention routine of the program
;
; The parameter block of a command also has space for the driver. An ATP parameter block is at $32
; (ccbStart), and the BDS for the answer is at $64. A userWrite has a second ATP parameter block and
; a second BDS after that.
;
; HOW A CALL WORKS. XPPNextReq removes the call from the queue of the driver and starts the next
; one. Thus many calls and sessions can operate at the same time. Each step ends with an
; asynchronous call to .ATP in XPPCallATP. A3 has the completion routine, which is the next step. To
; follow a call, look at the LEA to A3 before each branch to XPPCallATP. At the end of an openSess
; or a command, ASPEndRequest removes the call from the queue of the SCB. The driver completes these
; calls without IODone. The calls getParms, abortOS and closeAll stay in the queue of the driver and
; end with IODone. A call with an incorrect parameter also ends there.
;
; A SESSION. ASPOpenSCB gets a socket from .ATP, and ASPOpenSktDone sends the open request to the
; server. If the server accepts it, ASPOpenGood starts 3 things:
;
;     1. scbListener waits for a request of the server (ASPListen).
;     2. scbTickler tells the server each 30 seconds that this Macintosh is there. It is one ATP
;        request with no limit of tries, thus .ATP does the work.
;     3. scbTimer ends the session if no packet comes from the server for 2 minutes (ASPTimer).
;
; A close stops the timer and the tickle packets, and then tells the server. After that it stops the
; commands that wait, and closes the socket. If the server closed the session or is silent, the
; driver does the same, but does not tell the server. At the end of each close, the attention
; routine gets the code 0, if the program gave one.
;
; PACKETS FROM THE SERVER. The answer to a command is the response to its ATP request, and
; ASPCmdReply receives it. The requests of the server go to ASPServerReq: a tickle, a close, an
; attention, or the request for the data of a userWrite. The data of a write does not go out with
; the command. ASPSendData sends it when this request comes. The write is complete when the answer
; is here and .ATP does not send data at that time. Thus ASPCmdReply or ASPDataSent completes it.
;
; AFP. AFPStart selects the ASP call from the first byte of the command, and AFPPartDone looks if
; one more step is necessary. A login opens a session and then sends the command. A logout is only a
; closeSess. A read or a write goes in parts of 4624 bytes, the largest data of one ATP transaction.
; During an AFP call, the high byte of csCode is $FF.
;
; THE HOOK. A patch can put a routine into xppHook, in the block of AGBHandle. XPPControl calls it
; for each call, and AFPPartDone calls it after each part of an AFP call.
;
; WHERE TO START. Read XPPControl, XPPCallATP and XPPNextReq first. Then follow ASPOpenByUser to
; ASPOpenGood, and ASPUserCmd to ASPEndRequest.
;
; FAULTS. XPPOpen, XPPNextReq, XPPClose, ASPCmdReply and AFPPartDone have faults. ASPKillReqs and
; ASPListen have faults too.

        DC.L      $C0000A08,$0000007C           ; header of a heap block: its length with this header, then the relative handle
_DRVR_40_.XPP:
        DC.W      $4400                         ; drvrFlags: lock in memory, and accept Control calls
        DC.W      0,0,0                         ; no drvrDelay, no events, no menu
        DC.W      XPPOpen-_DRVR_40_.XPP
        DC.W      XPPIgnore-_DRVR_40_.XPP       ; Read and Write: not used
        DC.W      XPPControl-_DRVR_40_.XPP
        DC.W      XPPIgnore-_DRVR_40_.XPP       ; Status: not used
        DC.W      XPPClose-_DRVR_40_.XPP
        DC.B      4,'.XPP'
        DC.B      0,5,0                         ; 5 = the version. XPPOpen puts the same number into the DCE

;---------------------------------------------------------------------------------------------------
; XPPOpen                                                                                   $037042
;
; The Open routine of .XPP. This driver is the workstation side of the AppleTalk Session Protocol
; (ASP). A program uses it to open a session with a file server and to send commands to it. The
; driver also has code for some commands of AFP, the protocol of the file server. It sends all its
; packets through the driver .ATP.
;
; The routine makes the variables of the driver: the pointer to the DCE, a counter, and a table for
; 10 sessions. The data of each session is in a session control block (SCB), which the program
; supplies.
;
; Name:  ours
; In:    A1.L  device control entry (DCE)
; Out:   D0.W  0, portInUse = AppleTalk is not open, or an error of the Memory Manager
; Uses:  D0, D1, A0, A2
; Doc:   SpInside Macintosh, AppleTalk Manager, "Calling the .XPP Driver". Inside AppleTalk, second
;        edition, chapter 11
;---------------------------------------------------------------------------------------------------
XPPOpen:
        MOVEA.L   AGBHandle,A0
        MOVE.L    A0,D1
        ADDQ.L    #1,D1                         ; -1 = there is no block
        BNE.S     XPPOpen.haveBlock
        MOVEQ     #agbSize,D0
        DC.W      $A722                         ; _NewHandle: in the system heap, all 0
        BNE.S     XPPOpen.exit
        MOVE.L    A0,AGBHandle
XPPOpen.haveBlock:
        MOVEA.L   (A0),A2
        TST.L     (A2)                          ; the variables
        BNE.S     XPPOpen.open                  ; the driver is open
        MOVEQ     #portInUse,D0                 ; the error for the 2 tests below
        MOVE.B    PortBUse,D1
        BMI.S     XPPOpen.exit                  ; bit 7 = 1: the port is not in use
        ANDI.B    #$F,D1                        ; who uses the port?
        SUBQ.B    #1,D1                         ; 1 = AppleTalk
        BNE.S     XPPOpen.exit
        BSET      #xppLoadedBit,PortBUse
        MOVEA.L   A0,A2
        MOVEQ     #8+10*4,D0
        _NewPtrSysClear
        BNE.S     XPPOpen.exit                  ; no memory. The bit in PortBUse stays 1
        MOVEA.L   (A2),A2
        MOVE.L    A0,(A2)
        MOVE.B    #5,dCtlQueue+1(A1)            ; version 5
        MOVE.B    #10,xvMaxSess(A0)
        MOVE.L    A1,(A0)                       ; the DCE
XPPOpen.open:
        MOVEQ     #0,D0
XPPOpen.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; XPPControl                                                                                $037090
;
; The Control routine of .XPP. The codes 247 to 255 are the calls, and all others are an error.
; It has no work for KillIO, but then the Device Manager ends the calls in the driver queue.
;
; XPPNextReq also calls this routine, for the next request in the queue of the driver.
;
; Name:  ours
; In:    A0.L  parameter block
; Out:   KillIO returns with an RTS. All others complete through IODone or through their completion
;        routine
; Uses:  D0-D3, A0-A3, and what the completion routine, the attention routine and the routine in
;        xppHook change
; Apple: the codes: MPW ATalkEqu.a:430-438
;---------------------------------------------------------------------------------------------------
XPPControl:
        BSR.S     CallXPPHook
        MOVE.W    csCode(A0),D2
        SUBQ.W    #1,D2                         ; 1 = KillIO
        BNE.S     XPPControl.call
        RTS
XPPControl.call:
        MOVEQ     #controlErr,D0
        SUBI.W    #closeAll-1,D2                ; with the 1 from above: 0 = closeAll
        BLT.W     XPPDone
        CMPI.W    #openSess-closeAll,D2
        BGT.W     XPPDone
        ADD.W     D2,D2
        LEA       XPPControl.calls(PC),A3
        ADDA.W    D2,A3
        MOVEA.W   (A3),A3
        LEA       _DRVR_40_.XPP(PC),A2
        ADDA.L    A2,A3
XPPJump:
        JMP       (A3)                          ; A0 = the parameter block
XPPControl.calls:
        DC.W      ASPCloseAll-_DRVR_40_.XPP     ; 247 closeAll
        DC.W      ASPAbortOS-_DRVR_40_.XPP      ; 248 abortOS
        DC.W      ASPGetParms-_DRVR_40_.XPP     ; 249 getParms
        DC.W      AFPStart-_DRVR_40_.XPP        ; 250 afpCall
        DC.W      ASPGetStatus-_DRVR_40_.XPP    ; 251 getStatus
        DC.W      ASPUserCmd-_DRVR_40_.XPP      ; 252 userWrite
        DC.W      ASPUserCmd-_DRVR_40_.XPP      ; 253 userCommand
        DC.W      ASPCloseByUser-_DRVR_40_.XPP  ; 254 closeSess
        DC.W      ASPOpenByUser-_DRVR_40_.XPP   ; 255 openSess

;---------------------------------------------------------------------------------------------------
; CallXPPHook                                                                               $0370D2
;
; Calls the routine at xppHook, if there is one. The ROM does not install such a routine in this
; driver. A patch can thus see each call of .XPP before the driver does its work. AFPPartDone also
; calls it, when a part of an AFP call is complete.
;
; Name:  ours
; In:    A0.L  parameter block
; Out:   the result of the routine
; Uses:  D3, A2, and what the routine in xppHook changes
;---------------------------------------------------------------------------------------------------
CallXPPHook:
        MOVEA.L   AGBHandle,A2
        MOVEA.L   (A2),A2
        MOVE.L    xppHook(A2),D3
        BEQ.S     CallXPPHook.done
        MOVEA.L   D3,A2
        JSR       (A2)
CallXPPHook.done:
        RTS

;---------------------------------------------------------------------------------------------------
; XPPClose                                                                                  $0370E4
;
; The Close routine of .XPP. If its table has a session, the driver stays open. The routine does not
; release the memory of the variables. The next XPPOpen gets a new block, and this one stays in the
; system heap.
;
; Name:  ours
; In:    none
; Out:   D0.L  0, or closErr = the table has a session, in each state
; Uses:  D0, A1, A2
;---------------------------------------------------------------------------------------------------
XPPClose:
        BSR.W     ASPAnySess
        BNE.S     XPPClose.noSession            ; no session
        MOVEQ     #closErr,D0
        RTS
XPPClose.noSession:
        BCLR      #xppLoadedBit,PortBUse
        MOVEA.L   AGBHandle,A2
        MOVEA.L   (A2),A2
        CLR.L     (A2)                          ; the driver has no variables
        MOVEQ     #0,D0
        RTS
ASPCloseAll:
        ; Control call 247: close all sessions. This closes one session. At its end, ASPCloseSktDone
        ; comes here again for the next one. But if a closeSess call of the program waits for this
        ; session, ASPCloseSktDone completes that call, and the closeAll call does not end.
        BSR.W     ASPAnySess
        BNE.W     XPPGood                       ; the table is empty: complete the call
        MOVE.B    #ssClosing,scbState(A2)
        BRA.W     ASPCloseSCB
ASPAbortOS:
        ; Control call 248: stop an open call that waits for the server. This is possible only after
        ; ATP opens the socket, while the request to the server waits. The open call then ends with
        ; reqAborted. While ATP closes the socket after an error of the open call, the abort call
        ; also gives 0, but the open call keeps its error.
        MOVEA.L   abortSCBPtr(A0),A2
        MOVE.W    SR,-(SP)
        MOVE.W    #sccLockout,SR
        MOVEA.L   scbRequests(A2),A1
        MOVE.L    A1,D0
        BEQ.S     ASPAbortErr                   ; no call waits
        CMPI.B    #openSess,csCode+1(A1)
        BNE.S     ASPAbortErr                   ; it is not an open call
        LEA       scbListener(A2),A1
        CMPI.W    #openATPSkt,csCode(A1)
        BEQ.S     ASPAbortErr                   ; ATP opens the socket: not possible
        MOVE.B    #ssAborted,scbState(A2)
        MOVE.W    (SP)+,SR
        LEA       scbTickler(A2),A0
        LEA       XPPGood(PC),A3                ; then complete the abort call
ASPKillSend:
        ; Stop the ATP request in the parameter block A1. A0 = the parameter block for this call, A3
        ; = its completion routine.
        MOVE.L    A1,aKillQEl(A0)
        MOVE.W    #killSendReq,D0

;---------------------------------------------------------------------------------------------------
; XPPCallATP                                                                                $037150
;
; Makes an asynchronous call to the driver .ATP. The work continues in the completion routine. Thus
; .XPP does not wait, and many sessions can operate at the same time.
;
; If the Device Manager cannot give the call to .ATP, it does not call the completion routine. For
; these 2 errors, the routine calls it here.
;
; Name:  ours
; In:    D0.W  control code for .ATP
;        A0.L  parameter block with the parameters
;        A3.L  completion routine, or 0
; Out:   D0.W  result of the trap
; Uses:  D0, and what the completion routine in A3 changes
;---------------------------------------------------------------------------------------------------
XPPCallATP:
        MOVE.W    D0,csCode(A0)
        MOVE.L    A3,ioCompletion(A0)
        MOVE.W    #atpRefNum,ioRefNum(A0)
        DC.W      $A404                         ; _Control, asynchronous
        BEQ.S     XPPCallATP.done
        CMPI.W    #notOpenErr,D0
        BEQ.S     XPPCallATP.notSent
        CMPI.W    #badUnitErr,D0
        BEQ.S     XPPCallATP.notSent
XPPCallATP.done:
        RTS
XPPCallATP.notSent:
        TST.L     ioCompletion(A0)
        BEQ.S     XPPCallATP.done
        TST.W     D0                            ; a completion routine gets these condition codes
        JMP       (A3)
ASPAbortErr:
        ; ASPAbortOS found no open call that it can stop.
        MOVE.W    (SP)+,SR
        MOVE.W    #cbNotFound,D0
        BRA.S     XPPDone
ASPGetParms:
        ; Control call 249: the limits of this driver.
        MOVE.W    #maxCmdSize,aspMaxCmdSize(A0)
        MOVE.W    #quantumSize,aspQuantumSize(A0)
        BSR.W     GetXPPVars
        MOVEQ     #0,D0
        MOVE.B    xvMaxSess(A1),D0
        MOVE.W    D0,numSesss(A0)

;---------------------------------------------------------------------------------------------------
; XPPGood                                                                                   $03719C
;
; Completes the current request of the driver with the result 0. The entry XPPDone does the same
; with the result in D0. This is only for requests that are in the queue of the driver.
;
; Name:  ours
; In:    D0.W  XPPDone: the result
; Out:   goes to IODone
; Uses:  D0-D2, A0, A1, and what the completion routine changes
;---------------------------------------------------------------------------------------------------
XPPGood:
        MOVEQ     #0,D0
XPPDone:
        BSR.W     GetXPPVars
        MOVEA.L   (A1),A1                       ; the DCE
        MOVEA.L   JIODone,A0
        JMP       (A0)
XPPDoneAFP:
        ; Complete a request, possibly from AFPStart. AFPStart changes csCode, and the high byte is
        ; then $FF. Put the code of the caller back.
        TST.B     csCode(A0)
        BPL.S     XPPDone
        MOVE.W    #afpCall,csCode(A0)
        BRA.S     XPPDone
ASPOpenByUser:
        ; Control call 255: open a session. First get a socket from ATP, then send the request and
        ; wait for the answer.
        MOVEA.L   scbPointer(A0),A2
        MOVE.L    serverAddr(A0),D3
        MOVE.L    attnRoutine(A0),D2
ASPOpenSCB:
        BSR.W     ASPAddSess                    ; also for an AFP login. D1 = the new scbRefNum
        BNE.S     XPPDoneAFP                    ; too many sessions
        MOVE.B    #ssOpening,scbState(A2)
        MOVE.L    D2,scbAttn(A2)
        MOVE.W    D1,sessRefnum(A0)
        MOVE.L    D3,scbServer(A2)
        MOVE.B    D3,scbListenSkt(A2)
        MOVE.L    A0,scbRequests(A2)            ; the SCB keeps this request
        BSR.W     XPPNextReq                    ; the driver is free for the next request
        LEA       scbListener(A2),A0            ; all 0: ATP selects the socket and accepts packets from all addresses
        MOVE.W    #openATPSkt,D0
        LEA       ASPOpenSktDone(PC),A3
        BRA.W     XPPCallATP

;---------------------------------------------------------------------------------------------------
; ASPOpenSktDone                                                                            $0371F8
;
; Completion routine in an open call: the socket is open. It sends the open request to the server.
; The answer has only the 4 user bytes of ATP and no data, thus the BDS has an empty buffer.
;
; Name:  ours
; In:    D0.W  result, with its condition codes
;        A0.L  scbListener in the SCB
; Out:   none
; Uses:  D0-D3, A0-A3, and what the completion routine, the attention routine and the routine in
;        xppHook change
;---------------------------------------------------------------------------------------------------
ASPOpenSktDone:
        LEA       -scbListener(A0),A2           ; A2 = the SCB
        BMI.W     ASPOpenError                  ; no socket: the open call ends
        MOVE.B    atpSocket(A0),scbSocket(A2)
        LEA       atpSocket(A0),A3
        MOVE.W    #1<<atpXOBit,(A3)+            ; no static socket. Exactly-once: ATP gives the server this request only one time
        MOVE.L    scbServer(A2),(A3)+           ; addrBlock
        CLR.W     (A3)+                         ; reqLength: no data
        CLR.L     (A3)+                         ; reqPointer
        LEA       scbTemp(A2),A1
        MOVE.L    A1,(A3)+                      ; bdsPointer
        MOVE.B    #1,(A3)+                      ; numOfBuffs: one packet in the answer
        MOVEA.L   scbRequests(A2),A1            ; the open call of the program
        MOVE.B    aspTimeout(A1),(A3)           ; timeoutVal
        ADDQ.W    #2,A3                         ; go around numOfResps
        MOVE.B    aspRetry(A1),(A3)+            ; retryCount
        LEA       userData(A0),A1
        MOVE.B    #aspOpenSess,(A1)+
        MOVE.B    scbSocket(A2),(A1)+
        MOVE.W    #aspVersion,(A1)+
        LEA       ASPOpenReply(PC),A3
        MOVE.W    #sendRequest,D0
        BRA.W     XPPCallATP

;---------------------------------------------------------------------------------------------------
; ASPOpenReply                                                                              $03724A
;
; Completion routine in an open call: the answer of the server, or an error. If the server accepts
; the session, the work continues at ASPOpenGood. If not, the routine closes the socket and keeps
; the error code.
;
; Name:  ours
; In:    D0.W  result, with its condition codes
;        A0.L  scbListener in the SCB
; Out:   none
; Uses:  D0-D3, A0-A3, and what the completion routine, the attention routine and the routine in
;        xppHook change
;---------------------------------------------------------------------------------------------------
ASPOpenReply:
        LEA       -scbListener(A0),A2           ; A2 = the SCB
        BMI.S     ASPOpenReply.failed
        MOVE.W    #reqAborted,D0
        CMPI.B    #ssAborted,scbState(A2)       ; the answer came, but a program stopped the call before
        BEQ.S     ASPOpenReply.failed
        LEA       scbTemp+bdsUserData+4(A2),A1
        MOVE.W    -(A1),D0                      ; the error code of the server: user bytes 2 and 3
        BEQ.S     ASPOpenGood                   ; 0: the session is open
        BMI.S     ASPOpenReply.failed           ; negative: an ASP error code
        MOVE.W    #aspParamErr,D0               ; positive: no such code
ASPOpenReply.failed:
        CMPI.W    #reqFailed,D0                 ; no answer
        BNE.S     ASPOpenReply.closeSkt
        MOVE.W    #aspNoServers,D0
ASPOpenReply.closeSkt:
        MOVE.B    scbSocket(A2),atpSocket(A0)
        MOVE.W    D0,scbTemp(A2)                ; keep the error during the call
        MOVE.W    #closeATPSkt,D0
        LEA       ASPOpenFailed(PC),A3
        BRA.W     XPPCallATP

;---------------------------------------------------------------------------------------------------
; ASPOpenFailed                                                                             $03728A
;
; Completion routine: ATP closed the socket, because the session did not open. It removes the SCB
; from the table and completes the open call with the error.
;
; Name:  ours
; In:    A0.L  scbListener in the SCB
; Out:   none
; Uses:  D0-D3, A0-A3, and what the completion routine, the attention routine and the routine in
;        xppHook change
;---------------------------------------------------------------------------------------------------
ASPOpenFailed:
        LEA       -scbListener(A0),A2
        MOVE.W    scbTemp(A2),D0
ASPOpenError:
        MOVE.W    D0,D1
        BSR.W     ASPRemoveSess
        MOVE.W    D1,D0
        BRA.S     ASPOpenFailed.complete
ASPOpenGood:
        ; The session is open. The answer has the socket of the server for this session, and the
        ; number of the session. The requests go to this socket, but the tickle packets continue to
        ; go to the first socket of the server.
        MOVE.B    -(A1),scbServID(A2)           ; user byte 1
        MOVE.L    scbServer(A2),D3              ; the address with the first socket
        MOVE.B    -(A1),scbServer+3(A2)         ; user byte 0: the new socket
        MOVE.B    scbSocket(A2),atpSocket(A0)
        LEA       scbReqData(A2),A3
        MOVE.L    A3,reqPointer(A0)
        BSR.W     ASPListen                     ; wait for requests from the server
        ; Start the tickle packets. They tell the server that this Macintosh is there. This is one
        ; ATP request with no buffer for an answer and with no limit of tries. Thus ATP sends it
        ; again each 30 seconds, and .XPP has no work.
        LEA       scbTickler(A2),A0
        LEA       atpSocket(A0),A3
        MOVE.B    scbSocket(A2),(A3)+
        CLR.B     (A3)+                         ; atpFlags
        MOVE.L    D3,(A3)+                      ; addrBlock
        CLR.W     (A3)+                         ; reqLength
        CLR.L     (A3)+                         ; reqPointer
        CLR.L     (A3)+                         ; bdsPointer
        MOVE.W    #tickleInt,(A3)+              ; numOfBuffs = 0, timeoutVal = 30 seconds
        MOVE.W    #-1,(A3)+                     ; retryCount = $FF: no limit
        LEA       userData(A0),A3
        MOVE.B    #aspTickle,(A3)+
        MOVE.B    scbServID(A2),(A3)+
        CLR.W     (A3)+
        MOVE.W    #nSendRequest,D0
        SUBA.L    A3,A3                         ; no completion routine
        BSR.W     XPPCallATP
        ; Start the timer. If the server is silent for 2 minutes, ASPTimer ends the session. Each
        ; request for this session and each complete answer to a command sets the count to
        ; 2 minutes again.
        LEA       scbTimer+vblType(A2),A0
        MOVE.W    #vType,(A0)+
        LEA       ASPTimer(PC),A3
        MOVE.L    A3,(A0)+                      ; vblAddr
        MOVE.W    #tickleTime,(A0)              ; vblCount
        LEA       scbTimer(A2),A0
        _VInstall
        MOVEQ     #0,D0                         ; the result of the open call
        MOVE.B    #ssOpen,scbState(A2)
ASPOpenFailed.complete:
        MOVEA.L   scbRequests(A2),A0            ; the open call is the only one

;---------------------------------------------------------------------------------------------------
; ASPEndRequest                                                                             $037314
;
; Removes a request from the queue of an SCB and completes it. These requests are not in the queue
; of the driver. Thus the routine does not use IODone, and it calls the completion routine.
;
; The loop has no test for the end of the queue. The request must be there.
;
; Name:  ours
; In:    D0.W  result
;        A0.L  parameter block of the request
;        A2.L  SCB
; Out:   none
; Uses:  D0-D3, A0-A3, and what the completion routine, the attention routine and the routine in
;        xppHook change. If the request is not from AFPStart, D1-D3 and A0-A3 do not change
;---------------------------------------------------------------------------------------------------
ASPEndRequest:
        MOVE.L    A1,-(SP)
        MOVE.W    SR,-(SP)
        MOVE.W    #sccLockout,SR
        LEA       scbRequests(A2),A1
ASPEndRequest.find:
        CMPA.L    (A1),A0
        BEQ.S     ASPEndRequest.found
        MOVEA.L   (A1),A1
        BRA.S     ASPEndRequest.find
ASPEndRequest.found:
        MOVE.L    (A0),(A1)                     ; the link in the request stays there, see XPPNextReq
        MOVE.W    (SP)+,SR
        MOVEA.L   (SP)+,A1
ASPComplete:
        TST.W     csCode(A0)
        BMI.W     AFPPartDone                   ; a part of an AFP call
ASPCallBack:
        MOVEM.L   D1-D3/A0-A3,-(SP)
        MOVE.W    D0,ioResult(A0)               ; a caller that waits can then continue
        MOVE.L    ioCompletion(A0),D1
        BEQ.S     ASPEndRequest.done
        MOVEA.L   D1,A1
        TST.W     D0
        JSR       (A1)
ASPEndRequest.done:
        MOVEM.L   (SP)+,D1-D3/A0-A3
        RTS
ASPCloseByUser:
        ; Control call 254: close a session. AFPLogoutCall also comes here, and so does AFPPartDone
        ; if the server does not accept the user. The first steps are: stop the timer, stop the
        ; tickle packets and tell the server. Then the driver stops the requests that wait and
        ; closes the socket. Last, it calls scbAttn and completes the call.
        MOVE.W    sessRefnum(A0),D1
        BSR.W     ASPFindSess
        BNE.W     XPPDoneAFP                    ; no such session, or it is not open
        MOVE.B    #ssClosing,scbState(A2)
        BSR.W     XPPNextReq                    ; the driver is free for the next request
        BSR.W     ASPQueueReq                   ; the request waits in the queue of the SCB
ASPCloseSCB:
        LEA       scbTimer(A2),A0
        _VRemove
ASPStopTickle:
        LEA       ASPSendClose(PC),A3
        LEA       scbTemp(A2),A0                ; the parameter block for the kill call
        LEA       scbTickler(A2),A1
        BRA.W     ASPKillSend

;---------------------------------------------------------------------------------------------------
; ASPSendClose                                                                              $037380
;
; Completion routine in a close: the tickle packets stopped. It tells the server that the session
; closes. If the server closed the session, or is silent, this is not necessary. The request has one
; second and one more try, and the result is not important.
;
; Name:  ours
; In:    A0.L  scbTemp in the SCB
; Out:   none
; Uses:  D0-D3, A0-A3, and what the completion routine, the attention routine and the routine in
;        xppHook change
;---------------------------------------------------------------------------------------------------
ASPSendClose:
        LEA       -scbTemp(A0),A2               ; A2 = the SCB
        MOVEA.L   A0,A1
        LEA       scbTickler(A2),A0
        CMPI.B    #ssLost,scbState(A2)
        BEQ.S     ASPKillReqs
        LEA       atpSocket(A0),A3
        CLR.W     (A3)+                         ; no static socket, no flags
        MOVE.L    scbServer(A2),(A3)+           ; addrBlock
        CLR.W     (A3)+                         ; reqLength
        CLR.L     (A3)+                         ; reqPointer
        MOVE.L    A1,(A3)+                      ; bdsPointer = scbTemp
        CLR.W     (A1)+                         ; a BDS with an empty buffer
        CLR.L     (A1)+
        MOVE.B    #1,(A3)+                      ; numOfBuffs
        MOVE.B    #1,(A3)+                      ; timeoutVal: 1 second
        MOVE.W    #1,(A3)+                      ; retryCount = 1
        LEA       userData(A0),A3
        MOVE.B    #aspCloseSess,(A3)+
        MOVE.B    scbServID(A2),(A3)+
        CLR.W     (A3)+
        MOVE.W    #sendRequest,D0
        LEA       ASPKillReqs(PC),A3
        BRA.W     XPPCallATP

;---------------------------------------------------------------------------------------------------
; ASPKillReqs                                                                               $0373CC
;
; Completion routine in a close: stops all commands in the queue of the SCB. It stops one ATP
; request and is also the completion routine of that call. Thus it starts again from the head of the
; queue each time, until the queue is empty or has only the close call. Then it closes the socket.
;
; ATP completes each command with an error. ASPCmdReply then removes it from the queue.
;
; Name:  ours
; In:    A0.L  scbTickler in the SCB
; Out:   none
; Uses:  D0-D3, A0-A3, and what the completion routine, the attention routine and the routine in
;        xppHook change
;---------------------------------------------------------------------------------------------------
ASPKillReqs:
        LEA       -scbTickler(A0),A2            ; A2 = the SCB
        LEA       scbRequests(A2),A1
ASPKillReqs.next:
        MOVE.L    (A1),D1
        BEQ.S     ASPKillReqs.closeSkt          ; the end of the queue
        MOVEA.L   D1,A1
        CMPI.B    #closeSess,csCode+1(A1)       ; keep the close call
        BEQ.S     ASPKillReqs.next
        CMPI.B    #userWrite,csCode+1(A1)
        BNE.S     ASPKillReqs.killCmd
        ; A write can have a second active ATP call: the response with the write data. ATP keeps
        ; such a response until the server releases it. Here the routine releases it.
        MOVE.L    A0,D2
        MOVEA.L   A1,A0
        MOVEA.L   A1,A3
        BSR.W     ASPGetWriteBlk                ; its second parameter block
        EXG       A1,A3                         ; A1 = the write, A3 = this block
        MOVEA.L   D2,A0
        TST.W     ioResult(A3)
        BLE.S     ASPKillReqs.killCmd           ; not active
        MOVE.B    atpSocket(A3),atpSocket(A0)
        MOVE.L    addrBlock(A3),addrBlock(A0)
        MOVE.W    transID(A3),transID(A0)
        MOVE.W    #relRspCB,D0
        LEA       ASPKillReqs(PC),A3
        BRA.W     XPPCallATP
        ; A fault: there is no test of the result of the kill call. For an openSess call that
        ; waits, the ATP request is in scbListener, thus .ATP gives cbNotFound. The routine then
        ; finds the same call again, each time deeper on the stack.
ASPKillReqs.killCmd:
        LEA       ccbStart(A1),A1
        LEA       ASPKillReqs(PC),A3
        BRA.W     ASPKillSend
ASPKillReqs.closeSkt:
        MOVE.B    scbSocket(A2),atpSocket(A0)
        MOVE.W    #closeATPSkt,D0
        LEA       ASPCloseSktDone(PC),A3
        BRA.W     XPPCallATP

;---------------------------------------------------------------------------------------------------
; ASPCloseSktDone                                                                           $03743A
;
; Completion routine at the end of a close: ATP closed the socket. It removes the SCB from the table
; and calls scbAttn with the code 0. This code tells the program that the session is closed. Then it
; completes the close call.
;
; In the state ssLost, no call waits. If the queue is empty in the state ssClosing, ASPCloseAll
; started the close, and the next SCB follows. If not, the close call of the program is in the
; queue.
;
; Name:  ours
; In:    A0.L  scbTickler in the SCB
; Out:   none
; Uses:  D0-D3, A0-A3, and what the completion routine, the attention routine and the routine in
;        xppHook change
;---------------------------------------------------------------------------------------------------
ASPCloseSktDone:
        LEA       -scbTickler(A0),A2            ; A2 = the SCB
        MOVEA.L   scbRequests(A2),A0            ; the close call, or 0
        MOVE.B    scbState(A2),D2
        MOVE.W    scbRefNum(A2),D1
        MOVEA.L   scbAttn(A2),A3
        BSR.W     ASPRemoveSess                 ; gives D0 = 0
        MOVE.L    A3,D3
        BEQ.S     ASPCloseSktDone.noRoutine
        EXG       D0,D1                         ; D0 = scbRefNum, D1 = 0
        MOVEM.L   D2/A0/A2,-(SP)
        JSR       (A3)
        MOVEM.L   (SP)+,D2/A0/A2
        CLR.W     D0
ASPCloseSktDone.noRoutine:
        SUBQ.B    #ssLost,D2
        BEQ.S     ASPRTS
        MOVE.L    A0,D1                         ; does a close call wait?
        BEQ.W     ASPCloseAll                   ; no: close the next one
        BRA.W     ASPComplete                   ; the program can use the SCB again

;---------------------------------------------------------------------------------------------------
; XPPIgnore                                                                                 $037472
;
; The routine for Read, Write and Status calls. The driver does not have them. It clears the bit
; that shows an active driver, but does not set a result.
;
; Name:  ours
; In:    A1.L  DCE
; Out:   none
; Uses:  none
;---------------------------------------------------------------------------------------------------
XPPIgnore:
        BCLR      #drvrActive,dCtlFlags+1(A1)
ASPRTS:
        RTS
ASPUserCmd:
        ; Control calls 252 and 253: send a command to the server. userWrite also has data for the
        ; server. But this data does not go out with the command. The server sends a request for it
        ; when it has a buffer, see ASPSendData. AFP calls also come here.
        LEA       sessRefnum(A0),A3
        MOVE.W    (A3),D1
        BSR.W     ASPFindSess
        BNE.W     XPPDoneAFP                    ; no such session, or it is not open
        ADDQ.W    #4,A3                         ; A3 = cbSize
        MOVE.W    #aspSizeErr,D0
        CMPI.W    #maxCmdSize,(A3)
        BHI.W     XPPDoneAFP
        ; The first command of a session has the number 0. In chapter 11 of the AppleTalk book, the
        ; first number is 1.
        MOVE.W    scbSeqNum(A2),D1
        ADDQ.W    #1,scbSeqNum(A2)
        BSR.W     XPPNextReq                    ; the driver is free for the next request
        MOVE.W    D1,D0
        ; Make the ATP request in the memory at ccbStart.
        LEA       ccbStart+atpSocket(A0),A1
        MOVE.B    scbSocket(A2),(A1)+
        MOVE.B    #1<<atpXOBit,(A1)+            ; exactly-once: ATP gives the server this command only one time
        MOVE.L    scbServer(A2),(A1)+           ; addrBlock
        MOVE.W    (A3)+,(A1)+                   ; cbSize becomes reqLength
        MOVE.L    (A3)+,(A1)+                   ; cbPtr becomes reqPointer
        MOVE.L    A4,-(SP)
        LEA       ccbReplyBDS(A0),A4
        MOVE.L    A4,(A1)+                      ; bdsPointer
        MOVE.W    (A3)+,D3                      ; rbSize
        MOVE.L    (A3)+,D2                      ; rbPtr
        BSR.W     ASPBuildBDS                   ; D1 = the number of packets for the answer
        MOVEQ     #aspCommand,D2
        CMPI.B    #userWrite,csCode+1(A0)
        BNE.S     XPPIgnore.send
        ; A write. Prepare a second ATP parameter block and a BDS for the data, after the BDS of the
        ; answer. This block keeps the size of the data for ASPSendData, and the address of the
        ; request for ASPDataSent.
        MOVE.W    (A3),D3                       ; wdSize
        MOVE.W    D3,reqLength(A4)
        CLR.W     (A3)+                         ; wdSize gives the number of bytes sent
        MOVE.L    (A3)+,D2                      ; wdPtr
        CLR.W     ioResult(A4)                  ; not active
        MOVE.L    A0,reqPointer(A4)
        ADDA.W    #ioQElSize,A4                 ; the BDS for the data
        SWAP      D1                            ; keep the number of answer packets
        BSR.S     ASPBuildBDS
        SWAP      D1
        MOVEQ     #aspWrite,D2
XPPIgnore.send:
        MOVEA.L   (SP)+,A4
        MOVE.B    D1,(A1)+                      ; numOfBuffs
        MOVE.B    aspTimeout(A0),(A1)+          ; timeoutVal
        MOVE.W    #-1,(A1)+                     ; retryCount = $FF: no limit
        BSR.W     ASPQueueReq                   ; the request waits in the queue of the SCB
        LEA       ccbStart(A0),A0
        LEA       userData(A0),A1
        MOVE.B    D2,(A1)+
        MOVE.B    scbServID(A2),(A1)+
        MOVE.W    D0,(A1)+                      ; the sequence number
        LEA       ASPCmdReply(PC),A3
        MOVE.W    #nSendRequest,D0
        BRA.W     XPPCallATP

;---------------------------------------------------------------------------------------------------
; ASPCmdReply                                                                               $03751C
;
; Completion routine of a command: the answer came, or an error. It gives the size of the answer and
; the 4 result bytes to the program, and completes the call.
;
; For a write, the ATP response with the data can be active at this time. Then the routine only
; returns, and ASPDataSent completes the call. But no code keeps the result in D0. If it was
; aspBufTooSmall and the session is open, the program gets 0.
;
; Name:  ours
; In:    D0.W  result
;        A0.L  ATP parameter block, at ccbStart of the request
; Out:   none
; Uses:  D0-D3, A0-A3, and what the completion routine, the attention routine and the routine in
;        xppHook change
;---------------------------------------------------------------------------------------------------
ASPCmdReply:
        BSR.W     ASPReplySize                  ; A0 = the request, A1 = the BDS of the answer
        MOVE.L    bdsUserData(A1),cmdResult(A0) ; from the first packet
        MOVE.W    sessRefnum(A0),D1
        MOVE.W    D0,D2                         ; keep the result
        BSR.W     ASPFindSess                   ; A2 = the SCB, for each session in the table
        MOVE.W    D2,D0
        CMPI.W    #reqAborted,D0                ; ASPKillReqs stopped it
        BNE.S     ASPCmdReply.answer
        MOVE.W    #aspSessClosed,D0
        BRA.S     ASPCmdReply.end
ASPCmdReply.answer:
        MOVE.W    #tickleTime,scbTimer+vblCount(A2) ; the server is there
        CMPI.B    #userWrite,csCode+1(A0)
        BNE.S     ASPCmdReply.end
        BSR.W     ASPGetWriteBlk                ; the second parameter block
        TST.W     ioResult(A1)
        BGT.W     ASPRTS                        ; it is active
ASPCmdReply.end:
        BRA.W     ASPEndRequest

;---------------------------------------------------------------------------------------------------
; ASPBuildBDS                                                                               $03755C
;
; Makes a buffer data structure (BDS) for ATP: it divides a buffer into parts of 578 bytes, the
; maximum for one packet. ATP can send 8 packets for one request, thus the limit is 4624 bytes.
;
; If all parts are full, there is one more entry with the size 0. Only at the full 8 parts there is
; no such entry.
;
; Name:  ours
; In:    D2.L  address of the buffer
;        D3.W  its size
;        A4.L  memory for the BDS, 12 bytes for each entry
; Out:   D1.W  number of entries. The high word does not change
;        A4.L  the byte after the BDS
; Uses:  D1-D3, A4
;---------------------------------------------------------------------------------------------------
ASPBuildBDS:
        CMPI.W    #quantumSize,D3
        BLS.S     ASPBuildBDS.sizeOK
        MOVE.W    #quantumSize,D3
ASPBuildBDS.sizeOK:
        EXT.L     D3
        DIVS.W    #atpMaxData,D3                ; D3 = number of full parts, with the remainder in the high word
        MOVE.W    D3,D1
        BEQ.S     ASPBuildBDS.last
ASPBuildBDS.part:
        MOVE.W    #atpMaxData,(A4)+             ; bdsBuffSz
        MOVE.L    D2,(A4)+                      ; bdsBuffAdr
        ADDQ.W    #2,A4                         ; go around bdsDataSz
        CLR.L     (A4)+                         ; bdsUserData
        ADDI.L    #atpMaxData,D2
        SUBQ.W    #1,D3
        BNE.S     ASPBuildBDS.part
ASPBuildBDS.last:
        CMPI.W    #atpMaxNum,D1
        BEQ.S     ASPBuildBDS.done
        ADDQ.W    #1,D1
        SWAP      D3
        MOVE.W    D3,(A4)+                      ; the remainder
        MOVE.L    D2,(A4)+
        ADDQ.W    #2,A4
        CLR.L     (A4)+
ASPBuildBDS.done:
        RTS

;---------------------------------------------------------------------------------------------------
; XPPNextReq                                                                                $037598
;
; Removes the current request from the queue of the driver, but does not complete it. Then it starts
; the next request in this queue. The first request continues in the queue of its SCB, or only in
; ATP. Thus one long call does not stop the calls of the other sessions.
;
; The code does work that is usually for the Device Manager: it changes the queue in the DCE and
; calls XPPControl for the next request.
;
; It has a bug. It uses the link in the request as the new head of the queue, thus the request must
; be the head. This is not so if AFPPartDone starts the next part of an AFP call. That request was
; in the queue of its SCB, and its link points to the next request there. If there is one, the
; driver starts that other request a second time, while ATP uses its memory. If the SCB has only one
; request at a time, and the queue of the driver is empty, there is no problem.
;
; Name:  ours
; In:    A0.L  the request
; Out:   D0.L  0
; Uses:  D0, A1, and what the completion routine, the attention routine and the routine in xppHook
;        change, but not D1-D3, A0, A2 and A3
;---------------------------------------------------------------------------------------------------
XPPNextReq:
        BSR.W     GetXPPVars
        MOVEA.L   (A1),A1                       ; the DCE
        MOVE.W    SR,-(SP)
        MOVE.W    #sccLockout,SR
        BCLR      #drvrActive,dCtlFlags+1(A1)
        MOVE.L    (A0),dCtlQHead(A1)            ; the next request
        BNE.S     XPPNextReq.haveNext
        CLR.L     dCtlQTail(A1)
XPPNextReq.haveNext:
        CLR.L     (A0)
        MOVE.L    dCtlQHead(A1),D0
        BEQ.S     XPPNextReq.empty
        BSET      #drvrActive,dCtlFlags+1(A1)
        MOVE.W    (SP)+,SR
        MOVEM.L   D1-D3/A0/A2-A3,-(SP)
        MOVEA.L   D0,A0
        MOVEQ     #0,D0
        BSR.W     XPPControl
        MOVEM.L   (SP)+,D1-D3/A0/A2-A3
        MOVEQ     #0,D0
        RTS
XPPNextReq.empty:
        MOVE.W    (SP)+,SR
        RTS
ASPGetStatus:
        ; Control call 251: get the status of a server. It operates without a session.
        LEA       rbSize(A0),A3
        BSR.S     XPPNextReq
        LEA       ccbStart+atpSocket(A0),A1
        CLR.W     (A1)+                         ; no static socket, no flags
        MOVE.L    serverAddr(A0),(A1)+          ; addrBlock
        CLR.W     (A1)+                         ; reqLength
        CLR.L     (A1)+                         ; reqPointer
        MOVE.L    A4,-(SP)
        LEA       ccbReplyBDS(A0),A4
        MOVE.L    A4,(A1)+                      ; bdsPointer
        MOVE.W    (A3)+,D3                      ; rbSize
        MOVE.L    (A3)+,D2                      ; rbPtr
        BSR.W     ASPBuildBDS
        MOVEA.L   (SP)+,A4
        MOVE.B    D1,(A1)+                      ; numOfBuffs
        MOVE.B    aspTimeout(A0),(A1)           ; timeoutVal
        ADDQ.W    #2,A1                         ; go around numOfResps
        MOVE.B    aspRetry(A0),(A1)+            ; retryCount
        LEA       ccbStart(A0),A0
        LEA       userData(A0),A1
        CLR.L     (A1)
        MOVE.B    #aspGetStat,(A1)+
        MOVE.W    #sendRequest,D0
        LEA       ASPStatusDone(PC),A3
        BRA.W     XPPCallATP

;---------------------------------------------------------------------------------------------------
; ASPStatusDone                                                                             $037628
;
; Completion routine of the call getStatus. The request is in no queue, thus only the size of the
; answer and the completion routine remain.
;
; Name:  ours
; In:    D0.W  result
;        A0.L  ATP parameter block, at ccbStart of the request
; Out:   none
; Uses:  D0-D3, A0, A1, and what the completion routine changes, but not A2 and A3
;---------------------------------------------------------------------------------------------------
ASPStatusDone:
        BSR.S     ASPReplySize
        BRA.W     ASPCallBack

;---------------------------------------------------------------------------------------------------
; ASPReplySize                                                                              $03762E
;
; Calculates the size of an answer. All packets but the last one have 578 bytes. If the last packet
; was larger than its buffer, ATP kept only a part of it, and the result is an error.
;
; The index of the last packet comes from numOfResps. ATP can count a response more than one time
; there (see ATPReplyListener). The size is then incorrect.
;
; Name:  ours
; In:    D0.W  result of ATP
;        A0.L  ATP parameter block, at ccbStart of the request
; Out:   D0.W  result: 0, aspBufTooSmall, aspNoServers for no answer, or a different error
;        A0.L  the request. Its rbSize is the size of the answer, if ATP gave no error
;        A1.L  the BDS of the answer
; Uses:  D0-D3, A0, A1
;---------------------------------------------------------------------------------------------------
ASPReplySize:
        MOVEA.L   bdsPointer(A0),A1
        MOVE.B    numOfResps(A0),D3
        LEA       -ccbStart(A0),A0
        TST.W     D0
        BNE.S     ASPReplySize.error
        EXT.W     D3
        SUBQ.W    #1,D3                         ; D3 = index of the last packet
        MOVE.W    D3,D2
        MULU.W    #bdsEntrySz,D3
        MOVE.W    bdsDataSz(A1,D3.W),D1
        CMP.W     bdsBuffSz(A1,D3.W),D1
        BLS.S     ASPReplySize.sizeOK
        MOVE.W    #aspBufTooSmall,D0
        MOVE.W    bdsBuffSz(A1,D3.W),D1
ASPReplySize.sizeOK:
        MULU.W    #atpMaxData,D2
        ADD.W     D2,D1
        MOVE.W    D1,rbSize(A0)
ASPReplySize.error:
        CMPI.W    #reqFailed,D0
        BNE.S     ASPReplySize.done
        MOVE.W    #aspNoServers,D0
ASPReplySize.done:
        RTS
AFPStart:
        ; Control call 250: an AFP command. The first byte of the command block is the code of the
        ; command, and it selects the ASP call. The routine then changes csCode. The high byte
        ; becomes $FF, and the low byte becomes the code of the ASP call. At the end it is afpCall
        ; again. ioCmdAddr counts the bytes of a long read or write.
        TST.W     cbSize(A0)
        BNE.S     ASPReplySize.haveCmd
        ; This exit does not put csCode back. After an incorrect command byte, the program finds
        ; $FFFA there.
ASPReplySize.badCmd:
        MOVE.W    #afpParmErr,D0
        BRA.W     XPPDone
ASPReplySize.haveCmd:
        ST        csCode(A0)
        CLR.L     ioCmdAddr(A0)
AFPNextPart:
        MOVEA.L   cbPtr(A0),A1
        MOVE.B    (A1),D1
        BEQ.S     ASPReplySize.badCmd
        CMPI.B    #afpGetSInfo,D1               ; use the call getStatus for this command
        BEQ.S     ASPReplySize.badCmd
        CMPI.B    #$FF,D1
        BEQ.S     ASPReplySize.badCmd
        CMPI.B    #afpLogin,D1
        BEQ.S     AFPLoginCall
        CMPI.B    #afpLogout,D1
        BEQ.S     AFPLogoutCall
        MOVE.B    #userWrite,csCode+1(A0)
        LEA       wdSize(A0),A3
        CMPI.B    #afpWrite,D1
        BEQ.S     ASPReplySize.readWrite
        CMPI.B    #$C0,D1                       ; these codes send data
        BCC.S     ASPReplySize.send
        MOVE.B    #userCommand,csCode+1(A0)     ; all others do not
        CMPI.B    #afpRead,D1
        BNE.S     ASPReplySize.send
        SUBQ.W    #wdSize-rbSize,A3
        ; A read or a write can be longer than one ASP call. Do one part of 4624 bytes here.
        ; AFPPartDone does the next part.
ASPReplySize.readWrite:
        MOVE.L    reqCount(A1),D2
        CMPI.L    #quantumSize,D2
        BLS.S     ASPReplySize.setSize
        MOVE.W    #quantumSize,D2
ASPReplySize.setSize:
        MOVE.W    D2,(A3)                       ; rbSize or wdSize
ASPReplySize.send:
        BRA.W     ASPUserCmd

;---------------------------------------------------------------------------------------------------
; AFPPartDone                                                                               $0376E0
;
; An ASP call for an AFP command is complete. The routine looks if one more step is necessary. A
; login has 2 or 3 steps. Step 1 opens the session, and step 2 sends the command. If the server does
; not accept the user, step 3 closes the session. A read or a write continues with the next part.
;
; For the next part, the routine changes the offset and the size in the command block of the
; program.
;
; This is a bug: the program or the server can close the session before a part is complete. Then
; ASPUserCmd does not send the next part. It goes to IODone. But this request is not in the queue of
; the driver, thus IODone does not complete it, and the AFP call does not end. IODone gives the
; error aspSessClosed to the first request in the queue, if there is one.
;
; Name:  ours
; In:    D0.W  result of the ASP call
;        A0.L  parameter block of the AFP call
; Out:   none
; Uses:  D0-D3, A0-A3, and what the completion routine, the attention routine and the routine in
;        xppHook change
;---------------------------------------------------------------------------------------------------
AFPPartDone:
        BSR.W     CallXPPHook
        MOVEA.L   cbPtr(A0),A1
        MOVE.B    (A1),D1
        CMPI.B    #afpLogin,D1
        BEQ.S     AFPPartDone.login
        CMPI.B    #afpContLogin,D1
        BEQ.S     AFPPartDone.login
        LEA       wdSize(A0),A3
        CMPI.B    #afpWrite,D1
        BEQ.S     AFPPartDone.readWrite
        SUBQ.W    #wdSize-rbSize,A3
        CMPI.B    #afpRead,D1
        BEQ.S     AFPPartDone.readWrite
AFPPartDone.finish:
        MOVE.W    #afpCall,csCode(A0)
        BRA.W     ASPCallBack
AFPLogoutCall:
        ; Command afpLogout: this is the ASP call closeSess. The command does not go to the server.
        MOVE.B    #closeSess,csCode+1(A0)
        BRA.W     ASPCloseByUser
AFPLoginCall:
        ; Command afpLogin, step number 1: open a session with the SCB in the parameter block.
        CMPI.W    #maxCmdSize,cbSize(A0)
        BHI.W     XPPDoneAFP                    ; this is an error, but D0 is not set: it is controlErr from XPPControl
        MOVE.B    #openSess,csCode+1(A0)
        MOVEA.L   afpSCBPtr(A0),A2
        MOVE.L    afpAddrBlock(A0),D3
        MOVE.L    afpAttnRoutine(A0),D2
        BRA.W     ASPOpenSCB
AFPPartDone.login:
        TST.W     D0
        BNE.S     AFPPartDone.finish            ; an error: no more steps
        LEA       csCode+1(A0),A1
        CMPI.B    #userCommand,(A1)
        BEQ.S     AFPPartDone.answer
        CMPI.B    #closeSess,(A1)
        BEQ.S     AFPPartDone.finish            ; step 3 is complete
        MOVE.B    #userCommand,(A1)             ; step 2: send the login command
        BRA.W     ASPUserCmd
AFPPartDone.answer:
        MOVE.L    cmdResult(A0),D1              ; the answer of the server
        BEQ.S     AFPPartDone.finish            ; the user is logged in
        CMPI.W    #afpAuthContinue,D1
        BEQ.S     AFPPartDone.finish            ; the program must send afpContLogin
        MOVE.B    #closeSess,(A1)               ; step 3: the server does not accept the user
        BRA.W     ASPCloseByUser
AFPPartDone.readWrite:
        TST.W     D0
        BNE.S     AFPPartDone.total
        MOVEQ     #0,D3
        MOVE.W    (A3)+,D3                      ; rbSize or wdSize: the bytes of this part
        ADD.L     D3,ioCmdAddr(A0)              ; the sum
        TST.L     cmdResult(A0)
        BNE.S     AFPPartDone.total             ; the server has an error, for example the end of the file
        CMP.L     reqCount(A1),D3
        BCC.S     AFPPartDone.total             ; this was the last part
        CMPI.B    #afpRead,D1
        BNE.S     AFPPartDone.write
        ; A read can stop at a special character, for example the end of a line. If it does, the
        ; last byte is this character.
        TST.B     newLineFlag(A1)
        BPL.S     AFPPartDone.moveOffset
        MOVEA.L   (A3),A2
        MOVE.B    -1(A2,D3.W),D1                ; the last byte
        CMP.B     newLineChar(A1),D1
        BEQ.S     AFPPartDone.total             ; the read is complete
AFPPartDone.moveOffset:
        ADD.L     D3,rwOffset(A1)
AFPPartDone.nextPart:
        SUB.L     D3,reqCount(A1)
        ADD.L     D3,(A3)                       ; the buffer pointer, rbPtr or wdPtr
        BRA.W     AFPNextPart
        ; A write can have an offset from the end of the file. The end moves with each part. Thus
        ; the next parts must use an offset from the start: the server gives it in the answer.
AFPPartDone.write:
        BCLR      #7,startEndFlag(A1)
        BEQ.S     AFPPartDone.moveOffset        ; the offset is from the start
        MOVEA.L   rbPtr(A0),A2
        MOVE.L    (A2),D1
        MOVE.L    D1,rwOffset(A1)
        BRA.S     AFPPartDone.nextPart
AFPPartDone.total:
        MOVE.L    ioCmdAddr(A0),reqCount(A1)    ; the sum of all parts
        BRA.W     AFPPartDone.finish

;---------------------------------------------------------------------------------------------------
; ASPServerReq                                                                              $0377C8
;
; Completion routine of the listener: a request from the server came to the socket of the session.
; The server sends 4 types: a tickle, a close, an attention, and a request for write data. The
; routine ignores a packet with an incorrect session number, network or node.
;
; At the end, the listener starts again with the same parameter block, but not after a close.
;
; Name:  ours
; In:    A0.L  scbListener in the SCB
; Out:   none
; Uses:  D0-D3, A0-A3, and what the completion routine, the attention routine and the routine in
;        xppHook change
;---------------------------------------------------------------------------------------------------
ASPServerReq:
        MOVE.W    #2,reqLength(A0)              ; the space at scbReqData, for the next request
        LEA       -scbListener(A0),A2           ; A2 = the SCB
        MOVE.B    userData+aspSessID(A0),D1
        CMP.B     scbServID(A2),D1
        BNE.S     ASPServerReq.listen
        MOVE.W    addrBlock(A0),D2              ; the network
        BEQ.S     ASPServerReq.netOK            ; 0 = this network
        MOVE.W    scbServer(A2),D3
        BEQ.S     ASPServerReq.netOK
        CMP.W     D2,D3
        BNE.S     ASPServerReq.listen
ASPServerReq.netOK:
        MOVE.B    addrBlock+2(A0),D2            ; the node
        CMP.B     scbServer+2(A2),D2
        BNE.S     ASPServerReq.listen
        MOVE.W    #tickleTime,scbTimer+vblCount(A2) ; the server is there
        MOVE.B    userData(A0),D1
        SUBQ.B    #aspCloseSess,D1
        BEQ.S     ASPServerReq.close
        SUBQ.B    #aspDataWrite-aspCloseSess,D1
        BEQ.W     ASPSendData
        SUBQ.B    #aspAttention-aspDataWrite,D1
        BEQ.S     ASPGotAttention
ASPServerReq.listen:
        DC.W      $A404                         ; _Control, asynchronous: a tickle, or an incorrect packet. Do getRequest again
ASPServerReq.done:
        RTS
        ; The server closes the session. Send an empty response. Then continue as after a timeout.
ASPServerReq.close:
        LEA       scbState(A2),A1
        CMPI.B    #ssClosing,(A1)
        BEQ.S     ASPServerReq.done             ; the session closes
        CMPI.B    #ssLost,(A1)
        BEQ.S     ASPServerReq.done
        MOVE.B    #ssClosing,(A1)
        LEA       scbTemp(A2),A1
        MOVE.L    A1,bdsPointer(A0)
        CLR.L     (A1)+                         ; a BDS with no data
        CLR.L     (A1)+
        CLR.L     (A1)+
        MOVE.W    #$101,numOfBuffs(A0)          ; bdsSize is also 1
        MOVE.W    #sendResponse,D0
        LEA       ASPCloseSent(PC),A3
        BRA.W     XPPCallATP

;---------------------------------------------------------------------------------------------------
; ASPCloseSent                                                                              $037846
;
; Completion routine: the answer to the close of the server is out, or .ATP gave an error. The
; routine stops the timer and then continues in ASPTimer. A0 + 50 is the timer, because scbTimer is
; the next field after the parameter block.
;
; Name:  ours
; In:    A0.L  scbListener in the SCB
; Out:   none
; Uses:  D0-D3, A0-A3, and what the completion routine, the attention routine and the routine in
;        xppHook change
;---------------------------------------------------------------------------------------------------
ASPCloseSent:
        LEA       scbTimer-scbListener(A0),A0
        _VRemove

;---------------------------------------------------------------------------------------------------
; ASPTimer                                                                                  $03784C
;
; Ends a session without the server. This is the VBL task that operates after 2 minutes without a
; packet. It does not set its count again, thus the VBL Manager removes it from its queue.
;
; Name:  ours
; In:    A0.L  scbTimer in the SCB
; Out:   none
; Uses:  D0-D3, A0-A3, and what the completion routine, the attention routine and the routine in
;        xppHook change
;---------------------------------------------------------------------------------------------------
ASPTimer:
        LEA       -scbTimer(A0),A2              ; A2 = the SCB
        MOVE.B    #ssLost,scbState(A2)
        BRA.W     ASPStopTickle
ASPGotAttention:
        ; The server sends an attention. Keep its code in the first word of the SCB, where a program
        ; can look at it. Answer with an empty packet, and then call the attention routine.
        MOVE.W    userData+aspAttnCode(A0),D1
        MOVE.W    D1,(A2)
        MOVEA.L   scbAttn(A2),A1
        CLR.L     userData(A0)
        CLR.W     reqLength(A0)
        CLR.B     atpFlags(A0)
        CLR.B     rspNum(A0)                    ; the first and only packet
        MOVE.W    #addResponse,D0
        LEA       ASPListen(PC),A3              ; then listen again
        BSR.W     XPPCallATP
        MOVE.L    A1,D0                         ; no routine
        BEQ.S     ASPTimer.done
        TST.W     D1                            ; 0 is the code for a closed session, not for an attention
        BEQ.S     ASPTimer.done
        MOVE.W    scbRefNum(A2),D0
        JMP       (A1)                          ; D0 = scbRefNum, D1 = the code
ASPTimer.done:
        RTS

;---------------------------------------------------------------------------------------------------
; ASPListen                                                                                 $037890
;
; Waits for the next request of the server: an ATP getRequest with 2 bytes for the data.
; ASPServerReq gets control when one comes.
;
; Name:  ours
; In:    A0.L  scbListener in the SCB
; Out:   none
; Uses:  D0-D3, A0-A3, and what the completion routine, the attention routine and the routine in
;        xppHook change. If the driver .ATP gets the call, only D0 and A3 change
;---------------------------------------------------------------------------------------------------
ASPListen:
        MOVE.W    #2,reqLength(A0)
        MOVE.W    #getRequest,D0
        LEA       ASPServerReq(PC),A3
        BRA.W     XPPCallATP
ASPSendData:
        ; The server wants the data of a write (aspDataWrite). The request has the sequence number
        ; of the write, and the size of the buffer in the server. Find the write in the session and
        ; send the data as the response.
        MOVE.W    userData+aspSeqNum(A0),D1
        MOVE.W    scbReqData(A2),D2             ; aspWrBSize
        MOVEA.L   A0,A3
        LEA       scbRequests(A2),A0
ASPListen.next:
        MOVE.L    (A0),D0
        BEQ.S     ASPListen.listen              ; no such write: ignore the request
        MOVEA.L   D0,A0
        CMPI.B    #userWrite,csCode+1(A0)
        BNE.S     ASPListen.next
        CMP.W     ccbStart+userData+aspSeqNum(A0),D1
        BNE.S     ASPListen.next
        BSR.W     ASPGetWriteBlk                ; A1 = the second parameter block of the write
        MOVE.W    reqLength(A1),D1              ; the size of the data
        CMP.W     D1,D2
        BCC.S     ASPListen.sizeOK
        MOVE.W    D2,D1                         ; the buffer of the server is smaller
ASPListen.sizeOK:
        MOVE.W    D1,wdSize(A0)                 ; the program gets the number of bytes sent
        MOVEA.L   A1,A0
        MOVE.L    addrBlock(A3),addrBlock(A0)   ; answer to the request in A3
        MOVE.W    transID(A3),transID(A0)
        MOVE.B    scbSocket(A2),atpSocket(A0)
        LEA       ioQElSize(A0),A1              ; the BDS, with the parts of 578 bytes
        ; Find the last part, and put its size into the BDS. The calculation with size - 1 gives a
        ; part of 1 to 578 bytes. It is also correct for a size of 0: the result is one part of 0
        ; bytes. A fault: there is no limit of 4624 bytes here, and the BDS has 8 entries at most.
        ; For a larger size up to 32768, the code writes after the BDS, and .ATP gives badBuffNum.
        ; Above 32768, the size becomes negative, and the code writes before the BDS. From 64960, it
        ; writes a negative size into the first entry, and numOfBuffs is 1.
        SUBQ.W    #1,D1
        EXT.L     D1
        DIVS.W    #atpMaxData,D1
        MOVE.W    D1,D2                         ; index of the last part
        MULU.W    #bdsEntrySz,D2
        SWAP      D1
        ADDQ.W    #1,D1
        MOVE.W    D1,bdsBuffSz(A1,D2.W)
        MOVE.L    A1,bdsPointer(A0)
        SWAP      D1
        ADDQ.W    #1,D1
        MOVE.B    D1,numOfBuffs(A0)
        MOVE.B    D1,bdsSize(A0)
        MOVE.B    #1<<atpEOMBit,atpFlags(A0)    ; the last packet ends the message
        MOVEA.L   A3,A1
        MOVE.W    #sendResponse,D0
        LEA       ASPDataSent(PC),A3
        BSR.W     XPPCallATP
        MOVEA.L   A1,A3
ASPListen.listen:
        MOVEA.L   A3,A0
        DC.W      $A404                         ; _Control, asynchronous: getRequest again
        RTS

;---------------------------------------------------------------------------------------------------
; ASPDataSent                                                                               $037930
;
; Completion routine: the ATP response with the write data is complete. The server released it, or
; .ATP ended it with an error. If the answer to the command came before this, the routine completes
; the write. If not, ASPCmdReply does it.
;
; The result is that of ASPFindSess, because the result of the command is not available here. See
; ASPCmdReply.
;
; Name:  ours
; In:    A0.L  second ATP parameter block of the write
; Out:   none
; Uses:  D0-D3, A0-A3, and what the completion routine, the attention routine and the routine in
;        xppHook change
;---------------------------------------------------------------------------------------------------
ASPDataSent:
        MOVEA.L   reqPointer(A0),A0             ; the request. ASPUserCmd put it there
        MOVE.W    SR,-(SP)
        MOVE.W    #sccLockout,SR
        TST.W     ccbStart+ioResult(A0)         ; 1 = the command is active
        BGT.S     ASPDataSent.wait
        MOVE.W    sessRefnum(A0),D1
        BSR.S     ASPFindSess                   ; A2 = the SCB
        BSR.W     ASPEndRequest
ASPDataSent.wait:
        MOVE.W    (SP)+,SR
        RTS

;---------------------------------------------------------------------------------------------------
; ASPGetWriteBlk                                                                            $03794E
;
; Finds the second ATP parameter block of a write. It is after the BDS of the answer, and the length
; of that BDS is not constant.
;
; Name:  ours
; In:    A0.L  the request
; Out:   A1.L  the parameter block
; Uses:  D3, A1
;---------------------------------------------------------------------------------------------------
ASPGetWriteBlk:
        MOVEQ     #0,D3
        MOVE.B    ccbStart+numOfBuffs(A0),D3
        MULU.W    #bdsEntrySz,D3
        LEA       ccbReplyBDS(A0,D3.W),A1
        RTS

;---------------------------------------------------------------------------------------------------
; GetXPPVars                                                                                $03795E
;
; Gets the address of the variables of .XPP. The first long there is the address of the DCE.
;
; Name:  ours
; In:    none
; Out:   A1.L  the variables
; Uses:  A1. The condition codes do not change
;---------------------------------------------------------------------------------------------------
GetXPPVars:
        MOVEA.L   AGBHandle,A1
        MOVEA.L   (A1),A1
        MOVEA.L   (A1),A1
        RTS

;---------------------------------------------------------------------------------------------------
; ASPFindSess                                                                               $037968
;
; Finds a session by its number. The low byte of the number is the offset in the table. The high
; byte comes from a counter. Thus an old number of a closed session does not agree with a new
; session in the same entry. The counter has 8 bits, thus a number can occur again.
;
; Name:  ours
; In:    D1.W  number of the session
; Out:   D0.W  0, aspParamErr = no such session or the state ssOpening, aspSessClosed =
;        aborted, closing or lost. The condition code Z agrees
;        A2.L  SCB, also for aspSessClosed
; Uses:  D0, A2
;---------------------------------------------------------------------------------------------------
ASPFindSess:
        MOVE.L    A1,-(SP)
        BSR.S     ASPLastSess
        CMP.B     D0,D1                         ; D0 = the offset of the last entry
        BHI.S     ASPFindSess.notFound
        MOVE.B    D1,D0                         ; the low byte of D1 is the offset
        ANDI.W    #$FC,D0                       ; a multiple of 4
        MOVEA.L   xvSessions(A1,D0.W),A2
        MOVE.L    A2,D0
        BEQ.S     ASPFindSess.notFound          ; the entry is free
        CMP.W     scbRefNum(A2),D1
        BNE.S     ASPFindSess.notFound
        CMPI.B    #ssOpening,scbState(A2)
        BEQ.S     ASPFindSess.notFound
        MOVE.W    #aspSessClosed,D0
        CMPI.B    #ssOpen,scbState(A2)
        BNE.S     ASPFindSess.exit
        CLR.W     D0
ASPFindSess.exit:
        MOVEA.L   (SP)+,A1
        RTS
ASPFindSess.notFound:
        MOVE.W    #aspParamErr,D0
        BRA.S     ASPFindSess.exit

;---------------------------------------------------------------------------------------------------
; ASPAddSess                                                                                $0379A4
;
; Puts a new SCB into the table and clears it.
;
; Name:  ours
; In:    A2.L  SCB
; Out:   D0.W  0, or aspNoMoreSess = the table is full, with the condition codes
;        D1.W  number of the session
; Uses:  D0, D1
;---------------------------------------------------------------------------------------------------
ASPAddSess:
        MOVE.L    A1,-(SP)
        BSR.S     ASPLastSess
        MOVE.B    xvCount(A1),D1
        ADDQ.B    #1,xvCount(A1)
        ASL.W     #8,D1                         ; the high byte
ASPAddSess.next:
        TST.L     xvSessions(A1,D0.W)
        BEQ.S     ASPAddSess.free               ; this entry is free
        SUBQ.W    #4,D0
        BPL.S     ASPAddSess.next
        MOVE.W    #aspNoMoreSess,D0
        BRA.S     ASPAddSess.exit
ASPAddSess.free:
        MOVE.L    A2,xvSessions(A1,D0.W)
        MOVE.B    D0,D1                         ; the low byte: the offset of the entry
        MOVEA.L   A2,A1
        MOVEQ     #93,D0                        ; 186 bytes: all but the last word of scbAttn
ASPAddSess.clear:
        CLR.W     (A1)+
        SUBQ.W    #1,D0
        BNE.S     ASPAddSess.clear
        MOVE.W    D1,scbRefNum(A2)
ASPAddSess.exit:
        MOVEA.L   (SP)+,A1
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; ASPLastSess                                                                               $0379DC
;
; Gets the offset of the last entry in the table at xvSessions. All searches start there and go down
; to 0.
;
; Name:  ours
; In:    none
; Out:   D0.L  the offset
;        A1.L  the variables of .XPP
; Uses:  D0, A1
;---------------------------------------------------------------------------------------------------
ASPLastSess:
        BSR.S     GetXPPVars
        MOVEQ     #0,D0
        MOVE.B    xvMaxSess(A1),D0
        SUBQ.W    #1,D0
        ASL.W     #2,D0
        RTS

;---------------------------------------------------------------------------------------------------
; ASPRemoveSess                                                                             $0379EA
;
; Removes an SCB from the table.
;
; Name:  ours
; In:    A2.L  SCB
; Out:   D0.L  0. If the SCB is not in the table, D0.W is -4
; Uses:  D0, A1
;---------------------------------------------------------------------------------------------------
ASPRemoveSess:
        BSR.S     ASPLastSess
ASPRemoveSess.next:
        CMPA.L    xvSessions(A1,D0.W),A2
        BEQ.S     ASPRemoveSess.found
        SUBQ.W    #4,D0
        BPL.S     ASPRemoveSess.next
        RTS                                     ; not in the table
ASPRemoveSess.found:
        CLR.L     xvSessions(A1,D0.W)
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; ASPQueueReq                                                                               $037A00
;
; Puts a request at the start of the queue of its SCB. The interrupts of the SCC are off, because
; completion routines change this queue.
;
; Name:  ours
; In:    A0.L  the request
;        A2.L  SCB
; Out:   none
; Uses:  none
;---------------------------------------------------------------------------------------------------
ASPQueueReq:
        MOVE.W    SR,-(SP)
        MOVE.W    #sccLockout,SR
        MOVE.L    scbRequests(A2),(A0)
        MOVE.L    A0,scbRequests(A2)
        MOVE.W    (SP)+,SR
        RTS

;---------------------------------------------------------------------------------------------------
; ASPAnySess                                                                                $037A12
;
; Finds an SCB in the table. XPPClose and ASPCloseAll use it to see if there is one.
;
; Name:  ours
; In:    none
; Out:   D0.L  0 = there is one. The condition code Z agrees
;        A2.L  its SCB
; Uses:  D0, A1, A2
;---------------------------------------------------------------------------------------------------
ASPAnySess:
        BSR.S     ASPLastSess
ASPAnySess.next:
        TST.L     xvSessions(A1,D0.W)
        BNE.S     ASPAnySess.found
        SUBQ.W    #4,D0
        BPL.S     ASPAnySess.next
        RTS                                     ; the table is empty: N = 1, Z = 0
ASPAnySess.found:
        MOVEA.L   xvSessions(A1,D0.W),A2
        MOVEQ     #0,D0
        RTS
