; GetPID.s
; Gets the number of the current program from MultiFinder
; $015902-$015944
;
; This introduction is about the 33 files from GetPID.s to NMRemove.s.
;
; The Notification Manager tells the user something for a program that is not in front, or for an
; interrupt routine. In the ROM, the alarm of the clock (NMGNEFILTER) and the alert of a low battery
; (InstallMsg in POWERMNGR.s) use it.
;
; REQUESTS. The caller fills a record of 36 bytes, and _NMInstall puts it into a queue. The record
; stays there until _NMRemove:
;
;     $04  qType       nmType = 8
;     $06  nmFlags     the steps that are complete, and a lock
;     $08  nmPrivate   the mark record and the icon record of the request, as a list
;     $0C  nmReserved  the number of the program in MultiFinder, -1 without MultiFinder
;     $0E  nmMark      0 = no mark, negative = a desk accessory, other = the program, only with
;                      MultiFinder
;     $10  nmIcon      a handle to a small icon of 32 bytes, or 0
;     $14  nmSound     a handle to an 'snd ' resource, -1 = the system beep, 0 = no sound
;     $18  nmStr       the text of the alert, or 0
;     $1C  nmResp      the response procedure, -1 = only remove the request, 0 = none
;     $20  nmRefCon    for the caller
;
; NMTASK. _SystemTask calls it first. Each call finds the first request without a lock and does its
; next step. The steps are the mark in the Apple menu, the icon, the sound, the alert, and the
; response. After them, NMTASK locks the request, and the next request in the queue gets its steps.
;
; The interrupts are off while NMTASK looks for the request, because an interrupt routine can call
; _NMInstall and _NMRemove. The steps that can use much time first set the interrupt level from
; before NMTASK. ModalDialog in DoDialog also calls _SystemTask. A flag in the queue thus prevents a
; second alert.
;
; MARKS AND ICONS. BNMQHd points to the globals, which NMINIT makes at the start. They have 3
; queues: the requests, the mark records ($0A) and the icon records ($14). All requests of one
; program with the same nmMark have one mark record. Each request with an icon has an icon record. A
; record counts its requests. A subsequent NMTASK removes a record with the count 0. AddAuxRec keeps
; a free record at the end of these 2 queues. Thus a step does not make memory while the interrupts
; are off.
;
; If there are icons, NMTASK shows a new picture after each 60 ticks: each icon, and then the apple
; again. The menu bar definition (MBDF) draws the picture, with message 13. If the MBDF gives 0, the
; picture is not complete, and NMTASK sends it again at a subsequent tick.
;
; THE END OF A PROGRAM. VIAZINIT calls FLUSHAPPLNM. It removes the requests with an address from
; ApplZone to BufPtr.
;
; C CODE. The Notification Manager is C code with the arguments on the stack. COPYSTRING, NMFILTER,
; DEFBUTPROC, SWAPITEMMARKS and SWAPDAMARK remove their arguments, as Pascal procedures do.
; __NMINSTALL and __NMREMOVE are the entries of the traps. They also call _IdleUpdate, because a
; request is activity for the Power Manager.

;---------------------------------------------------------------------------------------------------
; GetPID                                                                                    $015902
;
; Gets the number of the current program from MultiFinder.
;
; Without MultiFinder the trap _OSDispatch ($A88F) has the same routine as the trap _Unimplemented
; ($A89F). The routine compares these two addresses.
;
; Name:  Apple, NotificationMgr.c:244
; In:    none
; Out:   D0.W  the number of the program, or -1 without MultiFinder
; Uses:  D0, D1, A0, A1, and what _OSDispatch of MultiFinder changes
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:242-251
;---------------------------------------------------------------------------------------------------
GetPID:
        LINK.W    A6,#0
        SUBQ.L    #4,SP                         ; space for the address
        MOVE.W    #$8F,-(SP)                    ; _OSDispatch. C gives the bytes of a trap number without the $A8
        MOVEQ     #1,D0                         ; TRUE: a trap of the Toolbox
        MOVE.B    D0,-(SP)
        JSR       NGETTRAPADDRESS(PC)
        SUBQ.L    #4,SP
        MOVE.W    #$9F,-(SP)                    ; _Unimplemented
        MOVEQ     #1,D0
        MOVE.B    D0,-(SP)
        JSR       NGETTRAPADDRESS(PC)
        MOVE.L    (SP)+,D0
        CMP.L     (SP)+,D0                      ; is the first address the same?
        BEQ.S     GetPID.noMF                   ; yes: no MultiFinder
        SUBQ.L    #2,SP                         ; space for the number
        MOVEQ     #$13,D0                       ; selector 19: TWGetPID (task.h:92)
        MOVE.W    D0,-(SP)
        _OSDispatch
        MOVE.W    (SP)+,D0
        BRA.S     GetPID.done
GetPID.noMF:
        MOVEQ     #-1,D0
GetPID.done:
        UNLK      A6
        RTS
        DC.B      $80+6,'GetPID',0              ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
