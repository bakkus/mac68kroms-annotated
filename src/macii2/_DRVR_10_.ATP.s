; _DRVR_10_.ATP.s
; DRVR 10: the AppleTalk driver .ATP
; $02B478-$02C194
;
; This driver has the AppleTalk Transaction Protocol. A requester sends one packet to a socket, and
; the responder there sends 1 to 8 packets back. The driver sends and receives through .MPP
; (_DRVR_9_.MPP.s). MPPOpen opens it, and MPPClose closes it. Programs call it through the Device
; Manager (IOCORE.s), as driver -11. The driver .XPP (_DRVR_40_.XPP.s) also uses it.
;
; TRANSACTIONS. A request has a transaction ID and a bitmap, with one bit for each response that the
; requester wants. Each response clears its bit. If a bit is 1 at the end of the timeout, the driver
; sends the request again. The new bitmap shows only the responses that did not come.
;
; A responder can thus get the same request 2 times. In an exactly-once transaction (atpXOBit), the
; driver of the responder keeps a response control block for the request. If the request comes
; again, the driver sends the responses again from the SendResponse call of the program. The program
; does not see the second request. When the requester has all responses, its driver sends a release
; packet, and the SendResponse call is complete.
;
; CALLS. All are Control calls. Read, Write and Status calls have no function. The driver has no
; work for KillIO, but then the Device Manager ends the calls in the driver queue with abortErr.
;
;     requester    255 SendRequest: opens a socket for this one request
;                  248 NSendRequest: uses a socket of the program, for many requests at a time
;                  256 stops a SendRequest, and 258 stops one of the two
;     responder    254, 250 open and close a socket
;                  253 GetRequest: waits for a request
;                  252 SendResponse, and 251 AddResponse for one more packet
;                  257 stops a GetRequest, and 249 stops an exactly-once transaction
;
; VARIABLES. The field atpVars of the .MPP variables points to a block of $ABA bytes. It is in A2 in
; most routines. The names that end with II are special to this version of the driver.
;
;     4      avReplySkts, the sockets of 12 SendRequests. Their parameter blocks are at $10, and
;            their timers at $40
;     $4C    avSockets, the 126 sockets that programs opened. The next 3 tables have a long for
;            each of them
;     $CA    avGetReqsII, the queue of GetRequests
;     $2C2   avNSendsII, the queue of NSendRequests
;     $4BA   avFilterII, the address from which the socket accepts requests. 0 = all
;     $6B2   avRspCBsII, 32 response control blocks of 12 bytes
;     $832   avDCEII, the DCE. After it come avNextTIDII and the VBL task avVBLTaskII
;     $846   avSendBlksII, 6 send blocks of $68 bytes
;     $AB8   avMaxNSendsII, a limit for the NSendRequests in the queue of one socket. ATPOpen
;            calculates it from the speed of the processor, because the timer task examines them all
;
; HOW THE DRIVER WAITS. Each call to .MPP is asynchronous and uses a send block. CallMPPAsync
; removes its return address from the stack and keeps it in the send block. It then returns to the
; caller of its caller. When .MPP completes the call, MPPCallDone gets the registers back and jumps
; to this address. Thus the code after a BSR to SendATPPacket or CallMPPAsync is a part of a
; completion routine, and can operate in an interrupt. In the source, it looks as if the driver
; waits.
;
; QUEUES. The Device Manager gives a driver one call at a time, but a transaction can be long. Thus
; QueueATPCall and ATPKeepCall remove a call that must wait from the queue of the driver, and start
; the next one. Such a call does not end with IODone, but with CompleteReq.
;
; HOW A PACKET COMES IN. .MPP calls a socket listener while the packet comes in, in the interrupt of
; the SCC. The listener reads the packet with ReadPacket and ReadRest.
;
;     1. ATPReplyListener is for the sockets of SendRequest. For the 126 other sockets, .MPP goes to
;        an entry in ATPSktListeners, and from there to ATPListener.
;     2. The bits 7 and 6 of the control byte tell if this is a request, a response or a release.
;     3. A request goes into the buffer of the first GetRequest of the socket. ATPGotRequest then
;        examines the filter and completes the call.
;     4. ATPReadResp puts a response into its buffer, which the buffer data structure (BDS) of the
;        requester gives. ATPGotResponse clears the bit, and completes the call after the last one.
;     5. ATPGotRelease completes the SendResponse.
;
; .MPP does not tell a listener the index of its socket. ATPSktListeners finds it: it is a list of
; 126 instructions that each subtract 4 from A2. Each socket has a different entry into the list,
; and the number of subtractions gives the index.
;
; If no GetRequest waits, the driver discards a new request. The requester can send it again.
;
; THE TIMER. ATPCheckTime is a VBL task that operates each 60 ticks. It sends requests again, and
; ends a request that has no more tries with reqFailed. It also releases a response control block
; that was not in use for 30 seconds. The SendResponse then gets noRelErr.
;
; THE HOOK. The block of AGBHandle has the field atpHook. A patch can put a routine there, and
; ATPDoControl calls it before each Control call.
;
; FAULTS. CloseATPSktList, MatchATPAddr, ATPCheckTime, ATPListener, ATPReplyListener, ATPIntsOn and
; ATPCheckDDP have faults.

        DC.L      $C0000D1C,$000000BC
_DRVR_10_.ATP:
        ; The driver .ATP: the AppleTalk Transaction Protocol. A requester sends one packet, and a
        ; responder sends 1 to 8 packets back. ATP sends the request again and again until all of
        ; them are here or the tries end. It uses .MPP to send and to receive.
        DC.W      1<<14+1<<10                   ; locked, does control calls
        DC.W      0,0,0                         ; no timer calls, no events, no menu
        DC.W      ATPOpen-_DRVR_10_.ATP         ; open
        DC.W      ATPStatus-_DRVR_10_.ATP       ; prime
        DC.W      ATPDoControl-_DRVR_10_.ATP    ; control
        DC.W      ATPStatus-_DRVR_10_.ATP       ; status
        DC.W      ATPClose-_DRVR_10_.ATP        ; close
        DC.B      4,'.ATP'
        DC.B      ' '
        DC.B      $31,$00                       ; version 49

;---------------------------------------------------------------------------------------------------
; ATPOpen                                                                                   $02B49A
;
; The open routine of .ATP. It makes the variables and starts the timer task. The task sends a
; request again that is not complete. If .MPP is not open, or if .ATP is open before the call, there
; is no work.
;
; This version has larger tables than that of the SE. It has 126 sockets, 32 response control blocks
; and 6 send blocks. The SE has 32, 16 and 5. Most tables are more than 127 bytes from the start of
; the variables, and a short address with an index register cannot have that offset. Thus the code
; adds the index to the address register first.
;
; Name:  Apple, PatchPlusROM.a:1368
; In:    A1.L  DCE
; Out:   D0.W  memFullErr if there is no memory, 0 after a full open. It does not change if there
;              was no work
; Uses:  D0, D1, A0-A3
;---------------------------------------------------------------------------------------------------
ATPOpen:
        MOVEA.L   ABusVars,A3                   ; A3 = the variables of .MPP
        MOVE.L    A3,D1
        BEQ.S     ATPOpen.exit                  ; .MPP is not open
        TST.L     atpVars(A3)
        BNE.S     ATPOpen.exit                  ; .ATP is open
        MOVE.W    #avSizeII,D0
        _NewPtrSysClear
        BNE.S     ATPOpen.exit                  ; no memory
        BSET      #atpLoadedBit,PortBUse
        MOVE.L    A0,atpVars(A3)
        CLR.B     atpVars(A3)                   ; the high byte is a flag, not a part of the address
        MOVE.B    #$31,dCtlQueue+1(A1)          ; the version, 49
        MOVE.W    #TCBE<<8+avSockCountII,(A0)   ; bytes 0 and 1: 12 SendRequests, 126 sockets
        MOVE.W    #avRspCountII<<8+avBlkCountII,avRspSizes(A0) ; 32 response control blocks, 6 send blocks
        LEA       avDCEII(A0),A2
        MOVE.L    A1,(A2)+
        MOVE.W    Ticks+2,(A2)+                 ; avNextTIDII: a start value that is different each time
        MOVEQ     #5,D0                         ; the speed, if it is not known
        ; A fast computer can have more NSendRequests in the queue of a socket. The timer task
        ; examines this full queue with the SCC interrupts off.
        MOVEA.L   ROMBase,A3
        CMPI.B    #$76,ROMVersion(A3)           ; the version of the ROM, at offset 9: $76 = SE, $78 = this ROM
        BLT.S     ATPOpen.speed                 ; a ROM before the SE does not have TimeDBRA
        MOVE.W    TimeDBRA,D0
        DIVU.W    #$64,D0                       ; number of DBRA loops in 0.01 milliseconds
ATPOpen.speed:
        MOVE.B    D0,avSpeedII(A0)
        MULU.W    #$78,D0                       ; the limit is (120 * speed - 142) / 48
        SUBI.W    #$8E,D0
        DIVU.W    #$30,D0
        MOVE.W    D0,avMaxNSendsII(A0)
        MOVEA.L   A2,A0                         ; A0 = the VBL task, avVBLTaskII
        ADDQ.W    #4,A2                         ; vblink
        MOVE.W    #vType,(A2)+                  ; vblType
        LEA       ATPCheckTime(PC),A1
        MOVE.L    A1,(A2)+                      ; vblAddr
        MOVE.W    #VBL60,(A2)+                  ; vblCount
        _VInstall
ATPOpen.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; ATPDoControl                                                                              $02B518
;
; The control routine of .ATP. It examines the control code and the socket, and jumps to the routine
; for the call. All of these routines get the same registers. A routine ends at ATPDone or ATPExit,
; or keeps the call in a different queue.
;
; Name:  Apple, PatchPlusROM.a:1370
; In:    A0.L  parameter block
;        A1.L  DCE
; Out:   to the routine: A2.L = the ATP variables, D1.B = the socket, D2.W = the index of the socket
;        (only for calls 248 to 253), D3.L = the address block
;        D0.W  controlErr or badATPSkt, also in the parameter block
; Uses:  D0-D3, A0-A3, and what the driver, the completion routine and the hook in AGBHandle
;        change
; Doc:   Inside Macintosh: Networking, AppleTalk Transaction Protocol (ATP)
;---------------------------------------------------------------------------------------------------
ATPDoControl:
        MOVEA.L   ROMBase,A2
        CMPI.B    #$76,ROMVersion(A2)           ; the version of the ROM
        BLT.S     ATPDoControl.noHook           ; before the SE: there is no hook
        MOVEA.L   AGBHandle,A2
        MOVE.L    A2,D3
        ADDQ.L    #1,D3                         ; -1 = there is no block
        BEQ.S     ATPDoControl.noHook
        MOVEA.L   (A2),A2                       ; A2 = the block
        MOVE.L    atpHook(A2),D3                ; the hook
        BEQ.S     ATPDoControl.noHook
        MOVEA.L   D3,A2
        JSR       (A2)                          ; a patch can do the call and not come back
ATPDoControl.noHook:
        TST.L     ABusVars
        BNE.S     ATPDoControl.isOpen
        MOVEQ     #controlErr,D0                ; .MPP is not open
ATPDoControl.error:
        BRA.W     ATPIODone                     ; A1 continues to be the DCE
ATPDoControl.isOpen:
        MOVE.W    csCode(A0),D2
        SUBQ.W    #1,D2
        BNE.S     ATPDoControl.notKill          ; not call 1, KillIO
        RTS                                     ; no work for KillIO. D0 = 0, thus the Device Manager ends the calls in the driver queue. The queues of .ATP do not change
ATPDoControl.notKill:
        MOVEQ     #controlErr,D0
        SUBI.W    #nSendRequest-1,D2            ; D2 = 0 for the first call of ATP
        BLT.S     ATPDoControl.error            ; not a call of ATP
        CMPI.W    #killSendReq-nSendRequest,D2
        BGT.S     ATPDoControl.error
        ADD.W     D2,D2
        LEA       ATPDoControl.calls(PC),A3
        ADDA.W    D2,A3
        MOVEA.W   (A3),A3
        LEA       _DRVR_10_.ATP(PC),A2          ; the offsets start at the driver
        ADDA.L    A2,A3                         ; A3 = the routine
        MOVEA.L   ABusVars,A2
        MOVEA.L   atpVars(A2),A2                ; A2 = the ATP variables
        MOVE.B    atpSocket(A0),D1
        SUBI.W    #2*(openATPSkt-nSendRequest),D2
        BPL.S     ATPDoControl.go               ; an open socket is not necessary for these calls
        MOVE.W    #badATPSkt,D0
        TST.B     D1
        BEQ.W     ATPExit                       ; 0 is an error
        MOVEQ     #avSockCountII-1,D2
ATPDoControl.find:
        CMP.B     avSockets(A2,D2.W),D1
        DBEQ      D2,ATPDoControl.find
        BNE.W     ATPExit                       ; ATP did not open this socket
ATPDoControl.go:
        MOVE.L    addrBlock(A0),D3
        ANDI.B    #flagMask,atpFlags(A0)        ; the flags have only 6 bits
ATPDispatch:
        JMP       (A3)
ATPDoControl.calls:
        DC.W      DoNSendRequest-_DRVR_10_.ATP  ; 248: send a request from an open socket
        DC.W      DoRelRspCB-_DRVR_10_.ATP      ; 249: stop a SendResponse
        DC.W      DoCloseATPSkt-_DRVR_10_.ATP   ; 250: close a socket
        DC.W      DoAddResponse-_DRVR_10_.ATP   ; 251: send one more packet of a response
        DC.W      DoSendResponse-_DRVR_10_.ATP  ; 252: send the response to a request
        DC.W      DoGetRequest-_DRVR_10_.ATP    ; 253: wait for a request
        DC.W      DoOpenATPSkt-_DRVR_10_.ATP    ; 254: open a socket
        DC.W      DoSendRequest-_DRVR_10_.ATP   ; 255: send a request from a new socket
        DC.W      DoRelTCB-_DRVR_10_.ATP        ; 256: stop a SendRequest, by its transaction ID
        DC.W      DoKillGetReq-_DRVR_10_.ATP    ; 257: stop a GetRequest
        DC.W      DoKillSendReq-_DRVR_10_.ATP   ; 258: stop a SendRequest or NSendRequest

;---------------------------------------------------------------------------------------------------
; ATPClose                                                                                  $02B5BA
;
; The close routine of .ATP. If MPPClose did not call it, it closes all its sockets. It stops the
; timer task and releases the variables. It waits for .MPP in loops, thus the interrupts must be on.
;
; Name:  Apple, PatchPlusROM.a:1369
; In:    none
; Out:   none
; Uses:  D0-D2, A0-A3
;---------------------------------------------------------------------------------------------------
ATPClose:
        MOVEA.L   ABusVars,A1
        MOVE.L    A1,D0
        BEQ.S     ATPCloseRTS                   ; .MPP is not open
        MOVEA.L   atpVars(A1),A2
        MOVE.L    A2,D0
        BMI.S     ATPClose.noSkts               ; the flag in the high byte is on: do not close the sockets
ATPClose.getBlock:
        BSR.W     GetATPSendBlock
        BNE.S     ATPClose.getBlock             ; all are in use: wait for a free one
        MOVEQ     #TCBE,D2                      ; for SendRequest
        LEA       avReplySkts(A2),A0
        BSR.S     CloseATPSktList
ATPClose.wait1:
        TST.W     ioResult(A3)                  ; above 0 = .MPP is busy
        BGT.S     ATPClose.wait1
        MOVEQ     #avSockCountII,D2             ; for the programs
        LEA       avSockets(A2),A0
        BSR.S     CloseATPSktList
ATPClose.wait2:
        TST.W     ioResult(A3)
        BGT.S     ATPClose.wait2
ATPClose.noSkts:
        PEA       avVBLTaskII(A2)
        CLR.B     (SP)                          ; remove the flag from the high byte of the address
        MOVEA.L   (SP)+,A0
        _VRemove
        MOVEA.L   A2,A0
        _DisposPtr
        CLR.L     atpVars(A1)
        BCLR      #atpLoadedBit,PortBUse
ATPCloseRTS:
        RTS

;---------------------------------------------------------------------------------------------------
; CloseATPSktList                                                                           $02B606
;
; Closes all the sockets in a list. It comes back after it starts the first close, and the other
; closes follow in the completion routine of .MPP. The caller looks at ioResult of the send block to
; see the end.
;
; Name:  ours
; In:    A0.L  the list of socket numbers, 0 = no socket
;        D2.W  the length of the list
;        A3.L  a send block
; Out:   none
; Uses:  D0-D2, A0
;---------------------------------------------------------------------------------------------------
CloseATPSktList:
        CLR.W     ioResult(A3)                  ; for a list with no sockets
CloseATPSktList.next:
        SUBQ.W    #1,D2
        BMI.S     ATPCloseRTS
        MOVE.B    (A0)+,D1
        BEQ.S     CloseATPSktList.next
        MOVE.W    #closeSkt,D0
        BSR.W     CallMPPAsync                  ; the return address goes into the send block: the BRA below comes after the close
        BRA.S     CloseATPSktList.next
DoOpenATPSkt:
        ; Control call 254, OpenATPSkt: opens a socket that can receive requests.
        MOVE.W    #tooManySkts,D0
        MOVEQ     #avSockCountII-1,D2
CloseATPSktList.free:
        TST.B     avSockets(A2,D2.W)
        DBEQ      D2,CloseATPSktList.free
        BNE.S     ATPExit                       ; all 126 are in use
        BSR.W     GetATPSendBlock               ; A3 = a send block
        BNE.S     ATPExit                       ; noDataArea
        LEA       ATPSktListeners(PC),A1        ; A1 = the listener for this entry of the table
        ADD.W     D2,D2                         ; 2 bytes of code for each
        ADDA.W    D2,A1
        ADD.W     D2,D2                         ; D2 = 4 times the index, for the queues
        MOVE.L    A1,listener(A3)
        MOVE.W    #openSkt,D0                   ; D1 = the socket from the program, or 0: .MPP selects one
        BSR.W     CallMPPAsync
        MOVE.B    socket(A3),D1                 ; the socket that .MPP opened
        BSR.W     FreeATPSendBlock
        TST.W     D0                            ; the error from .MPP. The CLR in FreeATPSendBlock changed the flags
        BNE.S     ATPExit
        ADDA.W    D2,A2
        CLR.L     avGetReqsII(A2)               ; no GetRequest
        CLR.L     avNSendsII(A2)                ; no NSendRequest
        MOVE.L    D3,avFilterII(A2)             ; accept requests only from this address
        SUBA.W    D2,A2
        LSR.W     #2,D2
        ADDA.W    D2,A2
        MOVE.B    D1,avSockets(A2)
        SUBA.W    D2,A2
        MOVE.B    D1,atpSocket(A0)              ; tell the program
        BRA.S     ATPDone
DoCloseATPSkt:
        ; Control call 250, CloseATPSkt. The routine does not touch the queues of the socket. Thus
        ; the GetRequests and NSendRequests that wait there do not become complete. They do not get
        ; an error. The same is true for a SendResponse that waits for its release packet.
        BSR.W     GetATPSendBlock
        BNE.S     ATPExit                       ; noDataArea
        MOVE.W    #closeSkt,D0
        BSR.W     CallMPPAsync
        BSR.W     FreeATPSendBlock
        TST.W     D0
        BNE.S     ATPExit                       ; the error from .MPP
        CLR.B     avSockets(A2,D2.W)
        LEA       avRspCBsII(A2),A1
        MOVEQ     #avRspCountII-1,D2
CloseATPSktList.rspCB:
        CMP.B     (A1),D1                       ; rcSocket
        BNE.S     CloseATPSktList.nextCB
        CLR.B     (A1)                          ; the block is free. The SendResponse in rcRspPB gets no result
CloseATPSktList.nextCB:
        ADDA.W    #rcSize,A1
        DBF       D2,CloseATPSktList.rspCB
ATPDone:
        MOVEQ     #0,D0                         ; no error
ATPExit:
        MOVEA.L   avDCEII(A2),A1
ATPIODone:
        MOVEA.L   JIODone,A0
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; ATPStatus                                                                                 $02B6AE
;
; The routine for read, write and status calls, which .ATP does not have. It only clears the bit
; that shows an active driver.
;
; Name:  ours
; In:    A1.L  DCE
; Out:   none
; Uses:  none
;---------------------------------------------------------------------------------------------------
ATPStatus:
        BCLR      #drvrActive,dCtlFlags+1(A1)
        RTS
DoGetRequest:
        ; Control call 253, GetRequest: puts the call at the end of the queue of the socket. The
        ; listener completes it when a request comes in.
        LSL.W     #2,D2                         ; 4 bytes for each queue
        LEA       avGetReqsII(A2),A1
        ADDA.W    D2,A1

;---------------------------------------------------------------------------------------------------
; QueueATPCall                                                                              $02B6BE
;
; Puts a call at the end of a queue of .ATP, and removes it from the queue of the Device Manager.
; The Device Manager gives a driver only one call at a time. But a GetRequest can wait for hours.
; Thus .ATP removes the call from the queue of the driver without a result, and starts the next
; call.
;
; Name:  ours
; In:    A0.L  parameter block of the call
;        A1.L  the start of the queue, a long
;        A2.L  the ATP variables
; Out:   D0.L  0
; Uses:  D0, A1, and what the driver, the completion routine and the hook in AGBHandle change,
;        but not D1-D3, A0, A2 and A3
;---------------------------------------------------------------------------------------------------
QueueATPCall:
        MOVE.W    SR,-(SP)
        MOVE.W    #sccLockout,SR                ; no packets and no timer task during the change
QueueATPCall.toEnd:
        TST.L     (A1)                          ; ioLink is at offset 0
        BEQ.S     QueueATPCall.end
        MOVEA.L   (A1),A1
        BRA.S     QueueATPCall.toEnd
QueueATPCall.end:
        MOVE.L    A0,(A1)
ATPKeepCall:
        MOVEA.L   avDCEII(A2),A1                ; SR is on the stack. Remove A0 from the queue of the driver
        BCLR      #drvrActive,dCtlFlags+1(A1)
        MOVE.L    (A0),dCtlQHead(A1)            ; the next call becomes the first
        BNE.S     QueueATPCall.more             ; the queue has more calls
        CLR.L     dCtlQTail(A1)                 ; empty
QueueATPCall.more:
        CLR.L     (A0)                          ; the call is the last one in its new queue
        MOVE.L    dCtlQHead(A1),D0
        BEQ.S     QueueATPCall.noMore           ; no more calls
        BSET      #drvrActive,dCtlFlags+1(A1)
        MOVE.W    (SP)+,SR
        MOVEM.L   D1-D3/A0/A2-A3,-(SP)
        MOVEA.L   D0,A0
        MOVEQ     #0,D0                         ; 0, as GoDriver gives it to a driver
        BSR.W     ATPDoControl                  ; start the next call
        MOVEM.L   (SP)+,D1-D3/A0/A2-A3
        MOVEQ     #0,D0
        RTS
QueueATPCall.noMore:
        MOVE.W    (SP)+,SR
        RTS
DoKillGetReq:
        ; Control call 257, KillGetReq: finds a GetRequest in the queue of its socket and ends it
        ; with an error.
        MOVEA.L   aKillQEl(A0),A1
        MOVE.W    #cbNotFound,D0
        MOVE.B    atpSocket(A1),D1
        BEQ.S     QueueATPCall.exit
        MOVEQ     #avSockCountII-1,D2
QueueATPCall.socket:
        CMP.B     avSockets(A2,D2.W),D1
        DBEQ      D2,QueueATPCall.socket
        BNE.S     QueueATPCall.exit
        ASL.W     #2,D2
        LEA       avGetReqsII(A2),A3
        ADDA.W    D2,A3
        MOVE.W    SR,-(SP)
        MOVE.W    #sccLockout,SR
QueueATPCall.find:
        MOVE.L    (A3),D3                       ; A3 = the element before
        BEQ.S     QueueATPCall.notThere
        SUB.L     A1,D3                         ; compare only the 24 address bits
        AND.L     Lo3Bytes,D3
        BEQ.S     QueueATPCall.found
        MOVEA.L   (A3),A3
        BRA.S     QueueATPCall.find
QueueATPCall.found:
        MOVE.L    (A1),(A3)                     ; remove it from the queue
        MOVE.W    (SP)+,SR
        MOVEA.L   A1,A0
        MOVE.W    #reqAborted,D0
        BSR.W     CompleteReq                   ; the GetRequest ends with this error
        BRA.W     ATPDone                       ; the kill call has no error
QueueATPCall.notThere:
        MOVE.W    (SP)+,SR
QueueATPCall.exit:
        BRA.W     ATPExit
DoSendResponse:
        ; Control call 252, SendResponse: sends the first packets of a response. For an exactly-once
        ; transaction the call stays open until the release packet from the requester comes. After
        ; 30 seconds with no new request or response, it ends with noRelErr.
        MOVEA.L   bdsPointer(A0),A1             ; A1 = the first entry of the BDS
        SWAP      D1                            ; the socket goes into the high word
        MOVE.W    #badBuffNum,D0
        MOVE.B    numOfBuffs(A0),D1             ; the number of packets to send
        BEQ.S     QueueATPCall.sent             ; none: the program sends all of them with AddResponse
        CMPI.B    #atpMaxNum,D1
        BHI.S     ATPExitHop
        BSR.W     GetATPSendBlock               ; A3 = a send block
        BNE.S     ATPExitHop
        ST        sbATPHdr+atpRespNo(A3)        ; -1: the loop adds 1
QueueATPCall.packet:
        LEA       sbATPHdr(A3),A3
        MOVEQ     #atpRspCode-$100,D0
        SUBQ.B    #1,D1
        BNE.S     QueueATPCall.control
        OR.B      atpFlags(A0),D0               ; the last packet also has the flags of the program (end of message, STS)
QueueATPCall.control:
        MOVE.B    D0,(A3)+                      ; atpControl
        ADDQ.B    #1,(A3)+                      ; atpRespNo: 0 for the first
        MOVE.W    transID(A0),(A3)+
        MOVE.W    (A1)+,D0                      ; D0 = the length of the data, bdsBuffSz
        MOVE.L    (A1)+,D2                      ; D2 = the data, bdsBuffAdr
        MOVE.W    #-1,(A1)+                     ; bdsDataSz = -1: this entry has data to send
        MOVE.L    (A1)+,(A3)+                   ; the 4 user bytes, bdsUserData
        LEA       -avSendBlkSize(A3),A3         ; back to the start of the send block
        SWAP      D1                            ; D1.W = atpSocket
        BSR.W     SendATPPacket                 ; the code continues here when the packet is out
        CMPI.W    #ddpLenErr,D0
        BEQ.S     QueueATPCall.tooLong
        SWAP      D1                            ; D1.B = the number of packets that are not sent
        TST.B     D1
        BNE.S     QueueATPCall.packet
        BSR.W     FreeATPSendBlock
QueueATPCall.sent:
        SWAP      D1                            ; D1.W = atpSocket
        MOVE.B    bdsSize(A0),D2
        SUB.B     numOfBuffs(A0),D2
        BEQ.S     QueueATPCall.allSent
QueueATPCall.empty:
        CLR.W     bdsDataSz(A1)                 ; no data here until AddResponse
        ADDA.W    #bdsEntrySz,A1
        SUBQ.B    #1,D2
        BNE.S     QueueATPCall.empty
QueueATPCall.allSent:
        MOVE.W    transID(A0),D0
        MOVE.W    SR,-(SP)
        MOVE.W    #sccLockout,SR
        BSR.S     FindRspCB                     ; A1 = the response control block
        BNE.W     ATPCallOK                     ; there is none: the call is complete
        MOVE.L    A0,rcRspPB(A1)                ; the listener can send the packets again from this call
        CLR.B     rcAge(A1)
        BRA.W     ATPKeepCall                   ; the call is complete when the release packet comes
QueueATPCall.tooLong:
        BSR.W     FreeATPSendBlock
ATPExitHop:
        BRA.W     ATPExit

;---------------------------------------------------------------------------------------------------
; FindRspCB                                                                                 $02B7F0
;
; Finds the block of an exactly-once transaction in avRspCBsII. It compares rcSocket, rcAddr and
; rcTID.
;
; Name:  ours, LookRspCB in PatchIIROM.a:5415
; In:    A2.L  the ATP variables
;        D0.W  the transaction ID
;        D1.B  the socket here
;        D3.L  the address of the requester
; Out:   Z     1 = found, and A1.L = the block
; Uses:  D2, A1
;---------------------------------------------------------------------------------------------------
FindRspCB:
        LEA       avRspCBsII(A2),A1
        MOVEQ     #avRspCountII-1,D2
FindRspCB.next:
        CMP.B     (A1),D1                       ; rcSocket. A free block has 0
        BNE.S     FindRspCB.different
        ADDQ.W    #rcAddr,A1
        BSR.S     MatchATPAddr
        SUBQ.W    #rcAddr,A1                    ; the flags do not change
        BNE.S     FindRspCB.different
        CMP.W     rcTID(A1),D0
        BEQ.S     FindRspCB.exit
FindRspCB.different:
        ADDA.W    #rcSize,A1
        DBF       D2,FindRspCB.next
FindRspCB.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; MatchATPAddr                                                                              $02B812
;
; Compares 2 AppleTalk addresses. If one of them has the network number 0 (this network), the
; routine compares only the node and the socket.
;
; Name:  ours
; In:    A1.L  address of the first one
;        D3.L  the second one: network (word), node (byte), socket (byte)
; Out:   Z     1 = the same
; Uses:  none
;---------------------------------------------------------------------------------------------------
MatchATPAddr:
        ; A test of the flags at the end: Z comes from the last test.
        CMP.L     (A1),D3
        BEQ.S     MatchATPAddr.exit             ; fully equal
        CMP.W     aNode(A1),D3                  ; compare only the low words
        BNE.S     MatchATPAddr.exit             ; different
        TST.W     (A1)                          ; equal if the network of the first is 0
        BEQ.S     MatchATPAddr.exit
        MOVE.L    D3,-(SP)
        TST.W     (SP)+                         ; the high word of D3 is first on the stack: equal if it is 0
        ADDQ.W    #2,SP                         ; remove the low word. ADDQ to SP does not change the flags
MatchATPAddr.exit:
        RTS
DoAddResponse:
        ; Control call 251, AddResponse: sends one more packet of a response that SendResponse
        ; started.
        MOVE.W    #badBuffNum,D0
        MOVE.B    rspNum(A0),D2
        CMPI.B    #atpMaxNum,D2
        BCC.S     ATPExitHop
        BSR.W     GetATPSendBlock               ; A3 = a send block
        BNE.S     ATPExitHop
        MOVEQ     #ddpLenErr,D0
        CMPI.W    #atpMaxData,reqLength(A0)
        ; A bug: this error exit does not free the send block in A3. There are only 6. After 6 such
        ;        errors, the calls that send get noDataArea, and ATPClose waits without end if
        ;        MPPClose did not call it.
        BHI.S     ATPExitHop                    ; too long: error, but the send block is not free again
        LEA       sbATPHdr(A3),A3
        MOVEQ     #atpRspCode-$100,D0
        OR.B      atpFlags(A0),D0
        MOVE.B    D0,(A3)+                      ; atpControl
        MOVE.B    D2,(A3)+                      ; atpRespNo
        MOVE.W    transID(A0),(A3)+
        BSR.W     AddATPData
        BSR.W     SendATPPacket                 ; the code continues here when the packet is out
        BSR.W     FreeATPSendBlock
        MOVE.W    transID(A0),D0
        MOVE.W    SR,-(SP)
        MOVE.W    #sccLockout,SR
        BSR.S     FindRspCB
        BNE.S     ATPCallOK                     ; there is none: the call is complete
        MOVEA.L   rcRspPB(A1),A3                ; A3 = the SendResponse call
        MOVE.W    #noSendResp,D0
        MOVE.L    A3,D2
        BEQ.S     MatchATPAddr.restore          ; the program did not call SendResponse before
        MOVE.B    atpFlags(A0),D2
        OR.B      D2,atpFlags(A3)               ; the flags, for example the end of the message
        CLR.W     D2
        MOVE.B    rspNum(A0),D2
        LEA       numOfBuffs(A3),A3
        CMP.B     (A3),D2                       ; is this packet after the last one?
        BLT.S     MatchATPAddr.entry
        MOVE.B    D2,(A3)                       ; yes: the number of packets becomes larger
        ADDQ.B    #1,(A3)
        ; The BDS of the SendResponse call gets the new packet also, thus the listener can send it
        ; again.
MatchATPAddr.entry:
        MOVEA.L   -(A3),A3                      ; A3 = bdsPointer
        MULU.W    #bdsEntrySz,D2
        ADDA.W    D2,A3
        MOVE.W    reqLength(A0),(A3)+           ; bdsBuffSz
        MOVE.L    reqPointer(A0),(A3)+          ; bdsBuffAdr
        MOVE.W    #-1,(A3)+                     ; bdsDataSz: there is data
        MOVE.L    userData(A0),(A3)             ; bdsUserData
        CLR.B     rcAge(A1)
ATPCallOK:
        CLR.W     D0
MatchATPAddr.restore:
        MOVE.W    (SP)+,SR                      ; D0 = the result
MatchATPAddr.toExit:
        BRA.W     ATPExit
DoSendRequest:
        ; Control call 255, SendRequest: opens a socket for this one transaction, and sends the
        ; request from it.
        MOVE.W    #tooManyReqs,D0
        MOVEQ     #TCBE-1,D2
MatchATPAddr.free:
        TST.B     avReplySkts(A2,D2.W)
        DBEQ      D2,MatchATPAddr.free
        BNE.S     MatchATPAddr.toExit           ; all 12 are in use
        BSR.W     SndRqInit                     ; A3 = a send block
        BNE.S     MatchATPAddr.toExit
        CLR.B     D1                            ; socket 0: .MPP selects a free one
        LEA       ATPReplyListener(PC),A1
        MOVE.L    A1,listener(A3)
        MOVE.W    #openSkt,D0
        BSR.W     CallMPPAsync                  ; the code continues here when the socket is open
        BEQ.S     MatchATPAddr.opened
        BSR.W     FreeATPSendBlock              ; error: free the send block
        BRA.S     MatchATPAddr.toExit
MatchATPAddr.opened:
        MOVE.B    socket(A3),D1
        BSR.W     SetATPBitmap                  ; D2 becomes 4 times the index
        MOVE.L    A0,avReplyPBs(A2,D2.W)
        LEA       avNextTIDII(A2),A1
        MOVE.W    (A1),reqTID(A0)
        BSET      #tidValid,atpFlags(A0)
        ADDQ.W    #1,(A1)
        LSR.W     #2,D2
        MOVE.B    D1,avReplySkts(A2,D2.W)
        LEA       avReplyTimers(A2,D2.W),A1
        CLR.B     (A1)                          ; stop the timer until the packet is out
        BSR.W     BuildATPRequest
        ; A fault: the request goes out before ATPKeepCall removes the call from the queue of the
        ; driver. If the response comes in this time, the completion routine can send the block
        ; again. If a different call waits, ATPKeepCall then makes the queue empty, and both calls
        ; are lost. Apple corrected this for the Portable (PatchPortableROM.a:371-482).
        BSR.W     SendATPPacket                 ; the code continues here when the packet is out
        BSR.W     FreeATPSendBlock
        MOVE.B    timeoutVal(A0),(A1)           ; start the timer
        MOVE.W    SR,-(SP)
        MOVE.W    #sccLockout,SR
        BRA.W     ATPKeepCall                   ; the call stays open until the response is here
DoNSendRequest:
        ; Control call 248, NSendRequest: sends a request from a socket that the program opened.
        ; Many of these calls can use the same socket. Thus the timer and the transaction ID are in
        ; the call.
        BSR.S     SndRqInit                     ; A3 = a send block
        BNE.S     MatchATPAddr.refused
        BSR.S     SetATPBitmap                  ; D2 becomes 4 times the index of the socket
        MOVE.W    SR,-(SP)
        MOVE.W    #sccLockout,SR
MatchATPAddr.newTID:
        LEA       avNSendsII(A2),A1
        ADDA.W    D2,A1
        MOVE.W    avNextTIDII(A2),D3
        MOVEQ     #0,D0                         ; D0 counts the calls in the queue
MatchATPAddr.compare:
        TST.L     (A1)
        BEQ.S     MatchATPAddr.unique
        ADDQ.W    #1,D0
        MOVEA.L   (A1),A1
        CMP.W     reqTID(A1),D3
        BNE.S     MatchATPAddr.compare
        ADDQ.W    #1,avNextTIDII(A2)            ; an open call has this ID: use the next one, and start again
        BRA.S     MatchATPAddr.newTID
MatchATPAddr.unique:
        MOVE.W    (SP)+,SR
        CMP.W     avMaxNSendsII(A2),D0
        BCS.S     MatchATPAddr.accept
        ; A bug: the error exit does not free the send block in A3, as at $02B844.
        MOVE.W    #tooManyReqs,D0               ; the send block is not free again
MatchATPAddr.refused:
        BRA.W     ATPExit
MatchATPAddr.accept:
        MOVE.W    D3,reqTID(A0)
        BSET      #tidValid,atpFlags(A0)
        ADDQ.W    #1,avNextTIDII(A2)
        MOVE.B    timeoutVal(A0),nsTimer(A0)
        LEA       avNSendsII(A2),A1
        ADDA.W    D2,A1
        BSR.W     QueueATPCall                  ; the call stays open until the response is here
        BSR.W     BuildATPRequest
        BSR.S     SendATPPacket                 ; the code continues here when the packet is out
        MOVEQ     #0,D0
        BRA.W     FreeATPSendBlock

;---------------------------------------------------------------------------------------------------
; SndRqInit                                                                                 $02B994
;
; Starts a request: it makes sure that the data is not too long, and gets a send block.
;
; Name:  Apple, ROMSndRqInit in PatchIIROM.a:3435
; In:    A0.L  parameter block of the request
; Out:   D0.W  0, ddpLenErr or noDataArea. The flags have the same result
;        A3.L  the send block
; Uses:  D0, A3
;---------------------------------------------------------------------------------------------------
SndRqInit:
        MOVEQ     #ddpLenErr,D0
        CMPI.W    #atpMaxData,reqLength(A0)
        BHI.S     SndRqInit.exit
        BSR.W     GetATPSendBlock
SndRqInit.exit:
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; SetATPBitmap                                                                              $02B9A6
;
; Makes currBitmap: one bit for each buffer. The listener clears the bit of each response that
; comes. The request is complete when all bits are 0.
;
; Name:  ours
; In:    A0.L  parameter block of the request
;        D2.W  an index
; Out:   D2.W  4 times the index
; Uses:  D0, D2, A1
;---------------------------------------------------------------------------------------------------
SetATPBitmap:
        LEA       atpFlags(A0),A1
        BCLR      #atpEOMBit,(A1)               ; the listener sets it when a response has this bit
        CLR.B     -(A1)                         ; currBitmap. It is the same byte as atpSocket, which is not necessary after this
        MOVE.B    numOfBuffs(A0),D0
        BEQ.S     SetATPBitmap.exit
        SUBQ.B    #1,D0
SetATPBitmap.setBit:
        BSET      D0,(A1)
        SUBQ.B    #1,D0
        BPL.S     SetATPBitmap.setBit
SetATPBitmap.exit:
        CLR.B     numOfResps(A0)
        LSL.W     #2,D2
        RTS

;---------------------------------------------------------------------------------------------------
; SendATPPacket                                                                             $02B9C6
;
; Sends one ATP packet with WriteDDP. It makes the write data structure: the DDP header, the ATP
; header and the data. It continues into CallMPPAsync.
;
; Name:  ours
; In:    A0.L  the parameter block of the ATP call, for its flags
;        A3.L  a send block with the ATP header
;        D0.W  length of the data
;        D1.B  the socket that sends
;        D2.L  address of the data
;        D3.L  the destination: network, node, socket
; Out:   as CallMPPAsync
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
SendATPPacket:
        MOVEM.L   A0-A1,-(SP)
        BTST      #sendCHK,atpFlags(A0)
        SNE       checkSumFlag(A3)
        ANDI.B    #controlMask,sbATPHdr(A3)     ; only the good bits of the control byte
        LEA       sbWDS(A3),A1
        MOVE.L    A1,wdsPointer(A3)
        ADDQ.W    #2,A1                         ; the length of the first entry stays open
        LEA       sbDDPHdr(A3),A0
        MOVE.L    A0,(A1)+                      ; entry 1: the space for the LAP and DDP headers
        MOVE.B    #atp,lapHdSz+ddpType(A0)
        ADDQ.W    #lapHdSz+ddpDstNet,A0
        ; The address is a long, but its parts are not together in the header. 3 writes of different
        ; sizes put each part in its position. Some bytes go into the source address, but .MPP
        ; writes the correct source address after that.
        MOVE.L    D3,(A0)+                      ; ddpDstNet. The other 2 bytes go into ddpSrcNet
        MOVE.W    D3,(A0)+                      ; ddpDstNode. The other byte goes into ddpSrcNode
        MOVE.B    D3,(A0)                       ; ddpDstSkt
        MOVE.W    #atpHdSz,(A1)+                ; entry 2: the ATP header
        LEA       sbATPHdr(A3),A0
        MOVE.L    A0,(A1)+
        MOVE.W    D0,(A1)+                      ; entry 3: the data
        MOVE.L    D2,(A1)+
        CLR.W     (A1)+                         ; the end
        MOVEM.L   (SP)+,A0-A1
        MOVE.W    #writeDDP,D0

;---------------------------------------------------------------------------------------------------
; CallMPPAsync                                                                              $02BA10
;
; Makes an asynchronous control call to .MPP, and lets the code after the BSR continue when .MPP
; completed the call. The full driver uses this method. The routine removes its return address from
; the stack and keeps it in the send block. Then it returns to the caller of its caller. When .MPP
; completes the call, MPPCallDone jumps to the address from the send block. Thus the code of .ATP
; has the usual sequence, although it does not wait.
;
; Name:  ours
; In:    A3.L  a send block
;        D0.W  the control code
;        D1.B  the socket
;        (SP)  return address: where the code continues after the call
; Out:   to the code after the BSR: D0.W = the result and the flags for it, A2.L = the ATP
;        variables, and D1-D3, A0, A1, A3 as before
;        to the caller of the caller: D0.L = 0
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
CallMPPAsync:
        MOVEM.L   D1-D3/A0-A1,sbRegs(A3)
        MOVE.L    (SP)+,sbReturn(A3)            ; this also removes it from the stack
        LEA       MPPCallDone(PC),A0
        MOVE.L    A0,ioCompletion(A3)
        MOVEA.L   A3,A0
        MOVE.B    D1,socket(A0)
        MOVE.W    D0,csCode(A0)
        _Control  +$400                         ; _Control ,ASYNC. GetATPSendBlock put the number of .MPP into ioRefNum
        MOVEQ     #0,D0
        RTS                                     ; to the caller of the caller

;---------------------------------------------------------------------------------------------------
; MPPCallDone                                                                               $02BA32
;
; The completion routine for each call to .MPP. It gets the registers back and continues after the
; BSR to CallMPPAsync. This can be at interrupt level, or before the _Control call in CallMPPAsync
; returns.
;
; Name:  ours
; In:    A0.L  the send block
;        D0.W  the result
; Out:   as CallMPPAsync, to the code after the BSR
; Uses:  D1-D3, A0-A3
;---------------------------------------------------------------------------------------------------
MPPCallDone:
        MOVEA.L   A0,A3
        MOVE.L    sbReturn(A0),-(SP)            ; the RTS goes there
        MOVEM.L   sbRegs(A0),D1-D3/A0-A1
        MOVEA.L   ABusVars,A2
        MOVEA.L   atpVars(A2),A2
        TST.W     D0                            ; flags for the result
        RTS

;---------------------------------------------------------------------------------------------------
; BuildATPRequest                                                                           $02BA4A
;
; Puts the header of a request packet into the send block, and gets the registers for SendATPPacket.
; It continues into AddATPData.
;
; Name:  ours
; In:    A0.L  parameter block of SendRequest or NSendRequest
;        A3.L  the send block
; Out:   D0.W, D2.L, D3.L  for SendATPPacket
; Uses:  D0, D2, D3
;---------------------------------------------------------------------------------------------------
BuildATPRequest:
        LEA       sbATPHdr(A3),A3
        MOVEQ     #atpReqCode,D0
        OR.B      atpFlags(A0),D0               ; with the exactly-once bit
        BCLR      #atpEOMBit,D0                 ; this bit is only for responses
        MOVE.B    D0,(A3)+                      ; atpControl
        MOVE.B    currBitmap(A0),(A3)+          ; atpBitmap: only the responses that did not come
        MOVE.W    reqTID(A0),(A3)+              ; atpTransID
        MOVE.L    addrBlock(A0),D3

;---------------------------------------------------------------------------------------------------
; AddATPData                                                                                $02BA66
;
; Puts the user bytes into the ATP header, and gets the data of the packet from the parameter block.
;
; Name:  ours
; In:    A0.L  parameter block
;        A3.L  atpUserData in the send block
; Out:   A3.L  the send block
;        D0.W  length of the data
;        D2.L  address of the data
; Uses:  D0, D2, A3
;---------------------------------------------------------------------------------------------------
AddATPData:
        MOVE.L    userData(A0),(A3)
        MOVE.W    reqLength(A0),D0
        MOVE.L    reqPointer(A0),D2
        SUBA.W    #sbATPHdr+atpUserData,A3
ATPTimerRTS:
        RTS

;---------------------------------------------------------------------------------------------------
; FirstNSend                                                                                $02BA78
;
; Gets the first NSendRequest of a socket.
;
; Name:  ours
; In:    A2.L  the ATP variables
;        D2.W  the index of the socket
; Out:   A0.L  parameter block of the call, or 0. Z = 1 if there is none
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
FirstNSend:
        MOVE.W    D2,D0
        LSL.W     #2,D0
        ADDA.W    D0,A2
        MOVEA.L   avNSendsII(A2),A0
        SUBA.W    D0,A2
        MOVE.L    A0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; ATPReqFailed                                                                              $02BA88
;
; Ends a request that is not complete after all its tries.
;
; Name:  ours
; In:    A0.L  parameter block of the request
; Out:   none
; Uses:  D0, and what the completion routine changes, but not D1-D3 and A0-A3
;---------------------------------------------------------------------------------------------------
ATPReqFailed:
        MOVE.W    #reqFailed,D0
        BRA.W     CompleteReq

;---------------------------------------------------------------------------------------------------
; CountATPRetry                                                                             $02BA90
;
; Counts one try of a request. A retry count of 255 shows that there is no limit.
;
; Name:  ours
; In:    A0.L  parameter block of the request
; Out:   C     1 = no more tries
; Uses:  none
;---------------------------------------------------------------------------------------------------
CountATPRetry:
        CMPI.B    #$FF,retryCount(A0)
        BEQ.S     CountATPRetry.exit            ; CMPI gives C = 0 here
        SUBQ.B    #1,retryCount(A0)             ; C = 1 if the count was 0
CountATPRetry.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; UnlinkNSend                                                                               $02BA9E
;
; Removes an NSendRequest from the queue of its socket.
;
; Name:  ours
; In:    A0.L  parameter block of the call
;        A2.L  the ATP variables
;        D2.W  the index of the socket
; Out:   D0.W  0, or cbNotFound if the call is not in this queue. The flags have the same result
; Uses:  D0, A1
;---------------------------------------------------------------------------------------------------
UnlinkNSend:
        MOVE.W    D2,D0
        LSL.W     #2,D0
        LEA       avNSendsII(A2),A1
        ADDA.W    D0,A1
        MOVE.W    SR,-(SP)
        MOVE.W    #sccLockout,SR
UnlinkNSend.find:
        MOVE.L    (A1),D0                       ; A1 = the element before
        BEQ.S     UnlinkNSend.notThere
        SUB.L     A0,D0
        AND.L     Lo3Bytes,D0                   ; compare only the 24 address bits. D0 = 0 if it is this one
        BEQ.S     UnlinkNSend.found
        MOVEA.L   (A1),A1                       ; the next element
        BRA.S     UnlinkNSend.find
UnlinkNSend.found:
        MOVE.L    (A0),(A1)
UnlinkNSend.exit:
        MOVE.W    (SP)+,SR
        TST.W     D0
        RTS
UnlinkNSend.notThere:
        MOVE.W    #cbNotFound,D0
        BRA.S     UnlinkNSend.exit

;---------------------------------------------------------------------------------------------------
; ATPCheckTime                                                                              $02BACC
;
; The timer task of .ATP, each 60 ticks. It sends requests again that are not complete, and ends a
; request with reqFailed after its last try. It also releases a response control block when rcAge is
; 30.
;
; Each packet goes out with CallMPPAsync. Thus the task returns to the VBL Manager after the first
; packet, and the other parts operate in completion routines. Bit 7 of avFlagsII prevents a second
; start in this time.
;
; Name:  ours, CheckTime in PatchPlusROM.a:1469
; In:    A0.L  the VBL task, avVBLTaskII
; Out:   none
; Uses:  D0-D3, A0-A3, and what the completion routine changes
;---------------------------------------------------------------------------------------------------
ATPCheckTime:
        LEA       -avVBLTaskII(A0),A2           ; A2 = the ATP variables
        MOVE.W    #1,vblCount(A0)
        BSET      #7,avFlagsII(A2)
        BNE.S     ATPTimerRTS                   ; the last second is not complete: try again at the next tick
        MOVE.W    #VBL60,vblCount(A0)
        BSR.W     GetATPSendBlock               ; A3 = a send block, for all packets of this second
        BNE.W     ATPCheckTime.rspCBs           ; none is free: no requests this time
        ; Step 1: the SendRequests. Each has an entry in the table with a timer.
        MOVEQ     #TCBE,D2
ATPCheckTime.nextTCB:
        MOVE.W    SR,-(SP)
        MOVE.W    #sccLockout,SR
ATPCheckTime.countTCB:
        SUBQ.W    #1,D2
        BMI.S     ATPCheckTime.nsends
        MOVE.B    avReplySkts(A2,D2.W),D1
        BEQ.S     ATPCheckTime.countTCB
        LEA       avReplyTimers(A2,D2.W),A1
        TST.B     (A1)
        BEQ.S     ATPCheckTime.countTCB         ; stopped: the packet is not out, or timeoutVal is 0
        SUBQ.B    #1,(A1)
        BNE.S     ATPCheckTime.countTCB         ; not the time for a new try
        MOVE.W    D2,D3
        LSL.W     #2,D3
        MOVEA.L   avReplyPBs(A2,D3.W),A0
        BSR.W     CountATPRetry
        BCS.S     ATPCheckTime.tcbFailed        ; no more tries
        MOVE.B    timeoutVal(A0),(A1)           ; start the timer again
        MOVEA.W   D2,A1                         ; BuildATPRequest changes D2. CallMPPAsync keeps A1
        BSR.W     BuildATPRequest
        MOVE.W    (SP)+,SR                      ; SR must be back before the call
        BSR.W     SendATPPacket                 ; the code continues here when the packet is out
        MOVE.W    A1,D2
        BRA.S     ATPCheckTime.nextTCB
ATPCheckTime.tcbFailed:
        MOVE.W    (SP)+,SR
        CLR.B     avReplySkts(A2,D2.W)          ; the entry is free
        MOVE.W    #closeSkt,D0
        BSR.W     CallMPPAsync
        BSR.W     ATPReqFailed                  ; end the request with reqFailed
        BRA.S     ATPCheckTime.nextTCB
        ; Step 2: the NSendRequests. Each has its timer in the parameter block. First the code
        ;         counts all timers of a socket down.
ATPCheckTime.nsends:
        MOVEQ     #avSockCountII,D2             ; 126 sockets
ATPCheckTime.nextSkt:
        SUBQ.W    #1,D2
        BMI.S     ATPCheckTime.sendsDone
        MOVE.B    avSockets(A2,D2.W),D1
        BEQ.S     ATPCheckTime.nextSkt
        BSR.W     FirstNSend
        BEQ.S     ATPCheckTime.nextSkt          ; no NSendRequest
ATPCheckTime.countAll:
        SUBQ.B    #1,nsTimer(A0)
        MOVEA.L   (A0),A0
        MOVE.L    A0,D0
        BNE.S     ATPCheckTime.countAll
        ; Then it looks for a timer that is 0. It starts again at the first call after each packet,
        ; because the queue can change while the packet goes out.
ATPCheckTime.scan:
        BSR.W     FirstNSend
        BEQ.S     ATPCheckTime.nextSkt
ATPCheckTime.findZero:
        TST.B     nsTimer(A0)
        BEQ.S     ATPCheckTime.retry
        MOVEA.L   (A0),A0
        MOVE.L    A0,D0
        BNE.S     ATPCheckTime.findZero
        BRA.S     ATPCheckTime.nextSkt
ATPCheckTime.retry:
        BSR.W     CountATPRetry
        BCS.S     ATPCheckTime.failed
        ; If timeoutVal is 0, the timer first goes from 0 to 255, thus the first new try comes after
; 256 seconds. After that, the timer stays at 0, and the code uses all tries with
        ; no time between them. If retryCount is 255, this continues until the call is complete.
        MOVE.B    timeoutVal(A0),nsTimer(A0)
        MOVEA.W   D2,A1                         ; BuildATPRequest changes D2. CallMPPAsync keeps A1
        BSR.W     BuildATPRequest
        MOVE.W    (SP)+,SR
        BSR.W     SendATPPacket                 ; the code continues here when the packet is out
        MOVE.W    A1,D2
ATPCheckTime.again:
        MOVE.W    SR,-(SP)
        MOVE.W    #sccLockout,SR
        BRA.S     ATPCheckTime.scan
ATPCheckTime.failed:
        BSR.W     UnlinkNSend
        MOVE.W    (SP)+,SR
        BSR.W     ATPReqFailed
        BRA.S     ATPCheckTime.again
ATPCheckTime.sendsDone:
        MOVE.W    (SP)+,SR
        BSR.W     FreeATPSendBlock
        ; Step 3: the response control blocks.
ATPCheckTime.rspCBs:
        MOVE.W    SR,-(SP)
        MOVE.W    #sccLockout,SR
        MOVEQ     #avRspCountII,D2
        LEA       avRspCBsII(A2),A3
ATPCheckTime.nextCB:
        SUBQ.W    #1,D2
        BMI.S     ATPCheckTime.allDone
        TST.B     (A3)+                         ; rcSocket
        BEQ.S     ATPCheckTime.skipCB           ; free
        ADDQ.B    #1,(A3)                       ; rcAge: each request or response sets it back to 0
        CMPI.B    #releaseTime,(A3)
        BNE.S     ATPCheckTime.skipCB
        MOVEA.L   rcRspPB-rcAge(A3),A0
        CLR.B     rcSocket-rcAge(A3)            ; the block is free
        MOVE.L    A0,D0
        BEQ.S     ATPCheckTime.skipCB           ; there was no SendResponse
        MOVE.W    #noRelErr,D0                  ; the requester did not release the transaction
        BSR.S     CompleteReq
ATPCheckTime.skipCB:
        ADDA.W    #rcSize-rcAge,A3
        BRA.S     ATPCheckTime.nextCB
ATPCheckTime.allDone:
        MOVE.W    (SP)+,SR
        BCLR      #7,avFlagsII(A2)
        RTS

;---------------------------------------------------------------------------------------------------
; CompleteReq                                                                               $02BBE2
;
; Ends an ATP call: it writes the result and calls the completion routine of the program, if there
; is one. It does not use IODone, because the call is not in the queue of the driver.
;
; In:    A0.L  parameter block of the call
;        D0.W  the result
; Out:   none
; Uses:  none, and what the completion routine changes, but not D1-D3 and A0-A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
CompleteReq:
        MOVE.W    D0,ioResult(A0)
        MOVEM.L   D1-D3/A0-A3,-(SP)
        MOVE.L    ioCompletion(A0),D1
        BEQ.S     CompleteReq.none
        MOVEA.L   D1,A1
        TST.W     D0                            ; flags for the result
        JSR       (A1)
CompleteReq.none:
        MOVEM.L   (SP)+,D1-D3/A0-A3
        RTS
DoKillSendReq:
        ; Control call 258, KillSendReq: stops the SendRequest or NSendRequest with this parameter
        ; block.
        MOVEA.L   aKillQEl(A0),A0               ; A0 = the call to stop
        CMPI.W    #nSendRequest,csCode(A0)
        BNE.S     CompleteReq.sendReq           ; it is a SendRequest
        MOVEQ     #avSockCountII-1,D2
CompleteReq.nextSkt:
        TST.B     avSockets(A2,D2.W)
        BEQ.S     CompleteReq.noSkt
        BSR.W     UnlinkNSend                   ; is it in the queue of this socket?
        BEQ.S     CompleteReq.abort             ; yes, and it is out of the queue
CompleteReq.noSkt:
        DBF       D2,CompleteReq.nextSkt
CompleteReq.notThere:
        MOVE.W    #cbNotFound,D0
        BRA.W     ATPExit
CompleteReq.sendReq:
        MOVEQ     #TCBE-1,D2
CompleteReq.nextTCB:
        TST.B     avReplySkts(A2,D2.W)
        BEQ.S     CompleteReq.otherTCB
        MOVE.W    D2,D3
        LSL.W     #2,D3
        MOVE.L    avReplyPBs(A2,D3.W),D3
        SUB.L     A0,D3
        AND.L     Lo3Bytes,D3                   ; compare only the 24 address bits
        BEQ.S     CompleteReq.stop
CompleteReq.otherTCB:
        DBF       D2,CompleteReq.nextTCB
        BRA.S     CompleteReq.notThere
DoRelTCB:
        ; Control call 256, RelTCB: stops a SendRequest. The program gives its transaction ID and
        ; its destination.
        MOVE.W    transID(A0),D1
        MOVEQ     #TCBE-1,D2
CompleteReq.nextTID:
        TST.B     avReplySkts(A2,D2.W)
        BEQ.S     CompleteReq.otherTID
        MOVE.W    D2,D0
        LSL.W     #2,D0
        MOVEA.L   avReplyPBs(A2,D0.W),A0
        CMP.W     reqTID(A0),D1
        BNE.S     CompleteReq.otherTID
        LEA       addrBlock(A0),A1              ; the request must go to the same address
        BSR.W     MatchATPAddr
        BEQ.S     CompleteReq.stop
CompleteReq.otherTID:
        DBF       D2,CompleteReq.nextTID
CompleteReq.noTID:
        MOVE.W    #cbNotFound,D0
        BRA.W     ATPExit
CompleteReq.stop:
        BSR.W     GetATPSendBlock               ; A3 = a send block
        BNE.W     ATPExit
        MOVE.B    avReplySkts(A2,D2.W),D1
        CLR.B     avReplySkts(A2,D2.W)          ; the entry is free
        MOVE.W    #closeSkt,D0                  ; D1 = its socket
        BSR.W     CallMPPAsync
        BSR.W     FreeATPSendBlock
CompleteReq.abort:
        MOVE.W    #reqAborted,D0
        BSR.W     CompleteReq
CompleteReq.ok:
        BRA.W     ATPDone
DoRelRspCB:
        ; Control call 249, RelRspCB: stops an exactly-once transaction for the responder.
        MOVE.W    transID(A0),D0
        BSR.W     FindRspCB
        BNE.S     CompleteReq.noTID
        MOVEA.L   rcRspPB(A1),A0
        CLR.B     (A1)                          ; rcSocket: the block is free
        MOVE.L    A0,D0
        BEQ.S     CompleteReq.released          ; there was no SendResponse
        CLR.W     D0                            ; the SendResponse has no error
        BSR.W     CompleteReq
CompleteReq.released:
        BRA.S     CompleteReq.ok

;---------------------------------------------------------------------------------------------------
; ATPGotRelease                                                                             $02BCB4
;
; Receives a release packet: the requester has all responses of an exactly-once transaction. The
; routine releases the response control block, and the SendResponse of the program is complete.
;
; Name:  ours
; In:    A0, A1, D1  as ATPListener
;        A2.L  the .MPP variables
;        A3.L  the byte after the first 3 bytes of the ATP header
;        A4.L  ReadPacket. ReadRest is at 2(A4)
; Out:   none
; Uses:  D0-D3, A0-A5, and what the completion routines of the serial and ATP drivers change
;---------------------------------------------------------------------------------------------------
ATPGotRelease:
        MOVEQ     #5,D3                         ; the other 5 bytes of the ATP header
        JSR       rhReadRest(A4)
        BSR.W     ATPCheckDDP                   ; the checksum. D1 = the address of the requester, A3 = the byte after the ATP header
        BNE.S     ATPReqRTS
        MOVE.L    D1,D3
        MOVE.W    atpTransID-atpHdSz(A3),D0
        MOVE.B    -atpHdSz-atpOurSkt(A3),D1     ; the socket here
        MOVEA.L   atpVars(A2),A2
        BSR.W     FindRspCB
        BNE.S     ATPReqRTS
        CLR.B     (A1)                          ; rcSocket: the block is free
        MOVE.L    rcRspPB(A1),D0
        BEQ.S     ATPReqRTS
        MOVEA.L   D0,A0
        MOVE.L    -(A3),userData(A0)            ; the 4 user bytes of the release packet
        CLR.W     D0
        BRA.W     CompleteReq

;---------------------------------------------------------------------------------------------------
; ATPReadRequest                                                                            $02BCE8
;
; Receives a request packet: it reads the data into the buffer of the first GetRequest that waits at
; the socket. ATPGotRequest does the other work.
;
; Name:  ours
; In:    D3.B  the control byte
;        D2.W  4 times the index of the socket
;        A5.L  the ATP variables
;        A0-A4, D1  as ATPGotRelease
; Out:   none
; Uses:  D0-D3, A0-A5, and what the completion routines of the serial and ATP drivers change
;---------------------------------------------------------------------------------------------------
ATPReadRequest:
        ADD.B     D3,D3
        BPL.W     ATPIgnore                     ; bit 6 = 0 also: not a request
        MOVE.W    #5,D3                         ; the other 5 bytes of the ATP header
        JSR       (A4)
        BNE.S     ATPReqRTS
        ADDA.W    D2,A5
        MOVEA.L   avGetReqsII(A5),A5
        MOVE.L    A5,D3
        BEQ.S     ATPReadRequest.read           ; no GetRequest: D3 = 0, do not keep the data
        MOVE.W    reqLength(A5),D3
        MOVEA.L   reqPointer(A5),A3
ATPReadRequest.read:
        JSR       rhReadRest(A4)
        BSR.W     ATPCheckDDP                   ; the checksum
        BEQ.W     ATPGotRequest
ATPReqRTS:
        RTS

;---------------------------------------------------------------------------------------------------
; ATPSktListeners                                                                           $02BD16
;
; The socket listeners of the 126 sockets that programs can open. .MPP does not tell a listener the
; index of its socket. Thus each socket has a different entry here, and the code finds the index in
; D2.
;
; Each entry is only one instruction of 2 bytes. The code runs from the entry through all the
; entries after it, and each of them subtracts 4 from A2. The entry of socket n thus subtracts 4 *
; (126 - n). A2 had the variables of .MPP, and the difference to ABusVars, plus 4 * 126, is 4 * n.
; Then the routine continues into ATPListener. The SE has 4 bytes for each socket: a MOVEQ and a
; branch. That is not possible here, because a MOVEQ has a maximum of 127, and the index of the last
; socket times 4 is 500.
;
; Name:  ours
; In:    A2.L  the .MPP variables, the same address as in ABusVars
;        A0, A1, A3, A4, D1  as ATPListener
; Out:   D2.W  4 times the index, to ATPListener
; Uses:  D0-D3, A0-A5, and what the completion routines of the serial and ATP drivers change
;---------------------------------------------------------------------------------------------------
ATPSktListeners:
        SUBQ.W    #4,A2                         ; socket 0: 126 subtractions
        SUBQ.W    #4,A2                         ; socket 1
        SUBQ.W    #4,A2                         ; socket 2, and so on
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2
        SUBQ.W    #4,A2                         ; socket 125: one subtraction
        MOVE.L    A2,D2                         ; A2 = the .MPP variables - 4 * (126 - n)
        MOVEA.L   ABusVars,A2                   ; the correct value of A2 again, for ATPListener
        SUB.L     A2,D2                         ; D2 = -4 * (126 - n)
        ADDI.W    #4*avSockCountII,D2           ; D2 = 4 * n

;---------------------------------------------------------------------------------------------------
; ATPListener                                                                               $02BE1E
;
; The listener for all sockets that programs opened. A packet here is a request, a release packet,
; or a response to an NSendRequest. .MPP calls it at interrupt level while the packet comes in. Thus
; the code must read each part in time, and it reads the header in pieces.
;
; ATPReadResp is the part that reads a response into its buffer. The listener of SendRequest uses it
; also.
;
; Name:  ours
; In:    A0, A1  the SCC read and write addresses, for ReadPacket
;        A2.L  the .MPP variables
;        A3.L  the byte after the DDP header in the read header area
;        A4.L  ReadPacket. ReadRest is at 2(A4)
;        D1.W  the number of bytes that are not read
;        D2.W  4 times the index of the socket
;        ATPReadResp: A5.L = the parameter block of the request, A3.L = the byte after the ATP
;        header
; Out:   none
; Uses:  D0-D3, A0-A5, and what the completion routines of the serial and ATP drivers change
;---------------------------------------------------------------------------------------------------
ATPListener:
        MOVEQ     #3,D3
        CMPI.B    #atp,-(A3)                    ; the DDP type. A3 moves back to an even address
        BNE.S     ATPIgnore                     ; not an ATP packet
        JSR       (A4)                          ; ReadPacket: the first 3 bytes of the ATP header
        BNE.S     ATPListenRTS                  ; a receive error
        MOVEA.L   atpVars(A2),A5                ; A5 = the ATP variables
        MOVE.B    atpControl-3(A3),D3
        BPL.S     ATPListener.request           ; bit 7 = 0: a request
        ADD.B     D3,D3
        BMI.S     ATPListener.release           ; bits 7 and 6 = 1: a release packet
        ADDA.W    D2,A5
        MOVEA.L   avNSendsII(A5),A5             ; a response
        MOVE.L    A5,D0
        BEQ.S     ATPIgnore                     ; no NSendRequest waits
        MOVEQ     #3,D3                         ; 3 more bytes: the transaction ID is here
        JSR       (A4)
        BNE.S     ATPListenRTS
        MOVE.W    atpTransID-6(A3),D0
ATPListener.find:
        CMP.W     reqTID(A5),D0
        BEQ.S     ATPListener.found
        MOVEA.L   (A5),A5                       ; the next call
        MOVE.L    A5,D3
        BNE.S     ATPListener.find
ATPIgnore:
        CLR.W     D3                            ; no data
        JMP       rhReadRest(A4)                ; ReadRest with a size of 0 discards the packet
ATPListener.request:
        BRA.W     ATPReadRequest
ATPListener.release:
        BRA.W     ATPGotRelease
ATPListener.found:
        MOVEQ     #2,D3                         ; the last 2 bytes of the header
        JSR       (A4)
        BNE.S     ATPListenRTS
ATPReadResp:
        ; A bug: for a SendRequest, the code did not examine the transaction ID before this point.
        ;        .MPP always opens the free dynamic socket with the highest number. Thus a response
        ;        to the last request can come to the socket of this request. Its data then replaces
        ;        the correct data in the buffer. ATPGotResponse discards the packet, but only after
        ;        that. Apple's patch for this ROM examines the ID first (PatchIIROM.a:3420-3508).
        MOVE.B    atpRespNo-atpHdSz(A3),D3
        CMP.B     numOfBuffs(A5),D3
        BCC.S     ATPIgnore                     ; no buffer for this response
        ASL.W     #2,D3                         ; 12 bytes for each BDS entry
        MOVE.W    D3,D0
        ADD.W     D0,D3
        ADD.W     D0,D3
        MOVEA.L   bdsPointer(A5),A3
        ADDA.W    D3,A3
        MOVE.W    (A3)+,D3                      ; D3 = the size of the buffer
        MOVEA.L   (A3)+,A3                      ; A3 = the buffer
        MOVE.L    A5,-(SP)                      ; ReadRest can change A5
        JSR       rhReadRest(A4)
        BSR.W     ATPCheckDDP                   ; the checksum
        MOVEA.L   (SP)+,A0
        BEQ.S     ATPGotResponse                ; correct: record the response
ATPListenRTS:
        RTS

;---------------------------------------------------------------------------------------------------
; ATPReplyListener                                                                          $02BE98
;
; The socket listener for the socket that SendRequest opens. It accepts only responses. The
; routine finds the request that waits for the packet, and continues in the code that all ATP
; listeners share. That code puts the data into the correct response buffer.
;
; ATPGotResponse is the part after the data is in memory. It records the response. If all responses
; are here, it completes the request, and for an exactly-once transaction it also sends a release
; packet.
;
; A bug: the code examines the transaction ID only after the data is in the buffer. See ATPReadResp.
;
; In:    A0, A1  the SCC read and write addresses, for ReadPacket
;        A2.L  the .MPP variables
;        A3.L  the byte after the DDP header in the read header area
;        A4.L  ReadPacket. ReadRest is at 2(A4)
;        D1.W  the number of bytes that are not read
;        ATPGotResponse: A0.L = the parameter block of the request, D1.L = the source address, D2.W
;        = 4 times the socket index, D3.W = the size of the buffer minus the size of the data, A3.L
;        = the byte after the ATP header
; Out:   none
; Uses:  D0-D3, A0-A5, and what the completion routines of the serial and ATP drivers change
; Doc:   Inside Macintosh: Networking, "Using Registers and Packet Headers"
; Name:  ours
;---------------------------------------------------------------------------------------------------
ATPReplyListener:
        MOVEQ     #atpHdSz,D3
        CMPI.B    #atp,-(A3)                    ; the DDP type. A3 moves back to an even address
        BNE.S     ATPIgnore                     ; not an ATP packet: discard it
        JSR       (A4)                          ; ReadPacket: the ATP header replaces the DDP type
        BNE.S     ATPListenRTS                  ; a receive error: ReadPacket already reset the receiver
        MOVEA.L   atpVars(A2),A5                ; A5 = the ATP variables
        MOVE.B    -atpHdSz-atpOurSkt(A3),D0     ; the destination socket, in a short or a long header
        MOVE.B    -atpHdSz(A3),D2               ; the control byte
        BPL.S     ATPIgnore                     ; bit 7 = 0: a request. This socket does not accept it
        ADD.B     D2,D2                         ; move bit 6 to the sign bit
        BMI.S     ATPIgnore                     ; a release packet: discard it
        ; Find the request that owns this socket. The search starts at the last of the 12 entries.
        MOVEQ     #TCBE-1,D2                    ; the last of the 12 requests
        LEA       avReplyPBs(A5),A5             ; the end of the table of sockets
ATPReplyListener.find:
        CMP.B     -(A5),D0
        DBEQ      D2,ATPReplyListener.find
        BNE.S     ATPIgnore                     ; no request: discard the packet
        ; Change the address of the socket entry to that of its parameter block.
        SUBA.W    D2,A5                         ; back to the start of the socket table
        LSL.W     #2,D2
        ADDA.W    D2,A5
        MOVEA.L   avReplyPBs-avReplySkts(A5),A5 ; A5 = the parameter block
        BRA.S     ATPReadResp                   ; read the data. This code comes back to ATPGotResponse
ATPGotResponse:
        ; The packet is in memory and has no error. Make sure that it answers this request.
        MOVEA.L   atpVars(A2),A2
        LEA       addrBlock(A0),A1              ; the address to which the request went
        EXG       D1,D3                         ; D3 = the source address, for the comparison
        BSR.W     MatchATPAddr                  ; a network number of 0 agrees with each network
        EXG       D1,D3
        BNE.S     ATPListenRTS                  ; a response from a different socket
        MOVE.L    -(A3),D1                      ; the 4 user bytes
        MOVE.W    -(A3),D0                      ; the transaction ID
        CMP.W     reqTID(A0),D0
        BNE.S     ATPListenRTS                  ; a response to an earlier transaction
        MOVE.B    -(A3),D0                      ; the response number
        CMPI.B    #atpMaxNum-1,D0
        BHI.S     ATPListenRTS
        ; Write the size and the user bytes into the entry of the buffer data structure (BDS).
        EXT.W     D0
        MULU.W    #bdsEntrySz,D0
        MOVEA.L   bdsPointer(A0),A1
        ADDA.W    D0,A1
        MOVE.W    (A1),D0                       ; bdsBuffSz
        ADDQ.W    #bdsDataSz,A1
        SUB.W     D3,D0                         ; D3 is negative if the packet was too large. D0 is then its full size
        MOVE.W    D0,(A1)+
        MOVE.L    D1,(A1)+                      ; bdsUserData
        ; Clear the bit of this response in the bitmap of the responses that did not come.
        LEA       currBitmap(A0),A1
        MOVE.B    (A3),D3
        SWAP      D2                            ; keep the response number in the high word of D2
        MOVE.B    D3,D2
        SWAP      D2
        SUBQ.W    #1,A3                         ; A3 = the control byte
        BCLR      D3,(A1)                       ; the bit was 0: the packet is a copy
        BEQ.S     ATPReplyListener.counted      ; do not count it again
        ADDQ.B    #1,numOfResps(A0)
        MOVEQ     #atpEOMBit,D1
        BTST      D1,(A3)                       ; the end of the message?
        BEQ.S     ATPReplyListener.counted      ; no
ATPReplyListener.lastOne:
        BCLR      D3,(A1)                       ; no more responses come: clear this bit and the higher ones
        ADDQ.B    #1,D3
        CMPI.B    #atpMaxNum,D3
        BNE.S     ATPReplyListener.lastOne
        BSET      D1,atpFlags(A0)               ; tell the caller that the message has an end
ATPReplyListener.counted:
        MOVE.B    -atpOurSkt(A3),D1             ; D1 = our socket
        ; If the responder asks for our status (STS), send the request again with the new bitmap.
        BTST      #atpSTSBit,(A3)
        BEQ.S     ATPReplyListener.status
        BSR.W     GetATPSendBlock               ; A3 = a send block
        BNE.S     ATPReplyListener.status       ; none is free: do not answer
        MOVEA.L   D2,A1                         ; BuildATPRequest changes D2
        BSR.W     BuildATPRequest
        BSR.S     ATPIntsOn                     ; the rest of this code does not need the SCC
        BSR.W     SendATPPacket                 ; the code continues here when the packet is out
        BSR.W     FreeATPSendBlock
        MOVE.L    A1,D2
ATPReplyListener.status:
        TST.B     currBitmap(A0)
        BNE.S     ATPReplyRTS                   ; some responses did not come: wait
        ; All responses are here. The release packet and the call that closes the socket need a send
        ; block.
        BSR.W     GetATPSendBlock
        BEQ.S     ATPReplyListener.complete     ; a send block is free
        ; No send block is free. Set the bit of this response again, as if the packet did not come.
        ; The next try of the request then requests it again, and this code does its work at that
        ; time.
        ; A bug: numOfResps counts this response again at each such try.
        SWAP      D2                            ; D2 = the response number
        BSET      D2,currBitmap(A0)
        BRA.S     ATPReplyRTS
ATPReplyListener.complete:
        MOVE.W    reqTID(A0),sbATPHdr+atpTransID(A3)
        LSR.W     #2,D2                         ; D2 = the socket index
        CMPI.W    #nSendRequest,csCode(A0)
        BNE.S     ATPReplyListener.ownSocket    ; a SendRequest, which has its own socket
        BSR.W     UnlinkNSend                   ; remove the call from the queue of its socket
        BRA.S     ATPReplyListener.removed
ATPReplyListener.ownSocket:
        CLR.B     avReplySkts(A2,D2.W)          ; the entry is free
ATPReplyListener.removed:
        BSR.S     ATPIntsOn
        ; In an exactly-once transaction, tell the responder that it can release its response
        ; control block.
        BTST      #atpXOBit,atpFlags(A0)
        BEQ.S     ATPReplyListener.noRelease    ; not exactly-once
        MOVE.L    addrBlock(A0),D3
        MOVE.B    #atpRelCode,sbATPHdr(A3)
        CLR.L     sbATPHdr+atpUserData(A3)
        CLR.W     D0                            ; no data after the header
        BSR.W     SendATPPacket
ATPReplyListener.noRelease:
        CMPI.W    #nSendRequest,csCode(A0)
        BEQ.S     ATPReplyListener.free         ; its socket stays open
        MOVE.W    #closeSkt,D0                  ; D1 = the socket
        BSR.W     CallMPPAsync
ATPReplyListener.free:
        BSR.W     FreeATPSendBlock
        CLR.W     D0                            ; no error
        BRA.W     CompleteReq

;---------------------------------------------------------------------------------------------------
; ATPIntsOn                                                                                 $02BFBC
;
; Permits the SCC interrupts again. ATP calls it when the packet is in memory, because the work
; after that takes a long time.
;
; ATPGotRequest is a different routine in the same block. It completes the listener of the ATP
; sockets when a request is in memory. It gives the request to the first GetRequest call in the
; queue of the socket. For an exactly-once (XO) request it also keeps a response control block. If
; the same request comes again, that block shows which response to send again, and the client does
; not see the request again.
;
; In:    ATPGotRequest: A2.L = the .MPP variables, A3.L = the byte after the ATP header, D1.L = the
;        source address, D2.W = 4 times the socket index, D3.W = the size of the buffer minus the
;        size of the data. The data is in the buffer of the first GetRequest
; Out:   SR  the value of vSCCEnable (ATPIntsOn)
; Uses:  ATPIntsOn: none. ATPGotRequest: D0-D3, A0-A3, and what the completion routine changes
; Name:  ours
;---------------------------------------------------------------------------------------------------
ATPIntsOn:
        MOVE.L    A1,-(SP)
        MOVEA.L   ABusVars,A1
        MOVE.W    vSCCEnable(A1),SR
        MOVEA.L   (SP)+,A1
ATPReplyRTS:
        RTS
ATPGotRequest:
        MOVEA.L   atpVars(A2),A2
        MOVEA.L   -(A3),A1                      ; A1 = the 4 user bytes
        MOVE.W    -(A3),D0                      ; the transaction ID
        BTST      #atpXOBit,-atpTransID(A3)
        BEQ.S     ATPIntsOn.toClient            ; not exactly-once: give it to the client
        ; Is this exactly-once request new?
        MOVEM.L   D0-D4/A1/A3,-(SP)
        MOVE.L    D1,D3                         ; the source address
        MOVE.B    -atpOurSkt-atpTransID(A3),D1  ; our socket
        MOVE.W    D2,D4                         ; FindRspCB changes D2
        BSR.W     FindRspCB                     ; A1 = the response control block
        BEQ.S     ATPIntsOn.again               ; found: the request came before
        ADDA.W    D4,A2
        TST.L     avGetReqsII(A2)
        SUBA.W    D4,A2
        BEQ.S     ATPIntsOn.noNew               ; no GetRequest waits: the packet has no effect
        LEA       avRspCBsII(A2),A1             ; find a free block
        MOVEQ     #avRspCountII-1,D2
ATPIntsOn.findFree:
        TST.B     (A1)
        BEQ.S     ATPIntsOn.newCB
        ADDA.W    #rcSize,A1
        DBF       D2,ATPIntsOn.findFree
        MOVEM.L   (SP)+,D0-D4/A1/A3             ; all 32 are in use: ignore the request. The requester sends it again
        RTS
        ; A new transaction. This code fills the block before it examines the address filter of the
        ; socket. Thus a request that the filter refuses also keeps a block, until the timer task
        ; releases it.
ATPIntsOn.newCB:
        MOVE.B    D1,(A1)+                      ; rcSocket
        CLR.B     (A1)+                         ; rcAge
        MOVE.L    D3,(A1)+                      ; rcAddr
        MOVE.W    D0,(A1)+                      ; rcTID
        CLR.L     (A1)+                         ; rcRspPB: no response at this time
ATPIntsOn.noNew:
        MOVEM.L   (SP)+,D0-D4/A1/A3
ATPIntsOn.toClient:
        BRA.S     ATPIntsOn.deliver
        ; The request came before. Send again each response that its bitmap asks for.
        ; A bug: the loop does not examine the response control block again after each packet. The
        ;        transaction can end while a packet goes out. The program can then use the BDS and
        ;        the buffers for other data, and the loop sends this data or uses a bad address.
        ;        Apple's patch for this ROM stops the call to .MPP if the block is not there
        ;        (PatchIIROM.a:5403-5474). The System installs it only if the processor is a 68030,
        ;        thus not on the Mac II (PatchIIROM.a:6428-6434).
ATPIntsOn.again:
        MOVEA.L   A1,A0                         ; A0 = the response control block
        MOVEM.L   (SP)+,D0-D4/A1/A3
        MOVE.L    D1,D3                         ; D3 = the address of the requester
        MOVE.B    -atpOurSkt-atpTransID(A3),D1  ; D1 = our socket
        CLR.B     rcAge(A0)                     ; the transaction is active
        MOVE.L    rcRspPB(A0),D2
        BEQ.S     ATPIntsOn.rts                 ; the client gave no response at this time
        SWAP      D1                            ; the socket goes to the high word
        MOVE.B    -(A3),D1                      ; D1.B = the bitmap of the request
        MOVEA.L   D2,A0                         ; A0 = the SendResponse call
        MOVEA.L   bdsPointer(A0),A1
        MOVE.W    D0,D2
        BSR.W     GetATPSendBlock
        BNE.S     ATPIntsOn.rts                 ; no send block: ignore the request
        MOVE.B    #atpRspCode,sbATPHdr(A3)
        ST        sbATPHdr+atpRespNo(A3)        ; -1: the loop starts with an addition
        MOVE.W    D2,sbATPHdr+atpTransID(A3)
        BSR.W     ATPIntsOn
ATPIntsOn.nextRsp:
        ADDQ.B    #1,sbATPHdr+atpRespNo(A3)
        MOVE.B    sbATPHdr+atpRespNo(A3),D0
        SUB.B     numOfBuffs(A0),D0
        BGE.W     FreeATPSendBlock              ; no more responses: complete
        ADDQ.B    #1,D0                         ; is this the last response?
        BNE.S     ATPIntsOn.notLast
        MOVE.B    atpFlags(A0),D0               ; only the last packet gets the end-of-message bit of the caller
        OR.B      D0,sbATPHdr(A3)
ATPIntsOn.notLast:
        MOVE.W    (A1)+,D0                      ; bdsBuffSz
        MOVE.L    (A1)+,D2                      ; bdsBuffAdr
        ADDQ.W    #2,A1                         ; do not read bdsDataSz
        MOVE.L    (A1)+,sbATPHdr+atpUserData(A3) ; bdsUserData
        LSR.W     #1,D1                         ; does the requester want this response?
        BCC.S     ATPIntsOn.nextRsp             ; no
        TST.W     bdsDataSz-bdsEntrySz(A1)      ; does the client have this response?
        BEQ.S     ATPIntsOn.nextRsp             ; no
        SWAP      D1                            ; D1.W = the socket, for the send routine
        BSR.W     SendATPPacket
        SWAP      D1                            ; D1.W = the bitmap
        BRA.S     ATPIntsOn.nextRsp
ATPIntsOn.rts:
        RTS
ATPIntsOn.deliver:
        ADDA.W    D2,A2
        MOVE.L    avGetReqsII(A2),-(SP)
        SUBA.W    D2,A2
        MOVEA.L   (SP)+,A0
        BEQ.S     ATPIntsOn.rts                 ; no GetRequest waits: ignore the packet
        MOVE.L    A1,userData(A0)
        MOVE.B    -(A3),bitmap(A0)
        MOVE.W    D0,transID(A0)
        LEA       atpFlags(A0),A1
        MOVE.B    -(A3),(A1)+                   ; the control byte
        MOVE.L    D1,(A1)                       ; addrBlock
        LEA       avFilterII(A2),A3
        ADDA.W    D2,A3
        CMPM.W    (A1)+,(A3)+                   ; the network
        BEQ.S     ATPIntsOn.netOK
        TST.W     -2(A3)                        ; 0 = all networks
        BNE.S     ATPIntsOn.rts                 ; incorrect network
ATPIntsOn.netOK:
        MOVEQ     #2,D0                         ; 2 bytes: the node and the socket
ATPIntsOn.nextByte:
        CMPM.B    (A1)+,(A3)+
        BEQ.S     ATPIntsOn.byteOK
        TST.B     -1(A3)                        ; 0 = all
        BNE.S     ATPIntsOn.rts                 ; incorrect
ATPIntsOn.byteOK:
        SUBQ.W    #1,D0
        BNE.S     ATPIntsOn.nextByte
        SUB.W     D3,(A1)                       ; reqLength: the size of the request
        ADDA.W    D2,A2
        MOVE.L    (A0),avGetReqsII(A2)          ; remove the call from the queue
        SUBA.W    D2,A2
        BRA.W     CompleteReq                   ; D0 = 0, from the loop

;---------------------------------------------------------------------------------------------------
; ATPCheckDDP                                                                               $02C0E2
;
; Completes the reception of an ATP packet. It calculates the DDP checksum again if the packet has
; one, and gets the address of the sender. ATP calls it immediately after ReadRest.
;
; The checksum includes the DDP type byte. But the ATP header replaced this byte in the read header
; area. The routine thus adds the constant 3, the DDP type of ATP.
;
; If the packet is larger than the buffer, ReadRest does not keep the last bytes. The start of the
; data that this routine calculates is then incorrect. Thus the routine refuses a large packet with
; a checksum, but not one without a checksum.
;
; A request that comes when no GetRequest waits has a buffer of 0 bytes. If it has data and a
; checksum, this routine also refuses it. Then ATP does not send the responses of an exactly-once
; request again.
;
; In:    Z     the result of ReadRest. If Z is 0, the routine returns immediately
;        A2.L  the .MPP variables, with the LAP, DDP and ATP headers in the read header area
;        A3.L  the byte after the data
;        D0.W  0 (from ReadRest)
; Out:   Z     1 = no error
;        D0.W  0 if there is no error
;        D1.L  the source address: network (word), node, socket
;        A3.L  the byte after the ATP header
; Uses:  D0, D1, A0, A3. The routine also decrements lapType in the header
; Name:  ours
;---------------------------------------------------------------------------------------------------
ATPCheckDDP:
        BNE.S     ATPCheckDDP.rts               ; a receive error
        MOVEQ     #0,D1
        LEA       toRHA+lapSrcAdr(A2),A0
        MOVE.B    toRHA+lapHdSz+sddpSrcSkt(A2),D0 ; correct for a short header
        MOVE.B    (A0)+,D1
        SUBQ.B    #1,(A0)+                      ; lapType: 1 = the short DDP header
        BEQ.S     ATPCheckDDP.short             ; short: no checksum, and the sender is in our network
        MOVEM.L   D2-D4,-(SP)
        MOVE.W    (A0)+,D1                      ; the length and the hop count
        MOVE.W    (A0)+,D4                      ; the checksum of the sender
        BEQ.S     ATPCheckDDP.checked           ; 0 = none
        ; Add the DDP header from ddpDstNet to ddpSrcSkt.
        MOVEQ     #8,D2
        CLR.W     D3
        BSR.S     SumATPBytes
        ; Add the type byte, and then the 8 bytes of the ATP header.
        ADDQ.W    #atp,D3
        ROL.W     #1,D3
        MOVEQ     #atpHdSz,D2
        BSR.S     SumATPBytes
        ; Add the data.
        ANDI.W    #ddpLenMask,D1                ; remove the hop count
        SUBI.W    #ddphSzLong+atpHdSz,D1
        BEQ.S     ATPCheckDDP.sumDone           ; no data
        MOVEA.L   A3,A0                         ; the data ends at A3
        SUBA.W    D1,A0
        MOVE.W    D1,D2
        BSR.S     SumATPBytes
ATPCheckDDP.sumDone:
        TST.W     D3                            ; 0 means "no checksum". Thus the sender sends $FFFF for a sum of 0
        BNE.S     ATPCheckDDP.compare
        SUBQ.W    #1,D3
ATPCheckDDP.compare:
        CMP.W     D4,D3
ATPCheckDDP.checked:
        MOVEM.L   (SP)+,D2-D4                   ; MOVEM does not change Z
        BNE.S     ATPCheckDDP.rts               ; incorrect checksum
        MOVE.L    toRHA+lapHdSz+ddpSrcNet(A2),D1 ; the source network goes to the high word
        MOVE.B    toRHA+lapHdSz+ddpSrcNode(A2),D1
        MOVE.B    toRHA+lapHdSz+ddpSrcSkt(A2),D0
        LEA       toRHA+lapHdSz+ddphSzLong-1+atpHdSz(A2),A3
        BRA.S     ATPCheckDDP.address
ATPCheckDDP.short:
        LEA       toRHA+lapHdSz+ddphSzShort-1+atpHdSz(A2),A3
ATPCheckDDP.address:
        LSL.W     #8,D1                         ; network, node, socket
        MOVE.B    D0,D1
        CLR.W     D0
ATPCheckDDP.rts:
        RTS

;---------------------------------------------------------------------------------------------------
; SumATPBytes                                                                               $02C14A
;
; Adds bytes to a DDP checksum. After each addition, the routine rotates the sum left by one bit.
;
; In:    A0.L  the bytes
;        D0.W  the high byte is 0
;        D2.W  the number of bytes, not 0
;        D3.W  the sum
; Out:   D3.W  the new sum
;        A0.L  the byte after the last one
;        D2.W  0
; Uses:  D0, D2, D3, A0
; Doc:   Inside Macintosh, "The AppleTalk Manager", DoChksum
; Name:  ours
;---------------------------------------------------------------------------------------------------
SumATPBytes:
        MOVE.B    (A0)+,D0
        ADD.W     D0,D3
        ROL.W     #1,D3
        SUBQ.W    #1,D2
        BNE.S     SumATPBytes
        RTS

;---------------------------------------------------------------------------------------------------
; GetATPSendBlock                                                                           $02C156
;
; Finds a free send block. ATP has 6 of them, and each can send one packet through .MPP at a time.
; The field ioRefNum of the block is 0 when the block is free. The routine writes the reference
; number of .MPP into it. This marks the block, and the call to .MPP also uses it.
;
; In:    A2.L  the ATP variables
; Out:   D0.W  0, or noDataArea if all blocks are in use
;        Z     1 = no error
;        A3.L  the block
; Uses:  D0, A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
GetATPSendBlock:
        MOVEA.L   ABusDCE,A3                    ; the device control entry of .MPP
        MOVE.W    dCtlRefNum(A3),D0
        LEA       avSendBlksII(A2),A3
        MOVE.L    D1,-(SP)
        MOVEQ     #avBlkCountII,D1
        MOVE.W    SR,-(SP)
        MOVE.W    #sccLockout,SR                ; an interrupt handler also uses the blocks
GetATPSendBlock.next:
        TST.W     ioRefNum(A3)
        BEQ.S     GetATPSendBlock.found         ; free
        ADDA.W    #avSendBlkSize,A3
        SUBQ.W    #1,D1
        BNE.S     GetATPSendBlock.next
        MOVE.W    #noDataArea,D0
GetATPSendBlock.exit:
        MOVE.W    (SP)+,SR
        MOVE.L    (SP)+,D1
        TST.W     D0
        RTS
GetATPSendBlock.found:
        MOVE.W    D0,ioRefNum(A3)
        CLR.W     D0
        BRA.S     GetATPSendBlock.exit

;---------------------------------------------------------------------------------------------------
; FreeATPSendBlock                                                                          $02C18E
;
; Releases a send block.
;
; In:    A3.L  the block
; Out:   none
; Uses:  none
; Name:  ours
;---------------------------------------------------------------------------------------------------
FreeATPSendBlock:
        CLR.W     ioRefNum(A3)
        RTS
