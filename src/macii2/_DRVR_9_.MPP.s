; _DRVR_9_.MPP.s
; DRVR 9: the AppleTalk driver .MPP
; $02C194-$02D724
;
; This driver connects the Macintosh to a LocalTalk network through the printer port, channel B of
; the SCC chip. It has the lower protocols of AppleTalk. The transaction protocol is in
; _DRVR_10_.ATP.s, which sends and receives through this driver. The session protocol in
; _DRVR_40_.XPP.s uses .ATP. Programs call .MPP through the Device Manager (IOCORE.s), as driver
; -10.
;
; PROTOCOLS.
;
;     LAP    moves a frame from one node to a different node of the same cable
;     DDP    moves a datagram from a socket to a socket, also through a bridge
;     RTMP   RTMPListener, socket 1: gets the network number and the node of a bridge
;     NBP    finds the address of a name, and answers for the names of this node, at socket 2
;     Echo   EchoListener, socket 4: sends an echo request back to its sender
;
; CALLS. The driver does its work in Control calls. Read and Write calls have no function. Status
; has only code 400, which reads the counters of the link and clears them.
;
;     242          lookupReply: NBP sends this call to itself
;     243-245      writeLAP, detachPH, attachPH
;     246-248      writeDDP, closeSkt, openSkt
;     250-254      confirmName, lookupName, removeName, registerName, killNBP
;     256          setSelfSend: a node can send packets to itself
;     negative     goodBye: remove the names between the end of the system heap and BufPtr
;     1, 249, 255  KillIO, loadNBP and unloadNBP: no function
;
; OPEN AND CLOSE. MPPOpen gives an error if the port is in use, or if SPConfig gives it to a
; different driver. It then makes the variables, installs 3 interrupt handlers and a VBL task, and
; starts the chip. It sends lapENQ frames to find a node number that no other node has. After that,
; it opens .ATP and starts NBP. MPPClose closes .ATP and installs the initial handlers again.
;
; VARIABLES. ABusVars points to a block of $364 bytes, which is in A2 in most routines. ABusDCE has
; the DCE. From $5A on, the offsets are special to this version of the driver, and most of their
; names end with II. These are the most important fields:
;
;     0      sysLAPAddr, the number of this node
;     1      toRHA, the read header area: the headers of the packet that comes in
;     $19    sysABridge, the node of a bridge, or 0
;     $1A    sysNetNum, the number of this network, or 0 if it is not known
;     $1E    atpVars, the variables of .ATP
;     $24    Protocols, 8 LAP types, and at $2C Handlers, their protocol handlers
;     $4C    SocketNum, 14 static sockets, and at $5A SktLstnrII, their listeners
;     $96    BigSktListenII, the listeners of the 127 dynamic sockets, $80 to $FE
;     $2A8   NRVarsII, the variables of NBP
;     $2B0   NTQueueHdII, the list of the names of this node
;     $2BE   LAPWrtRtnII, where the code continues when a packet is out
;     $2D2   10 loop counts for the waits
;     $328   15 counters of the link
;
; INTERRUPTS. The SCC has level 4 on this machine. To hold its interrupts off, the driver sets the
; level to 6 (sccLockout). This also stops the interrupts of the VIAs and of the power switch. A
; packet that waited for the line starts again with level 3 (vSCCEnable). This level stops the VIAs,
; but not the SCC.
;
; THE WAITS. The protocol has short times, and the code measures them with loops. MPPOpen calculates
; the 10 counts from the times in LAPTimes. It uses TimeDBRA, the number of empty loops in one
; millisecond. For the 4 loops that read the chip, it uses TimeSCCDB. The start-up measures the 2
; numbers (SetUpTimeK). For 6 of the 10 times, MPPOpen first subtracts the time of the other
; instructions. These are the times in microseconds, before that subtraction:
;
;     VWait100II    100   one slot, the unit of the random wait before a packet
;     VSyncWaitII    10   between the first pulse and the lapRTS or lapENQ
;     VXmitOnII      70   the flags before a frame
;     VGetXXXII     400   the maximum wait for a lapCTS or a lapACK
;     VRTStoCTSII    30   before a lapCTS or a lapACK of this node
;     VDataTOII     500   the maximum wait for the data after that lapCTS
;     VRTimeoutII   100   the maximum wait for the next byte. 2 bytes of a header share 200
;     VSTimeoutII   200   the maximum wait until the chip accepts a byte
;     VAbortWaitII  102   the abort bits after a frame
;     VFrameWaitII   60   after a frame that came in without an error
;
; HOW A PACKET GOES OUT. The caller gives a write data structure (WDS), a list of buffers. The first
; buffer has space for the headers. WriteDDPPacket makes a short or a long DDP header there, and
; WriteLAPPacket gives the packet to SendLAPFrame. This routine waits a random number of slots and
; then 4 slots more. If the line stays free, it sends a lapRTS. It sends the data
; when a lapCTS comes back. A packet to all nodes gets no lapCTS. The processor writes each byte of
; the frame to the chip, with the interrupts off. If setSelfSend is on, a packet to this node goes
; directly to the protocol handler.
;
; THE RETURN OF A WRITE. If the line is busy, the write routines do not wait. They return to the
; caller of their caller, and the call stays active. LAPExtStsInt, the interrupt at the end of a
; frame, starts the packet again. If this interrupt does not come, VBLHnd does it. When the
; write ends, SendLAPFrame jumps to the address in LAPWrtRtnII. Thus the code after a BSR to a write
; routine can operate a long time after the call, in an interrupt.
;
; HOW A PACKET COMES IN. The first byte of a frame causes an interrupt, and LAPRxInt continues in
; ReceiveFrame. The code reads all other bytes in loops, before the interrupt ends.
;
;     1. ReceiveFrame reads the LAP header. It does the work for a control frame. After a lapRTS to
;        this node, it sends a lapCTS and waits for the data frame.
;     2. For a data frame, it finds the LAP type in Protocols and jumps to the protocol handler.
;     3. ShortDDPHandler or LongDDPHandler reads the DDP header. It finds the socket in one of the 2
;        tables, and jumps to the listener.
;     4. The listener reads the data to its buffer with ReadPacket, at 0(A4), and ReadRest, at
;        2(A4). ReadRest also examines the end of the frame.
;
; If there is no handler or no listener, the code reads the packet and discards it. SendWDSData and
; ReadRest also read the modem port during their loops. They give these bytes to the serial driver
; through PollProc.
;
; NAMES. NBPStart sends the lookup for confirmName and lookupName, and for registerName if
; verifyFlag is on. It gives the request one of 10 slots, with an ID and a VBL task. When the first
; packet is out, NBPStart removes the request from the queue of the driver, and the next request can
; start. NRVBLHnd sends the packet again after each interval, until the count of the request is 0.
; NBPReplySkt receives the answers and finds the request by the ID.
;
; The names of this node are a list of elements that the programs supply. The first registerName
; opens socket 2. When a different node looks for a name, NISListener only keeps the packet and
; starts the call lookupReply. NBPSendReply then examines the list and sends the answer.
;
; HOOKS. A patch can put a routine into AtalkHk1, for each Control call, and into AtalkHk2, for each
; frame that SendLAPFrame gets. The LAP Manager of later Systems uses AtalkHk2 to send the packets
; through a different network, for example EtherTalk.
;
; FAULTS. MPPControl, MPPStatus, MPPClose, MPPOpen, NBPRegister, AddNTElement, NBPDoLookup,
; NBPComplete, NBPNextReq, NBPReplySkt and NBPCmpStr have faults.

        DC.L      $C0001590,$000000C4
_DRVR_9_.MPP:
        DC.W      $5C00,$0000,$0000,$0000       ; drvrFlags: lock in memory, and accept goodBye, Status and Control calls
        DC.W      MPPOpen-_DRVR_9_.MPP
        DC.W      MPPPrime-_DRVR_9_.MPP         ; Read and Write: not used
        DC.W      MPPControl-_DRVR_9_.MPP
        DC.W      MPPStatus-_DRVR_9_.MPP
        DC.W      MPPClose-_DRVR_9_.MPP
        DC.B      4,'.MPP'
        ; The version of AppleTalk in this ROM: .MPP and .ATP have version 49 (see Technical Note NW
        ; 13, "AppleTalk Version Information"). MPPOpen writes the number of .MPP into the DCE, at
        ; dCtlQueue+1. Programs read it there. The SE has versions 48 and 46.
        ; The function of the last byte, 4, is not known. It is also 4 in versions 48, 52 and 53. In
        ; the versions 41 and 42, MPPOpen wrote this byte into the DCE. It was 3 there.
        DC.B      ' '                           ; a space after the name
        DC.B      $31,4                         ; version 49

;---------------------------------------------------------------------------------------------------
; MPPControl                                                                                $02C1B6
;
; The Control routine of .MPP, the AppleTalk driver for the printer port. It contains the link
; access protocol (LAP), the datagram delivery protocol (DDP) and the name binding protocol (NBP).
; Each call of these protocols is a Control call with its own csCode. The NBP code also comes here
; directly, to start the next call in the queue of the driver.
;
; The routine accepts codes 242 to 256. The table here has the first 8, and the others are in
; NBPControl. It ignores KillIO. A negative code is a goodBye call.
;
; In:    A0.L  the parameter block
;        A1.L  the device control entry
; Out:   the driver completes the call through IODone. But NBPComplete ends an NBP request that has
;        a slot, and a KillIO call only returns
; Uses:  D0-D3, A0-A3, and what the driver, the completion routines, the protocol handlers and the
;        hooks in AtalkHk1 and AtalkHk2 change
; Doc:   MPW ATalkEqu.a:123-174 (the codes and the fields)
; Name:  ours
;---------------------------------------------------------------------------------------------------
MPPControl:
        MOVE.L    AtalkHk1,D3                   ; a hook for a patch
        BLE.S     MPPControl.noHook             ; none: the value is 0 or negative
        MOVEA.L   D3,A2
        JSR       (A2)
MPPControl.noHook:
        MOVEA.L   ABusVars,A2                   ; A2 = the .MPP variables, in most of this module
        MOVE.L    A2,D0
        BNE.S     MPPControl.open
        MOVEQ     #controlErr,D0                ; the driver is not open
        BRA.W     MPPExit
MPPControl.open:
        MOVE.W    csCode(A0),D3
        BMI.S     MPPControl.goodBye            ; a goodBye call: the application heap goes away
        SUBQ.W    #killCode,D3
        BNE.S     MPPControl.known
        RTS                                     ; KillIO: do nothing. D0 has the address from ABusVars, and _KillIO gives its low word as the result
MPPControl.known:
        MOVEQ     #controlErr,D0
        SUBI.W    #lookupReply-1,D3
        BLT.W     MPPExit                       ; less than 242
        CMPI.W    #setSelfSend-lookupReply,D3
        BGT.W     MPPExit                       ; more than 256
        MOVE.B    socket(A0),D1                 ; also protType: the first parameter
        MOVEA.L   listener(A0),A1               ; also handler, wdsPointer and entityPtr: the second parameter
        CMPI.W    #loadNBP-lookupReply,D3
        BGT.S     MPPControl.nbp                ; the NBP code does this call
        LEA       MPPControl.calls(PC),A3
        ADDA.W    D3,A3
        ADDA.W    D3,A3
        MOVEA.W   (A3),A3
        PEA       _DRVR_9_.MPP(PC)              ; the table has offsets from the start of the driver
        ADDA.L    (SP)+,A3
MPPJump:
        JMP       (A3)
MPPControl.calls:
        DC.W      MPPLookupReply-_DRVR_9_.MPP   ; 242: NBP sends this call to itself
        DC.W      MPPWriteLAP-_DRVR_9_.MPP      ; 243: writeLAP
        DC.W      MPPDetachPH-_DRVR_9_.MPP      ; 244: detachPH
        DC.W      MPPAttachPH-_DRVR_9_.MPP      ; 245: attachPH
        DC.W      MPPWriteDDP-_DRVR_9_.MPP      ; 246: writeDDP
        DC.W      MPPCloseSkt-_DRVR_9_.MPP      ; 247: closeSkt
        DC.W      MPPOpenSkt-_DRVR_9_.MPP       ; 248: openSkt
        DC.W      MPPLoadNBP-_DRVR_9_.MPP       ; 249: loadNBP
MPPControl.goodBye:
        MOVE.L    LUQElPtrII(A2),D1             ; is there a names information socket?
        BEQ.S     MPPControl.exit               ; no: this node has no names
        MOVEA.L   LookupPtrII(A2),A3
        JSR       nrcPurge(A3)                  ; remove the names between the end of the system heap and BufPtr
MPPControl.exit:
        BRA.S     MPPDone                       ; D0 = ABusVars: a negative low word becomes the result
MPPControl.nbp:
        MOVEA.L   NRPtrII(A2),A3
        JMP       (A3)
MPPLookupReply:
        MOVE.L    LUQElPtrII(A2),D2
        BEQ.S     MPPDone                       ; the socket is not open: the call ends with controlErr
        MOVEA.L   LookupPtrII(A2),A3
        JMP       (A3)                          ; NBPReplyCode
MPPLoadNBP:
        MOVEQ     #0,D0                         ; NBP is always in memory, because it is in the ROM
MPPDone:
        BRA.W     MPPIODone

;---------------------------------------------------------------------------------------------------
; StartNBP                                                                                  $02C244
;
; Makes the NBP code active and calls it. MPPOpen uses it with D3 = 7, and NBPControl then allocates
; its variables.
;
; MPPOpenSkt is the Control call openSkt. It opens a DDP socket.
;
; In:    A2.L  the .MPP variables
;        D3.W  csCode minus 242
;        MPPOpenSkt: D1.B = the socket number, or 0 for a dynamic socket. A1.L = the listener
; Out:   D0.W  for code 249: 0, or the error of NBPInit: no memory, or no free socket
;        MPPOpenSkt: the socket number in the parameter block, if there is no error
; Uses:  D0-D3, A0, A1, A3, and what the driver, the completion routines, the protocol handlers and
;        the hooks in AtalkHk1 and AtalkHk2 change
; Name:  ours
;---------------------------------------------------------------------------------------------------
StartNBP:
        LEA       NBPControl(PC),A3
        MOVE.L    A3,NRPtrII(A2)
        JMP       (A3)
MPPOpenSkt:
        BSR.S     OpenDDPSocket
        MOVE.B    D1,socket(A0)
        BRA.S     MPPDone2

;---------------------------------------------------------------------------------------------------
; OpenDDPSocket                                                                             $02C256
;
; Opens a DDP socket: from now on, .MPP gives each datagram for the socket to a listener. Numbers 1
; to 127 are static sockets, and the caller selects the number. There is space for 14 of them. If
; the caller gives 0, the routine selects a dynamic socket from $80 to $FE.
;
; In:    D1.B  the socket number, or 0
;        A1.L  the listener
;        A2.L  the .MPP variables
; Out:   D0.W  0, or ddpSktErr: the number is above 127, the socket is open, or the table is full
;        D1.B  the socket number, if D0 is 0. If all 127 dynamic sockets are open, D1.L = A3
; Uses:  D0-D2. The condition codes do not show the result: they come from the MOVEQ at the start
; Name:  ours
;---------------------------------------------------------------------------------------------------
OpenDDPSocket:
        MOVEQ     #ddpSktErr,D0
        MOVE.W    SR,-(SP)
        MOVE.W    #sccLockout,SR                ; a packet can come in at all times
        TST.B     D1
        BEQ.S     OpenDDPSocket.dynamic         ; select a dynamic socket
        BMI.S     OpenDDPSocket.exit            ; the caller cannot select a dynamic socket number
        BSR.S     FindStaticSkt
        BEQ.S     OpenDDPSocket.exit            ; the socket is open
        MOVEQ     #mppSktCountII-1,D2           ; 14 static sockets
OpenDDPSocket.find:
        TST.B     SocketNum(A2,D2.W)
        DBEQ      D2,OpenDDPSocket.find
        BNE.S     OpenDDPSocket.exit            ; the table is full
        MOVE.B    D1,SocketNum(A2,D2.W)
        LSL.W     #2,D2
        MOVE.L    A1,SktLstnrII(A2,D2.W)
OpenDDPSocket.good:
        CLR.W     D0
OpenDDPSocket.exit:
        MOVE.W    (SP)+,SR
        RTS
        ; Find a free dynamic socket. The search goes down from $FE.
OpenDDPSocket.dynamic:
        MOVE.W    #126*4,D2
        MOVE.L    A3,D1                         ; D1 keeps A3
        LEA       VBLQElII(A2),A3
OpenDDPSocket.findDyn:
        TST.L     -(A3)
        BEQ.S     OpenDDPSocket.foundDyn
        SUBQ.W    #4,D2
        BPL.S     OpenDDPSocket.findDyn
        MOVEA.L   D1,A3
        BRA.S     OpenDDPSocket.exit            ; all 127 are open
OpenDDPSocket.foundDyn:
        MOVE.L    A1,(A3)                       ; open the socket
        MOVEA.L   D1,A3
        LSR.W     #2,D2
        ADDI.B    #FirstDAS,D2                  ; D1.B = the number of the socket
        MOVE.B    D2,D1
        BRA.S     OpenDDPSocket.good
MPPCloseSkt:
        ; This is the Control call closeSkt. D1.B = the socket number.
        MOVEQ     #ddpSktErr,D0
        TST.B     D1
        BEQ.S     MPPDone2                      ; there is no socket 0
        BMI.S     OpenDDPSocket.closeDyn        ; a dynamic socket
        BSR.S     FindStaticSkt
        BNE.S     MPPDone2                      ; not open
        CLR.B     SocketNum(A2,D2.W)
OpenDDPSocket.closed:
        CLR.W     D0
MPPDone2:
        BRA.S     MPPDone
OpenDDPSocket.closeDyn:
        BSR.S     FindDynamicSkt
        TST.W     D2
        BMI.S     MPPDone2                      ; not open
        ADDA.W    D2,A2
        CLR.L     BigSktListenII(A2)
        SUBA.W    D2,A2
        BRA.S     OpenDDPSocket.closed

;---------------------------------------------------------------------------------------------------
; FindStaticSkt                                                                             $02C2CC
;
; Finds an open static socket in the socket table.
;
; In:    D1.B  the socket number
;        A2.L  the .MPP variables
; Out:   Z     1 = found
;        D2.W  the index in SocketNum and SktLstnrII, or -1
; Uses:  D2
; Name:  ours
;---------------------------------------------------------------------------------------------------
FindStaticSkt:
        MOVEQ     #mppSktCountII-1,D2           ; 14 static sockets
FindStaticSkt.next:
        CMP.B     SocketNum(A2,D2.W),D1
        DBEQ      D2,FindStaticSkt.next
        RTS

;---------------------------------------------------------------------------------------------------
; FindDynamicSkt                                                                            $02C2D8
;
; Finds an open dynamic socket.
;
; The routine does not make sure that the number is $80 or more. For a static socket it examines a
; long before the table, and sometimes before the .MPP variables. The offset that it returns is then
; negative, the same as for a socket that is not open. Thus the result is correct.
;
; In:    D1.B  the socket number
;        A2.L  the .MPP variables
; Out:   D2.W  the offset of the listener in BigSktListenII, or a negative value if the socket is
;              not open
; Uses:  D2
; Name:  ours
;---------------------------------------------------------------------------------------------------
FindDynamicSkt:
        MOVEQ     #0,D2
        MOVE.B    D1,D2
        CMPI.W    #MaxBigSkt,D2
        BHI.S     FindDynamicSkt.notOpen
        SUBI.W    #FirstDAS,D2
        LSL.W     #2,D2
        ADDA.W    D2,A2
        TST.L     BigSktListenII(A2)
        SUBA.W    D2,A2
        BNE.S     FindDynamicSkt.exit
FindDynamicSkt.notOpen:
        MOVEQ     #-1,D2
FindDynamicSkt.exit:
        RTS
MPPWriteDDP:
        ; This is the Control call writeDDP. D1.B = the source socket, A1 = the write data structure
        ; (WDS). The code goes through JDDPWriteII, thus a patch can replace the write routine here
        ; too. The SE calls it directly.
        MOVE.B    checkSumFlag(A0),D3
        MOVEA.L   JDDPWriteII(A2),A3
        JSR       (A3)                          ; DDPWrite. The code after this JSR operates when the packet is out. See SendLAPFrame
        BRA.S     MPPDone2

;---------------------------------------------------------------------------------------------------
; DDPWrite                                                                                  $02C302
;
; The first of two branches with a constant distance. NBP calls WriteDDPPacket through the address
; in JDDPWriteII, and OpenDDPSocket through this address plus 2.
;
; In:    the same as WriteDDPPacket
; Out:   the same as WriteDDPPacket
; Uses:  D0-D3, A0, A1, A3, and what the protocol handlers, the completion routine of the serial
;        driver and the hook in AtalkHk2 change
; Name:  Apple, vardefs2.a:114. Only the name is in the 1994 source
;---------------------------------------------------------------------------------------------------
DDPWrite:
        BRA.S     WriteDDPPacket

;---------------------------------------------------------------------------------------------------
; DDPOpenVector                                                                             $02C304
;
; The second branch: OpenDDPSocket.
;
; In:    the same as OpenDDPSocket
; Out:   the same as OpenDDPSocket
; Uses:  D0-D2
; Name:  ours
;---------------------------------------------------------------------------------------------------
DDPOpenVector:
        BRA.W     OpenDDPSocket
WriteDDPPacket:
        MOVEQ     #ddpSktErr,D0
        TST.B     D1
        BEQ.S     DDPReturn                     ; there is no socket 0
        BSR.S     FindDynamicSkt
        TST.W     D2
        BPL.S     DDPOpenVector.open            ; an open dynamic socket
        BSR.S     FindStaticSkt
        BNE.S     DDPReturn                     ; not open: error
DDPOpenVector.open:
        MOVE.L    A1,-(SP)                      ; A1 = the WDS again at DDPWriteLAP
        ADDQ.W    #2,A1                         ; wdsPointer: the address of the first buffer
        MOVEA.L   (A1)+,A3
        ADDQ.W    #lapHdSz+ddpDstNet,A3
        MOVE.B    D1,ddpSrcSkt-ddpDstNet(A3)
        MOVE.W    (A3),D0                       ; the destination network
        BEQ.S     DDPWriteShort                 ; 0 = our network
        CMP.W     sysNetNum(A2),D0
        BEQ.S     DDPWriteShort
        ; A different network. Complete the long header: our network, our node, and the checksum.
        MOVE.W    sysNetNum(A2),ddpSrcNet-ddpDstNet(A3)
        MOVE.B    (A2),ddpSrcNode-ddpDstNet(A3) ; sysLAPAddr
        MOVE.B    ddpDstNode-ddpDstNet(A3),D1
        MOVEA.L   A3,A0
        CLR.W     -(A3)                         ; ddpChecksum: 0 = none
        TST.B     D3
        BEQ.S     DDPOpenVector.noSum           ; the caller does not want a checksum
        MOVEQ     #ddphSzLong-ddpDstNet,D0
        CLR.W     D3
        CLR.W     D2
        BSR.S     DDPChecksum                   ; first the header, after the checksum field
DDPOpenVector.nextBuf:
        MOVE.W    (A1)+,D0                      ; the length of the next buffer
        BEQ.S     DDPOpenVector.sumDone
        MOVEA.L   (A1)+,A0
        BSR.S     DDPChecksum
        BRA.S     DDPOpenVector.nextBuf
DDPOpenVector.sumDone:
        MOVE.W    D3,(A3)                       ; keep the checksum in the header
        BNE.S     DDPOpenVector.noSum
        SUBQ.W    #1,(A3)                       ; 0 means "no checksum": use $FFFF
DDPOpenVector.noSum:
        MOVEQ     #longDDP,D3
        MOVEQ     #lapHdSz+ddphSzLong,D0
        MOVE.B    sysABridge(A2),D2
        BNE.S     DDPWriteLAP                   ; send it to the bridge
        ; We know no bridge. If we also do not know our network number, the destination can be in
        ; our network. Then send the packet directly to the node.
        MOVE.B    D1,D2
        TST.W     sysNetNum(A2)
        BEQ.S     DDPWriteLAP
        MOVEQ     #noBridgeErr,D0
        ADDQ.W    #4,SP                         ; remove A1 from the stack
        RTS

;---------------------------------------------------------------------------------------------------
; DDPChecksum                                                                               $02C374
;
; Adds bytes to a DDP checksum. After each addition, the routine rotates the sum left by one bit.
;
; The rest of the block is the end of WriteDDPPacket. DDPWriteShort makes the short header, and
; DDPWriteLAP completes the LAP header.
;
; In:    A0.L  the bytes
;        D0.W  the number of bytes, not 0
;        D2.W  the high byte is 0
;        D3.W  the sum
; Out:   D3.W  the new sum
;        A0.L  the byte after the last one
;        D0.W  0
; Uses:  D0, D2, D3, A0
; Doc:   Inside Macintosh, "The AppleTalk Manager", DoChksum
; Name:  ours
;---------------------------------------------------------------------------------------------------
DDPChecksum:
        MOVE.B    (A0)+,D2
        ADD.W     D2,D3
        ROL.W     #1,D3
        SUBQ.W    #1,D0
        BNE.S     DDPChecksum
DDPReturn:
        RTS
DDPWriteShort:
        ; Our network. Make a short header of the same fields, at the start of the same block. A3 =
        ; ddpDstNet, and A0 = ddpType.
        MOVEA.L   A3,A0
        ADDQ.W    #8,A0
        MOVE.B    (A0),(A3)                     ; sddpType goes to the byte of ddpDstNet
        MOVE.W    -(A0),-(A3)                   ; ddpDstSkt and ddpSrcSkt go to the 2 bytes before it
        SUBQ.W    #2,A0
        MOVE.B    (A0),D2                       ; ddpDstNode: the destination of the LAP frame
        MOVEQ     #shortDDP,D3
        MOVEQ     #lapHdSz+ddphSzShort,D0
DDPWriteLAP:
        MOVEA.L   (SP)+,A1                      ; A1 = the WDS
        MOVE.W    D0,(A1)                       ; the length of the header
        CLR.W     D1
        ; Add the lengths of all buffers.
        MOVEA.L   A1,A0
DDPChecksum.nextLen:
        TST.W     (A0)
        BEQ.S     DDPChecksum.total             ; the end of the WDS
        BMI.S     DDPChecksum.tooLong           ; a negative length: error
        ADD.W     (A0),D1
        ADDQ.W    #wdsEntrySz,A0
        BRA.S     DDPChecksum.nextLen
DDPChecksum.total:
        MOVE.W    D1,-(A3)                      ; ddpLength
        SUBQ.W    #lapHdSz,(A3)                 ; it does not include the LAP header
        SUB.W     D0,D1                         ; D1 = the size of the data
        CMPI.W    #ddpMaxData,D1
        BHI.S     DDPChecksum.tooLong
        MOVE.B    D3,-(A3)                      ; lapType
        SUBQ.W    #2,A3                         ; WriteLAPPacket writes lapSrcAdr
        MOVE.B    D2,(A3)                       ; lapDstAdr
        BRA.W     WriteLAPPacket                ; A1 = the WDS, D2.B = the node
DDPChecksum.tooLong:
        MOVEQ     #ddpLenErr,D0
        BRA.S     DDPReturn

;---------------------------------------------------------------------------------------------------
; LongDDPHandler                                                                            $02C3BE
;
; The LAP protocol handler for DDP packets with a long header. It discards a packet for a different
; network. The bridge delivers such packets.
;
; If this node knows its network number, the routine also discards a long header with the network 0.
; Network 0 is the local network (Inside AppleTalk, second edition, chapter 4). The addendum for
; phase 2 tells a node on LocalTalk to accept such a packet. This driver does not send one:
; WriteDDPPacket makes a short header for network 0.
;
; In:    A0, A1  the SCC read and write addresses
;        A2.L  the .MPP variables, with the LAP header and the length in the read header area
;        A3.L  the next free byte of the read header area
;        A4.L  ReadPacket. ReadRest is at 2(A4)
;        D1.W  the number of bytes that are not read
; Out:   to the socket listener, the same as ShortDDPHandler
; Uses:  D0-D3, A0-A5, and what the socket listener and the completion routine of the serial driver
;        change
; Name:  ours
;---------------------------------------------------------------------------------------------------
LongDDPHandler:
        MOVEQ     #ddphSzLong-2,D3              ; LAP already read the length
        MOVE.W    sysNetNum(A2),D2
        JSR       (A4)
        BNE.S     DDPReturn                     ; a receive error
        CMP.W     toRHA+lapHdSz+ddpDstNet(A2),D2
        BEQ.S     DeliverDatagram
        BRA.S     DDPDiscard

;---------------------------------------------------------------------------------------------------
; ShortDDPHandler                                                                           $02C3D0
;
; The LAP protocol handler for DDP packets with a short header. It reads the remaining part of the
; header, finds the listener of the destination socket, and jumps to it. If the socket is not open,
; the routine discards the packet.
;
; In:    the same as LongDDPHandler
; Out:   to the socket listener: D0.B = the destination socket, D1.W = the number of bytes that are
;        not read, A3.L = the byte after the DDP header, and A0, A1, A2, A4 as ReadPacket left them
; Uses:  D0-D3, A0-A5, and what the socket listener and the completion routine of the serial driver
;        change
; Doc:   Inside Macintosh: Networking, "Using Registers and Packet Headers"
; Name:  ours
;---------------------------------------------------------------------------------------------------
ShortDDPHandler:
        MOVEQ     #ddphSzShort-2,D3
        JSR       (A4)
        BNE.S     DDPReturn                     ; a receive error
DeliverDatagram:
        MOVEQ     #mppSktCountII-1,D2           ; 14 static sockets
        MOVE.B    ddpDstSkt-ddphSzLong(A3),D0
        BEQ.S     ShortDDPHandler.socket0       ; socket 0
        BPL.S     ShortDDPHandler.static        ; a static socket
        CMPI.B    #MaxBigSkt,D0
        BHI.S     DDPDiscard                    ; there is no socket $FF
        MOVEQ     #0,D2
        MOVE.B    D0,D2
        SUBI.W    #FirstDAS,D2
        LSL.W     #2,D2
        LEA       BigSktListenII(A2),A5
        MOVE.L    0(A5,D2.W),D2
        BEQ.S     DDPDiscard                    ; not open
        MOVEA.L   D2,A5
        JMP       (A5)
ShortDDPHandler.static:
        CMP.B     SocketNum(A2,D2.W),D0
        DBEQ      D2,ShortDDPHandler.static
        BNE.S     DDPDiscard                    ; not open
        LSL.W     #2,D2
        MOVEA.L   SktLstnrII(A2,D2.W),A5
        JMP       (A5)
ShortDDPHandler.socket0:
        ADDQ.L    #1,BadDDPII(A2)
DDPDiscard:
        JMP       rhReadRest(A4)                ; ReadRest. D3 = 0 after ReadPacket, thus it discards all the data

;---------------------------------------------------------------------------------------------------
; RTMPListener                                                                              $02C418
;
; The listener of socket 1, for the Routing Table Maintenance Protocol (RTMP). Each bridge sends its
; tables to all nodes from time to time. A node that is not a bridge uses only the first 4 bytes:
; the number of the network and the node of the bridge. The routine keeps them in sysNetNum and
; sysABridge.
;
; In:    A0, A1, A2, A3, A4, D1  the same as for each socket listener (see ShortDDPHandler)
; Out:   none
; Uses:  D0-D3, A0, A1, A3-A5, and what the completion routine of the serial driver changes, but not
;        A2 and A6
; Doc:   MPW ATalkEqu.a:61-71
; Name:  ours
;---------------------------------------------------------------------------------------------------
RTMPListener:
        SUBQ.B    #rtmp,-(A3)                   ; the DDP type. A3 moves back to it, to an even address
        BNE.S     DDPDiscard                    ; a different type: discard the packet
        MOVEQ     #rtmpID+1,D3
        JSR       rhReadRest(A4)                ; ReadRest, over the type byte
        BNE.S     RTMPListener.rts              ; a receive error
        MOVE.B    -(A3),D2                      ; the node of the bridge
        SUBQ.B    #8,-(A3)                      ; rtmpIDLen: a LAP node number has 8 bits
        BNE.S     RTMPListener.rts              ; a different length: ignore it
        MOVE.B    D2,sysABridge(A2)
        ST        BridgeTimeII(A2)              ; the bridge is active: 255 passes of VBLHnd
        MOVE.W    -(A3),sysNetNum(A2)           ; from rtmpNet
RTMPListener.rts:
        RTS

;---------------------------------------------------------------------------------------------------
; EchoListener                                                                              $02C438
;
; The listener of socket 4, for the AppleTalk Echo Protocol. It sends each echo request back to its
; sender. There is only one buffer, thus the routine discards a request that comes while the last
; reply goes out.
;
; The reply is an asynchronous writeDDP call. MPPOpen prepared its parameter block and its WDS.
;
; In:    A0, A1, A2, A3, A4, D1  the same as for each socket listener (see ShortDDPHandler)
; Out:   none
; Uses:  D0-D3, A0, A1, A3-A5, and what the completion routine of the serial driver changes, but not
;        A2 and A6
; Name:  ours
;---------------------------------------------------------------------------------------------------
EchoListener:
        CMPI.B    #echoType,-(A3)               ; the DDP type
        BNE.S     EchoListener.discard          ; a different type: discard the packet
        MOVE.L    A3,D2                         ; D2 = the address of ddpType in the header
        MOVEA.L   EPBufPtrII(A2),A3
        TST.W     ioResult(A3)
        BGT.S     EchoListener.discard          ; greater than 0: the last reply is not complete
        MOVE.W    #ddpMaxData,D3
        LEA       ebData(A3),A3
        JSR       rhReadRest(A4)
        BEQ.S     EchoListener.gotData
        RTS                                     ; a receive error
EchoListener.discard:
        CLR.W     D3
        JMP       rhReadRest(A4)
EchoListener.gotData:
        MOVE.W    #ddpMaxData,D0
        SUB.W     D3,D0                         ; D0 = the size of the data
        BEQ.S     EchoListener.rts              ; none
        MOVEA.L   EPBufPtrII(A2),A0
        CMPI.B    #EPReq,ebData(A0)             ; the first byte is the function
        BNE.S     EchoListener.rts              ; not a request: ignore it
        ; The sender becomes the destination. First use the LAP header, which is correct for a short
        ; DDP header.
        MOVE.W    D0,ebWDS+wdsEntrySz(A0)
        MOVEA.L   D2,A3
        MOVE.B    -(A3),ebHeader+lapHdSz+ddpDstSkt(A0) ; from the source socket
        MOVE.B    toRHA+lapSrcAdr(A2),D0
        MOVEQ     #0,D1                         ; network 0: our network
        SUBQ.B    #1,toRHA+lapType(A2)          ; shortDDP = 1
        BEQ.S     EchoListener.send             ; a short header: no checksum
        MOVEA.L   A0,A1
        LEA       toRHA+lapHdSz+ddpChecksum(A2),A0
        MOVE.W    (A0)+,D1
        SNE       checkSumFlag(A1)              ; the reply has a checksum if the request has one
        BEQ.S     EchoListener.longAddr         ; no checksum
        ; Calculate the checksum of the header after the checksum field, and then of the data.
        MOVEQ     #ddphSzLong-ddpDstNet,D0
        CLR.W     D3
        CLR.W     D2
        BSR.W     DDPChecksum
        LEA       ebData(A1),A0
        MOVE.W    ebWDS+wdsEntrySz(A1),D0
        BSR.W     DDPChecksum
        TST.W     D3
        BNE.S     EchoListener.compare          ; the sender writes $FFFF for a sum of 0
        SUBQ.W    #1,D3
EchoListener.compare:
        CMP.W     D3,D1
        BNE.S     EchoListener.rts              ; incorrect: ignore the packet
EchoListener.longAddr:
        MOVEA.L   A1,A0
        MOVE.B    ddpSrcNode-ddpSrcSkt(A3),D0
        MOVE.W    ddpSrcNet-ddpSrcSkt(A3),D1
EchoListener.send:
        MOVE.B    D0,ebHeader+lapHdSz+ddpDstNode(A0)
        MOVE.W    D1,ebHeader+lapHdSz+ddpDstNet(A0)
        ADDQ.B    #1,ebData(A0)                 ; the function: a request, 1, becomes a reply, 2
        _Control  +$400                         ; asynchronous: writeDDP
EchoListener.rts:
        RTS
MPPAttachPH:
        ; This is the Control call attachPH. D1.B = the LAP type, A1 = the protocol handler.
        MOVEQ     #lapProtErr,D0
        TST.B     D1
        BLE.S     MPPDone3                      ; only types 1 to 127 are for data
        BSR.S     FindLAPType
        BEQ.S     MPPDone3                      ; the type has a handler
        MOVEQ     #PHs-1,D2
EchoListener.findFree:
        LEA       Protocols(A2,D2.W),A3
        TST.B     (A3)                          ; negative = free
        DBMI      D2,EchoListener.findFree
        BPL.S     MPPDone3                      ; all 8 entries are in use
        LSL.W     #2,D2
        MOVE.L    A1,Handlers(A2,D2.W)          ; first the handler, then the type: an interrupt can come between them
        MOVE.B    D1,(A3)
MPPGood:
        CLR.W     D0
MPPDone3:
        BRA.S     MPPIODone

;---------------------------------------------------------------------------------------------------
; FindLAPType                                                                               $02C4F6
;
; Finds the entry of a LAP type in the table of the protocol handlers.
;
; MPPDetachPH, in this block, is the Control call detachPH. MPPWriteLAP is the Control call
; writeLAP.
;
; In:    D1.B  the LAP type
;        A2.L  the .MPP variables
; Out:   Z     1 = found
;        D2.W  the index, or -1
; Uses:  D2
; Name:  ours
;---------------------------------------------------------------------------------------------------
FindLAPType:
        MOVEQ     #PHs-1,D2
FindLAPType.next:
        CMP.B     Protocols(A2,D2.W),D1
        DBEQ      D2,FindLAPType.next
        RTS
MPPDetachPH:
        ; D1.B = the LAP type.
        MOVEQ     #lapProtErr,D0
        MOVEQ     #PHs-1,D2
FindLAPType.find:
        CMP.B     Protocols(A2,D2.W),D1
        DBEQ      D2,FindLAPType.find
        BNE.S     MPPDone3                      ; no handler has this type
        ST        Protocols(A2,D2.W)            ; free
        BRA.S     MPPGood
MPPWriteLAP:
        ; A1 = the write data structure (WDS).
        MOVEA.L   wdsEntryPtr(A1),A0            ; the first buffer of the WDS starts with the LAP header
        MOVEQ     #lapProtErr,D0
        TST.B     lapType(A0)
        BLE.S     MPPDone3                      ; 0 and the types from $80 are not for data
        MOVE.B    (A0),D2                       ; lapDstAdr
        BSR.S     WriteLAPPacket                ; the code after this BSR operates when the packet is out. See SendLAPFrame
        BRA.S     MPPIODone

;---------------------------------------------------------------------------------------------------
; MPPStatus                                                                                 $02C528
;
; The Status routine of .MPP. It accepts only code 400. This code copies 15 counters of the link to
; the buffer of the caller, and sets them to 0. The counters start at IntCountII.
;
; In:    A0.L  the parameter block. The long at csParam is the address of the buffer, 60 bytes
; Out:   the driver completes the call through IODone, with statusErr, or with -1 for code 400
; Uses:  D0, D1, A0-A2, and what the driver and the completion routine change
; Name:  ours
;---------------------------------------------------------------------------------------------------
MPPStatus:
        MOVEQ     #statusErr,D0
        CMPI.W    #400,csCode(A0)
        BNE.S     MPPIODone
        MOVEA.L   csParam(A0),A1
        MOVEA.L   ABusVars,A2
        MOVE.W    SR,-(SP)
        MOVE.W    #sccLockout,SR                ; the interrupt handlers also change the counters
        ADDA.W    #$328,A2
        MOVEQ     #15-1,D0
        MOVEQ     #0,D1
MPPStatus.next:
        MOVE.L    (A2),(A1)+
        MOVE.L    D1,(A2)+
        DBF       D0,MPPStatus.next             ; D0.W = -1 after the loop, and IODone gets it as the result
        MOVE.W    (SP)+,SR
MPPIODone:
        MOVEA.L   ABusDCE,A1
MPPExit:
        MOVE.L    JIODone,-(SP)                 ; jump to IODone through the stack. A0 does not change
        RTS

;---------------------------------------------------------------------------------------------------
; MPPPrime                                                                                  $02C55C
;
; The Prime routine of .MPP. The driver does not use Read and Write calls. The routine only tells
; the Device Manager that the driver is not active.
;
; In:    A1.L  the device control entry
; Out:   none
; Uses:  none
; Name:  ours
;---------------------------------------------------------------------------------------------------
MPPPrime:
        BCLR      #drvrActive,dCtlFlags+1(A1)
        RTS

;---------------------------------------------------------------------------------------------------
; WriteLAPPacket                                                                            $02C564
;
; Sends a data packet to a node. It sets the WDS, and continues in SendLAPFrame.
;
; In:    D2.B  the destination node, or $FF for all nodes
;        A1.L  the WDS. The first buffer starts with the LAP header: destination, source (the
;              routine writes it), type
;        A2.L  the .MPP variables
; Out:   the same as SendLAPFrame
; Uses:  D0-D3, A0, A1, A3, and what the protocol handlers, the completion routine of the serial
;        driver and the hook in AtalkHk2 change
; Name:  ours
;---------------------------------------------------------------------------------------------------
WriteLAPPacket:
        CLR.B     fSendENQII(A2)                ; a data packet, not a lapENQ
        MOVE.L    A1,WDSPtrII(A2)

;---------------------------------------------------------------------------------------------------
; SendLAPFrame                                                                              $02C56C
;
; Sends a packet with the LocalTalk Link Access Protocol (LLAP), or sends a lapENQ frame to find out
; if a node number is in use. This routine is the start of the transmitter. The other parts are
; LAPBackoff, LAPResume, LAPRetry, LAPBroadcast, LAPSendData, LAPCollision and LAPDefer. They are in
; the blocks that follow.
;
; These are the steps:
;  1  If this node is the destination and the client permits it, give the packet to a local handler.
;  2  Adjust the backoffII mask to the number of collisions and waits in the last 8 packets.
;  3  If the line is free, wait a random number of slots, and then 400 microseconds more.
;  4  Send a lapRTS. If a lapCTS comes back, send the data. A packet to all nodes gets no lapCTS.
;  5  If no lapCTS comes, there was a collision. Make the mask larger and try again. There are 32
;  tries at most.
;
; The routine keeps its return address in LAPWrtRtnII, because it can end at 2 different times. If
; the line is busy, it returns directly to the caller of its caller, usually the Device Manager, and
; the call stays active. An interrupt starts the transmitter again when the line is free. When the
; packet is out, the routine jumps to LAPWrtRtnII. Thus the code after the BSR of the caller
; operates at a different time, and can operate at interrupt level.
;
; Inside AppleTalk puts the 400 microseconds before the random time. This ROM puts them after it.
;
; In:    A2.L  the .MPP variables, with fSendENQII and WDSPtrII
;        D2.B  the destination node
;        A1.L  the WDS, if it is not a lapENQ
; Out:   D0.W  0, or excessCollsns: the line was busy too many times, or there were too many
;              collisions. For a lapENQ, 0 shows that a different node has the number
; Uses:  D0-D3, A0, A1, A3, and what the protocol handlers, the completion routine of the serial
;        driver and the hook in AtalkHk2 change
; Doc:   Inside AppleTalk, second edition, appendix B, "TransmitLinkMgmt function"
; Name:  ours
;---------------------------------------------------------------------------------------------------
SendLAPFrame:
        MOVE.L    (SP)+,LAPWrtRtnII(A2)
        ; The LAP Manager reads LAPWrtRtnII into A0 and the return address of the JSR into D1. Then
        ; it calls the 'atlk' code of a different link, for example EtherTalk. That code can send
        ; the packet and jump to the address in A0. Then it does not come back here. If .MPP must
        ; send the packet, the code jumps to the address in D1. It keeps D2, D4-D7, A1, A2 and A4-A6
        ; (EtherTalk Preliminary Note of 1987, "LAP Manager Functions"; AppleTalk 53.0 of 1989).
        MOVE.L    AtalkHk2,D3                   ; a hook. In a System after this ROM, the LAP Manager is at this address (OS/NetBoot/ATIncludes/LMEquates.a:84)
        BLE.S     SendLAPFrame.noHook           ; none: the value is 0 or negative
        MOVEA.L   D3,A3
        JSR       (A3)
SendLAPFrame.noHook:
        TST.B     SelfSendII(A2)
        BEQ.W     LAPBackoff                    ; this node does not send to itself
        TST.B     fSendENQII(A2)                ; a lapENQ always goes to the line: the BNE at .notUs uses the same result
        BNE.S     SendLAPFrame.notUs
        CMP.B     (A2),D2                       ; sysLAPAddr: is it for this node?
        BEQ.S     SendLAPFrame.local
        CMPI.B    #lapAllNodes,D2
SendLAPFrame.notUs:
        BNE.W     LAPBackoff                    ; only for a different node
        ; Give the packet to this node. The protocol handler gets the same registers as for a packet
        ; from the line. But A4 points to a different pair of routines, which read from the WDS. A0
        ; and A1 are their position, in place of the SCC addresses.
SendLAPFrame.local:
        MOVEM.L   D2/A1-A2/A4-A5,-(SP)
        MOVE.W    SR,-(SP)
        LEA       toRHA(A2),A3
        MOVEQ     #lapHdSz+2,D3                 ; the LAP header and the length
        SUBA.L    A0,A0                         ; A0 = the offset in the buffer, A1 = the WDS entry
        MOVE.W    #sccLockout,SR                ; the handler runs with the SCC interrupts off
        BSR.S     CopyFromWDS
        MOVE.B    (A2),toRHA+lapSrcAdr(A2)      ; from sysLAPAddr
        MOVEQ     #PHs-1,D2
        MOVE.B    toRHA+lapType(A2),D0
        MOVE.W    toRHA+lapHdSz+ddpLength(A2),D1
        ANDI.W    #ddpLenMask,D1
        SUBQ.W    #2,D1                         ; D1 = the number of bytes after the length field
SendLAPFrame.find:
        CMP.B     Protocols(A2,D2.W),D0
        DBEQ      D2,SendLAPFrame.find
        BNE.S     SendLAPFrame.delivered        ; no handler: the packet goes away without an error
        LSL.W     #2,D2
        MOVEA.L   Handlers(A2,D2.W),A5
        LEA       SelfReadPacket(PC),A4
        JSR       (A5)                          ; the protocol handler
SendLAPFrame.delivered:
        MOVE.W    (SP)+,SR
        MOVEM.L   (SP)+,D2/A1-A2/A4-A5
        CMPI.B    #lapAllNodes,D2
        BEQ.S     LAPBackoff                    ; all nodes: also send it on the line
        MOVEA.L   LAPWrtRtnII(A2),A0
        MOVEQ     #0,D0
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SelfReadPacket                                                                            $02C5E6
;
; ReadPacket for a packet that this node sends to itself. A protocol handler calls it through A4,
; and SelfReadRest through A4 + 2. The branch makes the 2-byte distance.
;
; In:    A0, A1, A3, D1.W as SelfReadRest. D3.W = the number of bytes to read
; Out:   D0.W  0 with Z = 1, or lengthErr if the packet has fewer bytes
;        D1.W  the number of bytes that are not read
;        A3.L  the byte after the data. A0 and A1 move forward
; Uses:  D0, D1, D3, A0, A1, A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
SelfReadPacket:
        BRA.S     SelfReadPacket2

;---------------------------------------------------------------------------------------------------
; SelfReadRest                                                                              $02C5E8
;
; ReadRest for a packet that this node sends to itself.
;
; In:    A0.L  the offset in the buffer
;        A1.L  the WDS entry
;        A3.L  where the data goes
;        D1.W  the number of bytes that are not read
;        D3.W  the size of the space at A3, or 0 to discard the data
; Out:   D0.L  0, with Z = 1: there is no receive error
;        D3.W  the size of the space minus the size of the data. It is negative if the packet was
;              too large
;        A3.L  the byte after the data
; Uses:  D0, D1, D3, A0, A1, A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
SelfReadRest:
        TST.W     D3                            ; discard all
        BEQ.S     SelfReadRest.copied
        SUB.W     D3,D1                         ; D1 becomes negative if the space is too large. The WDS then ends before the space does
        BSR.S     CopyFromWDS
SelfReadRest.copied:
        MOVE.W    D1,D3
        NEG.W     D3
        MOVEQ     #0,D0
        RTS
SelfReadPacket2:
        SUB.W     D3,D1
        BSR.S     CopyFromWDS
        BEQ.S     SelfReadRest.exit             ; all bytes are there
        MOVEQ     #lengthErr,D0
SelfReadRest.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; CopyFromWDS                                                                               $02C602
;
; Copies the next bytes of the packet from the buffers of the WDS. It keeps its position in A0 and
; A1, thus the next call continues there.
;
; LAPBackoff, the second step of SendLAPFrame, is also in this block.
;
; In:    A0.L  the offset in the buffer
;        A1.L  the WDS entry
;        A3.L  the destination
;        D3.W  the number of bytes, not 0
; Out:   D0.W  the number of bytes that the WDS did not have. The Z flag agrees with it
;        D3.W  the same
;        A0, A1, A3  moved forward
; Uses:  D0, D3, A0, A1, A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
CopyFromWDS:
        MOVEQ     #0,D0
        MOVE.W    (A1),D0                       ; the length of this buffer
        SUB.W     A0,D0                         ; D0 = the remaining part of it
        BNE.S     CopyFromWDS.more
        ADDQ.W    #wdsEntrySz,A1                ; the next buffer
        SUBA.L    A0,A0
        MOVE.W    (A1),D0
        BEQ.S     CopyFromWDS.done              ; the end of the WDS
CopyFromWDS.more:
        CMP.W     D0,D3
        BCC.S     CopyFromWDS.copy
        MOVE.W    D3,D0                         ; this buffer has more than the caller wants
CopyFromWDS.copy:
        MOVEM.L   D0/A0-A1,-(SP)
        ADDA.L    wdsEntryPtr(A1),A0            ; the address of the buffer
        MOVEA.L   A3,A1
        _BlockMove
        MOVEM.L   (SP)+,D0/A0-A1
        ADDA.W    D0,A0
        ADDA.W    D0,A3
        SUB.W     D0,D3
        BNE.S     CopyFromWDS
CopyFromWDS.done:
        MOVE.W    D3,D0
        RTS
LAPBackoff:
        MOVE.B    D2,DestNodeII(A2)
        LEA       backoffII(A2),A3
        MOVE.B    (A3)+,D3
        MOVE.B    (A3),D2                       ; collsnHistoryII
        ADD.B     D2,(A3)+                      ; move it left by one bit, for the new packet
        BSR.S     CountHistory
        BLE.S     LAPFewCollisions              ; 2 or less
        ADD.B     D3,D3                         ; many collisions: one more bit in the mask
        ADDQ.B    #1,D3
        ANDI.W    #$F,D3                        ; 4 at most
        CLR.B     collsnHistory-backoff-2(A3)   ; start the count again
        BRA.S     LAPNewHistory

;---------------------------------------------------------------------------------------------------
; CountHistory                                                                              $02C654
;
; Counts the bits that are 1 in a history byte, and compares the number with 2.
;
; The next parts of SendLAPFrame are also in this block: the end of LAPBackoff, LAPResume and
; LAPRetry.
;
; In:    D2.B  the history byte
; Out:   D0.B  the number of bits minus 2. The condition codes agree with it
; Uses:  D0, D1
; Name:  ours
;---------------------------------------------------------------------------------------------------
CountHistory:
        MOVEQ     #0,D0
        MOVEQ     #7,D1
CountHistory.next:
        BTST      D1,D2
        BEQ.S     CountHistory.zero
        ADDQ.W    #1,D0
CountHistory.zero:
        DBF       D1,CountHistory.next
        SUBQ.B    #2,D0
        RTS
LAPFewCollisions:
        MOVE.B    (A3),D2                       ; deferHistoryII
        BSR.S     CountHistory
        BGE.S     LAPNewHistory                 ; 2 or more waits: the mask stays the same
        LSR.B     #1,D3                         ; the line is quiet: one bit less in the mask
        ST        (A3)                          ; all 8 bits 1: the next 6 packets do not make the mask smaller
LAPNewHistory:
        MOVE.B    (A3),D2                       ; deferHistoryII: one bit to the left, for the new packet
        ADD.B     D2,(A3)+
        MOVEQ     #maxLAPTries,D0
        MOVE.B    D0,(A3)+                      ; deferTriesII
        MOVE.B    D0,(A3)                       ; collsnTriesII
        SUBQ.W    #collsnTries-lbackOff,A3      ; A3 = lbackOffII
        MOVE.B    D3,(A3)+                      ; lbackOffII
        MOVE.B    D3,(A3)+                      ; backoffII
        MOVEM.L   SCCRd,A0-A1
LAPResume:
        ; A packet that waited starts again here, from LAPExtStsInt or VBLHnd.
        MOVE.W    SR,-(SP)
LAPRetry:
        ; Step 3. Is the line free? D3 minus D0 is the number of slots that the routine waited.
        ; LAPDefer uses it.
        MOVE.W    D0,D3
        BTST      #sccHuntBit,(A0)
        BEQ.S     CountHistory.lineState        ; a frame is on the line: wait until its end
        BSR.W     LAPRandom
        AND.B     lbackOffII(A2),D0             ; a random number of slots
        ANDI.W    #$F,D0
        MOVE.W    D0,D3
        BEQ.S     CountHistory.dialogGap        ; none
CountHistory.slot:
        BSR.S     WaitSlot                      ; wait one slot and examine the line again
        BEQ.S     CountHistory.lineState        ; a different node was faster
        SUBQ.W    #1,D0
        BNE.S     CountHistory.slot
        ; The line must be free for 4 more slots, 400 microseconds. This is the minimum time between
        ; two dialogs.
CountHistory.dialogGap:
        MOVE.W    #sccLockout,SR                ; no interrupts until the frame is out
        MOVEQ     #3,D0
        ADDQ.W    #3,D3
        ; The command comes before each of the 4 slots. The SE gives it only once, before the first.
        ; The test of the missing clock after the loop thus shows only the last 100 microseconds.
        ; After an earlier pulse come flags, and WaitSlot finds them. The cause of the change is not
        ; known.
CountHistory.gapSlot:
        MOVE.B    #$E,(A1)                      ; register 14
        NOP                                     ; a delay for the SCC
        MOVE.B    #$41,(A1)                     ; command: forget the missing clock. This bit shows short signals on the line
        BSR.S     WaitSlot
        DBEQ      D0,CountHistory.gapSlot
CountHistory.lineState:
        BEQ.W     LAPDefer                      ; a frame is on the line
        MOVE.B    #$A,(A1)                      ; register 10
        MOVE.B    DestNodeII(A2),D2
        TST.B     (A0)                          ; bit 7: a clock is missing, thus a different node started to send
        BMI.W     LAPDefer
        ; Step 4. A short pulse from the line driver comes before the lapRTS. The other nodes see it
        ; as a missing clock.
        MOVE.B    #5,(A1)                       ; register 5
        MOVEQ     #lapRTS-$100,D0
        MOVE.B    #$62,(A1)                     ; the line driver is on
        TST.B     fSendENQII(A2)
        BEQ.S     CountHistory.pulseEnd
        MOVEQ     #lapENQ-$100,D0
CountHistory.pulseEnd:
        MOVE.B    #5,(A1)                       ; register 5
        NOP                                     ; the length of the pulse
        MOVE.B    VSTDataII+1(A2),(A1)          ; $60: the line driver is off
        MOVE.W    VSyncWaitII(A2),D1            ; the time between the pulse and the lapRTS: 10 microseconds. The SE does not wait here
CountHistory.syncWait:
        DBF       D1,CountHistory.syncWait
        BSR.W     SendLAPControl
        ADDQ.B    #1,D2                         ; all nodes?
        BEQ.S     LAPBroadcast                  ; yes: no node answers
        CLR.B     fGoodCTSII(A2)                ; ReceiveFrame sets this flag when the lapCTS comes
        BSR.W     PollForCTS
        TST.B     fSendENQII(A2)
        BEQ.S     CountHistory.gotCTS           ; a lapRTS
        TST.B     fAdrInUseII(A2)
        BEQ.S     LAPCollision                  ; no answer to the lapENQ. Send it again, as after a collision
        BRA.S     LAPSendOK                     ; a different node has the number: complete
CountHistory.gotCTS:
        TST.B     fGoodCTSII(A2)
        ST        fGoodCTSII(A2)                ; we do not wait for a lapCTS at this time. ST does not change Z
        BEQ.S     LAPCollision                  ; no lapCTS
        BRA.S     LAPSendData                   ; send the data

;---------------------------------------------------------------------------------------------------
; WaitSlot                                                                                  $02C720
;
; Waits one slot, approximately 100 microseconds, and then examines the line. The branches around
; the loop have no function but to use time.
;
; The last parts of SendLAPFrame are also in this block: LAPBroadcast, LAPSendData, LAPCollision and
; LAPDefer.
;
; In:    A0.L  the read address of SCC channel B
;        A2.L  the .MPP variables
; Out:   Z     1 = a frame is on the line, 0 = the line is free
; Uses:  D1
; Name:  ours
;---------------------------------------------------------------------------------------------------
WaitSlot:
        MOVE.W    VWait100II(A2),D1
        BRA.S     WaitSlot.toLoop
WaitSlot.loop:
        DBF       D1,WaitSlot.loop
        BRA.S     WaitSlot.look
WaitSlot.toLoop:
        BRA.S     WaitSlot.loop
WaitSlot.look:
        BTST      #sccHuntBit,(A0)
        RTS
LAPBroadcast:
        ; A packet to all nodes. Nobody answers, but if the line becomes busy now, two nodes started
        ; at the same time. The protocol tells to examine the line for 200 microseconds (Inside
        ; AppleTalk, second edition, chapter 1). This is the time of 2 slots. A slow machine waits
        ; for only 1, because its other instructions also use time. The Mac II waits for 2: with 6
        ; clocks for a DBF (MC68020 User's Manual, mc68020um.txt:14408), VWait100II is approximately
        ; 250.
        BSR.S     WaitSlot
        BEQ.S     LAPCollision                  ; busy: a collision
        CMPI.W    #$72,VWait100II(A2)
        BCS.S     LAPSendData                   ; less than 114: send now. The SE has 68
        BSR.S     WaitSlot
        BEQ.S     LAPCollision
LAPSendData:
        BSR.W     SendWDSData
LAPSendOK:
        MOVEQ     #0,D0
        ADDQ.L    #1,XmitCountII(A2)
WaitSlot.return:
        MOVE.W    (SP)+,SR                      ; the same end for an error
        MOVEA.L   LAPWrtRtnII(A2),A0
        JMP       (A0)
LAPCollision:
        ADDQ.L    #1,CollsnCountII(A2)
        MOVE.W    (SP),SR
        BSET      #0,collsnHistoryII(A2)        ; this packet had a collision
        MOVE.B    lbackOffII(A2),D0
        ADD.B     D0,D0
        ADDQ.B    #1,D0
        MOVE.B    D0,lbackOffII(A2)
        MOVEQ     #excessCollsns,D0
        SUBQ.B    #1,collsnTriesII(A2)
        BEQ.S     WaitSlot.return               ; that was the last time. For a lapENQ, this is the good result
        BRA.W     LAPRetry
LAPDefer:
        ; The line is busy. If it was free for less than 4 slots before that, this node saw only the
        ; space in a dialog of other nodes. Then do not count this time.
        SUB.W     D0,D3
        SUBQ.W    #4,D3                         ; D3 = the number of slots that the routine waited, minus 4
        BLT.S     WaitSlot.wait
        ADDQ.L    #1,DeferCountII(A2)
        MOVEQ     #excessCollsns,D0
        SUBQ.B    #1,deferTriesII(A2)
        BEQ.S     WaitSlot.return               ; that was the last time
        BSET      #0,lbackOffII(A2)             ; wait for at least a possible slot at the next try
        BSET      #0,deferHistoryII(A2)
        ; Let the SCC make an interrupt at the end of the frame: the abort bits after a frame change
        ; bit 7 of its status. Then return to the caller of the caller. LAPExtStsInt continues the
        ; work. If the interrupt does not come, VBLHnd does it.
WaitSlot.wait:
        MOVE.W    #sccLockout,SR
        MOVE.B    #$F,(A1)                      ; register 15: the status bits that cause an interrupt
        MOVEQ     #-$78,D0                      ; bit 7 = abort, bit 3 = carrier detect
        MOVE.B    D0,(A1)
        MOVE.B    #2,VBLDeferCntII(A2)          ; 2 passes of VBLHnd: 20 to 40 ticks
        ; The call is not complete. A synchronous call waits for ioResult and does not use this 0.
        ; An asynchronous call gives it to the program: there is no error at this time.
        MOVEQ     #0,D0
LAPRestoreSR:
        MOVE.W    (SP)+,SR
        RTS

;---------------------------------------------------------------------------------------------------
; LAPExtStsInt                                                                              $02C7B0
;
; The external/status interrupt handler for SCC channel B. If a packet waits for the line, the
; routine starts the transmitter again. The cause is the end of a frame or a change of the
; carrier detect signal. LAPRetry examines the line again.
;
; In:    A0, A1  the SCC read and write addresses of channel B
;        D1.B  the status bits that changed
; Out:   none
; Uses:  D0-D3, A0-A3, and what the driver, the completion routines, the protocol handlers and the
;        hooks in AtalkHk1 and AtalkHk2 change
; Name:  ours
;---------------------------------------------------------------------------------------------------
LAPExtStsInt:
        MOVEA.L   ABusVars,A2
        TST.B     VBLDeferCntII(A2)
        BNE.S     LAPExtStsInt.resume           ; a packet waits
        BTST      #3,D1                         ; bit 3: carrier detect
        BEQ.S     LAPRTS                        ; a different bit: ignore it
        MOVEA.L   ExtStsDT+4,A3                 ; the second entry of channel B: an RTS, if no other code changed it
        JMP       (A3)
LAPExtStsInt.resume:
        CLR.B     VBLDeferCntII(A2)
LAPLineFree:
        MOVE.B    #$F,(A1)                      ; register 15
        MOVEQ     #8,D0                         ; only carrier detect, no abort
        MOVE.B    D0,(A1)
        MOVE.W    vSCCEnable(A2),SR             ; the transmitter starts with the SCC interrupts on
        BRA.W     LAPResume

;---------------------------------------------------------------------------------------------------
; VBLHnd                                                                                    $02C7DA
;
; The VBL task of .MPP. It operates each 20 ticks and has two functions. It removes the node number
; of the bridge if no RTMP packet came for 255 passes, approximately 85 seconds. And it starts a
; packet that waits for the line, if the interrupt for the end of the frame did not come.
;
; The task stops the interrupts before it examines VBLDeferCntII. In the SE the interrupts are on
; here, and an SCC interrupt between the test and the subtraction can start the packet and make the
; count 0. The subtraction then gives -1, as if a packet waits. That fault is not in this ROM.
;
; In:    A0.L  the VBL task
; Out:   none
; Uses:  D0-D3, A0-A3, and what the driver, the completion routines, the protocol handlers and the
;        hooks in AtalkHk1 and AtalkHk2 change
; Name:  Apple, PatchSEROM.a:1030
;---------------------------------------------------------------------------------------------------
VBLHnd:
        MOVE.W    #VBL20,vblCount(A0)           ; the next pass
        MOVEA.L   ABusVars,A2
        SUBQ.B    #1,BridgeTimeII(A2)
        BNE.S     VBLHnd.bridgeOK
        CLR.B     sysABridge(A2)                ; 0 = we know no bridge
VBLHnd.bridgeOK:
        MOVE.W    SR,-(SP)
        MOVE.W    #sccLockout,SR
        TST.B     VBLDeferCntII(A2)
        BEQ.S     LAPRestoreSR                  ; no packet waits
        SUBQ.B    #1,VBLDeferCntII(A2)
        BNE.S     LAPRestoreSR                  ; wait one more pass
        ADDQ.W    #2,SP                         ; discard SR. LAPLineFree writes a new value from vSCCEnable
        MOVEM.L   SCCRd,A0-A1
        BSR.W     ResetReceiver
        ADDQ.L    #1,IdleTOCountII(A2)
        BRA.S     LAPLineFree

;---------------------------------------------------------------------------------------------------
; PollForCTS                                                                                $02C812
;
; Waits for a frame after a lapRTS or a lapENQ, with interrupts off, and receives it. ReceiveFrame
; sets fGoodCTSII or fAdrInUseII. With a different link, the LAP Manager sets fAdrInUseII.
;
; In:    A0, A1  the SCC read and write addresses of channel B
;        A2.L  the .MPP variables
; Out:   none
; Uses:  D0-D3, A3, and what the protocol handler and the completion routine of the serial driver
;        change, but not A0-A2
; Name:  ours
;---------------------------------------------------------------------------------------------------
PollForCTS:
        MOVEM.L   A0-A2,-(SP)
        MOVE.W    VGetXXXII(A2),D1
PollForCTS.poll:
        BTST      #rxBF,(A0)
        DBNE      D1,PollForCTS.poll
        BEQ.S     PollForCTS.exit               ; no frame came. DBNE does not change Z
        BSR.W     ReceiveFrame
PollForCTS.exit:
        MOVEM.L   (SP)+,A0-A2
LAPRTS:
        RTS

;---------------------------------------------------------------------------------------------------
; LAPRandom                                                                                 $02C82E
;
; Makes a random number for the backoffII time and for the node number. The next number is the last
; one times 773, plus 1, with its 2 bytes exchanged.
;
; In:    A2.L  the .MPP variables
; Out:   D0.W  the number
; Uses:  D0
; Name:  ours
;---------------------------------------------------------------------------------------------------
LAPRandom:
        MOVE.W    RandomSeedII(A2),D0
        MULU.W    #773,D0
        ADDQ.W    #1,D0
        MOVE.W    D0,-(SP)                      ; a byte from the stack is the high byte of the word
        LSL.W     #8,D0
        MOVE.B    (SP)+,D0
        MOVE.W    D0,RandomSeedII(A2)
        RTS
LAPTxOnCmds:
        DC.B      $05,$6B                       ; register 5: 8 bits, transmitter, line driver and check sequence on
        DC.B      $03,$D0                       ; register 3: receiver off

;---------------------------------------------------------------------------------------------------
; SendTxByte                                                                                $02C848
;
; Waits until the SCC accepts a byte, and sends it.
;
; In:    D3.B  the byte
;        A0, A1  the SCC read and write addresses of channel B
;        A2.L  the .MPP variables
; Out:   N     1 = the SCC was not ready in time, and the byte is not out
; Uses:  D1
; Name:  ours
;---------------------------------------------------------------------------------------------------
SendTxByte:
        MOVE.W    VSTimeoutII(A2),D1
SendTxByte.poll:
        BTST      #txBE,(A0)
        DBNE      D1,SendTxByte.poll
        BEQ.S     SendTxByte.exit               ; not ready
        MOVE.B    D3,bData(A1)
SendTxByte.exit:
        TST.W     D1                            ; -1 after a timeout
        RTS

;---------------------------------------------------------------------------------------------------
; StartTransmit                                                                             $02C85E
;
; Starts the transmitter. It then sends flags, and the routine waits a short time. The check
; sequence starts with the next byte.
;
; In:    A1.L  the SCC write address of channel B
;        A2.L  the .MPP variables
; Out:   none
; Uses:  D3, A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
StartTransmit:
        LEA       LAPTxOnCmds(PC),A3
        MOVEQ     #4,D3
        BSR.W     WriteSCCBytes
        MOVE.W    VXmitOnII(A2),D3
StartTransmit.wait:
        DBF       D3,StartTransmit.wait         ; send flags
        MOVE.B    #$80,(A1)                     ; command: clear the check sequence
        RTS

;---------------------------------------------------------------------------------------------------
; SendWDSData                                                                               $02C876
;
; Sends the data frame: all buffers of the WDS. The routine writes our node number into the LAP
; header, as the second byte.
;
; Interrupts are off during the frame, which can take 20 milliseconds. Thus the routine also reads
; the modem port and keeps its bytes on the stack. At the end it gives them to the serial driver
; through PollProc.
;
; In:    A0, A1  the SCC read and write addresses of channel B
;        A2.L  the .MPP variables. WDSPtrII is the WDS
; Out:   none. An SCC that does not accept a byte stops the frame, but the caller does not get an
;        error
; Uses:  D0-D3, A3, and what the completion routine of the serial driver changes, but not A0-A2 and
;        A4-A6
; Name:  ours
;---------------------------------------------------------------------------------------------------
SendWDSData:
        MOVEM.L   A0-A1/A4-A6,lapSaveRegsII(A2)
        MOVE.L    DskRtnAdr,-(SP)               ; the return address of the disk driver. PollProc below can change it (LAPvars2.a:81)
        MOVE.L    PollStack,-(SP)
        MOVE.L    SP,PollStack                  ; the bytes of the modem port start below this address
        MOVEA.L   VAVBufAII(A2),A5
        LEA       aData(A0),A6                  ; A6 = the data register of the modem port
        MOVEA.L   WDSPtrII(A2),A4
        BSR.S     StartTransmit
        MOVE.W    (A4)+,D3                      ; the first buffer
        MOVEA.L   (A4)+,A3
        MOVE.B    (A3)+,bData(A1)               ; lapDstAdr. The transmitter is empty now
        SUBQ.W    #1,D3
        MOVE.B    (A2),(A3)                     ; lapSrcAdr
SendWDSData.nextByte:
        MOVE.W    VSTimeoutII(A2),D0
SendWDSData.poll:
        BTST      #txBE,(A0)
        DBNE      D0,SendWDSData.poll
        BNE.S     SendWDSData.ready
        BSR.W     SCCToListen                   ; the SCC does not answer: stop the transmitter
        BRA.S     SendWDSData.serial
SendWDSData.ready:
        MOVE.B    (A3)+,bData(A1)
        TST.B     (A5)                          ; bit 7 = 0: the modem port has a byte
        BMI.S     SendWDSData.noSerial
        MOVE.B    (A6),-(SP)                    ; keep it
SendWDSData.noSerial:
        SUBQ.W    #1,D3
        BGT.S     SendWDSData.nextByte
        MOVE.W    (A4)+,D3                      ; the next buffer
        BEQ.S     SendWDSData.endFrame          ; the end of the WDS
        MOVEA.L   (A4)+,A3
        BRA.S     SendWDSData.nextByte
SendWDSData.endFrame:
        BSR.S     EndFrame
SendWDSData.serial:
        MOVE.L    PollProc,D3
        BEQ.S     SendWDSData.restore           ; the serial driver is not open
        MOVEA.L   D3,A4
        JSR       (A4)                          ; it reads the bytes from the stack
        MOVEA.L   ABusVars,A2
SendWDSData.restore:
        MOVEM.L   lapSaveRegsII(A2),A0-A1/A4-A6
        MOVEA.L   PollStack,SP                  ; this removes the bytes
        MOVE.L    (SP)+,PollStack
        MOVE.L    (SP)+,DskRtnAdr
        RTS

;---------------------------------------------------------------------------------------------------
; SendLAPControl                                                                            $02C8F0
;
; Sends a control frame of 3 bytes: destination, source, type.
;
; In:    D2.B  the destination node
;        D0.B  the type: lapENQ, lapACK, lapRTS or lapCTS
;        A0, A1  the SCC read and write addresses of channel B
;        A2.L  the .MPP variables
; Out:   none
; Uses:  D1, D3, A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
SendLAPControl:
        BSR.W     StartTransmit
        MOVE.B    D2,bData(A1)
        MOVE.B    (A2),D3                       ; sysLAPAddr
        BSR.W     SendTxByte
        BMI.S     SCCToListen                   ; a timeout: stop the transmitter
        MOVE.B    D0,D3
        BSR.W     SendTxByte
        ; The code continues in the next routine if there is no timeout.
        BMI.S     SCCToListen

;---------------------------------------------------------------------------------------------------
; EndFrame                                                                                  $02C908
;
; Ends a frame. The SCC sends the check sequence when it has no more data, and then a flag. After
; that, 12 or more bits of 1 tell the other nodes that the dialog ended. The routine continues in
; SCCToListen.
;
; In:    A0, A1  the SCC read and write addresses of channel B
;        A2.L  the .MPP variables
; Out:   none
; Uses:  D3, A3
; Doc:   Inside AppleTalk, second edition, appendix B, "TransmitFrame procedure"
; Name:  ours
;---------------------------------------------------------------------------------------------------
EndFrame:
        MOVE.B    #$C0,(A1)                     ; command: permit the check sequence
        LSL.W     #1,D3                         ; only a delay: the next MOVEQ clears D3
EndFrame.wait:
        BTST      #sccUnderrun,(A0)             ; no time limit
        BEQ.S     EndFrame.wait
EndFrame.wait2:
        BTST      #txBE,(A0)                    ; the check sequence is out
        BEQ.S     EndFrame.wait2
        MOVE.B    #5,(A1)                       ; register 5
        MOVEQ     #0,D3
        MOVE.B    #$62,(A1)                     ; transmitter off, line driver on: the line is 1
        MOVE.W    VAbortWaitII(A2),D3
EndFrame.abort:
        DBF       D3,EndFrame.abort             ; the abort bits

;---------------------------------------------------------------------------------------------------
; SCCToListen                                                                               $02C92C
;
; Starts the receiver again: it writes the 6 bytes at VSTDataII to the SCC.
;
; In:    A1.L  the SCC write address of channel B
;        A2.L  the .MPP variables
; Out:   none
; Uses:  D3, A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
SCCToListen:
        LEA       VSTDataII(A2),A3
        MOVEQ     #6,D3

;---------------------------------------------------------------------------------------------------
; WriteSCCBytes                                                                             $02C932
;
; Writes bytes to the command register of the SCC: a register number, then its value, and so on.
;
; In:    A1.L  the SCC write address
;        A3.L  the bytes
;        D3.W  the number of bytes, not 0
; Out:   none
; Uses:  D3, A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
WriteSCCBytes:
        MOVE.B    (A3)+,(A1)
        SUBQ.W    #1,D3
        BNE.S     WriteSCCBytes
        RTS

;---------------------------------------------------------------------------------------------------
; LAPRxInt                                                                                  $02C93A
;
; The receive interrupt handler of SCC channel B: the first byte of a frame for this node or for all
; nodes is in the SCC.
;
; In:    A0, A1  the SCC read and write addresses of channel B
; Out:   none
; Uses:  D0-D3, A0-A3, and what the protocol handler and the completion routine of the serial driver
;        change
; Name:  ours
;---------------------------------------------------------------------------------------------------
LAPRxInt:
        MOVEA.L   ABusVars,A2
        ADDQ.L    #1,StatsStartII(A2)

;---------------------------------------------------------------------------------------------------
; ReceiveFrame                                                                              $02C942
;
; Receives a frame. All bytes come through polls, because a byte comes each 35 microseconds and the
; SCC keeps only 3. For a data frame, the routine reads the LAP header and the length into the read
; header area. It finds the protocol handler for the type, and jumps to it. The handler reads the
; data with ReadPacket and ReadRest. For a control frame, the routine does the work itself:
;  lapENQ  a node wants to use our number: send a lapACK
;  lapRTS  send a lapCTS, and wait for the data frame
;  lapCTS  the answer to our lapRTS: set fGoodCTSII
;  lapACK  a node has the number that we want: set fAdrInUseII. While we look for a number, each
;  control frame to it has this effect
;
; In:    A0, A1  the SCC read and write addresses of channel B
;        A2.L  the .MPP variables
; Out:   to the protocol handler: A0, A1, A2 the same, A3.L = the next free byte of the read header
;        area, A4.L = ReadPacketVector, D1.W = the number of bytes that are not read, D2.W = 4 times
;        the index in Protocols. A5 is free, because SaveA45II has its value
; Uses:  D0-D3, A0-A3, and what the protocol handler and the completion routine of the serial driver
;        change
; Doc:   Inside Macintosh, "The AppleTalk Manager", "Writing Protocol Handlers"
; Name:  ours
;---------------------------------------------------------------------------------------------------
ReceiveFrame:
        LEA       toRHA(A2),A3
        MOVE.B    bData(A0),(A3)+               ; lapDstAdr
        MOVE.W    VRTimeoutII(A2),D1
        ADD.W     D1,D1
ReceiveFrame.poll2:
        BTST      #rxBF,(A0)
        DBNE      D1,ReceiveFrame.poll2
        BEQ.S     ReceiveFrame.timeout          ; the frame stopped
        MOVE.B    bData(A0),(A3)+               ; lapSrcAdr
ReceiveFrame.poll3:
        BTST      #rxBF,(A0)
        DBNE      D1,ReceiveFrame.poll3
        BEQ.S     ReceiveFrame.timeout
        MOVE.B    bData(A0),D0                  ; lapType
        MOVE.B    D0,(A3)+
        BMI.S     ReceiveFrame.control          ; $80 or more: a control frame
        MOVEQ     #PHs-1,D2
ReceiveFrame.find:
        CMP.B     Protocols(A2,D2.W),D0
        DBEQ      D2,ReceiveFrame.find
        LSL.W     #2,D2                         ; D2 is negative if no handler has this type
        MOVE.W    VRTimeoutII(A2),D0
        ADD.W     D0,D0
ReceiveFrame.poll4:
        BTST      #rxBF,(A0)
        DBNE      D0,ReceiveFrame.poll4
        BEQ.S     ReceiveFrame.timeout
        MOVE.B    bData(A0),(A3)                ; the high byte of the length
        MOVEQ     #3,D1
        AND.B     (A3)+,D1                      ; only 2 bits of it. The others are the DDP hop count
        LSL.W     #8,D1
        MOVEM.L   A4-A5,SaveA45II(A2)
ReceiveFrame.poll5:
        BTST      #rxBF,(A0)
        DBNE      D0,ReceiveFrame.poll5
ReceiveFrame.timeout:
        BEQ.W     LAPBadFrame
        MOVE.B    bData(A0),D1
        MOVE.B    D1,(A3)+
        SUBQ.W    #2,D1                         ; the length includes its own 2 bytes
        TST.W     D2
        BMI.S     ReceiveFrame.noHandler        ; no handler
        MOVEA.L   Handlers(A2,D2.W),A5
        LEA       ReadPacketVector(PC),A4
        JMP       (A5)
        ; No handler. If the frame has no error at this point, read it and discard it.
ReceiveFrame.noHandler:
        MOVE.B    #1,(A1)                       ; register 1
        MOVEQ     #-$60,D0                      ; bit 7 = the frame ended, bit 5 = the receiver lost a byte
        AND.B     (A0),D0
        BNE.W     LAPBadHeader
        ADDQ.L    #1,NoHandCntII(A2)
        CLR.W     D3                            ; no space: discard the data
        BRA.W     ReadRest
        ; A control frame. D2 = its type without bit 7.
ReceiveFrame.control:
        MOVEQ     #$7F,D2
        AND.B     D0,D2
        CMPI.B    #lapCTS-$80,D2
        BGT.S     LAPBadControl                 ; not a known type
        BSR.S     ReadFCS                       ; the end of the frame
        BNE.S     ReceiveFrame.rts              ; an error: ignore the frame
        CMPI.B    #lapAllNodes,toRHA+lapDstAdr(A2)
        SEQ       D1                            ; D1 = $FF: the frame is for all nodes
        BEQ.S     ReceiveFrame.known
        TST.B     fLAPAdrValidII(A2)            ; our number is good
        BNE.S     ReceiveFrame.known
        ST        fAdrInUseII(A2)               ; we wait to see if the number is free, and it is not
ReceiveFrame.rts:
        RTS
ReceiveFrame.known:
        SUBQ.B    #lapENQ-$80,D2
        BEQ.S     ReceiveFrame.enq              ; lapENQ
        SUBQ.B    #lapRTS-lapENQ,D2
        BEQ.S     ReceiveFrame.rtsFrame         ; lapRTS
        TST.B     fGoodCTSII(A2)                ; we wait for this frame
        BEQ.S     ReceiveFrame.expected
        ADDQ.L    #1,RandomCTSII(A2)
ReceiveFrame.expected:
        SUBQ.B    #lapCTS-lapRTS,D2
        SEQ       fGoodCTSII(A2)                ; only a lapCTS sets the flag. A lapACK clears it
        RTS
        ; A lapRTS: a node wants to send to us.
ReceiveFrame.rtsFrame:
        TST.B     D1
        BNE.S     ReceiveFrame.waitData         ; to all nodes: no lapCTS
        MOVE.W    VRTStoCTSII(A2),D0            ; the other node must change from send to receive
ReceiveFrame.pause:
        DBF       D0,ReceiveFrame.pause
        MOVEQ     #lapCTS-$100,D0
        BSR.S     ReplyLAPControl
ReceiveFrame.waitData:
        MOVE.W    VDataTOII(A2),D1
ReceiveFrame.pollData:
        BTST      #rxBF,(A0)
        DBNE      D1,ReceiveFrame.pollData
        BNE.W     ReceiveFrame                  ; the data frame starts: receive it
        ADDQ.L    #1,NoDtaCountII(A2)
        RTS
        ; A lapENQ: a node wants to use our number. Wait before the lapACK too, as before a lapCTS.
        ;           The SE does not wait here.
ReceiveFrame.enq:
        MOVE.W    VRTStoCTSII(A2),D0
ReceiveFrame.pause2:
        DBF       D0,ReceiveFrame.pause2
        MOVEQ     #lapACK-$100,D0

;---------------------------------------------------------------------------------------------------
; ReplyLAPControl                                                                           $02CA42
;
; Sends a control frame back to the node that sent the last frame.
;
; The exits for incorrect frames are also in this block. The first one has no caller. The newer ROMs
; have the same dead code. It is for a frame without a protocol handler. But .noHandler must read
; all bytes of such a frame, thus the count in NoHandCntII is there. The driver of the Plus has no
; counters here.
;
; In:    D0.B  the type of the frame
;        A0, A1  the SCC read and write addresses of channel B
;        A2.L  the .MPP variables
; Out:   none
; Uses:  D1-D3, A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
ReplyLAPControl:
        MOVE.B    toRHA+lapSrcAdr(A2),D2
        BRA.W     SendLAPControl
        ADDQ.L    #1,NoHandCntII(A2)            ; dead code: no branch comes here
        BRA.S     LAPSpecialInt
LAPBadControl:
        ADDQ.L    #1,BadCountII(A2)
        BRA.S     LAPSpecialInt
LAPBadFrame:
        ADDQ.L    #1,UNDCountII(A2)             ; the bytes stopped in the header
LAPSpecialInt:
        ; LAPSpecialInt is also the handler for a special condition of SCC channel B: the first byte
        ; of a frame comes with an error. The code starts the receiver again for the next frame.
        ; It does this 2 times. A byte with an error stays in the SCC until the command that clears
        ; the errors (Z8530 manual, Error Reset). ResetReceiver gives this command after its 3 read
        ; operations. Thus the first call can read the same byte 3 times, and the second call
        ; removes the bytes after it. This is possibly the cause. No source tells it.
        BSR.S     ResetReceiver
        BRA.S     ResetReceiver

;---------------------------------------------------------------------------------------------------
; ReadFCS                                                                                   $02CA5E
;
; Reads the 2 bytes of the frame check sequence and makes sure that the frame ends there without an
; error. After a good frame it waits a short time and continues at SCCNextFrame, the last part of
; ResetReceiver. The receiver stays on and nobody empties it. The SE uses all of ResetReceiver here.
; LAPBadLength, LAPUnderrun and LAPBadCRC are the exits for the errors. They are in the block of
; ReadSCCReg1.
;
; In:    A0, A1  the SCC read and write addresses of channel B
;        A2.L  the .MPP variables
; Out:   D0.W  0, overrunErr, crcErr, underrunErr or lengthErr. The condition codes agree with it
; Uses:  D0, D1
; Name:  ours
;---------------------------------------------------------------------------------------------------
ReadFCS:
        CLR.W     D0
        MOVE.W    VRTimeoutII(A2),D1
ReadFCS.poll1:
        BTST      #rxBF,(A0)
        DBNE      D1,ReadFCS.poll1
        BEQ.S     LAPUnderrun                   ; no byte came
        BSR.S     ReadSCCReg1
        BMI.S     LAPBadLength                  ; the frame ends one byte too early
        TST.B     bData(A0)                     ; the SCC compares the check sequence, thus the code discards it
        MOVE.W    VRTimeoutII(A2),D1
ReadFCS.poll2:
        BTST      #rxBF,(A0)
        DBNE      D1,ReadFCS.poll2
        BEQ.S     LAPUnderrun
        BSR.S     ReadSCCReg1
        BPL.S     LAPBadLength                  ; the frame does not end here: it is too long
        LSL.B     #1,D1                         ; move bit 6, the error of the check sequence, to the sign bit
        BMI.S     LAPBadCRC
        MOVE.W    VFrameWaitII(A2),D1           ; 60 microseconds, less the time of the other instructions. The reason is not known
ReadFCS.frameWait:
        DBF       D1,ReadFCS.frameWait
        BRA.S     SCCNextFrame

;---------------------------------------------------------------------------------------------------
; ResetReceiver                                                                             $02CA96
;
; Makes the receiver ready for the next frame. It empties the 3 bytes of the SCC, clears the errors,
; and looks for a new flag on the line.
;
; If the receiver lost a byte, interrupts were off for too long a time. The routine then clears bit
; 7 of IntFlag. If the bit is 0, the disk driver stops for one sector time, and the AppleTalk
; interrupts can come in (SonyRWT.a:703-712).
;
; In:    A0, A1  the SCC read and write addresses of channel B
;        D0.W  a result, for the condition codes
; Out:   D0.W  the same, and the condition codes agree with it
; Uses:  D1
; Name:  ours
;---------------------------------------------------------------------------------------------------
ResetReceiver:
        BSR.S     ReadSCCReg1
        BTST      #sccOverrun,D1
        BEQ.S     ResetReceiver.noOverrun
        BCLR      #7,IntFlag
ResetReceiver.noOverrun:
        MOVEQ     #$D0-$100,D1                  ; receiver off
        BSR.S     WriteSCCReg3
        MOVEQ     #2,D1
ResetReceiver.empty:
        TST.B     bData(A0)
        DBF       D1,ResetReceiver.empty
        MOVEQ     #$DD-$100,D1                  ; receiver on: look for a flag, accept only frames to our node or to all nodes
        BSR.S     WriteSCCReg3
SCCNextFrame:
        MOVE.B    #$30,(A1)                     ; command: clear the errors
        MOVE.W    (SP),(SP)                     ; a delay: the SCC needs time between 2 commands
        MOVE.B    #$20,(A1)                     ; command: interrupt at the next byte
        TST.W     D0                            ; for the caller
        RTS

;---------------------------------------------------------------------------------------------------
; WriteSCCReg3                                                                              $02CAC4
;
; Writes SCC register 3, which controls the receiver.
;
; In:    A1.L  the SCC write address
;        D1.B  the value
; Out:   none
; Uses:  none
; Name:  ours
;---------------------------------------------------------------------------------------------------
WriteSCCReg3:
        MOVE.B    #3,(A1)
        NOP                                     ; a delay for the SCC
        MOVE.B    D1,(A1)
        RTS

;---------------------------------------------------------------------------------------------------
; ReadSCCReg1                                                                               $02CACE
;
; Reads SCC register 1, the status of the byte that is first in the receiver.
;
; The exits for a bad frame are also in this block. Each counts the error and continues in
; ResetReceiver, which returns D0 to the caller.
;
; In:    A0, A1  the SCC read and write addresses
; Out:   D1.B  the status: bit 7 = the frame ends with this byte, bit 6 = the check sequence is
;              incorrect, bit 5 = the receiver lost a byte.
;        The condition codes agree with it
; Uses:  D1
; Name:  ours
;---------------------------------------------------------------------------------------------------
ReadSCCReg1:
        MOVE.B    #1,(A1)
        NOP                                     ; a delay for the SCC
        MOVE.B    (A0),D1
        RTS
LAPBadHeader:
        MOVE.B    D0,D1                         ; from ReceiveFrame: D0 = the status
        MOVEQ     #0,D0
LAPBadLength:
        BTST      #sccOverrun,D1
        BNE.S     ReadSCCReg1.overrun           ; a lost byte is the cause
        ADDQ.L    #1,LenErrCntII(A2)
        MOVEQ     #lengthErr,D0
        BRA.S     ResetReceiver
LAPUnderrun:
        ADDQ.L    #1,UNDCountII(A2)
        MOVEQ     #underrunErr,D0
        BRA.S     ResetReceiver
LAPBadCRC:
        ADDQ.L    #1,CRCCountII(A2)
        MOVEQ     #crcErr,D0
        BRA.S     ResetReceiver
ReadSCCReg1.overrun:
        ADDQ.L    #1,OVRCountII(A2)
        MOVEQ     #overrunErr,D0
        BRA.S     ResetReceiver

;---------------------------------------------------------------------------------------------------
; ReadPacketHop                                                                             $02CB02
;
; A branch to ReadPacket. It is here because a BRA.S in ReadPacketVector cannot go that far.
;
; In:    the same as ReadPacket
; Out:   the same as ReadPacket
; Uses:  D0, D1, D3, A3-A5
; Name:  ours
;---------------------------------------------------------------------------------------------------
ReadPacketHop:
        BRA.W     ReadPacket

;---------------------------------------------------------------------------------------------------
; ReadPacketVector                                                                          $02CB06
;
; The two routines that a protocol handler or a socket listener gets in A4. ReadPacket is at 0(A4),
; and ReadRest is at 2(A4).
;
; In:    the same as ReadPacket
; Out:   the same as ReadPacket
; Uses:  D0, D1, D3, A3-A5. ReadRest: also A0 and A1, and what the completion routine of the serial
;        driver changes, but not D2, A2 and A6
; Name:  ours
;---------------------------------------------------------------------------------------------------
ReadPacketVector:
        BRA.S     ReadPacketHop
ReadRest:
        ; ReadRest reads the remaining bytes of a frame and examines its end. Each protocol handler
        ; must call it as its last read. If the data is larger than the space, the routine reads all
        ; of the frame, but discards the last bytes.
        ; After each byte, the routine also examines the modem port and keeps its bytes on the
        ; stack. At the end it gives them to the serial driver through PollProc.
        ; In: A3.L = where the data goes, D1.W = the number of bytes that are not read, D3.W = the
        ;     size of the space at A3, or 0 to discard the data.
        ; Out: D0.W = 0, overrunErr, crcErr, underrunErr or lengthErr, and the Z flag agrees with
        ;      it. D3.W = the size of the space minus the size of the data. It is negative if the
        ;      frame was too large. A3.L = the byte after the data. A4 and A5 have the values from
        ;      before the interrupt.
        MOVEA.L   VAVBufAII(A2),A5
        MOVEA.L   SP,A4                         ; A4 = the start of the bytes from the modem port
ReadPacketVector.nextByte:
        MOVE.W    VRTimeoutII(A2),D0
        SUBQ.W    #1,D1
        BMI.S     ReadPacketVector.end          ; all bytes are here
ReadPacketVector.poll:
        BTST      #rxBF,(A0)
        DBNE      D0,ReadPacketVector.poll
        BEQ.S     ReadPacketVector.end          ; no byte came. ReadFCS then finds the error
        MOVE.B    bData(A0),D0
        TST.B     (A5)                          ; bit 7 = 0: the modem port has a byte
        BMI.S     ReadPacketVector.noSerial
        MOVE.B    aData(A0),-(SP)
ReadPacketVector.noSerial:
        SUBQ.W    #1,D3
        BMI.S     ReadPacketVector.nextByte     ; no more space: discard the byte
        MOVE.B    D0,(A3)+
        BRA.S     ReadPacketVector.nextByte
ReadPacketVector.end:
        BSR.W     ReadFCS                       ; the check sequence
        MOVE.L    PollStack,SavePSII(A2)
        MOVE.L    A4,PollStack
        MOVE.L    PollProc,D1
        BEQ.S     ReadPacketVector.noProc       ; the serial driver is not open
        MOVEM.L   D0/D2-D3/A3/A6,lapSaveRegsII(A2)
        LEA       aData(A0),A6                  ; PollProc expects A5 and A6, and reads the modem port until it is empty
        MOVEA.L   D1,A0
        MOVE.L    DskRtnAdr,SaveDskRtnII(A2)
        JSR       (A0)
        MOVEA.L   ABusVars,A2
        MOVE.L    SaveDskRtnII(A2),DskRtnAdr
        MOVEM.L   lapSaveRegsII(A2),D0/D2-D3/A3/A6
ReadPacketVector.noProc:
        MOVEA.L   PollStack,SP                  ; this removes the bytes of the modem port
        MOVE.L    SavePSII(A2),PollStack
LAPFrameDone:
        MOVEM.L   SaveA45II(A2),A4-A5
        TST.W     D0
        BNE.S     ReadPacketVector.exit         ; an error
        ADDQ.L    #1,RcvCountII(A2)
ReadPacketVector.exit:
        TST.W     D0
LAPReadRTS:
        RTS
ReadPacket:
        ; ReadPacket reads the next bytes of a frame. A protocol handler or a socket listener can
        ; call it more than one time, and must then call ReadRest. After an error the frame is
        ; complete, and the handler must only return.
        ; In: A3.L = where the bytes go, D1.W = the number of bytes that are not read, D3.W = the
        ;     number of bytes to read, not 0 and not more than D1.
        ; Out: Z = 1 if there is no error, but D0.W is then $FF00 and not 0. If Z is 0, D0.W =
        ;      overrunErr, underrunErr or lengthErr. If Z is 1, D1.W = the number of bytes that are
        ;      not read.
        ;      A3.L = the byte after the data.
        SUB.W     D3,D1
ReadPacketVector.nextByte2:
        MOVE.W    VRTimeoutII(A2),D0
ReadPacketVector.poll3:
        BTST      #rxBF,(A0)
        DBNE      D0,ReadPacketVector.poll3
        BEQ.S     ReadPacketVector.timeout      ; the bytes stopped
        MOVE.B    bData(A0),(A3)+
        SUBQ.W    #1,D3
        BNE.S     ReadPacketVector.nextByte2
        ; The frame must continue after these bytes. Bit 7 of register 1 = it ends here, bit 5 = the
        ; receiver lost a byte.
        MOVE.B    #1,(A1)
        MOVEQ     #-$60,D0
        AND.B     (A0),D0
        BEQ.S     LAPReadRTS                    ; good
        BMI.S     ReadPacketVector.short        ; the frame is too short
        ADDQ.L    #1,OVRCountII(A2)
        MOVEQ     #overrunErr,D0
        BRA.S     ReadPacketVector.error
ReadPacketVector.timeout:
        ADDQ.L    #1,UNDCountII(A2)
        MOVEQ     #underrunErr,D0
        BRA.S     ReadPacketVector.error
ReadPacketVector.short:
        ADDQ.L    #1,LenErrCntII(A2)
        MOVEQ     #lengthErr,D0
ReadPacketVector.error:
        BSR.W     ResetReceiver
        BRA.S     LAPFrameDone

;---------------------------------------------------------------------------------------------------
; MPPClose                                                                                  $02CBC8
;
; The Close routine of .MPP. It closes .ATP, removes the interrupt handlers and the VBL tasks, and
; releases the memory. Then it makes the printer port free.
;
; The routine does not clear ABusVars. The pointer continues to point to memory that is free.
; MPPOpen clears it.
;
; In:    A1.L  the device control entry
; Out:   none. D0 is not a result
; Uses:  D0-D3, A0, A2-A4
; Name:  ours
;---------------------------------------------------------------------------------------------------
MPPClose:
        MOVEA.L   UTableBase,A4
        ADDA.W    #atpUnitNum*4,A4              ; A4 = the unit table entry of .ATP
        MOVEA.L   ABusVars,A2
        MOVE.L    A2,D0
        BEQ.S     MPPClose.free                 ; the driver has no variables
        BSET      #7,atpVars(A2)                ; the flag in the high byte tells the Close routine of .ATP that .MPP closes it
        SUBA.W    #ioQElSize,SP
        MOVEA.L   SP,A0
        MOVE.W    #-atpUnitNum-1,ioRefNum(A0)   ; the reference number of .ATP
        _Close
        ADDA.W    #ioQElSize,SP
        MOVEQ     #0,D3                         ; 0: a code below 249 stops the timers of all NBP requests, but does not complete the requests
        MOVEA.L   NRPtrII(A2),A0
        JSR       (A0)
        MOVE.W    SR,-(SP)
        MOVE.W    #sccLockout,SR
        LEA       SCCCloseList(PC),A0           ; SCC channel B: only carrier detect interrupts
        BSR.S     WriteSCCList
        LEA       VBLQElII(A2),A0               ; the VBL task
        _VRemove
        LEA       SaveVectsII(A2),A0            ; the handlers that were there before MPPOpen
        LEA       Lvl2DT+8,A3                   ; channel B: receive, then special condition
        MOVE.L    (A0)+,(A3)+
        MOVE.L    (A0)+,(A3)+
        MOVE.L    (A0)+,ExtStsDT
        MOVEA.L   -(A4),A0                      ; only A4 is important here: it moves to the entry of .MPP
        MOVE.L    SaveBOutII(A2),D0
        BEQ.S     MPPClose.in                   ; not removed
        MOVE.L    D0,-(mppUnitNum-uBOut)*4(A4)
MPPClose.in:
        MOVE.L    SaveBInII(A2),D0
        BEQ.S     MPPClose.intsOn
        MOVE.L    D0,-(mppUnitNum-uBIn)*4(A4)
MPPClose.intsOn:
        MOVE.W    (SP)+,SR
        MOVEA.L   EPBufPtrII(A2),A0
        _DisposPtr
        MOVEA.L   NRVarsII(A2),A0
        _DisposPtr
        MOVE.L    LUQElPtrII(A2),D0
        BEQ.S     MPPClose.noNIS                ; registerName did not allocate this block
        MOVEQ     #csCode,D1                    ; the pointer is to csCode. Go back to the start of the block
        SUB.L     D1,D0
        MOVEA.L   D0,A0
        _DisposPtr
MPPClose.noNIS:
        MOVEA.L   A2,A0
        _DisposPtr
MPPClose.free:
        ST        PortBUse                      ; $FF = the port is free
LAPRTS2:
        RTS

;---------------------------------------------------------------------------------------------------
; WriteSCCList                                                                              $02CC56
;
; Writes a list of values to the registers of SCC channel B. Each word has the value in its high
; byte and the register number in its low byte. A word of 0 ends the list.
;
; In:    A0.L  the list
; Out:   A0.L  the byte after the list
; Uses:  D0, A0, A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
WriteSCCList:
        MOVEA.L   SCCWr,A3
WriteSCCList.next:
        MOVE.W    (A0)+,D0
        BEQ.S     LAPRTS2
        MOVE.B    D0,(A3)                       ; the register number
        ROR.W     #8,D0
        MOVE.B    D0,(A3)                       ; the value
        BRA.S     WriteSCCList.next
SCCCloseList:
        DC.B      $4A,9                         ; reset channel B, interrupts on, no vector
        DC.B      $00,10                        ; NRZ, no loop
        DC.B      $10,0                         ; command: reset the external/status interrupts
        DC.B      $08,15                        ; interrupt only for carrier detect
        DC.B      $01,1                         ; external/status interrupts on
        DC.W      0                             ; the end of the list

;---------------------------------------------------------------------------------------------------
; MPPOpen                                                                                   $02CC72
;
; The Open routine of .MPP. It takes the printer port, allocates the .MPP variables, and starts the
; SCC for LocalTalk. Then it selects a node number, opens its own sockets, and opens .ATP and NBP.
;
; To find a free node number, the routine starts with the number in parameter RAM, or with a random
; one. It sends lapENQ frames to this number: 20 times 32 for a workstation, and 120 times 32 for a
; server. If a node answers, the routine tries a different number.
;
; In:    A0.L  the parameter block. If bit 9 of ioTrap (immediate) is 1, ioMix is valid, and its bit
;              31 asks for a number in the server range
;        A1.L  the device control entry
; Out:   D0.W  0, portInUse, portNotCf, or an error of the Memory Manager
;        ABusVars  the .MPP variables
;        ABusDCE  the device control entry
; Uses:  D0-D4, A0, A2, A3, and what ResErrProc, the protocol handlers, the completion routine of
;        the serial driver and the hook in AtalkHk2 change, but not A1
; Doc:   Inside Macintosh, "The AppleTalk Manager", "Picking a Node Address in the Server Range"
; Doc:   Inside AppleTalk, second edition, appendix B, "AcquireAddress procedure"
; Name:  ours
;---------------------------------------------------------------------------------------------------
MPPOpen:
        BTST      #9,ioTrap(A0)                 ; BTST on memory uses bit 1 of this byte, which is bit 9 of the trap word
        BEQ.S     MPPOpen.workstation           ; not an extended Open call
        TST.B     ioMix(A0)                     ; SrvAdrBit
        BPL.S     MPPOpen.workstation           ; a workstation
        BSET      #7,SPATalkB                   ; node numbers from 128 are for servers. Change the number in parameter RAM to this range
        BRA.S     MPPOpen.rangeSet
MPPOpen.workstation:
        BCLR      #7,SPATalkB
        ; Is the port free, and does the user permit AppleTalk on it?
MPPOpen.rangeSet:
        MOVEQ     #portInUse,D0
        TST.B     PortBUse
        BPL.S     LAPRTS2                       ; bit 7 = 0: in use
        MOVEQ     #portNotCf,D0
        MOVE.B    SPConfig,D1
        ANDI.B    #$F,D1                        ; the low half is for port B: 0 = free, 1 = AppleTalk, 2 = serial
        SUBQ.B    #1,D1
        BGT.S     LAPRTS2                       ; 2 or more: the port is for a different use
        CLR.L     ABusVars
        MOVE.L    #mppVarSizeII,D0
        _NewPtrSysClear
        BNE.S     LAPRTS2
        MOVE.B    #useATalk,PortBUse
        MOVEA.L   A0,A2                         ; A2 = the .MPP variables, all 0
        MOVE.L    A2,ABusVars
        MOVE.L    A1,ABusDCE
        ; If the serial drivers .BOut and .BIn have version 0, remove them from the unit table. A
        ; program then cannot open them. Keep the entries for MPPClose.
        ; The drivers of this ROM have version 3, and they examine the port use before they open.
        ; Thus they stay in the table.
        MOVEA.L   UTableBase,A0
        MOVEA.L   uBOut*4(A0),A3
        MOVE.L    A3,D0
        BEQ.S     MPPOpen.in                    ; no driver
        MOVEA.L   (A3),A3                       ; the entry is a handle
        TST.B     dCtlQueue+1(A3)               ; the version of the driver
        BNE.S     MPPOpen.in                    ; not 0: the driver stays
        MOVE.L    D0,SaveBOutII(A2)
        CLR.L     uBOut*4(A0)
MPPOpen.in:
        MOVEA.L   uBIn*4(A0),A3
        MOVE.L    A3,D0
        BEQ.S     MPPOpen.tables
        MOVEA.L   (A3),A3
        TST.B     dCtlQueue+1(A3)
        BNE.S     MPPOpen.tables
        MOVE.L    D0,SaveBInII(A2)
        CLR.L     uBIn*4(A0)
MPPOpen.tables:
        MOVE.W    #PHs*256+mppSktCountII,NumOfPHs(A2) ; 8 protocol handlers, 14 static sockets
        MOVEQ     #PHs-1,D0
MPPOpen.freeType:
        ST        Protocols(A2,D0.W)
        DBF       D0,MPPOpen.freeType
        LEA       LAPSCCDefaults(PC),A0
        MOVEA.L   VIA,A1
        ADDA.W    #vBufA,A1
        MOVE.L    A1,VAVBufAII(A2)
        MOVE.L    (A0)+,VSTDataII(A2)
        MOVE.W    (A0)+,VSTDataII+4(A2)
        MOVE.W    (A0)+,vSCCEnable(A2)          ; $2300: the SCC has level 4 on this machine
        LEA       VAbortWaitII(A2),A1
        MOVEQ     #10*2,D0                      ; also the byte count for the _BlockMove
        MOVEA.L   ROMBase,A3
        CMPI.B    #$76,ROMVersion(A3)           ; the version of the ROM
        BLT.S     MPPOpen.fixed                 ; earlier than the SE
        MOVEQ     #0,D1
        MOVE.W    TimeDBRA,D1
        DIVU.W    #$64,D1                       ; D1 = the speed
        LEA       LAPTimes(PC),A3
MPPOpen.time:
        MOVE.W    (A3)+,D3                      ; the time in microseconds
        MOVEQ     #0,D2
        MOVE.B    (A3)+,D2                      ; the time that the other instructions use, for a speed of 1
        DIVU.W    D1,D2
        SUB.W     D2,D3
        TST.B     (A3)+                         ; does the loop read the SCC?
        BMI.S     MPPOpen.sccLoop               ; yes
        MULU.W    TimeDBRA,D3
MPPOpen.divide:
        DIVU.W    #$3E8,D3                      ; from microseconds to milliseconds
        SUBQ.W    #1,D3                         ; the DBRA loop operates one time more than its count
        MOVE.W    D3,(A1)+
        SUBQ.W    #2,D0
        BNE.S     MPPOpen.time
        BRA.S     MPPOpen.install
MPPOpen.sccLoop:
        MULU.W    TimeSCCDB,D3
        BRA.S     MPPOpen.divide
MPPOpen.fixed:
        _BlockMove
        ; Install the interrupt handlers of SCC channel B and the VBL task, and start the SCC.
MPPOpen.install:
        MOVE.W    SR,-(SP)
        MOVE.W    #sccLockout,SR
        LEA       Lvl2DT+8,A3                   ; receive
        LEA       SaveVectsII(A2),A1
        LEA       LAPRxInt(PC),A0
        MOVE.L    (A3),(A1)+
        MOVE.L    A0,(A3)+
        LEA       LAPSpecialInt(PC),A0          ; special condition
        MOVE.L    (A3),(A1)+
        MOVE.L    A0,(A3)+
        LEA       LAPExtStsInt(PC),A0           ; external/status
        MOVE.L    ExtStsDT,(A1)
        MOVE.L    A0,ExtStsDT
        LEA       VBLQElII(A2),A0
        MOVE.W    #vType,vblType(A0)
        LEA       VBLHnd(PC),A1
        MOVE.L    A1,vblAddr(A0)
        MOVE.W    #VBL20,vblCount(A0)
        _VInstall
        BSR.W     InitSCCForLAP
        MOVE.W    Ticks+2,RandomSeedII(A2)
        MOVE.W    (SP)+,SR
        ; Select a node number. 0 and $FF are not possible. Bit 7 of SPATalkB gives the range.
        MOVE.B    SPATalkB,D0
MPPOpen.test:
        TST.B     D0
        BEQ.S     MPPOpen.random                ; no number
        CMPI.B    #lapAllNodes,D0
        BNE.S     MPPOpen.try
MPPOpen.random:
        BSR.W     LAPRandom
        BCLR      #7,D0                         ; a workstation: 1 to 127
        TST.B     SPATalkB
        BPL.S     MPPOpen.test
        BSET      #7,D0                         ; a server: 128 to 254
        BRA.S     MPPOpen.test
        ; Try the number. SendLAPFrame sends 32 lapENQ frames each time. If no node answers, it ends
        ; with an error.
MPPOpen.try:
        MOVEQ     #20-1,D4                      ; a workstation
        TST.B     D0
        BPL.S     MPPOpen.tries
        MOVEQ     #120-1,D4                     ; a server: 6 times longer, as in Inside AppleTalk
MPPOpen.tries:
        MOVE.B    D0,(A2)                       ; sysLAPAddr
        CLR.B     fLAPAdrValidII(A2)
        MOVEA.L   SCCWr,A1
        MOVE.B    #6,(A1)                       ; register 6: the address that the receiver accepts
        CLR.B     fAdrInUseII(A2)
        MOVE.B    (A2),(A1)
MPPOpen.pass:
        ST        fSendENQII(A2)
        MOVE.B    (A2),D2
        BSR.W     SendENQ
MPPOpen.wait:
        TST.B     fSendENQII(A2)
        BNE.S     MPPOpen.wait                  ; SendENQ clears this flag when the frames are out
        TST.B     fAdrInUseII(A2)
        BNE.S     MPPOpen.random                ; a different node has the number
        DBF       D4,MPPOpen.pass
        ; The number is ours. Keep it in parameter RAM for the next start.
        MOVE.B    (A2),SPATalkB
        ST        fLAPAdrValidII(A2)
        LEA       SPValid,A0
        MOVEQ     #-1,D0                        ; WriteParam does not read D0 or A0: it always writes all 20 bytes
        _WriteParam
        ; Install the handlers for the 2 DDP types, and the listener for RTMP.
        LEA       ShortDDPHandler(PC),A3
        LEA       Handlers+8*4(A2),A0           ; the end of the table
        MOVE.L    A3,-(A0)
        LEA       LongDDPHandler(PC),A3
        MOVE.L    A3,-(A0)
        LEA       Protocols+8(A2),A0
        MOVE.B    #shortDDP,-(A0)
        MOVE.B    #longDDP,-(A0)
        LEA       RTMPListener(PC),A0
        MOVE.L    A0,SktLstnrII+13*4(A2)
        MOVE.B    #rtmpSkt,SocketNum+13(A2)
        BSR.W     SendRTMPRequest               ; look for a bridge and for our network number
        ; Prepare the block for the echo socket. If there is no memory for it, this node sends no
        ; echo replies.
        MOVE.L    #ebSize,D0
        _NewPtrSysClear
        BNE.S     MPPOpen.noEcho
        MOVE.L    A0,EPBufPtrII(A2)
        MOVEA.L   ABusDCE,A1
        MOVE.W    dCtlRefNum(A1),ioRefNum(A0)
        LEA       csCode(A0),A1
        MOVE.W    #writeDDP,(A1)+
        MOVE.W    #EchoSkt*256,(A1)+            ; socket and checkSumFlag
        LEA       ebWDS(A0),A3
        MOVE.L    A3,(A1)+                      ; wdsPointer
        LEA       ebHeader(A0),A1
        MOVE.L    A1,wdsEntryPtr(A3)
        MOVE.B    #echoType,lapHdSz+ddpType(A1)
        LEA       ebData(A0),A1
        MOVE.L    A1,wdsEntrySz+wdsEntryPtr(A3)
        LEA       EchoListener(PC),A1
        MOVE.L    A1,SktLstnrII+12*4(A2)
        MOVE.B    #EchoSkt,SocketNum+12(A2)
MPPOpen.noEcho:
        LEA       DDPWrite(PC),A0
        MOVE.L    A0,JDDPWriteII(A2)
        LEA       NBPReplyCode(PC),A3
        MOVE.L    A3,LookupPtrII(A2)            ; its socket opens at the first registerName call
        ; Open .ATP and NBP. An error of .ATP has no effect here.
        SUBA.W    #ioQElSize,SP
        LEA       ATPDriverName(PC),A0
        MOVE.L    A0,ioNamePtr(SP)
        MOVEA.L   SP,A0
        CLR.B     ioPermssn(A0)
        _Open
        ADDA.W    #ioQElSize,SP
        MOVEQ     #loadNBP-lookupReply,D3
        BSR.W     StartNBP                      ; no test for an error: without the NBP variables, NBPStart then uses address 0
        TST.W     sysNetNum(A2)
        BNE.S     MPPOpen.done                  ; a bridge gave its number
        BSR.S     SendRTMPRequest               ; send the request again
MPPOpen.done:
        MOVEA.L   ABusDCE,A1
        MOVE.B    #$31,dCtlQueue+1(A1)          ; the version of the driver, 49
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; SendRTMPRequest                                                                           $02CEE2
;
; Asks all bridges for the number of this network. RTMPListener receives the response. The routine
; builds the packet and its WDS on the stack, sends it, and waits until it is out. It does not wait
; for the response.
;
; In:    A2.L  the .MPP variables
; Out:   none
; Uses:  D0-D3, A0, A1, A3, and what the protocol handlers, the completion routine of the serial
;        driver and the hook in AtalkHk2 change
; Name:  ours
;---------------------------------------------------------------------------------------------------
SendRTMPRequest:
        ; Push the packet from its end to its start. First comes the WDS: one buffer of 9 bytes.
        CLR.W     -(SP)                         ; the end of the WDS
        SUBQ.W    #4,SP                         ; space for the address of the buffer
        MOVE.W    #lapHdSz+ddphSzShort+1,-(SP)
        MOVEA.L   SP,A1
        MOVE.W    #rtmpPlus*256+getNetInfo,-(SP) ; the DDP type and the RTMP function
        MOVE.W    #rtmpSkt*256+rtmpSkt,-(SP)    ; the destination and the source socket
        MOVE.W    #ddphSzShort+1,-(SP)          ; the DDP length
        MOVE.W    #shortDDP,-(SP)               ; 0 for lapSrcAdr, and the LAP type
        ST        D2                            ; the destination: all nodes
        MOVE.W    D2,-(SP)
        LEA       1(SP),A3                      ; the packet starts at the second byte of this word
        MOVE.L    A3,lapHdSz+ddphSzShort+1+wdsEntryPtr(A3) ; the address in the WDS, which is after the packet
        BSR.S     WriteLAPWait
SendRTMPRequest.wait:
        TST.B     fSendENQII(A2)
        BEQ.S     SendRTMPRequest.wait          ; the packet is not out
        ADDA.W    #18,SP                        ; remove the packet and the WDS
        RTS

;---------------------------------------------------------------------------------------------------
; WriteLAPWait                                                                              $02CF16
;
; Sends a packet and then sets fSendENQII, as a signal to SendRTMPRequest. If the line is busy, the
; BSR goes back to the caller of this routine, and the ST operates in a subsequent interrupt.
;
; In:    the same as WriteLAPPacket
; Out:   fSendENQII  $FF when the packet is out, or after an error
; Uses:  D0-D3, A0, A1, A3, and what the protocol handlers, the completion routine of the serial
;        driver and the hook in AtalkHk2 change
; Name:  ours
;---------------------------------------------------------------------------------------------------
WriteLAPWait:
        BSR.W     WriteLAPPacket
        ST        fSendENQII(A2)
        RTS
ATPDriverName:
        DC.B      4,'.ATP',$20                  ; the name for _Open, and a byte to make the length even

;---------------------------------------------------------------------------------------------------
; SendENQ                                                                                   $02CF26
;
; Sends lapENQ frames to find out if a node number is in use. It clears fSendENQII when it is
; complete. As in WriteLAPWait, this can occur after the return to the caller.
;
; In:    D2.B  the node number
;        A2.L  the .MPP variables, with fSendENQII = $FF
; Out:   fSendENQII  0 when the frames are out
;        fAdrInUseII  $FF if a node answered
; Uses:  D0-D3, A0, A1, A3, and what the protocol handlers, the completion routine of the serial
;        driver and the hook in AtalkHk2 change
; Name:  ours
;---------------------------------------------------------------------------------------------------
SendENQ:
        BSR.W     SendLAPFrame
        CLR.B     fSendENQII(A2)
        RTS

;---------------------------------------------------------------------------------------------------
; InitSCCForLAP                                                                             $02CF30
;
; Starts SCC channel B for LocalTalk: SDLC frames with FM0 code at 230400 bits each second. The
; receive clock comes from the data, through the digital phase-locked loop (DPLL) of the SCC.
;
; There are 2 lists because the .MPP driver on the disk selects the last one by the machine. In
; System 3.2 to 4.3, this driver has one more list, with different clocks and a different value for
; register 5. It uses that list on a Macintosh XL: there the low byte of the ROM version is $FF. The
; ROM has only the list for the other machines. One of the drivers in the ROM of the Classic II
; ($068AA2) has all these values in one list, in the same order.
;
; The manual tells you to select the clocks (register 11) before the mode of the DPLL and before the
; start of the receiver. Here the first list sets the mode and starts the receiver. The second list
; then selects the clocks.
;
; In:    none
; Out:   none
; Uses:  D0, A0, A3
; Doc:   Z85C30 Product Specification (Zilog PS0117), the write registers. SCC User's Manual (Zilog
;        UM010901), "Digital Phase-Locked Loop", "SDLC Initialization"
; Name:  ours
;---------------------------------------------------------------------------------------------------
InitSCCForLAP:
        LEA       InitSCCForLAP.1(PC),A0
        BSR.W     WriteSCCList
        LEA       InitSCCForLAP.2(PC),A0        ; the clocks
        BRA.W     WriteSCCList
InitSCCForLAP.1:
        DC.B      $40,9                         ; reset channel B
        DC.B      $20,4                         ; SDLC, clock times 1
        DC.B      $E0,10                        ; FM0, the check sequence starts with all bits 1
        DC.B      $00,6                         ; the receiver accepts node 0. MPPOpen writes the correct node
        DC.B      $7E,7                         ; the SDLC flag
        DC.B      $06,12                        ; baud rate divider, low byte
        DC.B      $00,13                        ; baud rate divider, high byte
        DC.B      $C0,14                        ; command: DPLL in FM mode
        DC.B      $DD,3                         ; receiver on: 8 bits, look for a flag, check sequence, only our address and $FF
        DC.B      $00,2                         ; interrupt vector
        DC.B      $08,15                        ; external/status interrupt only for carrier detect
        DC.B      $09,1                         ; interrupt at the first byte of a frame, and at external/status changes
        DC.B      $0A,9                         ; interrupts on, no vector
        DC.W      0                             ; the end of the list
InitSCCForLAP.2:
        DC.B      $70,11                        ; receive clock = DPLL, transmit clock = baud rate generator
        DC.B      $21,14                        ; baud rate generator on, command: DPLL looks for the clock
        DC.B      $60,5                         ; 8 bits, transmitter and line driver off
        DC.W      0                             ; the end of the list
LAPSCCDefaults:
        DC.B      5,$60                         ; for VSTDataII: transmitter and line driver off
        DC.B      14,$41                        ; command: forget the missing clock
        DC.B      3,$DD                         ; receiver on
        DC.W      $2300                         ; for vSCCEnable: SR that lets the SCC interrupts (level 4) in
        DC.W      70,20,30,130,125,40,20,57,0,0 ; the fixed loop counts, for a ROM before the SE
        ; The times for the 10 loop counts. The first word is the time in microseconds. The byte
        ; after it is the time that the other instructions use, for a speed of 1. MPPOpen divides it
        ; by the speed of the processor. In the last byte, $FF is for a loop that reads the SCC.
LAPTimes:
        DC.W      102                           ; VAbortWaitII: 102 microseconds
        DC.B      58,0                          ; VAbortWaitII
        DC.W      100                           ; VRTimeoutII: 100 microseconds
        DC.B      0,$FF                         ; VRTimeoutII
        DC.W      200                           ; VSTimeoutII: 200 microseconds
        DC.B      0,$FF                         ; VSTimeoutII
        DC.W      500                           ; VDataTOII: 500 microseconds
        DC.B      0,$FF                         ; VDataTOII
        DC.W      400                           ; VGetXXXII: 400 microseconds
        DC.B      114,$FF                       ; VGetXXXII
        DC.W      70                            ; VXmitOnII: 70 microseconds
        DC.B      44,0                          ; VXmitOnII
        DC.W      30                            ; VRTStoCTSII: 30 microseconds
        DC.B      0,0                           ; VRTStoCTSII
        DC.W      100                           ; VWait100II: 100 microseconds
        DC.B      90,0                          ; VWait100II
        DC.W      60                            ; VFrameWaitII: 60 microseconds
        DC.B      255,0                         ; VFrameWaitII
        DC.W      10                            ; VSyncWaitII: 10 microseconds
        DC.B      64,0                          ; VSyncWaitII
        DC.B      'COPYRIGHT (C) 1986 APPLE COMPUTER INC',0

;---------------------------------------------------------------------------------------------------
; NBPControl                                                                                $02CFCE
;
; The name binding protocol (NBP) and the other Control calls from 250 to 256. MPPOpen calls it with
; code 249 to allocate the NBP variables, and MPPClose with a code below that, to stop the timers of
; all requests.
;
; The code loadNBP has no function, because the NBP code is in the ROM. In the driver that is a
; resource, this code was a different resource (vardefs2.a:120-125).
;
; In:    A0.L  the parameter block
;        A1.L  the second parameter: an entity name or a names table element
;        A2.L  the .MPP variables
;        D1.B  the first parameter
;        D3.W  csCode minus 242
; Out:   for a Control call: the driver completes the call through IODone, but NBPComplete ends a
;        request that has a slot. For code 249: D0.W = 0, or the error of NBPInit
; Uses:  D0-D3, A0, A1, A3, and what the driver, the completion routines, the protocol handlers and
;        the hooks in AtalkHk1 and AtalkHk2 change
; Name:  ours
;---------------------------------------------------------------------------------------------------
NBPControl:
        SUBQ.W    #loadNBP-lookupReply,D3
        BMI.S     NBPControl.close              ; from MPPClose
        ADD.W     D3,D3
        LEA       NBPControl.calls(PC),A3
        ADDA.W    D3,A3
        MOVE.W    (A3),D3
        LEA       NBPControl(PC),A3
        ADDA.W    D3,A3
        MOVE.L    A3,-(SP)
        MOVEA.L   NRVarsII(A2),A3
        RTS                                     ; jump to the code for the call
NBPControl.calls:
        DC.W      NBPInit-NBPControl            ; 249: only from MPPOpen
        DC.W      NBPConfirm-NBPControl         ; 250: confirmName
        DC.W      NBPDoLookup-NBPControl        ; 251: lookupName
        DC.W      NBPRemove-NBPControl          ; 252: removeName
        DC.W      NBPRegister-NBPControl        ; 253: registerName
        DC.W      NBPKill-NBPControl            ; 254: killNBP
        DC.W      NBPNoErr-NBPControl           ; 255: unloadNBP does nothing, because the code is in the ROM
        DC.W      NBPSelfSend-NBPControl        ; 256: setSelfSend
        ; MPPClose: the driver closes. Remove the timers of the 10 request slots.
NBPControl.close:
        MOVEA.L   NRVarsII(A2),A3
        MOVEQ     #nbpSlotCountII-1,D2          ; 10 request slots
NBPControl.slot:
        TST.B     nbpSlotIDs(A3,D2.W)
        BEQ.S     NBPControl.next               ; the slot is free
        MOVE.W    D2,D3
        MULU.W    #nbpSlotSize,D3
        LEA       nbpSlotsII+nbpSlotVBL(A3,D3.W),A0
        _VRemove
NBPControl.next:
        SUBQ.W    #1,D2
        BPL.S     NBPControl.slot
        RTS

;---------------------------------------------------------------------------------------------------
; NBPInit                                                                                   $02D018
;
; Allocates the NBP variables and opens a dynamic socket for the replies to the lookups of this
; node. This is the control code 249 (loadNBP), which only MPPOpen uses, through StartNBP.
;
; In:    A2.L  the .MPP variables
; Out:   D0.W  0, or an error of the Memory Manager or of OpenDDPSocket
;        NRVarsII  the NBP variables, if there is no error
; Uses:  D0-D2, A0, A1, A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
NBPInit:
        MOVE.L    #nbpVarSizeII,D0
        _NewPtrSysClear
        BNE.S     NBPInit.rts
        LEA       NBPReplySkt(PC),A1            ; the listener for LkUpReply packets
        MOVEA.L   JDDPWriteII(A2),A3
        CLR.W     D1                            ; 0 = a dynamic socket
        JSR       ddpOpenVec(A3)                ; DDPOpenVector
        TST.W     D0
        BNE.S     NBPInit.noSocket
        MOVE.B    D1,nbpSktII(A0)
        MOVE.B    #nbpSlotCountII,(A0)          ; the number of slots. NBP does not read it
        MOVE.L    A0,NRVarsII(A2)
NBPInit.rts:
        RTS
NBPInit.noSocket:
        MOVE.W    D0,D1                         ; keep the error
        _DisposPtr
        MOVE.W    D1,D0
        RTS

;---------------------------------------------------------------------------------------------------
; NBPKill                                                                                   $02D04A
;
; The control call killNBP: ends a request that is active. That request gets reqAborted.
;
; In:    A0.L  the parameter block. nKillQEl = the request to end
;        A2.L  the .MPP variables
; Out:   the driver completes the call through IODone with 0, or cbNotFound if the request is not
;        active
; Uses:  D0-D3, A0, A1, A3, and what the driver and the completion routines change
; Name:  ours
;---------------------------------------------------------------------------------------------------
NBPKill:
        ; killNBP: end a request that is active. The other request gets reqAborted.
        MOVEA.L   nKillQEl(A0),A0
        MOVE.W    #reqAborted,D0
        BSR.W     NBPComplete                   ; D0 = 0, or cbNotFound if the request is not active
        BRA.S     NBPIODone

;---------------------------------------------------------------------------------------------------
; NBPSelfSend                                                                               $02D058
;
; The control call setSelfSend: permits packets from this node to itself, or stops them. The program
; gets the old state back.
;
; In:    A0.L  the parameter block. newSelfFlag: not 0 = permit
;        A2.L  the .MPP variables
; Out:   oldSelfFlag  the state before the call. The driver completes the call through IODone
; Uses:  D0, D1, A0, A1, and what the driver and the completion routine change
; Name:  ours
;---------------------------------------------------------------------------------------------------
NBPSelfSend:
        MOVE.B    SelfSendII(A2),oldSelfFlag(A0)
        MOVE.B    newSelfFlag(A0),SelfSendII(A2)
        BRA.S     NBPNoErr

;---------------------------------------------------------------------------------------------------
; NBPConfirm                                                                                $02D066
;
; The control call confirmName: asks one node if it still has a name. NBPStart does the work.
;
; In:    the same as NBPDoLookup
; Out:   the same as NBPDoLookup
; Uses:  D0-D3, A0, A1, A3, and what the driver, the completion routines, the protocol handlers and
;        the hooks in AtalkHk1 and AtalkHk2 change
; Name:  ours
;---------------------------------------------------------------------------------------------------
NBPConfirm:
        BRA.W     NBPStart                      ; confirmName: send a lookup to one node

;---------------------------------------------------------------------------------------------------
; NBPRegister                                                                               $02D06A
;
; The control call registerName: gives this node a name on the network. If verifyFlag is on, NBP
; first looks for the name on the network. If no node answers, NRVBLHnd adds the name to the names
; table.
;
; In:    A0.L  the parameter block
;        A1.L  the new names table element of the program
;        A2.L  the .MPP variables
;        A3.L  the NBP variables
;        D1    the interval byte
; Out:   the driver completes the call through IODone with 0, nbpDuplicate, nbpNISErr or a memory
;        error, or with tooManyReqs. After a lookup starts, NRVBLHnd, NBPReplySkt or NBPKill
;        completes it
; Uses:  D0-D3, A0, A1, A3, and what the driver, the completion routines, the protocol handlers and
;        the hooks in AtalkHk1 and AtalkHk2 change
; Name:  ours
;---------------------------------------------------------------------------------------------------
NBPRegister:
        ; The first name of this node needs the names information socket, which replies to the
        ; lookups of other nodes. Open it at this time.
        MOVE.L    A0,D3                         ; registerName: A1 = the new names table element of the client
        TST.L     LUQElPtrII(A2)                ; is there a block for the names information socket?
        BNE.S     NBPRegister.nisReady          ; yes: the socket is open. In the SE, bit 31 of LookupPtr tells this
        MOVE.L    #LUQElSize,D0
        _NewPtrSysClear
        BNE.S     NBPRegister.error
        ADDA.W    #csCode,A0
        MOVE.L    A0,LUQElPtrII(A2)
        MOVEM.L   D1/A1/A3,-(SP)
        MOVEQ     #nis,D1
        MOVEA.L   LookupPtrII(A2),A1
        ADDQ.W    #4,A1                         ; entry 3 of this code, the listener
        MOVEA.L   JDDPWriteII(A2),A3
        JSR       ddpOpenVec(A3)                ; DDPOpenVector
        MOVEM.L   (SP)+,D1/A1/A3
        TST.W     D0
        BEQ.S     NBPRegister.nisOpen           ; the socket is open
        CLR.L     LUQElPtrII(A2)                ; the socket is not open
        ; This error does not release the block. The next registerName call allocates a new one.
        MOVE.W    #nbpNISErr,D0
        BRA.S     NBPRegister.error
NBPRegister.nisOpen:
        MOVEA.L   D3,A0                         ; the parameter block again
NBPRegister.nisReady:
        TST.B     verifyFlag(A0)
        BEQ.S     NBPRegister.add               ; the client does not want a test: add the name
        ; Make sure that the name is new: in the requests that are active, in our names table, and
        ; then on the network.
        ADDA.W    #ntEntity,A1
        BSR.W     NBPRegPending
        BNE.S     NBPRegister.duplicate         ; a request for the same name is active
        BSR.S     FindNTElement
        BEQ.W     NBPStart                      ; not in the table. Send a lookup. The timer task adds the name if no node answers
NBPRegister.duplicate:
        MOVE.W    #nbpDuplicate,D0
NBPRegister.error:
        BRA.S     NBPIODone
NBPRegister.add:
        BSR.S     AddNTElement

;---------------------------------------------------------------------------------------------------
; NBPNoErr                                                                                  $02D0CA
;
; Completes a control call of NBP without an error. NBPIODone completes it with the result in D0.
;
; In:    none
; Out:   the driver completes the call through IODone
; Uses:  D0, D1, A0, A1, and what the driver and the completion routine change
; Name:  ours
;---------------------------------------------------------------------------------------------------
NBPNoErr:
        CLR.W     D0
NBPIODone:
        MOVEA.L   ABusDCE,A1
        MOVEA.L   JIODone,A0
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; AddNTElement                                                                              $02D0D6
;
; Adds an element to the end of the names table, which is a linked list. It gives the element the
; node number and an enumerator. The enumerator makes 2 names on the same socket different. The
; routine uses the first number from 1 that no name on this socket has.
;
; If all 255 numbers are in use, the enumerator is 0, and the routine does not make sure that 0 is
; free.
;
; In:    A1.L  the element, with the socket and the name
;        A2.L  the .MPP variables
; Out:   none
; Uses:  D1, D2, A3
; Doc:   MPW ATalkEqu.a:176-181
; Name:  ours
;---------------------------------------------------------------------------------------------------
AddNTElement:
        CLR.W     D2
        MOVE.B    ntSocket(A1),D1
        MOVE.W    SR,-(SP)
        MOVE.W    #sccLockout,SR                ; NBPSendReply can read the table in an interrupt
AddNTElement.nextEnum:
        ADDQ.W    #1,D2
        LEA       NTQueueHdII(A2),A3
AddNTElement.nextElem:
        TST.L     (A3)
        BEQ.S     AddNTElement.add              ; the end: no name has this number
        MOVEA.L   (A3),A3
        CMP.B     ntSocket(A3),D1
        BNE.S     AddNTElement.nextElem         ; a different socket
        TST.B     D2                            ; is the number above 255?
        BEQ.S     AddNTElement.nextElem         ; yes: accept 0
        CMP.B     ntTuple+tupleEnum(A3),D2
        BEQ.S     AddNTElement.nextEnum         ; in use: try the next number
        BRA.S     AddNTElement.nextElem
AddNTElement.add:
        MOVE.B    (A2),ntTuple+tupleNode(A1)
        MOVE.B    D2,ntTuple+tupleEnum(A1)
        CLR.L     (A1)                          ; ntLink
        MOVE.L    A1,(A3)
        MOVE.W    (SP)+,SR
        RTS

;---------------------------------------------------------------------------------------------------
; NBPRemove                                                                                 $02D110
;
; The control call removeName: removes a name of this node from the names table. The element stays
; with the program.
;
; In:    A1.L  the entity name
;        A2.L  the .MPP variables
; Out:   the driver completes the call through IODone with 0 or nbpNotFound
; Uses:  D0, D1, D3, A0, A1, and what the driver and the completion routine change
; Name:  ours
;---------------------------------------------------------------------------------------------------
NBPRemove:
        MOVE.W    #nbpNotFound,D0
        BSR.S     FindNTElement
        BEQ.S     NBPIODone                     ; not in the names table
        MOVE.W    SR,-(SP)
        MOVE.W    #sccLockout,SR
        LEA       NTQueueHdII(A2),A0
NBPRemove.find:
        CMP.L     (A0),D3
        BEQ.S     NBPRemove.found
        MOVEA.L   (A0),A0
        BRA.S     NBPRemove.find
NBPRemove.found:
        MOVEA.L   D3,A1                         ; A0 = the element before it
        MOVE.L    (A1),(A0)                     ; ntLink
        MOVE.W    (SP)+,SR
        BRA.S     NBPNoErr

;---------------------------------------------------------------------------------------------------
; FindNTElement                                                                             $02D132
;
; Finds a name in the names table of this node. It compares the object and the type.
;
; In:    A1.L  the entity name
;        A2.L  the .MPP variables
; Out:   D3.L  the element, or 0. The Z flag agrees with it
; Uses:  D3
; Name:  ours
;---------------------------------------------------------------------------------------------------
FindNTElement:
        MOVEM.L   D0-D1/A0-A3,-(SP)
        MOVEA.L   A1,A3
        LEA       NTQueueHdII(A2),A2
        MOVEQ     #0,D3
FindNTElement.next:
        TST.L     (A2)
        BEQ.S     FindNTElement.exit            ; the end: not found
        MOVEA.L   (A2),A2
        MOVEA.L   A2,A0
        MOVEA.L   A3,A1                         ; A1 = the name to find. NBPCmpNames changes A0, but not A1
        BSR.S     NBPCmpNames
        BNE.S     FindNTElement.next            ; a different name
        MOVE.L    A2,D3
FindNTElement.exit:
        MOVEM.L   (SP)+,D0-D1/A0-A3             ; MOVEM does not change Z
        RTS

;---------------------------------------------------------------------------------------------------
; NBPCmpNames                                                                               $02D154
;
; Compares the object and the type of 2 entity names. It does not compare the zones.
;
; An entity name has 3 Pascal strings, one after the other: object, type and zone. The routine
; compares the first 2 in one step, with their length bytes. Thus names with different lengths are
; not equal.
;
; In:    A0.L  a names table element
;        A1.L  an entity name
; Out:   D0.W  0 if the names are equal. The Z flag agrees with it
; Uses:  D0, D1, A0
; Name:  ours
;---------------------------------------------------------------------------------------------------
NBPCmpNames:
        CLR.W     D0                            ; D0 = length of the object
        MOVE.B    (A1),D0
        ADD.B     1(A1,D0.W),D0                 ; add the length of the type
        ADDQ.W    #2,D0                         ; and the 2 length bytes
        MOVE.W    D0,D1                         ; the same length for the 2 strings, in the 2 words of D0
        SWAP      D0
        MOVE.W    D1,D0
        ADDA.W    #ntEntity,A0                  ; the name in the element
        _CmpString                              ; the trap ignores the case of letters
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; NBPRegPending                                                                             $02D16E
;
; Finds out if a registerName request for the same name is active. Such a name is not in the names
; table, because NBP must first examine if a different node has it.
;
; In:    A1.L  an entity name
;        A3.L  the NBP variables
; Out:   D3.W  -1 if there is such a request, 0 if not. The Z flag agrees with it
; Uses:  D3
; Name:  ours
;---------------------------------------------------------------------------------------------------
NBPRegPending:
        MOVEM.L   D0-D2/A0-A1,-(SP)
        MOVEQ     #0,D3                         ; no request found
        MOVEQ     #nbpSlotCountII-1,D2          ; the last of 10 slots
NBPRegPending.scan:
        TST.B     nbpSlotIDs(A3,D2.W)           ; is the slot in use?
        DBNE      D2,NBPRegPending.scan         ; no: examine the one before it
        BEQ.S     NBPRegPending.done            ; no more slots
        MOVE.W    D2,D1
        MULU.W    #nbpSlotSize,D1
        MOVEA.L   nbpSlotsII(A3,D1.W),A0
        CMPI.W    #registerName,csCode(A0)
        BNE.S     NBPRegPending.next            ; a different call
        MOVEA.L   ntQElPtr(A0),A0               ; the names table element that the request wants to add
        MOVE.L    A1,-(SP)                      ; NBPCmpNames does not change A1. Thus this is not necessary
        BSR.S     NBPCmpNames
        MOVEA.L   (SP)+,A1
        BNE.S     NBPRegPending.next            ; a different name
        MOVEQ     #-1,D3                        ; found
NBPRegPending.done:
        MOVEM.L   (SP)+,D0-D2/A0-A1
        TST.W     D3                            ; the flags for the caller
        RTS
NBPRegPending.next:
        SUBQ.W    #1,D2
        BMI.S     NBPRegPending.done
        BRA.S     NBPRegPending.scan

;---------------------------------------------------------------------------------------------------
; NBPDoLookup                                                                               $02D1AE
;
; The control call lookupName: finds names on the network that agree with a name, and puts them
; into the buffer of the program. The calls confirmName and registerName start at NBPStart, which
; does the common work.
;
; NBPStart gives the request a slot with an ID and a timer, and sends the first packet. Then it
; removes the request from the queue of the driver, and starts the next call that waits. NBPReplySkt
; gets the answers, and NRVBLHnd sends the packet again.
;
; In:    A0.L  the parameter block
;        A1.L  the entity name
;        A2.L  the .MPP variables
;        A3.L  the NBP variables
;        D1.B  the interval, in units of 8 ticks
; Out:   D0.L  0. If all slots are in use, the driver completes the call with tooManyReqs
; Uses:  D0-D3, A0, A1, A3, and what the driver, the completion routines, the protocol handlers and
;        the hooks in AtalkHk1 and AtalkHk2 change
; Name:  ours
;---------------------------------------------------------------------------------------------------
NBPDoLookup:
        CLR.W     numGotten(A0)                 ; the call lookupName: the count of names starts at 0
NBPStart:
        ; A slot is necessary for each of the 3 calls. It has the request and the timer that sends
        ; the packet again.
        MOVE.W    #tooManyReqs,D0               ; the error, if all slots are in use
        MOVEQ     #nbpSlotCountII-1,D2          ; the last of 10 request slots
NBPDoLookup.findFree:
        TST.B     nbpSlotIDs(A3,D2.W)           ; 0: the slot is free
        DBEQ      D2,NBPDoLookup.findFree
        BNE.W     NBPIODone                     ; no free slot: error
NBPDoLookup.newID:
        ADDQ.B    #1,nbpLastIDII(A3)            ; each request has an ID. Each LkUpReply packet has the same ID
        BEQ.S     NBPDoLookup.newID             ; not 0, because 0 is a free slot
        ; Write the ID and the request together. If a packet comes between the 2 writes, NBPReplySkt
        ; finds a bad pointer.
        MOVE.W    SR,-(SP)                      ; no interrupts
        MOVE.W    #sccLockout,SR
        MOVE.B    nbpLastIDII(A3),nbpSlotIDs(A3,D2.W) ; the slot is in use
        MULU.W    #nbpSlotSize,D2               ; D2 = offset of the slot
        LEA       nbpSlotsII(A3,D2.W),A2
        MOVE.L    A0,(A2)+                      ; the parameter block of the request
        MOVE.W    (SP)+,SR
        ; Install a VBL task. It sends the packet again after each interval.
        MOVEA.L   A2,A0                         ; A0 = the VBL task in the slot
        ADDQ.W    #4,A2                         ; to its type
        MOVE.W    #vType,(A2)+
        PEA       NRVBLHnd(PC)
        MOVE.L    (SP)+,(A2)+                   ; vblAddr. The PEA gives the address for each location of the code
        LSL.W     #3,D1                         ; D1 = interval byte of the request. Its unit is 8 ticks
        ; The high bits of D1 have unknown data, thus a mask is necessary. The largest interval is
        ; 255 * 8 = 2040, but the mask has only 10 bits. For an interval of 128 or more, the first
        ; wait is thus 1024 ticks too short. With an interval of 128 it is 0, and the VBL Manager
        ; then waits 65536 ticks. NRVBLHnd calculates the next waits correctly.
        ; Apple's patch for the _VInstall of this ROM sets the count to 1 for lookupName
        ; (PatchIIROM.a:1013-1020). Thus only confirmName and registerName have this fault there.
        ANDI.W    #$3FF,D1                      ; a fault: this mask is one bit too small
        MOVE.W    D1,(A2)+                      ; vblCount
        _VInstall
        ; Send the first packet. The write routine removes this return address from the stack. If
        ; the line is busy, it returns one level higher. When the packet is out, it jumps back to
        ; this location, in an interrupt if the line was busy.
        MOVEA.L   ABusVars,A2
        BSR.S     NBPBuildWDS                   ; A1 = the entity name. D1 gets the number of the NBP socket
        LEA       nbpWDSII(A3),A1
        MOVEA.L   JDDPWriteII(A2),A0
        CLR.B     D3                            ; no checksum
        JSR       (A0)
        ; An error: the request is active, but ioLink and ioNamePtr do not have the free space of
        ;           the buffer before the end of this block. If a LkUpReply packet comes before the
        ;           next 2 instructions stop the interrupts, the packet comes too early. If the high
        ;           word of ioNamePtr is not 0, NBPReplySkt then writes the name to the address in
        ;           ioLink. That is 0 if no other request waits. The patch of
        ;           Apple sends the first packet at the next tick (PatchIIROM.a:957-958, 1013-1020).
        ; The packet is out, or it had an error, which the code ignores. The request waits for
        ; LkUpReply packets, and the driver is not necessary for that. Remove the request from the
        ; driver queue. Then other requests can start.
        MOVE.W    SR,-(SP)
        MOVE.W    #sccLockout,SR
        MOVEA.L   ABusDCE,A1
        BCLR      #drvrActive,dCtlFlags+1(A1)   ; the driver is free
        MOVEA.L   dCtlQHead(A1),A0              ; A0 = this request
        MOVE.L    (A0),dCtlQHead(A1)            ; the next one is first
        BNE.S     NBPDoLookup.removed
        CLR.L     dCtlQTail(A1)                 ; the queue is empty
NBPDoLookup.removed:
        CMPI.W    #lookupName,csCode(A0)
        BNE.S     NBPNextReq                    ; not a lookup
        ; A lookup puts names in the buffer of the caller. The request is not in a queue, thus NBP
        ; can use 2 of its fields again. It keeps the next free byte of the buffer in ioLink, and
        ; the number of free bytes in ioNamePtr.
        MOVE.L    retBuffPtr(A0),(A0)
        MOVE.W    retBuffSize(A0),ioNamePtr(A0)
NBPNextReq:
        MOVE.L    dCtlQHead(A1),D0              ; is there a request that waits?
        BEQ.S     NBPDoLookup.idle              ; no
        MOVEA.L   D0,A0
        MOVEQ     #0,D0
        BSET      #drvrActive,dCtlFlags+1(A1)   ; the driver is in use again
        MOVE.W    (SP)+,SR
        JSR       MPPControl(PC)                ; MPPControl does this request, also if it is a Status call
        MOVEQ     #0,D0
        RTS
NBPDoLookup.idle:
        MOVE.W    (SP)+,SR
        RTS

;---------------------------------------------------------------------------------------------------
; NBPBuildWDS                                                                               $02D25A
;
; Prepares the packet of a request. The packet goes to the names information socket (socket 2) of
; other nodes.
;
; The call and the network select the destination:
;  confirmName: a LkUp packet to the node in the request
;  other calls, no bridge: a LkUp packet to all nodes of this network
;  other calls, with a bridge: a BrRq packet to the bridge. The bridge then sends LkUp packets to
;  all networks of the zone
;
; In:    A1.L  the entity name
;        A2.L  the .MPP variables
;        A3.L  the NBP variables
;        D2.L  offset of the slot from nbpSlotsII
; Out:   D1.B  the number of the socket that NBP sends from
; Uses:  D0-D3, A0, A1
; Name:  ours
;---------------------------------------------------------------------------------------------------
NBPBuildWDS:
        MOVEA.L   nbpSlotsII(A3,D2.W),A0        ; A0 = the request
        DIVU.W    #nbpSlotSize,D2               ; D2 = number of the slot
        MOVE.B    nbpSlotIDs(A3,D2.W),nbpPktII+nbpID(A3)
        MOVEQ     #lkUp*16+1,D3                 ; a LkUp packet with 1 name
        CMPI.W    #confirmName,csCode(A0)
        BNE.S     NBPBuildWDS.broadcast
        MOVE.L    confirmAddr(A0),D2            ; network, node, socket
        LSR.W     #8,D2                         ; D2 = the network in the high word, the node in the low word
        BRA.S     NBPBuildWDS.build
NBPBuildWDS.broadcast:
        MOVEQ     #0,D2                         ; network 0 = this network
        ST        D2                            ; node 255 = all nodes
        MOVE.B    sysABridge(A2),D0             ; the node number of a bridge
        BEQ.S     NBPBuildWDS.build             ; no bridge
        MOVEQ     #brRq*16+1,D3                 ; a BrRq packet with 1 name
        MOVE.B    D0,D2                         ; only to the bridge
        ; Make the write data structure: a list of lengths and addresses, with a length of 0 at its
        ; end. The first part is the space for the headers. The routine that sends writes the first
        ; length.
NBPBuildWDS.build:
        MOVE.L    A1,D0                         ; D0 = the entity name
        LEA       nbpWDSII+wdsEntryPtr(A3),A1
        LEA       nbpHdrII(A3),A0
        MOVE.L    A0,(A1)+
        MOVE.B    #nis,lapHdSz+ddpDstSkt(A0)    ; to the names information socket
        MOVE.B    D2,lapHdSz+ddpDstNode(A0)
        SWAP      D2
        MOVE.W    D2,lapHdSz+ddpDstNet(A0)
        MOVE.B    #nbp,lapHdSz+ddpType(A0)      ; the packet type of NBP
        MOVE.W    #nbpTuple+tupleName,(A1)+     ; part 2: control, ID and address
        LEA       nbpPktII(A3),A0
        MOVE.L    A0,(A1)+
        MOVE.B    D3,(A0)                       ; the function and the number of names
        ADDQ.W    #2,A0                         ; the ID is there
        MOVE.W    sysNetNum(A2),(A0)+           ; the address of this node, for the LkUpReply
        MOVE.B    (A2),(A0)+                    ; the number of this node
        MOVE.B    nbpSktII(A3),D1
        MOVE.B    D1,(A0)                       ; and the socket. The byte after it, the enumerator, is always 0
        ; Part 3 is the entity name of the caller. Its length is the sum of 3 strings and their 3
        ; length bytes.
        MOVEA.L   D0,A0
        CLR.W     D2
        MOVE.B    (A0),D2                       ; the object
        ADD.B     1(A0,D2.W),D2                 ; the type
        ADD.B     2(A0,D2.W),D2                 ; the zone
        ADDQ.B    #3,D2
        MOVE.W    D2,(A1)+
        MOVE.L    A0,(A1)+
        CLR.W     (A1)                          ; the end of the list
        RTS

;---------------------------------------------------------------------------------------------------
; NRVBLHnd                                                                                  $02D2DC
;
; The VBL task of an active request. If the request has more retries, the task sends the packet
; again. If not, the request ends.
;
; The end is different for each call. A lookup is complete with the names that it has. A confirmName
; did not find its name. For registerName, no other node has the name. Then the name is free, and
; NBP adds it to the names table.
;
; A count of 0 in the request gives 256 packets, because the task first subtracts 1 from the byte.
;
; In:    A0.L  the VBL task in a slot
; Uses:  D0-D3, A0-A3, and what the driver, the completion routines, the protocol handlers and the
;        hooks in AtalkHk1 and AtalkHk2 change
; Name:  Apple, PatchSEROM.a:1032
;---------------------------------------------------------------------------------------------------
NRVBLHnd:
        MOVEA.L   ABusVars,A2
        MOVEA.L   ABusDCE,A3
        LEA       -nbpSlotVBL(A0),A1            ; A1 = the slot
        MOVE.L    A1,D2
        MOVEA.L   (A1),A1                       ; A1 = the request
        SUBQ.B    #1,count(A1)                  ; one retry less
        BEQ.S     NRVBLHnd.lastTime             ; that was the last
        BSET      #drvrActive,dCtlFlags+1(A3)   ; mark the driver as busy
        BEQ.S     NRVBLHnd.resend               ; it was free
        ; The driver does other work. Try again at the next tick, and do not count this time.
NRVBLHnd.busy:
        MOVE.W    #1,vblCount(A0)
        ADDQ.B    #1,count(A1)
        RTS
NRVBLHnd.resend:
        MOVEA.L   NRVarsII(A2),A3
        CLR.W     D0
        MOVE.B    interval(A1),D0
        LSL.W     #3,D0                         ; the unit is 8 ticks
        MOVE.W    D0,vblCount(A0)
        MOVE.W    csCode(A1),D3
        MOVEA.L   entityPtr(A1),A1
        CMPI.W    #registerName,D3
        BNE.S     NRVBLHnd.name                 ; the pointer is to an entity name
        ADDA.W    #ntEntity,A1                  ; the pointer is to a names table element
NRVBLHnd.name:
        LEA       nbpSlotsII(A3),A0
        SUB.L     A0,D2                         ; D2 = offset of the slot
        EXT.L     D2
        BSR.W     NBPBuildWDS
        LEA       nbpWDSII(A3),A1
        MOVEA.L   JDDPWriteII(A2),A0
        CLR.B     D3                            ; no checksum
        JSR       (A0)
        MOVE.W    SR,-(SP)
        MOVE.W    #sccLockout,SR
        MOVEA.L   ABusDCE,A1
        BCLR      #drvrActive,dCtlFlags+1(A1)   ; the driver is free again
        BRA.W     NBPNextReq                    ; start a request that came during this time
        ; No more retries. If the request is in the driver queue, its first packet is
        ; not fully out. Then wait one more tick.
NRVBLHnd.lastTime:
        BTST      #drvrActive,dCtlFlags+1(A3)
        BEQ.S     NRVBLHnd.timeOut              ; the driver is free
        CMPA.L    dCtlQHead(A3),A1              ; is this request in the driver queue?
        BEQ.S     NRVBLHnd.busy                 ; yes
NRVBLHnd.timeOut:
        MOVEA.L   NRVarsII(A2),A3
        MOVE.W    csCode(A1),D0
        MOVEA.L   A1,A0
        MOVEA.L   ntQElPtr(A1),A1
        MOVE.W    SR,-(SP)
        MOVE.W    #sccLockout,SR
        TST.W     ioResult(A0)
        BLE.S     NRVBLHnd.exit                 ; the request was complete before this
        CMPI.W    #registerName,D0
        BEQ.S     NRVBLHnd.register
        CMPI.W    #confirmName,D0
        BNE.S     NRVBLHnd.good                 ; a lookup
        MOVE.W    #nbpNoConfirm,D0              ; no node has the name
        BRA.S     NRVBLHnd.complete
NRVBLHnd.register:
        BSR.W     AddNTElement                  ; no node has the name: add it to the names table
NRVBLHnd.good:
        MOVEQ     #0,D0
NRVBLHnd.complete:
        BSR.S     NBPComplete
NRVBLHnd.exit:
        MOVE.W    (SP)+,SR
        RTS
NBPCompleteOK:
        MOVEQ     #0,D0

;---------------------------------------------------------------------------------------------------
; NBPComplete                                                                               $02D39C
;
; Ends an active request: writes its result, stops its timer, makes its slot free and calls its
; completion routine. The killNBP call also uses this routine.
;
; In:    D0.W  the result for the request
;        A0.L  the parameter block of the request
;        A2.L  the .MPP variables
; Out:   D0.W  0, or cbNotFound if the request is not active
; Uses:  D0-D3, A1, A3, and what the completion routine changes
; Name:  ours
;---------------------------------------------------------------------------------------------------
NBPComplete:
        MOVEA.L   NRVarsII(A2),A3
        MOVEQ     #nbpSlotCountII-1,D2          ; the last of 10 request slots
NBPComplete.scan:
        TST.B     nbpSlotIDs(A3,D2.W)
        DBNE      D2,NBPComplete.scan
        BEQ.S     NBPComplete.notFound          ; no more slots
        MOVE.W    D2,D3
        MULU.W    #nbpSlotSize,D3
        MOVE.L    nbpSlotsII(A3,D3.W),D1
        SUB.L     A0,D1
        AND.L     Lo3Bytes,D1                   ; compare only 24 bits. The high byte of an address can have flags
        BNE.S     NBPComplete.next              ; a different request
        MOVE.W    D0,ioResult(A0)               ; the caller can wait for this
        LEA       nbpSlotsII+nbpSlotVBL(A3,D3.W),A1 ; A1 = the VBL task
        TST.W     vblCount(A1)
        BEQ.S     NBPComplete.free              ; 0: a call from the task, and VBLInt removes it
        ; A fault: the count is also 0 until the first tick after an interval of 0 or 128
        ; (see NBPDoLookup). If the request ends in this time, its task stays in the VBL queue.
        EXG       A0,A1
        MOVE.W    D0,D1                         ; keep the result
        _VRemove
        MOVE.W    D1,D0
        MOVEA.L   A1,A0                         ; A0 = the request again
NBPComplete.free:
        CLR.B     nbpSlotIDs(A3,D2.W)
        ; An error: NRVBLHnd can call this routine. Its VBL task is then in the queue until it
        ;           returns, but the slot is free. If the completion routine starts a new lookup,
        ;           NBPStart uses the same slot, if no slot after it is free. It installs the
        ;           same task again. The routine
        ;           Enqueue clears its link. If the task is the last one, its link points to the
        ;           same task, and the VBL interrupt does not end. Apple's patch does not install a
        ;           task that is in the queue (PatchIIROM.a:956, 1023-1033).
        MOVE.L    ioCompletion(A0),D1
        BEQ.S     NBPComplete.ok                ; no completion routine
        MOVEA.L   D1,A1
        TST.W     D0                            ; it gets the result in D0 and in the flags
        JSR       (A1)
NBPComplete.ok:
        MOVEQ     #0,D0
        RTS
NBPComplete.next:
        SUBQ.W    #1,D2
        BPL.S     NBPComplete.scan
NBPComplete.notFound:
        MOVE.W    #cbNotFound,D0
        RTS
NBPReplyOther:
        ; This is a part of NBPReplySkt, for confirmName and registerName.
        MOVE.L    A5,D2                         ; ReadRest changes A5. Keep the request in D2
        CMPI.W    #registerName,csCode(A5)
        BEQ.S     NBPComplete.register
        MOVEQ     #4,D3                         ; read the address: network, node and socket
        JSR       rhReadRest(A4)
        BNE.S     NBPSktRTS                     ; a bad packet
        MOVE.B    -(A3),D0                      ; the last byte is the socket
        MOVEA.L   NRVarsII(A2),A3
        MOVEA.L   D2,A0
        MOVE.B    D0,newSocket(A0)
        CMP.B     confirmAddr+3(A0),D0          ; is it the socket that the caller gave?
        BEQ.S     NBPCompleteOK                 ; yes: the name is correct
        MOVE.W    #nbpConfDiff,D0               ; the name is there, but it has a different socket
        BRA.W     NBPComplete
NBPComplete.register:
        JSR       rhReadRest(A4)                ; ReadRest. D3 is 0 after the first read: ignore the packet
        BNE.S     NBPSktRTS                     ; a bad packet
        MOVEA.L   D2,A0
        MOVE.W    #nbpDuplicate,D0              ; a different node has this name
        BRA.W     NBPComplete
NBPSktRTS:
        RTS
NBPSkipPkt:
        CLR.W     D3                            ; ReadRest with length 0: ignore the packet
        JMP       rhReadRest(A4)

;---------------------------------------------------------------------------------------------------
; NBPReplySkt                                                                               $02D438
;
; The socket listener for LkUpReply packets. MPP calls it in an interrupt, when it receives a packet
; for the socket of NBP. If setSelfSend is on, SendLAPFrame also calls it directly.
;
; The ID in the packet gives the request. For a lookup, the routine adds the new names to the buffer
; of the caller. NBP can send a lookup more than one time, thus the same name can come again. The
; routine compares the address of each new name with those in the buffer, and removes a name that is
; there. The request ends when there are sufficient names or when no byte of the buffer is free. If
; a name does not fit and some bytes stay free, the request continues.
;
; A full buffer gives no error. The .MPP driver in this ROM does not use the code nbpBuffOvr.
;
; For other calls the routine does not examine the function code in the packet.
;
; In:    A2.L  the .MPP variables
;        A3.L  address after the packet header, where the first bytes can go
;        A4.L  the routine ReadPacket. ReadRest is at A4+2
;        A0, A1  the same as for each socket listener (see ShortDDPHandler)
;        D1.W  number of bytes that remain in the packet
; Uses:  D0-D3, A0, A1, A3-A5, and what the completion routines of the program and of the serial
;        driver change
; Name:  ours
; Doc:   Inside Macintosh: Networking, "Using Registers and Packet Headers" (ReadPacket and
;        ReadRest)
;---------------------------------------------------------------------------------------------------
NBPReplySkt:
        MOVEQ     #2,D3                         ; the function with the count, and the ID
        JSR       (A4)                          ; ReadPacket
        BNE.S     NBPSktRTS                     ; a bad packet
        MOVEA.L   NRVarsII(A2),A5
        LEA       nbpSlotsII(A5),A5             ; the end of the ID bytes
        MOVEQ     #nbpSlotCountII-1,D2          ; the last of 10 request slots
        MOVE.B    -(A3),D0                      ; D0 = the ID
        BEQ.S     NBPSkipPkt                    ; 0 is not an ID
NBPReplySkt.findID:
        CMP.B     -(A5),D0
        DBEQ      D2,NBPReplySkt.findID
        BNE.S     NBPSkipPkt                    ; no active request has this ID
        SUBA.W    D2,A5                         ; back to the first ID byte
        MULU.W    #nbpSlotSize,D2
        ADDA.W    #nbpSlotsII-nbpSlotIDs,A5     ; to the first slot
        MOVEA.L   0(A5,D2.W),A5                 ; A5 = the request
        MOVE.B    -(A3),D2                      ; D2 = the function and the count
        CMPI.W    #lookupName,csCode(A5)
        BNE.S     NBPReplyOther                 ; confirmName or registerName
        ; Read the names directly into the buffer, after the names that are there.
        MOVEA.L   (A5),A3                       ; ioLink: the next free byte
        MOVE.W    ioNamePtr(A5),D3              ; the number of free bytes
        MOVE.L    A5,-(SP)                      ; ReadRest changes A5
        JSR       rhReadRest(A4)
        MOVEA.L   (SP)+,A1
        BNE.S     NBPSktRTS                     ; a bad packet
        SUBI.B    #lkUpReply*16,D2              ; D2 = the number of names in the packet
        BLE.S     NBPSktRTS                     ; no name, or a different function
        CMPI.B    #tupleMax,D2
        BGT.S     NBPSktRTS                     ; a different function
        MOVE.L    A3,D1                         ; D1 = the end of the new data
        MOVEA.L   NRVarsII(A2),A3
        CLR.W     D0
        TST.W     D3                            ; D3 is less than 0 if the packet was too long for the buffer
        BPL.S     NBPReplySkt.compare           ; all the names are in the buffer
        ; The last name is not complete. Count those that are complete.
        CLR.W     D2
        MOVEA.L   (A1),A0                       ; the start of the new data
NBPReplySkt.count:
        ADDQ.W    #tupleAddrSz,A0               ; to the object
        CMP.L     A0,D1
        BLE.S     NBPReplySkt.counted
        MOVE.B    (A0)+,D0
        ADDA.W    D0,A0                         ; to the type
        CMP.L     A0,D1
        BLE.S     NBPReplySkt.counted
        MOVE.B    (A0)+,D0
        ADDA.W    D0,A0                         ; to the zone
        CMP.L     A0,D1
        BLE.S     NBPReplySkt.counted
        MOVE.B    (A0)+,D0
        ADDA.W    D0,A0                         ; to the next name
        CMP.L     A0,D1
        BLT.S     NBPReplySkt.counted           ; this name is not complete
        ADDQ.W    #1,D2
        BRA.S     NBPReplySkt.count
NBPReplySkt.counted:
        TST.W     D2
        BEQ.W     NBPSktRTS                     ; not one: ignore the packet. The request continues
        ; Compare each new name with the initial names. A5 = the new name. A6 = where the next good
        ; name goes. A4 = the initial name.
NBPReplySkt.compare:
        MOVEM.L   A2/A4-A6,-(SP)
        CLR.W     D1                            ; D1 = number of good names
        MOVE.L    retBuffPtr(A1),D3
        MOVEA.L   (A1),A5
        MOVEA.L   A5,A6
NBPReplySkt.nextNew:
        MOVEA.L   D3,A4
NBPReplySkt.nextOld:
        CMPA.L    (A1),A4                       ; the end of the initial names?
        BEQ.S     NBPReplySkt.isNew             ; yes: this name is new
        MOVEA.L   A4,A0
        MOVEA.L   A5,A2
        CMPM.B    (A0)+,(A2)+                   ; the network, 2 bytes
        BNE.S     NBPReplySkt.differ
        CMPM.B    (A0)+,(A2)+
        BNE.S     NBPReplySkt.differ
        CMPM.B    (A0)+,(A2)+                   ; the node
        BNE.S     NBPReplySkt.differ
        CMPM.B    (A0)+,(A2)+                   ; the socket
        BNE.S     NBPReplySkt.differ
        CMPM.B    (A0)+,(A2)+                   ; the enumerator
        BEQ.S     NBPReplySkt.duplicate         ; the same address: the buffer has this name
NBPReplySkt.differ:
        ADDQ.W    #tupleAddrSz,A4
        MOVE.B    (A4),D0                       ; go to the next initial name: add its 3 strings
        ADD.B     1(A4,D0.W),D0
        ADD.B     2(A4,D0.W),D0
        ADDQ.W    #3,D0                         ; and the 3 length bytes
        ADDA.W    D0,A4
        BRA.S     NBPReplySkt.nextOld
NBPReplySkt.isNew:
        MOVE.B    tupleName(A5),D0
        ADD.B     tupleName+1(A5,D0.W),D0
        ADD.B     tupleName+2(A5,D0.W),D0
        ADDQ.W    #tupleAddrSz+3,D0             ; D0 = size of the new name with its address
        MOVEA.L   A5,A0
        ADDA.W    D0,A5                         ; A5 = the next new name
        CMPA.L    A0,A6                         ; is there a gap before this name?
        BEQ.S     NBPReplySkt.noGap             ; no
        ; A bug: A1 is the request, and this MOVEA replaces it with the free space. There is free
        ; space after a name that the buffer has. The code after this then reads the name bytes at
        ; A1 as the end of the names and as the fields of the request. It also writes the new end
        ; into them. The request keeps its old end and its old number of names, thus the new name
        ; is lost. After a packet from the line, the high word of D0 is $FFFF (from ReadPacket).
        ; Thus _BlockMove gets a negative size and does not copy the name.
        MOVEA.L   A6,A1                         ; A1 = the free space
        ADDA.W    D0,A6
        _BlockMove
        BRA.S     NBPReplySkt.keep
NBPReplySkt.noGap:
        MOVEA.L   A5,A6
NBPReplySkt.keep:
        ADDQ.W    #1,D1
NBPReplySkt.nextName:
        SUBQ.B    #1,D2
        BNE.S     NBPReplySkt.nextNew
        ; Write the new end and the number of names.
        MOVE.L    A6,(A1)
        SUBA.L    retBuffPtr(A1),A6             ; A6 = number of bytes in use
        MOVE.W    retBuffSize(A1),D0
        SUB.W     A6,D0                         ; D0 = number of free bytes
        MOVEM.L   (SP)+,A2/A4-A6
        MOVEA.L   A1,A0                         ; A0 = the request, for NBPCompleteOK
        ADD.W     numGotten(A1),D1
        MOVE.W    D1,numGotten(A1)
        CMP.W     maxToGet(A1),D1
        BPL.S     NBPReplySkt.enough            ; sufficient names
        MOVE.W    D0,ioNamePtr(A1)
        BNE.S     NBPReplySkt.wait              ; the buffer is not full: wait for more names
        ; The request is complete. But if it is still in the driver queue, its packet is not fully
        ; out. Then it stays active. A later packet or the timer ends it.
NBPReplySkt.enough:
        MOVEA.L   ABusDCE,A3
        BTST      #drvrActive,dCtlFlags+1(A3)
        BEQ.W     NBPCompleteOK
        CMPA.L    dCtlQHead(A3),A1
        BNE.W     NBPCompleteOK
NBPReplySkt.wait:
        RTS
NBPReplySkt.duplicate:
        ADDQ.W    #tupleAddrSz,A5               ; go to the next new name. This one becomes a gap
        MOVE.B    (A5),D0
        ADD.B     1(A5,D0.W),D0
        ADD.B     2(A5,D0.W),D0
        ADDQ.W    #3,D0
        ADDA.W    D0,A5
        BRA.S     NBPReplySkt.nextName

;---------------------------------------------------------------------------------------------------
; NBPReplyCode                                                                              $02D574
;
; The first of 3 entries of the code that answers the lookups of other nodes. LookupPtrII ($2A4) in
; the .MPP variables has the address of this code.
;
;  +0: NBPSendReply, the control call lookupReply.
;  +2: NBPPurgeNames, for a control call with a negative csCode.
;  +4: NISListener, the routine for packets to socket 2.
;
; Uses:  D0-D3, A0, A1, A3, and what the driver, the completion routines, the protocol handlers and
;        the hook in AtalkHk2 change
; Name:  ours
;---------------------------------------------------------------------------------------------------
NBPReplyCode:
        BRA.S     NBPReplyJump

;---------------------------------------------------------------------------------------------------
; NBPPurgeEntry                                                                             $02D576
;
; Entry 2 of NBPReplyCode.
;
; Uses:  D1, A0, A1, A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
NBPPurgeEntry:
        BRA.S     NBPPurgeNames

;---------------------------------------------------------------------------------------------------
; NISListener                                                                               $02D578
;
; The socket listener for the names information socket. MPP calls it in an interrupt, when a
; node looks for a name. If setSelfSend is on, SendLAPFrame also calls it directly.
;
; There is not sufficient time in the interrupt to examine the names table. Thus the routine reads
; the packet into a parameter block of .MPP. It then sends this block to .MPP, as an asynchronous
; control call lookupReply. There is only one such block. While it is in use, the routine ignores
; each new packet. The other node usually sends its lookup again.
;
; The routine does not examine the function code of the packet.
;
; NBPPurgeNames and NBPSendReply, the other 2 parts of this code, are also in this block.
; NBPReplyCode has the branches to them.
;
; In:    A2.L  the .MPP variables
;        A4.L  the routine ReadPacket. ReadRest is at A4+2
;        A0, A1, D1  the same as for each socket listener (see ShortDDPHandler)
; Out:   none
; Uses:  D0, D1, D3, A0, A1, A3-A5, and what the completion routine of the serial driver changes,
;        but not D2, A2 and A6
; Name:  ours
;---------------------------------------------------------------------------------------------------
NISListener:
        MOVEA.L   LUQElPtrII(A2),A3             ; A3 = csCode of the block
        TST.W     (A3)+                         ; not 0: the block is in use
        BNE.S     NISListener.busy
        MOVEQ     #LUQElSize-csParam,D3         ; the space in the block
        JSR       rhReadRest(A4)                ; ReadRest. The packet goes into csParam
        BNE.S     NISListener.exit              ; a bad packet
        MOVEA.L   LUQElPtrII(A2),A0
        TST.B     SelfSendII(A2)
        BNE.S     NISListener.reply             ; reply also to the lookups of this node
        MOVE.B    2+nbpTuple+tupleNode(A0),D0   ; the node that looks for the name
        CMP.B     (A2),D0                       ; is it this node?
        BNE.S     NISListener.reply             ; no
        MOVE.W    2+nbpTuple+tupleNet(A0),D0
        CMP.W     sysNetNum(A2),D0
        BEQ.S     NISListener.exit              ; a lookup from this node: ignore it
NISListener.reply:
        MOVE.W    #lookupReply,(A0)             ; csCode. The block is in use
        SUBA.W    #csCode,A0                    ; A0 = start of the block
        LEA       NBPReplyDone(PC),A1           ; it makes the block free again
        MOVE.L    A1,ioCompletion(A0)
        MOVEA.L   ABusDCE,A1
        MOVE.W    dCtlRefNum(A1),ioRefNum(A0)
        _Control  +$400                         ; asynchronous
NISListener.exit:
        RTS
NISListener.busy:
        CLR.W     D3                            ; ReadRest with length 0: ignore the packet
        JMP       rhReadRest(A4)
NBPReplyJump:
        BRA.S     NBPSendReply
NBPPurgeNames:
        ; NBPPurgeNames removes each element between the end of the system heap and BufPtr from
        ; the names table. The application heap, the stack and the globals of the program are there.
        ; When a program ends, its heap becomes empty, and such an element is not correct after
        ; that. In: A2.L = the .MPP variables. It changes D1, A0, A1 and A3.
        LEA       NTQueueHdII(A2),A3            ; A3 = the link before the element
        MOVEA.L   SysZone,A0                    ; its first long, bkLim, is the end of the system heap
NISListener.next:
        MOVE.L    (A3),D1
        BEQ.S     NISListener.purged            ; the end of the table
        AND.L     Lo3Bytes,D1                   ; remove the flags in the high byte
        MOVEA.L   D1,A1
        CMPA.L    (A0),A1                       ; in the system heap?
        BCS.S     NISListener.keep              ; yes: keep it
        CMPA.L    BufPtr,A1                     ; above the application memory?
        BCC.S     NISListener.keep              ; yes: keep it
        MOVE.L    (A1),(A3)                     ; remove the element from the list
        BRA.S     NISListener.next
NISListener.keep:
        MOVEA.L   A1,A3
        BRA.S     NISListener.next
NISListener.purged:
        RTS
NBPSendReply:
        ; NBPSendReply is the control call lookupReply. .MPP sends it to itself, from NISListener.
        ; The routine finds all names in the names table that agree with the lookup, and sends their
        ; addresses back in one or more LkUpReply packets.
        ; A name can have "=" for the object or the type, which agrees with all strings. The routine
        ; examines only the first letter. Thus "=ABC" also agrees with all strings. It does not
        ; compare the zones.
        ; The parameter block also has the headers and the write data structure of the packet. They
        ; go on top of the lookup, because the routine uses each part of it before that.
        ; In: A0.L = the parameter block, with the packet of the lookup from csParam. A2.L = the
        ;     .MPP variables. The routine ends at jIODone. It changes D0-D3, A0, A1 and A3, and what
        ;     the driver, the completion routines, the protocol handlers and the hook in AtalkHk2
        ;     change.
        MOVE.L    NTQueueHdII(A2),D2            ; D2 = the first element
        BEQ.W     NISListener.ioDone            ; no names
        MOVE.W    SR,-(SP)
        MOVE.W    vSCCEnable(A2),SR             ; let the serial ports interrupt
        MOVEM.L   A2/A4-A5,-(SP)
        MOVEA.L   A0,A4                         ; A4 = the parameter block
        ; Get the address of the string compare routine. The loop then calls it directly, without
        ; the time of the trap dispatcher.
        MOVE.W    NBPCmpTrap(PC),D0
        _GetTrapAddress
        MOVEA.L   A0,A2                         ; A2 = the compare routine
        CLR.W     D3                            ; D3 = number of names that agree
        ; Compare each name in the table with the lookup. The address of each name that agrees goes
        ; on the stack.
NISListener.nextName:
        MOVEA.L   D2,A3
        ADDA.W    #ntEntity,A3                  ; A3 = the name in the table
        LEA       csParam+nbpTuple+tupleName(A4),A5 ; A5 = the name in the lookup
        MOVEA.L   A3,A1
        MOVEA.L   A5,A0
        CMPI.B    #equals,1(A5)
        BEQ.S     NISListener.type              ; "=": all objects
        BSR.W     NBPCmpStr                     ; compare the objects
        BNE.S     NISListener.differs           ; different
NISListener.type:
        CLR.W     D0                            ; go to the types
        MOVE.B    (A5)+,D0
        ADDA.W    D0,A5
        MOVEA.L   A3,A1
        MOVE.B    (A1)+,D0
        ADDA.W    D0,A1
        MOVEA.L   A5,A0
        CMPI.B    #equals,1(A5)
        BEQ.S     NISListener.agrees            ; "=": all types
        BSR.W     NBPCmpStr
        BNE.S     NISListener.differs           ; different
NISListener.agrees:
        MOVE.L    A3,-(SP)
        ADDQ.W    #1,D3
NISListener.differs:
        MOVE.L    -ntEntity(A3),D2              ; the link
        BNE.S     NISListener.nextName
        TST.W     D3
        BEQ.W     NISListener.done              ; no name agrees: send no packet
        ; Prepare the headers. The packet goes to the address in the lookup.
        LEA       lrHdr(A4),A1
        LEA       csParam+nbpTuple+tupleNet(A4),A5
        MOVE.W    (A5)+,lapHdSz+ddpDstNet(A1)
        MOVE.B    (A5)+,lapHdSz+ddpDstNode(A1)
        MOVE.B    (A5)+,lapHdSz+ddpDstSkt(A1)
        MOVE.B    #nbp,lapHdSz+ddpType(A1)
        MOVE.L    A1,lrWDS+2(A4)
        MOVEA.L   ABusVars,A2
        ; Make one packet. The write routine makes a short header when the destination is in this
        ; network. The type byte of the short header then goes on the high byte of the network
        ; number. Thus write that byte again for each packet.
NISListener.packet:
        MOVE.B    csParam+nbpTuple+tupleNet(A4),lrHdr+lapHdSz+ddpDstNet(A4)
        CLR.W     D2                            ; D2 = number of bytes in the packet
        CLR.W     D1                            ; D1 = number of names in the packet
        LEA       lrWDS+wdsEntrySz(A4),A3
        LEA       csParam+nbpControl(A4),A1
        MOVE.W    #nbpTuple,(A3)+               ; part 2: control and ID. The ID is that of the lookup
        MOVE.L    A1,(A3)+
NISListener.addName:
        MOVEA.L   (SP),A5                       ; the next name from the stack
        CLR.W     D0
        MOVE.B    (A5),D0                       ; D0 = length of the object
        ADD.B     1(A5,D0.W),D0                 ; add the length of the type
        MOVE.B    #1,2(A5,D0.W)                 ; the zone in the LkUpReply is always "*". This also changes the table
        MOVE.B    #star,3(A5,D0.W)
        ADDI.W    #tupleAddrSz+4,D0             ; add the address, 3 length bytes and the "*"
        ADD.W     D0,D2
        CMPI.W    #ddpMaxData-nbpTuple,D2
        BGE.S     NISListener.send              ; too much, or the maximum itself. The name stays on the stack
        ADDQ.W    #4,SP                         ; remove it from the stack
        MOVE.W    D0,(A3)+                      ; the length and the address of this part
        SUBQ.W    #tupleAddrSz,A5               ; from its network number
        MOVE.L    A5,(A3)+
        MOVE.W    sysNetNum(A2),(A5)            ; write the current network number into the table
        ADDQ.W    #1,D1
        SUBQ.W    #1,D3
        BEQ.S     NISListener.send              ; that was the last name
        CMPI.W    #tupleMax,D1
        BNE.S     NISListener.addName
NISListener.send:
        CLR.W     (A3)+                         ; the end of the list
        ORI.W     #lkUpReply*16,D1              ; the function and the number of names
        MOVE.B    D1,(A1)
        MOVEA.W   D3,A5                         ; keep the count. A5 does not change during the write
        CLR.B     lrSent(A4)
        BSR.S     NBPWriteReply
NISListener.waitSent:
        TST.B     lrSent(A4)                    ; wait until the packet is out
        BEQ.S     NISListener.waitSent
        MOVE.W    A5,D3
        BNE.S     NISListener.packet            ; more names: send one more packet
NISListener.done:
        MOVEM.L   (SP)+,A2/A4-A5
        MOVE.W    (SP)+,SR
NISListener.ioDone:
        MOVEA.L   JIODone,A0
        MOVEA.L   ABusDCE,A1
        MOVEQ     #0,D0                         ; no error
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; NBPWriteReply                                                                             $02D6F6
;
; Sends one LkUpReply packet and sets the flag lrSent when the packet is out, or after an error.
;
; The write routine removes its return address from the stack. If the line is busy, it goes back one
; level higher, to the caller of this routine. It jumps to the instruction after the JSR when the
; packet is out. Thus the caller can wait for the flag in a loop.
;
; In:    A2.L  the .MPP variables
;        A4.L  the parameter block with the packet
; Uses:  D0-D3, A0, A1, A3, and what the protocol handlers, the completion routine of the serial
;        driver and the hook in AtalkHk2 change
; Name:  ours
;---------------------------------------------------------------------------------------------------
NBPWriteReply:
        MOVEQ     #nis,D1                       ; from the names information socket
        LEA       lrWDS(A4),A1
        MOVEA.L   JDDPWriteII(A2),A0
        CLR.B     D3                            ; no checksum
        JSR       (A0)
        MOVEA.L   LUQElPtrII(A2),A0             ; in the interrupt, A4 does not have the block
        ST        lrSent-csCode(A0)
        RTS
NBPCmpTrap:
        DC.W      $A03C                         ; _CmpString. NBPSendReply reads this word to get the address of the routine

;---------------------------------------------------------------------------------------------------
; NBPCmpStr                                                                                 $02D710
;
; Compares 2 Pascal strings through the address of the compare routine.
;
; A bug: the compare routine reads 2 flags from D1, where the trap dispatcher usually puts the trap
; word. This code does not set D1. The compare routine also rotates D1, thus the flags can change
; from one name to the next. A Control call from the Device Manager gives D1 = $0021 here, and the
; flags then stay 0. If NBPNextReq starts the call, the high byte of D1 is from the last packet.
; After a packet to all nodes without an open serial driver, D1 is $FF21 here. The lookup PRINTER
; then finds only some of the names Printer. The lookup Cafe also finds names with a mark on the e.
;
; In:    A0.L  string 1
;        A1.L  string 2
;        A2.L  the routine of the trap _CmpString
;        D1.W  the flags for that routine, see above
; Out:   D0.W  0 if they are equal. The Z flag agrees with it
; Uses:  D0-D2, A0, A1
; Name:  ours
;---------------------------------------------------------------------------------------------------
NBPCmpStr:
        MOVEQ     #0,D0
        MOVE.B    (A0)+,D0
        SWAP      D0                            ; length 1 in the high word, length 2 in the low word
        MOVE.B    (A1)+,D0
        JSR       (A2)
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; NBPReplyDone                                                                              $02D71E
;
; The completion routine of the control call lookupReply. It clears csCode, which shows NISListener
; that the block is free.
;
; In:    A0.L  the parameter block
; Uses:  none
; Name:  ours
;---------------------------------------------------------------------------------------------------
NBPReplyDone:
        CLR.W     csCode(A0)
        RTS
