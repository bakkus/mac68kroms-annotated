; 01804C-QDPictures.s
; QuickDraw: pictures, table of the cursor routines (Pictures.a)
; $01804C-$018DCC
;
; A picture is a list of QuickDraw operations in one relocatable block. OpenPicture starts the
; record. The standard routines, such as StdRect, then add each operation to the picture. CopyMask
; and ScrollRect do not, because they do not use the standard routines. ClosePicture ends the
; record. DrawPicture does the operations again, in a rectangle that the caller gives. The Window
; Manager and the Dialog Manager call it too. The routines that scale and map points and rectangles
; are also here.
;
; THE FORMAT.
;
;     bytes 0-1   picSize, only the low word of the size.
;     bytes 2-9   picFrame, the rectangle around the picture.
;     bytes 10-   the operations, each with an opcode of 1 byte. The first one is $11, the version
;
;     $01-$11     set a value: clip, patterns, pen, text, colors, origin.
;     $20-$23     a line.
;     $28-$2B     text.
;     $30-$8F     a shape. The high digit: 3 = rectangle, 4 = round rectangle, 5 = oval, 6 = arc,
;                 7 = polygon, 8 = region. The low 3 bits are the verb. If bit 3 is set, the
;                 types 3 to 6 use the last rectangle again.
;     $90-$99     a bitmap: bit 0 = with a mask region, bit 3 = with packed rows.
;     $A0, $A1    a comment, without and with data.
;     $FF         the end
;
; HOW THE ROM RECORDS. The port has the handle of a record in picSave. It keeps the state that the
; picture knows: pen, patterns, text, colors, origin and clip. A standard routine, such as StdRect,
; first calls CheckPic. If a picture is open, CheckPic adds an opcode for each color, origin or clip
; that changed. PutPicVerb does the same for the pen and the patterns that the verb uses. Then the
; standard routine adds its opcode and data. OpenPicture hides the pen, thus the operations do not
; go to the screen. If the program hides the pen one more time, only comments go into the picture.
;
; HOW THE ROM DRAWS A PICTURE. DrawPicture saves the port and gives it the start values that
; OpenPicture used. Its clip region is empty at the start, thus nothing shows before opcode $01.
; PicItem then does one opcode for each call. It maps the coordinates from picFrame to the rectangle
; of the caller, and calls the grafProc or the standard routine. An unknown opcode has no effect,
; but PicItem takes its data as the next opcodes. At the end, DrawPicture puts the port back.
;
; THE DATA. All opcodes and their data go through PutPicData and GetPicData. They call putPicProc
; and getPicProc of the port, if it has grafProcs. Thus a program can keep a picture in a file. If
; the block is full, StdPutPic makes it larger, with 256 bytes more than necessary. If there is no
; memory, the picture becomes empty.
;
; WHERE TO START. Read OpenPicture and StdRect (0145EE-QDRects.s) for the record. Then read
; DrawPicture, and PicItem with only one opcode, PicOpRect.
;
; STRANGE. PicItem has hidden code that no branch goes to. It shows the text STOLEN FROM APPLE
; COMPUTER, as evidence against a copied ROM. The last bytes, InitCrTable, are not for pictures.
; They are the offsets of the cursor routines in 018DCC-Cursor.s.
;
; FAULTS. OpenPicture, DrawPicture, PicItem, StdGetPic, SCALE1, MAP1 and MapRatio have faults.

;---------------------------------------------------------------------------------------------------
; StdComment                                                                                $01804C
;
; The standard routine for picture comments. It records the comment in the open picture. A comment
; has no effect on the screen: it is data for a program that reads the picture. Without an open
; picture, the routine does nothing.
;
; PROCEDURE StdComment(kind, dataSize: INTEGER; dataHandle: Handle)
;
; In:    $A(SP).W  kind, the type of the comment
;        8(SP).W   dataSize, the number of bytes. 0 or less: a comment without data
;        4(SP).L   dataHandle, the data
;        (A5).L    address of the QuickDraw globals
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:171-221
;---------------------------------------------------------------------------------------------------
StdComment:
        LINK.W    A6,#0
        MOVEM.L   D6-D7,-(SP)
        MOVEA.L   (A5),A0                       ; the QuickDraw globals
        MOVEA.L   (A0),A0                       ; thePort
        TST.L     picSave(A0)
        BEQ.S     StdComment.exit               ; no open picture
        MOVE.W    scKind(A6),D6
        MOVE.W    scDataSize(A6),D7
        BGT.S     StdComment.long               ; the comment has data
        ; The short form: the opcode $A0 and the kind.
        MOVEQ     #-$60,D0                      ; $A0
        JSR       DPutPicByte(PC)
        MOVE.W    D6,-(SP)
        JSR       PutPicWord(PC)
        BRA.S     StdComment.exit
        ; The long form: the opcode $A1, the kind, the size and the data.
StdComment.long:
        MOVEQ     #-$5F,D0                      ; $A1
        JSR       DPutPicByte(PC)
        MOVE.W    D6,-(SP)
        JSR       PutPicWord(PC)
        MOVE.W    D7,-(SP)
        JSR       PutPicWord(PC)
        MOVEA.L   scDataHandle(A6),A0
        _HLock                                  ; PutPicData can move memory
        MOVEA.L   scDataHandle(A6),A0
        MOVE.L    (A0),-(SP)                    ; address of the data
        MOVE.W    D7,-(SP)
        JSR       PutPicData(PC)
        MOVEA.L   scDataHandle(A6),A0
        _HUnlock
StdComment.exit:
        MOVEM.L   (SP)+,D6-D7
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; StdGetPic                                                                                 $0180AC
;
; The standard routine that reads data from a picture. It copies the next bytes of the picture that
; DrawPicture plays, and moves the read position. It does not compare the position with the end of
; the picture.
;
; There is a fault here. The position moves by the count with its sign, but the loop copies the count
; without a sign. PicItem reads a bitmap that is not packed in one call. For a bitmap of 32768 to
; 65535 bytes, the position goes back by 65536 less the count. DrawPicture then reads its next
; operations from memory before the picture.
;
; PROCEDURE StdGetPic(dataPtr: Ptr; byteCount: INTEGER)
;
; In:    6(SP).L  dataPtr, where the bytes go
;        4(SP).W  byteCount
;        (A5).L   address of the QuickDraw globals. playPic is the picture, playIndex is the read
;        position
; Out:   playIndex  the new read position
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw 1984, Pictures.a:70-89
;---------------------------------------------------------------------------------------------------
StdGetPic:
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,D1                      ; byteCount
        MOVEA.L   (SP)+,A1                      ; dataPtr
        MOVE.L    A0,-(SP)                      ; only the return address stays
        MOVEA.L   (A5),A0                       ; the QuickDraw globals
        MOVE.L    playIndex(A0),D0              ; the position before this read
        EXT.L     D1
        ADD.L     D1,playIndex(A0)
        MOVEA.L   playPic(A0),A0
        MOVEA.L   (A0),A0
        ADDA.L    D0,A0                         ; the first byte to copy
        BRA.S     StdGetPic.next
StdGetPic.copy:
        MOVE.B    (A0)+,(A1)+
StdGetPic.next:
        DBF       D1,StdGetPic.copy
        RTS

;---------------------------------------------------------------------------------------------------
; StdPutPic                                                                                 $0180D2
;
; The standard routine that adds data to the open picture. It makes the block of the picture larger
; when it is full, with 256 bytes to spare. If there is not sufficient memory, it makes an empty
; picture of 10 bytes. Then picIndex is 0, and StdPutPic ignores all data after that.
;
; PROCEDURE StdPutPic(dataPtr: Ptr; byteCount: INTEGER)
;
; In:    6(SP).L  dataPtr, the bytes
;        4(SP).W  byteCount
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Pictures.m.a:248-315
;---------------------------------------------------------------------------------------------------
StdPutPic:
        LINK.W    A6,#0
        MOVEM.L   D7/A3-A4,-(SP)
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A4                       ; thePort
        TST.L     picSave(A4)
        BEQ.S     StdPutPic.exit                ; no open picture
        MOVEA.L   picSave(A4),A4
        MOVEA.L   (A4),A1                       ; A1 = the record of the open picture
        MOVE.L    picIndex(A1),D7               ; D7 = the size before this data
        BEQ.S     StdPutPic.exit                ; the memory was full before: the picture is dead
        MOVEA.L   (A1),A3                       ; A3 = the picture (thePic)
        MOVE.W    sppByteCount(A6),D0
        EXT.L     D0
        ADD.L     D7,D0                         ; D0 = the new size
        MOVE.L    D0,picIndex(A1)
        MOVEA.L   (A3),A0
        MOVE.W    D0,(A0)                       ; picSize gets only the low word of the size
        CMP.L     picMax(A1),D0
        BLE.S     StdPutPic.copy                ; the block is sufficiently large
        ; Make the block larger. SetHandleSize gives its result in the Z flag, and the MOVEA does
        ; not change the flags.
        ADDI.L    #$100,D0
        MOVE.L    D0,picMax(A1)
        MOVEA.L   A3,A0
        _SetHandleSize
        MOVEA.L   (A4),A1                       ; the picSave record can have a new address
        BEQ.S     StdPutPic.copy                ; no error
        ; Not sufficient memory. The picture becomes 10 bytes: a picSize of -1 and an empty
        ; picFrame.
        CLR.L     picIndex(A1)                  ; the mark of a dead picture
        MOVEQ     #picData,D0
        MOVEA.L   A3,A0
        _SetHandleSize
        MOVEA.L   (A3),A0
        MOVE.W    #-1,(A0)+                     ; picSize
        CLR.L     (A0)+                         ; picFrame
        CLR.L     (A0)+
        BRA.S     StdPutPic.exit
StdPutPic.copy:
        MOVEA.L   (A1),A1
        MOVEA.L   (A1),A1
        ADDA.L    D7,A1                         ; the end of the data
        MOVEA.L   sppDataPtr(A6),A0
        MOVE.W    sppByteCount(A6),D0
        BRA.S     StdPutPic.next
StdPutPic.copyByte:
        MOVE.B    (A0)+,(A1)+
StdPutPic.next:
        DBF       D0,StdPutPic.copyByte
StdPutPic.exit:
        MOVEM.L   (SP)+,D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP                         ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PicComment                                                                                $018152
;
; Puts a comment into the open picture. It jumps to the routine for comments of the port, or to
; StdComment if the port has no routines of its own.
;
; PROCEDURE PicComment(kind, dataSize: INTEGER; dataHandle: Handle)
;
; In:    $A(SP).W  kind, the type of the comment
;        8(SP).W   dataSize, the number of bytes
;        4(SP).L   dataHandle, the data
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:319-331
;---------------------------------------------------------------------------------------------------
PicComment:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        MOVE.L    grafProcs(A0),D0
        ; From the trap table, thus a patch of the trap has an effect. MOVEA keeps the flags.
        MOVEA.L   JStdComment,A0
        BEQ.S     PicComment.call               ; grafProcs is nil
        MOVEA.L   D0,A0
        MOVEA.L   commentProc(A0),A0
PicComment.call:
        JMP       (A0)                          ; the routine returns to our caller

;---------------------------------------------------------------------------------------------------
; OpenPicture                                                                               $018168
;
; Starts the record of a picture. From now on the standard drawing routines add each operation to
; it. The function hides the pen, thus the operations do not go to the screen.
;
; A picture has a size word, the frame and then the opcodes. The picSave record in the port keeps
; the last state in the picture: pen, patterns, text, colors, origin and clip. PutPicVerb and
; CheckPic compare the port with it, and record only the differences.
;
; There is a fault if the heap does not have 500 bytes. The function gives nil, but the pen stays
; hidden. ClosePicture does not repair this, because picSave is nil.
;
; FUNCTION OpenPicture(picFrame: Rect): PicHandle
;
; In:    4(SP).L  address of picFrame
;        (A5).L   address of the QuickDraw globals
; Out:   8(SP).L  the picture. nil if a picture is open already, or if the memory is full
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984, Pictures.a:181-287. The ROM does not have the lines 210-220, which change a
;        wide-open clip.
;---------------------------------------------------------------------------------------------------
OpenPicture:
        LINK.W    A6,#0
        MOVEM.L   A3-A4,-(SP)
        CLR.L     opResult(A6)                  ; nil
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A3                       ; A3 = thePort
        TST.L     picSave(A3)
        BNE.W     OpenPicture.exit              ; a picture is open already
        JSR       HidePen(PC)
        ; Make sure that the heap has 500 bytes. The routine does not test the result of the
        ; NewHandle calls below.
        MOVE.L    #500,D0
        _NewHandle
        BNE.W     OpenPicture.exit              ; no memory
        _DisposHandle                           ; it was only a test
        MOVEQ     #picSaveRec,D0
        _NewHandle
        MOVEA.L   A0,A4                         ; A4 = the picSave record
        MOVE.L    A4,picSave(A3)
        CLR.L     -(SP)                         ; the result stays on the stack until $0181CE
        JSR       NewRgn(PC)
        MOVE.L    #256,D0                       ; first size of the picture
        _NewHandle
        MOVEA.L   A0,A1
        MOVE.L    A1,opResult(A6)
        ; The head of the picture: picSize and picFrame.
        MOVEA.L   (A4),A4
        MOVE.L    A1,(A4)+                      ; thePic
        MOVEA.L   (A1),A1
        MOVE.W    #picData,(A1)+                ; picSize = only the head
        MOVEA.L   opPicFrame(A6),A0
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        ; Fill the picSave record with the state that DrawPicture sets at its start.
        MOVE.L    #256,(A4)+                    ; picMax
        MOVE.L    #picData,(A4)+                ; picIndex: the opcodes come after the head
        MOVE.L    (SP)+,(A4)+                   ; picClipRgn, an empty region
        CLR.L     (A4)+                         ; picBkPat: white
        CLR.L     (A4)+
        CLR.L     (A4)+                         ; picTxFont and picTxFace
        MOVE.W    #srcOr,(A4)+                  ; picTxMode
        CLR.W     (A4)+                         ; picTxSize
        CLR.L     (A4)+                         ; picSpExtra
        MOVE.L    #$10001,D0                    ; the point (1, 1)
        MOVE.L    D0,(A4)+                      ; picTxNumer
        MOVE.L    D0,(A4)+                      ; picTxDenom
        CLR.L     (A4)+                         ; picTxLoc
        CLR.L     (A4)+                         ; picPnLoc
        MOVE.L    D0,(A4)+                      ; picPnSize
        MOVE.W    #patCopy,(A4)+                ; picPnMode
        MOVEQ     #-1,D0
        MOVE.L    D0,(A4)+                      ; picPnPat: black
        MOVE.L    D0,(A4)+
        MOVE.L    D0,(A4)+                      ; picFillPat: black
        MOVE.L    D0,(A4)+
        CLR.L     (A4)+                         ; picTheRect: empty
        CLR.L     (A4)+
        CLR.L     (A4)+                         ; picOvSize
        MOVE.L    portRect(A3),(A4)+            ; picOrigin
        MOVE.L    #blackColor,(A4)+             ; picFgColor
        MOVE.L    #whiteColor,(A4)+             ; picBkColor
        MOVE.W    #$1101,-(SP)                  ; opcode $11, version 1
        JSR       PutPicWord(PC)
OpenPicture.exit:
        MOVEM.L   (SP)+,A3-A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; ClosePicture                                                                              $018224
;
; Ends the record of a picture. It adds the end opcode, releases the memory that is not used, and
; shows the pen again. Without an open picture, it does nothing.
;
; PROCEDURE ClosePicture
;
; In:    (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:439-466
;---------------------------------------------------------------------------------------------------
ClosePicture:
        MOVEM.L   D6-D7/A3,-(SP)
        MOVEA.L   (A5),A3
        MOVEA.L   (A3),A3                       ; thePort
        MOVE.L    picSave(A3),D7
        BEQ.S     ClosePicture.exit             ; no open picture
        ST        -(SP)                         ; $FF = end of the picture
        JSR       PutPicByte(PC)
        MOVEA.L   D7,A0
        MOVEA.L   (A0),A0                       ; the picSave record
        MOVE.L    picClipRgn(A0),D6
        MOVE.L    picIndex(A0),D0
        BEQ.S     ClosePicture.dispose          ; the memory was full: the picture has 10 bytes already
        MOVEA.L   (A0),A0                       ; thePic
        _SetHandleSize                          ; D0 = the true size
ClosePicture.dispose:
        MOVEA.L   D6,A0
        _DisposHandle
        MOVEA.L   D7,A0                         ; the picSave record
        _DisposHandle
        CLR.L     picSave(A3)
        JSR       ShowPen(PC)                   ; OpenPicture hid the pen
ClosePicture.exit:
        MOVEM.L   (SP)+,D6-D7/A3
        RTS

;---------------------------------------------------------------------------------------------------
; KillPicture                                                                               $018260
;
; Releases the memory of a picture.
;
; PROCEDURE KillPicture(myPicture: PicHandle)
;
; In:    4(SP).L  the picture
; Out:   none
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Pictures.m.a:470-478
;---------------------------------------------------------------------------------------------------
KillPicture:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0                      ; the picture
        _DisposHandle
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; DrawPicture                                                                               $018268
;
; Draws a picture into the current port, and scales it from its frame to a rectangle. PicItem plays
; one opcode at a time. During this, the port has the fields that a picture expects at its start. At
; the end, the routine restores all the fields of the port. If the picture is nil or one of the
; rectangles is empty, the routine does nothing.
;
; There are 3 faults. The routine does not look for a purged picture, and then reads the picture at
; address 0. The Memory Manager can also purge the picture during the drawing, because PicItem gets
; memory for bitmaps and regions. The second fault: a grafProc must not call DrawPicture. The
; position in the picture is in the QuickDraw globals, and the end of the inner DrawPicture clears
; it. A system patch corrects these 2 faults (QuickDrawPatches.a:86-157). The third fault: the first
; pen size (1,1) has no scale, but each pen size in the picture gets one. Thus 2 lines with the same
; pen can have a different thickness (DrawPicturePlusSE.a:363-366).
;
; PROCEDURE DrawPicture(myPicture: PicHandle; dstRect: Rect)
;
; In:    8(SP).L  the picture
;        4(SP).L  address of dstRect
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984, Pictures.a:334-522
;---------------------------------------------------------------------------------------------------
DrawPicture:
        LINK.W    A6,#-dpSavePort
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVEA.L   (A5),A4                       ; A4 = the QuickDraw globals
        MOVEA.L   (A4),A3                       ; A3 = thePort
        TST.L     dpMyPicture(A6)
        BEQ.W     DrawPicture.exit              ; nil
        ; The numerators of the scale: the size of the destination. They are for text. The other
        ; routines use the two rectangles.
        MOVEA.L   dpDstRect(A6),A0
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        BLE.W     DrawPicture.exit              ; no width
        MOVE.W    D0,-dpPlayState+playNumer+h(A6)
        MOVE.W    bottom(A0),D0
        SUB.W     (A0),D0
        BLE.W     DrawPicture.exit              ; no height
        MOVE.W    D0,-dpPlayState+playNumer(A6)
        LEA       -dpPlayState+playToRect(A6),A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        ; The denominators: the size of the picture's frame.
        MOVEA.L   dpMyPicture(A6),A0
        MOVEA.L   (A0),A0
        LEA       picFrame(A0),A0
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        BLE.W     DrawPicture.exit              ; no width
        MOVE.W    D0,-dpPlayState+playDenom+h(A6)
        MOVE.W    bottom(A0),D0
        SUB.W     (A0),D0
        BLE.W     DrawPicture.exit              ; no height
        MOVE.W    D0,-dpPlayState+playDenom(A6)
        LEA       -dpPlayState+playFromRect(A6),A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        ; Keep a copy of the full port.
        MOVEA.L   A3,A0
        LEA       -dpSavePort(A6),A1
        MOVEQ     #portRec/2-1,D0               ; words
DrawPicture.savePort:
        MOVE.W    (A0)+,(A1)+
        DBF       D0,DrawPicture.savePort
        ; Tell StdGetPic which picture to read, and where the opcodes start.
        CLR.L     patAlign(A4)
        MOVE.L    dpMyPicture(A6),playPic(A4)
        MOVE.L    #picData,playIndex(A4)
        LEA       -dpPlayState(A6),A0
        CLR.L     (A0)+                         ; playTheRect
        CLR.L     (A0)+
        CLR.L     (A0)+                         ; playPenLoc
        CLR.L     (A0)+                         ; playTextLoc
        CLR.L     (A0)+                         ; playOvalSize
        ; The clip of the caller stays in playUserClip. The port gets a temporary region. PicItem
        ; puts the intersection of the picture's clip and the caller's clip there. The new region is
        ; empty, thus a picture without a clip opcode does not show on the screen. CheckPic writes this
        ; opcode when a program records a picture.
        MOVE.L    clipRgn(A3),-dpPlayState+playUserClip(A6)
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        MOVE.L    (SP)+,-dpPlayState+playTheClip(A6)
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        MOVE.L    (SP)+,clipRgn(A3)
        ; Set the fields of the port to their start values. The same values are in the picSave
        ; record of OpenPicture.
        LEA       bkPat(A3),A0
        CLR.L     (A0)+                         ; bkPat: white
        CLR.L     (A0)+
        MOVEQ     #-1,D0
        MOVE.L    D0,(A0)+                      ; fillPat: black
        MOVE.L    D0,(A0)+
        CLR.L     (A0)+                         ; pnLoc
        MOVE.L    #$10001,D1
        MOVE.L    D1,(A0)+                      ; pnSize = (1, 1), without the scale: a fault
        MOVE.W    #patCopy,(A0)+                ; pnMode
        MOVE.L    D0,(A0)+                      ; pnPat: black
        MOVE.L    D0,(A0)+
        ADDQ.W    #2,A0                         ; pnVis does not change
        CLR.L     (A0)+                         ; txFont and txFace
        MOVE.W    #srcOr,(A0)+                  ; txMode
        CLR.W     (A0)+                         ; txSize
        CLR.L     (A0)+                         ; spExtra
        MOVE.L    #blackColor,(A0)+             ; fgColor
        MOVE.L    #whiteColor,(A0)+             ; bkColor
DrawPicture.nextItem:
        CLR.B     -(SP)                         ; room for the result
        PEA       -dpPlayState(A6)
        JSR       PicItem(PC)
        MOVE.B    (SP)+,D0
        BNE.S     DrawPicture.nextItem          ; TRUE: there are more opcodes
        ; Release the regions and restore the port.
        MOVEA.L   -dpPlayState+playTheClip(A6),A0
        _DisposHandle
        MOVEA.L   clipRgn(A3),A0                ; the temporary clip
        _DisposHandle
        LEA       -dpSavePort(A6),A0
        MOVEQ     #portRec/2-1,D0
DrawPicture.restorePort:
        MOVE.W    (A0)+,(A3)+
        DBF       D0,DrawPicture.restorePort
        CLR.L     patAlign(A4)
        CLR.L     playPic(A4)
        CLR.L     playIndex(A4)
DrawPicture.exit:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PicItem                                                                                   $018394
;
; Plays one opcode of a picture. Opcodes below $20 change the port or the play state. The other
; opcodes draw: the high digit gives the object, and the low 3 bits give the verb. The routine maps
; the data from the picture's frame to the destination. Then it calls the drawing routine of the
; port, or the standard routine from the trap table.
;
; If there is not sufficient memory, the routine gives FALSE, the same as at the end of the picture.
; Thus the remaining part of the picture is missing, and the caller gets no error.
;
; An opcode that is not known has no operation. But the routine does not skip the data of that
; opcode, and takes the data as the next opcodes.
;
; The mask region of a bitmap (opcodes $91 and $99) is not mapped. It stays in the coordinates of
; the picture, but the bitmap gets the new position and size. Apple's later source maps the region
; (Pictures.m.a:1622-1625).
;
; FUNCTION PicItem(VAR playState: PicPlayRec): BOOLEAN
;
; In:    4(SP).L  address of the play state
;        (A5).L   address of the QuickDraw globals
; Out:   8(SP).B  FALSE at the end of the picture, or if the memory is full
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984, Pictures.a:527-1300
;---------------------------------------------------------------------------------------------------
PicItem:
        LINK.W    A6,#-piSaveSP
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVE.L    SP,-piSaveSP(A6)              ; for PicAbort
        MOVEA.L   (A5),A4                       ; A4 = the QuickDraw globals
        MOVEA.L   (A4),A3                       ; A3 = thePort
        BSR.W     GetUByte
        MOVE.W    D0,D7                         ; D7 = the opcode
        CMPI.B    #$FF,D7
        BNE.S     PicItem.notEnd                ; not the end of the picture
        CLR.B     piResult(A6)                  ; FALSE
        BRA.W     PicDone
PicItem.notEnd:
        MOVE.B    #1,piResult(A6)               ; TRUE
        CMPI.W    #$20,D7
        BCS.S     PicItem.paramOp               ; opcodes that only set values
        ; An opcode that draws. D7 = the verb, D0 = the high digit * 2, for the table.
        MOVE.B    D7,D0
        ANDI.W    #$F0,D0
        BTST      #3,D7
        SNE       -piSameFlag(A6)               ; bit 3: use the same rectangle, or packed bits, or text
        ANDI.W    #7,D7                         ; the verb
        LSR.W     #3,D0
        MOVE.W    PicDrawOps(PC,D0.W),D0
PicDrawJump:
        JMP       PicDrawOps(PC,D0.W)
PicDrawOps:
        DC.W    PicDone-PicDrawOps              ; $0x: not possible here
        DC.W    PicDone-PicDrawOps              ; $1x: not possible here
        DC.W    PicOpLineText-PicDrawOps        ; $2x: lines, and text if bit 3 is set
        DC.W    PicOpRect-PicDrawOps            ; $3x
        DC.W    PicOpRRect-PicDrawOps           ; $4x
        DC.W    PicOpOval-PicDrawOps            ; $5x
        DC.W    PicOpArc-PicDrawOps             ; $6x
        DC.W    PicOpPoly-PicDrawOps            ; $7x
        DC.W    PicOpRgn-PicDrawOps             ; $8x
        DC.W    PicOpBits-PicDrawOps            ; $9x: bitmaps
        DC.W    PicOpComment-PicDrawOps         ; $Ax
        DC.W    PicDone-PicDrawOps              ; $Bx: no operation
        DC.W    PicDone-PicDrawOps              ; $Cx
        DC.W    PicDone-PicDrawOps              ; $Dx
        DC.W    PicDone-PicDrawOps              ; $Ex
        DC.W    PicDone-PicDrawOps              ; $Fx
        DC.W    PicDone-PicDrawOps              ; not used: a 17th entry
PicItem.paramOp:
        ANDI.W    #$1F,D7
        ADD.W     D7,D7                         ; index in a table of words
        MOVE.W    PicParamOps(PC,D7.W),D0
PicParamJump:
        JMP       PicParamOps(PC,D0.W)
PicParamOps:
        DC.W    PicDone-PicParamOps             ; $00: no operation
        DC.W    PicOpClip-PicParamOps           ; $01: clip region
        DC.W    PicOpBkPat-PicParamOps          ; $02: background pattern
        DC.W    PicOpTxFont-PicParamOps         ; $03: font
        DC.W    PicOpTxFace-PicParamOps         ; $04: text style
        DC.W    PicOpTxMode-PicParamOps         ; $05: text mode
        DC.W    PicOpSpExtra-PicParamOps        ; $06: more width for each space
        DC.W    PicOpPnSize-PicParamOps         ; $07: pen size
        DC.W    PicOpPnMode-PicParamOps         ; $08: pen mode
        DC.W    PicOpPnPat-PicParamOps          ; $09: pen pattern
        DC.W    PicOpFillPat-PicParamOps        ; $0A: fill pattern
        DC.W    PicOpOvSize-PicParamOps         ; $0B: size of the round corners
        DC.W    PicOpOrigin-PicParamOps         ; $0C: change of the origin
        DC.W    PicOpTxSize-PicParamOps         ; $0D: text size
        DC.W    PicOpFgColor-PicParamOps        ; $0E: foreground color
        DC.W    PicOpBkColor-PicParamOps        ; $0F: background color
        DC.W    PicOpTxRatio-PicParamOps        ; $10: scale of the text
        DC.W    PicOpVersion-PicParamOps        ; $11: version of the picture
        DC.W    PicDone-PicParamOps             ; $12 to $1F: no operation
        DC.W    PicDone-PicParamOps
        DC.W    PicDone-PicParamOps
        DC.W    PicDone-PicParamOps
        DC.W    PicDone-PicParamOps
        DC.W    PicDone-PicParamOps
        DC.W    PicDone-PicParamOps
        DC.W    PicDone-PicParamOps
        DC.W    PicDone-PicParamOps
        DC.W    PicDone-PicParamOps
        DC.W    PicDone-PicParamOps
        DC.W    PicDone-PicParamOps
        DC.W    PicDone-PicParamOps
        DC.W    PicDone-PicParamOps
PicOpClip:
        ; Opcode $01, clip region. playTheClip keeps it in the coordinates of the picture, because a
        ; change of the origin must map it again.
        BSR.W     PicReadRgn                    ; a region into piHandle1
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    -piHandle1(A6),-(SP)
        MOVE.L    playTheClip(A2),-(SP)
        ; The clip of the port = the mapped clip of the picture and the clip of the caller. The two
        ; arguments of CopyRgn are on the stack: source, destination.
PicItem.setClip:
        JSR       CopyRgn(PC)
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    -piHandle1(A6),-(SP)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       MapRgn(PC)
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    -piHandle1(A6),-(SP)
        MOVE.L    playUserClip(A2),-(SP)
        MOVE.L    clipRgn(A3),-(SP)
        JSR       SectRgn(PC)
        BRA.W     PicKill1
        ; Read 8, 4 or 2 bytes into the field of the port at A3.
PicItem.get8:
        MOVEQ     #8,D6
        BRA.W     PicItem.getField
PicItem.get4:
        MOVEQ     #4,D6
        BRA.W     PicItem.getField
PicItem.get2:
        MOVEQ     #2,D6
        BRA.W     PicItem.getField
PicOpFgColor:
        ; The opcodes that only change one field of the port. A3 becomes the address of the field.
        LEA       fgColor(A3),A3
        BRA.S     PicItem.get4
PicOpBkColor:
        LEA       bkColor(A3),A3
        BRA.S     PicItem.get4
PicOpBkPat:
        LEA       bkPat(A3),A3
        BRA.S     PicItem.get8
PicOpTxFont:
        LEA       txFont(A3),A3
        BRA.S     PicItem.get2
PicOpTxFace:
        LEA       txFace(A3),A3
        MOVEQ     #1,D6                         ; one byte
        BRA.W     PicItem.getField
PicOpTxMode:
        LEA       txMode(A3),A3
        BRA.S     PicItem.get2
PicOpTxSize:
        LEA       txSize(A3),A3                 ; the size is not scaled here: StdText gets the scale
        BRA.S     PicItem.get2
PicOpSpExtra:
        LEA       spExtra(A3),A3
        BRA.S     PicItem.get4
PicOpPnSize:
        ; Opcode $07, pen size: scaled. A size of more than 0 stays at least 1.
        JSR       GetLong(PC)
        MOVE.L    D0,pnSize(A3)
        PEA       pnSize(A3)
        MOVEA.L   piPlayState(A6),A2
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       ScalePt(PC)
        BRA.W     PicDone
PicOpTxRatio:
        ; Opcode $10, scale of the text. The picture gives a fraction, for example 1/1. MapRatio
        ; changes it to one with the size of the frame as the denominator. Then the result of
        ; ScalePt has sufficient precision.
        MOVEA.L   piPlayState(A6),A3
        JSR       GetLong(PC)
        MOVE.L    D0,playNumer(A3)
        JSR       GetLong(PC)
        MOVE.L    D0,playDenom(A3)
        PEA       playNumer(A3)
        PEA       playDenom(A3)
        PEA       playFromRect(A3)
        JSR       MapRatio(PC)
        PEA       playNumer(A3)
        PEA       playFromRect(A3)
        PEA       playToRect(A3)
        JSR       ScalePt(PC)
        BRA.W     PicDone
PicOpVersion:
        ; Opcode $11, version. The routine does not examine the number.
        BSR.W     GetUByte
        BRA.W     PicDone
PicOpPnMode:
        LEA       pnMode(A3),A3
        BRA.W     PicItem.get2
PicOpPnPat:
        LEA       pnPat(A3),A3
        BRA.W     PicItem.get8
PicOpFillPat:
        LEA       fillPat(A3),A3
        BRA.W     PicItem.get8
PicOpOvSize:
        ; Opcode $0B, size of the round corners: scaled, for the subsequent round rectangles.
        JSR       GetLong(PC)
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    D0,playOvalSize(A2)
        PEA       playOvalSize(A2)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       ScalePt(PC)
        BRA.W     PicDone
PicOpOrigin:
        ; Opcode $0C, change of the origin: horizontal change in the high word, vertical change in
        ; the low word. This is not the sequence of a Point. The frame moves with the origin, thus
        ; the image stays at the same position. patAlign moves the patterns.
        JSR       GetLong(PC)
        MOVEA.L   piPlayState(A6),A2
        ADD.W     D0,playFromRect(A2)           ; top
        ADD.W     D0,playFromRect+bottom(A2)
        ADD.W     D0,patAlign(A4)               ; vertical
        SWAP      D0                            ; now the horizontal change
        ADD.W     D0,playFromRect+left(A2)
        ADD.W     D0,playFromRect+right(A2)
        ADD.W     D0,patAlign+h(A4)
        ; The clip has a new position too. The stack gets the arguments for the CopyRgn at .setClip.
        ; The result of NewRgn is the destination, and it is also piHandle1.
        MOVE.L    playTheClip(A2),-(SP)
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        MOVE.L    (SP),-piHandle1(A6)
        BRA.W     PicItem.setClip
PicOpLineText:
        TST.B     -piSameFlag(A6)
        BNE.W     PicItem.text                  ; bit 3 of the opcode: text
        ; Lines. $20: start and end point. $21: only the end point, from the old pen location. $22:
        ; start point and a short change. $23: only a short change.
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    playPenLoc(A2),D0
        ROR.W     #1,D7                         ; bit 0: start at the old pen location
        BCS.S     PicItem.haveStart
        BSR.W     GetLong
PicItem.haveStart:
        MOVE.L    D0,pnLoc(A3)
        MOVE.L    D0,-piNewPt(A6)
        MOVEA.L   piPlayState(A6),A2
        PEA       pnLoc(A3)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       MapPt(PC)
        ROR.W     #1,D7                         ; bit 1: the short change
        BCS.S     PicItem.shortLine
        BSR.W     GetLong
        MOVE.L    D0,-piNewPt(A6)               ; the end point
        BRA.S     PicItem.haveEnd
PicItem.shortLine:
        BSR.W     GETSBYTE                      ; 2 bytes with a sign: horizontal, vertical
        ADD.W     D0,-piNewPt+h(A6)
        BSR.W     GETSBYTE
        ADD.W     D0,-piNewPt(A6)
PicItem.haveEnd:
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    -piNewPt(A6),playPenLoc(A2)   ; the next line can start here
        PEA       -piNewPt(A6)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       MapPt(PC)
        MOVE.L    -piNewPt(A6),-(SP)
        MOVEA.L   JStdLine,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.callLine              ; the port has no routines of its own
        MOVEA.L   D0,A0
        MOVEA.L   lineProc(A0),A0
PicItem.callLine:
        BRA.W     PicCallProc
        ; Text. $28: a full location. $29: a horizontal change. $2A: a vertical change. $2B: the two
        ; changes. A change is 1 byte without a sign.
PicItem.text:
        ANDI.W    #3,D7
        BEQ.S     PicItem.newLoc
        ROR.W     #1,D7                         ; bit 0: horizontal
        BCC.S     PicItem.testVert
        BSR.W     GetUByte
        MOVEA.L   piPlayState(A6),A2
        ADD.W     D0,playTextLoc+h(A2)
PicItem.testVert:
        ROR.W     #1,D7                         ; bit 1: vertical
        BCC.S     PicItem.getText
        BSR.W     GetUByte
        MOVEA.L   piPlayState(A6),A2
        ADD.W     D0,playTextLoc(A2)
        BRA.S     PicItem.getText
PicItem.newLoc:
        BSR.W     GetLong
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    D0,playTextLoc(A2)
PicItem.getText:
        BSR.W     GetUByte
        MOVE.W    D0,D6                         ; D6 = the number of characters
        PEA       -piTxData(A6)
        MOVE.W    D6,-(SP)
        JSR       GetPicData(PC)
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    playTextLoc(A2),pnLoc(A3)
        PEA       pnLoc(A3)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       MapPt(PC)
        ; StdText(byteCount, textBuf, numer, denom)
        MOVE.W    D6,-(SP)
        PEA       -piTxData(A6)
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    playNumer(A2),-(SP)
        MOVE.L    playDenom(A2),-(SP)
        MOVEA.L   JStdText,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.callText
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0                       ; textProc
PicItem.callText:
        BRA.W     PicCallProc
PicOpRect:
        ; Opcodes $30 to $37, rectangle.
        MOVE.B    D7,-(SP)                      ; the verb
        BSR.W     PicGetRect                    ; it pushes the address of the mapped rectangle
        MOVEA.L   JStdRect,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.callRect
        MOVEA.L   D0,A0
        MOVEA.L   rectProc(A0),A0
PicItem.callRect:
        BRA.W     PicCallProc
PicOpRRect:
        ; Opcodes $40 to $47, round rectangle.
        MOVE.B    D7,-(SP)                      ; the verb
        BSR.W     PicGetRect
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    playOvalSize(A2),-(SP)
        MOVEA.L   JStdRRect,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.callRRect
        MOVEA.L   D0,A0
        MOVEA.L   rRectProc(A0),A0
PicItem.callRRect:
        BRA.W     PicCallProc
PicOpOval:
        ; Opcodes $50 to $57, oval.
        MOVE.B    D7,-(SP)                      ; the verb
        BSR.W     PicGetRect
        MOVEA.L   JStdOval,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.callOval
        MOVEA.L   D0,A0
        MOVEA.L   ovalProc(A0),A0
PicItem.callOval:
        BRA.W     PicCallProc
PicOpArc:
        ; Opcodes $60 to $67, arc.
        MOVE.B    D7,-(SP)                      ; the verb
        BSR.W     PicGetRect
        BSR.W     GetWord                       ; start angle
        MOVE.W    D0,-(SP)
        BSR.W     GetWord                       ; arc angle
        MOVE.W    D0,-(SP)
        MOVEA.L   JStdArc,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.callArc
        MOVEA.L   D0,A0
        MOVEA.L   arcProc(A0),A0
PicItem.callArc:
        BRA.W     PicCallProc
PicOpPoly:
        ; Opcodes $70 to $77, polygon. Bit 3 (the same polygon) has no effect here: the routine
        ; always reads a polygon.
        BSR.W     PicReadRgn
        MOVE.L    -piHandle1(A6),-(SP)
        MOVEA.L   piPlayState(A6),A2
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       MapPoly(PC)
        MOVE.B    D7,-(SP)                      ; the verb
        MOVE.L    -piHandle1(A6),-(SP)
        MOVEA.L   JStdPoly,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.callPoly
        MOVEA.L   D0,A0
        MOVEA.L   polyProc(A0),A0
PicItem.callPoly:
        BRA.W     PicCallKill
PicOpRgn:
        ; Opcodes $80 to $87, region.
        BSR.W     PicReadRgn
        MOVE.L    -piHandle1(A6),-(SP)
        MOVEA.L   piPlayState(A6),A2
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       MapRgn(PC)
        MOVE.B    D7,-(SP)                      ; the verb
        MOVE.L    -piHandle1(A6),-(SP)
        MOVEA.L   JStdRgn,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.callRgn
        MOVEA.L   D0,A0
        MOVEA.L   rgnProc(A0),A0
PicItem.callRgn:
        BRA.W     PicCallKill
PicOpBits:
        ; Bitmaps. $90: a rectangle. $91: with a mask region. $98 and $99: the same with packed
        ; rows. One read fills rowBytes, bounds, the source rectangle and the destination rectangle,
        ; because they follow each other in the frame.
        PEA       -piSrcBits+rowBytes(A6)
        MOVE.W    #26,-(SP)                     ; 2 + 3 * 8
        JSR       GetPicData(PC)
        MOVEA.L   piPlayState(A6),A2
        PEA       -piDstRect(A6)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       MapRect(PC)
        ; StdBits(srcBits, srcRect, dstRect, mode, maskRgn)
        PEA       -piSrcBits(A6)
        PEA       -piSrcRect(A6)
        PEA       -piDstRect(A6)
        BSR.W     GetWord                       ; the mode
        MOVE.W    D0,-(SP)
        TST.W     D7                            ; the verb: 0 = no mask region
        BNE.S     PicItem.mask
        CLR.L     -(SP)                         ; maskRgn = nil
        BRA.S     PicItem.haveMask
PicItem.mask:
        BSR.W     PicReadRgn                    ; the region is not mapped, refer to the description
        MOVE.L    -piHandle1(A6),-(SP)
        MOVE.L    -piHandle1(A6),-piHandle2(A6) ; piHandle1 becomes the bits
        ; Get a block for the bits: height * rowBytes.
PicItem.haveMask:
        MOVE.W    -piSrcBits+bounds+bottom(A6),D6
        SUB.W     -piSrcBits+bounds(A6),D6      ; D6 = the height
        MOVE.W    D6,D5
        MULU.W    -piSrcBits+rowBytes(A6),D5    ; D5 = the size
        MOVE.L    D5,D0
        _NewHandle
        BEQ.W     PicItem.haveBlock
        MOVEA.L   (SP)+,A0                      ; no memory: release the mask region, or nil
        _DisposHandle
        BRA.W     PicAbort
PicItem.haveBlock:
        _HLock
        MOVE.L    A0,-piHandle1(A6)
        MOVEA.L   -piHandle1(A6),A0
        TST.B     -piSameFlag(A6)
        BEQ.S     PicItem.notPacked             ; not packed
        MOVE.L    (A0),-piDstPtr(A6)
        BRA.S     PicItem.nextRow
PicItem.unpackRow:
        BSR.W     GetUByte                      ; the packed size of the row
        PEA       -piTxData(A6)
        MOVE.L    (SP),-piSrcPtr(A6)            ; a copy of the address, for UnpackBits
        MOVE.W    D0,-(SP)
        JSR       GetPicData(PC)
        PEA       -piSrcPtr(A6)
        PEA       -piDstPtr(A6)                 ; UnpackBits moves it to the next row
        MOVE.W    -piSrcBits+rowBytes(A6),-(SP)
        JSR       UnpackBits(PC)
PicItem.nextRow:
        DBF       D6,PicItem.unpackRow
        BRA.S     PicItem.drawBits
PicItem.notPacked:
        MOVE.L    (A0),-(SP)                    ; all rows in one read
        MOVE.W    D5,-(SP)
        JSR       GetPicData(PC)
PicItem.drawBits:
        MOVEA.L   -piHandle1(A6),A0
        MOVE.L    (A0),-piSrcBits(A6)           ; baseAddr
        MOVEA.L   JStdBits,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.callBits
        MOVEA.L   D0,A0
        MOVEA.L   bitsProc(A0),A0
PicItem.callBits:
        JSR       (A0)
        MOVEA.L   -piHandle1(A6),A0
        _HUnlock
        TST.W     D7                            ; was there a mask region?
        BEQ.W     PicKill1
        BRA.W     KILL2
PicOpComment:
        ; Comments. $A0: only a kind. $A1: a kind, a size and the data.
        BSR.W     GetWord
        MOVE.W    D0,-(SP)                      ; the kind
        TST.B     D7
        BNE.S     PicItem.longComment
        CLR.W     -(SP)                         ; no data: size 0
        CLR.L     -(SP)                         ; and a nil handle
        MOVEA.L   JStdComment,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.callShort
        MOVEA.L   D0,A0
        MOVEA.L   commentProc(A0),A0
PicItem.callShort:
        BRA.W     PicCallProc
PicItem.longComment:
        BSR.W     GetWord
        MOVE.W    D0,-(SP)                      ; the size
        CLR.W     D4                            ; the size word is not a part of the data
        BSR.W     PicReadBlock
        MOVE.L    -piHandle1(A6),-(SP)
        MOVEA.L   JStdComment,A0
        MOVE.L    grafProcs(A3),D0
        BEQ.S     PicItem.callLong
        MOVEA.L   D0,A0
        MOVEA.L   commentProc(A0),A0
PicItem.callLong:
        BRA.W     PicCallKill
        ; Hidden code, as evidence against a company that copies the ROM. A person starts it from a debugger with G
        ; and the address of this line ($4188A4 when the SE runs). No branch, call or address of the ROM goes to this
        ; line. A jump to a calculated address is possible. The code copies an image of 32 by 25 points to the top left corner of the screen, and then loops. The image
        ; has the text STOLEN FROM APPLE COMPUTER and an Apple logo.
        ; Andy Hertzfeld tells why Apple put such a picture into the ROM of the first Macintosh: Steve Jobs wanted to
        ; show it in court on the copied machine. See "Stolen From Apple", August 1983,
        ; https://folklore.org/Stolen_From_Apple.html. The same code and image are in QuickDraw 1984,
        ; Pictures.a:1121-1160.
        MOVEA.L   (A5),A0                       ; the QuickDraw globals
        MOVEA.L   screenBits(A0),A1             ; baseAddr: the address of the screen
        MOVE.W    screenBits+rowBytes(A0),D0
        LEA       PicItem.stolenImage(PC),A0
        MOVEQ     #24,D1                        ; 25 rows
PicItem.stolenRow:
        MOVE.L    (A0)+,(A1)
        ADDA.W    D0,A1
        DBF       D1,PicItem.stolenRow
PicItem.stolenStop:
        BRA.S     PicItem.stolenStop
PicItem.stolenImage:
        DC.L    $00000000                       ; ................................
        DC.L    $7EE9D200                       ; .######.###.#..###.#..#.........
        DC.L    $44A91A00                       ; .#...#..#.#.#..#...##.#.........
        DC.L    $74A99610                       ; .###.#..#.#.#..##..#.##....#....
        DC.L    $14A91230                       ; ...#.#..#.#.#..#...#..#...##....
        DC.L    $74EFD260                       ; .###.#..###.######.#..#..##.....
        DC.L    $00000040                       ; .........................#......
        DC.L    $77744358                       ; .###.###.###.#...#....##.#.##...
        DC.L    $4557C7FC                       ; .#...#.#.#.#.#####...#########..
        DC.L    $77554FFE                       ; .###.###.#.#.#.#.#..###########.
        DC.L    $46544FF8                       ; .#...##..#.#.#...#..#########...
        DC.L    $45744FF0                       ; .#...#.#.###.#...#..########....
        DC.L    $00000FF0                       ; ....................########....
        DC.L    $7774EFF8                       ; .###.###.###.#..###.#########...
        DC.L    $55548FFE                       ; .#.#.#.#.#.#.#..#...###########.
        DC.L    $7774CFFE                       ; .###.###.###.#..##..###########.
        DC.L    $544487BC                       ; .#.#.#...#...#..#....####.####..
        DC.L    $5447E318                       ; .#.#.#...#...######...##...##...
        DC.L    $00000000                       ; ................................
        DC.L    $7745D7FE                       ; .###.###.#...#.###.#.##########.
        DC.L    $456D554A                       ; .#...#.#.##.##.#.#.#.#.#.#..#.#.
        DC.L    $4555D56E                       ; .#...#.#.#.#.#.###.#.#.#.##.###.
        DC.L    $4545154C                       ; .#...#.#.#...#.#...#.#.#.#..##..
        DC.L    $77451D7A                       ; .###.###.#...#.#...###.#.####.#.
        DC.L    $00000000                       ; ................................
        ; Read D6 bytes into the field of the port at A3.
PicItem.getField:
        MOVE.L    A3,-(SP)
        MOVE.W    D6,-(SP)
        JSR       GetPicData(PC)
        BRA.W     PicDone

;---------------------------------------------------------------------------------------------------
; GetUByte                                                                                  $01892E
;
; Reads one byte of the picture as a number from 0 to 255.
;
; In:    (A5).L  address of the QuickDraw globals
; Out:   D0.W    the byte, without a sign
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:117-125
;---------------------------------------------------------------------------------------------------
GetUByte:
        CLR.B     -(SP)                         ; room for the byte. A byte on the stack uses 2 bytes
        MOVE.L    SP,-(SP)                      ; its address
        MOVE.W    #1,-(SP)
        JSR       GetPicData(PC)
        CLR.W     D0                            ; clear the high byte
        MOVE.B    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; GETSBYTE                                                                                  $018940
;
; Reads one byte of the picture as a number from -128 to 127.
;
; In:    (A5).L  address of the QuickDraw globals
; Out:   D0.W    the byte, with its sign
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:132-140
;---------------------------------------------------------------------------------------------------
GETSBYTE:
        CLR.B     -(SP)                         ; room for the byte
        MOVE.L    SP,-(SP)                      ; its address
        MOVE.W    #1,-(SP)
        JSR       GetPicData(PC)
        MOVE.B    (SP)+,D0
        EXT.W     D0                            ; give the word the sign of the byte
        RTS

;---------------------------------------------------------------------------------------------------
; GetWord                                                                                   $018952
;
; Reads the next word of the picture.
;
; In:    (A5).L  address of the QuickDraw globals
; Out:   D0.W    the word
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:147-154
;---------------------------------------------------------------------------------------------------
GetWord:
        CLR.W     -(SP)                         ; room for the word
        MOVE.L    SP,-(SP)                      ; its address
        MOVE.W    #2,-(SP)
        JSR       GetPicData(PC)
        MOVE.W    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; GetLong                                                                                   $018962
;
; Reads the next long of the picture.
;
; In:    (A5).L  address of the QuickDraw globals
; Out:   D0.L    the long
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:161-168
;---------------------------------------------------------------------------------------------------
GetLong:
        CLR.L     -(SP)                         ; room for the long
        MOVE.L    SP,-(SP)                      ; its address
        MOVE.W    #4,-(SP)
        JSR       GetPicData(PC)
        MOVE.L    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; PicGetRect                                                                                $018972
;
; Gets the rectangle of an opcode and maps it to the destination. If bit 3 of the opcode is set, the
; picture has no rectangle here, and the routine uses the last one again. The result comes back on
; the stack, as an argument for the drawing routine.
;
; Name:  ours. GETRECT in QuickDraw 1984, Pictures.a:1229
; In:    A6      PicItem's frame, with piSameFlag and piPlayState
;        (A5).L  address of the QuickDraw globals
; Out:   (SP).L  address of the mapped rectangle, in place of the return address
; Uses:  D0, D1, A0-A2, and what the grafProcs of the port change
; Apple: QuickDraw 1984, Pictures.a:1229-1246
;---------------------------------------------------------------------------------------------------
PicGetRect:
        TST.B     -piSameFlag(A6)
        BNE.S     PicGetRect.map                ; use the last rectangle again
        MOVEA.L   piPlayState(A6),A2
        PEA       (A2)                          ; playTheRect
        MOVE.W    #8,-(SP)
        JSR       GetPicData(PC)
PicGetRect.map:
        MOVEA.L   piPlayState(A6),A2
        MOVE.L    (A2),-piDstRect(A6)
        MOVE.L    playTheRect+botRight(A2),-piDstRect+botRight(A6)
        PEA       -piDstRect(A6)
        PEA       playFromRect(A2)
        PEA       playToRect(A2)
        JSR       MapRect(PC)
        MOVEA.L   (SP)+,A0                      ; the return address
        PEA       -piDstRect(A6)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PicReadRgn                                                                                $0189AC
;
; Reads a region or a polygon from the picture into a new block. The two start with a word that
; gives their size. This entry reads the size and sets D4 to 2, because the size word is a part of
; the block. Then it continues in PicReadBlock.
;
; Name:  ours. GETHNDL in QuickDraw 1984, Pictures.a:1257
; In:    A6             PicItem's frame
;        (A5).L         address of the QuickDraw globals
; Out:   -piHandle1(A6) the new block
;        A0             the same handle
; Uses:  D0, D1, D4, D5, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984, Pictures.a:1257-1258
;---------------------------------------------------------------------------------------------------
PicReadRgn:
        MOVEQ     #2,D4                         ; the size word is in the block
        BSR.S     GetWord                       ; D0 = the size

;---------------------------------------------------------------------------------------------------
; PicReadBlock                                                                              $0189B0
;
; Makes a new block and reads data from the picture into it. If there is not sufficient memory, the
; routine does not return: PicAbort ends PicItem. A size of 32768 or more becomes negative. Then the
; result depends on NewHandle.
;
; Name:  ours. GETHND2 in QuickDraw 1984, Pictures.a:1259
; In:    D0.W           the size of the block
;        D4.W           2 = the block starts with its size word, 0 = the block has only data
;        A6             PicItem's frame
;        (A5).L         address of the QuickDraw globals
; Out:   -piHandle1(A6) the new block
;        A0             the same handle
; Uses:  D0, D1, D5, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984, Pictures.a:1259-1274. The source has an HLock at the end in place of the
;        HUnlock.
;---------------------------------------------------------------------------------------------------
PicReadBlock:
        EXT.L     D0
        MOVE.L    D0,D5
        _NewHandle
        BNE.W     PicAbort                      ; no memory: the picture ends here
        MOVE.L    A0,-piHandle1(A6)
        _HLock
        MOVEA.L   -piHandle1(A6),A0
        MOVEA.L   (A0),A0
        MOVE.W    D5,(A0)                       ; the size word. If D4 = 0, the data writes over it
        SUB.W     D4,D5                         ; the picture gave the size word already
        PEA       0(A0,D4.W)
        MOVE.W    D5,-(SP)
        JSR       GetPicData(PC)
        MOVEA.L   -piHandle1(A6),A0
        _HUnlock
        RTS

;---------------------------------------------------------------------------------------------------
; PicCallProc                                                                               $0189DC
;
; Calls the drawing routine and ends PicItem.
;
; Name:  ours. CALL0 in QuickDraw 1984, Pictures.a:1281
; In:    A0  the drawing routine. Its arguments are on the stack
;        A6  PicItem's frame
; Out:   none
; Uses:  D0-D7, A0-A4, A6, and what the grafProcs of the port change. D3-D7, A2-A4 and A6 get the
;        values of the caller of PicItem
; Apple: QuickDraw 1984, Pictures.a:1281-1282
;
;---------------------------------------------------------------------------------------------------
PicCallProc:
        JSR       (A0)
        BRA.S     PicDone

;---------------------------------------------------------------------------------------------------
; PicCallKill                                                                               $0189E0
;
; Calls the drawing routine, releases the block in piHandle1, and ends PicItem.
;
; Name:  ours. CALL1 in QuickDraw 1984, Pictures.a:1284
; In:    A0              the drawing routine. Its arguments are on the stack
;        -piHandle1(A6)  the block to release
; Out:   none
; Uses:  D0-D7, A0-A4, A6, and what the grafProcs of the port change. D3-D7, A2-A4 and A6 get the
;        values of the caller of PicItem
; Apple: QuickDraw 1984, Pictures.a:1284-1285
;
;---------------------------------------------------------------------------------------------------
PicCallKill:
        JSR       (A0)
        BRA.S     PicKill1

;---------------------------------------------------------------------------------------------------
; KILL2                                                                                     $0189E4
;
; Releases the blocks in piHandle2 and piHandle1, and ends PicItem. The entry PicKill1 releases only
; piHandle1.
;
; In:    -piHandle2(A6)  the mask region of a bitmap
;        -piHandle1(A6)  the other block
; Out:   none
; Uses:  D0, D3-D7, A0, A2-A4, A6. D3-D7, A2-A4 and A6 get the values of the caller of PicItem
; Apple: QuickDraw 1984, Pictures.a:1289-1294
;---------------------------------------------------------------------------------------------------
KILL2:
        MOVEA.L   -piHandle2(A6),A0
        _DisposHandle
PicKill1:
        MOVEA.L   -piHandle1(A6),A0
        _DisposHandle
        BRA.S     PicDone

;---------------------------------------------------------------------------------------------------
; PicAbort                                                                                  $0189F2
;
; Ends PicItem when there is not sufficient memory. It sets the stack back, from any depth of calls
; and arguments. The result FALSE tells DrawPicture to stop.
;
; Name:  ours. ABORT in QuickDraw 1984, Pictures.a:1296
; In:    A6  PicItem's frame
; Out:   piResult(A6).B  FALSE
; Uses:  D3-D7, A2-A4, A6: they get the values of the caller of PicItem
; Apple: QuickDraw 1984, Pictures.a:1296-1297
;---------------------------------------------------------------------------------------------------
PicAbort:
        MOVEA.L   -piSaveSP(A6),SP
        CLR.B     piResult(A6)                  ; FALSE

;---------------------------------------------------------------------------------------------------
; PicDone                                                                                   $0189FA
;
; The end of PicItem, for all opcodes.
;
; Name:  ours. DONE in QuickDraw 1984, Pictures.a:1299
; In:    A6  PicItem's frame
; Out:   none
; Uses:  D3-D7, A2-A4, A6: they get the values of the caller
; Apple: QuickDraw 1984, Pictures.a:1299-1300
;---------------------------------------------------------------------------------------------------
PicDone:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; GetPicData                                                                                $018A04
;
; Reads the next bytes of the picture that DrawPicture plays. It jumps to the read routine of the
; port, or to StdGetPic if grafProcs is nil. A program can install its own routine and read the
; picture from a file. Thus the picture does not have to be in memory.
;
; PROCEDURE GetPicData(dataPtr: Ptr; byteCount: INTEGER)
;
; In:    6(SP).L  dataPtr, where the bytes go
;        4(SP).W  byteCount
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984, Pictures.a:1305-1318. The source does not use the trap table.
;---------------------------------------------------------------------------------------------------
GetPicData:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        MOVE.L    grafProcs(A0),D0
        MOVEA.L   JStdGetPic,A0                 ; MOVEA keeps the flags
        BEQ.S     GetPicData.call               ; grafProcs is nil
        MOVEA.L   D0,A0
        MOVEA.L   getPicProc(A0),A0
GetPicData.call:
        JMP       (A0)                          ; the routine returns to our caller

;---------------------------------------------------------------------------------------------------
; PutPicData                                                                                $018A1A
;
; Adds bytes to the open picture. It jumps to the write routine of the port, or to StdPutPic if
; grafProcs is nil. A program can install its own routine and write the picture to a file.
;
; PROCEDURE PutPicData(dataPtr: Ptr; byteCount: INTEGER)
;
; In:    6(SP).L  dataPtr, the bytes
;        4(SP).W  byteCount
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:2506-2519
;---------------------------------------------------------------------------------------------------
PutPicData:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        MOVE.L    grafProcs(A0),D0
        MOVEA.L   JStdPutPic,A0                 ; MOVEA keeps the flags
        BEQ.S     PutPicData.call               ; grafProcs is nil
        MOVEA.L   D0,A0
        MOVEA.L   putPicProc(A0),A0
PutPicData.call:
        JMP       (A0)                          ; the routine returns to our caller

;---------------------------------------------------------------------------------------------------
; DPutPicByte                                                                               $018A30
;
; Adds one byte to the open picture. The byte is in D0: this is shorter for the many callers that
; add an opcode. The routine puts the byte below the return address and continues in PutPicByte.
;
; In:    D0.B    the byte
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:2523-2532
;
;---------------------------------------------------------------------------------------------------
DPutPicByte:
        MOVEA.L   (SP)+,A0
        MOVE.B    D0,-(SP)
        MOVE.L    A0,-(SP)

;---------------------------------------------------------------------------------------------------
; PutPicByte                                                                                $018A36
;
; Adds one byte to the open picture.
;
; PROCEDURE PutPicByte(data: Byte)
;
; In:    4(SP).B  the byte, in the high half of a word
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:2533-2539
;---------------------------------------------------------------------------------------------------
PutPicByte:
        PEA       4(SP)                         ; the argument on the stack is the data
        MOVE.W    #1,-(SP)
        JSR       PutPicData(PC)
        MOVEA.L   (SP)+,A0
        TST.B     (SP)+                         ; remove the argument: 2 bytes, because SP stays even
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PutPicWord                                                                                $018A48
;
; Adds a word to the open picture.
;
; PROCEDURE PutPicWord(data: INTEGER)
;
; In:    4(SP).W  the word
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:2543-2554
;---------------------------------------------------------------------------------------------------
PutPicWord:
        PEA       4(SP)                         ; the argument on the stack is the data
        MOVE.W    #2,-(SP)
        JSR       PutPicData(PC)
        MOVEA.L   (SP)+,A0
        TST.W     (SP)+                         ; remove the argument
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PutPicLong                                                                                $018A5A
;
; Adds a long to the open picture.
;
; PROCEDURE PutPicLong(data: LONGINT)
;
; In:    4(SP).L  the long
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:2558-2568
;---------------------------------------------------------------------------------------------------
PutPicLong:
        PEA       4(SP)                         ; the argument on the stack is the data
        MOVE.W    #4,-(SP)
        JSR       PutPicData(PC)
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; PutPicPat                                                                                 $018A6A
;
; Adds a pattern to the open picture. It puts the count 8 below the return address. Then the stack
; is correct for PutPicData, which returns to the caller.
;
; PROCEDURE PutPicPat(pat: Pattern)
;
; In:    4(SP).L  address of the pattern
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:2572-2581
;---------------------------------------------------------------------------------------------------
PutPicPat:
        MOVEA.L   (SP)+,A0
        MOVE.W    #8,-(SP)                      ; byteCount
        MOVE.L    A0,-(SP)
        JMP       PutPicData(PC)

;---------------------------------------------------------------------------------------------------
; PutPicRect                                                                                $018A76
;
; Adds an opcode and a rectangle to the open picture. If the rectangle is the same as the last one,
; it adds only the opcode + 8. Thus the same rectangle with a different verb uses only one byte.
;
; PROCEDURE PutPicRect(opCode: Byte; r: Rect)
;
; In:    8(SP).B  the opcode
;        4(SP).L  address of the rectangle
;        (A5).L   address of the QuickDraw globals. The port must have an open picture
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:2585-2620
;---------------------------------------------------------------------------------------------------
PutPicRect:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1                      ; the rectangle
        MOVE.B    (SP)+,D0                      ; the opcode
        MOVE.L    A0,-(SP)
        MOVE.L    (A1),D2
        MOVE.L    botRight(A1),D1
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        MOVEA.L   picSave(A0),A0
        MOVEA.L   (A0),A0
        CMP.L     picTheRect(A0),D2
        BNE.S     PutPicRect.notSame
        CMP.L     picTheRect+4(A0),D1
        BNE.S     PutPicRect.notSame
        ADDQ.W    #8,D0                         ; the same rectangle
        JMP       DPutPicByte(PC)
PutPicRect.notSame:
        MOVE.L    D2,picTheRect(A0)
        MOVE.L    D1,picTheRect+4(A0)
        ; Push the arguments of PutPicData first. DPutPicByte does not touch them, and they are
        ; ready for the second call.
        MOVE.L    A1,-(SP)
        MOVE.W    #8,-(SP)
        JSR       DPutPicByte(PC)
        JSR       PutPicData(PC)                ; the 8 bytes of the rectangle
        RTS

;---------------------------------------------------------------------------------------------------
; PutPicRgn                                                                                 $018AB8
;
; Adds a region or a polygon to the open picture. The two start with their size, and the routine
; uses this word as the count.
;
; PROCEDURE PutPicRgn(rgn: RgnHandle)
;
; In:    4(SP).L  the region or the polygon
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:2624-2641
;---------------------------------------------------------------------------------------------------
PutPicRgn:
        MOVEA.L   4(SP),A0
        _HLock                                  ; PutPicData can move memory
        MOVEA.L   4(SP),A0
        MOVEA.L   (A0),A0
        MOVE.L    A0,-(SP)
        MOVE.W    (A0),-(SP)                    ; rgnSize or polySize
        JSR       PutPicData(PC)
        MOVEA.L   4(SP),A0
        _HUnlock
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; PutPicVerb                                                                                $018AD6
;
; Records the fields of the port that a verb uses, if they are different from the last state in the
; picture. Each field has its own opcode. The standard routines call this before they record an
; object.
;
;        frame   pen size, pen mode, pen pattern
;        paint   pen mode, pen pattern
;        erase   background pattern
;        invert  no field
;        fill    fill pattern
;
; PROCEDURE PutPicVerb(verb: GrafVerb)
;
; In:    4(SP).B  the verb
;        (A5).L   address of the QuickDraw globals. The port must have an open picture
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:2645-2735
;---------------------------------------------------------------------------------------------------
PutPicVerb:
        LINK.W    A6,#0
        MOVEM.L   D5-D7/A3-A4,-(SP)
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A3                       ; A3 = thePort
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4                       ; A4 = the last state in the picture
        MOVE.B    ppvVerb(A6),D7
        CMPI.B    #paint,D7
        BLT.S     PutPicVerb.frame              ; frame
        BEQ.W     PutPicVerb.paint
        CMPI.B    #invert,D7
        BEQ.W     PutPicVerb.exit               ; invert: no field
        BLT.S     PutPicVerb.erase              ; erase
        ; fill: the fill pattern, opcode $0A.
        MOVE.L    fillPat(A3),D5
        MOVE.L    fillPat+4(A3),D6
        CMP.L     picFillPat(A4),D5
        BNE.S     PutPicVerb.newFillPat
        CMP.L     picFillPat+4(A4),D6
        BEQ.W     PutPicVerb.exit               ; no change
PutPicVerb.newFillPat:
        MOVE.L    D5,picFillPat(A4)
        MOVE.L    D6,picFillPat+4(A4)
        MOVEQ     #$A,D0
        JSR       DPutPicByte(PC)
        PEA       fillPat(A3)
        JSR       PutPicPat(PC)
        BRA.W     PutPicVerb.exit
        ; erase: the background pattern, opcode $02.
PutPicVerb.erase:
        MOVE.L    bkPat(A3),D5
        MOVE.L    bkPat+4(A3),D6
        CMP.L     picBkPat(A4),D5
        BNE.S     PutPicVerb.newBkPat
        CMP.L     picBkPat+4(A4),D6
        BEQ.W     PutPicVerb.exit               ; no change
PutPicVerb.newBkPat:
        MOVE.L    D5,picBkPat(A4)
        MOVE.L    D6,picBkPat+4(A4)
        MOVEQ     #2,D0
        JSR       DPutPicByte(PC)
        PEA       bkPat(A3)
        JSR       PutPicPat(PC)
        BRA.S     PutPicVerb.exit
        ; frame: the pen size, opcode $07. Then the same fields as for paint.
PutPicVerb.frame:
        MOVE.L    pnSize(A3),D6
        CMP.L     picPnSize(A4),D6
        BEQ.S     PutPicVerb.paint              ; no change
        MOVEQ     #7,D0
        JSR       DPutPicByte(PC)
        MOVE.L    D6,-(SP)
        JSR       PutPicLong(PC)
        MOVEA.L   picSave(A3),A4                ; the calls can move the record
        MOVEA.L   (A4),A4
        MOVE.L    D6,picPnSize(A4)
        ; paint: the pen mode, opcode $08, and the pen pattern, opcode $09.
PutPicVerb.paint:
        MOVE.W    pnMode(A3),D6
        CMP.W     picPnMode(A4),D6
        BEQ.S     PutPicVerb.penPat             ; no change
        MOVEQ     #8,D0
        JSR       DPutPicByte(PC)
        MOVE.W    D6,-(SP)
        JSR       PutPicWord(PC)
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.W    D6,picPnMode(A4)
PutPicVerb.penPat:
        MOVE.L    pnPat(A3),D5
        MOVE.L    pnPat+4(A3),D6
        CMP.L     picPnPat(A4),D5
        BNE.S     PutPicVerb.newPnPat
        CMP.L     picPnPat+4(A4),D6
        BEQ.S     PutPicVerb.exit               ; no change
PutPicVerb.newPnPat:
        MOVE.L    D5,picPnPat(A4)
        MOVE.L    D6,picPnPat+4(A4)
        MOVEQ     #9,D0
        JSR       DPutPicByte(PC)
        PEA       pnPat(A3)
        JSR       PutPicPat(PC)
PutPicVerb.exit:
        MOVEM.L   (SP)+,D5-D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP                         ; remove the argument
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; CheckPic                                                                                  $018BD4
;
; The start of each standard drawing routine. It tells if the routine must record its operation in a
; picture. If yes, it first records the colors, the origin and the clip region of the port, if they
; changed.
;
; OpenPicture hides the pen, thus pnVis is usually -1 during the record. If a program hides the pen
; one more time, the operations do not go into the picture.
;
; In:    (A5).L  address of the QuickDraw globals
; Out:   flags   GT = record the operation, LE = do not record it
;        A4      address of the QuickDraw globals
;        A3      the current port
; Uses:  D0, D1, A0, A1, A3, A4, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:2739-2836
;---------------------------------------------------------------------------------------------------
CheckPic:
        MOVE.L    D7,-(SP)
        MOVEA.L   (A5),A4                       ; A4 = the QuickDraw globals
        MOVEA.L   (A4),A3                       ; A3 = thePort
        TST.L     picSave(A3)
        BEQ.W     CheckPic.exit                 ; no open picture: EQ
        CMPI.W    #-1,pnVis(A3)
        BLT.W     CheckPic.exit                 ; a program hid the pen one more time: LT
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4                       ; A4 = the last state in the picture
        ; The foreground color, opcode $0E.
        MOVE.L    fgColor(A3),D7
        CMP.L     picFgColor(A4),D7
        BEQ.S     CheckPic.bkColor
        MOVEQ     #$E,D0
        JSR       DPutPicByte(PC)
        MOVE.L    D7,-(SP)
        JSR       PutPicLong(PC)
        MOVEA.L   picSave(A3),A4                ; the calls can move the record
        MOVEA.L   (A4),A4
        MOVE.L    D7,picFgColor(A4)
        ; The background color, opcode $0F.
CheckPic.bkColor:
        MOVE.L    bkColor(A3),D7
        CMP.L     picBkColor(A4),D7
        BEQ.S     CheckPic.origin
        MOVEQ     #$F,D0
        JSR       DPutPicByte(PC)
        MOVE.L    D7,-(SP)
        JSR       PutPicLong(PC)
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        MOVE.L    D7,picBkColor(A4)
        ; The origin, opcode $0C. The picture gets the change: horizontal in the high word, vertical
        ; in the low word.
CheckPic.origin:
        MOVE.L    portRect(A3),D0
        CMP.L     picOrigin(A4),D0
        BEQ.S     CheckPic.clip
        MOVE.W    portRect+left(A3),D7
        SUB.W     picOrigin+h(A4),D7
        ADD.W     D7,picOrigin+h(A4)            ; the horizontal change
        SWAP      D7
        MOVE.W    portRect(A3),D7
        SUB.W     picOrigin(A4),D7
        ADD.W     D7,picOrigin(A4)              ; the vertical change
        MOVEQ     #$C,D0
        JSR       DPutPicByte(PC)
        MOVE.L    D7,-(SP)
        JSR       PutPicLong(PC)
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4
        ; The clip region, opcode $01.
CheckPic.clip:
        CLR.B     -(SP)                         ; room for the result
        MOVE.L    clipRgn(A3),-(SP)
        MOVE.L    picClipRgn(A4),-(SP)
        JSR       EqualRgn(PC)
        TST.B     (SP)+
        BNE.S     CheckPic.record               ; no change
        ; The arguments of the CopyRgn at $018C90. A4 is not correct after the calls.
        MOVE.L    clipRgn(A3),-(SP)
        MOVE.L    picClipRgn(A4),-(SP)
        MOVEQ     #1,D0
        JSR       DPutPicByte(PC)
        MOVE.L    clipRgn(A3),-(SP)
        JSR       PutPicRgn(PC)
        JSR       CopyRgn(PC)                   ; picClipRgn = clipRgn
CheckPic.record:
        MOVEA.L   (A5),A4                       ; A4 = the QuickDraw globals again
        MOVEQ     #1,D0                         ; flags = GT
CheckPic.exit:
        MOVEM.L   (SP)+,D7                      ; a MOVEM of one register, because MOVEM keeps the flags
        RTS

;---------------------------------------------------------------------------------------------------
; ScalePt                                                                                   $018C9E
;
; Scales a width and a height from one rectangle to a different one. A positive size stays at least
; 1, thus a thin pen does not disappear in a small picture. A negative size becomes 0. If the two
; rectangles have the same height or width, that value does not change.
;
; PROCEDURE ScalePt(VAR pt: Point; fromRect, toRect: Rect)
;
; In:    $C(SP).L  address of pt: the height, then the width
;        8(SP).L   address of fromRect
;        4(SP).L   address of toRect
; Out:   pt        the scaled height and width
; Uses:  A0
; Apple: QuickDraw/Classic/Pictures.m.a:2840-2872
;---------------------------------------------------------------------------------------------------
ScalePt:
        LINK.W    A6,#0
        MOVEM.L   D0-D6/A0-A2,-(SP)
        MOVEA.L   sptPoint(A6),A0
        MOVEA.L   sptFrom(A6),A1                ; fromRect
        MOVEA.L   sptTo(A6),A2                  ; toRect
        BSR.S     SCALE1                        ; the height
        ADDQ.W    #2,A0                         ; the horizontal parts of the point and of the rectangles
        ADDQ.W    #2,A1
        ADDQ.W    #2,A2
        BSR.S     SCALE1                        ; the width
        MOVEM.L   (SP)+,D0-D6/A0-A2
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$C,SP                        ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SCALE1                                                                                    $018CCA
;
; Scales one size: size * toSize / fromSize, with the nearest result. If fromSize is 0, toSize is not
; 0 and the size is more than 0, DIVU causes an exception.
;
; The result has no limit. From 32768 to 65535 it becomes a negative number. If it is larger than
; that, DIVU does not divide. The result is then the low word of product + fromSize / 2.
;
; In:    A0  address of the size, a word
;        A1  address of top or left in fromRect. bottom or right is 4 bytes after it
;        A2  the same for toRect
; Out:   (A0).W  the new size
; Uses:  D0-D3
; Apple: QuickDraw/Classic/Pictures.m.a:2881-2901
;---------------------------------------------------------------------------------------------------
SCALE1:
        MOVE.W    bottom(A1),D3
        SUB.W     (A1),D3                       ; D3 = fromSize
        MOVE.W    bottom(A2),D2
        SUB.W     (A2),D2                       ; D2 = toSize
        CMP.W     D2,D3
        BEQ.S     SCALE1.exit                   ; the same size: no change
        MOVE.W    D3,D1
        LSR.W     #1,D1                         ; half of the divisor, to get the nearest result
        EXT.L     D1
        MOVE.W    (A0),D0
        BGT.S     SCALE1.positive               ; more than 0
        CLR.W     (A0)                          ; 0 or negative: 0
        RTS
SCALE1.positive:
        MULU.W    D2,D0
        ADD.L     D1,D0
        DIVU.W    D3,D0
        BNE.S     SCALE1.store
        MOVEQ     #1,D0                         ; not less than 1
SCALE1.store:
        MOVE.W    D0,(A0)
SCALE1.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; MapPt                                                                                     $018CF6
;
; Maps a point from one rectangle to a different one. The corners of fromRect go to the corners of
; toRect.
;
; PROCEDURE MapPt(VAR pt: Point; fromRect, toRect: Rect)
;
; In:    $C(SP).L  address of pt
;        8(SP).L   address of fromRect
;        4(SP).L   address of toRect
; Out:   pt        the mapped point
; Uses:  A0
; Apple: QuickDraw/Classic/Pictures.m.a:2905-2935
;---------------------------------------------------------------------------------------------------
MapPt:
        LINK.W    A6,#0
        MOVEM.L   D0-D6/A0-A2,-(SP)
        MOVEA.L   sptPoint(A6),A0
        MOVEA.L   sptFrom(A6),A1                ; fromRect
        MOVEA.L   sptTo(A6),A2                  ; toRect
        BSR.S     MAP1                          ; vertical
        ADDQ.W    #2,A0                         ; the horizontal parts of the point and of the rectangles
        ADDQ.W    #2,A1
        ADDQ.W    #2,A2
        BSR.S     MAP1                          ; horizontal
        MOVEM.L   (SP)+,D0-D6/A0-A2
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$C,SP                        ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; MAP1                                                                                      $018D22
;
; Maps one coordinate: (value - from) * toSize / fromSize + to, with the nearest result.
;
; If fromSize is 0 and toSize is not 0, DIVU causes an exception.
;
; The scaled distance has no limit. From 32768 to 65535 it changes its sign. If it is larger than
; that, DIVU does not divide. The result is then the low word of product + fromSize / 2. For
; example, a frame of 10 pixels goes to 700 pixels: a distance of 1000 becomes -20891, not 70000.
;
; In:    A0  address of the coordinate, a word
;        A1  address of top or left in fromRect. bottom or right is 4 bytes after it
;        A2  the same for toRect
; Out:   (A0).W  the new coordinate
; Uses:  D0-D5
; Apple: QuickDraw/Classic/Pictures.m.a:2942-2968
;---------------------------------------------------------------------------------------------------
MAP1:
        MOVE.W    (A1),D2                       ; from
        MOVE.W    bottom(A1),D3
        SUB.W     D2,D3                         ; D3 = fromSize
        MOVE.W    (A2),D4                       ; to
        MOVE.W    bottom(A2),D5
        SUB.W     D4,D5                         ; D5 = toSize
        MOVE.W    (A0),D0
        SUB.W     D2,D0                         ; the distance from the edge
        CMP.W     D3,D5
        BEQ.S     MAP1.addEdge                  ; the same size: no scale
        MOVE.W    D3,D1
        LSR.W     #1,D1                         ; half of the divisor, to get the nearest result
        EXT.L     D1
        MOVE.W    D0,D2                         ; keep the sign
        BPL.S     MAP1.positive
        NEG.W     D0
MAP1.positive:
        MULU.W    D5,D0                         ; MULU and DIVU, thus the value must be positive
        ADD.L     D1,D0
        DIVU.W    D3,D0
        TST.W     D2                            ; give the sign back
        BPL.S     MAP1.addEdge
        NEG.W     D0
MAP1.addEdge:
        ADD.W     D4,D0
        MOVE.W    D0,(A0)
        RTS

;---------------------------------------------------------------------------------------------------
; MapRect                                                                                   $018D58
;
; Maps a rectangle from one rectangle to a different one. It calls MapPt for the top left corner and
; then for the bottom right corner.
;
; PROCEDURE MapRect(VAR r: Rect; fromRect, toRect: Rect)
;
; In:    $C(SP).L  address of r
;        8(SP).L   address of fromRect
;        4(SP).L   address of toRect
; Out:   r         the mapped rectangle
; Uses:  A0
; Apple: QuickDraw/Classic/Pictures.m.a:2972-2986
;---------------------------------------------------------------------------------------------------
MapRect:
        ; Push a copy of the 3 arguments. The offset is the same each time, because SP moves down
        ; with each push.
        MOVE.L    $C(SP),-(SP)
        MOVE.L    $C(SP),-(SP)
        MOVE.L    $C(SP),-(SP)
        JSR       MapPt(PC)                     ; top left
        ADDQ.L    #botRight,$C(SP)              ; change our own argument to the second point
        ; Bottom right. MapPt removes our arguments and returns to our caller.
        JMP       MapPt(PC)

;---------------------------------------------------------------------------------------------------
; MapRatio                                                                                  $018D70
;
; Changes the fraction of a text scale to an equal one that has the size of a rectangle as its
; denominator. Then ScalePt can scale the numerator with sufficient precision: a numerator of 1 has
; no space for a smaller scale.
;
; There is a fault: the routine has no limit for the new numerator. From 32768, the text gets an
; incorrect size. Above 65535, DIVU does not divide, and the numerator is the low word of the
; product. An example is a scale of 22 in a frame of 3000 dots.
;
; PROCEDURE MapRatio(VAR numer, denom: Point; fromRect: Rect)
;
; In:    $C(SP).L  address of numer
;        8(SP).L   address of denom. The two numbers must not be 0, because DIVU then causes an
;        exception
;        4(SP).L   address of fromRect
; Out:   numer     numer * size / denom, without the remaining part
;        denom     the height and width of fromRect
; Uses:  A0
; Apple: QuickDraw/Classic/Pictures.m.a:2989-3033
;---------------------------------------------------------------------------------------------------
MapRatio:
        LINK.W    A6,#0
        MOVEM.L   D0-D1/A0-A2,-(SP)
        MOVEA.L   mrtNumer(A6),A0
        MOVEA.L   mrtDenom(A6),A1
        MOVEA.L   mrtFrom(A6),A2                ; fromRect
        MOVE.W    right(A2),D0
        SUB.W     left(A2),D0                   ; D0 = the width
        MOVE.W    h(A0),D1
        MULU.W    D0,D1
        DIVU.W    h(A1),D1
        MOVE.W    D1,h(A0)
        MOVE.W    D0,h(A1)
        MOVE.W    bottom(A2),D0
        SUB.W     (A2),D0                       ; D0 = the height
        MOVE.W    (A0),D1
        MULU.W    D0,D1
        DIVU.W    (A1),D1
        MOVE.W    D1,(A0)
        MOVE.W    D0,(A1)
        MOVEM.L   (SP)+,D0-D1/A0-A2
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$C,SP                        ; remove the arguments
        JMP       (A0)
CRSRCORE:
InitCrTable:
        ; The offsets of the cursor routines. At the start of the system, InitCrsrMgr changes them
        ; to addresses and puts them in low memory, from $0800.
        DC.W    CoreHideCursor-InitCrTable      ; $0800 JHideCursor
        DC.W    CoreShowCursor-InitCrTable      ; $0804 JShowCursor
        DC.W    CoreShieldCursor-InitCrTable    ; $0808 JShieldCursor
        DC.W    ScrnAddress-InitCrTable         ; $080C JScrnAddr
        DC.W    ScrnSize-InitCrTable            ; $0810 JScrnSize
        DC.W    CoreInitCursor-InitCrTable      ; $0814 JInitCrsr
        DC.W    CoreSetCursor-InitCrTable       ; $0818 JSetCrsr
        DC.W    CoreObscureCursor-InitCrTable   ; $081C JCrsrObscure
