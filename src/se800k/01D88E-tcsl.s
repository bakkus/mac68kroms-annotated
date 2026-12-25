; 01D88E-tcsl.s
; tcsl 0: the slide show of the pictures
; $01D88E-$01D91C
;
; This small program shows the 4 pictures of 01D91C-Pictures.s in a loop without an end. No code in
; the ROM calls it. A person must start it at the address of ShowPictures, for example with a
; debugger. The program does not draw with QuickDraw. It unpacks each picture directly into the
; memory of the screen with _UnpackBits.
;
; THE CLASSIC. The Macintosh Classic has this program, but it does not have the pictures. The start
; from a network has its code at the same address. The program uses the first 4 longs of this code
; as the offsets of the pictures. The 4 addresses that it calculates are not in the ROM. Thus the
; screen does not show a picture.

; The header of the resource: a tag and the size ($8E), then the offset of the master pointer in the
; zone for the ROM resources.
        DC.L      $C000008E,$00000060
_tcsl_0_:
        ; These 2 words have the form of the header of a CODE resource (see LoadSeg): the position
        ; of the first entry in the jump table, and the number of entries. The code starts after
        ; them. Thus the slide show was possibly the main segment of a small program. No code in the
        ; ROM reads the 2 words.
        DC.W      0,1

;---------------------------------------------------------------------------------------------------
; ShowPictures                                                                              $01D89A
;
; Shows 4 photographs of people on the full screen, each for 3 seconds. It does this in a loop with
; no end. Nothing in the code stops it. The pictures are the resource `bbmc`. The Classic does not
; have them.
;
; No code in the ROM calls this routine, and no code gets the resource `tcsl`. A person starts it
; with a jump to $41D89A, the address of this routine when the SE operates. Reports before the page
; https://trmm.net/Mac-SE_Easter_Egg/ gave this address. The persons of that page found the
; pictures in dumps of the ROM. Adam Mayer found the width of the rows. The page tells how this
; code works, and how the data becomes pictures.
;
; In:    none
; Out:   does not return
; Uses:  D0-D3, D7, A0, A1
; Name:  ours
;---------------------------------------------------------------------------------------------------
ShowPictures:
        JSR       GetPictures(PC)
ShowPictures.next:
        ADDQ.W    #4,D7                         ; the offset of the next picture: 4, 8, 12, 0. Thus the screen first shows SlidePic1, the second picture.
        ANDI.L    #$C,D7
        BSR.W     UnpackPicture
        MOVEA.W   #181,A0                       ; ticks: 3 seconds
        _Delay
        JMP       ShowPictures.next(PC)

;---------------------------------------------------------------------------------------------------
; GetPictures                                                                               $01D8B4
;
; Gets the address of the pictures in the ROM.
;
; In:    none
; Out:   ApplScratch  address of the data of `bbmc` 0
;        D7           0
; Uses:  D0, D7, A0, and what ResErrProc changes
; Name:  ours
;---------------------------------------------------------------------------------------------------
GetPictures:
        MOVE.W    #-1,RomMapInsert              ; also look in the ROM, and load the data
        SUBQ.W    #4,SP
        MOVE.L    #'bbmc',-(SP)
        CLR.W     -(SP)                         ; ID 0
        _GetResource
        MOVE.L    (SP)+,D0
        BEQ.W     NoPictures                    ; not found
        MOVEA.L   D0,A0
        MOVE.L    (A0),ApplScratch              ; the data is in the ROM and does not move
        MOVEQ     #0,D7
        RTS

;---------------------------------------------------------------------------------------------------
; UnpackPicture                                                                             $01D8D6
;
; Unpacks one picture directly to the memory of the screen. QuickDraw has no part in this, except
; for UnpackBits, and the routine does not hide the cursor.
;
; In:    D7.W         offset in the table of pictures: 0, 4, 8 or 12
;        ApplScratch  address of the pictures. The data starts with a table of offsets.
; Out:   none
; Uses:  D0-D3, A0, A1
; Name:  ours
;---------------------------------------------------------------------------------------------------
UnpackPicture:
        MOVEA.L   ApplScratch,A0
        ADDA.W    D7,A0
        MOVE.L    (A0),D3                       ; offset of the picture
        ; ApplScratch+4 = the source pointer and ApplScratch+8 = the destination pointer. UnpackBits
        ; moves the two pointers.
        MOVE.L    ApplScratch,ApplScratch+4
        ADD.L     D3,ApplScratch+4
        MOVE.L    ScrnBase,ApplScratch+8
        MOVE.L    #ScrRows-2,D3                 ; all rows of the screen, without the last one
        ; A row of the picture has 72 bytes, but a row of the screen has only 64. The last 8 bytes
        ; go into the next row of the screen. The next row of the picture then replaces them.
UnpackPicture.row:
        PEA       ApplScratch+4
        PEA       ApplScratch+8
        MOVE.W    #picRow,-(SP)
        _UnpackBits
        SUBQ.L    #picRow-ScrRow,ApplScratch+8
        DBF       D3,UnpackPicture.row
        ; The last row gets only 64 bytes. Thus the routine writes nothing after the end of the
        ; screen.
        PEA       ApplScratch+4
        PEA       ApplScratch+8
        MOVE.W    #ScrRow,-(SP)
        _UnpackBits
        RTS
NoPictures:
        ; GetPictures found no resource.
        _Debugger
