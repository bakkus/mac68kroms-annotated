; InitCrsrMgr.s
; Starts the cursor
; $00088A-$000902
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitCrsrMgr                                                                               $00088A
;
; Starts the cursor. It puts the mouse at 15,15 and makes the block that the mouse routine uses for
; its speed. Then it connects the cursor routines to their vectors in low memory.
;
; Out:   MTemp, RawMouse, Mouse   15,15
;        CrsrPin       the screen rectangle
;        MickeyBytes   the block for the mouse speed
; Uses:  D0-D2, A0, A1
; Apple: OS/StartMgr/StartInit.a:2916-2963 (the source also reads the color for a selection)
;---------------------------------------------------------------------------------------------------
InitCrsrMgr:
        MOVE.L    #$F000F,D0
        LEA       MTemp,A0
        MOVE.L    D0,(A0)+                      ; MTemp
        MOVE.L    D0,(A0)+                      ; RawMouse
        MOVE.L    D0,(A0)+                      ; Mouse
        ; CrsrPin, the rectangle that the mouse cannot go out of. It is the screen.
        CLR.L     (A0)+
        MOVE.W    ColLines,(A0)+                ; bottom
        MOVE.W    RowBits,(A0)                  ; right
        ; The block has 3 parts: 2 words of control data, the last 7 speeds and a remainder, and 8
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
InitCrsrMgr.1:
        LEA       CrsrVBLTask-InitCrsrMgr.1.L,A0
        LEA       InitCrsrMgr.1(PC,A0.L),A0
        MOVE.L    A0,-(A1)                      ; JCrsrTask
        MOVE.W    #6,-(A1)                      ; CrsrThresh
InitCrsrMgr.2:
        LEA       InitCrTable-InitCrsrMgr.2.L,A0
        LEA       InitCrsrMgr.2(PC,A0.L),A0
        LEA       JHideCursor,A1
        MOVEQ     #7,D1                         ; 8 vectors
        BSR.W     JmpTblInit
        MOVEQ     #-1,D0
        MOVE.W    D0,CrsrNew                    ; also CrsrCouple: the cursor moves with the mouse
        MOVE.L    D0,MouseMask                  ; use each bit of the mouse position
        RTS
        ; The limits for the mouse speed: 4, 10, 15, 255 and 255. The mouse routine multiplies the
        ; movement by 1 up to the first limit, by 2 up to the next one, then by 3 and by 4.
        ; The last 3 bytes are not limits. They are SMH, the initials of the programmer who changed
        ; the mouse code in October 1986 (StartBoot.a:198-201).
InitCrsrMgr.mouseBytes:
        DC.L      $040A0FFF
        DC.L      $FF534D48
