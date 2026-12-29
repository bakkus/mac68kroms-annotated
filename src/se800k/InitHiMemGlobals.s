; InitHiMemGlobals.s
; Divides the top of RAM between the sound buffer and the screen
; $00023C-$000262
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitHiMemGlobals                                                                          $00023C
;
; Divides the top of RAM. The sound buffer has the last $300 bytes, and the $5600 bytes below it are
; for the screen. BufPtr points below the screen, to the end of the memory for programs. BootRetry
; does not call this routine. Thus a test ROM can set a different BufPtr.
;
; In:    MemTop      the top of RAM
; Out:   BufPtr      MemTop - $5900
;        SoundBase   MemTop - $300
;        PWMBuf1, PWMBuf2  MemTop - $2FF
; Uses:  A0
; Apple: OS/StartMgr/StartInit.a:2736-2751 (only the purpose is the same)
;---------------------------------------------------------------------------------------------------
InitHiMemGlobals:
        MOVE.W    #-1,PWMValue                  ; no disk speed is set
        MOVEA.L   MemTop,A0
        ; The sound buffer contains words. The even bytes are the sound. The odd bytes are for the
        ; signal that controls the motor speed of a 400 KB disk drive (PWM). The SE FDHD does not have
        ; this signal and does not support 400 KB drives. The source for this is the Guide to the
        ; Macintosh Family Hardware (second edition, chapter 2). In a Classic the odd bytes control the
        ; brightness of the screen (Screen.s).
        SUBA.W    #$2FF,A0
        MOVE.L    A0,PWMBuf1
        MOVE.L    A0,PWMBuf2                    ; there is only one buffer: the pointers are equal
        SUBQ.W    #1,A0                         ; back to the first even byte
        MOVE.L    A0,SoundBase
        SUBA.W    #$5600,A0
        MOVE.L    A0,BufPtr
        RTS
