; InitHiMemGlobals.s
; Divides the top of the RAM for programs
; $000440-$000460
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitHiMemGlobals                                                                          $000440
;
; Divides the top of the RAM for programs. The last $300 bytes stay free: in the older machines they
; are the sound buffer. The screen has its own memory, thus the memory for programs ends at these
; $300 bytes. BootRetry does not call this routine. Thus a test ROM can set a different BufPtr.
;
; In:    A5.L        the end of the RAM for programs, below the RAM disk
; Out:   BufPtr      A5 - $300
;        SoundBase   A5 - $300
;        PWMBuf1, PWMBuf2  A5 - $2FF
; Uses:  A0
; Apple: OS/StartMgr/StartInit.a:2736-2751 (only the purpose is the same)
;---------------------------------------------------------------------------------------------------
InitHiMemGlobals:
        MOVE.W    #-1,PWMValue                  ; no disk speed is set. The disks of this machine need no speed signal
        MOVEA.L   A5,A0
        ; In the older machines, the odd bytes of the sound buffer are for the speed of a 400 KB
        ; disk drive. Here the variables only keep a correct address.
        SUBA.W    #$2FF,A0
        MOVE.L    A0,PWMBuf1
        MOVE.L    A0,PWMBuf2                    ; the pointers are equal
        SUBQ.W    #1,A0                         ; back to the first byte of the area
        MOVE.L    A0,SoundBase
        MOVE.L    A0,BufPtr                     ; the end of the memory for programs
        RTS
