; INDEX2COLOR.s
; Gives the color for a pixel value, from the color table of TheGDevice
; $02573E-$02577A
;
; The start of UPDATEPIXMAP.s also tells about this file.
;
; FAULTS. INDEX2COLOR has a fault.

;---------------------------------------------------------------------------------------------------
; INDEX2COLOR                                                                               $02573E
;
; Gives the color for a pixel value, from the color table of TheGDevice.
;
; PROCEDURE Index2Color(index: LONGINT; VAR myColor: RGBColor)
;
; The test uses only the low word of the index, as a signed number. Index -1 passes, and the
; routine then reads the header of the table as a color.
;
; In:    8(SP).L  the index
;        4(SP).L  address of the RGBColor for the result
; Out:   the color, or no change and QDErr = cRangeErr
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/ColorMgr.a:1340-1362. Later: direct colors
;---------------------------------------------------------------------------------------------------
INDEX2COLOR:
        MOVEA.L   ([TheGDevice.W,ZA0,ZA0.W]),A1
        MOVEA.L   ([gdPMap.W,A1,ZA0.W]),A1
        MOVEA.L   ([pmTable.W,A1,ZA0.W]),A1     ; A1 = the color table
        CLR.W     QDErr
        MOVE.L    8(SP),D0
        MOVE.W    ctSize(A1),D1                 ; last index
        CMP.W     D1,D0
        BGT.S     INDEX2COLOR.I2CErr            ; too large
        MOVEA.L   4(SP),A0
        MOVE.W    ctTable+rgb+red(A1,D0.L*8),red(A0)
        MOVE.L    ctTable+rgb+green(A1,D0.L*8),green(A0) ; green and blue
INDEX2COLOR.I2CDone:
        RTD       #8
INDEX2COLOR.I2CErr:
        MOVE.W    #cRangeErr,QDErr
        BRA.S     INDEX2COLOR.I2CDone
