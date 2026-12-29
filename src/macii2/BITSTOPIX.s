; BITSTOPIX.s
; Makes a PixMap record from what a program gives as a bitmap. COPYPMAP copies a PixMap record
; $01EBA2-$01ECB4
;
; The start of OPENCPORT.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; BITSTOPIX                                                                                 $01EBA2
;
; Makes a PixMap record from what a program gives as a bitmap, so that the drawing routines work
; with one form only. The source is a BitMap, a PixMap, or the field portBits of a color port. The
; drawing routines have the space for the record in their stack frame.
;
; A program from the time before color has a port with a bitmap, and draws on the screen. The bitmap
; has the address of the screen, but its rowBytes is that of a screen with 1 bit for each pixel.
; Thus the routine looks for this address. If it finds it, the result is the pixel map of the
; current device, moved to the coordinates of the source.
;
;     source                       result
;     address of the main screen   the pixel map of the current device, with other bounds
;     a PixMap                     a copy
;     a BitMap                     a PixMap of 1 bit, with a color table of its own after the record
;
; The bounds come from an addition: top and left of the device plus the bounds of the source.
; STDDEVLOOP selects one device after another. Thus the same port gives a different PixMap for each
; screen.
;
; The addition also occurs if the bounds of the source on the screen are empty. A later version
; keeps the bounds of an empty source, for a printer driver.
;
; In:    A1.L  the address of the BitMap, PixMap or portBits
;        A2.L  the address for the result: 50 bytes for the PixMap. For a BitMap, 28 more bytes for
;              a master pointer and a color table
;        A5.L  the A5 of the program
; Out:   the record at A2
;        D1.L  top and left of the bounds of the source, but $10000 for a BitMap that is not the
;              screen
; Uses:  D0, D1, A0-A2
; Apple: QuickDraw/ColorAsm.a:620-748
;---------------------------------------------------------------------------------------------------
BITSTOPIX:
        MOVE.W    rowBytes(A1),D0
        BPL.S     BITSTOPIX.bitMap
        BTST      #isCPort,D0
        BEQ.S     BITSTOPIX.pixMap              ; a PixMap
        MOVEA.L   (A1),A1                       ; a color port: get its pixel map from the handle
        MOVEA.L   (A1),A1
BITSTOPIX.pixMap:
        MOVE.L    bounds(A1),D1                 ; for the caller
        MOVEA.L   GrafGlobals(A5),A0
        LEA       screenBits(A0),A0
        MOVE.L    (A0),D0                       ; the address of the main screen
        CMP.L     (A1),D0
        BNE.W     COPYPMAP                      ; not the screen: copy the 50 bytes
        BRA.S     BITSTOPIX.screen
BITSTOPIX.bitMap:
        MOVE.L    bounds(A1),D1                 ; for the caller, if this is the screen
        MOVEA.L   GrafGlobals(A5),A0
        LEA       screenBits(A0),A0
        MOVE.L    (A0),D0
        CMP.L     (A1),D0
        BNE.S     BITSTOPIX.oneBit              ; not the screen
        ; The main screen: use the pixel map of the device. TheGDevice is the screen that the
        ; drawing goes to now.
BITSTOPIX.screen:
        MOVEA.L   TheGDevice,A0
        MOVEA.L   (A0),A0
        MOVEA.L   gdPMap(A0),A0
        MOVEA.L   (A0),A0                       ; A0 = the pixel map of the device
        MOVE.L    (A0)+,(A2)+                   ; baseAddr
        MOVE.W    (A0)+,(A2)+                   ; rowBytes
        MOVE.L    (A0),D0                       ; D0 = top and left of the device. A0 does not move, because the next step needs them again
        ADD.W     bounds+left(A1),D0            ; left
        SWAP      D0
        ADD.W     bounds+top(A1),D0             ; top
        SWAP      D0
        MOVE.L    D0,(A2)+
        MOVE.L    (A0)+,D0                      ; top and left of the device
        ADD.W     bounds+right(A1),D0           ; right
        SWAP      D0
        ADD.W     bounds+bottom(A1),D0          ; bottom
        SWAP      D0
        MOVE.L    D0,(A2)+
        MOVE.L    (A0)+,D0                      ; skip bottom and right of the device
        MOVEA.L   A0,A1                         ; copy the rest from the device, from pmVersion on
        BRA.S     CopyPMapRest
        ; A bitmap in memory: its address, rowBytes and bounds, and the other fields from
        ; ONEBITDATA.
BITSTOPIX.oneBit:
        LEA       ONEBITDATA(PC),A0
        PEA       PUTONETABLE(PC)               ; the RTS at the end of COPYPMAP goes to PUTONETABLE, and that routine returns to the caller
        MOVE.L    (A1),(A2)+                    ; baseAddr
        EXG       A0,A1                         ; A0 = the bitmap, A1 = ONEBITDATA
        ADDA.W    #pmVersion,A1
        ADDQ.W    #rowBytes,A0
        MOVE.W    (A0)+,D0
        ANDI.W    #rbMask,D0
        MULU.W    pmPixelSize-pmVersion(A1),D0  ; times 1, the depth in ONEBITDATA
        ORI.W     #PMFlag,D0
        MOVE.W    D0,(A2)+
        MOVE.L    (A0)+,(A2)+                   ; bounds
        MOVE.L    (A0)+,(A2)+
        BRA.S     CopyPMapRest                  ; the other fields

;---------------------------------------------------------------------------------------------------
; PUTONETABLE                                                                               $01EC34
;
; The last step of BITSTOPIX for a bitmap. It makes a color table for 1 bit directly after the
; PixMap record, in the stack frame of the caller.
;
; A color table must have a handle. The routine makes one without the Memory Manager: the long word
; after the record becomes the master pointer, and pmTable gets the address of that long word.
;
; In:    A2.L  the address after the PixMap record
;        (SP).L  the return address of the caller of BITSTOPIX
; Out:   the color table, and pmTable of the record
; Uses:  D0, D1, A0, A1
; Name:  Apple, ColorAsm.a:744
; Apple: QuickDraw/ColorAsm.a:744-749
;---------------------------------------------------------------------------------------------------
PUTONETABLE:
        MOVE.L    A2,pmTable-pmRec(A2)          ; pmTable = the address of the next long word
        LEA       4(A2),A0                      ; A0 = the place for the table
        MOVE.L    A0,(A2)                       ; the master pointer
        MOVEA.L   (SP)+,A1                      ; FILLONEBIT returns with JMP (A1)
        JMP       FILLONEBIT(PC)

;---------------------------------------------------------------------------------------------------
; COPYPMAP                                                                                  $01EC44
;
; Copies a PixMap record, 50 bytes.
;
; CopyPMapRest is an entry for BITSTOPIX. It copies the last 36 bytes, from pmVersion on.
;
; In:    A1.L  the source
;        A2.L  the destination
; Out:   A1.L, A2.L  the addresses after the 2 records
; Uses:  A1, A2
; Apple: QuickDraw/ColorAsm.a:764-784 (a later form)
;---------------------------------------------------------------------------------------------------
COPYPMAP:
        MOVE.L    (A1)+,(A2)+                   ; baseAddr
        MOVE.W    (A1)+,(A2)+                   ; rowBytes
        MOVE.L    (A1)+,(A2)+                   ; bounds, top and left
        MOVE.L    (A1)+,(A2)+                   ; bounds, bottom and right
CopyPMapRest:
        ; In Apple's source this is COPYREST (ColorAsm.a:774).
        MOVE.L    (A1)+,(A2)+                   ; pmVersion and pmPackType
        MOVE.L    (A1)+,(A2)+                   ; pmPackSize
        MOVE.L    (A1)+,(A2)+                   ; pmHRes
        MOVE.L    (A1)+,(A2)+                   ; pmVRes
        MOVE.L    (A1)+,(A2)+                   ; pmPixelType and pmPixelSize
        MOVE.L    (A1)+,(A2)+                   ; pmCmpCount and pmCmpSize
        MOVE.L    (A1)+,(A2)+                   ; pmPlaneBytes
        MOVE.L    (A1)+,(A2)+                   ; pmTable
        MOVE.L    (A1)+,(A2)+                   ; pmReserved
        RTS
ONEBITDATA:
        ; A PixMap record for pixels of 1 bit. BITSTOPIX, OLDPATTONEW and MAKERGBPAT use it, and
        ; fill rowBytes, bounds and the color table. Only BITSTOPIX fills the address.
        DC.L      0                             ; pmBaseAddr
        DC.W      0                             ; pmRowBytes
        DC.W      0,0,0,0                       ; pmBounds
        DC.W      0                             ; pmVersion
        DC.W      0                             ; pmPackType
        DC.L      0                             ; pmPackSize
        DC.L      $00480000                     ; pmHRes: 72 pixels per inch, Fixed
        DC.L      $00480000                     ; pmVRes
        DC.W      0                             ; pmPixelType: chunky
        DC.W      1                             ; pmPixelSize: 1 bit
        DC.W      1                             ; pmCmpCount: 1 component
        DC.W      1                             ; pmCmpSize: 1 bit
        DC.L      0                             ; pmPlaneBytes
        DC.L      0                             ; pmTable
        DC.L      0                             ; pmReserved
SHFTTBL:
        ; The depth of a pixel as a shift. The index is the depth in bits, and only the bytes at 1,
        ; 2, 4, 8, 16 and 32 have a meaning. The shift changes a number of pixels to a number of
        ; bits.
        DC.B      0,0,1,0,2,0,0,0               ; depth 1: 0, depth 2: 1, depth 4: 2
        DC.B      3,0,0,0,0,0,0,0               ; depth 8: 3
        DC.B      4,0,0,0,0,0,0,0               ; depth 16: 4
        DC.B      0,0,0,0,0,0,0,0               ; depths 24 to 31: not in use
        DC.B      5,0                           ; depth 32: 5
