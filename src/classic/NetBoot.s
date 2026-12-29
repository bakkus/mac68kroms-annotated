; NetBoot.s
; The start over the network: the driver .netBOOT
; (OS/NetBoot/forXO.a, NetBoot.a, NetBoot.c, BootUtils.a)
; $01D91C-$01E30A
;
; The Classic can start from a server on an AppleTalk network, without a disk. This module makes the
; server available as a disk drive. The Start Manager finds the drive, reads the boot blocks and
; mounts the disk, and does not know about the network. These drivers do the work:
;
;     .netBOOT  unit 49, the disk driver for the drive. It is in this module
;     .ATBOOT   unit 50, the protocol driver for AppleTalk (ATBoot.s). It gets the image
;
; This function is off if bit 7 of the byte at address 7 of the parameter RAM is 0. InstallNetBoot
; then does not install .netBOOT. The keys Command-Option-N-B clear this byte. The Control key stops
; the start from a server as long as the key is down.
;
; THE CALLS. The sequence is:
;
;     InstallNetBoot   installs .netBOOT. NBOpen adds a drive to the drive queue, with number 4
;                      if no other drive has it
;     NBRead           the Start Manager reads the boot blocks. netBOOTDoRead opens .ATBOOT and
;                      makes 2 control calls: get the boot blocks, and prepare the system disk
;     myExtFSFilter    the start code mounts drive 4. The drive has a file system number that is
;                      not 0, thus the call comes to the hook ToExtFS. The hook tells .ATBOOT to
;                      mount the disk, puts that disk in the place of the drive, and removes itself
;
; The protocol driver only gets and starts an image. The code in the image makes the disk that the
; computer uses after this.
;
; ERRORS. A negative error of .ATBOOT becomes offLinErr, the error of a drive without a disk. The
; Start Manager then reads the drive again after the other drives. A positive error, or no protocol
; driver, becomes noDriveErr. The Start Manager reads the drive again after this error too.
;
; PARAMETER RAM. get_PRAM reads a record of 72 bytes, which is in 5 parts (pRamTable). It has the
; type of the system, the protocol, the last error, the flags, and the data for AppleTalk. The ROM
; never sets the flags. InitUtil clears the record if the sign 'Bugs' is not in the parameter RAM.
; The network start is then off. The driver .EDisk writes different data into the last 2 parts
; (SavePrepBlock). A program must set bit 7 of byte 7. 5thColumn, a test tool of Apple of 1990, can
; do this. A second computer sends the full record through AppleTalk, and the tool writes the 5
; parts. It also reads the last errors of .netBOOT and .ATBOOT. The Developer Notes of the Macintosh
; LC and IIsi tell about a control panel for a subsequent system. This control panel is not known.
; Apple calls the last part the server name of Spectre in 1993 (OS/TrapDispatcher/Dispatch.a:22).
;
; THE SYSTEM. System 7.0.1 and 7.1.1 have a second part of the network start
; (OS/StartMgr/Boot3.a:1612-1639 of Apple). It reads the default start-up device in the parameter
; RAM. If this is -50, the number of .netBOOT, it opens the file NetBoot in the Extensions folder.
; It executes the resource 'proc' -16507 of this file. The program that writes -50 is not known. The
; control panels Startup Device and Startup Disk (3.3 to 7.2, and 7.5.3) do not write it. They show
; only mounted disks. A mounted disk from a server has the driver of its image (myExtFSFilter).
;
; MEMORY. At the open of .netBOOT, the system heap is also the application heap. Before the read of
; the boot blocks, BootRetry puts an empty application heap after it. All blocks are in the system
; heap. myGrowZone makes it larger, thus a large image has space.
;
; C CODE. The routines from rwPRAM to netBOOTDoRead are C functions. The caller puts the last
; argument on the stack first, and removes the arguments. The result is in D0. Byte and word
; arguments use a long.
;
; FAULTS. These routines have faults: InstallNetBoot, DoATBootOpen, FindNRemoveDrive,
; FindNOpenDriver, netBOOTDoRead, myExtFSFilter and myGrowZone.

        ; The block header of resource 'bbmc' 0, the same 8 bytes as in the ROM of the SE. There, the
        ; 4 pictures come after it. The Classic has no pictures, but its resource map has the entry
        ; for them ($01AFD6), with the address $01D924. DoRomEntry reads the second long at $00E722:
        ; the offset of the master pointer in the zone for the ROM resources. Thus the handle of
        ; 'bbmc' 0 points to the code of InstallNetBoot.
        DC.L      $C001428A,$00000064

;---------------------------------------------------------------------------------------------------
; InstallNetBoot                                                                            $01D924
;
; Installs and opens the driver .netBOOT, if the parameter RAM permits a start over the network. The
; keys Command-Option-N-B at the start switch this permission off for all later starts.
;
; A fault: after these keys, the code reads the flags byte to an incorrect address. MOVEA.W uses
;          only the low word of SP, and extends its sign. SP is near the middle of the RAM ($1FFC00
;          with 4 MB), thus A0 is $FFFFxxxx. The word on the stack stays 0, and the code writes 0 to
;          the parameter RAM. This clears all bits of the byte, and not only bit 7. The other bits
;          are bit 6, which .ATBOOT reads ($021BA8), 2 reserved bits and the number of retries.
;
; In:    KeyMap  the keys that are down
; Out:   D0.W  0 if the start over the network is off, or the result of the open or of WriteXPRam
; Uses:  D0
; Name:  Apple, forXO.a:22
; Apple: OS/NetBoot/forXO.a:22-74
;---------------------------------------------------------------------------------------------------
InstallNetBoot:
_bbmc_0_:
        MOVEM.L   D1-SP,-(SP)                   ; restores all registers but D0
        CLR.W     -(SP)                         ; space for the byte. It goes into the high half of the word
        MOVEA.L   SP,A0
        MOVE.L    #nbFlagsPRAM,D0
        _ReadXPRam
        MOVE.W    (SP)+,D0
        ANDI.W    #nbBootEnable<<8,D0
        BEQ.W     InstallNetBoot.done           ; the start over the network is off
        ; Compare all 128 bits of the key map. One more key that is down stops the match.
        LEA       InstallNetBoot.keys(PC),A1
        LEA       KeyMap,A0
        MOVEQ     #3,D0
InstallNetBoot.compare:
        CMPM.L    (A0)+,(A1)+
        DBNE      D0,InstallNetBoot.compare
        BNE.W     InstallNetBoot.install        ; different keys: install the driver
        ; Command-Option-N-B: clear the permission in the parameter RAM.
        CLR.W     -(SP)
        MOVEA.W   SP,A0                         ; a fault: must be MOVEA.L. The byte goes to $FFFFxxxx and not to the stack
        MOVE.L    #nbFlagsPRAM,D0
        _ReadXPRam
        ANDI.W    #$FFFF-(nbBootEnable<<8),(SP) ; the word is 0 because of the fault
        MOVEA.L   SP,A0
        MOVE.L    #nbFlagsPRAM,D0
        _WriteXPRam                             ; writes 0
        TST.W     (SP)+
        BRA.W     InstallNetBoot.done
InstallNetBoot.keys:
        DC.L      $00080000                     ; the B key
        DC.L      $00208004                     ; the N, Command and Option keys
        DC.L      0,0
InstallNetBoot.install:
        LEA       netBOOT(PC),A3
        MOVE.W    #nbUnit,D3
        BSR.W     DoDrvrOpen
        TST.W     D0
InstallNetBoot.done:
        MOVEM.L   (SP)+,D1-SP                   ; the SP in the list has no effect: the 68000 keeps the SP that it calculates
        RTS

;---------------------------------------------------------------------------------------------------
; DoDrvrOpen                                                                                $01D996
;
; Installs a driver that is in this module and opens it. _Open cannot find these drivers, because
; they are not resources. Thus the routine does the work of _Open: it makes the DCE, copies the
; header of the driver to it, and calls the open routine.
;
; The search for an empty unit has no end test. This has no effect here, because the table has 64
; units. If the open routine gives an error, the DCE stays in the unit table with the flag dOpened.
; See DoATBootOpen for the effect.
;
; In:    A3.L  the driver header
;        D3.W  the first unit number to try
; Out:   D0.L  0, or the error of DrvrInstall or of the open routine. The condition codes agree with
;        the low word
;        D1.W  the reference number, if DrvrInstall gave no error
; Uses:  D0, D1, D3, A0-A2, and what the open routine of the driver changes
; Name:  Apple, forXO.a:76
; Apple: OS/NetBoot/forXO.a:76-121
;---------------------------------------------------------------------------------------------------
DoDrvrOpen:
        LSL.W     #2,D3                         ; offset in the unit table
        MOVEA.L   UTableBase,A0
DoDrvrOpen.tryUnit:
        TST.L     0(A0,D3.W)
        BEQ.S     DoDrvrOpen.empty
        ADDQ.W    #4,D3
        BRA.S     DoDrvrOpen.tryUnit
DoDrvrOpen.empty:
        LSR.W     #2,D3                         ; the unit number again
        SUBA.W    #ioQElSize,SP                 ; a parameter block for the open routine
        MOVEA.L   SP,A0
        CLR.B     ioPermssn(A0)
        MOVE.W    D3,D0
        ADDQ.W    #1,D0                         ; reference number = -(unit + 1)
        NEG.W     D0
        MOVE.W    D0,ioRefNum(A0)
        _DrvrInstall                            ; an empty DCE. The parameter is D0
        BNE.S     DoDrvrOpen.error
        MOVEA.L   UTableBase,A1
        MOVE.W    D3,D0
        LSL.W     #2,D0
        MOVEA.L   0(A1,D0.W),A2                 ; A2 = handle to the DCE
        MOVEA.L   A2,A0
        _HLock                                  ; it stays locked: the drivers keep pointers into it
        ; Copy the header of the driver to the DCE.
        MOVEA.L   (A2),A1
        MOVEA.L   A3,A2
        MOVE.L    A2,dCtlDriver(A1)             ; a pointer, as for each driver in ROM
        MOVE.W    (A2)+,dCtlFlags(A1)
        CLR.B     dCtlFlags+1(A1)               ; not in RAM, not open, not active
        MOVE.L    (A2)+,dCtlDelay(A1)           ; also dCtlEMask
        MOVE.W    (A2)+,dCtlMenu(A1)
        BSET      #dOpened,dCtlFlags+1(A1)      ; before the open routine knows if it is good
        MOVE.W    drvrOpen(A3),D1
        MOVEA.L   SP,A0                         ; the open routine gets the parameter block in A0 and the DCE in A1
        MOVEQ     #0,D0
        JSR       0(A3,D1.W)                    ; call the open routine
        MOVE.W    ioRefNum(SP),D1
DoDrvrOpen.error:
        ADDA.W    #ioQElSize,SP
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; DoATBootOpen                                                                              $01DA04
;
; Opens the driver .ATBOOT for FindNOpenDriver. If unit 50 already has it, the routine gives only
; the reference number.
;
; A fault: the driver also stays in unit 50 if its open gives an error (see DoDrvrOpen). Thus the
;          first call gives 0, but the next call gives -51 as for a good open. The Start Manager
;          reads the drive again in the next search, because BootMask has no bit for it. The open
;          does not occur again, but get_image tries to open .MPP again.
;
; In:    4(SP).L  a parameter block. The routine does not use it
; Out:   D0.W  the reference number of .ATBOOT, or 0 for an error
; Uses:  D0
; Name:  Apple, forXO.a:132
; Apple: OS/NetBoot/forXO.a:132-157
;---------------------------------------------------------------------------------------------------
DoATBootOpen:
        MOVEM.L   D1-SP,-(SP)
        LEA       ATBOOT(PC),A3
        MOVE.W    #atUnit,D3
        LSL.W     #2,D3
        MOVEA.L   UTableBase,A0
        MOVE.L    0(A0,D3.W),D0
        BEQ.S     DoATBootOpen.open             ; the unit is empty
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        CMPA.L    dCtlDriver(A0),A3
        BNE.S     DoATBootOpen.open             ; a different driver is there
        MOVE.W    #-(atUnit+1),D1
        BRA.S     DoATBootOpen.ok
DoATBootOpen.open:
        MOVE.W    #atUnit,D3
        BSR.W     DoDrvrOpen
        BEQ.S     DoATBootOpen.ok
        CLR.W     D0                            ; 0 = error
        BRA.W     DoATBootOpen.done
DoATBootOpen.ok:
        MOVE.W    D1,D0
DoATBootOpen.done:
        MOVEM.L   (SP)+,D1-SP
        RTS
netBOOT:
        ; The driver .netBOOT. It is a disk driver for a disk that does not exist: it puts drive 4
        ; into the drive queue, and a read of the boot blocks starts the work on the network.
        DC.W      $4500                         ; drvrFlags: dNeedLock, dCtlEnable, dReadEnable
        DC.W      0                             ; drvrDelay: no periodic call
        DC.W      0                             ; drvrEMask: no events
        DC.W      0                             ; drvrMenu: no menu
        DC.W      NBOpen-netBOOT
        DC.W      NBRead-netBOOT                ; prime. The flags have no dWritEnable
        DC.W      NBControl-netBOOT
        DC.W      NBAnRTS-netBOOT               ; status
        DC.W      NBClose-netBOOT
        DC.B      8,'.netBOOT',0
        DC.B      2,0                           ; sub version number 2, no main version number

;---------------------------------------------------------------------------------------------------
; NBOpen                                                                                    $01DA60
;
; The open routine of .netBOOT. It makes the variables and calls netBOOTDoOpen, which puts a drive
; into the drive queue. If the driver has its variables, it does nothing. .ATBOOT opens .netBOOT
; again to get its reference number. The driver is then open, and _Open does not call this routine.
;
; The routine ignores the result of netBOOTDoOpen. If there is no memory for the drive, the driver
; stays open without a drive.
;
; In:    A0.L  the parameter block
;        A1.L  the DCE
; Out:   D0.L  0, or openErr if there is no memory
; Uses:  D0-D2, A0-A2
; Name:  Apple, NetBoot.a:101
; Apple: OS/NetBoot/NetBoot.a:101-141
;---------------------------------------------------------------------------------------------------
NBOpen:
        MOVE.L    A1,-(SP)
        MOVE.L    dCtlStorage(A1),D1
        BNE.S     NBOpen.opened                 ; the driver is open
        MOVEA.L   A0,A2                         ; A2 = the parameter block
        MOVE.L    #nbVarSize,D0
        _NewPtrSysClear
        BNE.S     NBOpen.noMemory
        MOVE.L    A0,D1
        MOVEA.L   (SP),A1
        MOVE.L    A0,dCtlStorage(A1)
        MOVEQ     #0,D0
        MOVE.W    ioRefNum(A2),D0
        MOVE.L    A0,-(SP)                      ; C arguments: the last one goes on the stack first
        MOVE.L    D0,-(SP)
        JSR       netBOOTDoOpen(PC)
        ADDQ.L    #8,SP
NBOpen.opened:
        MOVEQ     #0,D0
        ADDQ.L    #4,SP                         ; remove the DCE
        RTS
NBOpen.noMemory:
        MOVEA.L   (SP)+,A1
        MOVE.L    dCtlStorage(A1),D1            ; always 0 here: the code came from a DCE without variables
        BEQ.S     NBOpen.error
        MOVEA.L   D1,A0
        _DisposPtr
NBOpen.error:
        MOVE.W    #openErr,D0
        RTS

;---------------------------------------------------------------------------------------------------
; NBDeadRTS                                                                                 $01DAA4
;
; An RTS that the code cannot get to. In Apple's source, NBOpen ends with two of them.
;
; Uses:  none
; Name:  ours
; Apple: OS/NetBoot/NetBoot.a:143
;---------------------------------------------------------------------------------------------------
NBDeadRTS:
        RTS

;---------------------------------------------------------------------------------------------------
; NBClose                                                                                   $01DAA6
;
; The close routine of .netBOOT. It removes the drive, closes the protocol driver, and releases the
; variables.
;
; In:    A1.L  the DCE
; Out:   D0.L  0, or closErr. netBOOTDoClose always gives 0
; Uses:  D0, D1, A0
; Name:  Apple, NetBoot.a:155
; Apple: OS/NetBoot/NetBoot.a:155-168
;---------------------------------------------------------------------------------------------------
NBClose:
        MOVE.L    dCtlStorage(A1),D1
        BEQ.S     NBAnRTS                       ; no variables: the driver is closed
        MOVE.L    A1,-(SP)
        MOVE.W    dCtlRefNum(A1),D0             ; the high word is 0 from GoDriver. netBOOTDoClose reads only the low word
        MOVE.L    D0,-(SP)
        MOVE.L    D1,-(SP)
        JSR       netBOOTDoClose(PC)
        ADDQ.L    #8,SP
        MOVEA.L   (SP)+,A1
        CLR.L     dCtlStorage(A1)
        TST.L     D0
        BEQ.S     NBAnRTS
        MOVEQ     #closErr,D0

;---------------------------------------------------------------------------------------------------
; NBAnRTS                                                                                   $01DAC8
;
; The status routine of .netBOOT: it does nothing. It is also the end of NBClose. A status call
; through this driver never ends correctly, because the routine does not jump to JIODone. The driver
; flags do not permit status calls.
;
; Uses:  none
; Name:  Apple, NetBoot.a:169
; Apple: OS/NetBoot/NetBoot.a:169
;---------------------------------------------------------------------------------------------------
NBAnRTS:
        RTS

;---------------------------------------------------------------------------------------------------
; NBControl                                                                                 $01DACA
;
; The control routine of .netBOOT. It gives offLinErr for each call, also for the eject call of the
; Start Manager.
;
; In:    A0.L  the parameter block
;        A1.L  the DCE
; Out:   D0.W  offLinErr
; Uses:  D0, D1, A0, A3, and what the routine at JIODone changes
; Name:  Apple, NetBoot.a:181
; Apple: OS/NetBoot/NetBoot.a:181-183
;---------------------------------------------------------------------------------------------------
NBControl:
        MOVE.W    #offLinErr,D0
        BRA.S     NBGoHome

;---------------------------------------------------------------------------------------------------
; NBRead                                                                                    $01DAD0
;
; The prime routine of .netBOOT. The Start Manager reads the boot blocks of the drive, and this
; routine gets them from a server. netBOOTDoRead does the work. During this time, myGrowZone makes
; the system heap larger when it has no space.
;
; The Control key stops the start over the network as long as it is down. The Start Manager gets
; offLinErr, as from a drive without a disk, and tries the drive again in the next search.
;
; In:    A0.L  the parameter block
;        A1.L  the DCE
; Out:   D0.W, ioResult  0, offLinErr = try again later, or noDriveErr
; Uses:  D0-D2, A0, A2, A3, and what the protocol driver and the routine at JIODone change
; Name:  Apple, NetBoot.a:201
; Apple: OS/NetBoot/NetBoot.a:201-237
;---------------------------------------------------------------------------------------------------
NBRead:
        BTST      #3,KeyMap+7                   ; the Control key
        BEQ.W     NBRead.go
        MOVE.W    #offLinErr,D0
        BRA.W     NBGoHome
NBRead.go:
        MOVE.L    dCtlStorage(A1),D1
        BEQ.S     NBGoHome                      ; the driver has no variables. D0 is 0 from GoDriver: the read ends with no error
        MOVEM.L   A0-A1,-(SP)
        MOVEA.L   SysZone,A1
        MOVE.L    A1,TheZone                    ; all memory comes from the system heap
        MOVE.L    gzProc(A1),-(SP)
        LEA       myGrowZone(PC),A2
        MOVE.L    A2,gzProc(A1)
        MOVE.L    A0,-(SP)
        MOVE.L    D1,-(SP)
        JSR       netBOOTDoRead(PC)
        ADDQ.L    #8,SP
        MOVEA.L   SysZone,A0
        MOVE.L    (SP)+,gzProc(A0)
        MOVEM.L   (SP)+,A0-A1
NBGoHome:
        MOVE.W    D0,ioResult(A0)
        MOVEA.L   JIODone,A3
        JMP       (A3)

;---------------------------------------------------------------------------------------------------
; rwPRAM                                                                                    $01DB20
;
; Reads or writes the record of the start over the network in the parameter RAM. It only calls
; TestPRam. In this ROM, get_PRAM is its only caller, thus it always reads.
;
; In:    4(SP).L  the record, bvSize bytes
;        8(SP).W  not used. The selector is the low word of this long: 1 = read, 0 = write
; Out:   D0.L  0, always
; Uses:  D0-D2, A0, A1
; Name:  Apple, NetBoot.c:52
; Apple: OS/NetBoot/NetBoot.c:52-57
;---------------------------------------------------------------------------------------------------
rwPRAM:
        LINK.W    A6,#0
        MOVE.L    A3,-(SP)
        MOVEA.L   8(A6),A3
        MOVE.W    $E(A6),D0                     ; the selector
        EXT.L     D0
        MOVE.L    D0,-(SP)
        MOVE.L    A3,-(SP)
        JSR       TestPRam(PC)
        MOVEQ     #0,D0
        MOVEA.L   -4(A6),A3                     ; the A3 of the caller
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; get_PRAM                                                                                  $01DB42
;
; Makes a record in the system heap and reads the parameter RAM of the start over the network into
; it. The caller must release the record. Its first 4 bytes are the system, the protocol, the last
; error and the flags. The data for AppleTalk follows them.
;
; In:    4(SP).L  where to write the address of the record
; Out:   D0.W  0, or the error of the Memory Manager
;        The variable of the caller: the address of the record, or 0
; Uses:  D0-D2, A0, A1
; Name:  Apple, NetBoot.c:69
; Apple: OS/NetBoot/NetBoot.c:69-78
;---------------------------------------------------------------------------------------------------
get_PRAM:
        MOVE.L    A3,-(SP)
        MOVEA.L   8(SP),A3
        SUBQ.L    #4,SP                         ; space for the result
        MOVEQ     #bvSize,D0
        MOVE.L    D0,-(SP)
        JSR       glNewPtrSysClear(PC)          ; glue for _NewPtrSysClear
        MOVE.L    (SP)+,(A3)
        BNE.S     get_PRAM.read
        SUBQ.L    #2,SP                         ; glue of MemError. This detour through the stack has no other effect
        MOVE.W    MemErr,(SP)
        MOVE.W    (SP)+,D0
        BRA.S     get_PRAM.exit
get_PRAM.read:
        MOVEQ     #1,D0                         ; 1 = read
        MOVE.L    D0,-(SP)
        MOVE.L    (A3),-(SP)
        JSR       rwPRAM(PC)
        MOVEQ     #0,D0
        ADDQ.L    #8,SP
get_PRAM.exit:
        MOVEA.L   (SP)+,A3
        RTS

;---------------------------------------------------------------------------------------------------
; find_BPTentry                                                                             $01DB72
;
; Asks the Slot Manager for a card that can start the computer over a network with this protocol. It
; gives the slot, the IDs and the name of the driver on that card.
;
; The Classic has no slots and no Slot Manager. FindNOpenDriver looks for the trap first, thus this
; routine never runs on it.
;
; In:    4(SP).L    the protocol, in the low byte. It is the software type of the slot resource
;        8(SP).L    where to write the slot, 1 byte
;        $C(SP).L   where to write the ID of the slot resource
;        $10(SP).L  where to write the ID of the external device
;        $14(SP).L  where to write the name of the driver
; Out:   D0.W  0, or the error of the Slot Manager
; Uses:  D0, D1, A0, A1
; Name:  Apple, NetBoot.c:88
; Apple: OS/NetBoot/NetBoot.c:88-128
;---------------------------------------------------------------------------------------------------
find_BPTentry:
        LINK.W    A6,#-$38
        MOVEM.L   D7/A3-A4,-(SP)
        MOVEA.L   $10(A6),A4
        MOVEA.L   $C(A6),A3
        MOVEQ     #-nbSpBlk,D0
        MOVE.L    D0,-(SP)
        PEA       nbSpBlk(A6)
        JSR       pdbzero(PC)
        MOVE.W    #$28,nbSpBlk+spCategory(A6)   ; category 40: a start device (CatBoot of Apple)
        MOVE.W    #1,nbSpBlk+spCType(A6)        ; type 1: over a network (TypRemote of Apple)
        MOVEQ     #0,D0
        MOVE.B    $B(A6),D0                     ; the protocol
        MOVE.W    D0,nbSpBlk+spDrvrSW(A6)
        MOVE.B    #1,nbSpBlk+spTBMask(A6)       ; do not compare the type of the hardware
        SUBQ.L    #2,SP
        PEA       nbSpBlk(A6)
        JSR       glSNextTypesRsrc(PC)          ; SNextTypeSRsrc: the first card that agrees
        MOVE.W    (SP)+,D7
        BEQ.S     find_BPTentry.found
        MOVE.W    D7,D0                         ; no such card
        BRA.S     find_BPTentry.exit
find_BPTentry.found:
        MOVE.L    $18(A6),nbSpBlk+spResult(A6)  ; memory for the name
        SUBQ.L    #2,SP
        PEA       nbSpBlk(A6)
        JSR       glSReadDrvrName(PC)           ; SReadDrvrName
        MOVE.W    (SP)+,D7
        MOVE.B    nbSpBlk+spSlot(A6),(A3)
        MOVE.B    nbSpBlk+spId(A6),(A4)
        MOVEA.L   $14(A6),A0
        MOVE.B    nbSpBlk+spExtDev(A6),(A0)
        MOVE.W    D7,D0
find_BPTentry.exit:
        MOVEM.L   -$44(A6),D7/A3-A4
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; FindNOpenDriver                                                                           $01DBEA
;
; Opens the driver for the protocol in the parameter RAM. Protocol 1 is AppleTalk, and its driver
; .ATBOOT is in this ROM. For another protocol, the driver must be on a card. The Classic has no
; slots, thus only protocol 1 is possible. Apple's source calls protocol 0 the default, but this
; code does not accept it.
;
; The code is not safe. It does not examine the error of get_PRAM: without memory it reads the
; protocol at address 1. And on the way through .ATBOOT it does not set D7, the error. D7 has the
; value of the caller, which is 0 in netBOOTDoRead.
;
; In:    4(SP).L  the .netBOOT variables
; Out:   D0.W  0, openErr, -10 = no driver for this protocol, or an error of the Slot Manager or of
;        the open
;        nbProto, nbProtoRefNum  the protocol and its driver
; Uses:  D0-D2, A0, A1, and what the open routine of the driver changes
; Name:  Apple, NetBoot.c:144
; Apple: OS/NetBoot/NetBoot.c:144-201
;---------------------------------------------------------------------------------------------------
FindNOpenDriver:
        LINK.W    A6,#-$7A
        MOVEM.L   D7/A3-A4,-(SP)
        LEA       nbfName(A6),A4                ; A4 = the name
        MOVEA.L   8(A6),A3                      ; A3 = the .netBOOT variables
        MOVEQ     #0,D0
        MOVE.L    D0,nbfPram(A6)
        PEA       nbfPram(A6)
        JSR       get_PRAM(PC)
        MOVEA.L   nbfPram(A6),A0
        MOVEQ     #nbATalk,D0
        CMP.B     bvProtocol(A0),D0
        ADDQ.L    #4,SP
        BNE.S     FindNOpenDriver.slots
        ; AppleTalk: the driver is in this ROM.
        MOVEQ     #$50,D0                       ; the size of a ParamBlockRec
        MOVE.L    D0,-(SP)
        PEA       nbfPB(A6)
        JSR       pdbzero(PC)
        LEA       FindNOpenDriver.atBootName(PC),A0
        MOVE.L    A0,nbfPB+ioNamePtr(A6)        ; DoATBootOpen does not read it
        PEA       nbfPB(A6)
        JSR       DoATBootOpen(PC)
        MOVE.W    D0,nbfPB+ioRefNum(A6)
        LEA       $C(SP),SP
        BRA.W     FindNOpenDriver.opened        ; D7 is not set here
        ; Another protocol. Look for the Slot Manager: _SlotManager and _Unimplemented must have
        ; different addresses.
FindNOpenDriver.slots:
        SUBQ.L    #4,SP
        MOVE.W    #-$5F92,-(SP)                 ; $A06E = _SlotManager, an OS trap
        MOVEQ     #0,D0
        MOVE.B    D0,-(SP)
        JSR       glNGetTrapAddress(PC)
        SUBQ.L    #4,SP
        MOVE.W    #-$5761,-(SP)                 ; $A89F = _Unimplemented
        JSR       glGetTrapAddress(PC)
        MOVE.L    (SP)+,D0
        CMP.L     (SP)+,D0
        BEQ.S     FindNOpenDriver.noSlots       ; no Slot Manager
        MOVE.L    A4,-(SP)
        PEA       nbfExtDev(A6)
        PEA       nbfID(A6)
        PEA       nbfSlot(A6)
        MOVEA.L   nbfPram(A6),A0
        MOVE.B    bvProtocol(A0),D0
        EXT.W     D0
        EXT.L     D0
        MOVE.L    D0,-(SP)
        JSR       find_BPTentry(PC)
        MOVE.W    D0,D7
        LEA       $14(SP),SP
        BNE.S     FindNOpenDriver.exit
        MOVEQ     #$24,D0                       ; the size of a SlotDevParam
        MOVE.L    D0,-(SP)
        PEA       nbfPB(A6)
        JSR       pdbzero(PC)
        MOVE.B    nbfSlot(A6),nbfPB+ioSlot(A6)
        MOVE.B    nbfID(A6),nbfPB+ioSlot+1(A6)  ; ioID
        MOVE.L    A4,nbfPB+ioNamePtr(A6)
        SUBQ.L    #2,SP
        PEA       nbfPB(A6)
        MOVEQ     #0,D0                         ; 0 = synchronous
        MOVE.B    D0,-(SP)
        JSR       glPBHOpen(PC)                 ; glue for OpenSlot
        MOVE.W    (SP)+,D7
        MOVE.B    nbfSlot(A6),nbProtoSlot(A3)
        MOVE.B    nbfID(A6),nbProtoID(A3)
        ADDQ.L    #8,SP
        BRA.S     FindNOpenDriver.opened
FindNOpenDriver.noSlots:
        MOVEQ     #-$A,D7                       ; dProtocolNotFound of Apple
        BRA.S     FindNOpenDriver.exit
FindNOpenDriver.opened:
        TST.W     D7
        BNE.S     FindNOpenDriver.failed
        TST.W     nbfPB+ioRefNum(A6)
        BNE.S     FindNOpenDriver.good
FindNOpenDriver.failed:
        TST.W     D7
        BNE.S     FindNOpenDriver.exit
        MOVEQ     #openErr,D7                   ; no error, but also no reference number
        BRA.S     FindNOpenDriver.exit
FindNOpenDriver.good:
        MOVEA.L   nbfPram(A6),A0
        MOVE.B    bvProtocol(A0),nbProto(A3)
        MOVE.W    nbfPB+ioRefNum(A6),nbProtoRefNum(A3)
FindNOpenDriver.exit:
        TST.L     nbfPram(A6)
        BEQ.S     FindNOpenDriver.result
        MOVE.L    nbfPram(A6),-(SP)
        JSR       glDisposPtr(PC)               ; glue for _DisposPtr
FindNOpenDriver.result:
        MOVE.W    D7,D0
        MOVEM.L   -$86(A6),D7/A3-A4
        UNLK      A6
        RTS
FindNOpenDriver.atBootName:
        DC.B 7,'.ATBOOT',0,0

;---------------------------------------------------------------------------------------------------
; netBOOTDoOpen                                                                             $01DD08
;
; Puts the drive of .netBOOT into the drive queue, if the flags in the parameter RAM permit a start
; over the network. The .netBOOT variables go into a field at the end of the queue element. The
; Start Manager then finds the drive in its search, and reads its boot blocks.
;
; In:    4(SP).L  the reference number of .netBOOT
;        8(SP).L  the .netBOOT variables
; Out:   D0.L  0, or openErr. No memory for the queue element is not an error
; Uses:  D0-D2, A0, A1
; Name:  Apple, NetBoot.c:208 (DOOPEN)
; Apple: OS/NetBoot/NetBoot.c:208-223
;---------------------------------------------------------------------------------------------------
netBOOTDoOpen:
        LINK.W    A6,#-4
        MOVEM.L   D6-D7/A3,-(SP)
        MOVEA.L   $C(A6),A3
        PEA       nboPram(A6)
        JSR       get_PRAM(PC)
        TST.W     D0
        ADDQ.L    #4,SP
        BNE.S     netBOOTDoOpen.noPram
        TST.L     nboPram(A6)
        BNE.S     netBOOTDoOpen.havePram
netBOOTDoOpen.noPram:
        MOVEQ     #openErr,D0
        BRA.S     netBOOTDoOpen.exit
netBOOTDoOpen.havePram:
        MOVEA.L   nboPram(A6),A0
        MOVE.B    bvFlags(A0),D7
        MOVE.L    nboPram(A6),-(SP)
        JSR       glDisposPtr(PC)
        EXT.W     D7
        EXT.L     D7
        MOVE.L    #nbBootEnable,D0
        AND.L     D7,D0
        BNE.S     netBOOTDoOpen.enabled
        MOVEQ     #openErr,D0                   ; the start over the network is off
        BRA.S     netBOOTDoOpen.exit
netBOOTDoOpen.enabled:
        SUBQ.L    #2,SP                         ; space for the result
        PEA       nbDriveSize
        MOVE.W    $A(A6),-(SP)
        MOVE.L    A3,-(SP)
        JSR       AddMyDrive(PC)
        MOVE.W    (SP)+,D6                      ; the drive number. The code does not use it
        MOVEQ     #0,D0
netBOOTDoOpen.exit:
        MOVEM.L   -$10(A6),D6-D7/A3
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; FindNRemoveDrive                                                                          $01DD6C
;
; Finds the first drive of a driver in the drive queue, removes it from the queue, and releases its
; memory.
;
; The routine has faults. The address of the queue element is 4 bytes after the start of its memory
; block, because the flags of the drive come first (AddMyDrive). _DisposPtr thus gets an incorrect
; address and gives memWZErr, and the block stays in the heap. And after myExtFSFilter, the element
; has the reference number of the new driver. Thus the routine does not find it. No code of this ROM
; closes .netBOOT, but the code from a server can do it.
;
; In:    4(SP).L  the reference number of the driver
; Out:   none
; Uses:  D0, A0, A1
; Name:  Apple, NetBoot.c:230
; Apple: OS/NetBoot/NetBoot.c:230-244
;---------------------------------------------------------------------------------------------------
FindNRemoveDrive:
        MOVEM.L   D7/A3-A4,-(SP)
        MOVE.W    $12(SP),D7
        MOVEA.W   #DrvQHdr,A4
        MOVEA.L   qHead(A4),A3
        BRA.S     FindNRemoveDrive.test
FindNRemoveDrive.next:
        MOVEA.L   (A3),A3
FindNRemoveDrive.test:
        CMPA.L    qTail(A4),A3
        BEQ.S     FindNRemoveDrive.end          ; the last element
        CMP.W     dQRefNum(A3),D7
        BNE.S     FindNRemoveDrive.next
FindNRemoveDrive.end:
        CMP.W     dQRefNum(A3),D7
        BNE.S     FindNRemoveDrive.exit
        SUBQ.L    #2,SP
        MOVE.L    A3,-(SP)
        MOVE.L    A4,-(SP)
        JSR       glDequeue(PC)                 ; glue for _Dequeue
        MOVE.L    A3,-(SP)
        JSR       glDisposPtr(PC)               ; glue for _DisposPtr. A fault: the block starts at A3 - 4
        ADDQ.L    #2,SP
FindNRemoveDrive.exit:
        MOVEM.L   (SP)+,D7/A3-A4
        RTS

;---------------------------------------------------------------------------------------------------
; netBOOTDoClose                                                                            $01DDAA
;
; Closes .netBOOT: it removes the drive, closes the protocol driver and the graphics port, and
; releases the variables. No code in this module makes such a port.
;
; In:    4(SP).L  the .netBOOT variables
;        8(SP).L  the reference number of .netBOOT, in the low word
; Out:   D0.L  0, always. The routine ignores the errors
; Uses:  D0, D1, A0, A1, and what the close routine of the protocol driver changes
; Name:  Apple, NetBoot.c:256 (DOCLOSE)
; Apple: OS/NetBoot/NetBoot.c:256-283
;---------------------------------------------------------------------------------------------------
netBOOTDoClose:
        LINK.W    A6,#-$50
        MOVEM.L   D7/A3,-(SP)
        MOVEA.L   8(A6),A3
        MOVE.W    $E(A6),D0
        EXT.L     D0
        MOVE.L    D0,-(SP)
        JSR       FindNRemoveDrive(PC)
        TST.W     nbProtoRefNum(A3)
        ADDQ.L    #4,SP
        BEQ.S     netBOOTDoClose.port           ; the protocol driver is not open
        MOVEQ     #0,D0
        MOVE.L    D0,nbcPB+ioCompletion(A6)
        MOVE.W    nbProtoRefNum(A3),nbcPB+ioRefNum(A6)
        SUBQ.L    #2,SP
        PEA       nbcPB(A6)
        MOVEQ     #0,D1
        MOVE.B    D1,-(SP)
        JSR       glPBClose(PC)                 ; glue for _Close
        MOVE.W    (SP)+,D7
netBOOTDoClose.port:
        TST.L     nbMyPort(A3)
        BEQ.S     netBOOTDoClose.free
        MOVE.L    nbMyPort(A3),-(SP)
        _ClosePort
        MOVE.L    nbMyPort(A3),-(SP)
        JSR       glDisposPtr(PC)               ; glue for _DisposPtr
        MOVEQ     #0,D0
        MOVE.L    D0,nbMyPort(A3)
netBOOTDoClose.free:
        MOVE.L    A3,-(SP)
        JSR       glDisposPtr(PC)
        MOVEQ     #0,D0
        MOVEM.L   -$58(A6),D7/A3
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; netBOOTDoRead                                                                             $01DE12
;
; Gets the boot blocks for the Start Manager. It opens the protocol driver and makes two control
; calls to it. The first gets the boot blocks from a server, and the second gets the system disk
; ready. Then the routine puts myExtFSFilter into ToExtFS, because the system disk is not a disk
; that the file system can mount.
;
; A negative error of the protocol driver becomes offLinErr: the Start Manager tries the drive
; again. A positive error, or no protocol driver, becomes noDriveErr. The Start Manager reads the
; drive again after each of the 2 errors.
;
; A fault: the hook goes in although the second call gives an error. The next read then saves the
;          address of myExtFSFilter as the old hook. The hook of an external file system, if one was
;          there, is then not known, and myExtFSFilter stays in ToExtFS after its work.
;
; In:    4(SP).L  the .netBOOT variables
;        8(SP).L  the parameter block of the read
; Out:   D0.W  0, offLinErr or noDriveErr
;        ioActCount of the parameter block  from the protocol driver
; Uses:  D0-D2, A0, A1, and what the protocol driver changes
; Name:  Apple, NetBoot.c:304 (DOREAD)
; Apple: OS/NetBoot/NetBoot.c:304-360
;---------------------------------------------------------------------------------------------------
netBOOTDoRead:
        LINK.W    A6,#-$82
        MOVEM.L   D7/A3-A4,-(SP)
        MOVEA.L   8(A6),A4
        MOVEA.L   $C(A6),A3
        CLR.W     D7                            ; no error. FindNOpenDriver needs this 0 too
        MOVE.W    #$FF,D0
        AND.W     ioTrap(A3),D0
        CMPI.W    #aRdCmd,D0
        BEQ.S     netBOOTDoRead.read
        MOVEQ     #noDriveErr,D0                ; not a read
        BRA.W     netBOOTDoRead.exit
netBOOTDoRead.read:
        MOVE.L    A4,-(SP)
        JSR       FindNOpenDriver(PC)
        MOVE.W    D0,D7
        ADDQ.L    #4,SP
        BEQ.S     netBOOTDoRead.haveDriver
        MOVEQ     #noDriveErr,D0
        BRA.W     netBOOTDoRead.exit
netBOOTDoRead.haveDriver:
        MOVE.W    nbProtoRefNum(A4),nbcPB+ioRefNum(A6)
        BNE.S     netBOOTDoRead.control
        MOVEQ     #noDriveErr,D0
        BRA.W     netBOOTDoRead.exit
        ; The first control call has the fields of the read at their usual places. For _Control
        ; these are parameters after csCode.
netBOOTDoRead.control:
        MOVE.W    #nbGetBootBlocks,nbcPB+csCode(A6)
        MOVEQ     #0,D0
        MOVE.L    D0,nbcPB+ioCompletion(A6)
        MOVE.L    ioReqCount(A3),nbcPB+ioReqCount(A6)
        MOVE.W    ioPosMode(A3),nbcPB+ioPosMode(A6)
        MOVE.L    ioPosOffset(A3),nbcPB+ioPosOffset(A6)
        MOVE.L    ioBuffer(A3),nbcPB+ioBuffer(A6)
        MOVE.L    nbIOMisc(A3),nbcPB+nbIOMisc(A6)
        SUBQ.L    #2,SP
        PEA       nbcPB(A6)
        MOVEQ     #0,D1
        MOVE.B    D1,-(SP)
        JSR       glPBControl(PC)               ; glue for _Control
        MOVE.W    (SP)+,D7
        BNE.S     netBOOTDoRead.result
        MOVE.W    #nbGetSysVol,nbrPB2+csCode(A6)
        MOVE.W    nbProtoRefNum(A4),nbrPB2+ioRefNum(A6)
        SUBQ.L    #2,SP
        PEA       nbrPB2(A6)
        MOVEQ     #0,D0
        MOVE.B    D0,-(SP)
        JSR       glPBControl(PC)               ; glue for _Control
        MOVE.W    (SP)+,D7
        ; Put the filter for MountVol in. The code does not look at D7 first.
        MOVE.L    ToExtFS,nbOldToExtFS(A4)
        LEA       myExtFSFilter(PC),A0
        MOVE.L    A0,ToExtFS
netBOOTDoRead.result:
        TST.W     D7
        BEQ.S     netBOOTDoRead.done
        MOVE.W    D7,nbLastError(A4)
        BLE.S     netBOOTDoRead.tryAgain
        MOVEQ     #noDriveErr,D0                ; more than 0. The Start Manager tries again after this error too
        BRA.S     netBOOTDoRead.setError
netBOOTDoRead.tryAgain:
        MOVEQ     #offLinErr,D0                 ; negative: try again
netBOOTDoRead.setError:
        MOVE.W    D0,D7
netBOOTDoRead.done:
        MOVE.L    nbcPB+ioActCount(A6),ioActCount(A3)
        MOVE.W    D7,D0
netBOOTDoRead.exit:
        MOVEM.L   -$8E(A6),D7/A3-A4
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; TestPRam                                                                                  $01DEE2
;
; The C interface to the parameter RAM of the start over the network.
;
; In:    4(SP).L  the record, bvSize bytes
;        8(SP).L  0 = write, all other values = read
; Out:   D0.L  0 if the clock chip has no extended parameter RAM. rwPRAM does not use the result
; Uses:  D0-D2, A0, A1
; Name:  Apple, BootUtils.a:53
; Apple: OS/NetBoot/BootUtils.a:53-62
;---------------------------------------------------------------------------------------------------
TestPRam:
        MOVEA.L   4(SP),A0
        MOVE.L    8(SP),D0
        BEQ.S     TestPRam.write
        BSR.S     NBReadPRAM
        BRA.S     TestPRam.exit
TestPRam.write:
        BSR.S     NBWritePRAM
TestPRam.exit:
        RTS
pRamTable:
        ; The 5 parts of the record in the parameter RAM. The high word is the number of bytes,
        ; and the low word is the address. The comments of this table in Apple's source name
        ; different data (BootUtils.a:78-82). The first 3 parts are a password there. The last 2
        ; parts are the names of a user and a server, and .EDisk uses them for these names
        ; (SavePrepBlock). The network start keeps different data in the same bytes.
        DC.L      $00040004                     ; the system, the protocol, the last error, the flags
        DC.L      $000300AB                     ; data for AppleTalk, with the next 3 parts
        DC.L      $000100BC
        DC.L      $00200020
        DC.L      $0020008B

;---------------------------------------------------------------------------------------------------
; NBReadPRAM                                                                                $01DF08
;
; Reads the 5 parts of the record from the parameter RAM.
;
; In:    A0.L  memory for bvSize bytes
; Out:   D0.L  the result of the last read, or 0 if there is no extended parameter RAM
; Uses:  D0-D2, A0, A1
; Name:  Apple, BootUtils.a:84 (ReadPRAM)
; Apple: OS/NetBoot/BootUtils.a:84-97
;---------------------------------------------------------------------------------------------------
NBReadPRAM:
        MOVEQ     #0,D0
        BTST      #hwCbClock,HWCfgFlags         ; the new clock chip. For memory, BTST uses bit 14 - 8 = 6 of this byte
        BEQ.S     NBReadPRAM.exit
        LEA       pRamTable(PC),A1
        MOVEQ     #4,D1                         ; 5 parts
NBReadPRAM.part:
        MOVE.L    (A1)+,D0
        MOVE.L    D0,D2
        _ReadXPRam
        SWAP      D2                            ; the number of bytes
        ADDA.W    D2,A0
        DBF       D1,NBReadPRAM.part
NBReadPRAM.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; NBWritePRAM                                                                               $01DF28
;
; Writes the 5 parts of the record to the parameter RAM. No code of this ROM calls TestPRam with the
; selector for it. The clock chip test and the table are the same as in NBReadPRAM.
;
; In:    A0.L  the record, bvSize bytes
; Out:   D0.L  the result of the last write, or 0 if there is no extended parameter RAM
; Uses:  D0-D2, A0, A1
; Name:  Apple, BootUtils.a:110 (WritePRAM)
; Apple: OS/NetBoot/BootUtils.a:110-124
;---------------------------------------------------------------------------------------------------
NBWritePRAM:
        MOVEQ     #0,D0
        BTST      #hwCbClock,HWCfgFlags
        BEQ.S     NBWritePRAM.exit
        LEA       pRamTable(PC),A1
        MOVEQ     #4,D1
NBWritePRAM.part:
        MOVE.L    (A1)+,D0
        MOVE.L    D0,D2
        _WriteXPRam
        SWAP      D2                            ; the number of bytes
        ADDA.W    D2,A0
        DBF       D1,NBWritePRAM.part
NBWritePRAM.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; AddMyDrive                                                                                $01DF48
;
; Adds a drive that does not eject to the drive queue. It gives the drive the first free number from
; 4. The drive has a file system number that is not 0. Thus the file system does not mount the disk,
; and sends the call to ToExtFS.
;
; In:    4(SP).L    the value for nbDrvStorage
;        8(SP).W    the reference number of the driver
;        $A(SP).L   the number of blocks
; Out:   (SP).W     the drive number, or a negative error of the Memory Manager
; Uses:  D0, A0, A1
; Name:  Apple, BootUtils.a:125
; Apple: OS/NetBoot/BootUtils.a:125-210
;---------------------------------------------------------------------------------------------------
AddMyDrive:
        LINK.W    A6,#-ioQElSize                ; space for a parameter block that the code does not use
        LEA       DrvQHdr,A0
        MOVEQ     #nbDrive,D0
AddMyDrive.tryNumber:
        MOVEA.L   qHead(A0),A1
AddMyDrive.checkDrive:
        CMP.W     dQDrive(A1),D0
        BEQ.S     AddMyDrive.taken
        CMPA.L    qTail(A0),A1
        BEQ.S     AddMyDrive.free               ; no drive has this number
        MOVEA.L   (A1),A1
        BRA.S     AddMyDrive.checkDrive
AddMyDrive.taken:
        ADDQ.W    #1,D0
        BRA.S     AddMyDrive.tryNumber
AddMyDrive.free:
        MOVE.W    D0,nbaResult(A6)
        MOVEQ     #nbDrvSize,D0
        _NewPtrSys
        BEQ.S     AddMyDrive.fill
        MOVE.W    D0,nbaResult(A6)              ; the error
        BRA.S     AddMyDrive.exit
AddMyDrive.fill:
        MOVE.L    #$80000,(A0)+                 ; the flags before the element: the byte 8 = the disk does not come out
        MOVE.W    #1,qType(A0)                  ; 1 = dQDrvSz2 has the high word of the size
        MOVE.W    #nbFSID,dQFSID(A0)
        MOVE.W    nbaDrvSize(A6),dQDrvSz2(A0)
        MOVE.W    nbaDrvSize+2(A6),dQDrvSz(A0)
        MOVE.L    nbaStorage(A6),nbDrvStorage(A0)
        MOVE.W    nbaResult(A6),D0
        SWAP      D0
        MOVE.W    nbaDrvrRef(A6),D0
        _AddDrive
AddMyDrive.exit:
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$A,SP                        ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; pdbzero                                                                                   $01DFB4
;
; Fills memory with zeros, for the C functions.
;
; In:    4(SP).L  the memory
;        8(SP).L  the number of bytes, at most 65,536
; Out:   none
; Uses:  D0, D1, A0
; Name:  Apple, BootUtils.a:231
; Apple: OS/NetBoot/BootUtils.a:231-242
;---------------------------------------------------------------------------------------------------
pdbzero:
        MOVEA.L   4(SP),A0
        MOVE.L    8(SP),D0
        BLE.S     pdbzero.exit                  ; 0 bytes
        SUBQ.L    #1,D0
        MOVEQ     #0,D1
pdbzero.clear:
        MOVE.B    D1,(A0)+
        DBF       D0,pdbzero.clear
pdbzero.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; myExtFSFilter                                                                             $01DFCA
;
; A hook in ToExtFS for one call: the MountVol of the system disk. netBOOTDoRead puts it there. The
; drive of .netBOOT has a file system number that is not 0, thus the file system sends its MountVol
; to this routine. The routine tells the protocol driver to mount the system disk. The disk of that
; driver then takes the place of the .netBOOT drive, below the same drive number, and the hook
; removes itself. If the protocol driver gives an error, the hook stays.
;
; Three details are wrong or not safe. The routine accepts only drive 4, although AddMyDrive can
; give a different number. It does not call the old hook for the calls of other file systems. And
; for a MountVol of another drive it changes D0 to the drive number. The file system puts this
; number into ioResult and waits until ioResult is 0 or less. Thus the call does not return.
;
; In:    A0.L  the parameter block of the file call
;        D0.W  extFSErr
; Out:   D0.W  the result of the call: 0, -1, or the error of the protocol driver. For a call that
;        is not a MountVol, D0 does not change
;        DefVCBPtr, WDCBsPtr  the system disk is the default volume, with its root folder
; Uses:  D0
; Name:  Apple, BootUtils.a:263
; Apple: OS/NetBoot/BootUtils.a:261-347
;---------------------------------------------------------------------------------------------------
myExtFSFilter:
        MOVEM.L   D1-D2/A0-A4,-(SP)
        CMPI.B    #$F,ioTrap+1(A0)              ; $A00F = _MountVol
        BNE.W     myExtFSFilter.exit
        MOVE.W    ioDrvNum(A0),D0               ; this replaces extFSErr
        CMPI.W    #nbDrive,D0
        BNE.W     myExtFSFilter.exit
        ; Find the drive in the drive queue.
        LEA       DrvQHdr,A2
        MOVEA.L   qHead(A2),A1
myExtFSFilter.checkDrive:
        CMP.W     dQDrive(A1),D0
        BEQ.S     myExtFSFilter.found
        CMPA.L    qTail(A2),A1
        BEQ.W     myExtFSFilter.error           ; there is no such drive
        MOVEA.L   (A1),A1
        BRA.S     myExtFSFilter.checkDrive
myExtFSFilter.found:
        CMPI.W    #nbFSID,dQFSID(A1)
        BNE.W     myExtFSFilter.error           ; not the drive of .netBOOT
        MOVE.L    nbDrvStorage(A1),D0
        MOVEA.L   A1,A4                         ; A4 = the drive. MOVEA does not change the condition codes
        BEQ.W     myExtFSFilter.error           ; the disk is mounted: the hook did its work before
        MOVEA.L   D0,A2                         ; A2 = the .netBOOT variables
        ; Tell the protocol driver to mount the system disk. The memory comes from the system heap,
        ; which myGrowZone makes larger.
        MOVEA.L   SysZone,A0
        MOVE.L    A0,TheZone
        MOVE.L    gzProc(A0),-(SP)
        LEA       myGrowZone(PC),A1
        MOVE.L    A1,gzProc(A0)
        SUBA.W    #ioQElSize,SP
        MOVEA.L   SP,A0
        MOVE.W    #nbMountSysVol,csCode(A0)
        MOVE.W    nbProtoRefNum(A2),ioRefNum(A0)
        _Control
        BEQ.S     myExtFSFilter.mounted         ; good
        ADDA.W    #ioQElSize,SP
        MOVEA.L   SysZone,A0
        MOVE.L    (SP)+,gzProc(A0)
        BRA.W     myExtFSFilter.exit            ; D0 = the error
        ; Make the new volume the default volume. The first working directory record gets its root
        ; folder.
myExtFSFilter.mounted:
        MOVEA.L   atReturnVCB(A0),A1
        MOVE.L    A1,DefVCBPtr
        MOVEA.L   WDCBsPtr,A3
        MOVE.L    A1,WDVCBPtr+2(A3)             ; 2 = the word with the length of the table
        MOVEQ     #fsRtDirID,D0
        MOVE.L    D0,WDDirID+2(A3)
        CLR.L     WDCatHint+2(A3)
        CLR.L     WDProcID+2(A3)
        ; Copy the file system, the driver and the flags of the drive that the protocol driver made.
        ; Then release that drive.
        MOVEA.L   atReturnDrvQ(A0),A1
        MOVE.W    dQFSID(A1),dQFSID(A4)
        MOVE.W    dQRefNum(A1),dQRefNum(A4)
        MOVE.B    -3(A1),-3(A4)                 ; the second byte of the flags: does the disk come out?
        SUBQ.W    #4,A1                         ; the block starts at the flags, 4 bytes before the element
        MOVEA.L   A1,A0
        _DisposPtr
        CLR.L     nbDrvStorage(A4)              ; the drive does not belong to .netBOOT now
        MOVE.L    nbOldToExtFS(A2),ToExtFS      ; the hook removes itself
        ADDA.W    #ioQElSize,SP
        MOVEA.L   SysZone,A0
        MOVE.L    (SP)+,gzProc(A0)
        MOVEQ     #0,D0
        BRA.S     myExtFSFilter.exit
myExtFSFilter.error:
        MOVEQ     #-1,D0
myExtFSFilter.exit:
        MOVEM.L   (SP)+,D1-D2/A0-A4
        RTS

;---------------------------------------------------------------------------------------------------
; myGrowZone                                                                                $01E0AA
;
; The grow-zone procedure of the system heap during the work of .netBOOT. The application heap is
; after the system heap, and it is empty at this time. Thus the procedure can move the end of the
; system heap up. It adds the size that is necessary and 16 KB, but stays 8 KB below BufPtr.
;
; There are 2 faults. The stack is at the middle of the RAM, below this limit, and the procedure
; does not look at it. And the limit has no space for the application heap that SetApplBase makes.
; With each fault, that heap ends before it starts, and the count of its free bytes is negative. The
; computer stops with system error 33 ($00B044). Without this error, the result at the limit is 12
; and not 0, because bkLim is 12 bytes below the new end.
;
; SetApplBase makes a new application heap after the system heap. The procedure then writes the
; system heap into TheZone and ApplZone. The default heap thus stays the system heap.
;
; In:    4(SP).L  the number of bytes that the Memory Manager needs
; Out:   (SP).L   the number of bytes from bkLim to the new end. At the limit it is 12
;        TheZone, ApplZone  the system heap
;        HeapEnd  its new end
; Uses:  D0, D1, A0, A1
; Name:  Apple, BootUtils.a:368
; Apple: OS/NetBoot/BootUtils.a:368-401
;---------------------------------------------------------------------------------------------------
myGrowZone:
        MOVE.L    4(SP),D0
        MOVE.L    A2,-(SP)
        MOVEA.L   SysZone,A1
        MOVEA.L   bkLim(A1),A0                  ; the end of the heap
        MOVEA.L   A0,A2
        ADDI.L    #16*1024,D0
        LEA       0(A0,D0.L),A0
        MOVE.L    D0,D1                         ; D1 = how much larger the heap becomes
        MOVEA.L   BufPtr,A1
        SUBA.W    #8*1024,A1
        CMPA.L    A1,A0
        BLS.S     myGrowZone.setEnd             ; there is space for all of it
        MOVE.L    A1,D1                         ; only up to the limit
        SUB.L     A2,D1
        MOVEA.L   A1,A0
myGrowZone.setEnd:
        _SetApplBase
        MOVEA.L   SysZone,A1
        MOVE.L    A1,TheZone
        MOVE.L    A1,ApplZone
        MOVE.L    bkLim(A1),HeapEnd
        MOVEA.L   (SP)+,A2
        MOVEA.L   (SP)+,A0                      ; the return address
        MOVE.L    (SP)+,D0                      ; remove the argument
        MOVE.L    D1,(SP)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; myGetA5                                                                                   $01E0F2
;
; Gives A5 to a C function. .ATBOOT saves it before it puts its own QuickDraw variables below A5.
;
; In:    A5.L  the value
; Out:   D0.L  the same value
; Uses:  D0
; Name:  Apple, BootUtils.a:405
; Apple: OS/NetBoot/BootUtils.a:405-408
;---------------------------------------------------------------------------------------------------
myGetA5:
        MOVE.L    A5,D0
        RTS

;---------------------------------------------------------------------------------------------------
; mySetA5                                                                                   $01E0F6
;
; Changes A5 for a C function.
;
; In:    4(SP).L  the new value
; Out:   A5.L  this value
; Uses:  A5
; Name:  Apple, BootUtils.a:410
; Apple: OS/NetBoot/BootUtils.a:410-413
;---------------------------------------------------------------------------------------------------
mySetA5:
        MOVEA.L   4(SP),A5
        RTS

;---------------------------------------------------------------------------------------------------
; myGetIcn                                                                                  $01E0FC
;
; Gives one of the 3 icons that .ATBOOT shows while it gets the image. The Macintosh gets eyes, and
; then a nose.
;
; In:    4(SP).L  the number of the icon, 0 to 2
; Out:   D0.L  the address of the icon, 32 rows of 4 bytes
; Uses:  D0, A0
; Name:  Apple, BootUtils.a:578
; Apple: OS/NetBoot/BootUtils.a:578-616
;---------------------------------------------------------------------------------------------------
myGetIcn:
        MOVE.L    4(SP),D0
        LSL.W     #7,D0                         ; 128 bytes for each icon
        LEA       myGetIcn.icons(PC),A0
        ADD.L     A0,D0
        RTS
        ; Icon 0: a compact Macintosh with an empty screen.
myGetIcn.icons:
        DC.L      $0FFFFFE0                     ; ....#######################.....
        DC.L      $18000030                     ; ...##.....................##....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $11FFFF10                     ; ...#...#################...#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $11FFFF10                     ; ...#...#################...#....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $13003F10                     ; ...#..##..........######...#....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $08000020                     ; ....#.....................#.....
        DC.L      $08000020                     ; ....#.....................#.....
        DC.L      $08000020                     ; ....#.....................#.....
        DC.L      $0FFFFFE0                     ; ....#######################.....
        ; Icon 1: the same Macintosh, with eyes.
        DC.L      $0FFFFFE0                     ; ....#######################.....
        DC.L      $18000030                     ; ...##.....................##....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $11FFFF10                     ; ...#...#################...#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12101090                     ; ...#..#....#.......#....#..#....
        DC.L      $12101090                     ; ...#..#....#.......#....#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $11FFFF10                     ; ...#...#################...#....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $13003F10                     ; ...#..##..........######...#....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $08000020                     ; ....#.....................#.....
        DC.L      $08000020                     ; ....#.....................#.....
        DC.L      $08000020                     ; ....#.....................#.....
        DC.L      $0FFFFFE0                     ; ....#######################.....
        ; Icon 2: with eyes and a nose.
        DC.L      $0FFFFFE0                     ; ....#######################.....
        DC.L      $18000030                     ; ...##.....................##....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $11FFFF10                     ; ...#...#################...#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12111090                     ; ...#..#....#...#...#....#..#....
        DC.L      $12111090                     ; ...#..#....#...#...#....#..#....
        DC.L      $12010090                     ; ...#..#........#........#..#....
        DC.L      $12010090                     ; ...#..#........#........#..#....
        DC.L      $12030090                     ; ...#..#.......##........#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $12000090                     ; ...#..#.................#..#....
        DC.L      $11FFFF10                     ; ...#...#################...#....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $13003F10                     ; ...#..##..........######...#....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $10000010                     ; ...#.......................#....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $08000020                     ; ....#.....................#.....
        DC.L      $08000020                     ; ....#.....................#.....
        DC.L      $08000020                     ; ....#.....................#.....
        DC.L      $0FFFFFE0                     ; ....#######################.....
myGetMask:
        ; The mask for the 3 icons: 32 rows. The 1 bits cover the screen below the icon.
        DC.L      $0FFFFFE0                     ; ....#######################.....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $1FFFFFF0                     ; ...#########################....
        DC.L      $0FFFFFE0                     ; ....#######################.....
        DC.L      $0FFFFFE0                     ; ....#######################.....
        DC.L      $0FFFFFE0                     ; ....#######################.....
        DC.L      $0FFFFFE0                     ; ....#######################.....
