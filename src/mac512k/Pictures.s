; Pictures.s
; Pictures
; $00A4DC-$00B208
;
; A picture is the QuickDraw operations that drew it. OpenPicture starts
; one. The standard routines append to it while picSave is set.
; ClosePicture ends it, DrawPicture plays it into a rectangle, and
; KillPicture releases the handle. PicComment and StdComment carry
; comments. StdGetPic and StdPutPic move the bytes. CheckPic and
; PutPicVerb write the port state that changed. ScalePt, MapPt and
; MapRect convert points and rectangles between the two frames.
;
; The picture begins with picSize, a word, and picFrame. The opcodes
; follow, and the first one OpenPicture writes is $11, version 1. $FF
; ends it. $01 to $11 set the clip, the patterns, the pen, the text, the
; colors and the origin. $20 to $23 are lines and $28 to $2B are text.
; $30 to $8F are shapes: the high digit picks the shape and the low 3
; bits are the verb. Bit 3 uses the previous rectangle again. $90 is a
; bitmap; bit 3 packs the rows and the low 3 bits ask for a mask. $A0 is
; a comment and $A1 is a comment with data.
;
; picSave holds a $5C-byte record of that state. Its first long is the
; picture. The word at picMax is the allocated size. The clip region is
; at offset 6. After it come the background pattern, the text, the pen,
; the fill, the last rectangle, the oval size, the origin and the two
; colors. DrawPicture plays with the read index in the word at -$9E of
; the globals and the picture in playPic. It clears both on the way out.
;
; The code at $00AD26 has no branch to it. It copies 25 rows of 32
; points to the top left of the screen and does not return. The rows
; read STOLEN FROM APPLE COMPUTER.
;
; Doc:   Inside Macintosh Vol I, QuickDraw, Pictures
; Apple: QuickDraw 1984: Pictures.a


;---------------------------------------------------------------------------------------------------
; StdComment                                                                                $00A4DC
;
; Records one comment. With no open picture it returns. A data size of 0
; or less writes opcode $A0 and the kind. A positive size writes opcode
; $A1, the kind, the size and the bytes. Nothing is drawn.
;
; In:    scKind(A6)        the kind
;        scDataSize(A6)    the number of bytes
;        scDataHandle(A6)  the data, when the size is positive
; Out:   the arguments are removed
; Uses:  D0, A0, A1. D6 and D7 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Pictures
; Apple: QuickDraw 1984: Pictures.a
;---------------------------------------------------------------------------------------------------
StdComment:
        LINK.W    A6,#0
        MOVEM.L   D6-D7,-(SP)
        MOVEA.L   (A5),A0                       ; the globals
        MOVEA.L   (A0),A0                       ; the port
        TST.L     picSave(A0)
        BEQ.S     STDCOMMENT_CONT_2             ; no open picture
        MOVE.W    scKind(A6),D6
        MOVE.W    scDataSize(A6),D7
        BGT.S     STDCOMMENT_CONT
        MOVE.B    #$A0,-(SP)                    ; no data: opcode $A0, then the kind
        JSR       PutPicByte(PC)
        MOVE.W    D6,-(SP)
        JSR       PutPicWord(PC)
        BRA.S     STDCOMMENT_CONT_2
STDCOMMENT_CONT:
        MOVE.B    #$A1,-(SP)                    ; opcode $A1, then the kind, the size and the bytes
        JSR       PutPicByte(PC)
        MOVE.W    D6,-(SP)
        JSR       PutPicWord(PC)
        MOVE.W    D7,-(SP)
        JSR       PutPicWord(PC)
        MOVE.L    scDataHandle(A6),-(SP)
        JSR       HLock_Inline(PC)
        MOVEA.L   scDataHandle(A6),A0
        MOVE.L    (A0),-(SP)
        MOVE.W    D7,-(SP)
        JSR       PutPicData(PC)
        MOVE.L    scDataHandle(A6),-(SP)
        JSR       HUNLOCK_POP_RTS(PC)
STDCOMMENT_CONT_2:
        MOVEM.L   (SP)+,D6-D7
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; StdGetPic                                                                                 $00A544
;
; Copies bytes out of the picture DrawPicture is playing. The word at
; -$9E of the globals is how far into the picture the read has reached.
; playPic is the picture. The count is unsigned to DBF: a negative count
; copies until that word becomes -1.
;
; In:    the byte count, then the destination. Both are on the stack
; Out:   both arguments are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, Pictures
; Apple: QuickDraw 1984: Pictures.a
;---------------------------------------------------------------------------------------------------
StdGetPic:
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,D1
        MOVEA.L   (SP)+,A1
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVE.W    -$9E(A0),D0                   ; bytes already read
        ADD.W     D1,-$9E(A0)                   ; advance the index by this count
        MOVEA.L   playPic(A0),A0                ; the picture DrawPicture is playing
        MOVEA.L   (A0),A0
        ADDA.W    D0,A0
        BRA.S     STDGETPIC_CONT
STDGETPIC_LOOP:
        MOVE.B    (A0)+,(A1)+
STDGETPIC_CONT:
        DBF       D1,STDGETPIC_LOOP             ; count 0 copies nothing. A negative count runs until the word is -1
        RTS

;---------------------------------------------------------------------------------------------------
; StdPutPic                                                                                 $00A568
;
; Appends bytes to the open picture. picSize is the word at the start of
; the picture. picMax, in the state record, is how many bytes are
; allocated. A full block grows by 256. A size that does not fit in a
; signed word sets picSize to -1 and shrinks the block to 10 bytes, and
; every later put hits that and returns. SetHSize does not return when
; the heap is full.
;
; In:    sppByteCount(A6)  how many bytes
;        sppDataPtr(A6)    where they are
; Out:   the arguments are removed
; Uses:  D0, A0, A1. D6, D7 and A3 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Pictures
; Apple: QuickDraw 1984: Pictures.a
;---------------------------------------------------------------------------------------------------
StdPutPic:
        LINK.W    A6,#0
        MOVEM.L   D6-D7/A3,-(SP)
        MOVEA.L   (A5),A1
        MOVEA.L   (A1),A1
        TST.L     picSave(A1)
        BEQ.S     STDPUTPIC_CONT_5              ; no open picture
        MOVEA.L   picSave(A1),A1
        MOVEA.L   (A1),A1
        MOVEA.L   (A1),A3
        MOVEA.L   (A3),A0
        MOVE.W    sppByteCount(A6),D6
        MOVE.W    (A0),D0
        BMI.S     STDPUTPIC_CONT_5              ; picSize is negative: the picture is already dead
        ADD.W     D6,D0
        BPL.S     STDPUTPIC_CONT_2              ; a positive sum still fits in a signed word
STDPUTPIC_CONT:
        MOVE.W    #$FFFF,(A0)                   ; picSize = -1, and later puts do nothing
        MOVE.L    A3,-(SP)
        MOVE.W    #$000A,-(SP)                  ; the block shrinks to picSize and picFrame
        JSR       SetHSize(PC)
        BRA.S     STDPUTPIC_CONT_5
STDPUTPIC_CONT_2:
        CMP.W     picMax(A1),D0
        BLE.S     STDPUTPIC_CONT_3              ; it still fits in the allocated bytes
        ADDI.W    #$0100,D0                     ; 256 more bytes
        BMI.S     STDPUTPIC_CONT                ; that too overflows a signed word
        MOVE.W    D0,picMax(A1)
        MOVE.L    A3,-(SP)
        MOVE.W    D0,-(SP)
        JSR       SetHSize(PC)
        MOVEA.L   (A3),A0
STDPUTPIC_CONT_3:
        MOVE.W    (A0),D0                       ; where the new bytes go
        ADD.W     D6,(A0)
        ADDA.W    D0,A0
        MOVEA.L   sppDataPtr(A6),A1
        BRA.S     STDPUTPIC_CONT_4
STDPUTPIC_LOOP:
        MOVE.B    (A1)+,(A0)+
STDPUTPIC_CONT_4:
        DBF       D6,STDPUTPIC_LOOP
STDPUTPIC_CONT_5:
        MOVEM.L   (SP)+,D6-D7/A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PicComment                                                                                $00A5D8
;
; The trap. It jumps to commentProc, or to StdComment when grafProcs is
; nil. The arguments stay on the stack for that routine.
;
; In:    the same arguments as StdComment
; Out:   that routine removes them
; Uses:  A0
; Doc:   Inside Macintosh Vol I, QuickDraw, Pictures
; Apple: QuickDraw 1984: Pictures.a
;---------------------------------------------------------------------------------------------------
PicComment:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    grafProcs(A0),D0
        LEA       StdComment(PC),A0
        BEQ.S     PICCOMMENT_USESTD             ; nil grafProcs. The MOVE set the flag
        MOVEA.L   D0,A0
        MOVEA.L   commentProc(A0),A0
PICCOMMENT_USESTD:
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; OpenPicture                                                                               $00A5EE
;
; Starts a picture and returns its handle. A picture that is already open
; returns nil and does not hide the pen. Otherwise the pen is hidden, so
; the recording does not draw. pnVis of -1 still passes CheckPic.
;
; The picture itself is picSize, picFrame and then the opcodes. picSave
; gets a second block, $5C bytes, that remembers the state. DrawPicture
; puts the same state into the port before it plays. The first opcode is
; $11, version 1.
;
; In:    opPicFrame(A6)  the frame rectangle
; Out:   opResult(A6)    the picture, or nil. The frame pointer is removed
; Uses:  D0, A0, A1. A3 and A4 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Pictures
; Apple: QuickDraw 1984: Pictures.a
;---------------------------------------------------------------------------------------------------
OpenPicture:
        LINK.W    A6,#0
        MOVEM.L   A3-A4,-(SP)
        CLR.L     opResult(A6)
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A3
        TST.L     picSave(A3)
        BNE.W     OPENPICTURE_DONE              ; one picture at a time. The result stays nil
        JSR       HidePen(PC)                   ; hide the pen. pnVis -1 still records
        CLR.L     -(SP)
        MOVE.W    #$005C,-(SP)
        JSR       NewHandle_Inline(PC)
        MOVEA.L   (SP)+,A4
        MOVE.L    A4,picSave(A3)
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        CLR.L     -(SP)
        MOVE.W    #$0100,-(SP)
        JSR       NewHandle_Inline(PC)
        MOVEA.L   (SP)+,A1
        MOVE.L    A1,opResult(A6)
        MOVEA.L   (A4),A4
        MOVE.L    A1,(A4)+
        MOVEA.L   (A1),A1
        MOVE.W    #picData,(A1)+                ; picSize. The opcodes start at picData
        MOVEA.L   opPicFrame(A6),A0
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.W    #$0100,(A4)+                  ; picMax, the bytes allocated for the picture
        MOVE.L    (SP)+,(A4)+                   ; the clip region, empty
        CLR.L     (A4)+                         ; bkPat, white. Then txFont and txFace
        CLR.L     (A4)+
        CLR.L     (A4)+
        MOVE.W    #srcOr,(A4)+                  ; txMode
        CLR.W     (A4)+
        CLR.L     (A4)+
        MOVE.L    #$10001,D0                    ; the point (1, 1): tx numer, tx denom, then pnSize
        MOVE.L    D0,(A4)+
        MOVE.L    D0,(A4)+
        CLR.L     (A4)+
        CLR.L     (A4)+
        MOVE.L    D0,(A4)+
        MOVE.W    #patCopy,(A4)+
        MOVEQ     #-1,D0                        ; pnPat and fillPat, black
        MOVE.L    D0,(A4)+
        MOVE.L    D0,(A4)+
        MOVE.L    D0,(A4)+
        MOVE.L    D0,(A4)+
        CLR.L     (A4)+                         ; the last rectangle, empty, then ovSize
        CLR.L     (A4)+
        CLR.L     (A4)+
        MOVE.L    portRect(A3),(A4)+            ; the origin
        MOVE.L    #blackColor,(A4)+             ; fgColor
        MOVE.L    #whiteColor,(A4)+             ; bkColor
        MOVE.W    #$1101,-(SP)                  ; opcode $11, version 1
        JSR       PutPicWord(PC)
OPENPICTURE_DONE:
        MOVEM.L   (SP)+,A3-A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; ClosePicture                                                                              $00A69C
;
; Ends the open picture. Opcode $FF is written, the picture block shrinks
; to picSize, and the clip region and the state record are released. The
; handle OpenPicture returned is the picture and it stays. The pen is
; shown. With no open picture the pen is left as it was.
;
; In:    none
; Out:   picSave is nil
; Uses:  D0, A0, A1. D6, D7, A3 and A4 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Pictures
; Apple: QuickDraw 1984: Pictures.a
;---------------------------------------------------------------------------------------------------
ClosePicture:
        MOVEM.L   D6-D7/A3-A4,-(SP)
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A3
        MOVE.L    picSave(A3),D7
        BEQ.S     CLOSEPICTURE_GOHOME           ; no open picture: the pen was not hidden
        MOVE.B    #$FF,-(SP)                    ; opcode $FF
        JSR       PutPicByte(PC)
        MOVEA.L   D7,A0
        MOVEA.L   (A0),A0
        MOVE.L    6(A0),D6                      ; the clip region, at offset 6 of the state
        MOVEA.L   (A0),A1
        MOVEA.L   (A1),A0
        MOVE.W    (A0),D0
        BMI.S     CLOSEPICTURE_OVERFLO          ; negative picSize: leave the 10-byte picture
        MOVE.L    A1,-(SP)
        MOVE.W    D0,-(SP)
        JSR       SetHSize(PC)
CLOSEPICTURE_OVERFLO:
        MOVE.L    D6,-(SP)
        JSR       DisposRgn(PC)
        MOVE.L    D7,-(SP)
        JSR       KILLPICTURE_BODY(PC)          ; release the state. The picture handle stays with the caller
        CLR.L     picSave(A3)
        JSR       ShowPen(PC)                   ; the HidePen from OpenPicture
CLOSEPICTURE_GOHOME:
        MOVEM.L   (SP)+,D6-D7/A3-A4
        RTS

;---------------------------------------------------------------------------------------------------
; KillPicture                                                                               $00A6E4
;
; Disposes the picture handle. ClosePicture has already released the state
; record and its clip.
;
; In:    the picture, on the stack
; Out:   the picture is removed
; Uses:  A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, Pictures
; Apple: QuickDraw 1984: Pictures.a
;---------------------------------------------------------------------------------------------------
KillPicture:
        JMP       KILLPICTURE_BODY(PC)          ; DisposHandle. The state record is already gone

;---------------------------------------------------------------------------------------------------
; DrawPicture                                                                               $00A6E8
;
; Plays a picture into the current port, scaled from picFrame to the
; destination. An empty destination or an empty frame returns before the
; port is changed. A nil or purged picture is read through address 0.
;
; The text scale is the destination size over the frame size. Shapes use
; the two rectangles instead. The port is saved, then set to the state
; OpenPicture recorded, with an empty clip: nothing shows until opcode
; $01. The first pnSize is (1, 1) and is not scaled. A pnSize opcode later
; in the picture is scaled, so two lines with the same pen can differ.
;
; The read index is the word at -$9E of the globals, and the picture is
; playPic. Both are cleared on the way out, so a grafProc must not call
; DrawPicture: the inner call would clear the outer picture's place.
;
; In:    dpDstRect(A6)    the destination rectangle
;        dpMyPicture(A6)  the picture
; Out:   both arguments are removed
; Uses:  D0-D2, A0, A1. D3-D7 and A2-A4 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Pictures
; Apple: QuickDraw 1984: Pictures.a
;---------------------------------------------------------------------------------------------------
DrawPicture:
        LINK.W    A6,#-$A0
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A3
        MOVEA.L   dpDstRect(A6),A0
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        BLE.W     DRAWPICTURE_GOHOME            ; no width
        MOVE.W    D0,-dpPlayState+playNumer+h(A6)
        MOVE.W    bottom(A0),D0
        SUB.W     top(A0),D0
        BLE.W     DRAWPICTURE_GOHOME            ; no height
        MOVE.W    D0,-dpPlayState+playNumer(A6)
        LEA       -dpPlayState+playToRect(A6),A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVEA.L   dpMyPicture(A6),A0
        MOVEA.L   (A0),A0
        LEA       picFrame(A0),A0               ; past picSize
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        BLE.W     DRAWPICTURE_GOHOME            ; the frame has no width
        MOVE.W    D0,-dpPlayState+playDenom+h(A6)
        MOVE.W    bottom(A0),D0
        SUB.W     top(A0),D0
        BLE.W     DRAWPICTURE_GOHOME            ; the frame has no height
        MOVE.W    D0,-dpPlayState+playDenom(A6)
        LEA       -dpPlayState+playFromRect(A6),A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVEA.L   A3,A0
        LEA       -dpSavePort(A6),A1
        MOVEQ     #53,D0                        ; 54 words: the port through grafProcs
STDPUTPIC_LOOP_2:
        MOVE.W    (A0)+,(A1)+
        DBF       D0,STDPUTPIC_LOOP_2
        CLR.L     patAlign(A4)                  ; so a pattern lines up with the origin
        MOVE.L    dpMyPicture(A6),playPic(A4)   ; the picture StdGetPic reads
        MOVE.W    #picData,-$9E(A4)             ; read the first opcode, after picSize and picFrame
        LEA       -dpPlayState(A6),A0
        CLR.L     (A0)+                         ; the last rectangle, the pen, the text point and the oval size
        CLR.L     (A0)+
        CLR.L     (A0)+
        CLR.L     (A0)+
        CLR.L     (A0)+
        MOVE.L    clipRgn(A3),-dpPlayState+playUserClip(A6)
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        MOVE.L    (SP)+,-dpPlayState+playTheClip(A6)
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        MOVE.L    (SP)+,clipRgn(A3)             ; empty, so nothing shows until opcode $01 writes a clip
        LEA       bkPat(A3),A0
        CLR.L     (A0)+                         ; bkPat, white. The same values OpenPicture stored
        CLR.L     (A0)+
        MOVEQ     #-1,D0
        MOVE.L    D0,(A0)+
        MOVE.L    D0,(A0)+
        CLR.L     (A0)+
        MOVE.L    #$10001,D1                    ; pnSize (1, 1). This one is not scaled
        MOVE.L    D1,(A0)+
        MOVE.W    #patCopy,(A0)+                ; pnMode
        MOVE.L    D0,(A0)+
        MOVE.L    D0,(A0)+                      ; pnPat, black
        ADDQ.W    #2,A0                         ; leave pnVis alone
        CLR.L     (A0)+                         ; txFont and txFace
        MOVE.W    #srcOr,(A0)+                  ; txMode
        CLR.W     (A0)+
        CLR.L     (A0)+                         ; spExtra
        MOVE.L    #blackColor,(A0)+             ; fgColor
        MOVE.L    #whiteColor,(A0)+             ; bkColor
MORE:
        CLR.B     -(SP)                         ; PicItem returns 0 at opcode $FF
        PEA       -dpPlayState(A6)
        JSR       PicItem(PC)
        MOVE.B    (SP)+,D0
        BNE.S     MORE
        MOVE.L    -dpPlayState+playTheClip(A6),-(SP)
        JSR       DisposRgn(PC)
        MOVE.L    clipRgn(A3),-(SP)
        JSR       DisposRgn(PC)
        LEA       -dpSavePort(A6),A0
        MOVEQ     #53,D0
MORE_LOOP:
        MOVE.W    (A0)+,(A3)+
        DBF       D0,MORE_LOOP
        CLR.L     patAlign(A4)
        CLR.L     playPic(A4)
        CLR.W     -$9E(A4)
DRAWPICTURE_GOHOME:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PicItem                                                                                   $00A80E
;
; Plays one opcode. piResult is 0 for opcode $FF and 1 for every other
; opcode, including one this ROM does not know. An unknown opcode is not
; skipped. Its data is then read as more opcodes.
;
; Below $20 the opcode is one entry in PICITEM_OP_TBL: $00 does nothing,
; $01 clip, $02 bkPat, $03 txFont, $04 txFace, $05 txMode, $06 spExtra,
; $07 pnSize, $08 pnMode, $09 pnPat, $0A fillPat, $0B ovSize, $0C origin,
; $0D txSize, $0E fgColor, $0F bkColor, $10 the text ratio, $11 the
; version byte. $12 to $1F do nothing.
;
; From $20 up, the high digit picks the kind and the low 3 bits are the
; verb. Bit 3 is piSameFlag. Digit 2 is lines, and with bit 3 set it is
; text. Then rectangle, round rectangle, oval, arc, polygon, region,
; bitmap and comment. A bitmap whose low 3 bits are not zero has a mask,
; and bit 3 packs each row. A comment with a zero verb is a kind alone.
;
; In:    piPlayState(A6)  the frame, the destination, the scale and the clip
;        piResult(A6)     the byte DrawPicture tests
; Out:   the play-state pointer is removed. The result byte stays
; Uses:  D0-D2, A0, A1. D3-D7 and A2-A4 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Pictures
; Apple: QuickDraw 1984: Pictures.a
;---------------------------------------------------------------------------------------------------
PicItem:
        LINK.W    A6,#-$134
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A3
        BSR.W     GETUBYTE                      ; one opcode
        MOVE.W    D0,D7
        CMPI.B    #$FF,D7                       ; opcode $FF ends the picture
        BNE.S     NOTEND
        CLR.B     piResult(A6)                  ; DrawPicture stops
        BRA.W     KILL1_EXIT
NOTEND:
        MOVE.B    #1,piResult(A6)
        CMPI.W    #$0020,D7
        BCS.W     NOTEND_OK
        MOVE.B    D7,D0
        ANDI.W    #$00F0,D0
        BTST.B    #3,D7                         ; bit 3: same rectangle, packed rows, or a short form
        SNE.B     -piSameFlag(A6)
        ANDI.W    #7,D7                         ; the low 3 bits are the verb, or the small opcode kind
        LSR.W     #3,D0
        MOVE.W    PICITEM_DISPATCH_TBL(PC,D0.W),D0
        JMP       PICITEM_DISPATCH_TBL(PC,D0.W)
PICITEM_DISPATCH_TBL:
        DC.W      $0622,$0622,$01B2,$02C4,$02E0,$0304,$0320,$0348
        DC.W      $037C,$03B0,$0484,$0622,$0622,$0622,$0622,$0622
        DC.W      $0622
NOTEND_OK:
        ANDI.W    #$001F,D7
        ADD.W     D7,D7
        MOVE.W    PICITEM_OP_TBL(PC,D7.W),D0
        JMP       PICITEM_OP_TBL(PC,D0.W)
PICITEM_OP_TBL:
        DC.W      $05F2,$0040,$009E,$00A4,$00AA,$00B4,$00C0,$00C6
        DC.W      $0116,$011E,$0126,$012E,$014E,$00BA,$0092,$0098
        DC.W      $00E6,$010E,$05F2,$05F2,$05F2,$05F2,$05F2,$05F2
        DC.W      $05F2,$05F2,$05F2,$05F2,$05F2,$05F2,$05F2,$05F2
        BSR.W     GETHNDL                       ; $01 clip
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    -piHandle1(A6),-(SP)
        MOVE.L    playTheClip(A2),-(SP)
XCLIP2:
        JSR       CopyRgn(PC)                   ; the picture clip into playTheClip
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    -piHandle1(A6),-(SP)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       MapRgn(PC)                    ; from the frame into the destination
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    -piHandle1(A6),-(SP)
        MOVE.L    playUserClip(A2),-(SP)
        MOVE.L    clipRgn(A3),-(SP)
        JSR       SectRgn(PC)                   ; intersect the caller's clip. The port clip was empty
        BRA.W     KILL1
GET8:
        MOVEQ     #8,D6
        BRA.W     GETDONE
GET4:
        MOVEQ     #4,D6
        BRA.W     GETDONE
GET2:
        MOVEQ     #2,D6
        BRA.W     GETDONE
        LEA       fgColor(A3),A3                ; $0E fgColor
        BRA.S     GET4
        LEA       bkColor(A3),A3                ; $0F bkColor
        BRA.S     GET4
        LEA       bkPat(A3),A3                  ; $02 bkPat
        BRA.S     GET8
        LEA       txFont(A3),A3                 ; $03 txFont
        BRA.S     GET2
        LEA       txFace(A3),A3                 ; $04 txFace, one byte
        MOVEQ     #1,D6
        BRA.W     GETDONE
        LEA       txMode(A3),A3                 ; $05 txMode
        BRA.S     GET2
        LEA       txSize(A3),A3                 ; $0D txSize
        BRA.S     GET2
        LEA       spExtra(A3),A3                ; $06 spExtra, a long
        BRA.S     GET4
        JSR       GETWORD_NO(PC)                ; $07 pnSize, a long, then scaled on each axis
        MOVE.L    D0,pnSize(A3)
        PEA       pnSize(A3)
        MOVEA.L   piPlayState(A6),A2
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       ScalePt(PC)
        BRA.W     KILL1_EXIT
        MOVEA.L   piPlayState(A6),A3            ; $10 tx ratio: numer, then denom, then scale both
        JSR       GETWORD_NO(PC)
        MOVE.L    D0,playNumer(A3)
        JSR       GETWORD_NO(PC)
        MOVE.L    D0,playDenom(A3)
        PEA       playNumer(A3)
        PEA       playFromRect(A3)
        PEA       playToRect(A3)
        JSR       ScalePt(PC)
        BRA.W     KILL1_EXIT
        BSR.W     GETUBYTE                      ; $11 version. The byte is the version and it is ignored
        BRA.W     KILL1_EXIT
        LEA       pnMode(A3),A3                 ; $08 pnMode
        BRA.W     GET2
        LEA       pnPat(A3),A3                  ; $09 pnPat
        BRA.W     GET8
        LEA       fillPat(A3),A3                ; $0A fillPat
        BRA.W     GET8
        JSR       GETWORD_NO(PC)                ; $0B ovSize. ScalePt leaves it in playOvalSize
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    D0,playOvalSize(A2)
        PEA       playOvalSize(A2)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       ScalePt(PC)
        BRA.W     KILL1_EXIT
        JSR       GETWORD_NO(PC)                ; $0C origin. The high word is dh and the low word is dv
        MOVEA.L   piPlayState(A6),A2
        ADD.W     D0,playFromRect(A2)
        ADD.W     D0,playFromRect+bottom(A2)
        ADD.W     D0,patAlign(A4)               ; dv, the low word, moves the frame down and patAlign.v
        SWAP      D0
        ADD.W     D0,playFromRect+left(A2)      ; dh moves the frame across, and patAlign.h
        ADD.W     D0,playFromRect+right(A2)
        ADD.W     D0,patAlign+h(A4)
        MOVE.L    playTheClip(A2),-(SP)
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        MOVE.L    (SP),-piHandle1(A6)
        BRA.W     XCLIP2                        ; map the clip again, as opcode $01 does
        TST.B     -piSameFlag(A6)               ; $28-$2B are text. $20-$27 fall through into the lines
        BNE.W     TEXTOP
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    playPenLoc(A2),D0
        BTST.B    #0,D7                         ; bit 0: the start is the pen, not a new point
        BNE.S     LNFROM
        BSR.W     GETWORD_NO
LNFROM:
        MOVE.L    D0,pnLoc(A3)
        MOVE.L    D0,-piNewPt(A6)
        MOVEA.L   piPlayState(A6),A2
        PEA       pnLoc(A3)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       MapPt(PC)
        BTST.B    #1,D7
        BNE.S     SHORTLN                       ; bit 1: dh and dv are signed bytes, added to the start
        BSR.W     GETWORD_NO
        MOVE.L    D0,-piNewPt(A6)
        BRA.S     LNOK
SHORTLN:
        BSR.W     GETSBYTE
        ADD.W     D0,-piNewPt+h(A6)
        BSR.W     GETSBYTE
        ADD.W     D0,-piNewPt(A6)
LNOK:
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    -piNewPt(A6),playPenLoc(A2)
        PEA       -piNewPt(A6)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       MapPt(PC)
        MOVE.L    -piNewPt(A6),-(SP)
        LEA       StdLine(PC),A0                ; the end point is the argument. lineProc, or StdLine
        MOVE.L    grafProcs(A3),D0
        BEQ.W     CALL0
        MOVEA.L   D0,A0
        MOVEA.L   lineProc(A0),A0
        BRA.W     CALL0
TEXTOP:
        ANDI.W    #3,D7
        BEQ.S     LONGTXT                       ; bits 0 and 1 clear: a full text point
        BTST.B    #0,D7
        BEQ.S     PICITEM_DHOK                  ; bit 0 clear: no dh byte
        BSR.W     GETUBYTE
        MOVEA.L   piPlayState(A6),A2
        ADD.W     D0,playTextLoc+h(A2)          ; dh, one unsigned byte
PICITEM_DHOK:
        BTST.B    #1,D7
        BEQ.S     TEXTOP2                       ; bit 1 clear: no dv byte
        BSR.W     GETUBYTE
        MOVEA.L   piPlayState(A6),A2
        ADD.W     D0,playTextLoc(A2)            ; dv, one unsigned byte
        BRA.S     TEXTOP2
LONGTXT:
        BSR.W     GETWORD_NO
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    D0,playTextLoc(A2)
TEXTOP2:
        BSR.W     GETUBYTE                      ; the count is one byte. The characters follow
        MOVE.W    D0,D6
        PEA       -piTxData(A6)
        MOVE.W    D6,-(SP)
        JSR       GetPicData(PC)
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    playTextLoc(A2),pnLoc(A3)
        PEA       pnLoc(A3)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       MapPt(PC)
        MOVE.W    D6,-(SP)
        PEA       -piTxData(A6)
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    playNumer(A2),-(SP)
        MOVE.L    playDenom(A2),-(SP)
        LEA       StdText(PC),A0                ; textProc, or StdText. The scale is numer then denom
        MOVE.L    grafProcs(A3),D0
        BEQ.W     CALL0
        MOVEA.L   D0,A0
        MOVEA.L   textProc(A0),A0
        BRA.W     CALL0
        MOVE.B    D7,-(SP)                      ; $30-$37 rectangle. The verb is the low 3 bits
        BSR.W     GETRECT
        LEA       StdRect(PC),A0
        MOVE.L    grafProcs(A3),D0
        BEQ.W     CALL0
        MOVEA.L   D0,A0
        MOVEA.L   rectProc(A0),A0
        BRA.W     CALL0
        MOVE.B    D7,-(SP)                      ; $40-$47 round rectangle, then the oval size
        BSR.W     GETRECT
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    playOvalSize(A2),-(SP)
        LEA       StdRRect(PC),A0
        MOVE.L    grafProcs(A3),D0
        BEQ.W     CALL0
        MOVEA.L   D0,A0
        MOVEA.L   rRectProc(A0),A0
        BRA.W     CALL0
        MOVE.B    D7,-(SP)                      ; $50-$57 oval
        BSR.W     GETRECT
        LEA       StdOval(PC),A0
        MOVE.L    grafProcs(A3),D0
        BEQ.W     CALL0
        MOVEA.L   D0,A0
        MOVEA.L   ovalProc(A0),A0
        BRA.W     CALL0
        MOVE.B    D7,-(SP)                      ; $60-$67 arc, then the start angle and the arc angle
        BSR.W     GETRECT
        BSR.W     GETWORD
        MOVE.W    D0,-(SP)
        BSR.W     GETWORD
        MOVE.W    D0,-(SP)
        LEA       StdArc(PC),A0
        MOVE.L    grafProcs(A3),D0
        BEQ.W     CALL0
        MOVEA.L   D0,A0
        MOVEA.L   arcProc(A0),A0
        BRA.W     CALL0
        BSR.W     GETHNDL                       ; $70-$77 polygon
        MOVE.L    -piHandle1(A6),-(SP)
        MOVEA.L   piPlayState(A6),A2
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       MapPoly(PC)
        MOVE.B    D7,-(SP)
        MOVE.L    -piHandle1(A6),-(SP)
        LEA       StdPoly(PC),A0
        MOVE.L    grafProcs(A3),D0
        BEQ.W     CALL1
        MOVEA.L   D0,A0
        MOVEA.L   polyProc(A0),A0
        BRA.W     CALL1
        BSR.W     GETHNDL                       ; $80-$87 region
        MOVE.L    -piHandle1(A6),-(SP)
        MOVEA.L   piPlayState(A6),A2
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       MapRgn(PC)
        MOVE.B    D7,-(SP)
        MOVE.L    -piHandle1(A6),-(SP)
        LEA       StdRgn(PC),A0
        MOVE.L    grafProcs(A3),D0
        BEQ.W     CALL1
        MOVEA.L   D0,A0
        MOVEA.L   rgnProc(A0),A0
        BRA.W     CALL1
        PEA       -piSrcBits+rowBytes(A6)
        MOVE.W    #$001A,-(SP)                  ; rowBytes, bounds, source rectangle and destination: 26 bytes
        JSR       GetPicData(PC)
        MOVEA.L   piPlayState(A6),A2
        PEA       -piDstRect(A6)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       MapRect(PC)
        PEA       -piSrcBits(A6)
        PEA       -piSrcRect(A6)
        PEA       -piDstRect(A6)
        BSR.W     GETWORD
        MOVE.W    D0,-(SP)
        TST.W     D7                            ; low 3 bits clear: no mask
        BNE.S     USERGN
        CLR.L     -(SP)
        BRA.S     USERGN_CONT
USERGN:
        BSR.W     GETHNDL
        MOVE.L    -piHandle1(A6),-(SP)
        MOVE.L    -piHandle1(A6),-piHandle2(A6)
USERGN_CONT:
        MOVE.W    -piSrcBits+bounds+bottom(A6),D6  ; a negative height makes this a large unsigned run
        SUB.W     -piSrcBits+bounds+top(A6),D6
        MOVE.W    D6,D5
        MULU.W    -piSrcBits+rowBytes(A6),D5
        CLR.L     -(SP)
        MOVE.W    D5,-(SP)
        JSR       NewHandle_Inline(PC)
        MOVE.L    (SP),-piHandle1(A6)
        JSR       HLock_Inline(PC)
        MOVEA.L   -piHandle1(A6),A0
        TST.B     -piSameFlag(A6)               ; bit 3: each row is packed. The length is one byte
        BEQ.S     PICITEM_NOPACK
        MOVE.L    (A0),-piDstPtr(A6)
        BRA.S     PICITEM_START1
PICITEM_MORE1:
        BSR.W     GETUBYTE
        PEA       -piTxData(A6)
        MOVE.L    (SP),-piSrcPtr(A6)
        MOVE.W    D0,-(SP)
        JSR       GetPicData(PC)
        PEA       -piSrcPtr(A6)
        PEA       -piDstPtr(A6)
        MOVE.W    -piSrcBits+rowBytes(A6),-(SP)
        JSR       UnpackBits(PC)
PICITEM_START1:
        DBF       D6,PICITEM_MORE1
        BRA.S     DOBITS
PICITEM_NOPACK:
        MOVE.L    (A0),-(SP)
        MOVE.W    D5,-(SP)
        JSR       GetPicData(PC)
DOBITS:
        MOVEA.L   -piHandle1(A6),A0
        MOVE.L    (A0),-piSrcBits(A6)
        LEA       StdBits(PC),A0                ; bitsProc, or StdBits
        MOVE.L    grafProcs(A3),D0
        BEQ.W     BITSOK
        MOVEA.L   D0,A0
        MOVEA.L   bitsProc(A0),A0
BITSOK:
        JSR       (A0)
        MOVE.L    -piHandle1(A6),-(SP)
        JSR       HUNLOCK_POP_RTS(PC)
        TST.W     D7                            ; no mask: only the bitmap handle is ours
        BEQ.W     KILL1
        BRA.W     KILL2
        BSR.W     GETWORD
        MOVE.W    D0,-(SP)                      ; $A0-$A7 comment. A zero verb is the kind alone
        TST.B     D7
        BNE.S     LONGCOM
        CLR.W     -(SP)
        CLR.L     -(SP)
        LEA       StdComment(PC),A0
        MOVE.L    grafProcs(A3),D0
        BEQ.W     CALL0
        MOVEA.L   D0,A0
        MOVEA.L   commentProc(A0),A0
        BRA.W     CALL0
LONGCOM:
        BSR.W     GETWORD
        MOVE.W    D0,-(SP)
        CLR.W     D4                            ; the size word was consumed. The data starts at byte 0
        BSR.W     GETHND2
        MOVE.L    -piHandle1(A6),-(SP)
        LEA       StdComment(PC),A0
        MOVE.L    grafProcs(A3),D0
        BEQ.W     CALL1
        MOVEA.L   D0,A0
        MOVEA.L   commentProc(A0),A0
        BRA.W     CALL1

;---------------------------------------------------------------------------------------------------
; the hidden picture                                                                        $00AD26
;
; No branch, call or table in this ROM reaches here. The 25 longs are a
; picture of 32 by 25 points, one long to a row. It is copied to the top
; left of the screen, and the loop after it does not exit. The picture
; reads STOLEN FROM APPLE COMPUTER, with an Apple mark. QuickDraw 1984
; has the same bytes in Pictures.a.
;---------------------------------------------------------------------------------------------------
        MOVEA.L   (A5),A0
        MOVEA.L   screenBits(A0),A1             ; baseAddr of the screen
        MOVE.W    screenBits+rowBytes(A0),D0
        LEA       LAYOUT(PC),A0
        MOVEQ     #24,D1                        ; 25 rows, 32 points each
LOOP1:
        MOVE.L    (A0)+,(A1)
        ADDA.W    D0,A1
        DBF       D1,LOOP1
LOOP2:
        BRA.S     LOOP2
LAYOUT:
        DC.W      $0000,$0000,$7EE9,$D200,$44A9,$1A00,$74A9,$9610
        DC.W      $14A9,$1230,$74EF,$D260,$0000,$0040
        DC.B      'wtCXEW'
        DC.W      $C7FC,$7755,$4FFE,$4654,$4FF8,$4574,$4FF0,$0000
        DC.W      $0FF0,$7774,$EFF8,$5554,$8FFE,$7774,$CFFE,$5444
        DC.W      $87BC,$5447,$E318,$0000,$0000,$7745,$D7FE
        DC.B      'EmUJEU'
        DC.W      $D56E,$4545,$154C,$7745,$1D7A,$0000,$0000
GETDONE:
        MOVE.L    A3,-(SP)                      ; D6 bytes into the port field A3 points at
        MOVE.W    D6,-(SP)
        JSR       GetPicData(PC)
        BRA.W     KILL1_EXIT
GETUBYTE:
        CLR.B     -(SP)
        MOVE.L    SP,-(SP)
        MOVE.W    #1,-(SP)
        JSR       GetPicData(PC)
        CLR.W     D0
        MOVE.B    (SP)+,D0                      ; zero-extended
        RTS
GETSBYTE:
        CLR.B     -(SP)
        MOVE.L    SP,-(SP)
        MOVE.W    #1,-(SP)
        JSR       GetPicData(PC)
        MOVE.B    (SP)+,D0
        EXT.W     D0                            ; sign-extended
        RTS
GETWORD:
        CLR.W     -(SP)
        MOVE.L    SP,-(SP)
        MOVE.W    #2,-(SP)
        JSR       GetPicData(PC)
        MOVE.W    (SP)+,D0
        RTS
GETWORD_NO:
        CLR.L     -(SP)                         ; four bytes, despite the name
        MOVE.L    SP,-(SP)
        MOVE.W    #4,-(SP)
        JSR       GetPicData(PC)
        MOVE.L    (SP)+,D0
        RTS
GETRECT:
        TST.B     -piSameFlag(A6)               ; bit 3: the rectangle is the one already in playTheRect
        BNE.S     SAME1
        MOVEA.L   piPlayState(A6),A2
        PEA       playTheRect(A2)
        MOVE.W    #8,-(SP)
        JSR       GetPicData(PC)
SAME1:
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    playTheRect(A2),-piDstRect(A6)
        MOVE.L    playTheRect+botRight(A2),-piDstRect+botRight(A6)
        PEA       -piDstRect(A6)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       MapRect(PC)
        MOVEA.L   (SP)+,A0                      ; our return. The mapped rectangle stays above it
        PEA       -piDstRect(A6)
        JMP       (A0)
GETHNDL:
        MOVEQ     #2,D4                         ; a region or a polygon includes its size word
        BSR.S     GETWORD
GETHND2:
        MOVE.W    D0,D5
        CLR.L     -(SP)
        MOVE.W    D5,-(SP)
        JSR       NewHandle_Inline(PC)
        MOVE.L    (SP),-piHandle1(A6)
        JSR       HLock_Inline(PC)
        MOVEA.L   -piHandle1(A6),A0
        MOVEA.L   (A0),A0
        MOVE.W    D5,(A0)                       ; the size is already stored. Read the bytes after D4
        SUB.W     D4,D5
        PEA       0(A0,D4.W)
        MOVE.W    D5,-(SP)
        JSR       GetPicData(PC)
        MOVE.L    -piHandle1(A6),-(SP)
        JSR       HUNLOCK_POP_RTS(PC)
        RTS
CALL0:
        JSR       (A0)
        BRA.S     KILL1_EXIT
CALL1:
        JSR       (A0)
        BRA.S     KILL1
KILL2:
        MOVE.L    -piHandle2(A6),-(SP)
        JSR       KILLPICTURE_BODY(PC)          ; the mask, then the bitmap
KILL1:
        MOVE.L    -piHandle1(A6),-(SP)
        JSR       KILLPICTURE_BODY(PC)
KILL1_EXIT:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; GetPicData                                                                                $00AE84
;
; Reads bytes through getPicProc, or through StdGetPic when grafProcs is
; nil. The arguments stay on the stack for that routine.
;
; In:    the destination, then the byte count
; Out:   that routine removes them
; Uses:  A0
;---------------------------------------------------------------------------------------------------
GetPicData:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    grafProcs(A0),D0
        BNE.S     GETPICDATA_EMPTY              ; grafProcs is set: call getPicProc
        JMP       StdGetPic(PC)
GETPICDATA_EMPTY:
        MOVEA.L   D0,A0
        MOVEA.L   getPicProc(A0),A0
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PutPicData                                                                                $00AE9A
;
; Writes bytes through putPicProc, or through StdPutPic when grafProcs is
; nil.
;
; In:    the source, then the byte count
; Out:   that routine removes them
; Uses:  A0
;---------------------------------------------------------------------------------------------------
PutPicData:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    grafProcs(A0),D0
        BNE.S     PUTPICDATA_EMPTY
        JMP       StdPutPic(PC)
PUTPICDATA_EMPTY:
        MOVEA.L   D0,A0
        MOVEA.L   putPicProc(A0),A0
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PutPicByte                                                                                $00AEB0
;
; Writes the byte and removes it.
;
; In:    the byte, on the stack
; Out:   the byte is removed
; Uses:  A0, and what PutPicData uses
;---------------------------------------------------------------------------------------------------
PutPicByte:
        PEA       4(SP)                         ; the byte is just past the return PutPicData will see
        MOVE.W    #1,-(SP)
        JSR       PutPicData(PC)
        MOVEA.L   (SP)+,A0
        TST.B     (SP)+
        JMP       (A0)
PutPicWord:

;---------------------------------------------------------------------------------------------------
; PutPicWord                                                                                $00AEC2
;
; Writes the word and removes it.
;
; In:    the word, on the stack
; Out:   the word is removed
; Uses:  A0, and what PutPicData uses
;---------------------------------------------------------------------------------------------------
        PEA       4(SP)
        MOVE.W    #2,-(SP)
        JSR       PutPicData(PC)
        MOVEA.L   (SP)+,A0
        TST.W     (SP)+
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PutPicLong                                                                                $00AED4
;
; Writes the long and removes it.
;
; In:    the long, on the stack
; Out:   the long is removed
; Uses:  A0, and what PutPicData uses
;---------------------------------------------------------------------------------------------------
PutPicLong:
        PEA       4(SP)
        MOVE.W    #4,-(SP)
        JSR       PutPicData(PC)
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; PutPicPat                                                                                 $00AEE4
;
; Writes eight bytes from the pointer, and removes the pointer.
;
; In:    the pattern, on the stack
; Out:   the pointer is removed
; Uses:  A0, and what PutPicData uses
;---------------------------------------------------------------------------------------------------
PutPicPat:
        MOVEA.L   (SP)+,A0                      ; the pattern pointer stays under this return. Eight bytes
        MOVE.W    #8,-(SP)
        MOVE.L    A0,-(SP)
        JMP       PutPicData(PC)

;---------------------------------------------------------------------------------------------------
; PutPicRect                                                                                $00AEF0
;
; Writes a rectangle opcode. The state keeps the last rectangle at offset
; $44. The same two longs set bit 3 of the opcode and write no rectangle.
; Otherwise the rectangle is stored and the eight bytes follow the opcode.
;
; In:    the opcode byte, then the rectangle
; Out:   both are removed
; Uses:  D0-D2, A0, A1
;---------------------------------------------------------------------------------------------------
PutPicRect:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        MOVE.B    (SP)+,D2
        MOVE.L    A0,-(SP)
        MOVE.L    (A1),D0
        MOVE.L    4(A1),D1
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVEA.L   picSave(A0),A0
        MOVEA.L   (A0),A0
        CMP.L     $44(A0),D0                    ; the last rectangle in the state
        BNE.S     NOTSAME
        CMP.L     $48(A0),D1
        BNE.S     NOTSAME
        ADDQ.W    #8,D2                         ; bit 3 of the opcode: the rectangle is already in the picture
        MOVE.B    D2,-(SP)
        JSR       PutPicByte(PC)
        RTS
NOTSAME:
        MOVE.L    D0,$44(A0)
        MOVE.L    D1,$48(A0)
        MOVE.L    A1,-(SP)
        MOVE.W    #8,-(SP)
        MOVE.B    D2,-(SP)
        JSR       PutPicByte(PC)
        JSR       PutPicData(PC)
        RTS

;---------------------------------------------------------------------------------------------------
; PutPicRgn                                                                                 $00AF38
;
; Writes the region, including its size word, and removes the handle.
;
; In:    the region, on the stack
; Out:   the handle is removed
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
PutPicRgn:
        MOVE.L    4(SP),-(SP)
        JSR       HLock_Inline(PC)
        MOVEA.L   4(SP),A0
        MOVEA.L   (A0),A0
        MOVE.L    A0,-(SP)
        MOVE.W    (A0),-(SP)
        JSR       PutPicData(PC)
        MOVE.L    4(SP),-(SP)
        JSR       HUNLOCK_POP_RTS(PC)
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; PutPicVerb                                                                                $00AF5A
;
; Records the pen or the pattern this verb needs, when it differs from
; the state. Frame records pnSize, pnMode and pnPat. Paint records pnMode
; and pnPat. Erase records bkPat. Invert records nothing. Fill records
; fillPat. A put can move the state, so the record is locked again after
; pnSize and after pnMode.
;
; In:    ppvVerb(A6)  0 frame, 1 paint, 2 erase, 3 invert, 4 fill
; Out:   the verb is removed
; Uses:  D0, A0, A1. D5-D7, A3 and A4 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Pictures
; Apple: QuickDraw 1984: Pictures.a
;---------------------------------------------------------------------------------------------------
PutPicVerb:
        LINK.W    A6,#0
        MOVEM.L   D5-D7/A3-A4,-(SP)
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A3
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.B    ppvVerb(A6),D7
        CMPI.B    #1,D7                         ; 0 frame, 1 paint, 2 erase, 3 invert, 4 fill
        BLT.S     FRAME1                        ; frame also records the pen
        BEQ.W     PAINT1                        ; paint shares the pen mode and the pen pattern
        CMPI.B    #3,D7
        BEQ.W     PAINT1_EXIT                   ; invert records no pattern
        BLT.S     ERASE1                        ; erase records bkPat and nothing of the pen
        MOVE.L    fillPat(A3),D5
        MOVE.L    fillPat+4(A3),D6
        CMP.L     $3C(A4),D5                    ; fillPat in the state
        BNE.S     PUTPICVERB_NO
        CMP.L     $40(A4),D6
        BEQ.W     PAINT1_EXIT
PUTPICVERB_NO:
        MOVE.L    D5,$3C(A4)
        MOVE.L    D6,$40(A4)
        MOVE.B    #$0A,-(SP)
        JSR       PutPicByte(PC)
        PEA       fillPat(A3)
        JSR       PutPicPat(PC)
        BRA.W     PAINT1_EXIT
ERASE1:
        MOVE.L    bkPat(A3),D5
        MOVE.L    bkPat+4(A3),D6
        CMP.L     $A(A4),D5                     ; bkPat in the state
        BNE.S     NEWBK
        CMP.L     $E(A4),D6
        BEQ.W     PAINT1_EXIT
NEWBK:
        MOVE.L    D5,$A(A4)
        MOVE.L    D6,$E(A4)
        MOVE.B    #2,-(SP)
        JSR       PutPicByte(PC)
        PEA       bkPat(A3)
        JSR       PutPicPat(PC)
        BRA.S     PAINT1_EXIT
FRAME1:
        MOVE.L    pnSize(A3),D6                 ; a frame whose pnSize changed
        CMP.L     $2E(A4),D6                    ; pnSize in the state
        BEQ.S     PAINT1
        MOVE.B    #7,-(SP)
        JSR       PutPicByte(PC)
        MOVE.L    D6,-(SP)
        JSR       PutPicLong(PC)
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.L    D6,$2E(A4)
PAINT1:
        MOVE.W    pnMode(A3),D6                 ; frame and paint both come here
        CMP.W     $32(A4),D6                    ; pnMode in the state
        BEQ.S     PAINT1_NO
        MOVE.B    #8,-(SP)
        JSR       PutPicByte(PC)
        MOVE.W    D6,-(SP)
        JSR       PutPicWord(PC)
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.W    D6,$32(A4)
PAINT1_NO:
        MOVE.L    pnPat(A3),D5
        MOVE.L    pnPat+4(A3),D6
        CMP.L     $34(A4),D5                    ; pnPat in the state
        BNE.S     PAINT1_NO_2
        CMP.L     $38(A4),D6
        BEQ.S     PAINT1_EXIT
PAINT1_NO_2:
        MOVE.L    D5,$34(A4)
        MOVE.L    D6,$38(A4)
        MOVE.B    #9,-(SP)
        JSR       PutPicByte(PC)
        PEA       pnPat(A3)
        JSR       PutPicPat(PC)
PAINT1_EXIT:
        MOVEM.L   (SP)+,D5-D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; CheckPic                                                                                  $00B062
;
; Brings the open picture up to the port before a standard routine adds
; its own opcode. N or Z means record nothing: picSave is nil, or pnVis is
; below -1. Otherwise fgColor, bkColor, the origin and the clip are
; written when they differ. The origin opcode is the change, dh then dv,
; and the state's origin becomes the port's portRect. The port is left in
; A3 and the globals in A4. MOVEQ #1 clears N and Z so the caller records.
;
; In:    (A5)  the globals
; Out:   N or Z when nothing is recorded. D0 is 1 when it is
; Uses:  D0, A0, A1. D7 is restored. A3 is the port, A4 the globals
; Doc:   Inside Macintosh Vol I, QuickDraw, Pictures
; Apple: QuickDraw 1984: Pictures.a
;---------------------------------------------------------------------------------------------------
CheckPic:
        MOVEM.L   D7,-(SP)
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A3
        TST.L     picSave(A3)
        BEQ.W     ORIGNOK_EXIT_2                ; Z: no picture. The flags survive the MOVEM below
        CMPI.W    #$FFFF,pnVis(A3)              ; N: pnVis is below -1, so this drawing is not recorded
        BLT.W     ORIGNOK_EXIT_2
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.L    fgColor(A3),D7                ; fgColor, opcode $0E
        CMP.L     $54(A4),D7                    ; fgColor in the state
        BEQ.S     CHECKPIC_NO
        MOVE.B    #$0E,-(SP)
        JSR       PutPicByte(PC)
        MOVE.L    D7,-(SP)
        JSR       PutPicLong(PC)
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.L    D7,$54(A4)
CHECKPIC_NO:
        MOVE.L    bkColor(A3),D7                ; bkColor, opcode $0F
        CMP.L     $58(A4),D7                    ; bkColor in the state
        BEQ.S     CHECKPIC_NO_2
        MOVE.B    #$0F,-(SP)
        JSR       PutPicByte(PC)
        MOVE.L    D7,-(SP)
        JSR       PutPicLong(PC)
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.L    D7,$58(A4)
CHECKPIC_NO_2:
        MOVE.L    portRect(A3),D0
        CMP.L     $50(A4),D0                    ; the origin, portRect of the port at OpenPicture
        BEQ.S     ORIGNOK
        MOVE.W    portRect+left(A3),D7          ; dh first, into the high word
        SUB.W     $52(A4),D7
        ADD.W     D7,$52(A4)
        SWAP      D7
        MOVE.W    portRect(A3),D7               ; dv, the low word. Opcode $0C is that long
        SUB.W     $50(A4),D7
        ADD.W     D7,$50(A4)
        MOVE.B    #$0C,-(SP)
        JSR       PutPicByte(PC)
        MOVE.L    D7,-(SP)
        JSR       PutPicLong(PC)
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
ORIGNOK:
        CLR.B     -(SP)                         ; opcode $01 when the clip differs, then copy it into the state
        MOVE.L    clipRgn(A3),-(SP)
        MOVE.L    6(A4),-(SP)
        JSR       EqualRgn(PC)
        TST.B     (SP)+
        BNE.S     CLIPOK
        MOVE.L    clipRgn(A3),-(SP)
        MOVE.L    6(A4),-(SP)
        MOVE.B    #1,-(SP)
        JSR       PutPicByte(PC)
        MOVE.L    clipRgn(A3),-(SP)
        JSR       PutPicRgn(PC)
        JSR       CopyRgn(PC)
CLIPOK:
        MOVEA.L   (A5),A4
        MOVEQ     #1,D0                         ; N and Z clear: the caller records its own opcode
ORIGNOK_EXIT_2:
        MOVEM.L   (SP)+,D7
        RTS

;---------------------------------------------------------------------------------------------------
; ScalePt                                                                                   $00B136
;
; Scales the vertical word and then the horizontal word. Each word is
; multiplied by the destination side, rounded by half the source side,
; and divided by the source side. Equal sides leave the word alone. A word
; that is not positive becomes 0. A quotient of 0 becomes 1, so a positive
; size does not vanish. A source side of 0 reaches DIVU.
;
; In:    sptPoint(A6)  the point
;        sptFrom(A6)   the source rectangle
;        sptTo(A6)     the destination rectangle
; Out:   the three pointers are removed
; Uses:  D0-D3, A0-A2 are restored, and were used
; Doc:   Inside Macintosh Vol I, QuickDraw, Calculations with Rectangles
; Apple: QuickDraw 1984: Pictures.a
;---------------------------------------------------------------------------------------------------
ScalePt:
        LINK.W    A6,#0
        MOVEM.L   D0-D6/A0-A2,-(SP)
        MOVEA.L   sptPoint(A6),A0
        MOVEA.L   sptFrom(A6),A1
        MOVEA.L   sptTo(A6),A2
        BSR.S     SCALEPT_CONT
        ADDQ.W    #2,A0
        ADDQ.W    #2,A1
        ADDQ.W    #2,A2
        BSR.S     SCALEPT_CONT
        MOVEM.L   (SP)+,D0-D6/A0-A2
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP
        JMP       (A0)
SCALEPT_CONT:
        MOVE.W    4(A1),D3
        SUB.W     (A1),D3
        MOVE.W    4(A2),D2
        SUB.W     (A2),D2
        CMP.W     D2,D3
        BEQ.S     SCDONE
        MOVE.W    D3,D1
        LSR.W     #1,D1
        EXT.L     D1
        MOVE.W    (A0),D0
        BGT.S     POS
        CLR.W     (A0)                          ; this axis is not positive: store 0 and do the other axis
        RTS
POS:
        MULU.W    D2,D0
        ADD.L     D1,D0
        DIVU.W    D3,D0
        BNE.S     MINSIZE_EMPTY                 ; a quotient of 0 becomes 1. DIVU by a zero side is not guarded
        MOVEQ     #1,D0
MINSIZE_EMPTY:
        MOVE.W    D0,(A0)
SCDONE:
        RTS

;---------------------------------------------------------------------------------------------------
; MapPt                                                                                     $00B18E
;
; Maps the point from the source rectangle into the destination. The word
; is taken relative to the source origin, scaled when the sides differ,
; and added to the destination origin. A negative delta is made positive
; for MULU and the sign is restored. A source side of 0 reaches DIVU.
;
; In:    sptPoint(A6), sptFrom(A6), sptTo(A6)  as for ScalePt
; Out:   the three pointers are removed
; Uses:  D0-D5, A0-A2 are restored, and were used
; Doc:   Inside Macintosh Vol I, QuickDraw, Calculations with Rectangles
; Apple: QuickDraw 1984: Pictures.a
;---------------------------------------------------------------------------------------------------
MapPt:
        LINK.W    A6,#0
        MOVEM.L   D0-D6/A0-A2,-(SP)
        MOVEA.L   sptPoint(A6),A0
        MOVEA.L   sptFrom(A6),A1
        MOVEA.L   sptTo(A6),A2
        BSR.S     MAP1
        ADDQ.W    #2,A0
        ADDQ.W    #2,A1
        ADDQ.W    #2,A2
        BSR.S     MAP1
        MOVEM.L   (SP)+,D0-D6/A0-A2
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP
        JMP       (A0)
MAP1:
        MOVE.W    (A1),D2
        MOVE.W    4(A1),D3
        SUB.W     D2,D3
        MOVE.W    (A2),D4
        MOVE.W    4(A2),D5
        SUB.W     D4,D5
        MOVE.W    (A0),D0
        SUB.W     D2,D0
        CMP.W     D3,D5
        BEQ.S     NOTNEG_SKIP                   ; equal sides: slide by the difference of the origins
        MOVE.W    D3,D1
        LSR.W     #1,D1
        EXT.L     D1
        MOVE.W    D0,D2
        BPL.S     NOTNEG
        NEG.W     D0                            ; MULU needs a positive factor. The sign comes back after
NOTNEG:
        MULU.W    D5,D0
        ADD.L     D1,D0
        DIVU.W    D3,D0
        TST.W     D2
        BPL.S     NOTNEG_SKIP
        NEG.W     D0
NOTNEG_SKIP:
        ADD.W     D4,D0
        MOVE.W    D0,(A0)
        RTS

;---------------------------------------------------------------------------------------------------
; MapRect                                                                                   $00B1F0
;
; Maps the top left, then the bottom right, with MapPt. Each push reads
; $C(SP). The pushes walk the rectangle, the source and the destination
; because every push changes what that slot sees. MapPt removes the three
; pointers. The second call is a tail call, after the rectangle pointer
; has moved on four bytes.
;
; In:    the rectangle, the source, the destination, as for MapPt
; Out:   the three pointers are removed
; Uses:  what MapPt uses
; Doc:   Inside Macintosh Vol I, QuickDraw, Calculations with Rectangles
; Apple: QuickDraw 1984: Pictures.a
;---------------------------------------------------------------------------------------------------
MapRect:
        MOVE.L    $C(SP),-(SP)                  ; $C(SP) is the rectangle, then the source, then the destination
        MOVE.L    $C(SP),-(SP)
        MOVE.L    $C(SP),-(SP)
        JSR       MapPt(PC)
        ADDQ.L    #4,$C(SP)                     ; the same three pointers. The rectangle now points at bottomRight
        JMP       MapPt(PC)
