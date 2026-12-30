; ATBoot.s
; The driver .ATBOOT: the search for a server and the load of the image
; (OS/NetBoot/ATBoot.a, GetServer.c, NewProto.a)
; $01E30A-$01EECE
;
; .ATBOOT is the protocol driver for a start over AppleTalk. .netBOOT (NetBoot.s) opens it
; and makes control calls to it. This module has the driver, and get_image, which gets the image
; from a server. DOATCONTROL in ATBootLoad.s does the work of the control calls. It calls
; get_image, and then the code in the image.
;
; THE PROTOCOL. All packets go through DDP, type 10 and socket 10, and start with a byte for the
; type and a byte for the version (1).
;
;     type  direction    contents
;     1     to server    user request: type of the computer, time, name of the user
;     2     from server  user reply: number of the image, block size, number of blocks, and data
;                        about the user with the boot blocks
;     3     to server    image request: a bitmap with a 1 for each block that must come
;     4     from server  one block of the image
;     7     from server  the server got new data of the user. This ROM does not use it
;
; The type of the server in the Name-Binding Protocol is 'BootServer'. Its name is a number of 4
; hexadecimal digits from the parameter RAM, with the lowest digit first (myNumToStr).
;
; HOW AN IMAGE COMES IN. get_image finds the server and sends requests. It does not wait in a read
; call. The packets come in through BootListen, which .MPP calls in the interrupt. The two routines
; use the listener record, in the frame of get_image. Its address is in low memory at atBootStore.
; BootListen writes each block directly to its place in the image, sets a bit in the bitmap, and
; counts it. The sequence of the blocks is thus not important. If no packet comes for some time,
; get_image sends a new request with the blocks that are not there. From the second request without
; a result, that time doubles after each one. get_image stops when it is too long.
;
; ICONS. During the load, a Macintosh icon is near the center of the screen. It gets eyes after 1/3
; of the image, and a nose after 2/3.
;
; WHERE TO START. get_image has the full sequence. BootListen has the other half of it.
;
; FAULTS. These routines have faults: ATOpen, ATClose, ATControl, find_server, makeImageRequest,
; makeBitmap, sendImageRequest, get_image and BootListen.

ATBOOT:
        ; The driver .ATBOOT, the protocol driver for AppleTalk. .netBOOT makes control calls to
        ; it. The read, write and status calls do nothing.
        DC.W      $4400                         ; drvrFlags: dNeedLock, dCtlEnable
        DC.W      0                             ; drvrDelay: no periodic call
        DC.W      0                             ; drvrEMask: no events
        DC.W      0                             ; drvrMenu: no menu
        DC.W      ATOpen-ATBOOT
        DC.W      ATAnRTS-ATBOOT                ; prime: no reads and writes
        DC.W      ATControl-ATBOOT
        DC.W      ATAnRTS-ATBOOT                ; status
        DC.W      ATClose-ATBOOT
        DC.B      7,'.ATBOOT'
        DC.B      1,0                           ; sub version number 1, no main version number

;---------------------------------------------------------------------------------------------------
; ATOpen                                                                                    $01E326
;
; The open routine of .ATBOOT. It makes the variables, gets the reference number of .netBOOT, and
; opens the AppleTalk driver .MPP. The Control key stops it.
;
; The part for the resource 'lmgr' has no effect: this ROM does not have that resource, and no
; System file is open at this time. With it, the routine starts the LAP Manager. It then makes
; _SysEnvirons give version 6.0.5 of the system while .MPP opens. The reason is in Apple's source:
; the open routine of a later .MPP calls this trap, and at this time the trap has no routine.
;
; Two faults in the code after the open of .netBOOT: BGT finds no error, because the errors are
; negative. And the code reads the reference number after the parameter block is off the stack. An
; interrupt between these instructions can write over it.
;
; In:    A1.L  the DCE
; Out:   D0.W  0, or openErr
; Uses:  D0, D1, D3, A0, A1, A3
; Name:  Apple, ATBoot.a:112
; Apple: OS/NetBoot/ATBoot.a:112-228 (a later version. It reads the reference number in time, and
;        has the same BGT)
;---------------------------------------------------------------------------------------------------
ATOpen:
        MOVE.L    dCtlStorage(A1),D3
        BGT.S     ATOpen.GotMem                 ; the driver has its variables
        MOVE.L    #atVarSize,D0
        _NewPtrSysClear
        MOVE.L    A0,D3
        BEQ.W     ATOpen.ATErrXit               ; no memory
        MOVE.L    D3,dCtlStorage(A1)
        ; Open .netBOOT. It is open, thus _Open only finds its reference number.
ATOpen.GotMem:
        SUBA.W    #ioQElSize,SP
        MOVEA.L   SP,A0
        CLR.B     ioPermssn(A0)
        LEA       ATOpen.BootDiskName(PC),A1    ; the case of the letters is not important
        MOVE.L    A1,ioNamePtr(A0)
        _Open
        TST.W     ioResult(A0)
        ADDA.W    #ioQElSize,SP                 ; does not change the condition codes
        BGT.W     ATOpen.ATErrXit               ; a fault: must be BMI
        MOVEA.L   D3,A3                         ; A3 = the .ATBOOT variables
        MOVE.W    ioRefNum(A0),atRefNum(A3)     ; a fault: this is below SP now
        BTST      #3,KeyMap+7                   ; the Control key
        BNE.W     ATOpen.ATErrXit
        ; Start the LAP Manager, if there is one.
        MOVEM.L   D2-A6,-(SP)
        MOVE.W    #MapTrue,RomMapInsert         ; look also in the ROM
        SUBQ.W    #4,SP
        MOVE.L    #'lmgr',-(SP)
        CLR.W     -(SP)
        _GetResource
        MOVE.L    (SP)+,D5
        BEQ.S     ATOpen.OldAppleTalk           ; always, on the Classic
        BSR.W     DoOpenLap                     ; installs the LAP Manager. The code does not examine the result
        MOVE.W    #-($10000-atSysEnvTrap),D0
        _GetOSTrapAddress
        MOVEA.L   A0,A5                         ; A5 = the old routine
        MOVE.W    #-($10000-atSysEnvTrap),D0
        LEA       mySysEnvirons(PC),A0
        _SetOSTrapAddress
        ; Open .MPP.
ATOpen.OldAppleTalk:
        SUBA.W    #ioQElSize,SP
        MOVEA.L   SP,A0
        CLR.B     ioPermssn(A0)
        LEA       ATOpen.mppName(PC),A1
        MOVE.L    A1,ioNamePtr(A0)
        _Open
        MOVE.W    ioResult(A0),D1
        ADDA.W    #ioQElSize,SP
        TST.L     D5
        BEQ.S     ATOpen.NoPatchee              ; the trap did not change
        MOVEA.L   A5,A0
        MOVE.W    #-($10000-atSysEnvTrap),D0
        _SetOSTrapAddress
ATOpen.NoPatchee:
        MOVEM.L   (SP)+,D2-A6                   ; D1 is not in the list: it has the result of the open
        TST.W     D1
        BNE.S     ATOpen.ATErrXit
        MOVEQ     #0,D0
        RTS
ATOpen.ATErrXit:
        MOVE.W    #openErr,D0
        RTS
ATOpen.mppName:
        DC.B 4,'.MPP',0
ATOpen.BootDiskName:
        DC.B 8,'.netBoot',0
        DC.B      11,'ATBoot Open'              ; for a debugger. No code reads it
        DC.W      0                             ; makes the offset of the next routine a multiple of 4

;---------------------------------------------------------------------------------------------------
; ATClose                                                                                   $01E3F6
;
; The close routine of .ATBOOT. It releases the image and the variables. .MPP stays open.
;
; It has a fault: it clears the field at $14 of the variables, which are free memory now, and not
; dCtlStorage of the DCE. A later open then finds the old address in the DCE. It makes no new
; variables and uses the free memory.
;
; The copy of the parameter RAM (atPRAM) also stays in the heap.
;
; In:    A1.L  the DCE
; Out:   D0.L  0
; Uses:  D0, D3, A0, A3
; Name:  Apple, ATBoot.a:247
; Apple: OS/NetBoot/ATBoot.a:247-272 (a later version, which also releases atPRAM and closes .MPP)
;---------------------------------------------------------------------------------------------------
ATClose:
        MOVE.L    dCtlStorage(A1),D3
        BEQ.S     ATClose.ATCloseExit           ; no variables
        MOVEA.L   D3,A3
        MOVE.L    atImage(A3),D0
        BEQ.S     ATClose.noBuffer              ; there is no image
        MOVEA.L   D0,A0
        _DisposPtr
ATClose.noBuffer:
        MOVEA.L   A3,A0
        _DisposPtr
        CLR.L     dCtlStorage(A3)               ; a fault: must be A1
ATClose.ATCloseExit:
        MOVEQ     #0,D0

;---------------------------------------------------------------------------------------------------
; ATAnRTS                                                                                   $01E412
;
; The prime and status routine of .ATBOOT, and the end of ATClose. It does nothing.
;
; Uses:  none
; Name:  Apple, ATBoot.a:273
; Apple: OS/NetBoot/ATBoot.a:273-274
;---------------------------------------------------------------------------------------------------
ATAnRTS:
        RTS
        DC.B      12,'ATBoot Close',0           ; for a debugger. No code reads it

;---------------------------------------------------------------------------------------------------
; ATRead                                                                                    $01E422
;
; A read routine that no code calls. The driver header has ATAnRTS for reads.
;
; Uses:  none
; Name:  Apple, ATBoot.a:283
; Apple: OS/NetBoot/ATBoot.a:283-284
;---------------------------------------------------------------------------------------------------
ATRead:
        RTS

;---------------------------------------------------------------------------------------------------
; ATControl                                                                                 $01E424
;
; The control routine of .ATBOOT. DOATCONTROL does the work: it gets an image from a server, and
; calls the code in that image. Each call gives 1024 in ioActCount, because the Start Manager reads
; 1024 bytes of boot blocks.
;
; A fault: if the driver has no variables, the code removes 8 bytes from the stack, but put only 4
;          there. A0 and A1 then get incorrect values, and JIODone gets the return address of the
;          caller as its DCE. This occurs if there was no memory for the variables, because
;          DoATBootOpen uses the driver again after such an open.
;
; In:    A0.L  the parameter block
;        A1.L  the DCE
; Out:   D0.W, ioResult  the result of DOATCONTROL
; Uses:  D0-D2, D4, A0, A1, A3, and what the code of the image and the routine at JIODone change.
;        After an error of .MPP also A5
; Name:  Apple, ATBoot.a:299
; Apple: OS/NetBoot/ATBoot.a:299-323
;---------------------------------------------------------------------------------------------------
ATControl:
        MOVE.L    A1,-(SP)
        MOVE.L    A0,-(SP)
        MOVEQ     #-1,D0                        ; the result if there are no variables
        MOVE.L    dCtlStorage(A1),-(SP)
        BEQ.W     ATControl.NoGo                ; a fault: only 4 bytes are on the stack
        MOVE.L    A0,-(SP)
        JSR       DOATCONTROL(PC)               ; DOATCONTROL
ATControl.NoGo:
        ADDQ.L    #8,SP                         ; remove the arguments
        MOVEA.L   (SP)+,A0                      ; the parameter block
        MOVE.L    #1024,ioActCount(A0)
        MOVE.W    D0,ioResult(A0)
        MOVEA.L   (SP)+,A1                      ; JIODone must have the DCE in A1
        MOVEA.L   JIODone,A3
        JMP       (A3)
        DC.B      14,'ATBoot Control',0         ; for a debugger. No code reads it

;---------------------------------------------------------------------------------------------------
; mySysEnvirons                                                                             $01E460
;
; A temporary routine for the trap _SysEnvirons. It only writes version 6.0.5 to the record. ATOpen
; installs it while .MPP opens, if there is a LAP Manager.
;
; In:    A0.L  the record for _SysEnvirons
; Out:   D0.L  0
; Uses:  D0
; Name:  Apple, ATBoot.a:327
; Apple: OS/NetBoot/ATBoot.a:327-332
;---------------------------------------------------------------------------------------------------
mySysEnvirons:
        MOVE.W    #$605,systemVersion(A0)
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; setupGrafWorld                                                                            $01E46A
;
; Starts QuickDraw for get_image and opens a port for the full screen. The QuickDraw variables and
; the port are in a record in the frame of get_image.
;
; In:    4(SP).L  the record
; Out:   A5.L  points into the record. get_image must put the old A5 back
; Uses:  D0, D1, A0, A1, A5
; Name:  Apple, GetServer.c:84
; Apple: OS/NetBoot/GetServer.c:84-89
;---------------------------------------------------------------------------------------------------
setupGrafWorld:
        MOVE.L    A3,-(SP)
        MOVEA.L   8(SP),A3
        PEA       gwA5(A3)
        JSR       mySetA5(PC)                   ; mySetA5
        PEA       gwThePort(A3)
        _InitGraf
        PEA       gwPort(A3)
        _OpenPort
        ADDQ.L    #4,SP                         ; the argument of mySetA5
        MOVEA.L   (SP)+,A3
        RTS

;---------------------------------------------------------------------------------------------------
; killGrafWorld                                                                             $01E48A
;
; Closes the port of get_image.
;
; In:    4(SP).L  the record
; Out:   none
; Uses:  D0, A0
; Name:  Apple, GetServer.c:91
; Apple: OS/NetBoot/GetServer.c:91-94
;---------------------------------------------------------------------------------------------------
killGrafWorld:
        MOVE.L    A3,-(SP)
        MOVEA.L   8(SP),A3
        PEA       gwPort(A3)
        _ClosePort
        MOVEA.L   (SP)+,A3
        RTS

;---------------------------------------------------------------------------------------------------
; centerRect                                                                                $01E49A
;
; Makes a small rectangle in the center of a rectangle. This ROM moves it up by 10 more points, and
; Apple's source of 1994 does not.
;
; In:    4(SP).L   the rectangle
;        8(SP).L   half of the width, in the low word
;        $C(SP).L  half of the height, in the low word
; Out:   the rectangle has the new size and place
; Uses:  D0, D1
; Name:  Apple, GetServer.c:97
; Apple: OS/NetBoot/GetServer.c:97-105
;---------------------------------------------------------------------------------------------------
centerRect:
        MOVEM.L   D6-D7/A3,-(SP)
        MOVE.W    $1A(SP),D6                    ; half of the height
        MOVE.W    $16(SP),D7                    ; half of the width
        MOVEA.L   $10(SP),A3
        MOVE.W    bottom(A3),D0
        SUB.W     top(A3),D0
        EXT.L     D0
        ASR.L     #1,D0
        EXT.L     D6
        SUB.L     D6,D0
        MOVEQ     #$A,D1
        SUB.L     D1,D0
        ADD.W     D0,top(A3)
        MOVE.W    right(A3),D0
        SUB.W     left(A3),D0
        EXT.L     D0
        ASR.L     #1,D0
        EXT.L     D7
        SUB.L     D7,D0
        ADD.W     D0,left(A3)
        MOVE.W    D6,D0
        ADD.W     top(A3),D0
        ADD.W     D6,D0
        MOVE.W    D0,bottom(A3)
        MOVE.W    D7,D0
        ADD.W     left(A3),D0
        ADD.W     D7,D0
        MOVE.W    D0,right(A3)
        MOVEM.L   (SP)+,D6-D7/A3
        RTS

;---------------------------------------------------------------------------------------------------
; show_Icon                                                                                 $01E4EE
;
; Draws an icon near the center of the screen, through the mask of the 3 icons. For the first icon,
; it fills the rectangle with gray first. This removes an icon that is there before.
;
; In:    4(SP).L   the graphics record
;        8(SP).L   the icon
;        $C(SP).L  not 0 = fill the rectangle first
; Out:   none
; Uses:  D0-D2, A0, A1
; Name:  Apple, GetServer.c:120
; Apple: OS/NetBoot/GetServer.c:120-141
;---------------------------------------------------------------------------------------------------
show_Icon:
        LINK.W    A6,#-$24
        MOVEM.L   A3-A4,-(SP)
        MOVEA.L   $C(A6),A4
        MOVEA.L   8(A6),A3
        LEA       siDst(A6),A0
        LEA       gwPort+portRect(A3),A1
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        MOVEQ     #iconSide/2,D0
        MOVE.L    D0,-(SP)
        MOVE.L    D0,-(SP)
        PEA       siDst(A6)
        JSR       centerRect(PC)
        PEA       gwPort(A3)
        _SetPort
        MOVE.L    A4,siSrc+baseAddr(A6)
        MOVE.W    #4,siSrc+rowBytes(A6)
        PEA       siSrc+bounds(A6)
        MOVEQ     #0,D0
        MOVE.W    D0,-(SP)
        MOVE.W    D0,-(SP)
        MOVEQ     #iconSide,D1
        MOVE.W    D1,-(SP)
        MOVE.W    D1,-(SP)
        _SetRect
        LEA       myGetMask(PC),A0
        MOVE.L    A0,siMask+baseAddr(A6)
        MOVE.W    #4,siMask+rowBytes(A6)
        PEA       siMask+bounds(A6)
        MOVEQ     #0,D0
        MOVE.W    D0,-(SP)
        MOVE.W    D0,-(SP)
        MOVEQ     #iconSide,D1
        MOVE.W    D1,-(SP)
        MOVE.W    D1,-(SP)
        _SetRect
        TST.L     $10(A6)                       ; the condition codes stay the same up to the BEQ
        LEA       $C(SP),SP                     ; the 3 arguments of centerRect
        BEQ.S     show_Icon.draw
        PEA       siDst(A6)
        PEA       gwGray(A3)
        _FillRect
show_Icon.draw:
        PEA       siSrc(A6)
        PEA       siMask(A6)
        PEA       gwPort+portBits(A3)
        PEA       siSrc+bounds(A6)
        PEA       siMask+bounds(A6)
        PEA       siDst(A6)
        _CopyMask
        MOVEM.L   -$2C(A6),A3-A4
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; showProgress                                                                              $01E592
;
; Shows the next of the 3 icons: a Macintosh, then with eyes, then with a nose. After the third icon
; it does nothing.
;
; In:    4(SP).L  the graphics record
; Out:   gwIcon   one more
; Uses:  D0-D2, A0, A1
; Name:  Apple, GetServer.c:143
; Apple: OS/NetBoot/GetServer.c:143-157
;---------------------------------------------------------------------------------------------------
showProgress:
        MOVEM.L   D7/A3-A4,-(SP)
        MOVEA.L   $10(SP),A3
        MOVEQ     #0,D7                         ; 0 = do not fill
        MOVEQ     #3,D0
        CMP.W     gwIcon(A3),D0
        BLE.S     showProgress.exit             ; all icons are done
        TST.W     gwIcon(A3)
        BNE.S     showProgress.getIcon
        MOVEQ     #1,D7                         ; the first icon: fill the rectangle with gray
showProgress.getIcon:
        MOVE.W    gwIcon(A3),D0
        EXT.L     D0
        MOVE.L    D0,-(SP)
        JSR       myGetIcn(PC)                  ; myGetIcn
        MOVEA.L   D0,A4
        ADDQ.W    #1,gwIcon(A3)
        MOVE.L    D7,-(SP)
        MOVE.L    A4,-(SP)
        MOVE.L    A3,-(SP)
        JSR       show_Icon(PC)
        LEA       $10(SP),SP                    ; the arguments of the 2 calls
showProgress.exit:
        MOVEM.L   (SP)+,D7/A3-A4
        RTS

;---------------------------------------------------------------------------------------------------
; send_wksURequestPacket                                                                    $01E5D2
;
; Sends the user request to a server, and waits until the packet is out. The packet gets the time.
; The server sends the time back, and CLISTENER calculates from it how long the round trip was.
;
; In:    4(SP).L  the request: a parameter block, the write data structure and the packet
;        8(SP).L  the network address of the server
; Out:   D0.W  the result of .MPP
; Uses:  D0, D1, A0, A1
; Name:  Apple, GetServer.c:164
; Apple: OS/NetBoot/GetServer.c:164-183
;---------------------------------------------------------------------------------------------------
send_wksURequestPacket:
        LINK.W    A6,#-$12
        MOVEM.L   A3-A4,-(SP)
        LEA       -$12(A6),A4                   ; A4 = memory for the packet header
        MOVEA.L   8(A6),A3
        SUBQ.L    #4,SP
        _TickCount
        MOVE.L    (SP)+,atqData+aturTime(A3)
        PEA       atqWDS(A3)
        MOVE.L    A4,-(SP)
        PEA       atqData(A3)
        MOVE.L    $C(A6),-(SP)
        MOVEQ     #atDDPType,D0
        MOVE.W    D0,-(SP)
        MOVEQ     #aturSize,D1
        MOVE.W    D1,-(SP)
        JSR       BuildDDPwds(PC)               ; BuildDDPwds
        SUBQ.L    #2,SP
        MOVE.L    A3,-(SP)
        MOVEQ     #0,D0
        MOVE.B    D0,-(SP)
        JSR       PWriteDDP(PC)                 ; PWriteDDP, synchronous
        MOVE.W    (SP)+,D0
        MOVEM.L   -$1A(A6),A3-A4
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; do_lookup                                                                                 $01E61C
;
; Looks for a name on the AppleTalk network, in the zone of this computer. The Name-Binding Protocol
; of .MPP does the work: see PLookupName. If no node answers, this is no error. The result is 0, and
; numGotten is 0.
;
; In:    4(SP).L    the type of the name, a Pascal string
;        8(SP).L    the object, a Pascal string
;        $C(SP).L   the buffer for the replies, nlSize bytes
;        $10(SP).L  working memory: the name in the form of the protocol, and at nlPB the parameter
;                   block
;        $14(SP).L  the maximum number of replies, in the low word
;        $18(SP).L  0 = synchronous, in the low byte
;        $1C(SP).L  the time between two packets in units of 8 ticks, in the low byte
;        $20(SP).L  the number of packets, in the low byte. 0 = 256
; Out:   D0.W  the result of .MPP
; Uses:  D0, D1, A0, A1
; Name:  Apple, GetServer.c:193
; Apple: OS/NetBoot/GetServer.c:193-217
;---------------------------------------------------------------------------------------------------
do_lookup:
        LINK.W    A6,#0
        MOVEM.L   A3-A4,-(SP)
        MOVEA.L   $14(A6),A4
        LEA       nlPB(A4),A3
        MOVE.L    A4,-(SP)
        MOVE.L    $C(A6),-(SP)
        MOVE.L    8(A6),-(SP)
        PEA       do_lookup.thisZone(PC)
        JSR       NBPSetEntity(PC)              ; NBPSetEntity: puts the 3 strings together
        MOVE.L    A4,entityPtr(A3)
        MOVE.B    $23(A6),interval(A3)          ; the time between two packets
        MOVE.B    $27(A6),count(A3)             ; the number of packets
        MOVE.L    $10(A6),retBuffPtr(A3)
        MOVE.W    #nlSize,retBuffSize(A3)
        MOVE.W    $1A(A6),maxToGet(A3)
        MOVEQ     #0,D0
        MOVE.L    D0,ioCompletion(A3)
        SUBQ.L    #2,SP
        PEA       nlPB(A4)
        MOVE.B    $1F(A6),-(SP)
        JSR       PLookupName(PC)               ; PLookupName
        MOVE.W    (SP)+,D0
        MOVEM.L   -8(A6),A3-A4
        UNLK      A6
        RTS
do_lookup.thisZone:
        DC.B 1,'*',0,0

;---------------------------------------------------------------------------------------------------
; make_wksURequestPacket                                                                    $01E684
;
; Prepares the request to a server: the socket, no checksum, and a copy of the packet.
;
; In:    4(SP).L  the packet, aturSize bytes
;        8(SP).L  the request
; Out:   none
; Uses:  D0, A0, A1
; Name:  Apple, GetServer.c:220
; Apple: OS/NetBoot/GetServer.c:220-233
;---------------------------------------------------------------------------------------------------
make_wksURequestPacket:
        MOVEM.L   A3-A4,-(SP)
        MOVEA.L   $C(SP),A4
        MOVEA.L   $10(SP),A3
        MOVE.B    #atSocket,socket(A3)
        CLR.B     checkSumFlag(A3)
        LEA       atqWDS(A3),A0
        MOVE.L    A0,wdsPointer(A3)
        LEA       atqData(A3),A0
        MOVEA.L   A4,A1
        MOVEQ     #9,D0
make_wksURequestPacket.copy:
        MOVE.L    (A1)+,(A0)+                   ; 42 bytes: 10 longs and a word
        DBF       D0,make_wksURequestPacket.copy
        MOVE.W    (A1)+,(A0)+
        MOVEM.L   (SP)+,A3-A4
        RTS

;---------------------------------------------------------------------------------------------------
; myNumToStr                                                                                $01E6B8
;
; Makes a string of 4 hexadecimal digits from the number of the server. The digits are in the
; opposite order: $1234 gives '4321'. This string is the name of the server on the network.
;
; In:    4(SP).L  the number, in the low word
;        8(SP).L  memory for the string, 5 bytes
; Out:   none
; Uses:  D0, D1, A0
; Name:  Apple, GetServer.c:235
; Apple: OS/NetBoot/GetServer.c:235-244
;---------------------------------------------------------------------------------------------------
myNumToStr:
        MOVEM.L   D7/A3-A4,-(SP)
        MOVE.W    $12(SP),D7
        MOVEA.L   $14(SP),A3
        LEA       myNumToStr.digits(PC),A4
        MOVEQ     #$F,D0
        AND.W     D7,D0
        EXT.L     D0
        ADD.L     A4,D0
        MOVEA.L   D0,A0
        MOVE.B    (A0),1(A3)                    ; the first character is the lowest digit
        EXT.L     D7
        MOVE.L    D7,D0
        ASR.L     #4,D0
        MOVEQ     #$F,D1
        AND.L     D0,D1
        ADD.L     A4,D1
        MOVEA.L   D1,A0
        MOVE.B    (A0),2(A3)
        EXT.L     D7
        MOVE.L    D7,D0
        ASR.L     #8,D0
        MOVEQ     #$F,D1
        AND.L     D0,D1
        ADD.L     A4,D1
        MOVEA.L   D1,A0
        MOVE.B    (A0),3(A3)
        EXT.L     D7
        MOVEQ     #$C,D0
        MOVE.L    D7,D1
        ASR.L     D0,D1
        MOVEQ     #$F,D0
        AND.L     D1,D0
        ADD.L     A4,D0
        MOVEA.L   D0,A0
        MOVE.B    (A0),4(A3)
        MOVE.B    #4,(A3)                       ; the length
        MOVEM.L   (SP)+,D7/A3-A4
        RTS
myNumToStr.digits:
        DC.B '0123456789ABCDEF',0,0

;---------------------------------------------------------------------------------------------------
; find_server                                                                               $01E72A
;
; Finds the server and sends it a user request. The name of the server comes from the number in the
; parameter RAM. One synchronous name lookup gives its address. The answer does not come to this
; routine: BootListen gets it in an interrupt, and CLISTENER writes the image number to the listener
; record. This routine only waits until that number is there. It sends the request again after each
; `interval` * 16 ticks, and stops after 4 of these times.
;
; A fault: the code calculates `interval` * 16 in a byte. get_image gives 4 * the low 4 bits of
;          nbpVars. If these are 0, 4, 8 or 12, the result is 0, and the routine does not wait. The
;          server then has no time for its answer, and get_image gives the error -3. There is one
;          exception: if the full byte nbpVars is 0, get_image uses an interval of 4. The wait is
;          then 4 * 64 ticks, or 4.3 seconds. If the 4 bits are 5 or more, the time is too short: 5
;          gives 64 ticks and not 320.
;
; If the listener record is NIL, the exit reads address 0. This does not occur, because get_image
; has the record in its frame.
;
; In:    4(SP).L    the time between two lookup packets, in units of 8 ticks, in the low byte
;        8(SP).L    the number of lookup packets, in the low byte
;        $C(SP).L   the type of the server, a Pascal string
;        $10(SP).L  the number of the server, in the low word
;        $14(SP).L  the packet with the user request
;        $18(SP).L  the listener record
; Out:   D0.L  the address of the server, or -1 (network -1, node $FF, socket $FF)
;        atlImageID  the number of the image, or -1
; Uses:  D0-D2, A0, A1
; Name:  Apple, GetServer.c:260
; Apple: OS/NetBoot/GetServer.c:260-352
;---------------------------------------------------------------------------------------------------
find_server:
        LINK.W    A6,#-$23E
        MOVEM.L   D4-D7/A3-A4,-(SP)
        MOVEA.L   $1C(A6),A3                    ; A3 = the listener record
        MOVEQ     #0,D0                         ; A4 = 0: no buffer
        MOVEA.L   D0,A4
        MOVEQ     #1,D5                         ; D5 = the first reply
        MOVE.W    #-1,fsResult(A6)              ; -1 = no server
        MOVE.B    #$FF,fsResult+2(A6)
        MOVE.B    #$FF,fsResult+3(A6)
        MOVE.L    A3,D1
        BEQ.W     find_server.exit
        MOVE.W    #-1,atlImageID(A3)
        PEA       fsName(A6)
        MOVEQ     #0,D0
        MOVE.W    $16(A6),D0
        MOVE.L    D0,-(SP)
        JSR       myNumToStr(PC)                ; myNumToStr
        PEA       fsRequest(A6)
        MOVE.L    $18(A6),-(SP)
        JSR       make_wksURequestPacket(PC)
        SUBQ.L    #4,SP
        PEA       nlSize
        JSR       glNewPtrSys(PC)               ; glue for _NewPtrSys
        MOVEA.L   (SP)+,A4
        MOVE.L    A4,D0
        LEA       $10(SP),SP                    ; the 4 arguments of the 2 calls
        BEQ.W     find_server.exit              ; no memory
        ; Look for the server. The code accepts only 1 reply.
        MOVEQ     #0,D0
        MOVE.W    atlImageID(A3),D0
        CMPI.L    #$FFFF,D0
        BNE.S     find_server.nextReply
        MOVEQ     #0,D0
        MOVE.B    $F(A6),D0
        MOVE.L    D0,-(SP)
        MOVEQ     #0,D0
        MOVE.B    $B(A6),D0
        MOVE.L    D0,-(SP)
        MOVEQ     #0,D0
        MOVE.L    D0,-(SP)                      ; synchronous
        MOVEQ     #1,D1
        MOVE.L    D1,-(SP)
        PEA       fsLookup(A6)
        MOVE.L    A4,-(SP)
        PEA       fsName(A6)
        MOVE.L    $10(A6),-(SP)
        JSR       do_lookup(PC)
        TST.W     D0
        LEA       $20(SP),SP
        BNE.W     find_server.exit              ; an error of .MPP
        BRA.S     find_server.nextReply
        ; Send the request to each server that replied to the lookup.
find_server.send:
        MOVE.L    fsServer(A6),-(SP)
        PEA       fsRequest(A6)
        JSR       send_wksURequestPacket(PC)
        ADDQ.L    #8,SP
find_server.nextReply:
        MOVEQ     #0,D0
        MOVE.W    atlImageID(A3),D0
        CMPI.L    #$FFFF,D0
        BNE.S     find_server.wait              ; the answer is there
        CMP.W     fsLookup+nlPB+numGotten(A6),D5
        BGT.S     find_server.wait              ; no more replies
        SUBQ.L    #2,SP
        MOVE.L    A4,-(SP)
        MOVE.W    fsLookup+nlPB+numGotten(A6),-(SP)
        MOVE.W    D5,-(SP)
        ADDQ.W    #1,D5
        PEA       fsEntity(A6)
        PEA       fsServer(A6)
        JSR       NBPExtract(PC)                ; NBPExtract: get the name and the address of reply D5
        MOVE.W    (SP)+,fsError(A6)
        BEQ.S     find_server.send
        ; Wait for the answer. Only the last server gets the request again.
find_server.wait:
        TST.W     fsLookup+nlPB+numGotten(A6)
        BLE.S     find_server.exit              ; no server replied to the lookup
        SUBQ.L    #4,SP
        _TickCount
        MOVE.L    (SP)+,D6                      ; D6 = the start time
        MOVE.B    $B(A6),D0
        LSL.B     #4,D0                         ; a fault: this shift must have a word or a long
        MOVEQ     #0,D1
        MOVE.B    D0,D1
        MOVE.L    D1,D7                         ; D7 = the time between two requests
        MOVE.L    D6,D4                         ; D4 = the time of the last request
        MOVE.L    D7,D0
        LSL.L     #2,D0
        MOVE.L    D0,fsMaxWait(A6)
        BRA.S     find_server.checkEnd
find_server.checkSend:
        SUBQ.L    #4,SP
        _TickCount
        MOVE.L    (SP)+,D0
        SUB.L     D4,D0
        CMP.L     D0,D7
        BCC.S     find_server.checkEnd          ; it is too early for a new request
        SUBQ.L    #4,SP
        _TickCount
        MOVE.L    (SP)+,D4
        MOVE.L    fsServer(A6),-(SP)
        PEA       fsRequest(A6)
        JSR       send_wksURequestPacket(PC)
        ADDQ.L    #8,SP
find_server.checkEnd:
        SUBQ.L    #4,SP
        _TickCount
        MOVE.L    (SP)+,D0
        SUB.L     D6,D0
        CMP.L     fsMaxWait(A6),D0
        BCC.S     find_server.exit              ; too long
        MOVEQ     #0,D0
        MOVE.W    atlImageID(A3),D0
        CMPI.L    #$FFFF,D0
        BEQ.S     find_server.checkSend
find_server.exit:
        MOVEQ     #0,D0
        MOVE.W    atlImageID(A3),D0
        CMPI.L    #$FFFF,D0
        BEQ.S     find_server.release           ; no answer: the result stays -1
        MOVE.L    atlServer(A3),fsResult(A6)
find_server.release:
        MOVE.L    A4,D0
        BEQ.S     find_server.result
        MOVE.L    A4,-(SP)
        JSR       glDisposPtr(PC)               ; glue for _DisposPtr
find_server.result:
        MOVE.L    fsResult(A6),D0
        MOVEM.L   -$256(A6),D4-D7/A3-A4
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; CLISTENER                                                                                 $01E892
;
; Examines a user reply. BootListen calls it in the interrupt, after the full packet is in the
; listener record. If the reply is for this type of computer and has no error, the routine writes
; the image number to atlImageID. This is the signal for find_server. It also measures the round
; trip, for the time between image requests.
;
; The reply does not contain the name of the user, thus the routine cannot examine it.
;
; In:    4(SP).L  the address of the server
;        8(SP).L  the listener record
; Out:   atlImageID, atlServer, atlRoundTrip  the new values, if the reply is good
; Uses:  D0, D1, A0, A1
; Name:  Apple, GetServer.c:372
; Apple: OS/NetBoot/GetServer.c:372-393
;---------------------------------------------------------------------------------------------------
CLISTENER:
        LINK.W    A6,#0
        MOVE.L    A3,-(SP)
        MOVEA.L   $C(A6),A3
        MOVE.W    atlPacket+atrMachine(A3),D0
        CMP.W     atlMachine(A3),D0
        BNE.S     CLISTENER.exit                ; for a different type of computer
        TST.W     atlPacket+atrResult(A3)
        BNE.S     CLISTENER.exit                ; the server has an error
        MOVE.W    atlPacket+atrImageID(A3),atlImageID(A3)
        MOVE.L    8(A6),atlServer(A3)
        SUBQ.L    #4,SP
        _TickCount
        MOVE.L    (SP)+,D0
        SUB.L     atlPacket+atrTime(A3),D0
        LSL.L     #2,D0                         ; 4 times the round trip
        MOVE.W    D0,atlRoundTrip(A3)
        MOVEQ     #4,D0
        CMP.W     atlRoundTrip(A3),D0           ; at least 4 ticks
        BLE.S     CLISTENER.larger
        MOVEQ     #4,D0
        BRA.S     CLISTENER.set
CLISTENER.larger:
        MOVE.W    atlRoundTrip(A3),D0
        EXT.L     D0
CLISTENER.set:
        MOVE.W    D0,atlRoundTrip(A3)
CLISTENER.exit:
        MOVEA.L   -4(A6),A3
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; DOIMAGEDATA                                                                               $01E8E4
;
; Records that a block of the image came in. BootListen calls it in the interrupt, through
; GoListener. A new block changes the count and both times. A block that is there already changes
; only atlTraffic.
;
; In:    4(SP).L  the listener record
;        8(SP).L  0 = a new block, -1 = the block is there already
; Out:   atlReceived, atlTraffic, atlProgress, atlLastSend  the new values
; Uses:  D0, D1, A0, A1
; Name:  Apple, GetServer.c:410
; Apple: OS/NetBoot/GetServer.c:410-430
;---------------------------------------------------------------------------------------------------
DOIMAGEDATA:
        LINK.W    A6,#0
        MOVEM.L   D7/A3,-(SP)
        MOVEA.L   8(A6),A3
        SUBQ.L    #4,SP
        _TickCount                              ; this trap changes D1 and A1. See BootListen for the effect
        MOVE.L    (SP)+,D7
        TST.L     $C(A6)
        BNE.S     DOIMAGEDATA.traffic
        TST.L     atlLastSend(A3)
        BEQ.S     DOIMAGEDATA.newBlock
        MOVEQ     #0,D0
        MOVE.L    D0,atlLastSend(A3)            ; the last request had a result
DOIMAGEDATA.newBlock:
        MOVE.L    D7,atlProgress(A3)
        ADDQ.W    #1,atlReceived(A3)
DOIMAGEDATA.traffic:
        MOVE.L    D7,atlTraffic(A3)
        MOVEM.L   -8(A6),D7/A3
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; makeImageRequest                                                                          $01E91E
;
; Prepares the image request to the server, with a 1 in the bitmap for each block. get_image writes
; the correct bits before each send.
;
; A fault: the code gets the number of extra bits with >> 3, but it must use & 7. If the last block
;          has the number 8 or more, the result is correct, because atlLastBlock is 1 less than the
;          number of blocks. If it is less than 8, the bitmap has 0 bytes. makeBitmap and
;          sendImageRequest have the same fault. Thus the request for an image of 8 blocks or less
;          asks for no block.
;
; In:    4(SP).L  the image request
;        8(SP).L  the listener record
; Out:   none
; Uses:  D0, D1, A0
; Name:  Apple, GetServer.c:432
; Apple: OS/NetBoot/GetServer.c:432-454
;---------------------------------------------------------------------------------------------------
makeImageRequest:
        MOVEM.L   D5-D7/A3-A4,-(SP)
        MOVEA.L   $1C(SP),A4
        MOVEA.L   $18(SP),A3
        CLR.W     D5                            ; no effect: D5 gets its value below
        MOVE.B    #atSocket,socket(A3)
        CLR.B     checkSumFlag(A3)
        LEA       atqWDS(A3),A0
        MOVE.L    A0,wdsPointer(A3)
        MOVE.B    #atPktImageReq,atqData(A3)
        MOVE.B    #atPktVersion,atqData+1(A3)
        MOVE.W    atlImageID(A4),atqData+atiImageID(A3)
        CLR.B     atqData+atiSection(A3)
        CLR.B     atqData+atiFlags(A3)
        MOVEQ     #0,D0
        MOVE.W    atlLastBlock(A4),D0
        DIVS.W    #8,D0
        MOVE.W    D0,D6                         ; D6 = the bytes of the bitmap
        MOVEQ     #0,D0
        MOVE.W    atlLastBlock(A4),D0
        MOVE.L    D0,D5
        LSR.L     #3,D5                         ; a fault: must be ANDI #7
        BEQ.S     makeImageRequest.fill
        ADDQ.W    #1,D6
makeImageRequest.fill:
        CLR.W     D7
        BRA.S     makeImageRequest.more
makeImageRequest.setByte:
        MOVEQ     #0,D0
        MOVE.W    D7,D0
        MOVE.B    #$FF,atqData+atiBitmap(A3,D0.L)
        ADDQ.W    #1,D7
makeImageRequest.more:
        CMP.W     D7,D6
        BHI.S     makeImageRequest.setByte
        TST.W     D5
        BEQ.S     makeImageRequest.exit         ; less than 8: no bitmap
        MOVE.W    D6,D0
        SUBQ.W    #1,D0
        MOVEQ     #0,D1
        MOVE.W    D0,D1
        MOVE.B    #$FF,atqData+atiBitmap(A3,D1.L) ; the same byte again
makeImageRequest.exit:
        MOVEM.L   (SP)+,D5-D7/A3-A4
        RTS

;---------------------------------------------------------------------------------------------------
; makeBitmap                                                                                $01E99C
;
; Makes the bitmap for an image request. The bitmap of the listener has a 1 for each block that is
; there. The request must have a 1 for each block that is not there.
;
; In:    4(SP).L   the bitmap of the listener
;        8(SP).L   the bitmap in the image request
;        $C(SP).L  the number of the last block, in the low word
; Out:   none
; Uses:  D0
; Name:  Apple, GetServer.c:460
; Apple: OS/NetBoot/GetServer.c:460-472
;---------------------------------------------------------------------------------------------------
makeBitmap:
        MOVEM.L   D6-D7/A3-A4,-(SP)
        MOVE.W    $1E(SP),D6
        MOVEA.L   $18(SP),A4
        MOVEA.L   $14(SP),A3
        EXT.L     D6
        MOVE.L    D6,D0
        DIVS.W    #8,D0                         ; D7 = the number of full bytes
        MOVE.W    D0,D7
        BRA.S     makeBitmap.more
makeBitmap.invert:
        MOVE.B    (A3)+,D0
        NOT.B     D0
        MOVE.B    D0,(A4)+
makeBitmap.more:
        MOVE.W    D7,D0
        SUBQ.W    #1,D7
        TST.W     D0
        BNE.S     makeBitmap.invert
        EXT.L     D6
        MOVE.L    D6,D0
        ASR.L     #3,D0                         ; a fault: must be the low 3 bits. See makeImageRequest
        BEQ.S     makeBitmap.exit
        MOVE.B    (A3),D0
        NOT.B     D0
        MOVE.B    D0,(A4)
makeBitmap.exit:
        MOVEM.L   (SP)+,D6-D7/A3-A4
        RTS

;---------------------------------------------------------------------------------------------------
; sendImageRequest                                                                          $01E9DA
;
; Sends the image request to the server, and waits until the packet is out. The packet has 8 bytes
; and the bitmap.
;
; In:    4(SP).L   the image request
;        8(SP).L   the address of the server
;        $C(SP).L  the listener record
; Out:   D0.W  the result of .MPP. get_image does not use it
; Uses:  D0, D1, A0, A1
; Name:  Apple, GetServer.c:475
; Apple: OS/NetBoot/GetServer.c:475-494
;---------------------------------------------------------------------------------------------------
sendImageRequest:
        LINK.W    A6,#-$12
        MOVEM.L   A3-A4,-(SP)
        MOVEA.L   $10(A6),A4
        MOVEA.L   8(A6),A3
        PEA       atqWDS(A3)
        PEA       -$12(A6)                      ; memory for the packet header
        PEA       atqData(A3)
        MOVE.L    $C(A6),-(SP)
        MOVEQ     #atDDPType,D0
        MOVE.W    D0,-(SP)
        MOVEQ     #0,D1
        MOVE.W    atlLastBlock(A4),D1
        MOVE.L    D1,D0
        MOVEQ     #8,D1
        JSR       glLongDiv(PC)                 ; division
        ADDQ.L    #8,D0                         ; the bytes before the bitmap
        MOVEQ     #0,D1
        MOVE.W    atlLastBlock(A4),D1
        LSR.L     #3,D1                         ; a fault: must be the low 3 bits. See makeImageRequest
        BEQ.S     sendImageRequest.noExtra
        MOVEQ     #1,D1
        BRA.S     sendImageRequest.size
sendImageRequest.noExtra:
        MOVEQ     #0,D1
sendImageRequest.size:
        ADD.L     D0,D1
        MOVE.W    D1,-(SP)
        JSR       BuildDDPwds(PC)               ; BuildDDPwds
        SUBQ.L    #2,SP
        MOVE.L    A3,-(SP)
        MOVEQ     #0,D0
        MOVE.B    D0,-(SP)
        JSR       PWriteDDP(PC)                 ; PWriteDDP, synchronous
        MOVE.W    (SP)+,D0
        MOVEM.L   -$1A(A6),A3-A4
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; get_image                                                                                 $01EA3E
;
; Gets a boot image from a server. It finds the server, sends it the user request, and then asks for
; the blocks of the image. BootListen puts the blocks into memory in the interrupt. This routine
; only sends a new request for the blocks that are not there. It does this when no packet came for
; some time, or no new block for 50 times as long. During this time, the 3 icons show the progress.
;
; The time without a packet (atlRetrans) starts at 1/8 of giTimeout. After the first request without
; a result it is 2 * atlRoundTrip, and after each more of them it doubles. The routine stops when
; that time is not less than giTimeout. atlBackOff does not get smaller when new blocks come in.
; Thus the number of requests without a result has a limit for the full image.
;
; Some faults: after an error of MPPOpen or DDPOpenSocket, the routine does not put A5 back and does
; not close the port. Both then point into a frame that is not there. The Device Manager restores A5
; after the control call, but the 2 regions of the port stay in the heap. An image of 1 block always
; causes a division by 0 at $01EC58, before the first image request. And at the end, atBootStore
; keeps the address of the listener record, which is not there after the return. Apple's source of
; 1994 writes -1 to it. The code also removes 20 bytes of arguments at $01EAD2, but only 16 are
; there. BootStorage removes its own argument. The saved D4 is then below SP, and the caller gets a
; different D4. The Device Manager restores D4 too.
;
; In:    4(SP).L    the ticks to wait
;        8(SP).L    the number of the server, in the low word
;        $C(SP).L   the packet with the user request. The caller put the type of the computer and
;                   the user name in it
;        $10(SP).L  the times for the name lookup: bits 7-4 = the number of packets, bits 3-0 = the
;                   interval / 4. 0 = 1 packet, interval 4
;        $14(SP).L  where to write the address of the image
;        $18(SP).L  where to write the address of the server
;        $1C(SP).L  where to write the user reply, atReplySize bytes
; Out:   D0.L  0, atTooBig, atNotFound, atTimedOut, portInUse, portNotCf, or an error of .MPP
;        The memory of the image  the caller must release it. After atTimedOut too, the caller gets
;                                 its address
; Uses:  D0-D2, D4, A0, A1. After an error of .MPP also A5
; Name:  Apple, GetServer.c:511
; Apple: OS/NetBoot/GetServer.c:511-669
;---------------------------------------------------------------------------------------------------
get_image:
        LINK.W    A6,#-$80C
        MOVEM.L   D4-D7/A3-A4,-(SP)
        ; Prepare the registers, QuickDraw and the listener record.
        MOVEA.L   giUserReq(A6),A4              ; A4 = the user request
        MOVE.L    giTimeout(A6),D5
        LEA       giBitmap(A6),A3
        CLR.W     giSocket(A6)
        MOVEQ     #0,D4                         ; D4 = the result
        PEA       gwSize
        MOVEQ     #0,D0
        MOVE.L    D0,-(SP)
        PEA       giGraf(A6)
        JSR       glMemset(PC)                  ; memset: fill the record with 0
        JSR       myGetA5(PC)                   ; myGetA5
        MOVE.L    D0,giOldA5(A6)
        PEA       giGraf(A6)
        JSR       setupGrafWorld(PC)
        MOVE.W    #-1,giListen+atlImageID(A6)
        MOVE.W    #1,giListen+atlMachine(A6)    ; 1 = a Macintosh (MACHINE_MAC of Apple)
        MOVE.L    A3,giListen+atlBitmap(A6)
        CLR.W     giListen+atlLastBlock(A6)
        CLR.W     giListen+atlReceived(A6)
        MOVEQ     #0,D0
        MOVE.L    D0,giListen+atlBuffer(A6)
        CLR.W     giListen+atlBlockSize(A6)
        MOVE.L    D0,giListen+atlTraffic(A6)
        MOVE.L    D0,giListen+atlProgress(A6)
        MOVE.L    D5,D1
        ASR.L     #3,D1
        MOVE.L    D1,giListen+atlRetrans(A6)    ; 1/8 of the time
        MOVE.W    #4,giListen+atlRoundTrip(A6)
        MOVE.W    #1,giListen+atlBackOff(A6)
        MOVE.L    D0,giListen+atlLastSend(A6)
        MOVEQ     #-1,D1
        MOVE.L    D1,giListen+atlServer(A6)
        PEA       giListen(A6)
        JSR       BootStorage(PC)
        ; Open .MPP and calculate the times for the lookup.
        SUBQ.L    #2,SP
        JSR       glMPPOpen(PC)                 ; MPPOpen
        MOVE.W    (SP)+,giError(A6)
        LEA       $14(SP),SP
        BEQ.S     get_image.haveMPP
        MOVE.W    giError(A6),D0
        EXT.L     D0
        BRA.W     get_image.exit                ; a fault: A5 and the port do not get their old values
get_image.haveMPP:
        TST.B     giNbpVars+3(A6)
        BEQ.S     get_image.default
        MOVEQ     #$F,D0
        AND.B     giNbpVars+3(A6),D0
        MOVEQ     #0,D1
        MOVE.B    D0,D1
        ASL.W     #2,D1
        MOVE.B    D1,giInterval(A6)
        MOVE.W    #$F0,D0
        AND.B     giNbpVars+3(A6),D0
        MOVEQ     #0,D1
        MOVE.B    D0,D1
        LSR.L     #4,D1
        MOVE.B    D1,giCount(A6)
        BRA.S     get_image.openSocket
get_image.default:
        MOVE.B    #4,giInterval(A6)
        MOVE.B    #1,giCount(A6)
        ; Open the socket. From here, BootListen gets the packets for it.
get_image.openSocket:
        MOVE.W    #atSocket,giSocket(A6)
        SUBQ.L    #2,SP
        PEA       giSocket(A6)
        PEA       BootListen(PC)
        JSR       DDPOpenSocket(PC)             ; DDPOpenSocket
        MOVE.W    (SP)+,giError(A6)
        BEQ.S     get_image.haveSocket
        MOVE.W    giError(A6),D0
        EXT.L     D0
        BRA.W     get_image.exit                ; a fault: see $01EADE
        ; Find a server.
get_image.haveSocket:
        MOVE.B    #atPktUser,(A4)
        MOVE.B    #atPktVersion,1(A4)
        MOVEQ     #0,D0
        MOVE.L    D0,aturTime(A4)
        MOVE.W    #-1,giServer(A6)
        MOVE.B    #$FF,giServer+2(A6)
        MOVE.B    #$FF,giServer+3(A6)
        PEA       giListen(A6)
        MOVE.L    A4,-(SP)
        MOVEQ     #0,D1
        MOVE.W    giServerNum+2(A6),D1
        MOVE.L    D1,-(SP)
        PEA       get_image.serverType(PC)
        MOVEQ     #0,D1
        MOVE.B    giCount(A6),D1
        MOVE.L    D1,-(SP)
        MOVEQ     #0,D1
        MOVE.B    giInterval(A6),D1
        MOVE.L    D1,-(SP)
        JSR       find_server(PC)
        MOVE.L    D0,giServer(A6)
        MOVEQ     #0,D0
        MOVE.W    giListen+atlImageID(A6),D0
        CMPI.L    #$FFFF,D0
        LEA       $18(SP),SP
        BEQ.W     get_image.notFound            ; no good answer
        MOVEQ     #-1,D0
        CMP.L     giServer(A6),D0
        BEQ.W     get_image.notFound
        ; The maximum is 4,088 blocks, but the test uses only the low word of the number - 1. The
        ; blocks without the last one must not be larger than 1/4 of the memory below BufPtr.
        MOVE.W    giListen+atlPacket+atrBlockSize(A6),giListen+atlBlockSize(A6)
        MOVE.L    giListen+atlPacket+atrImageSize(A6),D0
        SUBQ.L    #1,D0
        MOVE.W    D0,giListen+atlLastBlock(A6)
        MOVEQ     #0,D0
        MOVE.W    giListen+atlLastBlock(A6),D0
        MOVEQ     #8,D1
        JSR       glLongDiv(PC)                 ; division
        CMPI.L    #atMapBytes-1,D0
        BGE.S     get_image.tooBig
        MOVE.W    giListen+atlBlockSize(A6),D0
        MULU.W    giListen+atlLastBlock(A6),D0  ; one block less than the size of the image
        MOVE.L    D0,-(SP)
        MOVE.L    BufPtr,D0
        MOVEQ     #4,D1
        JSR       glLongDiv(PC)                 ; division
        MOVE.L    D0,D1
        MOVE.L    (SP)+,D0
        CMP.L     D0,D1
        BCC.S     get_image.getMemory
get_image.tooBig:
        MOVEQ     #atTooBig,D4
        BRA.W     get_image.err_exit
get_image.getMemory:
        SUBQ.L    #4,SP
        MOVEQ     #0,D0
        MOVE.W    giListen+atlPacket+atrBlockSize(A6),D0
        MOVE.L    D0,D1
        MOVE.L    giListen+atlPacket+atrImageSize(A6),D0
        JSR       glLongMul(PC)                 ; multiplication
        MOVE.L    D0,-(SP)
        JSR       glNewPtrSys(PC)               ; glue for _NewPtrSys. If necessary, myGrowZone makes the heap larger
        MOVE.L    (SP)+,giListen+atlBuffer(A6)
        BNE.S     get_image.prepare
        MOVEQ     #atTooBig,D4
        BRA.W     get_image.err_exit
        ; Prepare the image request, and clear the bitmap of the blocks that came in.
get_image.prepare:
        PEA       giListen(A6)
        PEA       giRequest(A6)
        JSR       makeImageRequest(PC)
        CLR.W     D6
        ADDQ.L    #8,SP
        BRA.S     get_image.clearMore
get_image.clear:
        CLR.B     0(A3,D6.W)
        ADDQ.W    #1,D6
get_image.clearMore:
        EXT.L     D6
        MOVEQ     #0,D0
        MOVE.W    giListen+atlLastBlock(A6),D0
        MOVEQ     #8,D1
        JSR       glLongDiv(PC)                 ; division
        ADDQ.L    #1,D0
        CMP.L     D6,D0
        BGT.S     get_image.clear
        BRA.W     get_image.checkEnd
        ; The loop: show the progress. Icon n appears when n thirds of the blocks are there.
get_image.loop:
        SUBQ.L    #4,SP
        _TickCount
        MOVE.L    (SP)+,D7                      ; D7 = the time now
        MOVEQ     #0,D0
        MOVE.W    giListen+atlReceived(A6),D0
        MOVE.L    D0,D1
        ADD.L     D0,D0
        ADD.L     D1,D0
        MOVEQ     #0,D1
        MOVE.W    giListen+atlLastBlock(A6),D1  ; 0 for an image of 1 block
        JSR       glLongDiv(PC)                 ; blocks * 3 / last block. A fault: a division by 0 is possible
        MOVE.W    giGraf+gwIcon(A6),D1
        EXT.L     D1
        CMP.L     D0,D1
        BGT.S     get_image.checkTime
        PEA       giGraf(A6)
        JSR       showProgress(PC)
        ADDQ.L    #4,SP
        ; Send a request if no packet came for atlRetrans ticks, or no new block for 50 times as
        ; long.
get_image.checkTime:
        MOVE.L    D7,D0
        SUB.L     giListen+atlTraffic(A6),D0
        CMP.L     giListen+atlRetrans(A6),D0
        BGT.S     get_image.request
        MOVE.L    D7,D0
        SUB.L     giListen+atlProgress(A6),D0
        MOVE.L    giListen+atlRetrans(A6),D2
        MOVE.L    D2,D1
        MULU.W    #50,D2                        ; a multiplication of a long by 50, in 2 parts
        SWAP      D1
        MULU.W    #50,D1
        SWAP      D1
        CLR.W     D1
        ADD.L     D1,D2
        CMP.L     D0,D2
        BGE.S     get_image.checkEnd            ; it is too early
get_image.request:
        TST.L     giListen+atlLastSend(A6)
        BEQ.S     get_image.send                ; the first request, or a new block came after the last one
        MOVE.W    giListen+atlBackOff(A6),D0
        ADD.W     D0,giListen+atlBackOff(A6)    ; two times larger
        MOVE.W    giListen+atlRoundTrip(A6),D0
        MULS.W    giListen+atlBackOff(A6),D0
        MOVE.L    D0,giListen+atlRetrans(A6)
get_image.send:
        MOVEQ     #0,D0
        MOVE.W    giListen+atlLastBlock(A6),D0
        MOVE.L    D0,-(SP)
        PEA       giRequest+atqData+atiBitmap(A6)
        MOVE.L    A3,-(SP)
        JSR       makeBitmap(PC)
        MOVE.L    D7,giListen+atlLastSend(A6)
        MOVE.L    D7,giListen+atlProgress(A6)
        MOVE.L    D7,giListen+atlTraffic(A6)
        PEA       giListen(A6)
        MOVE.L    giServer(A6),-(SP)
        PEA       giRequest(A6)
        JSR       sendImageRequest(PC)
        LEA       $18(SP),SP
get_image.checkEnd:
        MOVE.W    giListen+atlReceived(A6),D0
        CMP.W     giListen+atlLastBlock(A6),D0
        BHI.S     get_image.err_exit            ; all blocks are there
        CMP.L     giListen+atlRetrans(A6),D5
        BGT.W     get_image.loop
        BRA.S     get_image.err_exit            ; the server does not answer
get_image.notFound:
        MOVEQ     #atNotFound,D4
        ; The end: put QuickDraw and A5 back, and close the socket.
get_image.err_exit:
        PEA       giGraf(A6)
        JSR       killGrafWorld(PC)
        MOVE.L    giOldA5(A6),-(SP)
        JSR       mySetA5(PC)                   ; mySetA5
        TST.W     giSocket(A6)
        ADDQ.L    #8,SP
        BEQ.S     get_image.release
        SUBQ.L    #2,SP
        MOVE.W    giSocket(A6),-(SP)
        JSR       DDPCloseSocket(PC)            ; DDPCloseSocket
        MOVE.W    (SP)+,giError(A6)
get_image.release:
        TST.L     giListen+atlBuffer(A6)
        BEQ.S     get_image.giveImage
        TST.L     D4
        BEQ.S     get_image.giveImage
        MOVE.L    giListen+atlBuffer(A6),-(SP)
        JSR       glDisposPtr(PC)               ; glue for _DisposPtr
        BRA.S     get_image.result
get_image.giveImage:
        MOVEA.L   giImage(A6),A0
        MOVE.L    giListen+atlBuffer(A6),(A0)
get_image.result:
        TST.L     D4
        BEQ.S     get_image.checkAll
        MOVE.L    D4,D0
        BRA.S     get_image.exit
get_image.checkAll:
        MOVE.W    giListen+atlReceived(A6),D0
        CMP.W     giListen+atlLastBlock(A6),D0
        BHI.S     get_image.complete
        MOVEQ     #atTimedOut,D0
        BRA.S     get_image.exit
get_image.complete:
        MOVEQ     #-1,D0
        CMP.L     giServer(A6),D0
        BNE.S     get_image.good
        MOVEQ     #atNotFound,D0                ; not possible here: the code examined it before
        BRA.S     get_image.exit
get_image.good:
        MOVEA.L   giAddr(A6),A0
        MOVE.L    giServer(A6),(A0)
        PEA       giListen+atlPacket(A6)
        MOVE.L    giReply(A6),-(SP)
        PEA       atReplySize
        JSR       glBlockMove(PC)               ; glue for _BlockMove
        MOVE.L    D4,D0
get_image.exit:
        MOVEM.L   -$824(A6),D4-D7/A3-A4
        UNLK      A6
        RTS
get_image.serverType:
        DC.B 10,'BootServer',0                  ; the type of the server in its network name

;---------------------------------------------------------------------------------------------------
; BootStorage                                                                               $01ED92
;
; Writes the address of the listener record to low memory. BootListen runs in an interrupt and gets
; no argument from get_image, thus it needs a fixed place for it.
;
; In:    4(SP).L  the listener record. The routine removes it from the stack
; Out:   none
; Uses:  A0
; Name:  Apple, NewProto.a:38
; Apple: OS/NetBoot/NewProto.a:38-43
;---------------------------------------------------------------------------------------------------
BootStorage:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,atBootStore
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; BootListen                                                                                $01ED9A
;
; The socket listener for the start over the network. .MPP calls it in the interrupt for each packet
; to socket 10, when only the packet header is in memory. A block of the image goes directly from
; the SCC to its place in the image, without a buffer between them. A user reply goes to the
; listener record, and CLISTENER examines it.
;
; For a packet of type 7 it returns without a call of ReadRest. The routine discards all other
; packets, and blocks from a different server, of a different image, or with a number that is too
; high. This test uses signed numbers. Thus it accepts the block numbers $8000 to $FFFF. Such a
; packet writes to an incorrect address, and sets a bit after the end of the bitmap, if that bit is
; 0. With blocks of 512 bytes, block $8000 + n goes to the address of block n, because the 68000 has
; 24 address bits.
;
; A fault: for a block that is there already, the routine calls DOIMAGEDATA before ReadRest. The
;          trap _TickCount there changes D1 to 0 and A1 to an address below SP. ReadRest must
;          have the number of remaining bytes in D1 and the write address of the SCC in A1. Thus it
;          reads no data, and its commands for the SCC go to that address. The receiver does not get
;          its reset at the end of this packet.
;
; In:    A0, A1  the SCC read and write addresses, for ReadPacket and ReadRest
;        A2.L  the .MPP variables, with the LAP header at toRHA
;        A3.L  the byte after the packet header, in the .MPP variables
;        A4.L  ReadPacket. ReadRest is at 2(A4)
;        D1.W  the number of bytes that are not read
;        atBootStore  the listener record
; Out:   none
; Uses:  D0-D3, A0, A1, A3-A5
; Name:  Apple, NewProto.a:45
; Apple: OS/NetBoot/NewProto.a:45-208
; Doc:   Inside Macintosh, "The AppleTalk Manager", "Writing Socket Listeners"
;---------------------------------------------------------------------------------------------------
BootListen:
        MOVEM.L   D4-D7,-(SP)
        CMPI.B    #atDDPType,ddpType-ddphSzLong(A3)
        BNE.S     BootListen.trash              ; a packet of a different protocol
        CMPI.W    #6,D1
        BMI.S     BootListen.trash              ; too short
        MOVEA.L   atBootStore,A5                ; A5 = the listener record
        ; Put the address of the sender into D2: network, node, socket.
        CMPI.B    #shortDDP,toRHA+lapType(A2)
        BNE.S     BootListen.long
        MOVE.B    toRHA+lapSrcAdr(A2),D2        ; a short header has no network number
        SWAP      D2
        MOVE.W    sysNetNum(A2),D2              ; the sender is on the same network
        BRA.S     BootListen.haveNode
BootListen.long:
        MOVE.B    ddpSrcNode-ddphSzLong(A3),D2
        SWAP      D2
        MOVE.W    ddpSrcNet-ddphSzLong(A3),D2
BootListen.haveNode:
        SWAP      D2
        LSL.W     #8,D2
        MOVE.B    ddpSrcSkt-ddphSzLong(A3),D2
        ; Read the first 6 bytes of the packet to the stack: the type, the version, and 4 bytes that
        ; the type gives a meaning.
        MOVEQ     #6,D3
        SUBA.L    D3,SP
        MOVEA.L   SP,A3
        JSR       (A4)                          ; ReadPacket
        MOVE.W    (SP)+,D0                      ; the type and the version
        MOVE.L    (SP)+,D5
        SWAP      D5                            ; for a block: the block number in the high word, the image number in the low word
        ; A fault: the frame can end, or the receiver can miss a byte, directly after these 6 bytes.
        ; ReadPacket then gives an error, but D3 is 0. The code does not see that error.
        TST.W     D3
        BNE.W     BootListen.gohome             ; an error: .MPP finished the packet
        MOVE.B    D0,D3
        CMPI.B    #atPktVersion,D3
        BGT.S     BootListen.trash              ; a newer version
        LSR.W     #8,D0
        CMPI.B    #atPktImage,D0
        BNE.S     BootListen.doUserReply
        CMP.L     atlServer(A5),D2
        BNE.S     BootListen.trash
        CMP.W     atlImageID(A5),D5
        BNE.S     BootListen.trash
        SWAP      D5
        CMP.W     atlLastBlock(A5),D5
        BGT.S     BootListen.trash              ; a fault: must be BHI
        ; A good block. Is it new?
        MOVEA.L   atlBitmap(A5),A3
        MOVE.L    A3,D6
        MOVE.W    D5,D0
        BSR.W     CheckBitmap
        BEQ.S     BootListen.wantit             ; yes
        MOVEQ     #-1,D0                        ; -1 = the block is there
        MOVE.L    A5,D7
        JSR       GoListener(PC)                ; a fault: this changes D1 and A1, which ReadRest needs
BootListen.trash:
        MOVEM.L   (SP)+,D4-D7
        MOVEQ     #0,D3                         ; no space: ReadRest discards the data
        JMP       2(A4)                         ; ReadRest
        ; Read the block directly to its place in the image.
BootListen.wantit:
        MOVE.L    atlBuffer(A5),D0
        BEQ.S     BootListen.trash              ; there is no memory for the image now
        MOVEA.L   D0,A3
        MOVE.W    D5,D0
        BSR.W     getImageBuffer
        MOVE.W    atlBlockSize(A5),D3
        MOVE.L    A5,D7                         ; ReadRest changes A5
        JSR       2(A4)                         ; ReadRest
        BNE.S     BootListen.gohome             ; an error: the server must send this block again
        TST.W     D3
        BGT.S     BootListen.gohome             ; the packet is too short
        MOVEA.L   D6,A0
        MOVE.W    D5,D0
        JSR       SetBitmap(PC)
        MOVEQ     #0,D0                         ; 0 = a new block
        JSR       GoListener(PC)
        BRA.S     BootListen.gohome
        ; The other types of packet.
BootListen.doUserReply:
        CMPI.B    #atPktAck,D0
        BEQ.S     BootListen.gohome             ; get_image does not use it. The code does not call ReadRest here
        CMPI.W    #-1,atlImageID(A5)
        BNE.S     BootListen.trash              ; there is a server already
        CMPI.B    #atPktReply,D0
        BNE.S     BootListen.trash
        LEA       atlPacket(A5),A3              ; the 6 bytes are part of the reply: put them back
        MOVE.B    D0,(A3)+
        MOVE.B    D3,(A3)+
        SWAP      D5
        MOVE.L    D5,(A3)+
        MOVE.L    #ddpMaxData,D3
        MOVE.L    A5,D7
        JSR       2(A4)                         ; ReadRest
        BNE.S     BootListen.gohome
        MOVE.L    D7,-(SP)
        MOVE.L    D2,-(SP)
        JSR       CLISTENER(PC)
        LEA       8(SP),SP
BootListen.gohome:
        MOVEM.L   (SP)+,D4-D7
        RTS

;---------------------------------------------------------------------------------------------------
; GoListener                                                                                $01EE98
;
; Calls DOIMAGEDATA with its arguments on the stack.
;
; In:    D0.L  0 = a new block, -1 = the block is there already
;        D7.L  the listener record
; Out:   none
; Uses:  D0, D1, A0, A1
; Name:  Apple, NewProto.a:210
; Apple: OS/NetBoot/NewProto.a:210-218
;---------------------------------------------------------------------------------------------------
GoListener:
        MOVE.L    D0,-(SP)
        MOVE.L    D7,-(SP)
        JSR       DOIMAGEDATA(PC)
        LEA       8(SP),SP
        RTS

;---------------------------------------------------------------------------------------------------
; CheckBitmap                                                                               $01EEA6
;
; Tests the bit of a block in the bitmap of the listener.
;
; In:    D0.W  the block number
;        A3.L  the bitmap
; Out:   Z     set: the bit is 0, thus the block is new
; Uses:  D0
; Name:  Apple, NewProto.a:235
; Apple: OS/NetBoot/NewProto.a:235-242
;---------------------------------------------------------------------------------------------------
CheckBitmap:
        MOVEM.L   D1,-(SP)
        MOVE.W    D0,D1
        LSR.W     #3,D0                         ; the byte
        BTST      D1,0(A3,D0.W)                 ; BTST uses only the low 3 bits of D1
        MOVEM.L   (SP)+,D1                      ; MOVEM does not change the condition codes
        RTS

;---------------------------------------------------------------------------------------------------
; SetBitmap                                                                                 $01EEB8
;
; Sets the bit of a block in the bitmap of the listener.
;
; In:    D0.W  the block number
;        A0.L  the bitmap
; Out:   none
; Uses:  D0, D1
; Name:  Apple, NewProto.a:256
; Apple: OS/NetBoot/NewProto.a:256-261
;---------------------------------------------------------------------------------------------------
SetBitmap:
        MOVE.W    D0,D1
        LSR.W     #3,D0                         ; the byte
        BSET      D1,0(A0,D0.W)
        RTS

;---------------------------------------------------------------------------------------------------
; getImageBuffer                                                                            $01EEC2
;
; Calculates the address of a block in the image.
;
; In:    D0.W  the block number
;        A3.L  the image
;        A5.L  the listener record
; Out:   A3.L  the address of the block
; Uses:  A3
; Name:  Apple, NewProto.a:278
; Apple: OS/NetBoot/NewProto.a:278-286
;---------------------------------------------------------------------------------------------------
getImageBuffer:
        MOVE.L    D0,-(SP)
        MULU.W    atlBlockSize(A5),D0
        ADDA.L    D0,A3
        MOVE.L    (SP)+,D0
        RTS
