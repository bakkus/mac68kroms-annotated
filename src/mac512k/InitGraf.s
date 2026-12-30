; InitGraf.s
; InitGraf, ports, points, and rectangles
; $005870-$005C06
;
; InitGraf fills the QuickDraw globals in the program. (A5) holds the address of
; thePort, and the other globals sit below that address. The clear runs from
; lastGrafGlob through thePort, so thePort starts out NIL. wideOpen is a region
; handle kept in the globals. wideData is the region and the master pointer is the
; long between them. The Memory Manager does not know this handle. The region is
; the rectangle (-32767,-32767,32767,32767).
;
; screenBits is the screen. P_ScrnAddress supplies ScrnBase, and P_ScrnSize writes
; the height 342 and the width 512. The top left is (0,0) and rowBytes is the
; width divided by 8. After screenBits, the copy installs the arrow and then
; dkGray, ltGray, gray, black and white.
;
; OpenPort allocates visRgn and clipRgn and falls into InitPort. A local point
; becomes global by subtracting portBits.bounds.topLeft. GlobalToLocal adds it.
;
; Doc:   Inside Macintosh Vol I, QuickDraw
; Apple: QuickDraw/Classic/GrafAsm.m.a

;---------------------------------------------------------------------------------------------------
; InitGraf                                                                                  $005870
;
; Stores the address of the globals at (A5), clears them, and fills wideOpen,
; randSeed, screenBits, the arrow and the five patterns. A4 is saved.
;
; In:    igfPort(A6)  the address of thePort. The other globals are below it
; Out:   none. The argument is removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, InitGraf
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
InitGraf:
        LINK.W    A6,#0
        MOVE.L    A4,-(SP)
        MOVEA.L   igfPort(A6),A4                ; the address of thePort
        MOVE.L    A4,(A5)                       ; QuickDraw globals
        LEA       lastGrafGlob(A4),A0
        LEA       thePort+4(A4),A1              ; clear through thePort
CLRLP:
        CLR.W     (A0)+
        CMPA.L    A1,A0
        BNE.S     CLRLP
        LEA       wideData(A4),A4
        MOVE.L    A4,D0                         ; address of wideData
        MOVE.W    #$000A,(A4)+                  ; rgnSize: a rectangular region
        MOVE.L    #$80018001,(A4)+              ; top and left = -32767
        MOVE.L    #$7FFF7FFF,(A4)+              ; bottom and right = 32767
        MOVE.L    A4,D1                         ; where the master pointer will be
        MOVE.L    D0,(A4)+                      ; master pointer = wideData
        MOVE.L    D1,(A4)+                      ; wideOpen = the master pointer
        MOVEQ     #1,D0
        MOVE.L    D0,(A4)+                      ; randSeed
        CLR.L     -(SP)
        JSR       PUSH_JScrnAddr(PC)            ; ScrnBase, through $080C
        MOVE.L    (SP)+,(A4)+                   ; screenBits.baseAddr. A4 is at rowBytes
        PEA       8(A4)                         ; bounds.right
        PEA       6(A4)                         ; bounds.bottom
        JSR       PUSH_JScrnSize(PC)            ; 342 and 512, through $0810
        MOVE.W    8(A4),D0                      ; the width, 512
        LSR.W     #3,D0                         ; width / 8
        MOVE.W    D0,(A4)+                      ; rowBytes. A4 is at bounds.top
        CLR.L     (A4)+                         ; top and left = 0
        ADDQ.W    #4,A4                         ; bottom and right are already set
        MOVEQ     #26,D0                        ; 27 longs
        LEA       CURDATA(PC),A0
CRSRLP:
        MOVE.L    (A0)+,(A4)+                   ; the arrow, then the five patterns
        DBF       D0,CRSRLP
        MOVEA.L   (SP)+,A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)                    ; drop the argument
        RTS
; The arrow: 16 rows of image, 16 of mask, then the hotspot (1,1).
CURDATA:
        DC.W      $0000,$4000,$6000,$7000,$7800,$7C00,$7E00,$7F00  ; image
        DC.W      $7F80,$7C00,$6C00,$4600,$0600,$0300,$0300,$0000
CURMASK:
        DC.W      $C000,$E000,$F000,$F800,$FC00,$FE00,$FF00,$FF80  ; mask
        DC.W      $FFC0,$FFE0,$FE00,$EF00,$CF00,$8780,$0780,$0380
CURHOTSPOT:
        DC.W      $0001,$0001                   ; hotSpot, v then h
QDPATTERNS:
        DC.W      $77DD,$77DD,$77DD,$77DD,$8822,$8822,$8822,$8822  ; dkGray, ltGray
        DC.W      $AA55,$AA55,$AA55,$AA55,$FFFF,$FFFF,$FFFF,$FFFF  ; gray, black
        DC.W      $0000,$0000,$0000,$0000       ; white

;---------------------------------------------------------------------------------------------------
; OpenPort                                                                                  $00594A
;
; Allocates visRgn and clipRgn, installs them, and falls into InitPort.
; NewRgn returns each handle in the long the CLR.L reserved.
;
; In:    4(SP)  the port
; Out:   the port is initialized. The argument is removed
; Uses:  D0, A0, A1, and what NewRgn, RectRgn and CopyRgn change
; Doc:   Inside Macintosh Vol I, QuickDraw, OpenPort
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
OpenPort:
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        MOVEA.L   $C(SP),A0                     ; the port, under the two handles
        MOVE.L    (SP)+,clipRgn(A0)             ; the second region
        MOVE.L    (SP)+,visRgn(A0)              ; the first region

;---------------------------------------------------------------------------------------------------
; InitPort                                                                                  $005962
;
; Makes the port thePort and fills its fields. device is 0. portBits and
; portRect copy screenBits. visRgn becomes that rectangle and clipRgn becomes
; wideOpen, so both handles must already be in the port. bkPat is white,
; fillPat and pnPat are black, pnSize is (1,1), pnMode is patCopy, and pnLoc
; and pnVis are 0. txFont and txFace are 0, txMode is srcOr, txSize and
; spExtra are 0. fgColor is blackColor and bkColor is whiteColor. colrBit,
; patStretch, picSave, rgnSave, polySave and grafProcs are 0.
;
; In:    4(SP)  the port, with visRgn and clipRgn already allocated
; Out:   the port. The argument is removed
; Uses:  D0, A0, A1, and what RectRgn and CopyRgn change
; Doc:   Inside Macintosh Vol I, QuickDraw, InitPort
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
InitPort:
        MOVEA.L   (A5),A0                       ; QuickDraw globals
        MOVEA.L   4(SP),A1                      ; the port
        MOVE.L    A1,(A0)                       ; thePort
        CLR.W     (A1)+                         ; device = 0. A1 is at portBits
        LEA       screenBits(A0),A0
        MOVE.L    (A0)+,(A1)+                   ; baseAddr
        MOVE.W    (A0)+,(A1)+                   ; rowBytes. A0 is at bounds
        MOVE.L    (A0),(A1)+                    ; bounds top and left
        MOVE.L    bottom(A0),(A1)+              ; bounds bottom and right
        MOVE.L    (A0),(A1)+                    ; portRect top and left
        MOVE.L    bottom(A0),(A1)+              ; portRect bottom and right
        MOVE.L    (A1)+,-(SP)                   ; visRgn
        MOVE.L    A0,-(SP)                      ; screenBits.bounds
        JSR       RectRgn(PC)
        MOVEA.L   4(SP),A1
        MOVEA.L   (A5),A0
        MOVE.L    wideOpen(A0),-(SP)
        MOVE.L    clipRgn(A1),-(SP)
        JSR       CopyRgn(PC)                   ; clipRgn = wideOpen
        MOVEA.L   4(SP),A1
        LEA       bkPat(A1),A1
        CLR.L     (A1)+                         ; bkPat = white
        CLR.L     (A1)+
        MOVEQ     #-1,D0
        MOVE.L    D0,(A1)+                      ; fillPat = black
        MOVE.L    D0,(A1)+
        CLR.L     (A1)+                         ; pnLoc = (0,0)
        MOVE.L    #$10001,(A1)+                 ; pnSize = (1,1)
        MOVE.W    #8,(A1)+                      ; pnMode = patCopy
        MOVE.L    D0,(A1)+                      ; pnPat = black
        MOVE.L    D0,(A1)+
        CLR.W     (A1)+                         ; pnVis = 0
        CLR.L     (A1)+                         ; txFont and txFace = 0
        MOVE.W    #1,(A1)+                      ; txMode = srcOr
        CLR.W     (A1)+                         ; txSize = 0
        CLR.L     (A1)+                         ; spExtra = 0
        MOVE.L    #$21,(A1)+                    ; fgColor = blackColor
        MOVE.L    #$1E,(A1)+                    ; bkColor = whiteColor
        CLR.L     (A1)+                         ; colrBit and patStretch
        CLR.L     (A1)+                         ; picSave
        CLR.L     (A1)+                         ; rgnSave
        CLR.L     (A1)+                         ; polySave
        CLR.L     (A1)+                         ; grafProcs
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; ClosePort                                                                                 $0059E2
;
; Disposes clipRgn and then visRgn.
;
; In:    4(SP)  the port
; Out:   none. The argument is removed
; Uses:  A0, and what DisposRgn changes
; Doc:   Inside Macintosh Vol I, QuickDraw, ClosePort
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
ClosePort:
        MOVEA.L   4(SP),A0
        MOVE.L    clipRgn(A0),-(SP)
        JSR       DisposRgn(PC)
        MOVEA.L   4(SP),A0
        MOVE.L    visRgn(A0),-(SP)
        JSR       DisposRgn(PC)
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; SetStdProcs                                                                               $0059FE
;
; Fills a QDProcs record with the thirteen standard bottlenecks, in the order
; textProc, lineProc, rectProc, rRectProc, ovalProc, arcProc, polyProc, rgnProc,
; bitsProc, commentProc, txMeasProc, getPicProc and putPicProc.
;
; In:    4(SP)  the QDProcs record
; Out:   the record. The argument is removed
; Uses:  A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, SetStdProcs
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
SetStdProcs:
        MOVEA.L   4(SP),A1
        LEA       StdText(PC),A0
        MOVE.L    A0,(A1)+                      ; textProc
        LEA       StdLine(PC),A0
        MOVE.L    A0,(A1)+                      ; lineProc
        LEA       StdRect(PC),A0
        MOVE.L    A0,(A1)+                      ; rectProc
        LEA       StdRRect(PC),A0
        MOVE.L    A0,(A1)+                      ; rRectProc
        LEA       StdOval(PC),A0
        MOVE.L    A0,(A1)+                      ; ovalProc
        LEA       StdArc(PC),A0
        MOVE.L    A0,(A1)+                      ; arcProc
        LEA       StdPoly(PC),A0
        MOVE.L    A0,(A1)+                      ; polyProc
        LEA       StdRgn(PC),A0
        MOVE.L    A0,(A1)+                      ; rgnProc
        LEA       StdBits(PC),A0
        MOVE.L    A0,(A1)+                      ; bitsProc
        LEA       StdComment(PC),A0
        MOVE.L    A0,(A1)+                      ; commentProc
        LEA       StdTxMeas(PC),A0
        MOVE.L    A0,(A1)+                      ; txMeasProc
        LEA       StdGetPic(PC),A0
        MOVE.L    A0,(A1)+                      ; getPicProc
        LEA       StdPutPic(PC),A0
        MOVE.L    A0,(A1)+                      ; putPicProc
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; LocalToGlobal                                                                             $005A54
;
; Subtracts portBits.bounds.top from v and portBits.bounds.left from h.
; D0, A0 and A1 are restored.
;
; In:    4(SP)  the point
; Out:   the point. The pointer is removed
; Uses:  none
; Doc:   Inside Macintosh Vol I, QuickDraw, LocalToGlobal
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
LocalToGlobal:
        MOVEM.L   D0/A0-A1,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; the port
        MOVEA.L   $10(SP),A1                    ; the point, under the saved registers
        MOVE.W    portBits+bounds+top(A0),D0
        SUB.W     D0,(A1)+                      ; v
        MOVE.W    portBits+bounds+left(A0),D0
        SUB.W     D0,(A1)+                      ; h
        MOVEM.L   (SP)+,D0/A0-A1
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; GlobalToLocal                                                                             $005A74
;
; Adds portBits.bounds.top to v and portBits.bounds.left to h.
; D0, A0 and A1 are restored.
;
; In:    4(SP)  the point
; Out:   the point. The pointer is removed
; Uses:  none
; Doc:   Inside Macintosh Vol I, QuickDraw, GlobalToLocal
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
GlobalToLocal:
        MOVEM.L   D0/A0-A1,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; the port
        MOVEA.L   $10(SP),A1
        MOVE.W    portBits+bounds+top(A0),D0
        ADD.W     D0,(A1)+                      ; v
        MOVE.W    portBits+bounds+left(A0),D0
        ADD.W     D0,(A1)+                      ; h
        MOVEM.L   (SP)+,D0/A0-A1
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; GrafDevice                                                                                $005A94
;
; Stores the device word in the current port. L_mPortWord takes the field
; offset in D0 and the word under the return address.
;
; In:    4(SP)  the device
; Out:   thePort^.device. The word is removed
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, GrafDevice
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
GrafDevice:
        MOVEQ     #0,D0                         ; device
        JMP       L_mPortWord(PC)

;---------------------------------------------------------------------------------------------------
; SetPort                                                                                   $005A9A
;
; Makes the given port the current port.
;
; In:    4(SP)  the port
; Out:   thePort. The argument is removed
; Uses:  A0
; Doc:   Inside Macintosh Vol I, QuickDraw, SetPort
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
SetPort:
        MOVEA.L   (A5),A0
        MOVE.L    4(SP),(A0)                    ; thePort
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; GetPort                                                                                   $005AA4
;
; Returns the current port.
;
; In:    4(SP)  the address of a GrafPtr
; Out:   that GrafPtr. The argument is removed
; Uses:  A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, GetPort
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
GetPort:
        MOVEA.L   (A5),A0
        MOVEA.L   4(SP),A1
        MOVE.L    (A0),(A1)                     ; thePort
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; SetPBits                                                                                  $005AB0
;
; Copies a bitmap into portBits of the current port. SETPORTBITS_SHARE
; copies the bounds.
;
; In:    4(SP)  the bitmap
; Out:   portBits. The argument is removed
; Uses:  A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, SetPortBits
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
SetPBits:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; the port
        LEA       portBits(A0),A0
        MOVEA.L   4(SP),A1
        MOVE.L    (A1)+,(A0)+                   ; baseAddr
        MOVE.W    (A1)+,(A0)+                   ; rowBytes
SETPORTBITS_SHARE:
        MOVE.L    (A1)+,(A0)+                   ; bounds top and left
        MOVE.L    (A1)+,(A0)+                   ; bounds bottom and right
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; PortSize                                                                                  $005AC8
;
; Sets the portRect's right to left + width and its bottom to top + height.
; The height is the word at 4(SP) and the width is the word at 6(SP).
;
; In:    4(SP)  the height
;        6(SP)  the width
; Out:   portRect. Both words are removed
; Uses:  D0, A0
; Doc:   Inside Macintosh Vol I, QuickDraw, PortSize
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
PortSize:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; the port
        MOVE.W    portRect+left(A0),D0
        ADD.W     6(SP),D0                      ; width
        MOVE.W    D0,portRect+right(A0)
        MOVE.W    portRect+top(A0),D0
        ADD.W     4(SP),D0                      ; height
        MOVE.W    D0,portRect+bottom(A0)
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; MovePortTo                                                                                $005AE8
;
; Shifts portBits.bounds so the portRect's top left, in global coordinates,
; is (leftGlobal, topGlobal). The global of a local edge is that edge minus
; the bounds origin. portRect itself is left alone.
;
; In:    4(SP)  topGlobal
;        6(SP)  leftGlobal
; Out:   portBits.bounds. Both words are removed
; Uses:  D0, D1, A0
; Doc:   Inside Macintosh Vol I, QuickDraw, MovePortTo
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
MovePortTo:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; the port
        MOVE.W    portRect+left(A0),D0
        SUB.W     portBits+bounds+left(A0),D0   ; local left, in global
        SUB.W     6(SP),D0                      ; dh
        MOVE.W    portRect+top(A0),D1
        SUB.W     portBits+bounds+top(A0),D1
        SUB.W     4(SP),D1                      ; dv
        ADD.W     D0,portBits+bounds+left(A0)
        ADD.W     D0,portBits+bounds+right(A0)
        ADD.W     D1,portBits+bounds+top(A0)
        ADD.W     D1,portBits+bounds+bottom(A0)
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; SetOrigin                                                                                 $005B18
;
; Moves the local origin. h and v are one point, v then h. When that point
; is already portRect.topLeft, nothing changes. Otherwise dh is h minus
; portRect.left and dv is v minus portRect.top. The same delta is added to
; portBits.bounds, to portRect, and to visRgn through OfsetRgn. The new
; portRect.topLeft is the point that was passed.
;
; In:    4(SP)  v
;        6(SP)  h
; Out:   none. The point is removed
; Uses:  D0, D1, A0, and what OfsetRgn changes
; Doc:   Inside Macintosh Vol I, QuickDraw, SetOrigin
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
SetOrigin:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; the port
        MOVE.L    4(SP),D0                      ; v and h
        CMP.L     portRect+topLeft(A0),D0
        BEQ.S     SETORIGIN_DONE
        MOVE.W    6(SP),D0                      ; h
        SUB.W     portRect+left(A0),D0          ; dh
        MOVE.W    4(SP),D1                      ; v
        SUB.W     portRect+top(A0),D1           ; dv
        ADD.W     D0,portBits+bounds+left(A0)
        ADD.W     D0,portBits+bounds+right(A0)
        ADD.W     D1,portBits+bounds+top(A0)
        ADD.W     D1,portBits+bounds+bottom(A0)
        ADD.W     D0,portRect+left(A0)
        ADD.W     D0,portRect+right(A0)
        ADD.W     D1,portRect+top(A0)
        ADD.W     D1,portRect+bottom(A0)
        MOVE.L    visRgn(A0),-(SP)
        MOVE.W    D0,-(SP)                      ; dh
        MOVE.W    D1,-(SP)                      ; dv. OfsetRgn takes dv nearest the return
        JSR       OfsetRgn(PC)
SETORIGIN_DONE:
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; SetClip                                                                                   $005B66
;
; Copies the given region into the port's clipRgn. The return address is
; popped first, which leaves the region on the stack as CopyRgn's source.
; clipRgn is pushed above it, so it is the destination.
;
; In:    4(SP)  the region
; Out:   clipRgn. CopyRgn removes the argument
; Uses:  A0, A1, and what CopyRgn changes
; Doc:   Inside Macintosh Vol I, QuickDraw, SetClip
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
SetClip:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (A5),A1
        MOVEA.L   (A1),A1                       ; the port
        MOVE.L    clipRgn(A1),-(SP)             ; destination
        MOVE.L    A0,-(SP)
        JMP       CopyRgn(PC)

;---------------------------------------------------------------------------------------------------
; GetClip                                                                                   $005B76
;
; Copies the port's clipRgn into the given region. The return address and
; the region are popped, then clipRgn is pushed under the region. CopyRgn
; sees clipRgn as the source and the caller's region as the destination.
;
; In:    4(SP)  the region
; Out:   that region. CopyRgn removes the argument
; Uses:  D0, A0, A1, and what CopyRgn changes
; Doc:   Inside Macintosh Vol I, QuickDraw, GetClip
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
GetClip:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVE.L    (SP)+,D0                      ; the caller's region
        MOVEA.L   (A5),A1
        MOVEA.L   (A1),A1
        MOVE.L    clipRgn(A1),-(SP)             ; source
        MOVE.L    D0,-(SP)                      ; destination
        MOVE.L    A0,-(SP)
        JMP       CopyRgn(PC)

;---------------------------------------------------------------------------------------------------
; ClipRect                                                                                  $005B8A
;
; Makes the port's clipRgn the given rectangle.
;
; In:    4(SP)  the rectangle
; Out:   clipRgn. The argument is removed
; Uses:  A0, A1, and what RectRgn changes
; Doc:   Inside Macintosh Vol I, QuickDraw, ClipRect
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
ClipRect:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; the port
        MOVEA.L   4(SP),A1                      ; the rectangle
        MOVE.L    clipRgn(A0),-(SP)
        MOVE.L    A1,-(SP)
        JSR       RectRgn(PC)
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; BackPat                                                                                   $005BA0
;
; Copies eight bytes into bkPat of the current port.
;
; In:    4(SP)  the pattern
; Out:   bkPat. The argument is removed
; Uses:  A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, BackPat
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
BackPat:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; the port
        LEA       bkPat(A0),A0
        MOVEA.L   4(SP),A1
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; AddPt                                                                                     $005BB4
;
; Adds the source point to the destination. The source is a point, v then h.
; D0 and A0 are restored. The pointer is removed, then the point.
;
; In:    4(SP)  the destination
;        8(SP)  the source, v then h
; Out:   the destination. Both arguments are removed
; Uses:  none
; Doc:   Inside Macintosh Vol I, QuickDraw, AddPt
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
AddPt:
        MOVEM.L   D0/A0,-(SP)
        MOVEA.L   $C(SP),A0                     ; the destination
        MOVE.W    $10(SP),D0                    ; source v
        ADD.W     D0,(A0)+
        MOVE.W    $12(SP),D0                    ; source h
        ADD.W     D0,(A0)+
        MOVEM.L   (SP)+,D0/A0
        MOVE.L    (SP)+,(SP)                    ; the destination pointer
        MOVE.L    (SP)+,(SP)                    ; the source point
        RTS

;---------------------------------------------------------------------------------------------------
; SubPt                                                                                     $005BD2
;
; Subtracts the source point from the destination. D0 and A0 are restored.
;
; In:    4(SP)  the destination
;        8(SP)  the source, v then h
; Out:   the destination. Both arguments are removed
; Uses:  none
; Doc:   Inside Macintosh Vol I, QuickDraw, SubPt
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
SubPt:
        MOVEM.L   D0/A0,-(SP)
        MOVEA.L   $C(SP),A0
        MOVE.W    $10(SP),D0                    ; source v
        SUB.W     D0,(A0)+
        MOVE.W    $12(SP),D0                    ; source h
        SUB.W     D0,(A0)+
        MOVEM.L   (SP)+,D0/A0
        MOVE.L    (SP)+,(SP)
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; SetPt                                                                                     $005BF0
;
; Stores h and v into the point. On the stack, v is the word nearer the
; return address and h is the next word, so the long is already v then h.
;
; In:    4(SP)  v, and h in the next word
;        8(SP)  the point
; Out:   the point. The arguments are removed
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, SetPt
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
SetPt:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVE.L    (SP)+,D0                      ; v then h
        MOVEA.L   (SP)+,A1                      ; the point
        MOVE.L    D0,(A1)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; EqualPt                                                                                   $005BFA
;
; Compares the two points. SEQ writes $FF when they match, and NEG.B makes
; that a 1. A mismatch stays 0.
;
; In:    the two points, and a boolean byte under them
; Out:   the boolean, 1 or 0. The points are removed
; Uses:  D0, A0
; Doc:   Inside Macintosh Vol I, QuickDraw, EqualPt
; Apple: QuickDraw/Classic/GrafAsm.m.a
;---------------------------------------------------------------------------------------------------
EqualPt:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0                      ; the point nearer the return
        CMP.L     (SP)+,D0                      ; the other point
        SEQ.B     (SP)
        NEG.B     (SP)                          ; 1 or 0
        JMP       (A0)
