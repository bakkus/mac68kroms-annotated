; InitHiMemGlobals.s
; Divides the top of RAM. The last $300 bytes stay free: in the older machines they are the sound
; buffer
; $0002DE-$000300
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitHiMemGlobals                                                                          $0002DE
;
; Divides the top of RAM. The last $300 bytes stay free: in the older machines they are the sound
; buffer. The screen is in a card, thus the memory for programs ends at these $300 bytes. BootRetry
; does not call this routine. Thus a test ROM can set a different BufPtr.
;
; In:    MemTop      the top of RAM
; Out:   BufPtr      MemTop - $300
;        SoundBase   MemTop - $300
;        PWMBuf1, PWMBuf2  MemTop - $2FF
; Uses:  A0
; Apple: OS/StartMgr/StartInit.a:2736-2751 (only the purpose is the same)
;---------------------------------------------------------------------------------------------------
InitHiMemGlobals:
        MOVE.W    #-1,PWMValue                  ; no disk speed is set. The disks of this machine need no speed signal
        MOVEA.L   MemTop,A0
        ; In the older machines, the odd bytes of the sound buffer are for the speed of a 400 KB
        ; disk drive. Here the variables only keep a correct address.
        SUBA.W    #$2FF,A0
        MOVE.L    A0,PWMBuf1
        MOVE.L    A0,PWMBuf2                    ; the pointers are equal
        SUBQ.W    #1,A0                         ; back to the first byte of the area
        MOVE.L    A0,SoundBase
        MOVE.L    A0,BufPtr                     ; the end of the memory for programs
        RTS
