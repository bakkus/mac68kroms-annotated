; StdComment.s
; The standard routine for picture comments
;
; This introduction is about the files from StdComment.s to MapRatio.s. The Portable also plays
; pictures of version 2: GetUByte.s tells about them.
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
;     bytes 10-   the operations. Version 1: each has an opcode of 1 byte, first $11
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
; standard routine adds its opcode and data. OpenPicture hides the pen, if pnVis was not more than
; 0. Then the operations do not go to the screen. If pnVis is below -1, only comments go into the
; picture.
;
; HOW THE ROM DRAWS A PICTURE. DrawPicture saves the port and gives it the start values that
; OpenPicture used. Its clip region is empty at the start, thus nothing shows before opcode $01.
; PicItem then does one opcode for each call. It maps the coordinates from picFrame to the rectangle
; of the caller, and calls the grafProc or the standard routine. In the SE, an unknown opcode has no
; effect, but PicItem takes its data as the next opcodes. At the end, DrawPicture puts the port
; back.
;
; THE DATA. All opcodes and their data go through PutPicData and GetPicData. They call putPicProc
; and getPicProc of the port, if it has grafProcs. Thus a program can keep a picture in a file. If
; the block is full, StdPutPic makes it larger, with 256 bytes more than necessary. If there is no
; memory, the picture becomes empty.
;
; WHERE TO START. Read OpenPicture and StdRect for the record. Then read DrawPicture, and PicItem
; with only one opcode, PicOpRect.
;
; STRANGE. PicItem has hidden code that no branch goes to. It shows the text STOLEN FROM APPLE
; COMPUTER, as evidence against a copied ROM.

;---------------------------------------------------------------------------------------------------
; StdComment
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
