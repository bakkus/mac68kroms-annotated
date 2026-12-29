; DSPTABLE.s
; The packed trap dispatch table (OS/DispTable.a)
; $026EE2-$027658
;
; This table gives the routine in the ROM for each A-trap. The header of the ROM has its offset at
; DISPOFF. At the start, InitDispatcher unpacks it to ToolTable and OSTable in RAM. The dispatcher
; (DSPATCH.s) uses only these 2 tables. Thus a patch can change an entry there.
;
; THE ENTRIES. First come the 1,024 Toolbox traps $A800 to $ABFF, and then the 256 OS traps $A000 to
; $A0FF. The entry gives the distance from the routine of the entry before it, because the routines
; of adjacent traps are frequently near each other. The first byte shows the form of the entry:
;
;     $80         1 byte     the trap has no routine, and the address for the next entry stays
;     $81-$FE     1 byte     the low 7 bits * 2 = the distance, only forward
;     $FF         5 bytes    the next 4 bytes are the offset of the routine in the ROM
;     $00-$7F     2 bytes    a number of 15 bits with a sign. The number * 2 = the distance
;     $00,$00                the end of the table
;
; The table has 1,909 bytes for the 1,280 traps, and a byte $01 to make the length even. The tables
; in RAM have 5,120 bytes.
;
; AN EXAMPLE. The routine of $AA00, OPENCPORT, is at $01E912. The entry of the next trap is $9B. Its
; low 7 bits are $1B, thus INITCPORT is $1B * 2 = $36 bytes after it, at $01E948. The entry of $AA06
; is $7F,$76. As a number of 15 bits, $7F76 is negative. Thus SETCPORTPIX is $114 bytes before
; COPYPIXMAP, the routine of $AA05. It is at $01EA64.
;
; TRAPS WITHOUT A ROUTINE. 305 Toolbox traps and 55 OS traps have the entry $80. InitDispatcher
; first writes the address of BadTrap into all entries in RAM, and it stays there for these. Only 13
; of the 305 are below $AA00. Examples of the 55 are $A05E (_NMInstall) and $A090 (_SysEnvirons).
;
; THE TRAPS FROM $AA00. The SE does not have them. $AA00 to $AA4E and $AA60 to $AA65 are the calls
; for color. They are for QuickDraw, the graphics devices, the Color Manager, and the colors of
; windows, controls, dialogs and menus. The traps from $AB00 to $AB91 have only the names of their
; routines. Most of these are inner parts of QuickDraw, for example BitBlt ($AB00). From $AB30 to
; $AB90, they are the loops for the transfer modes. QuickDraw gets the address of such a part from
; ToolTable, without the dispatcher. Thus a patch can replace one loop. $ABF8 is _StdOpcodeProc, for
; the opcodes of a picture. $AA66 is _MenuChoice.
;
; VECTORS. The entries from $A0AF to $A0FF are vectors, most of them for the OS. The others are for
; the Segment Loader, the Sound Manager, the Resource Manager and TextEdit. An entry in OSTable is
; at $0400 + 4 * number. For example, the entry of $A0C1 is also the variable JGetBlock ($0704). The
; Cache routines jump through this address without a trap, and a patch can replace the routine.
;
; ONE ROUTINE FOR 2 TRAPS. 13 Toolbox traps from $A81A to $A854 go to a routine of the OS. The OS
; trap with the same low byte goes to the same routine. For example, $A81A and $A01A go to GetZone.
; The names of these 13 traps below are from later ROMs, which use the numbers for other routines.
; $A87D (_ClosePort) and $AA02 have the same routine. $AA08 and $AA26 also have the same routine.

DSPTABLE:
DISPTABLE:
RESTOP:
        ; The Toolbox traps to $A9FF.
        DC.B      $80                           ; $A800 _SoundDispatch: no routine
        DC.B      $FF                           ; $A801 _SndDisposeChannel: SNDDISPOSECHANNEL
        DC.B      0,(SNDDISPOSECHANNEL-MYFIRSTPROC)>>16,(SNDDISPOSECHANNEL-MYFIRSTPROC)>>8&$FF,(SNDDISPOSECHANNEL-MYFIRSTPROC)&$FF
        DC.B      $7E,$F9                       ; $A802 _SndAddModifier: SNDADDMODIFIER
        DC.B      $7F,$99                       ; $A803 _SndDoCommand: SNDDOCOMMAND
        DC.B      $C3                           ; $A804 _SndDoImmediate: SNDDOIMMEDIATE
        DC.B      $01,$73                       ; $A805 _SndPlay: SNDPLAY
        DC.B      $00,$89                       ; $A806 _SndControl: SNDCONTROL
        DC.B      $7E,$C2                       ; $A807 _SndNewChannel: SNDNEWCHANNEL
        DC.B      $FF                           ; $A808 _InitProcMenu: InitProcMenu
        DC.B      0,(InitProcMenu-MYFIRSTPROC)>>16,(InitProcMenu-MYFIRSTPROC)>>8&$FF,(InitProcMenu-MYFIRSTPROC)&$FF
        DC.B      $09,$CE                       ; $A809 _GetCVariant: GETCVARIANT
        DC.B      $70,$DC                       ; $A80A _GetWVariant: GETWVARIANT
        DC.B      $80                           ; $A80B _PopUpMenuSelect: no routine
        DC.B      $1C,$78                       ; $A80C _RGetResource: RGETRESOURCE
        DC.B      $79,$DB                       ; $A80D _Count1Resources: Count1Resources
        DC.B      $95                           ; $A80E _Get1IxResource: Get1IndResource
        DC.B      $F3                           ; $A80F _Get1IxType: Get1IndType
        DC.B      $93                           ; $A810 _Unique1ID: Unique1ID
        DC.B      $21,$38                       ; $A811 _TESelView: TESelView
        DC.B      $7F,$BB                       ; $A812 _TEPinScroll: TEPinScroll
        DC.B      $FC                           ; $A813 _TEAutoView: TEAutoView
        DC.B      $0D,$F7                       ; $A814 _SetFractEnable: SetFractEnable
        DC.B      $FF                           ; $A815 _SCSIDispatch: SCSIMgr
        DC.B      0,(SCSIMgr-MYFIRSTPROC)>>16,(SCSIMgr-MYFIRSTPROC)>>8&$FF,(SCSIMgr-MYFIRSTPROC)&$FF
        DC.B      $7F,$54                       ; $A816 _Pack8: Pack8
        DC.B      $72,$F5                       ; $A817 _CopyMask: CopyMask
        DC.B      $FF                           ; $A818 _FixATan2: FixATan2
        DC.B      0,(FixATan2-MYFIRSTPROC)>>16,(FixATan2-MYFIRSTPROC)>>8&$FF,(FixATan2-MYFIRSTPROC)&$FF
        DC.B      $7D,$91                       ; $A819 _XMunger: XMunger
        DC.B      $4B,$91                       ; $A81A _HOpenResFile: GetZone
        DC.B      $83                           ; $A81B _HCreateResFile: SetZone
        DC.B      $26,$13                       ; $A81C _Count1Types: Count1Types
        DC.B      $5A,$36                       ; $A81D _InvalMenuBar: MaxMem
        DC.B      $DD                           ; $A81E _SaveRestoreBits: NEWPTR
        DC.B      $25,$C4                       ; $A81F _Get1Resource: Get1Resource
        DC.B      $A2                           ; $A820 _Get1NamedResource: Get1NamedResource
        DC.B      $05,$39                       ; $A821 _MaxSizeRsrc: MaxSizeRsrc
        DC.B      $55,$1D                       ; $A822 _ResourceDispatch: NwHandle
        DC.B      $91                           ; $A823 _AliasDispatch: DsposeHandle
        DC.B      $96                           ; $A824: SetHandleSize
        DC.B      $7F,$FA                       ; $A825 _MenuDispatch: GetHandleSize
        DC.B      $1A,$F5                       ; $A826 _InsMenuItem: InsMenuItem
        DC.B      $14,$2D                       ; $A827 _HideDItem: HideDItem
        DC.B      $AF                           ; $A828 _ShowDItem: ShowDItem
        DC.B      $51,$10                       ; $A829 _LayerDispatch: HLOCK
        DC.B      $85                           ; $A82A _ComponentDispatch: HUnlock
        DC.B      $FF                           ; $A82B _Pack9: Pack9
        DC.B      0,(Pack9-MYFIRSTPROC)>>16,(Pack9-MYFIRSTPROC)>>8&$FF,(Pack9-MYFIRSTPROC)&$FF
        DC.B      $81                           ; $A82C _Pack10: Pack10
        DC.B      $81                           ; $A82D _Pack11: Pack11
        DC.B      $81                           ; $A82E _Pack12: Pack12
        DC.B      $81                           ; $A82F _Pack13: Pack13
        DC.B      $81                           ; $A830 _Pack14: Pack14
        DC.B      $81                           ; $A831 _Pack15: Pack15
        DC.B      $FF                           ; $A832: FlushEvents
        DC.B      0,(FlushEvents-MYFIRSTPROC)>>16,(FlushEvents-MYFIRSTPROC)>>8&$FF,(FlushEvents-MYFIRSTPROC)&$FF
        DC.B      $FF                           ; $A833 _ScrnBitMap: ScrnBitMap
        DC.B      0,(ScrnBitMap-MYFIRSTPROC)>>16,(ScrnBitMap-MYFIRSTPROC)>>8&$FF,(ScrnBitMap-MYFIRSTPROC)&$FF
        DC.B      $6D,$A0                       ; $A834 _SetFScaleDisable: SetFScaleDisable
        DC.B      $8B                           ; $A835 _FontMetrics: FontMetrics
        DC.B      $26,$73                       ; $A836 _GetMaskTable: GetMaskTab
        DC.B      $60,$68                       ; $A837 _MeasureText: MeasureText
        DC.B      $FF                           ; $A838 _CalcMask: CalcMask
        DC.B      0,(CalcMask-MYFIRSTPROC)>>16,(CalcMask-MYFIRSTPROC)>>8&$FF,(CalcMask-MYFIRSTPROC)&$FF
        DC.B      $7F,$FC                       ; $A839 _SeedFill: SeedFill
        DC.B      $FF                           ; $A83A _ZoomWindow: ZoomWindow
        DC.B      0,(ZoomWindow-MYFIRSTPROC)>>16,(ZoomWindow-MYFIRSTPROC)>>8&$FF,(ZoomWindow-MYFIRSTPROC)&$FF
        DC.B      $B7                           ; $A83B _TrackBox: TrackBox
        DC.B      $39,$BE                       ; $A83C _TEGetOffset: TEGetOffset
        DC.B      $77,$4C                       ; $A83D _TEDispatch: TEDISPATCH
        DC.B      $7A,$CA                       ; $A83E _TEStyleNew: TEStylNew
        DC.B      $7B,$84                       ; $A83F _Long2Fix: Long2Fix
        DC.B      $7F,$F0                       ; $A840 _Fix2Long: Fix2Long
        DC.B      $92                           ; $A841 _Fix2Frac: Fix2Frac
        DC.B      $7F,$F0                       ; $A842 _Frac2Fix: Frac2Fix
        DC.B      $7F,$B4                       ; $A843 _Fix2X: Fix2X
        DC.B      $99                           ; $A844 _X2Fix: X2Fix
        DC.B      $7F,$EA                       ; $A845 _Frac2X: Frac2X
        DC.B      $99                           ; $A846 _X2Frac: X2Frac
        DC.B      $7F,$2E                       ; $A847 _FracCos: FracCos
        DC.B      $84                           ; $A848 _FracSin: FracSin
        DC.B      $7F,$A0                       ; $A849 _FracSqrt: FracSqrt
        DC.B      $7F,$5B                       ; $A84A _FracMul: FracMul
        DC.B      $FA                           ; $A84B _FracDiv: FracDiv
        DC.B      $4A,$0D                       ; $A84C _UserDelay: CompactMem
        DC.B      $35,$F6                       ; $A84D _FixDiv: FixDiv
        DC.B      $80                           ; $A84E _GetItemCmd: no routine
        DC.B      $80                           ; $A84F _SetItemCmd: no routine
        DC.B      $FF                           ; $A850 _InitCursor: InitCursor
        DC.B      0,(InitCursor-MYFIRSTPROC)>>16,(InitCursor-MYFIRSTPROC)>>8&$FF,(InitCursor-MYFIRSTPROC)&$FF
        DC.B      $89                           ; $A851 _SetCursor: SetCursor
        DC.B      $95                           ; $A852 _HideCursor: HideCursor
        DC.B      $83                           ; $A853 _ShowCursor: ShowCursor
        DC.B      $FF                           ; $A854 _FontDispatch: UprString
        DC.B      0,(UprString-MYFIRSTPROC)>>16,(UprString-MYFIRSTPROC)>>8&$FF,(UprString-MYFIRSTPROC)&$FF
        DC.B      $FF                           ; $A855 _ShieldCursor: ShieldCursor
        DC.B      0,(ShieldCursor-MYFIRSTPROC)>>16,(ShieldCursor-MYFIRSTPROC)>>8&$FF,(ShieldCursor-MYFIRSTPROC)&$FF
        DC.B      $98                           ; $A856 _ObscureCursor: ObscureCursor
        DC.B      $80                           ; $A857: no routine
        DC.B      $87                           ; $A858 _BitAnd: BitAnd
        DC.B      $84                           ; $A859 _BitXOr: BitXor
        DC.B      $7F,$F8                       ; $A85A _BitNot: BitNot
        DC.B      $8D                           ; $A85B _BitOr: BitOr
        DC.B      $84                           ; $A85C _BitShift: BitShift
        DC.B      $8B                           ; $A85D _BitTst: BitTst
        DC.B      $87                           ; $A85E _BitSet: BitSet
        DC.B      $85                           ; $A85F _BitClr: BitClr
        DC.B      $80                           ; $A860 _WaitNextEvent: no routine
        DC.B      $8C                           ; $A861 _Random: Random
        DC.B      $A9                           ; $A862 _ForeColor: ForeColor
        DC.B      $A6                           ; $A863 _BackColor: BackColor
        DC.B      $88                           ; $A864 _ColorBit: ColorBit
        DC.B      $01,$A2                       ; $A865 _GetPixel: GetPixel
        DC.B      $E4                           ; $A866 _StuffHex: StuffHex
        DC.B      $FF                           ; $A867 _LongMul: LongMul
        DC.B      0,(LongMul-MYFIRSTPROC)>>16,(LongMul-MYFIRSTPROC)>>8&$FF,(LongMul-MYFIRSTPROC)&$FF
        DC.B      $92                           ; $A868 _FixMul: FixMul
        DC.B      $00,$BF                       ; $A869 _FixRatio: FixRatio
        DC.B      $AD                           ; $A86A _HiWord: HiWord
        DC.B      $7F,$FC                       ; $A86B _LoWord: LoWord
        DC.B      $89                           ; $A86C _FixRound: FixRound
        DC.B      $FF                           ; $A86D _InitPort: InitPort
        DC.B      0,(InitPort-MYFIRSTPROC)>>16,(InitPort-MYFIRSTPROC)>>8&$FF,(InitPort-MYFIRSTPROC)&$FF
        DC.B      $7F,$33                       ; $A86E _InitGraf: InitGraf
        DC.B      $00,$C6                       ; $A86F _OpenPort: OpenPort
        DC.B      $00,$88                       ; $A870 _LocalToGlobal: LocalToGlobal
        DC.B      $84                           ; $A871 _GlobalToLocal: GlobalToLocal
        DC.B      $B5                           ; $A872 _GrafDevice: GrafDevice
        DC.B      $7F,$F7                       ; $A873 _SetPort: SetPort
        DC.B      $84                           ; $A874 _GetPort: GetPort
        DC.B      $88                           ; $A875 _SetPBits: SetPortBits
        DC.B      $A1                           ; $A876 _PortSize: PortSize
        DC.B      $90                           ; $A877 _MovePortTo: MovePortTo
        DC.B      $98                           ; $A878 _SetOrigin: SetOrigin
        DC.B      $AA                           ; $A879 _SetClip: SetClip
        DC.B      $86                           ; $A87A _GetClip: GetClip
        DC.B      $7F,$F0                       ; $A87B _ClipRect: ClipRect
        DC.B      $7F,$A6                       ; $A87C _BackPat: BackPat
        DC.B      $01,$3F                       ; $A87D _ClosePort: ClosePort
        DC.B      $7E,$93                       ; $A87E _AddPt: AddPt
        DC.B      $84                           ; $A87F _SubPt: SubPt
        DC.B      $00,$9E                       ; $A880 _SetPt: SetPt
        DC.B      $85                           ; $A881 _EqualPt: EqualPt
        DC.B      $56,$4A                       ; $A882 _StdText: StdText
        DC.B      $01,$5C                       ; $A883 _DrawChar: DrawChar
        DC.B      $A8                           ; $A884 _DrawString: DrawString
        DC.B      $89                           ; $A885 _DrawText: DrawText
        DC.B      $94                           ; $A886 _TextWidth: TextWidth
        DC.B      $7F,$CF                       ; $A887 _TextFont: TextFont
        DC.B      $7F,$E6                       ; $A888 _TextFace: TextFace
        DC.B      $9C                           ; $A889 _TextMode: TextMode
        DC.B      $82                           ; $A88A _TextSize: TextSize
        DC.B      $01,$42                       ; $A88B _GetFontInfo: GetFontInfo
        DC.B      $7E,$E3                       ; $A88C _StringWidth: StringWidth
        DC.B      $7F,$CA                       ; $A88D _CharWidth: CharWidth
        DC.B      $9B                           ; $A88E _SpaceExtra: SpaceExtra
        DC.B      $80                           ; $A88F _OSDispatch: no routine
        DC.B      $01,$CA                       ; $A890 _StdLine: StdLine
        DC.B      $EB                           ; $A891 _LineTo: LineTo
        DC.B      $8B                           ; $A892 _Line: Line
        DC.B      $8C                           ; $A893 _MoveTo: MoveTo
        DC.B      $8C                           ; $A894 _Move: MOVE
        DC.B      $80                           ; $A895 _ShutDown: no routine
        DC.B      $CE                           ; $A896 _HidePen: HidePen
        DC.B      $82                           ; $A897 _ShowPen: ShowPen
        DC.B      $86                           ; $A898 _GetPenState: GetPenState
        DC.B      $9E                           ; $A899 _SetPenState: SetPenState
        DC.B      $9C                           ; $A89A _GetPen: GetPen
        DC.B      $88                           ; $A89B _PenSize: PenSize
        DC.B      $87                           ; $A89C _PenMode: PenMode
        DC.B      $83                           ; $A89D _PenPat: PenPat
        DC.B      $94                           ; $A89E _PenNormal: PenNormal
        DC.B      $80                           ; $A89F _Unimplemented: no routine
        DC.B      $19,$5D                       ; $A8A0 _StdRect: StdRect
        DC.B      $01,$5D                       ; $A8A1 _FrameRect: FrameRect
        DC.B      $82                           ; $A8A2 _PaintRect: PaintRect
        DC.B      $82                           ; $A8A3 _EraseRect: EraseRect
        DC.B      $82                           ; $A8A4 _InverRect: InvertRect
        DC.B      $7F,$EE                       ; $A8A5 _FillRect: FillRect
        DC.B      $00,$C9                       ; $A8A6 _EqualRect: EqualRect
        DC.B      $7F,$F9                       ; $A8A7 _SetRect: SetRect
        DC.B      $A1                           ; $A8A8 _OffsetRect: OffsetRect
        DC.B      $89                           ; $A8A9 _InsetRect: InsetRect
        DC.B      $89                           ; $A8AA _SectRect: SectRect
        DC.B      $CC                           ; $A8AB _UnionRect: UnionRect
        DC.B      $9F                           ; $A8AC _Pt2Rect: Pt2Rect
        DC.B      $9B                           ; $A8AD _PtInRect: PtInRect
        DC.B      $7F,$5B                       ; $A8AE _EmptyRect: EmptyRect
        DC.B      $1E,$A6                       ; $A8AF _StdRRect: StdRRect
        DC.B      $DA                           ; $A8B0 _FrameRoundRect: FrameRoundRect
        DC.B      $82                           ; $A8B1 _PaintRoundRect: PaintRoundRect
        DC.B      $82                           ; $A8B2 _EraseRoundRect: EraseRoundRect
        DC.B      $82                           ; $A8B3 _InverRoundRect: InvertRoundRect
        DC.B      $82                           ; $A8B4 _FillRoundRect: FillRoundRect
        DC.B      $80                           ; $A8B5 _ScriptUtil: no routine
        DC.B      $1E,$0F                       ; $A8B6 _StdOval: StdOval
        DC.B      $D6                           ; $A8B7 _FrameOval: FrameOval
        DC.B      $82                           ; $A8B8 _PaintOval: PaintOval
        DC.B      $82                           ; $A8B9 _EraseOval: EraseOval
        DC.B      $82                           ; $A8BA _InvertOval: InvertOval
        DC.B      $82                           ; $A8BB _FillOval: FillOval
        DC.B      $06,$DD                       ; $A8BC _SlopeFromAngle: SlopeFromAngle
        DC.B      $79,$3E                       ; $A8BD _StdArc: StdArc
        DC.B      $CF                           ; $A8BE _FrameArc: FrameArc
        DC.B      $82                           ; $A8BF _PaintArc: PaintArc
        DC.B      $82                           ; $A8C0 _EraseArc: EraseArc
        DC.B      $82                           ; $A8C1 _InvertArc: InvertArc
        DC.B      $82                           ; $A8C2 _FillArc: FillArc
        DC.B      $06,$FD                       ; $A8C3 _PtToAngle: PtToAngle
        DC.B      $7F,$4F                       ; $A8C4 _AngleFromSlope: AngleFromSlope
        DC.B      $5A,$F2                       ; $A8C5 _StdPoly: StdPoly
        DC.B      $DB                           ; $A8C6 _FramePoly: FramePoly
        DC.B      $82                           ; $A8C7 _PaintPoly: PaintPoly
        DC.B      $82                           ; $A8C8 _ErasePoly: ErasePoly
        DC.B      $82                           ; $A8C9 _InvertPoly: InvertPoly
        DC.B      $82                           ; $A8CA _FillPoly: FillPoly
        DC.B      $9B                           ; $A8CB _OpenPoly: OpenPoly
        DC.B      $9B                           ; $A8CC _ClosePgon: ClosePoly
        DC.B      $B8                           ; $A8CD _KillPoly: KillPoly
        DC.B      $84                           ; $A8CE _OffsetPoly: OffsetPoly
        DC.B      $1C,$A0                       ; $A8CF _PackBits: PackBits
        DC.B      $DA                           ; $A8D0 _UnpackBits: UnpackBits
        DC.B      $73,$CE                       ; $A8D1 _StdRgn: StdRgn
        DC.B      $C7                           ; $A8D2 _FrameRgn: FrameRgn
        DC.B      $82                           ; $A8D3 _PaintRgn: PaintRgn
        DC.B      $82                           ; $A8D4 _EraseRgn: EraseRgn
        DC.B      $82                           ; $A8D5 _InverRgn: InvertRgn
        DC.B      $82                           ; $A8D6 _FillRgn: FillRgn
        DC.B      $80                           ; $A8D7 _BitMapRgn: no routine
        DC.B      $00,$82                       ; $A8D8 _NewRgn: NewRgn
        DC.B      $92                           ; $A8D9 _DisposRgn: DisposeRgn
        DC.B      $84                           ; $A8DA _OpenRgn: OpenRgn
        DC.B      $98                           ; $A8DB _CloseRgn: CloseRgn
        DC.B      $AF                           ; $A8DC _CopyRgn: CopyRgn
        DC.B      $A6                           ; $A8DD _SetEmptyRgn: SetEmptyRgn
        DC.B      $86                           ; $A8DE _SetRecRgn: SetRectRgn
        DC.B      $AC                           ; $A8DF _RectRgn: RectRgn
        DC.B      $87                           ; $A8E0 _OfsetRgn: OffsetRgn
        DC.B      $99                           ; $A8E1 _InsetRgn: InsetRgn
        DC.B      $D1                           ; $A8E2 _EmptyRgn: EmptyRgn
        DC.B      $88                           ; $A8E3 _EqualRgn: EqualRgn
        DC.B      $9F                           ; $A8E4 _SectRgn: SectRgn
        DC.B      $82                           ; $A8E5 _UnionRgn: UnionRgn
        DC.B      $82                           ; $A8E6 _DiffRgn: DiffRgn
        DC.B      $82                           ; $A8E7 _XOrRgn: XorRgn
        DC.B      $F9                           ; $A8E8 _PtInRgn: PtInRgn
        DC.B      $AF                           ; $A8E9 _RectInRgn: RectInRgn
        DC.B      $55,$27                       ; $A8EA _SetStdProcs: SetStdProcs
        DC.B      $2E,$47                       ; $A8EB _StdBits: StdBits
        DC.B      $03,$7F                       ; $A8EC _CopyBits: CopyBits
        DC.B      $FF                           ; $A8ED _StdTxMeas: StdTxMeas
        DC.B      0,(StdTxMeas-MYFIRSTPROC)>>16,(StdTxMeas-MYFIRSTPROC)>>8&$FF,(StdTxMeas-MYFIRSTPROC)&$FF
        DC.B      $30,$6E                       ; $A8EE _StdGetPic: StdGetPic
        DC.B      $29,$CB                       ; $A8EF _ScrollRect: ScrollRect
        DC.B      $56,$45                       ; $A8F0 _StdPutPic: StdPutPic
        DC.B      $7F,$C1                       ; $A8F1 _StdComment: StdComment
        DC.B      $00,$A3                       ; $A8F2 _PicComment: PicComment
        DC.B      $92                           ; $A8F3 _OpenPicture: OpenPicture
        DC.B      $00,$B0                       ; $A8F4 _ClosePicture: ClosePicture
        DC.B      $B4                           ; $A8F5 _KillPicture: KillPicture
        DC.B      $84                           ; $A8F6 _DrawPicture: DrawPicture
        DC.B      $80                           ; $A8F7 _Layout: no routine
        DC.B      $0A,$52                       ; $A8F8 _ScalePt: ScalePt
        DC.B      $AA                           ; $A8F9 _MapPt: MapPt
        DC.B      $DA                           ; $A8FA _MapRect: MapRect
        DC.B      $15,$8D                       ; $A8FB _MapRgn: MapRgn
        DC.B      $6C,$05                       ; $A8FC _MapPoly: MapPoly
        DC.B      $FF                           ; $A8FD _PrGlue: PrGlue
        DC.B      0,(PrGlue-MYFIRSTPROC)>>16,(PrGlue-MYFIRSTPROC)>>8&$FF,(PrGlue-MYFIRSTPROC)&$FF
        DC.B      $01,$3F                       ; $A8FE _InitFonts: FontManager
        DC.B      $08,$2E                       ; $A8FF _GetFName: GetFontName
        DC.B      $EC                           ; $A900 _GetFNum: GetFNum
        DC.B      $78,$0C                       ; $A901 _FMSwapFont: FMSwapFont
        DC.B      $07,$BF                       ; $A902 _RealFont: RealFont
        DC.B      $D7                           ; $A903 _SetFontLock: SetFontLock
        DC.B      $FF                           ; $A904 _DrawGrowIcon: DrawGrowIcon
        DC.B      0,(DrawGrowIcon-MYFIRSTPROC)>>16,(DrawGrowIcon-MYFIRSTPROC)>>8&$FF,(DrawGrowIcon-MYFIRSTPROC)&$FF
        DC.B      $7D,$E6                       ; $A905 _DragGrayRgn: DragGrayRgn
        DC.B      $78,$23                       ; $A906 _NewString: NewString
        DC.B      $8C                           ; $A907 _SetString: SetString
        DC.B      $01,$95                       ; $A908 _ShowHide: ShowHide
        DC.B      $7E,$A5                       ; $A909 _CalcVis: CalcVis
        DC.B      $AF                           ; $A90A _CalcVBehind: CalcVisBehind
        DC.B      $A2                           ; $A90B _ClipAbove: ClipAbove
        DC.B      $92                           ; $A90C _PaintOne: PaintOne
        DC.B      $00,$7F                       ; $A90D _PaintBehind: PaintBehind
        DC.B      $B2                           ; $A90E _SaveOld: SaveOld
        DC.B      $97                           ; $A90F _DrawNew: DrawNew
        DC.B      $D1                           ; $A910 _GetWMgrPort: GetWMgrPort
        DC.B      $8A                           ; $A911 _CheckUpDate: CheckUpdate
        DC.B      $CF                           ; $A912 _InitWindows: InitWindows
        DC.B      $00,$E9                       ; $A913 _NewWindow: NewWindow
        DC.B      $01,$0C                       ; $A914 _DisposWindow: DisposeWindow
        DC.B      $87                           ; $A915 _ShowWindow: ShowWindow
        DC.B      $94                           ; $A916 _HideWindow: HideWindow
        DC.B      $95                           ; $A917 _GetWRefCon: GetWRefCon
        DC.B      $87                           ; $A918 _SetWRefCon: SetWRefCon
        DC.B      $8E                           ; $A919 _GetWTitle: GetWTitle
        DC.B      $8C                           ; $A91A _SetWTitle: SetWTitle
        DC.B      $ED                           ; $A91B _MoveWindow: MoveWindow
        DC.B      $01,$19                       ; $A91C _HiliteWindow: HiliteWindow
        DC.B      $A0                           ; $A91D _SizeWindow: SizeWindow
        DC.B      $DD                           ; $A91E _TrackGoAway: TrackGoAway
        DC.B      $BB                           ; $A91F _SelectWindow: SelectWindow
        DC.B      $98                           ; $A920 _BringToFront: BringToFront
        DC.B      $D1                           ; $A921 _SendBehind: SendBehind
        DC.B      $AB                           ; $A922 _BeginUpDate: BeginUpdate
        DC.B      $A0                           ; $A923 _EndUpDate: EndUpdate
        DC.B      $94                           ; $A924 _FrontWindow: FrontWindow
        DC.B      $95                           ; $A925 _DragWindow: DragWindow
        DC.B      $E7                           ; $A926 _DragTheRgn: DragTheRgn
        DC.B      $01,$07                       ; $A927 _InvalRgn: InvalRgn
        DC.B      $A3                           ; $A928 _InvalRect: InvalRect
        DC.B      $8F                           ; $A929 _ValidRgn: ValidRgn
        DC.B      $82                           ; $A92A _ValidRect: ValidRect
        DC.B      $82                           ; $A92B _GrowWindow: GrowWindow
        DC.B      $00,$95                       ; $A92C _FindWindow: FindWindow
        DC.B      $7A,$02                       ; $A92D _CloseWindow: CloseWindow
        DC.B      $00,$98                       ; $A92E _SetWindowPic: SetWindowPic
        DC.B      $83                           ; $A92F _GetWindowPic: GetWindowPic
        DC.B      $06,$A5                       ; $A930 _InitMenus: InitMenus
        DC.B      $07,$00                       ; $A931 _NewMenu: NewMenu
        DC.B      $7D,$AA                       ; $A932 _DisposMenu: DisposeMenu
        DC.B      $02,$7F                       ; $A933 _AppendMenu: AppendMenu
        DC.B      $79,$65                       ; $A934 _ClearMenuBar: ClearMenuBar
        DC.B      $93                           ; $A935 _InsertMenu: InsertMenu
        DC.B      $FE                           ; $A936 _DeleteMenu: DeleteMenu
        DC.B      $F5                           ; $A937 _DrawMenuBar: DrawMenuBar
        DC.B      $88                           ; $A938 _HiliteMenu: HiliteMenu
        DC.B      $A4                           ; $A939 _EnableItem: EnableItem
        DC.B      $91                           ; $A93A _DisableItem: DisableItem
        DC.B      $02,$B3                       ; $A93B _GetMenuBar: GetMenuBar
        DC.B      $8E                           ; $A93C _SetMenuBar: SetMenuBar
        DC.B      $7D,$66                       ; $A93D _MenuSelect: MenuSelect
        DC.B      $04,$3B                       ; $A93E _MenuKey: MenuKey
        DC.B      $7F,$10                       ; $A93F _GetItmIcon: GetItemIcon
        DC.B      $82                           ; $A940 _SetItmIcon: SetItemIcon
        DC.B      $82                           ; $A941 _GetItmStyle: GetItemStyle
        DC.B      $82                           ; $A942 _SetItmStyle: SetItemStyle
        DC.B      $82                           ; $A943 _GetItmMark: GetItemMark
        DC.B      $82                           ; $A944 _SetItmMark: SetItemMark
        DC.B      $82                           ; $A945 _CheckItem: CheckItem
        DC.B      $01,$7C                       ; $A946 _GetItem: GetItem
        DC.B      $01,$52                       ; $A947 _SetItem: SETITEM
        DC.B      $7E,$C8                       ; $A948 _CalcMenuSize: CalcMenuSize
        DC.B      $01,$04                       ; $A949 _GetMHandle: GETMHANDLE
        DC.B      $D7                           ; $A94A _SetMFlash: SETMENUFLASH
        DC.B      $00,$C6                       ; $A94B _PlotIcon: PlotIcon
        DC.B      $7B,$B5                       ; $A94C _FlashMenuBar: FlashMenuBar
        DC.B      $03,$8A                       ; $A94D _AddResMenu: AddResMenu
        DC.B      $FF                           ; $A94E _PinRect: PinRect
        DC.B      0,(PinRect-MYFIRSTPROC)>>16,(PinRect-MYFIRSTPROC)>>8&$FF,(PinRect-MYFIRSTPROC)&$FF
        DC.B      $FF                           ; $A94F _DeltaPoint: DeltaPoint
        DC.B      0,(DeltaPoint-MYFIRSTPROC)>>16,(DeltaPoint-MYFIRSTPROC)>>8&$FF,(DeltaPoint-MYFIRSTPROC)&$FF
        DC.B      $0F,$4F                       ; $A950 _CountMItems: CountMItems
        DC.B      $7F,$51                       ; $A951 _InsertResMenu: InsrtResMenu
        DC.B      $7F,$B4                       ; $A952 _DelMenuItem: DELMENUITEM
        DC.B      $03,$D4                       ; $A953 _UpdtControl: UpdtControls
        DC.B      $7D,$53                       ; $A954 _NewControl: NewControl
        DC.B      $00,$C4                       ; $A955 _DisposControl: DisposeControl
        DC.B      $9F                           ; $A956 _KillControls: KillControls
        DC.B      $91                           ; $A957 _ShowControl: ShowControl
        DC.B      $8F                           ; $A958 _HideControl: HIDECONTROL
        DC.B      $8A                           ; $A959 _MoveControl: MoveControl
        DC.B      $9F                           ; $A95A _GetCRefCon: GetCRefCon
        DC.B      $87                           ; $A95B _SetCRefCon: SetCRefCon
        DC.B      $8C                           ; $A95C _SizeControl: SizeControl
        DC.B      $94                           ; $A95D _HiliteControl: HiliteControl
        DC.B      $96                           ; $A95E _GetCTitle: GetCTitle
        DC.B      $8C                           ; $A95F _SetCTitle: SetCTitle
        DC.B      $A1                           ; $A960 _GetCtlValue: GetCtlValue
        DC.B      $87                           ; $A961 _GetMinCtl: GetCtlMin
        DC.B      $82                           ; $A962 _GetMaxCtl: GetCtlMax
        DC.B      $82                           ; $A963 _SetCtlValue: SetCtlValue
        DC.B      $A1                           ; $A964 _SetMinCtl: SetCtlMin
        DC.B      $82                           ; $A965 _SetMaxCtl: SetCtlMax
        DC.B      $82                           ; $A966 _TestControl: TestControl
        DC.B      $97                           ; $A967 _DragControl: DragControl
        DC.B      $D9                           ; $A968 _TrackControl: TrackControl
        DC.B      $00,$7F                       ; $A969 _DrawControls: DrawControls
        DC.B      $7E,$86                       ; $A96A _GetCtlAction: GetCtlAction
        DC.B      $82                           ; $A96B _SetCtlAction: SetCtlAction
        DC.B      $01,$BC                       ; $A96C _FindControl: FindControl
        DC.B      $7D,$F3                       ; $A96D _Draw1Control: DRAWONECONTROL
        DC.B      $FF                           ; $A96E _Dequeue: Dequeue
        DC.B      0,(Dequeue-MYFIRSTPROC)>>16,(Dequeue-MYFIRSTPROC)>>8&$FF,(Dequeue-MYFIRSTPROC)&$FF
        DC.B      $7F,$ED                       ; $A96F _Enqueue: Enqueue
        DC.B      $FF                           ; $A970 _GetNextEvent: GetNextEvent
        DC.B      0,(GetNextEvent-MYFIRSTPROC)>>16,(GetNextEvent-MYFIRSTPROC)>>8&$FF,(GetNextEvent-MYFIRSTPROC)&$FF
        DC.B      $7F,$FE                       ; $A971 _EventAvail: EventAvail
        DC.B      $7F,$D2                       ; $A972 _GetMouse: GetMouse
        DC.B      $8B                           ; $A973 _StillDown: StillDown
        DC.B      $7F,$CB                       ; $A974 _Button: Button
        DC.B      $89                           ; $A975 _TickCount: TickCount
        DC.B      $7F,$E9                       ; $A976 _GetKeys: GetKeys
        DC.B      $D7                           ; $A977 _WaitMouseUp: WaitMouseUp
        DC.B      $25,$C3                       ; $A978 _UpdtDialog: UpdtDialog
        DC.B      $00,$8D                       ; $A979 _CouldDialog: CouldDialog
        DC.B      $D2                           ; $A97A _FreeDialog: FreeDialog
        DC.B      $7C,$C4                       ; $A97B _InitDialogs: InitDialogs
        DC.B      $01,$10                       ; $A97C _GetNewDialog: GetNewDialog
        DC.B      $C3                           ; $A97D _NewDialog: NewDialog
        DC.B      $02,$B4                       ; $A97E _SelIText: SelIText
        DC.B      $7D,$B5                       ; $A97F _IsDialogEvent: IsDialogEvent
        DC.B      $9E                           ; $A980 _DialogSelect: DialogSelect
        DC.B      $F6                           ; $A981 _DrawDialog: DrawDialog
        DC.B      $9C                           ; $A982 _CloseDialog: CloseDialog
        DC.B      $CE                           ; $A983 _DisposDialog: DisposDialog
        DC.B      $01,$E4                       ; $A984 _FindDItem: FindDItem
        DC.B      $7B,$C3                       ; $A985 _Alert: Alert
        DC.B      $7F,$FA                       ; $A986 _StopAlert: StopAlert
        DC.B      $82                           ; $A987 _NoteAlert: NoteAlert
        DC.B      $82                           ; $A988 _CautionAlert: CautionAlert
        DC.B      $02,$92                       ; $A989 _CouldAlert: CouldAlert
        DC.B      $D2                           ; $A98A _FreeAlert: FreeAlert
        DC.B      $AA                           ; $A98B _ParamText: ParamText
        DC.B      $92                           ; $A98C _ErrorSound: ErrorSound
        DC.B      $84                           ; $A98D _GetDItem: GetDItem
        DC.B      $A3                           ; $A98E _SetDItem: SetDItem
        DC.B      $AC                           ; $A98F _SetIText: SetIText
        DC.B      $7F,$F0                       ; $A990 _GetIText: GetIText
        DC.B      $7E,$39                       ; $A991 _ModalDialog: ModalDialog
        DC.B      $7B,$AE                       ; $A992 _DetachResource: DetachResource
        DC.B      $DC                           ; $A993 _SetResPurge: SetResPurge
        DC.B      $95                           ; $A994 _CurResFile: CurResFile
        DC.B      $77,$26                       ; $A995 _InitResources: InitResources
        DC.B      $01,$C0                       ; $A996 _RsrcZoneInit: RsrcZoneInit
        DC.B      $F8                           ; $A997 _OpenResFile: OpenResFile
        DC.B      $A2                           ; $A998 _UseResFile: UseResFile
        DC.B      $E6                           ; $A999 _UpdateResFile: UpdateResFile
        DC.B      $01,$70                       ; $A99A _CloseResFile: CloseResFile
        DC.B      $04,$A5                       ; $A99B _SetResLoad: SetResLoad
        DC.B      $7B,$AD                       ; $A99C _CountResources: CountResources
        DC.B      $95                           ; $A99D _GetIndResource: GetIndResource
        DC.B      $CE                           ; $A99E _CountTypes: CountTypes
        DC.B      $A5                           ; $A99F _GetIndType: GetIndType
        DC.B      $B2                           ; $A9A0 _GetResource: GetResource
        DC.B      $A2                           ; $A9A1 _GetNamedResource: GetNamedResource
        DC.B      $02,$D7                       ; $A9A2 _LoadResource: LoadResource
        DC.B      $9F                           ; $A9A3 _ReleaseResource: ReleaseResource
        DC.B      $DC                           ; $A9A4 _HomeResFile: HomeResFile
        DC.B      $01,$D4                       ; $A9A5 _SizeRsrc: SizeResource
        DC.B      $7E,$6B                       ; $A9A6 _GetResAttrs: GetResAttrs
        DC.B      $8A                           ; $A9A7 _SetResAttrs: SetResAttrs
        DC.B      $99                           ; $A9A8 _GetResInfo: GetResInfo
        DC.B      $A3                           ; $A9A9 _SetResInfo: SetResInfo
        DC.B      $7F,$40                       ; $A9AA _ChangedResource: ChangedResource
        DC.B      $00,$E5                       ; $A9AB _AddResource: AddResource
        DC.B      $7F,$88                       ; $A9AC _AddReference: AddReference
        DC.B      $00,$E4                       ; $A9AD _RmveResource: RmveResource
        DC.B      $7F,$24                       ; $A9AE _RmveReference: RmveReference
        DC.B      $7F,$F4                       ; $A9AF _ResError: ResError
        DC.B      $7F,$B5                       ; $A9B0 _WriteResource: WriteResource
        DC.B      $79,$80                       ; $A9B1 _CreateResFile: CreateResFile
        DC.B      $14,$5B                       ; $A9B2 _SystemEvent: SystemEvent
        DC.B      $EB                           ; $A9B3 _SystemClick: SystemClick
        DC.B      $EA                           ; $A9B4 _SystemTask: SystemTask
        DC.B      $BE                           ; $A9B5 _SystemMenu: SystemMenu
        DC.B      $BB                           ; $A9B6 _OpenDeskAcc: OpenDeskAcc
        DC.B      $A7                           ; $A9B7 _CloseDeskAcc: CloseDeskAcc
        DC.B      $8D                           ; $A9B8 _GetPattern: GetPattern
        DC.B      $8D                           ; $A9B9 _GetCursor: GetCursor
        DC.B      $84                           ; $A9BA _GetString: GetString
        DC.B      $84                           ; $A9BB _GetIcon: GetIcon
        DC.B      $84                           ; $A9BC _GetPicture: GetPicture
        DC.B      $8A                           ; $A9BD _GetNewWindow: GetNewWindow
        DC.B      $D4                           ; $A9BE _GetNewControl: GetNewControl
        DC.B      $C1                           ; $A9BF _GetRMenu: GetMenu
        DC.B      $D9                           ; $A9C0 _GetNewMBar: GetNewMBar
        DC.B      $6C,$1C                       ; $A9C1 _UniqueID: UniqueID
        DC.B      $12,$88                       ; $A9C2 _SysEdit: SystemEdit
        DC.B      $FF                           ; $A9C3 _KeyTrans: KeyTrans
        DC.B      0,(KeyTrans-MYFIRSTPROC)>>16,(KeyTrans-MYFIRSTPROC)>>8&$FF,(KeyTrans-MYFIRSTPROC)&$FF
        DC.B      $FF                           ; $A9C4 _OpenRFPerm: OpenRFPerm
        DC.B      0,(OpenRFPerm-MYFIRSTPROC)>>16,(OpenRFPerm-MYFIRSTPROC)>>8&$FF,(OpenRFPerm-MYFIRSTPROC)&$FF
        DC.B      $08,$4F                       ; $A9C5 _RsrcMapEntry: RsrcMapEntry
        DC.B      $FF                           ; $A9C6 _Secs2Date: Secs2Date
        DC.B      0,(Secs2Date-MYFIRSTPROC)>>16,(Secs2Date-MYFIRSTPROC)>>8&$FF,(Secs2Date-MYFIRSTPROC)&$FF
        DC.B      $BC                           ; $A9C7 _Date2Secs: Date2Secs
        DC.B      $FF                           ; $A9C8 _SysBeep: SystemBeep
        DC.B      0,(SystemBeep-MYFIRSTPROC)>>16,(SystemBeep-MYFIRSTPROC)>>8&$FF,(SystemBeep-MYFIRSTPROC)&$FF
        DC.B      $61,$AB                       ; $A9C9 _SysError: SystemError
        DC.B      $7F,$19                       ; $A9CA _PutIcon: PutIcon
        DC.B      $FF                           ; $A9CB _TEGetText: TEGetText
        DC.B      0,(TEGetText-MYFIRSTPROC)>>16,(TEGetText-MYFIRSTPROC)>>8&$FF,(TEGetText-MYFIRSTPROC)&$FF
        DC.B      $86                           ; $A9CC _TEInit: TEInit
        DC.B      $93                           ; $A9CD _TEDispose: TEDispose
        DC.B      $9E                           ; $A9CE _TextBox: TextBox
        DC.B      $E5                           ; $A9CF _TESetText: TESetText
        DC.B      $00,$88                       ; $A9D0 _TECalText: TECalText
        DC.B      $B2                           ; $A9D1 _TESetSelect: TESetSelect
        DC.B      $96                           ; $A9D2 _TENew: TENew
        DC.B      $00,$A3                       ; $A9D3 _TEUpdate: TEUpdate
        DC.B      $97                           ; $A9D4 _TEClick: TEClick
        DC.B      $04,$C2                       ; $A9D5 _TECopy: TECopy
        DC.B      $EB                           ; $A9D6 _TECut: TECut
        DC.B      $88                           ; $A9D7 _TEDelete: TEDELETE
        DC.B      $03,$03                       ; $A9D8 _TEActivate: TEActivate
        DC.B      $91                           ; $A9D9 _TEDeactivate: TEDeactivate
        DC.B      $8B                           ; $A9DA _TEIdle: TEIdle
        DC.B      $94                           ; $A9DB _TEPaste: TEPASTE
        DC.B      $01,$91                       ; $A9DC _TEKey: TEKey
        DC.B      $00,$88                       ; $A9DD _TEScroll: TEScroll
        DC.B      $7F,$61                       ; $A9DE _TEInsert: TEInsert
        DC.B      $00,$8C                       ; $A9DF _TESetJust: TESetJust
        DC.B      $6D,$57                       ; $A9E0 _Munger: Munger
        DC.B      $00,$B2                       ; $A9E1 _HandToHand: HandToHand
        DC.B      $94                           ; $A9E2 _PtrToXHand: PtrToXHand
        DC.B      $84                           ; $A9E3 _PtrToHand: PtrToHand
        DC.B      $8D                           ; $A9E4 _HandAndHand: HandAndHand
        DC.B      $FF                           ; $A9E5 _InitPack: InitPack
        DC.B      0,(InitPack-MYFIRSTPROC)>>16,(InitPack-MYFIRSTPROC)>>8&$FF,(InitPack-MYFIRSTPROC)&$FF
        DC.B      $91                           ; $A9E6 _InitAllPacks: InitAllPacks
        DC.B      $E2                           ; $A9E7 _Pack0: Pack0
        DC.B      $81                           ; $A9E8 _Pack1: Pack1
        DC.B      $81                           ; $A9E9 _Pack2: Pack2
        DC.B      $81                           ; $A9EA _Pack3: Pack3
        DC.B      $7F,$AD                       ; $A9EB _FP68K: PACK4
        DC.B      $91                           ; $A9EC _Elems68K: PACK5
        DC.B      $C5                           ; $A9ED _Pack6: Pack6
        DC.B      $81                           ; $A9EE _DECSTR68K: Pack7
        DC.B      $FF                           ; $A9EF _PtrAndHand: PtrAndHand
        DC.B      0,(PtrAndHand-MYFIRSTPROC)>>16,(PtrAndHand-MYFIRSTPROC)>>8&$FF,(PtrAndHand-MYFIRSTPROC)&$FF
        DC.B      $44,$41                       ; $A9F0 _LoadSeg: LoadSeg
        DC.B      $CA                           ; $A9F1 _UnLoadSeg: UnloadSeg
        DC.B      $CD                           ; $A9F2 _Launch: LAUNCH
        DC.B      $7F,$FD                       ; $A9F3 _Chain: Chain
        DC.B      $00,$A8                       ; $A9F4 _ExitToShell: ExitToShell
        DC.B      $B4                           ; $A9F5 _GetAppParms: GetAppParms
        DC.B      $28,$A0                       ; $A9F6 _GetResFileAttrs: GetResFileAttrs
        DC.B      $86                           ; $A9F7 _SetResFileAttrs: SetResFileAttrs
        DC.B      $11,$B1                       ; $A9F8 _MethodDispatch: MethodDispatch
        DC.B      $15,$62                       ; $A9F9 _InfoScrap: InfoScrap
        DC.B      $BD                           ; $A9FA _UnlodeScrap: UnloadScrap
        DC.B      $9B                           ; $A9FB _LodeScrap: LoadScrap
        DC.B      $9A                           ; $A9FC _ZeroScrap: ZeroScrap
        DC.B      $A6                           ; $A9FD _GetScrap: GetScrap
        DC.B      $B8                           ; $A9FE _PutScrap: PutScrap
        DC.B      $80                           ; $A9FF _Debugger: no routine
        ; The Toolbox traps from $AA00.
        DC.B      $38,$E5                       ; $AA00 _OpenCPort: OPENCPORT
        DC.B      $9B                           ; $AA01 _InitCPort: INITCPORT
        DC.B      $DC                           ; $AA02: CLOSECPORT
        DC.B      $00,$8F                       ; $AA03 _NewPixMap: NEWPIXMAP
        DC.B      $88                           ; $AA04 _DisposPixMap: DISPOSPIXMAP
        DC.B      $A5                           ; $AA05 _CopyPixMap: COPYPIXMAP
        DC.B      $7F,$76                       ; $AA06 _SetPortPix: SETCPORTPIX
        DC.B      $01,$F0                       ; $AA07 _NewPixPat: NEWPIXPAT
        DC.B      $B4                           ; $AA08 _DisposPixPat: DISPOSPIXPAT
        DC.B      $00,$8A                       ; $AA09 _CopyPixPat: COPYPIXPAT
        DC.B      $7F,$C5                       ; $AA0A _PenPixPat: PENPIXPAT
        DC.B      $86                           ; $AA0B _BackPixPat: BACKPIXPAT
        DC.B      $7E,$F2                       ; $AA0C _GetPixPat: GETPIXPAT
        DC.B      $04,$EB                       ; $AA0D _MakeRGBPat: MAKERGBPAT
        DC.B      $6E,$38                       ; $AA0E _FillCRect: FILLCRECT
        DC.B      $3E,$4B                       ; $AA0F _FillCOval: FILLCOVAL
        DC.B      $61,$93                       ; $AA10 _FillCRoundRect: FILLCROUNDRECT
        DC.B      $1E,$DF                       ; $AA11 _FillCArc: FILLCARC
        DC.B      $73,$2A                       ; $AA12 _FillCRgn: FILLCRGN
        DC.B      $6E,$77                       ; $AA13 _FillCPoly: FILLCPOLY
        DC.B      $21,$C0                       ; $AA14 _RGBForeColor: RGBForeColor
        DC.B      $B8                           ; $AA15 _RGBBackColor: RGBBACKCOLOR
        DC.B      $4A,$44                       ; $AA16 _SetCPixel: SETCPIXEL
        DC.B      $77,$8F                       ; $AA17 _GetCPixel: GETCPIXEL
        DC.B      $07,$53                       ; $AA18 _GetCTable: GETCTABLE
        DC.B      $36,$DD                       ; $AA19 _GetForeColor: GetForeColor
        DC.B      $A1                           ; $AA1A _GetBackColor: GETBACKCOLOR
        DC.B      $4A,$5C                       ; $AA1B _GetCCursor: GETCCURSOR
        DC.B      $75,$04                       ; $AA1C _SetCCursor: SETCCURSOR
        DC.B      $7F,$E2                       ; $AA1D _AllocCursor: ALLOCCURSOR
        DC.B      $10,$66                       ; $AA1E _GetCIcon: GETCICON
        DC.B      $E1                           ; $AA1F _PlotCIcon: PLOTCICON
        DC.B      $01,$02                       ; $AA20 _OpenCPicture: OPENCPICTURE
        DC.B      $79,$41                       ; $AA21 _OpColor: OPCOLOR
        DC.B      $7F,$FE                       ; $AA22 _HiliteColor: HILITECOLOR
        DC.B      $57,$32                       ; $AA23 _CharExtra: CHAREXTRA
        DC.B      $27,$B2                       ; $AA24 _DisposCTable: DISPOSCTABLE
        DC.B      $07,$22                       ; $AA25 _DisposCIcon: DISPOSCICON
        DC.B      $7A,$CC                       ; $AA26 _DisposCCursor: DISPOSCCURSOR
        DC.B      $52,$F9                       ; $AA27 _GetMaxDevice: GETMAXDEVICE
        DC.B      $2B,$1D                       ; $AA28 _GetCTSeed: GETCTSEED
        DC.B      $54,$BB                       ; $AA29 _GetDeviceList: GETDEVICELIST
        DC.B      $84                           ; $AA2A _GetMainDevice: GETMAINDEVICE
        DC.B      $84                           ; $AA2B _GetNextDevice: GETNEXTDEVICE
        DC.B      $86                           ; $AA2C _TestDeviceAttribute: TESTDEVICEATTRIBUTE
        DC.B      $8B                           ; $AA2D _SetDeviceAttribute: SETDEVICEATTRIBUTE
        DC.B      $7D,$02                       ; $AA2E _InitGDevice: INITGDEVICE
        DC.B      $7F,$8F                       ; $AA2F _NewGDevice: NEWGDEVICE
        DC.B      $CD                           ; $AA30 _DisposGDevice: DISPOSGDEVICE
        DC.B      $03,$05                       ; $AA31 _SetGDevice: SETGDEVICE
        DC.B      $7F,$FC                       ; $AA32 _GetGDevice: GETGDEVICE
        DC.B      $FF                           ; $AA33 _Color2Index: COLOR2INDEX
        DC.B      0,(COLOR2INDEX-MYFIRSTPROC)>>16,(COLOR2INDEX-MYFIRSTPROC)>>8&$FF,(COLOR2INDEX-MYFIRSTPROC)&$FF
        DC.B      $BC                           ; $AA34 _Index2Color: INDEX2COLOR
        DC.B      $9E                           ; $AA35 _InvertColor: INVERTCOLOR
        DC.B      $00,$80                       ; $AA36 _RealColor: REALCOLOR
        DC.B      $02,$2A                       ; $AA37 _GetSubTable: GETSUBTABLE
        DC.B      $7A,$DF                       ; $AA38 _UpdatePixMap: UPDATEPIXMAP
        DC.B      $81                           ; $AA39 _MakeITable: MAKEITABLE
        DC.B      $04,$C6                       ; $AA3A _AddSearch: ADDSEARCH
        DC.B      $99                           ; $AA3B _AddComp: ADDCOMP
        DC.B      $7F,$DF                       ; $AA3C _SetClientID: SETCLIENTID
        DC.B      $7F,$C4                       ; $AA3D _ProtectEntry: PROTECTENTRY
        DC.B      $A9                           ; $AA3E _ReserveEntry: RESERVEENTRY
        DC.B      $7E,$85                       ; $AA3F _SetEntries: SETENTRIES
        DC.B      $02,$4A                       ; $AA40 _QDError: QDERROR
        DC.B      $FF                           ; $AA41 _SetWinColor: SetWinColor
        DC.B      0,(SetWinColor-MYFIRSTPROC)>>16,(SetWinColor-MYFIRSTPROC)>>8&$FF,(SetWinColor-MYFIRSTPROC)&$FF
        DC.B      $00,$9F                       ; $AA42 _GetAuxWin: GetAuxWin
        DC.B      $7F,$8D                       ; $AA43 _SetCtlColor: SetCtlColor
        DC.B      $F6                           ; $AA44 _GetAuxCtl: GetAuxCtl
        DC.B      $78,$36                       ; $AA45 _NewCWindow: NEWCWINDOW
        DC.B      $2C,$6E                       ; $AA46 _GetNewCWindow: GETNEWCWINDOW
        DC.B      $5A,$9D                       ; $AA47 _SetDeskCPat: SETDESKCPAT
        DC.B      $77,$C1                       ; $AA48 _GetCWMgrPort: GetCWMgrPort
        DC.B      $FF                           ; $AA49 _SaveEntries: SAVEENTRIES
        DC.B      0,(SAVEENTRIES-MYFIRSTPROC)>>16,(SAVEENTRIES-MYFIRSTPROC)>>8&$FF,(SAVEENTRIES-MYFIRSTPROC)&$FF
        DC.B      $7F,$88                       ; $AA4A _RestoreEntries: RESTOREENTRIES
        DC.B      $FF                           ; $AA4B _NewCDialog: NEWCDIALOG
        DC.B      0,(NEWCDIALOG-MYFIRSTPROC)>>16,(NEWCDIALOG-MYFIRSTPROC)>>8&$FF,(NEWCDIALOG-MYFIRSTPROC)&$FF
        DC.B      $FF                           ; $AA4C _DelSearch: DELSEARCH
        DC.B      0,(DELSEARCH-MYFIRSTPROC)>>16,(DELSEARCH-MYFIRSTPROC)>>8&$FF,(DELSEARCH-MYFIRSTPROC)&$FF
        DC.B      $96                           ; $AA4D _DelComp: DELCOMP
        DC.B      $45,$15                       ; $AA4E _SetStdCProcs: SETSTDCPROCS
        DC.B      $80                           ; $AA4F _CalcCMask: no routine
        DC.B      $80                           ; $AA50 _SeedCFill: no routine
        DC.B      $80                           ; $AA51 _CopyDeepMask: no routine
        DC.B      $80                           ; $AA52 _HighLevelFSDispatch: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AA53 to $AA5A: no routine
        DC.B      $80,$80,$80,$80,$80           ; $AA5B to $AA5F: no routine
        DC.B      $FF                           ; $AA60 _DelMCEntries: DELMCENTRIES
        DC.B      0,(DELMCENTRIES-MYFIRSTPROC)>>16,(DELMCENTRIES-MYFIRSTPROC)>>8&$FF,(DELMCENTRIES-MYFIRSTPROC)&$FF
        DC.B      $03,$3A                       ; $AA61 _GetMCInfo: GETMCINFO
        DC.B      $92                           ; $AA62 _SetMCInfo: SETMCINFO
        DC.B      $9A                           ; $AA63 _DispMCInfo: DISPMCINFO
        DC.B      $01,$66                       ; $AA64 _GetMCEntry: GETMCENTRY
        DC.B      $7F,$43                       ; $AA65 _SetMCEntries: SETMCENTRIES
        DC.B      $7F,$21                       ; $AA66 _MenuChoice: MENUCHOICE
        DC.B      $80                           ; $AA67 _ModalDialogMenuSetup: no routine
        DC.B      $80                           ; $AA68 _DialogDispatch: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AA69 to $AA70: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AA71 to $AA78: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AA79 to $AA80: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AA81 to $AA88: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80   ; $AA89 to $AA8F: no routine
        DC.B      $80                           ; $AA90 _InitPalettes: no routine
        DC.B      $80                           ; $AA91 _NewPalette: no routine
        DC.B      $80                           ; $AA92 _GetNewPalette: no routine
        DC.B      $80                           ; $AA93 _DisposePalette: no routine
        DC.B      $80                           ; $AA94 _ActivatePalette: no routine
        DC.B      $80                           ; $AA95 _SetPalette: no routine
        DC.B      $80                           ; $AA96 _GetPalette: no routine
        DC.B      $80                           ; $AA97 _PmForeColor: no routine
        DC.B      $80                           ; $AA98 _PmBackColor: no routine
        DC.B      $80                           ; $AA99 _AnimateEntry: no routine
        DC.B      $80                           ; $AA9A _AnimatePalette: no routine
        DC.B      $80                           ; $AA9B _GetEntryColor: no routine
        DC.B      $80                           ; $AA9C _SetEntryColor: no routine
        DC.B      $80                           ; $AA9D _GetEntryUsage: no routine
        DC.B      $80                           ; $AA9E _SetEntryUsage: no routine
        DC.B      $80                           ; $AA9F _CTab2Palette: no routine
        DC.B      $80                           ; $AAA0 _Palette2CTab: no routine
        DC.B      $80                           ; $AAA1 _CopyPalette: no routine
        DC.B      $80                           ; $AAA2 _PaletteDispatch: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AAA3 to $AAAA: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AAAB to $AAB2: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AAB3 to $AABA: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AABB to $AAC2: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AAC3 to $AACA: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AACB to $AAD2: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AAD3 to $AADA: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AADB to $AAE2: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AAE3 to $AAEA: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AAEB to $AAF2: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AAF3 to $AAFA: no routine
        DC.B      $80,$80,$80,$80,$80           ; $AAFB to $AAFF: no routine
        DC.B      $FF                           ; $AB00: BitBlt
        DC.B      0,(BitBlt-MYFIRSTPROC)>>16,(BitBlt-MYFIRSTPROC)>>8&$FF,(BitBlt-MYFIRSTPROC)&$FF
        DC.B      $1A,$22                       ; $AB01: BITSTOMAP
        DC.B      $01,$52                       ; $AB02: BITSTOPIX
        DC.B      $80                           ; $AB03: no routine
        DC.B      $76,$CC                       ; $AB04: ColorMap
        DC.B      $05,$5B                       ; $AB05: COPYHANDLE
        DC.B      $36,$E8                       ; $AB06: CullPoints
        DC.B      $80,$80                       ; $AB07 to $AB08: no routine
        DC.B      $62,$37                       ; $AB09: DrawArc
        DC.B      $55,$88                       ; $AB0A: DrawLine
        DC.B      $0D,$F4                       ; $AB0B: DrawSlab
        DC.B      $03,$5B                       ; $AB0C: FastSlabMode
        DC.B      $2D,$04                       ; $AB0D: GETSEEK
        DC.B      $5B,$5D                       ; $AB0E: MAKESCALETBL
        DC.B      $80,$80                       ; $AB0F to $AB10: no routine
        DC.B      $7D,$B3                       ; $AB11: OLDPATTONEW
        DC.B      $38,$58                       ; $AB12: PackRgn
        DC.B      $49,$5B                       ; $AB13: PATCONVERT
        DC.B      $01,$28                       ; $AB14: PATDITHER
        DC.B      $7D,$68                       ; $AB15: PatExpand
        DC.B      $71,$44                       ; $AB16: PINIT
        DC.B      $0A,$F5                       ; $AB17: PORTTOMAP
        DC.B      $75,$16                       ; $AB18: PushVerb
        DC.B      $65,$89                       ; $AB19: PutLine
        DC.B      $FF                           ; $AB1A: PutOval
        DC.B      0,(PutOval-MYFIRSTPROC)>>16,(PutOval-MYFIRSTPROC)>>8&$FF,(PutOval-MYFIRSTPROC)&$FF
        DC.B      $79,$42                       ; $AB1B: PutRgn
        DC.B      $80                           ; $AB1C: no routine
        DC.B      $80                           ; $AB1D _QDExtensions: no routine
        DC.B      $80                           ; $AB1E: no routine
        DC.B      $FF                           ; $AB1F: RgnBlt
        DC.B      0,(RgnBlt-MYFIRSTPROC)>>16,(RgnBlt-MYFIRSTPROC)>>8&$FF,(RgnBlt-MYFIRSTPROC)&$FF
        DC.B      $FF                           ; $AB20: RgnOp
        DC.B      0,(RgnOp-MYFIRSTPROC)>>16,(RgnOp-MYFIRSTPROC)>>8&$FF,(RgnOp-MYFIRSTPROC)&$FF
        DC.B      $FF                           ; $AB21: RSect
        DC.B      0,(RSect-MYFIRSTPROC)>>16,(RSect-MYFIRSTPROC)>>8&$FF,(RSect-MYFIRSTPROC)&$FF
        DC.B      $2F,$FC                       ; $AB22: SeekRgn
        DC.B      $5C,$CA                       ; $AB23: SETFILLPAT
        DC.B      $1E,$0A                       ; $AB24: SETUPSTRETCH
        DC.B      $5B,$F7                       ; $AB25: SlabMode
        DC.B      $37,$0C                       ; $AB26: SortPoints
        DC.B      $66,$9C                       ; $AB27: StretchBits
        DC.B      $59,$7A                       ; $AB28: STDDEVLOOP
        DC.B      $35,$B9                       ; $AB29: TrimRect
        DC.B      $50,$09                       ; $AB2A: XorSlab
        DC.B      $80,$80,$80,$80,$80           ; $AB2B to $AB2F: no routine
        DC.B      $6E,$0C                       ; $AB30: BMAIN0
        DC.B      $AB                           ; $AB31: BMAIN1
        DC.B      $8E                           ; $AB32: BMAIN2
        DC.B      $8E                           ; $AB33: BMAIN3
        DC.B      $DE                           ; $AB34: BSETUP8
        DC.B      $B8                           ; $AB35: BMAIN9
        DC.B      $8D                           ; $AB36: BSETUP10
        DC.B      $AE                           ; $AB37: BMAIN11
        DC.B      $A9                           ; $AB38: BXMAIN8
        DC.B      $90                           ; $AB39: BXMAIN9
        DC.B      $91                           ; $AB3A: BXMAIN10
        DC.B      $8C                           ; $AB3B: BXMAIN11
        DC.B      $7E,$E8                       ; $AB3C: BCMAIN0
        DC.B      $96                           ; $AB3D: BCMAIN1
        DC.B      $02,$F7                       ; $AB3E: BHILITE
        DC.B      $7D,$1B                       ; $AB3F: BCMAIN3
        DC.B      $7F,$81                       ; $AB40: BEND0
        DC.B      $AB                           ; $AB41: BEND1
        DC.B      $8E                           ; $AB42: BEND2
        DC.B      $8E                           ; $AB43: BEND3
        DC.B      $C9                           ; $AB44: BLONG8
        DC.B      $CD                           ; $AB45: BEND9
        DC.B      $9C                           ; $AB46: BEND10
        DC.B      $9F                           ; $AB47: BEND11
        DC.B      $8E                           ; $AB48: BXLONG8
        DC.B      $AB                           ; $AB49: BXEND9
        DC.B      $91                           ; $AB4A: BXEND10
        DC.B      $8C                           ; $AB4B: BXEND11
        DC.B      $7E,$E8                       ; $AB4C: BCEND0
        DC.B      $96                           ; $AB4D: BCEND1
        DC.B      $03,$40                       ; $AB4E: BSLOHILITE
        DC.B      $7C,$D2                       ; $AB4F: BCEND3
        DC.B      $02,$99                       ; $AB50: BAVG
        DC.B      $7E,$A3                       ; $AB51: BADDPIN
        DC.B      $7F,$C5                       ; $AB52: BADDOVER
        DC.B      $00,$C4                       ; $AB53: BSUBPIN
        DC.B      $01,$9A                       ; $AB54: BTRANSPARENT
        DC.B      $7E,$B4                       ; $AB55: BMAX
        DC.B      $7F,$77                       ; $AB56: BSUBOVER
        DC.B      $00,$CC                       ; $AB57: BMIN
        DC.B      $7D,$1B                       ; $AB58: BSETUP0
        DC.B      $7F,$EA                       ; $AB59: BLEFT0
        DC.B      $09,$A8                       ; $AB5A: RMASK0
        DC.B      $90                           ; $AB5B: RMASK1
        DC.B      $8C                           ; $AB5C: RMASK2
        DC.B      $8C                           ; $AB5D: RMASK3
        DC.B      $C2                           ; $AB5E: RMASK8
        DC.B      $8B                           ; $AB5F: RMASK9
        DC.B      $8C                           ; $AB60: RMASK10
        DC.B      $87                           ; $AB61: RMASK11
        DC.B      $8C                           ; $AB62: RXMASK8
        DC.B      $90                           ; $AB63: RXMASK9
        DC.B      $91                           ; $AB64: RXMASK10
        DC.B      $8C                           ; $AB65: RXMASK11
        DC.B      $01,$0D                       ; $AB66: RAVG
        DC.B      $7F,$2A                       ; $AB67: RADDPIN
        DC.B      $7F,$DA                       ; $AB68: RADDOVER
        DC.B      $F6                           ; $AB69: RSUBPIN
        DC.B      $01,$06                       ; $AB6A: RTRANSPARENT
        DC.B      $7F,$24                       ; $AB6B: RMAX
        DC.B      $7F,$B0                       ; $AB6C: RSUBOVER
        DC.B      $FE                           ; $AB6D: RMIN
        DC.B      $7E,$95                       ; $AB6E: RCMASK0
        DC.B      $95                           ; $AB6F: RCMASK1
        DC.B      $01,$E5                       ; $AB70: RSLOWHILITE
        DC.B      $7E,$2B                       ; $AB71: RCMASK3
        DC.B      $01,$AA                       ; $AB72: RHILITE
        DC.B      $2B,$F6                       ; $AB73: STMASK0
        DC.B      $93                           ; $AB74: STMASK1
        DC.B      $90                           ; $AB75: STMASK2
        DC.B      $8A                           ; $AB76: STMASK3
        DC.B      $01,$0A                       ; $AB77: STAVG
        DC.B      $7F,$27                       ; $AB78: STADDPIN
        DC.B      $7F,$DF                       ; $AB79: STADDOVER
        DC.B      $F5                           ; $AB7A: STSUBPIN
        DC.B      $00,$B5                       ; $AB7B: STTRANSPARENT
        DC.B      $7F,$7E                       ; $AB7C: STMAX
        DC.B      $7F,$AC                       ; $AB7D: STSUBOVER
        DC.B      $FD                           ; $AB7E: STMIN
        DC.B      $F5                           ; $AB7F: STHILITE
        DC.B      $59,$46                       ; $AB80: SLMASK8
        DC.B      $8E                           ; $AB81: SLMASK9
        DC.B      $89                           ; $AB82: SLMASK10
        DC.B      $8E                           ; $AB83: SLMASK11
        DC.B      $83                           ; $AB84: SLXMASK8
        DC.B      $9E                           ; $AB85: SLXMASK9
        DC.B      $9F                           ; $AB86: SLXMASK10
        DC.B      $9A                           ; $AB87: SLXMASK11
        DC.B      $01,$A1                       ; $AB88: SLAVG
        DC.B      $7E,$C9                       ; $AB89: SLADDPIN
        DC.B      $7F,$B5                       ; $AB8A: SLADDOVER
        DC.B      $00,$C4                       ; $AB8B: SLSUBPIN
        DC.B      $01,$46                       ; $AB8C: SLTRANSPARENT
        DC.B      $7F,$00                       ; $AB8D: SLMAX
        DC.B      $7F,$86                       ; $AB8E: SLSUBOVER
        DC.B      $00,$B6                       ; $AB8F: SLMIN
        DC.B      $00,$92                       ; $AB90: SLHILITE
        DC.B      $39,$AA                       ; $AB91: ITABMATCH
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AB92 to $AB99: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $AB9A to $ABA1: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $ABA2 to $ABA9: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $ABAA to $ABB1: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $ABB2 to $ABB9: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $ABBA to $ABC1: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80   ; $ABC2 to $ABC8: no routine
        DC.B      $80                           ; $ABC9 _IconDispatch: no routine
        DC.B      $80                           ; $ABCA _DeviceLoop: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $ABCB to $ABD2: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $ABD3 to $ABDA: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $ABDB to $ABE2: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $ABE3 to $ABEA: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $ABEB to $ABF2: no routine
        DC.B      $80,$80,$80,$80,$80           ; $ABF3 to $ABF7: no routine
        DC.B      $52,$36                       ; $ABF8 _StdOpcodeProc: STDOPCODEPROC
        DC.B      $80,$80,$80,$80,$80,$80       ; $ABF9 to $ABFE: no routine
        DC.B      $80                           ; $ABFF _DebugStr: no routine
        ; The OS traps.
        DC.B      $FF                           ; $A000 _Open: OPEN
        DC.B      0,(OPEN-MYFIRSTPROC)>>16,(OPEN-MYFIRSTPROC)>>8&$FF,(OPEN-MYFIRSTPROC)&$FF
        DC.B      $01,$83                       ; $A001 _Close: CLOSE
        DC.B      $B9                           ; $A002 _Read: READ
        DC.B      $C0                           ; $A003 _Write: WRITE
        DC.B      $8A                           ; $A004 _Control: Control
        DC.B      $88                           ; $A005 _Status: Status
        DC.B      $93                           ; $A006 _KillIO: KillIO
        DC.B      $10,$76                       ; $A007 _GetVolInfo: GETVOLINFO
        DC.B      $04,$E2                       ; $A008 _Create: FILECREATE
        DC.B      $01,$15                       ; $A009 _Delete: FILEDELETE
        DC.B      $7E,$06                       ; $A00A _OpenRF: OpenRF
        DC.B      $02,$3A                       ; $A00B _Rename: RENAME
        DC.B      $03,$36                       ; $A00C _GetFileInfo: GETFILEINFO
        DC.B      $7E,$FA                       ; $A00D _SetFileInfo: SETFILEINFO
        DC.B      $76,$5A                       ; $A00E _UnmountVol: UnMountVol
        DC.B      $7B,$FE                       ; $A00F _MountVol: MOUNTVOL
        DC.B      $13,$8A                       ; $A010 _Allocate: FILEALLOC
        DC.B      $7F,$55                       ; $A011 _GetEOF: GetEOF
        DC.B      $00,$C3                       ; $A012 _SetEOF: SETEOF
        DC.B      $70,$84                       ; $A013 _FlushVol: FLUSHVOL
        DC.B      $02,$4D                       ; $A014 _GetVol: GetVol
        DC.B      $A4                           ; $A015 _SetVol: SETVOL
        DC.B      $77,$98                       ; $A016 _FInitQueue: FInitQueue
        DC.B      $05,$69                       ; $A017 _Eject: EJECT
        DC.B      $0D,$30                       ; $A018 _GetFPos: GetFPos
        DC.B      $1D,$98                       ; $A019 _InitZone: InitZone
        DC.B      $CD                           ; $A01A _GetZone: GetZone
        DC.B      $83                           ; $A01B _SetZone: SetZone
        DC.B      $B5                           ; $A01C _FreeMem: FreeMem
        DC.B      $94                           ; $A01D _MaxMem: MaxMem
        DC.B      $DD                           ; $A01E _NewPtr: NEWPTR
        DC.B      $8E                           ; $A01F _DisposPtr: DisposePtr
        DC.B      $90                           ; $A020 _SetPtrSize: SetPtrSize
        DC.B      $7F,$FB                       ; $A021 _GetPtrSize: GetPtrSize
        DC.B      $A3                           ; $A022 _NewHandle: NwHandle
        DC.B      $91                           ; $A023 _DisposHandle: DsposeHandle
        DC.B      $96                           ; $A024 _SetHandleSize: SetHandleSize
        DC.B      $7F,$FA                       ; $A025 _GetHandleSize: GetHandleSize
        DC.B      $8F                           ; $A026 _HandleZone: HandleZone
        DC.B      $AE                           ; $A027 _ReallocHandle: ReallocHandle
        DC.B      $7F,$D6                       ; $A028 _RecoverHandle: RECOVERHANDLE
        DC.B      $CE                           ; $A029 _HLock: HLOCK
        DC.B      $85                           ; $A02A _HUnlock: HUnlock
        DC.B      $7F,$CF                       ; $A02B _EmptyHandle: EmptyHandle
        DC.B      $7D,$E3                       ; $A02C _InitApplZone: InitApplZone
        DC.B      $01,$4D                       ; $A02D _SetApplLimit: SetApplLimit
        DC.B      $06,$BD                       ; $A02E _BlockMove: BlockMove
        DC.B      $45,$65                       ; $A02F _PostEvent: POSTEVENT
        DC.B      $BC                           ; $A030 _OSEventAvail: OSEventAvail
        DC.B      $C5                           ; $A031 _GetOSEvent: GetOSEvent
        DC.B      $8F                           ; $A032 _FlushEvents: FlushEvents
        DC.B      $74,$5C                       ; $A033 _VInstall: VInstall
        DC.B      $A8                           ; $A034 _VRemove: VRemove
        DC.B      $12,$F7                       ; $A035 _OffLine: OFFLINE
        DC.B      $2D,$07                       ; $A036 _MoreMasters: MoreMasters
        DC.B      $79,$93                       ; $A037: ReadParam
        DC.B      $8D                           ; $A038 _WriteParam: WriteParam
        DC.B      $90                           ; $A039 _ReadDateTime: ReadDateTime
        DC.B      $85                           ; $A03A _SetDateTime: SetDateTime
        DC.B      $84                           ; $A03B _Delay: Delay
        DC.B      $89                           ; $A03C _CmpString: CmpString
        DC.B      $4A,$E7                       ; $A03D _DrvrInstall: DrvrInstall
        DC.B      $AF                           ; $A03E _DrvrRemove: DrvrRemove
        DC.B      $37,$54                       ; $A03F _InitUtil: InitUtil
        DC.B      $02,$72                       ; $A040 _ResrvMem: ResrvMem
        DC.B      $5E,$98                       ; $A041 _SetFilLock: SetFilLock
        DC.B      $85                           ; $A042 _RstFilLock: RSTFILLOCK
        DC.B      $7F,$DF                       ; $A043 _SetFilType: SETFILTYPE
        DC.B      $03,$64                       ; $A044 _SetFPos: SetFPos
        DC.B      $01,$1A                       ; $A045 _FlushFile: FlushFile
        DC.B      $5F,$81                       ; $A046 _GetTrapAddress: GETTRAPADDRESS
        DC.B      $7F,$D3                       ; $A047 _SetTrapAddress: SETTRAPADDRESS
        DC.B      $3E,$41                       ; $A048 _PtrZone: PtrZone
        DC.B      $00,$A5                       ; $A049 _HPurge: HPurge
        DC.B      $85                           ; $A04A _HNoPurge: HNoPurge
        DC.B      $7E,$F0                       ; $A04B _SetGrowZone: SetGrowZone
        DC.B      $7F,$A7                       ; $A04C _CompactMem: CompactMem
        DC.B      $98                           ; $A04D _PurgeMem: PurgeMem
        DC.B      $46,$6A                       ; $A04E _AddDrive: AddDrive
        DC.B      $34,$71                       ; $A04F _RDrvrInstall: InstallRDrivers
        DC.B      $EC                           ; $A050 _RelString: RelString
        DC.B      $03,$27                       ; $A051 _ReadXPRam: ReadXPRAM
        DC.B      $85                           ; $A052 _WriteXPRam: WriteXPRAM
        DC.B      $AA                           ; $A053: ClkNoMem
        DC.B      $7C,$E4                       ; $A054 _UprString: UprString
        DC.B      $06,$05                       ; $A055 _StripAddress: STRIPADDRESS
        DC.B      $80                           ; $A056 _LwrString: no routine
        DC.B      $7D,$60                       ; $A057 _SetApplBase: SetApplBase
        DC.B      $FF                           ; $A058 _InsTime: InsTime
        DC.B      0,(InsTime-MYFIRSTPROC)>>16,(InsTime-MYFIRSTPROC)>>8&$FF,(InsTime-MYFIRSTPROC)&$FF
        DC.B      $87                           ; $A059 _RmvTime: RmvTime
        DC.B      $8D                           ; $A05A _PrimeTime: PrimeTime
        DC.B      $FF                           ; $A05B _PowerOff: POWEROFF
        DC.B      0,(POWEROFF-MYFIRSTPROC)>>16,(POWEROFF-MYFIRSTPROC)>>8&$FF,(POWEROFF-MYFIRSTPROC)&$FF
        DC.B      $80                           ; $A05C _MemoryDispatch: no routine
        DC.B      $6B,$D2                       ; $A05D _SwapMMUMode: SWAPMMUMODE
        DC.B      $80                           ; $A05E _NMInstall: no routine
        DC.B      $80                           ; $A05F _NMRemove: no routine
        DC.B      $21,$59                       ; $A060 _FSDispatch: TFSDISPATCH
        DC.B      $31,$91                       ; $A061 _MaxBlock: MaxBlock
        DC.B      $AD                           ; $A062 _PurgeSpace: PurgeSpace
        DC.B      $DB                           ; $A063 _MaxApplZone: MaxApplZone
        DC.B      $01,$20                       ; $A064 _MoveHHi: MoveHHi
        DC.B      $7E,$D7                       ; $A065 _StackSpace: StackSpace
        DC.B      $D6                           ; $A066 _NewEmptyHandle: NewEmptyHandle
        DC.B      $00,$A5                       ; $A067 _HSetRBit: HRSRC
        DC.B      $85                           ; $A068 _HClrRBit: HNoRSRC
        DC.B      $8E                           ; $A069 _HGetState: HGetFlags
        DC.B      $87                           ; $A06A _HSetState: HSetFlags
        DC.B      $FF                           ; $A06B _TestManager: TestManager
        DC.B      0,(TestManager-MYFIRSTPROC)>>16,(TestManager-MYFIRSTPROC)>>8&$FF,(TestManager-MYFIRSTPROC)&$FF
        DC.B      $73,$85                       ; $A06C _InitFS: InitFS
        DC.B      $F5                           ; $A06D _InitEvents: InitEvents
        DC.B      $1D,$29                       ; $A06E _SlotManager: SLOTMANAGER
        DC.B      $0A,$4D                       ; $A06F _SlotVInstall: SLOTVINSTALL
        DC.B      $B4                           ; $A070 _SlotVRemove: SLOTVREMOVE
        DC.B      $91                           ; $A071 _AttachVBL: ATTACHVBL
        DC.B      $8F                           ; $A072 _DoVBLTask: DOVBLTASK
        DC.B      $80,$80                       ; $A073 to $A074: no routine
        DC.B      $7C,$2D                       ; $A075 _SIntInstall: SINTINSTALL
        DC.B      $D8                           ; $A076 _SIntRemove: SINTREMOVE
        DC.B      $0C,$F4                       ; $A077 _CountADBs: CountADBs
        DC.B      $8D                           ; $A078 _GetIndADB: GetIndADB
        DC.B      $96                           ; $A079 _GetADBInfo: GetADBInfo
        DC.B      $83                           ; $A07A _SetADBInfo: SetADBInfo
        DC.B      $7F,$A0                       ; $A07B _ADBReInit: ADBReinit
        DC.B      $7D,$FB                       ; $A07C _ADBOp: ADBOp
        DC.B      $51,$30                       ; $A07D _GetDefaultStartup: GetDefaultStartup
        DC.B      $85                           ; $A07E _SetDefaultStartup: SetDefaultStartup
        DC.B      $99                           ; $A07F _InternalWait: InternalWait
        DC.B      $7F,$F6                       ; $A080 _GetVideoDefault: GETVIDEODEFAULT
        DC.B      $85                           ; $A081 _SetVideoDefault: SETVIDEODEFAULT
        DC.B      $24,$13                       ; $A082 _DTInstall: DTINSTALL
        DC.B      $5B,$E3                       ; $A083 _SetOSDefault: SETOSDEFAULT
        DC.B      $7F,$FB                       ; $A084 _GetOSDefault: GETOSDEFAULT
        DC.B      $80                           ; $A085 _PMgrOp: no routine
        DC.B      $80                           ; $A086 _IOPInfoAccess: no routine
        DC.B      $80                           ; $A087 _IOPMsgRequest: no routine
        DC.B      $80                           ; $A088 _IOPMoveData: no routine
        DC.B      $80                           ; $A089: no routine
        DC.B      $80                           ; $A08A _Sleep: no routine
        DC.B      $80                           ; $A08B _CommToolboxDispatch: no routine
        DC.B      $80                           ; $A08C: no routine
        DC.B      $80                           ; $A08D _DebugUtil: no routine
        DC.B      $80                           ; $A08E: no routine
        DC.B      $80                           ; $A08F _DeferUserFn: no routine
        DC.B      $80                           ; $A090 _SysEnvirons: no routine
        DC.B      $80                           ; $A091 _Translate24To32: no routine
        DC.B      $80                           ; $A092 _EgretDispatch: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $A093 to $A09A: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $A09B to $A0A2: no routine
        DC.B      $80,$80,$80,$80,$80,$80,$80,$80 ; $A0A3 to $A0AA: no routine
        DC.B      $80,$80,$80,$80               ; $A0AB to $A0AE: no routine
        DC.B      $38,$95                       ; $A0AF: VMTCHECK
        DC.B      $7F,$3B                       ; $A0B0: VCHECKREMOUNT
        DC.B      $03,$EA                       ; $A0B1: VDTRMV2
        DC.B      $7E,$3D                       ; $A0B2: VFINDDRIVE
        DC.B      $0E,$C7                       ; $A0B3: VFCLOSE
        DC.B      $6D,$9D                       ; $A0B4: VFLUSHMDB
        DC.B      $72,$8B                       ; $A0B5: VGODRIVER
        DC.B      $02,$1D                       ; $A0B6: VWAITUNTIL
        DC.B      $E1                           ; $A0B7: VSYNCWAIT
        DC.B      $75,$88                       ; $A0B8 _SndAppDead: SNDAPPDEAD
        DC.B      $05,$E0                       ; $A0B9: VDISPTCH
        DC.B      $3D,$F9                       ; $A0BA: VIAZINIT
        DC.B      $DB                           ; $A0BB: VIAZPOSTINIT
        DC.B      $7B,$2B                       ; $A0BC: VLAUNCHINIT
        DC.B      $47,$F7                       ; $A0BD _CacheFlush: VCACHEFLUSH
        DC.B      $38,$61                       ; $A0BE _AsyncPatch: AsyncPatch
        DC.B      $6A,$51                       ; $A0BF: VLG2PHYS
        DC.B      $10,$C6                       ; $A0C0: VFLUSHCACHE
        DC.B      $F5                           ; $A0C1: VGETBLOCK
        DC.B      $01,$21                       ; $A0C2: VMARKBLOCK
        DC.B      $8B                           ; $A0C3: VRELBLOCK
        DC.B      $EC                           ; $A0C4: VTRASHBLOCKS
        DC.B      $7F,$BD                       ; $A0C5: VTRASHVBLKS
        DC.B      $FD                           ; $A0C6: VCACHEWRIP
        DC.B      $7F,$EA                       ; $A0C7: VCACHERDIP
        DC.B      $F5                           ; $A0C8: VBASICIO
        DC.B      $BD                           ; $A0C9: VRDBLOCKS
        DC.B      $A7                           ; $A0CA: VWRBLOCKS
        DC.B      $89                           ; $A0CB: VSETUPTAGS
        DC.B      $74,$B4                       ; $A0CC: VBTCLOSE
        DC.B      $A0                           ; $A0CD: VBTDELETE
        DC.B      $00,$D9                       ; $A0CE: VBTFLUSH
        DC.B      $B2                           ; $A0CF: VBTGETRECORD
        DC.B      $DC                           ; $A0D0: VBTINSERT
        DC.B      $01,$50                       ; $A0D1: VBTOPEN
        DC.B      $DC                           ; $A0D2: VBTSEARCH
        DC.B      $C5                           ; $A0D3: VBTUPDATE
        DC.B      $03,$61                       ; $A0D4: VGETNODE
        DC.B      $00,$E6                       ; $A0D5: VRELNODE
        DC.B      $7B,$EA                       ; $A0D6: VALLOCNODE
        DC.B      $00,$C2                       ; $A0D7: VFREENODE
        DC.B      $7F,$89                       ; $A0D8: VEXTBTFILE
        DC.B      $75,$E1                       ; $A0D9: VDEALLOCFILE
        DC.B      $EA                           ; $A0DA: VEXTENDFILE
        DC.B      $01,$1E                       ; $A0DB: VTRUNCATEFILE
        DC.B      $04,$04                       ; $A0DC: VCMSETUP
        DC.B      $80                           ; $A0DD _PPC: no routine
        DC.B      $68,$3C                       ; $A0DE: VDTRMV1
        DC.B      $10,$D1                       ; $A0DF: VBLKALLOC
        DC.B      $00,$AD                       ; $A0E0: VBLKDEALLOC
        DC.B      $73,$6F                       ; $A0E1: VFILEOPEN
        DC.B      $00,$A5                       ; $A0E2: VPERMSSNCHK
        DC.B      $04,$1D                       ; $A0E3: VFNDFILNAME
        DC.B      $04,$E3                       ; $A0E4: VRFNCALL
        DC.B      $00,$EF                       ; $A0E5: VADJEOF
        DC.B      $FF                           ; $A0E6: VPIXEL2CHAR
        DC.B      0,(VPIXEL2CHAR-MYFIRSTPROC)>>16,(VPIXEL2CHAR-MYFIRSTPROC)>>8&$FF,(VPIXEL2CHAR-MYFIRSTPROC)&$FF
        DC.B      $02,$F7                       ; $A0E7: VCHAR2PIXEL
        DC.B      $80,$80,$80,$80,$80,$80       ; $A0E8 to $A0ED: no routine
        DC.B      $FF                           ; $A0EE: VCKEXTFS
        DC.B      0,(VCKEXTFS-MYFIRSTPROC)>>16,(VCKEXTFS-MYFIRSTPROC)>>8&$FF,(VCKEXTFS-MYFIRSTPROC)&$FF
        DC.B      $88                           ; $A0EF: VDTRMV3
        DC.B      $7E,$6F                       ; $A0F0: VBMCHK
        DC.B      $10,$52                       ; $A0F1: VTSTMOD
        DC.B      $09,$88                       ; $A0F2: VLOCCREC
        DC.B      $05,$F2                       ; $A0F3: VTREESEARCH
        DC.B      $75,$4E                       ; $A0F4: VMAPFBLOCK
        DC.B      $00,$F8                       ; $A0F5: VXFSEARCH
        DC.B      $7D,$6E                       ; $A0F6: VREADBM
        DC.B      $68,$CC                       ; $A0F7: VDOEJECT
        DC.B      $2A,$3A                       ; $A0F8: VSEGSTACK
        DC.B      $27,$4A                       ; $A0F9: VSUPERLOAD
        DC.B      $02,$86                       ; $A0FA: VCMPFRM
        DC.B      $7E,$16                       ; $A0FB: VNEWMAP
        DC.B      $05,$99                       ; $A0FC: VCHECKLOAD
        DC.B      $17,$A5                       ; $A0FD: XTrimMeasure
        DC.B      $02,$A0                       ; $A0FE: XFindWord
        DC.B      $FC                           ; $A0FF: XFindLine
        DC.B      $00,$00                       ; the end of the table
        DC.B      $01                           ; makes the length of the table even
