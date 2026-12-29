; InitCrsrMgr.s
; Starts the cursor
; $0005F6-$000666
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitCrsrMgr                                                                               $0005F6
;
; Starts the cursor. It puts the mouse at 15,15 and makes the block that the mouse routine uses for
; its speed. Then it connects the cursor routines to their vectors in low memory.
;
; Out:   MTemp, RawMouse, Mouse   15,15
;        CrsrPin       the screen rectangle
;        MickeyBytes   the block for the mouse speed
; Uses:  D0-D2, A0, A1
; Apple: OS/StartMgr/StartInit.a:2916-2963
;---------------------------------------------------------------------------------------------------
InitCrsrMgr:
        MOVE.L    #$F000F,D0
        LEA       MTemp,A0
        MOVE.L    D0,(A0)+                      ; MTemp
        MOVE.L    D0,(A0)+                      ; RawMouse
        MOVE.L    D0,(A0)+                      ; Mouse
        ; CrsrPin, the rectangle that the mouse cannot go out of. It is the screen: 342 by 512.
        CLR.L     (A0)+
        MOVE.W    #ScrRows,(A0)+
        MOVE.W    #ScrPixels,(A0)
        ; The block has 3 parts: 2 words of control data, the last 7 speeds and mckError, and 8
        ; bytes with limits.
        MOVEQ     #28,D0
        _NewPtrSys
        MOVE.L    A0,MickeyBytes
        MOVE.W    #1,(A0)                       ; the number of speeds in the block
        MOVE.W    #8,mckMaxCount(A0)            ; the maximum: the mouse routine uses the average of 8
        CLR.W     mckError(A0)                  ; half of the difference from the average speed: 0
        LEA       InitCrsrMgr.mouseBytes(PC),A1
        ADDA.W    #mckTable,A0                  ; the limits are the last 8 bytes of the block
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1),(A0)
        ; The variables below $08F2, from the top down.
        LEA       GrafEnd,A1
        LEA       CrsrVBLTask.L,A0
        MOVE.L    A0,-(A1)                      ; JCrsrTask
        MOVE.W    #6,-(A1)                      ; CrsrThresh
        ; The 8 cursor vectors, from JHideCursor to JCrsrObscure.
        LEA       InitCrTable.L,A0
        LEA       JHideCursor,A1
        MOVEQ     #7,D1                         ; 8 vectors
        BSR.W     JmpTblInit
        MOVEQ     #-1,D0
        MOVE.W    D0,CrsrNew                    ; also CrsrCouple: the cursor moves with the mouse
        MOVE.L    D0,MouseMask                  ; use each bit of the mouse position
        RTS
        ; The limits for the mouse speed: 4, 10, 15, 255 and 255. The mouse routine multiplies the
        ; movement by 1 up to the first limit, by 2 up to the next one, then by 3 and by 4. The last
        ; 3 bytes are not limits. They are SMH, the initials of the programmer who changed the mouse
        ; code in October 1986 (StartBoot.a:198-201). Steve Horowitz changed the same code
        ; (CrsrCore.a:901-904), but no source puts this name with the initials.
InitCrsrMgr.mouseBytes:
        DC.L      $040A0FFF
        DC.L      $FF534D48
