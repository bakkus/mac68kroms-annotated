; CallPascal.s
; Lets the C code of the Sound Manager call a Pascal routine, and gives it the address of SMGlobals
; $00ED5C-$00ED70
;
; This introduction is about the 44 files from CallPascal.s to SNDCONTROL.s.
;
; The Sound Manager plays sounds from lists of commands. It sends each command at its time, but it
; does not make the sound. The code that makes the sound is in resources of type 'snth', or is a
; routine of the program. The ROM has no 'snth' resource. _SysBeep and the Notification Manager use
; _SndPlay. The driver .Sound (_DRVR_3_.Sound.s) and BootBeep (SystemBeep.s) do not use these files.
; They write directly to the sound chip.
;
; COMMANDS. A command has 8 bytes: a word with its number (cmd), a word param1, and a long param2.
; Times are in half milliseconds. There are 3 groups:
;
;     for the sound           for example a note. Only a synthesizer or a modifier uses them
;     for the channel         ChannelModifier does them: quietCmd, flushCmd, waitCmd, pauseCmd,
;                             resumeCmd, callBackCmd, syncCmd, howOftenCmd, wakeUpCmd
;     from the Sound Manager  initCmd and freeCmd, at the start and the end of a modifier.
;                             emptyCmd, when the queue becomes empty. tickleCmd, when the time of a
;                             modifier is here. requestNextCmd, to get one more command from it
;
; CHANNELS. A channel (SndChannel) has a queue of commands and a list of modifiers. SMGlobals points
; to a record with the first channel, the time smTime, and the alarm smAlarm. SMGlobals is -1 until
; the first _SndNewChannel. The field nextChan connects the channels:
;
;     $00  nextChan    the next channel
;     $04  firstMod    the first modifier
;     $08  callBack    a routine of the program, for callBackCmd
;     $0C  userInfo    for the program
;     $10  sndWait     half milliseconds until the channel reads its next command
;     $14  sndCmdNow   the syncCmd in which the channel waits
;     $1C  sndFlags    sfPause and sfSync stop the queue. sfQuiet = a quietCmd came to the end
;     $1E  sndQLength  the maximum number of commands in the queue
;     $20  sndQHead    index of the next command to read, -1 = the queue is empty
;     $22  sndQTail    index of the next free position
;     $24  sndQueue    the commands. After the last position, the queue continues at the first
;
; If the Sound Manager makes the record, the queue can have 128 commands.
;
; MODIFIERS. A modifier is code that gets the commands of a channel and can change them. The last
; one in the list is the synthesizer, which makes the sound. The interface of the two is the same.
; Each modifier of a channel has a record, the modifier stub:
;
;     $00  msNext      the next stub
;     $04  msCode      address of the code: a 'snth' resource, or a routine of the program
;     $08  msUser      for the modifier
;     $0C  msCount     half milliseconds until the next tickleCmd
;     $10  msEvery     the period of the tickleCmd, 0 = no period
;     $14  msFlags     bit 0 = the code is a resource, which the Sound Manager locked
;     $15  msHState    the state of the handle of that resource before the lock
;
; _SndAddModifier puts the new stub at the start of the list. Thus the first modifier that a channel
; gets is its synthesizer. For an ID, the routine first looks for the 'snth' resource with the ID +
; $800.
;
; HOW A COMMAND GOES. processCommand sends a command to the first stub. processCommandFrom calls the
; modifier, and then calls itself for the next stub. ChannelModifier gets the command at the end. If
; a modifier changes the command to a nullCmd, the subsequent stubs do not get it. If a modifier
; returns TRUE, it gets a requestNextCmd. It can then put one more command there.
;
; THE INTERRUPT. _SndDoImmediate calls processCommand directly, at the level of its caller.
; _SndDoCommand only puts the command into the queue. If the channel does not wait, it also sets the
; alarm to 0. The queue is then the work of the interrupt, at level 1:
;
;     SndTimerInt         timer 1 of the VIA. It adds the half milliseconds to smTime: 1, or more
;                         if the interrupt waited, because the counter continues
;     OnTimeInterrupt     when smTime gets to smAlarm. For each channel, it sends the tickleCmds.
;                         Then it sends the queue, until it is empty or the channel must wait
;     processCommand      as above: modifiers, synthesizer, ChannelModifier
;     callBack            the routine of the program, if the command is a callBackCmd
;     WriteMinTimer       sets smAlarm to the time of the next work
;
; If there is no more work, the timer stops. The next alarm starts it again. The initCmd and the
; freeCmd do not come from the interrupt: _SndAddModifier and disposChannel send them.
;
; 'snd ' RESOURCES. _SndPlay accepts 2 formats:
;
;     format 1      a word        1, the format
;                   a word        the number of modifiers
;                   6 bytes each  the ID of a 'snth' resource, and a long for its initCmd
;                   a word        the number of commands
;                   8 bytes each  the commands
;     format 2      a word        2, the format
;                   a word        not used here
;                   a word        the number of commands
;                   8 bytes each  the commands, which the routine jumps over
;                   the sound     its address goes to the 'snth' 5 in a bufferCmd
;
; In format 1, a command with bit 15 = 1 has an offset in the resource as its param2. pumpResource
; changes it to an address. If the program gives no channel, _SndPlay makes one. Then it waits until
; the channel completes all commands, and releases it. Only an asynchronous call of format 2 returns
; before that. Its channel stays until SNDAPPDEAD.
;
; THE END OF A PROGRAM. VIAZINIT in HEAP.s calls SNDAPPDEAD through JSoundDead, before the
; application heap starts again. SNDAPPDEAD releases the channels that are in that heap, and sets
; the bit of the VIA that switches the sound off.
;
; C CODE. The larger routines have the form of C code: arguments on the stack and the result in D0,
; frequently only in its low byte. The short routines from NewPtr to RecoverHandle call the traps
; for them, and MemError reads MemErr. CallPascal calls a modifier or a callBack, which have their
; arguments in the order of Pascal.

;---------------------------------------------------------------------------------------------------
; CallPascal                                                                                $00ED5C
;
; Lets the C code of the Sound Manager call a routine that has the Pascal form. The C code pushes
; the arguments in the Pascal order, and then the address of the routine.
;
; Map:   CallPascal, CALLCALLBACKROUTINE and CALLMODIFIERROUTINE
; In:    4(SP).L  the routine to call. Its arguments are above it
; Out:   the result of the routine, on the stack
; Uses:  A0, A1 and what a synthesizer, a modifier or a call-back routine changes
;---------------------------------------------------------------------------------------------------
CallPascal:
CALLCALLBACKROUTINE:
CALLMODIFIERROUTINE:
        MOVEA.L   (SP)+,A0                      ; the return address
        MOVEA.L   (SP)+,A1                      ; the routine
        MOVE.L    A0,-(SP)                      ; the routine returns to the caller of CallPascal
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; SMGlobalLoc                                                                               $00ED64
;
; Gives the address of the variable SMGlobals to the C code of the Sound Manager.
;
; In:    none
; Out:   D0.L  the address of SMGlobals
; Uses:  D0
;---------------------------------------------------------------------------------------------------
SMGlobalLoc:
        MOVE.L    #SMGlobals,D0
        RTS
SMGlobHndl:
        DC.L      SMGlobals                     ; the timer routines read the address here
