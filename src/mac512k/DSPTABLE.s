; DSPTABLE.s
; Packed trap dispatch table
; $00509A-$00533A
;
; The 64K dispatch table. Boot fills all 512 words at mnStackSize with
; (Unimplemented-ROMBase)/2. mnStackSize is $0400, and in this ROM that address
; is the table. Later ROMs use $0400 for the application stack size and keep
; separate OS and Toolbox tables, with a different packing.
;
; Each record below replaces one slot. Slot N is trap $A000+N and also
; $A800+N. The comment number is the trap whose low 9 bits equal N. A Toolbox
; number is $A800+N, written $A9xx once N is 256 or more. An OS trap word may
; also be $A1nn, with bit 8 set so that A0 is a result. The dispatcher clears
; bit 8 before it indexes, so the comment uses $A000+N. The routine named
; after the colon is the one this list installs. Slot $1FF is not in the list.
; The fill leaves it as Unimplemented. A comment that says "no routine" is an
; $80 skip: the slot stays Unimplemented.
;
; A byte with bit 7 clear is the high byte of an absolute table word, and the
; next byte is the low byte. The word is the handler's ROM offset divided by
; 2. A word of $0000 ends the list and does not fill a slot.
;
; A byte with bit 7 set and its low 7 bits clear ($80) skips the slot. Any
; other byte with bit 7 set stores the previous word plus those 7 bits. The
; handler then lies 2 to 254 bytes after the previous handler.
;
; Doc:   Inside Macintosh Vol II, the Trap Dispatcher
; Apple: OS/TrapDispatcher/DispTable.a. The later source uses another packing
;        and fills two tables

DispatchOverrideTable:
        DC.B      $09,$31                      ; $A000 _Open: Open
        DC.B      $09,$C5                      ; $A001 _Close: Close
        DC.B      $98                            ; $A002 _Read: Read
        DC.B      $B4                            ; $A003 _Write: Write
        DC.B      $8A                            ; $A004 _Control: Control
        DC.B      $87                            ; $A005 _Status: Status
        DC.B      $92                            ; $A006 _KillIO: KillIO
        DC.B      $1F,$3A                      ; $A007 _GetVolInfo: GetVolInfo
        DC.B      $1F,$DE                      ; $A008 _Create: Create
        DC.B      $E9                            ; $A009 _Delete: Delete
        DC.B      $1F,$82                      ; $A00A _OpenRF: OpenRF
        DC.B      $20,$91                      ; $A00B _Rename: Rename
        DC.B      $21,$C8                      ; $A00C _GetFileInfo: GetFileInfo
        DC.B      $21,$4F                      ; $A00D _SetFileInfo: SetFileInfo
        DC.B      $1E,$45                      ; $A00E _UnmountVol: UnmountVol
        DC.B      $1C,$DC                      ; $A00F _MountVol: MountVol
        DC.B      $24,$4B                      ; $A010 _Allocate: Allocate
        DC.B      $24,$1F                      ; $A011 _GetEOF: GetEOF
        DC.B      $C1                            ; $A012 _SetEOF: SetEOF
        DC.B      $1E,$4A                      ; $A013 _FlushVol: FlushVol
        DC.B      $1F,$20                      ; $A014 _GetVol: GetVol
        DC.B      $1F,$17                      ; $A015 _SetVol: SetVol
        DC.B      $1C,$D0                      ; $A016 _FInitQueue: InitQueue
        DC.B      $1E,$1A                      ; $A017 _Eject: Eject
        DC.B      $22,$46                      ; $A018 _GetFPos: GetFPos
        DC.B      $15,$A6                      ; $A019 _InitZone: InitZone
        DC.B      $A3                            ; $A01A _GetZone: GetZone
        DC.B      $83                            ; $A01B _SetZone: SetZone
        DC.B      $A4                            ; $A01C _FreeMem: FreeMem
        DC.B      $94                            ; $A01D _MaxMem: MaxMem
        DC.B      $A3                            ; $A01E _NewPtr: NewPtr
        DC.B      $8E                            ; $A01F _DisposPtr: DisposPtr
        DC.B      $8A                            ; $A020 _SetPtrSize: SetPtrSize
        DC.B      $16,$3A                      ; $A021 _GetPtrSize: GetPtrSize
        DC.B      $99                            ; $A022 _NewHandle: NewHandle
        DC.B      $91                            ; $A023 _DisposHandle: DisposHandle
        DC.B      $8E                            ; $A024 _SetHandleSize: SetHandleSize
        DC.B      $16,$6C                      ; $A025 _GetHandleSize: GetHandleSize
        DC.B      $8F                            ; $A026 _HandleZone: HandleZone
        DC.B      $92                            ; $A027 _ReallocHandle: ReallocHandle
        DC.B      $16,$7F                      ; $A028 _RecoverHandle: RecoverHandle
        DC.B      $A3                            ; $A029 _HLock: HLock
        DC.B      $86                            ; $A02A _HUnlock: HUnlock
        DC.B      $16,$85                      ; $A02B _EmptyHandle: EmptyHandle
        DC.B      $15,$81                      ; $A02C _InitApplZone: InitApplZone
        DC.B      $16,$23                      ; $A02D _SetApplLimit: SetApplLimit
        DC.B      $19,$FD                      ; $A02E _BlockMove: BlockMove
        DC.B      $1B,$BE                      ; $A02F _PostEvent: PostEvent
        DC.B      $BC                            ; $A030 _OSEventAvail: OSEventAvail
        DC.B      $C4                            ; $A031 _GetOSEvent: GetOSEvent
        DC.B      $8F                            ; $A032 _FlushEvents: FlushEvents
        DC.B      $06,$75                      ; $A033 _VInstall: VInstall
        DC.B      $9C                            ; $A034 _VRemove: VRemove
        DC.B      $80                            ; $A035 _OffLine: no routine
        DC.B      $80                            ; $A036 _MoreMasters: no routine
        DC.B      $26,$D4                      ; $A037 _ReadParam
        DC.B      $8D                            ; $A038 _WriteParam: WriteParam
        DC.B      $94                            ; $A039 _ReadDateTime: ReadDateTime
        DC.B      $85                            ; $A03A _SetDateTime: SetDateTime
        DC.B      $84                            ; $A03B _Delay: Delay
        DC.B      $89                            ; $A03C _CmpString: CmpString
        DC.B      $0A,$53                      ; $A03D _DrvrInstall: DrvrInstall
        DC.B      $A7                            ; $A03E _DrvrRemove: DrvrRemove
        DC.B      $27,$AD                      ; $A03F _InitUtil: InitUtil
        DC.B      $15,$F5                      ; $A040 _ResrvMem: ResrvMem
        DC.B      $21,$35                      ; $A041 _SetFilLock: SetFilLock
        DC.B      $85                            ; $A042 _RstFilLock: RstFilLock
        DC.B      $21,$1F                      ; $A043 _SetFilType: SetFilType
        DC.B      $22,$48                      ; $A044 _SetFPos: SetFPos
        DC.B      $23,$CB                      ; $A045 _FlushFile: FlushFile
        DC.B      $08,$47                      ; $A046 _GetTrapAddress: GetTrapAddress
        DC.B      $87                            ; $A047 _SetTrapAddress: SetTrapAddress
        DC.B      $16,$44                      ; $A048 _PtrZone: PtrZone
        DC.B      $EA                            ; $A049 _HPurge: HPurge
        DC.B      $86                            ; $A04A _HNoPurge: HNoPurge
        DC.B      $16,$1E                      ; $A04B _SetGrowZone: SetGrowZone
        DC.B      $15,$D0                      ; $A04C _CompactMem: CompactMem
        DC.B      $92                            ; $A04D _PurgeMem: PurgeMem
        DC.B      $0B,$A5                      ; $A04E _AddDrive: AddDrive
        DC.B      $26,$A6                      ; $A04F _RDrvrInstall: RDrvrInstall
        DC.B      $29,$9D                      ; $A850 _InitCursor: InitCursor
        DC.B      $87                            ; $A851 _SetCursor: SetCursor
        DC.B      $8F                            ; $A852 _HideCursor: HideCursor
        DC.B      $82                            ; $A853 _ShowCursor: ShowCursor
        DC.B      $27,$41                      ; $A854 _FontDispatch: UprString
        DC.B      $29,$B7                      ; $A855 _ShieldCursor: ShieldCursor
        DC.B      $A1                            ; $A856 _ObscureCursor: ObscureCursor
        DC.B      $15,$73                      ; $A057 _SetApplBase: SetAppBase
        DC.B      $29,$DA                      ; $A858 _BitAnd: BitAnd
        DC.B      $85                            ; $A859 _BitXOr: BitXor
        DC.B      $86                            ; $A85A _BitNot: BitNot
        DC.B      $84                            ; $A85B _BitOr: BitOr
        DC.B      $85                            ; $A85C _BitShift: BitShift
        DC.B      $8B                            ; $A85D _BitTst: BitTst
        DC.B      $8B                            ; $A85E _BitSet: BitSet
        DC.B      $89                            ; $A85F _BitClr: BitClr
        DC.B      $80                            ; $A860 _WaitNextEvent: no routine
        DC.B      $89                            ; $A861 _Random: Random
        DC.B      $AA                            ; $A862 _ForeColor: ForeColor
        DC.B      $83                            ; $A863 _BackColor: BackColor
        DC.B      $83                            ; $A864 _ColorBit: ColorBit
        DC.B      $2B,$25                      ; $A865 _GetPixel: GetPixel
        DC.B      $9E                            ; $A866 _StuffHex: StuffHex
        DC.B      $F8                            ; $A867 _LongMul: LongMul
        DC.B      $B3                            ; $A868 _FixMul: FixMul
        DC.B      $91                            ; $A869 _FixRatio: FixRatio
        DC.B      $A1                            ; $A86A _HiWord: HiWord
        DC.B      $85                            ; $A86B _LoWord: LoWord
        DC.B      $85                            ; $A86C _FixRound: FixRound
        DC.B      $2C,$B1                      ; $A86D _InitPort: InitPort
        DC.B      $2C,$38                      ; $A86E _InitGraf: InitGraf
        DC.B      $ED                            ; $A86F _OpenPort: OpenPort
        DC.B      $2D,$2A                      ; $A870 _LocalToGlobal: LocalToGlobal
        DC.B      $90                            ; $A871 _GlobalToLocal: GlobalToLocal
        DC.B      $90                            ; $A872 _GrafDevice: GrafDevice
        DC.B      $83                            ; $A873 _SetPort: SetPort
        DC.B      $85                            ; $A874 _GetPort: GetPort
        DC.B      $86                            ; $A875 _SetPBits: SetPBits
        DC.B      $8C                            ; $A876 _PortSize: PortSize
        DC.B      $90                            ; $A877 _MovePortTo: MovePortTo
        DC.B      $98                            ; $A878 _SetOrigin: SetOrigin
        DC.B      $A7                            ; $A879 _SetClip: SetClip
        DC.B      $88                            ; $A87A _GetClip: GetClip
        DC.B      $8A                            ; $A87B _ClipRect: ClipRect
        DC.B      $8B                            ; $A87C _BackPat: BackPat
        DC.B      $2C,$F1                      ; $A87D _ClosePort: ClosePort
        DC.B      $2D,$DA                      ; $A87E _AddPt: AddPt
        DC.B      $8F                            ; $A87F _SubPt: SubPt
        DC.B      $8F                            ; $A880 _SetPt: SetPt
        DC.B      $85                            ; $A881 _EqualPt: EqualPt
        DC.B      $86                            ; $A882 _StdText: StdText
        DC.B      $2E,$F6                      ; $A883 _DrawChar: DrawChar
        DC.B      $89                            ; $A884 _DrawString: DrawString
        DC.B      $8A                            ; $A885 _DrawText: DrawText
        DC.B      $A4                            ; $A886 _TextWidth: TextWidth
        DC.B      $2E,$DE                      ; $A887 _TextFont: TextFont
        DC.B      $83                            ; $A888 _TextFace: TextFace
        DC.B      $88                            ; $A889 _TextMode: TextMode
        DC.B      $83                            ; $A88A _TextSize: TextSize
        DC.B      $30,$07                      ; $A88B _GetFontInfo: GetFontInfo
        DC.B      $2F,$23                      ; $A88C _StringWidth: StringWidth
        DC.B      $2F,$16                      ; $A88D _CharWidth: CharWidth
        DC.B      $2E,$EF                      ; $A88E _SpaceExtra: SpaceExtra
        DC.B      $80                            ; $A88F _OSDispatch: no routine
        DC.B      $33,$88                      ; $A890 _StdLine: StdLine
        DC.B      $CC                            ; $A891 _LineTo: LineTo
        DC.B      $8B                            ; $A892 _Line: Line
        DC.B      $8C                            ; $A893 _MoveTo: MoveTo
        DC.B      $86                            ; $A894 _Move: Move
        DC.B      $80                            ; $A895 _ShutDown: no routine
        DC.B      $C6                            ; $A896 _HidePen: HidePen
        DC.B      $85                            ; $A897 _ShowPen: ShowPen
        DC.B      $85                            ; $A898 _GetPenState: GetPenState
        DC.B      $82                            ; $A899 _SetPenState: SetPenState
        DC.B      $91                            ; $A89A _GetPen: GetPen
        DC.B      $88                            ; $A89B _PenSize: PenSize
        DC.B      $87                            ; $A89C _PenMode: PenMode
        DC.B      $83                            ; $A89D _PenPat: PenPat
        DC.B      $8A                            ; $A89E _PenNormal: PenNormal
        DC.B      $80                            ; $A89F _Unimplemented: no routine
        DC.B      $37,$8E                      ; $A8A0 _StdRect: StdRect
        DC.B      $DE                            ; $A8A1 _FrameRect: FrameRect
        DC.B      $83                            ; $A8A2 _PaintRect: PaintRect
        DC.B      $83                            ; $A8A3 _EraseRect: EraseRect
        DC.B      $83                            ; $A8A4 _InverRect: InverRect
        DC.B      $83                            ; $A8A5 _FillRect: FillRect
        DC.B      $38,$A3                      ; $A8A6 _EqualRect: EqualRect
        DC.B      $38,$9C                      ; $A8A7 _SetRect: SetRect
        DC.B      $A1                            ; $A8A8 _OffsetRect: OffsetRect
        DC.B      $89                            ; $A8A9 _InsetRect: InsetRect
        DC.B      $89                            ; $A8AA _SectRect: SectRect
        DC.B      $CF                            ; $A8AB _UnionRect: UnionRect
        DC.B      $A2                            ; $A8AC _Pt2Rect: Pt2Rect
        DC.B      $9B                            ; $A8AD _PtInRect: PtInRect
        DC.B      $38,$B0                      ; $A8AE _EmptyRect: EmptyRect
        DC.B      $3E,$45                      ; $A8AF _StdRRect: StdRRect
        DC.B      $DE                            ; $A8B0 _FrameRoundRect: FrameRoundRect
        DC.B      $83                            ; $A8B1 _PaintRoundRect: PaintRoundRect
        DC.B      $83                            ; $A8B2 _EraseRoundRect: EraseRoundRect
        DC.B      $83                            ; $A8B3 _InverRoundRect: InverRoundRect
        DC.B      $83                            ; $A8B4 _FillRoundRect: FillRoundRect
        DC.B      $80                            ; $A8B5 _ScriptUtil: no routine
        DC.B      $8C                            ; $A8B6 _StdOval: StdOval
        DC.B      $D5                            ; $A8B7 _FrameOval: FrameOval
        DC.B      $83                            ; $A8B8 _PaintOval: PaintOval
        DC.B      $83                            ; $A8B9 _EraseOval: EraseOval
        DC.B      $83                            ; $A8BA _InvertOval: InvertOval
        DC.B      $83                            ; $A8BB _FillOval: FillOval
        DC.B      $80                            ; $A8BC _SlopeFromAngle: no routine
        DC.B      $3F,$C3                      ; $A8BD _StdArc: StdArc
        DC.B      $D3                            ; $A8BE _FrameArc: FrameArc
        DC.B      $83                            ; $A8BF _PaintArc: PaintArc
        DC.B      $83                            ; $A8C0 _EraseArc: EraseArc
        DC.B      $83                            ; $A8C1 _InvertArc: InvertArc
        DC.B      $83                            ; $A8C2 _FillArc: FillArc
        DC.B      $44,$FF                      ; $A8C3 _PtToAngle: PtToAngle
        DC.B      $80                            ; $A8C4 _AngleFromSlope: no routine
        DC.B      $CB                            ; $A8C5 _StdPoly: StdPoly
        DC.B      $CD                            ; $A8C6 _FramePoly: FramePoly
        DC.B      $83                            ; $A8C7 _PaintPoly: PaintPoly
        DC.B      $83                            ; $A8C8 _ErasePoly: ErasePoly
        DC.B      $83                            ; $A8C9 _InvertPoly: InvertPoly
        DC.B      $83                            ; $A8CA _FillPoly: FillPoly
        DC.B      $8C                            ; $A8CB _OpenPoly: OpenPoly
        DC.B      $9B                            ; $A8CC _ClosePgon: ClosePoly
        DC.B      $B7                            ; $A8CD _KillPoly: KillPoly
        DC.B      $82                            ; $A8CE _OffsetPoly: OffsetPoly
        DC.B      $4E,$A1                      ; $A8CF _PackBits: PackBits
        DC.B      $CB                            ; $A8D0 _UnpackBits: UnpackBits
        DC.B      $46,$8C                      ; $A8D1 _StdRgn: StdRgn
        DC.B      $C5                            ; $A8D2 _FrameRgn: FrameRgn
        DC.B      $83                            ; $A8D3 _PaintRgn: PaintRgn
        DC.B      $83                            ; $A8D4 _EraseRgn: EraseRgn
        DC.B      $83                            ; $A8D5 _InverRgn: InverRgn
        DC.B      $83                            ; $A8D6 _FillRgn: FillRgn
        DC.B      $80                            ; $A8D7 _BitMapRgn: no routine
        DC.B      $E4                            ; $A8D8 _NewRgn: NewRgn
        DC.B      $92                            ; $A8D9 _DisposRgn: DisposRgn
        DC.B      $8A                            ; $A8DA _OpenRgn: OpenRgn
        DC.B      $98                            ; $A8DB _CloseRgn: CloseRgn
        DC.B      $AC                            ; $A8DC _CopyRgn: CopyRgn
        DC.B      $A7                            ; $A8DD _SetEmptyRgn: SetEmptyRgn
        DC.B      $86                            ; $A8DE _SetRecRgn: SetRecRgn
        DC.B      $AF                            ; $A8DF _RectRgn: RectRgn
        DC.B      $87                            ; $A8E0 _OfsetRgn: OfsetRgn
        DC.B      $99                            ; $A8E1 _InsetRgn: InsetRgn
        DC.B      $D3                            ; $A8E2 _EmptyRgn: EmptyRgn
        DC.B      $88                            ; $A8E3 _EqualRgn: EqualRgn
        DC.B      $A0                            ; $A8E4 _SectRgn: SectRgn
        DC.B      $83                            ; $A8E5 _UnionRgn: UnionRgn
        DC.B      $83                            ; $A8E6 _DiffRgn: DiffRgn
        DC.B      $83                            ; $A8E7 _XOrRgn: XorRgn
        DC.B      $FE                            ; $A8E8 _PtInRgn: PtInRgn
        DC.B      $B0                            ; $A8E9 _RectInRgn: RectInRgn
        DC.B      $2C,$FF                      ; $A8EA _SetStdProcs: SetStdProcs
        DC.B      $4D,$0F                      ; $A8EB _StdBits: StdBits
        DC.B      $4D,$D2                      ; $A8EC _CopyBits: CopyBits
        DC.B      $2F,$5F                      ; $A8ED _StdTxMeas: StdTxMeas
        DC.B      $52,$A2                      ; $A8EE _StdGetPic: StdGetPic
        DC.B      $4E,$20                      ; $A8EF _ScrollRect: ScrollRect
        DC.B      $52,$B4                      ; $A8F0 _StdPutPic: StdPutPic
        DC.B      $52,$6E                      ; $A8F1 _StdComment: StdComment
        DC.B      $FE                            ; $A8F2 _PicComment: PicComment
        DC.B      $8B                            ; $A8F3 _OpenPicture: OpenPicture
        DC.B      $D7                            ; $A8F4 _ClosePicture: ClosePicture
        DC.B      $A4                            ; $A8F5 _KillPicture: KillPicture
        DC.B      $82                            ; $A8F6 _DrawPicture: DrawPicture
        DC.B      $80                            ; $A8F7 _Layout: no routine
        DC.B      $58,$9B                      ; $A8F8 _ScalePt: ScalePt
        DC.B      $AC                            ; $A8F9 _MapPt: MapPt
        DC.B      $B1                            ; $A8FA _MapRect: MapRect
        DC.B      $49,$CB                      ; $A8FB _MapRgn: MapRgn
        DC.B      $46,$11                      ; $A8FC _MapPoly: MapPoly
        DC.B      $80                            ; $A8FD _PrGlue: no routine
        DC.B      $59,$40                      ; $A8FE _InitFonts: InitFonts
        DC.B      $5A,$D9                      ; $A8FF _GetFName: GetFName
        DC.B      $9F                            ; $A900 _GetFNum: GetFNum
        DC.B      $59,$3D                      ; $A901 _FMSwapFont: FMSwapFont
        DC.B      $5B,$2D                      ; $A902 _RealFont: RealFont
        DC.B      $5B,$1D                      ; $A903 _SetFontLock: SetFontLock
        DC.B      $63,$A3                      ; $A904 _DrawGrowIcon: DrawGrowIcon
        DC.B      $62,$12                      ; $A905 _DragGrayRgn: DragGrayRgn
        DC.B      $5C,$34                      ; $A906 _NewString: NewString
        DC.B      $8C                            ; $A907 _SetString: SetString
        DC.B      $5D,$AE                      ; $A908 _ShowHide: ShowHide
        DC.B      $5C,$7B                      ; $A909 _CalcVis: CalcVis
        DC.B      $AC                            ; $A90A _CalcVBehind: CalcVBehind
        DC.B      $A2                            ; $A90B _ClipAbove: ClipAbove
        DC.B      $92                            ; $A90C _PaintOne: PaintOne
        DC.B      $D6                            ; $A90D _PaintBehind: PaintBehind
        DC.B      $B6                            ; $A90E _SaveOld: SaveOld
        DC.B      $97                            ; $A90F _DrawNew: DrawNew
        DC.B      $CF                            ; $A910 _GetWMgrPort: GetWMgrPort
        DC.B      $85                            ; $A911 _CheckUpDate: CheckUpdate
        DC.B      $CA                            ; $A912 _InitWindows: InitWindows
        DC.B      $D8                            ; $A913 _NewWindow: NewWindow
        DC.B      $5F,$40                      ; $A914 _DisposWindow: DisposWindow
        DC.B      $88                            ; $A915 _ShowWindow: ShowWindow
        DC.B      $93                            ; $A916 _HideWindow: HideWindow
        DC.B      $95                            ; $A917 _GetWRefCon: GetWRefCon
        DC.B      $87                            ; $A918 _SetWRefCon: SetWRefCon
        DC.B      $8E                            ; $A919 _GetWTitle: GetWTitle
        DC.B      $8C                            ; $A91A _SetWTitle: SetWTitle
        DC.B      $BC                            ; $A91B _MoveWindow: MoveWindow
        DC.B      $60,$69                      ; $A91C _HiliteWindow: HiliteWindow
        DC.B      $A0                            ; $A91D _SizeWindow: SizeWindow
        DC.B      $A7                            ; $A91E _TrackGoAway: TrackGoAway
        DC.B      $B5                            ; $A91F _SelectWindow: SelectWindow
        DC.B      $98                            ; $A920 _BringToFront: BringToFront
        DC.B      $CF                            ; $A921 _SendBehind: SendBehind
        DC.B      $AB                            ; $A922 _BeginUpDate: BeginUpdate
        DC.B      $9D                            ; $A923 _EndUpDate: EndUpdate
        DC.B      $91                            ; $A924 _FrontWindow: FrontWindow
        DC.B      $90                            ; $A925 _DragWindow: DragWindow
        DC.B      $E3                            ; $A926 _DragTheRgn: DragTheRgn
        DC.B      $62,$AC                      ; $A927 _InvalRgn: InvalRgn
        DC.B      $A0                            ; $A928 _InvalRect: InvalRect
        DC.B      $8F                            ; $A929 _ValidRgn: ValidRgn
        DC.B      $82                            ; $A92A _ValidRect: ValidRect
        DC.B      $82                            ; $A92B _GrowWindow: GrowWindow
        DC.B      $63,$62                      ; $A92C _FindWindow: FindWindow
        DC.B      $5E,$FC                      ; $A92D _CloseWindow: CloseWindow
        DC.B      $5F,$7F                      ; $A92E _SetWindowPic: SetWindowPic
        DC.B      $83                            ; $A92F _GetWindowPic: GetWindowPic
        DC.B      $63,$B2                      ; $A930 _InitMenus: InitMenus
        DC.B      $67,$4F                      ; $A931 _NewMenu: NewMenu
        DC.B      $66,$69                      ; $A932 _DisposMenu: DisposMenu
        DC.B      $67,$74                      ; $A933 _AppendMenu: AppendMenu
        DC.B      $63,$D0                      ; $A934 _ClearMenuBar: ClearMenuBar
        DC.B      $86                            ; $A935 _InsertMenu: InsertMenu
        DC.B      $D1                            ; $A936 _DeleteMenu: DeleteMenu
        DC.B      $CE                            ; $A937 _DrawMenuBar: DrawMenuBar
        DC.B      $BE                            ; $A938 _HiliteMenu: HiliteMenu
        DC.B      $95                            ; $A939 _EnableItem: EnableItem
        DC.B      $8E                            ; $A93A _DisableItem: DisableItem
        DC.B      $66,$57                      ; $A93B _GetMenuBar: GetMenuBar
        DC.B      $8B                            ; $A93C _SetMenuBar: SetMenuBar
        DC.B      $64,$F1                      ; $A93D _MenuSelect: MenuSelect
        DC.B      $66,$DD                      ; $A93E _MenuKey: MenuKey
        DC.B      $66,$C7                      ; $A93F _GetItmIcon: GetItmIcon
        DC.B      $82                            ; $A940 _SetItmIcon: SetItmIcon
        DC.B      $82                            ; $A941 _GetItmStyle: GetItmStyle
        DC.B      $82                            ; $A942 _SetItmStyle: SetItmStyle
        DC.B      $82                            ; $A943 _GetItmMark: GetItmMark
        DC.B      $82                            ; $A944 _SetItmMark: SetItmMark
        DC.B      $82                            ; $A945 _CheckItem: CheckItem
        DC.B      $D0                            ; $A946 _GetItem: GetItem
        DC.B      $68,$12                      ; $A947 _SetItem: SetItem
        DC.B      $67,$35                      ; $A948 _CalcMenuSize: CalcMenuSize
        DC.B      $68,$02                      ; $A949 _GetMHandle: GetMHandle
        DC.B      $B2                            ; $A94A _SetMFlash: SetMFlash
        DC.B      $FB                            ; $A94B _PlotIcon: PlotIcon
        DC.B      $66,$6E                      ; $A94C _FlashMenuBar: FlashMenuBar
        DC.B      $68,$39                      ; $A94D _AddResMenu: AddResMenu
        DC.B      $08,$03                      ; $A94E _PinRect: PinRect
        DC.B      $5F,$C0                      ; $A94F _DeltaPoint: DeltaPoint
        DC.B      $68,$A1                      ; $A950 _CountMItems: CountMItems
        DC.B      $68,$3D                      ; $A951 _InsertResMenu: InsertResMenu
        DC.B      $80                            ; $A952 _DelMenuItem: no routine
        DC.B      $80                            ; $A953 _UpdtControl: no routine
        DC.B      $68,$CD                      ; $A954 _NewControl: NewControl
        DC.B      $69,$53                      ; $A955 _DisposControl: DisposControl
        DC.B      $91                            ; $A956 _KillControls: KillControls
        DC.B      $89                            ; $A957 _ShowControl: ShowControl
        DC.B      $8F                            ; $A958 _HideControl: HideControl
        DC.B      $8D                            ; $A959 _MoveControl: MoveControl
        DC.B      $9F                            ; $A95A _GetCRefCon: GetCRefCon
        DC.B      $87                            ; $A95B _SetCRefCon: SetCRefCon
        DC.B      $8C                            ; $A95C _SizeControl: SizeControl
        DC.B      $94                            ; $A95D _HiliteControl: HiliteControl
        DC.B      $96                            ; $A95E _GetCTitle: GetCTitle
        DC.B      $8C                            ; $A95F _SetCTitle: SetCTitle
        DC.B      $A1                            ; $A960 _GetCtlValue: GetCtlValue
        DC.B      $87                            ; $A961 _GetMinCtl: GetMinCtl
        DC.B      $82                            ; $A962 _GetMaxCtl: GetMaxCtl
        DC.B      $82                            ; $A963 _SetCtlValue: SetCtlValue
        DC.B      $A1                            ; $A964 _SetMinCtl: SetMinCtl
        DC.B      $82                            ; $A965 _SetMaxCtl: SetMaxCtl
        DC.B      $82                            ; $A966 _TestControl: TestControl
        DC.B      $97                            ; $A967 _DragControl: DragControl
        DC.B      $D4                            ; $A968 _TrackControl: TrackControl
        DC.B      $F7                            ; $A969 _DrawControls: DrawControls
        DC.B      $69,$B7                      ; $A96A _GetCtlAction: GetCtlAction
        DC.B      $82                            ; $A96B _SetCtlAction: SetCtlAction
        DC.B      $6B,$5B                      ; $A96C _FindControl: FindControl
        DC.B      $80                            ; $A96D _Draw1Control: no routine
        DC.B      $80                            ; $A96E _Dequeue: no routine
        DC.B      $80                            ; $A96F _Enqueue: no routine
        DC.B      $5B,$B1                      ; $A970 _GetNextEvent: GetNextEvent
        DC.B      $5B,$AF                      ; $A971 _EventAvail: EventAvail
        DC.B      $5B,$81                      ; $A972 _GetMouse: GetMouse
        DC.B      $8B                            ; $A973 _StillDown: StillDown
        DC.B      $5B,$56                      ; $A974 _Button: Button
        DC.B      $89                            ; $A975 _TickCount: TickCount
        DC.B      $5B,$48                      ; $A976 _GetKeys: GetKeys
        DC.B      $D8                            ; $A977 _WaitMouseUp: WaitMouseUp
        DC.B      $80                            ; $A978 _UpdtDialog: no routine
        DC.B      $80                            ; $A979 _CouldDialog: no routine
        DC.B      $80                            ; $A97A _FreeDialog: no routine
        DC.B      $72,$20                      ; $A97B _InitDialogs: InitDialogs
        DC.B      $72,$EA                      ; $A97C _GetNewDialog: GetNewDialog
        DC.B      $9C                            ; $A97D _NewDialog: NewDialog
        DC.B      $74,$F6                      ; $A97E _SelIText: SelIText
        DC.B      $73,$52                      ; $A97F _IsDialogEvent: IsDialogEvent
        DC.B      $9D                            ; $A980 _DialogSelect: DialogSelect
        DC.B      $DE                            ; $A981 _DrawDialog: DrawDialog
        DC.B      $8B                            ; $A982 _CloseDialog: CloseDialog
        DC.B      $B7                            ; $A983 _DisposDialog: DisposDialog
        DC.B      $80                            ; $A984 _FindDItem: no routine
        DC.B      $72,$5C                      ; $A985 _Alert: Alert
        DC.B      $72,$56                      ; $A986 _StopAlert: StopAlert
        DC.B      $82                            ; $A987 _NoteAlert: NoteAlert
        DC.B      $82                            ; $A988 _CautionAlert: CautionAlert
        DC.B      $74,$25                      ; $A989 _CouldAlert: CouldAlert
        DC.B      $A2                            ; $A98A _FreeAlert: FreeAlert
        DC.B      $A2                            ; $A98B _ParamText: ParamText
        DC.B      $92                            ; $A98C _ErrorSound: ErrorSound
        DC.B      $84                            ; $A98D _GetDItem: GetDItem
        DC.B      $9F                            ; $A98E _SetDItem: SetDItem
        DC.B      $AB                            ; $A98F _SetIText: SetIText
        DC.B      $74,$B9                      ; $A990 _GetIText: GetIText
        DC.B      $73,$8F                      ; $A991 _ModalDialog: ModalDialog
        DC.B      $70,$0C                      ; $A992 _DetachResource: DetachResource
        DC.B      $6D,$5C                      ; $A993 _SetResPurge: SetResPurge
        DC.B      $70,$4B                      ; $A994 _CurResFile: CurResFile
        DC.B      $6B,$A2                      ; $A995 _InitResources: InitResources
        DC.B      $EB                            ; $A996 _RsrcZoneInit: RsrcZoneInit
        DC.B      $CF                            ; $A997 _OpenResFile: OpenResFile
        DC.B      $95                            ; $A998 _UseResFile: UseResFile
        DC.B      $E3                            ; $A999 _UpdateResFile: UpdateResFIle
        DC.B      $CC                            ; $A99A _CloseResFile: CloseResFile
        DC.B      $D0                            ; $A99B _SetResLoad: SetResLoad
        DC.B      $84                            ; $A99C _CountResources: CountResources
        DC.B      $9E                            ; $A99D _GetIndResource: GetIndResource
        DC.B      $8E                            ; $A99E _CountTypes: CountTypes
        DC.B      $A4                            ; $A99F _GetIndType: GetIndType
        DC.B      $AD                            ; $A9A0 _GetResource: GetResource
        DC.B      $95                            ; $A9A1 _GetNamedResource: GetNamedResource
        DC.B      $6F,$E5                      ; $A9A2 _LoadResource: LoadResource
        DC.B      $9F                            ; $A9A3 _ReleaseResource: ReleaseResource
        DC.B      $BC                            ; $A9A4 _HomeResFile: HomeResFile
        DC.B      $80                            ; $A9A5 _SizeRsrc: no routine
        DC.B      $8F                            ; $A9A6 _GetResAttrs: GetResAttrs
        DC.B      $8A                            ; $A9A7 _SetResAttrs: SetResAttrs
        DC.B      $95                            ; $A9A8 _GetResInfo: GetResInfo
        DC.B      $9D                            ; $A9A9 _SetResInfo: SetResInfo
        DC.B      $70,$16                      ; $A9AA _ChangedResource: ChangedResource
        DC.B      $70,$A5                      ; $A9AB _AddResource: AddResource
        DC.B      $E9                            ; $A9AC _AddReference: AddReference
        DC.B      $B6                            ; $A9AD _RmveResource: RmveResource
        DC.B      $C2                            ; $A9AE _RmveReference: RmveReference
        DC.B      $94                            ; $A9AF _ResError: ResError
        DC.B      $70,$28                      ; $A9B0 _WriteResource: WriteResource
        DC.B      $6C,$3B                      ; $A9B1 _CreateResFile: CreateResFile
        DC.B      $77,$95                      ; $A9B2 _SystemEvent: SystemEvent
        DC.B      $DD                            ; $A9B3 _SystemClick: SystemClick
        DC.B      $EB                            ; $A9B4 _SystemTask: SystemTask
        DC.B      $BC                            ; $A9B5 _SystemMenu: SystemMenu
        DC.B      $BB                            ; $A9B6 _OpenDeskAcc: OpenDeskAcc
        DC.B      $A6                            ; $A9B7 _CloseDeskAcc: CloseDeskAcc
        DC.B      $8D                            ; $A9B8 _GetPattern: GetPattern
        DC.B      $8D                            ; $A9B9 _GetCursor: GetCursor
        DC.B      $84                            ; $A9BA _GetString: GetString
        DC.B      $84                            ; $A9BB _GetIcon: GetIcon
        DC.B      $84                            ; $A9BC _GetPicture: GetPicture
        DC.B      $84                            ; $A9BD _GetNewWindow: GetNewWindow
        DC.B      $AB                            ; $A9BE _GetNewControl: GetNewControl
        DC.B      $A8                            ; $A9BF _GetRMenu: GetRMenu
        DC.B      $A0                            ; $A9C0 _GetNewMBar: GetNewMBar
        DC.B      $6D,$D4                      ; $A9C1 _UniqueID: UniqueID
        DC.B      $78,$BD                      ; $A9C2 _SysEdit: SysEdit
        DC.B      $80                            ; $A9C3 _KeyTrans: no routine
        DC.B      $80                            ; $A9C4 _OpenRFPerm: no routine
        DC.B      $80                            ; $A9C5 _RsrcMapEntry: no routine
        DC.B      $7F,$8F                      ; $A9C6 _Secs2Date: Secs2Date
        DC.B      $BC                            ; $A9C7 _Date2Secs: Date2Secs
        DC.B      $04,$94                      ; $A9C8 _SysBeep: SysBeep
        DC.B      $8E                            ; $A9C9 _SysError: SysError
        DC.B      $03,$C8                      ; $A9CA _PutIcon: PutIcon
        DC.B      $79,$C8                      ; $A9CB _TEGetText: TEGetText
        DC.B      $86                            ; $A9CC _TEInit: TEInit
        DC.B      $93                            ; $A9CD _TEDispose: TEDispose
        DC.B      $8C                            ; $A9CE _TextBox: TextBox
        DC.B      $9E                            ; $A9CF _TESetText: TESetText
        DC.B      $93                            ; $A9D0 _TECalText: TECalText
        DC.B      $A2                            ; $A9D1 _TESetSelect: TESetSelect
        DC.B      $91                            ; $A9D2 _TENew: TENew
        DC.B      $B4                            ; $A9D3 _TEUpdate: TEUpdate
        DC.B      $9A                            ; $A9D4 _TEClick: TEClick
        DC.B      $7C,$5F                      ; $A9D5 _TECopy: TECopy
        DC.B      $92                            ; $A9D6 _TECut: TECut
        DC.B      $87                            ; $A9D7 _TEDelete: TEDelete
        DC.B      $7D,$8F                      ; $A9D8 _TEActivate: TEActivate
        DC.B      $91                            ; $A9D9 _TEDeactivate: TEDeactivate
        DC.B      $8B                            ; $A9DA _TEIdle: TEIdle
        DC.B      $95                            ; $A9DB _TEPaste: TEPaste
        DC.B      $CC                            ; $A9DC _TEKey: TEKey
        DC.B      $9F                            ; $A9DD _TEScroll: TEScroll
        DC.B      $7D,$F5                      ; $A9DE _TEInsert: TEInsert
        DC.B      $D5                            ; $A9DF _TESetJust: TESetJust
        DC.B      $77,$19                      ; $A9E0 _Munger: Munger
        DC.B      $DB                            ; $A9E1 _HandToHand: HandToHand
        DC.B      $86                            ; $A9E2 _PtrToXHand: PtrToXHand
        DC.B      $84                            ; $A9E3 _PtrToHand: PtrToHand
        DC.B      $8D                            ; $A9E4 _HandAndHand: HandAndHand
        DC.B      $7F,$41                      ; $A9E5 _InitPack: InitPack
        DC.B      $96                            ; $A9E6 _InitAllPacks: InitAllPacks
        DC.B      $B0                            ; $A9E7 _Pack0: Pack0
        DC.B      $81                            ; $A9E8 _Pack1: Pack1
        DC.B      $81                            ; $A9E9 _Pack2: Pack2
        DC.B      $81                            ; $A9EA _Pack3: Pack3
        DC.B      $81                            ; $A9EB _FP68K: Pack4
        DC.B      $81                            ; $A9EC _Elems68K: Pack5
        DC.B      $81                            ; $A9ED _Pack6: Pack6
        DC.B      $81                            ; $A9EE _DECSTR68K: Pack7
        DC.B      $77,$8D                      ; $A9EF _PtrAndHand: PtrAndHand
        DC.B      $25,$A2                      ; $A9F0 _LoadSeg: LoadSeg
        DC.B      $BC                            ; $A9F1 _UnLoadSeg: UnloadSeg
        DC.B      $AB                            ; $A9F2 _Launch: Launch
        DC.B      $26,$06                      ; $A9F3 _Chain: Chain
        DC.B      $26,$8C                      ; $A9F4 _ExitToShell: ExitToShell
        DC.B      $8C                            ; $A9F5 _GetAppParms: GetAppParms
        DC.B      $6C,$75                      ; $A9F6 _GetResFileAttrs: GetResFileAttrs
        DC.B      $85                            ; $A9F7 _SetResFileAttrs: SetResFileAttrs
        DC.B      $80                            ; $A9F8 _MethodDispatch: no routine
        DC.B      $7E,$71                      ; $A9F9 _InfoScrap: InfoScrap
        DC.B      $A8                            ; $A9FA _UnlodeScrap: UnloadScrap
        DC.B      $9A                            ; $A9FB _LodeScrap: LodeScrap
        DC.B      $98                            ; $A9FC _ZeroScrap: ZeroScrap
        DC.B      $A3                            ; $A9FD _GetScrap: GetScrap
        DC.B      $AF                            ; $A9FE _PutScrap: PutScrap
        DC.B      $00,$00                       ; end of the packed table
