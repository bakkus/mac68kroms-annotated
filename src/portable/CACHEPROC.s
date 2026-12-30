; CACHEPROC.s
; The trap $A074: calls for the disk cache (OS/HFS/Cache/CacheControl.a)
; $004C48-$004D3E
;
; This is one trap, $A074, with 8 selectors. A program gets or sets the size, the limits and the
; state of the disk cache with it. The table CACHEPROC has an offset for each selector. Each routine
; first waits in the queue of the file system, as a file call does.
;
; The disk cache is not in this ROM. It is a part of the System, and it is not the block cache of
; CACHE.s. No instruction of the ROM writes CacheVars, the address of its variables. Thus the
; selectors 0 and 2 to 6 have a function only after a System starts the cache.
;
; The selectors 1 and 7 change only 2 bytes in low memory, CacheConfig and CacheEnable. These bytes
; are for the next start of the cache.

CACHEPROC:
        DC.W      GetCSize-CACHEPROC            ; 0
        DC.W      SetCSize-CACHEPROC            ; 1
        DC.W      GetApZnSiz-CACHEPROC          ; 2
        DC.W      SetApZnSiz-CACHEPROC          ; 3
        DC.W      GetMaxCXfr-CACHEPROC          ; 4
        DC.W      SetMaxCXfr-CACHEPROC          ; 5
        DC.W      GetCStatus-CACHEPROC          ; 6
        DC.W      SetCStatus-CACHEPROC          ; 7

;---------------------------------------------------------------------------------------------------
; CACHETRAP                                                                                 $004C58
;
; The trap $A074: gets or sets the values of the disk cache. The selector in D0 selects one of 8
; routines from the table above. Each routine first waits in the queue of the file system, and it
; ends as a file call. The value goes through ioMisc of the parameter block.
;   0  size of the cache now, in bytes
;   1  set the size, in units of 32 KB, for the next start of the cache
;   2  minimum size of the application heap
;   3  set this size
;   4  maximum size of a transfer that uses the cache
;   5  set this size. It cannot be larger than the cache
;   6  is the cache on? 1 or 0
;   7  switch the cache on or off, for the next start of the cache
;
; In:    D0.W  the selector
;        A0.L  the parameter block: ioMisc = the new value
; Out:   D0.L  0, or paramErr for a wrong selector or a size that is too large
;        ioMisc = the value, for 0, 2, 4 and 6
; Uses:  D0-D2, A1, and what the routines in FSQueueHook and DskSwtchHook change
; Apple: OS/HFS/Cache/CacheControl.a:80-231
;---------------------------------------------------------------------------------------------------
CACHETRAP:
        CMPI.W    #8,D0
        BCS.S     CACHETRAP.good
        MOVEQ     #paramErr,D0
        RTS
CACHETRAP.good:
        LEA       CACHEPROC(PC),A1
        ADD.W     D0,D0                         ; a word for each entry
        ADDA.W    0(A1,D0.W),A1
        JMP       (A1)
CACHETRAP.CTExit:
        JMP       CmdDone(PC)
        ; 0: the size. The cache is between BufPtr before the cache started and BufPtr after it.
GetCSize: JSR       FSQueueSync(PC)
        MOVEA.L   CacheVars,A1
        MOVE.L    OldBufPtr(A1),D0
        SUB.L     NewBufPtr(A1),D0
        MOVE.L    D0,ioMisc(A0)
        MOVEQ     #0,D0
        BRA.S     CACHETRAP.CTExit
        ; 1: set the size. The next start of the cache reads this byte.
SetCSize: JSR       FSQueueSync(PC)
        MOVE.L    ioMisc(A0),D0
        MOVEQ     #$F,D1                        ; 32 KB
        LSR.L     D1,D0
        MOVE.B    D0,CacheConfig
        MOVEQ     #0,D0
        BRA.S     CACHETRAP.CTExit
        ; 2: the minimum size of the application heap.
GetApZnSiz: JSR       FSQueueSync(PC)
        MOVEA.L   CacheVars,A1
        MOVE.L    CacheMinZn(A1),ioMisc(A0)
        MOVEQ     #0,D0
        BRA.S     CACHETRAP.CTExit
        ; 3: set this size.
SetApZnSiz: JSR       FSQueueSync(PC)
        MOVEA.L   CacheVars,A1
        MOVE.L    ioMisc(A0),CacheMinZn(A1)
        MOVEQ     #0,D0
        BRA.S     CACHETRAP.CTExit
        ; 4: the largest transfer that uses the cache.
GetMaxCXfr: JSR       FSQueueSync(PC)
        MOVEA.L   CacheVars,A1
        MOVE.L    cvByteLim(A1),ioMisc(A0)
        MOVEQ     #0,D0
        BRA.S     CACHETRAP.CTExit
        ; 5: set this size.
SetMaxCXfr: JSR       FSQueueSync(PC)
        MOVEA.L   CacheVars,A1
        MOVE.L    OldBufPtr(A1),D0
        SUB.L     NewBufPtr(A1),D0              ; the size of the cache
        MOVE.L    ioMisc(A0),D1
        CMP.L     D1,D0
        BCC.S     CACHETRAP.fits
        MOVEQ     #paramErr,D0                  ; larger than the cache
        BRA.W     CACHETRAP.CTExit
CACHETRAP.fits:
        MOVE.L    D1,cvByteLim(A1)
        MOVEQ     #0,D0
        BRA.W     CACHETRAP.CTExit
        ; 6: is the cache on? It is on if it operates now and the user also wants it for the next
        ; start.
GetCStatus: JSR       FSQueueSync(PC)
        MOVEA.L   CacheVars,A1
        MOVEQ     #0,D0
        TST.B     cvCurEnable(A1)
        BEQ.S     CACHETRAP.status
        BTST      #5,CacheEnable
        BEQ.S     CACHETRAP.status
        MOVEQ     #1,D0
CACHETRAP.status:
        MOVE.L    D0,ioMisc(A0)
        MOVEQ     #0,D0
        BRA.W     CACHETRAP.CTExit
        ; 7: switch the cache on or off. The change comes at the next start of the cache.
SetCStatus: JSR       FSQueueSync(PC)
        TST.L     ioMisc(A0)
        BEQ.S     CACHETRAP.off
        BSET      #5,CacheEnable
        BRA.S     CACHETRAP.statusDone
CACHETRAP.off:
        BCLR      #5,CacheEnable
CACHETRAP.statusDone:
        MOVEQ     #0,D0
        BRA.W     CACHETRAP.CTExit
