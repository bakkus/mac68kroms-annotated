; DrawBeepScreen.s
; Draws the arrow and the gray screen of the boot
; $000290-$00031C
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; DrawBeepScreen                                                                            $000290
;
; Draws the arrow and the gray screen of the boot. The screen of the machine gets a gray area with
; square corners. If a video converter is in use (NTSC is not 0), the gray area has black, round
; corners, and for a television the full screen memory is filled first.
;
; In:    A5.L  the end of free memory for the QuickDraw globals
;        A6.L  $200 bytes above free memory for a GrafPort
;        NTSC  the kind of screen: 0 = the screen of the machine, 1 = a special screen for the
;              Macintosh II, 2 = a television (NTSC). The names are Apple's (MPW
;              HardwareEqu.a:611-613)
; Out:   none
; Uses:  D0-D2, A0-A2
; Apple: OS/StartMgr/StartInit.a:3467-3516 (without the fill of the screen memory)
;---------------------------------------------------------------------------------------------------
DrawBeepScreen:
        PEA       -4(A5)
        _InitGraf
        PEA       MyPortA6(A6)                  ; the GrafPort of the boot
        _OpenPort
        MOVEA.L   GrafGlobals(A5),A2            ; A2 = the QuickDraw globals
        PEA       arrow(A2)
        _SetCursor
        _PenNormal
        TST.B     NTSC
        BNE.S     DrawBeepScreen.converter      ; a video converter
        LEA       screenBits+bounds(A2),A0      ; the full screen
        MOVE.L    A0,-(SP)
        PEA       gray(A2)
        _FillRect
        RTS
        ; INITPMGRVARS keeps the byte $75 of the parameter RAM in NTSCcopy. Bit 7 gives the color of
        ; the border around the picture: 1 = black.
DrawBeepScreen.converter:
        MOVEQ     #0,D0
        MOVEA.L   PmgrBase,A0
        TST.B     NTSCcopy(A0)
        BPL.S     DrawBeepScreen.haveColor      ; bit 7 = 0: white
        MOVEQ     #-1,D0
DrawBeepScreen.haveColor:
        CMPI.B    #NTSCmode,NTSC
        BNE.S     DrawBeepScreen.corners        ; no television: no border
        ; The television shows only 512 of the 640 pixels of a row. Fill all 32,000 bytes of the
        ; screen memory, thus also the border.
        MOVEA.L   #HcVideoStart,A0
        MOVE.W    #$1F40,D1                     ; 8000 longs = 400 rows of 80 bytes
        SUBQ.W    #1,D1
DrawBeepScreen.fill:
        MOVE.L    D0,(A0)+
        DBF       D1,DrawBeepScreen.fill
        ; First the black corners, with a border of 3 pixels around the screen rectangle. Only the
        ; corners of this border are on the screen. The gray area does not touch them. Apple's
        ; source says that the corners thus do not flicker.
DrawBeepScreen.corners:
        LEA       screenBits+bounds(A2),A0
        MOVE.L    A0,-(SP)                      ; for FillRoundRect at the end
        LEA       TempRect,A1
        MOVE.L    A1,-(SP)                      ; for FrameRoundRect
        MOVE.L    A1,-(SP)                      ; for InsetRect
        MOVE.L    (A0)+,(A1)+                   ; TempRect = the screen
        MOVE.L    (A0),(A1)
        MOVE.L    #$FFFDFFFD,-(SP)              ; -3 and -3: 3 pixels larger on each side
        _InsetRect
        MOVE.L    #$30003,-(SP)
        _PenSize
        MOVE.L    #$160016,-(SP)                ; the size of the corners: 16 + 2 * 3 pixels
        _FrameRoundRect                         ; the black corners
        _PenNormal
        MOVE.L    #$100010,-(SP)                ; corners of 16 pixels
        PEA       gray(A2)
        _FillRoundRect                          ; the rectangle is on the stack from $0002E6
        RTS
