; SMGRTABLE.s
; The vectors of the SMgrRecord
; $01B5AE-$01B5F6
;
; The start of SMGRINITIALIZE.s also tells about this file.

SMGRTABLE:
        ; The vectors that SMGRINITIALIZE puts into the SMgrRecord: the offset in the record, then
        ; the offset of the routine from ROMANPRINT. The routines for number formats call each other
        ; through these vectors. Thus a System file can replace one of them.
         DC.W      smgrPrint,PRINTACTION-ROMANPRINT
         DC.W      sVectAppendSymbol,APPENDSYMBOL-ROMANPRINT
         DC.W      sVectConvertToString,CONVERTTOSTRING-ROMANPRINT
         DC.W      sVectExpHandling,EXPHANDLING-ROMANPRINT
         DC.W      sVectExpMatching,EXPMATCHING-ROMANPRINT
         DC.W      sVectCheckForDigits,CHECKFORDIGITS-ROMANPRINT
         DC.W      sVectMatchingSubstring,MATCHINGSUBSTRING-ROMANPRINT
         DC.W      sVectCond,COND-ROMANPRINT
         DC.W      sVectCheckForm,CHECKFORM-ROMANPRINT
         DC.W      sVectTackOnExp,TACKONEXP-ROMANPRINT
         DC.W      sVectMakeExp,MAKEEXP-ROMANPRINT
         DC.W      $01E8,CHECKPARTSINTEGRITY-ROMANPRINT ; sVectCheckPartsIntegrity
         DC.W      sVectRetrieveChar,RETRIEVECHAR-ROMANPRINT ; RetrieveChar in the source of Apple
         DC.W      sVectIsSubstring,ISSUBSTRING-ROMANPRINT
         DC.W      sVectSwapIcon,XSWAPICON-ROMANPRINT
         DC.W      sVectSwapKybd,XSWAPKYBD-ROMANPRINT
         DC.W      sVectFixSMgrWorld,XFIXSMGRWORLD-ROMANPRINT
         DC.L      0                            ; the end
