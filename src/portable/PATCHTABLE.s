; PATCHTABLE.s
; A patch table for a Script Manager in RAM. No instruction of the ROM reads it
; $01B5F6-$01B5FE
;
; The start of SMGRINITIALIZE.s also tells about this file.

PATCHTABLE:
        ; A patch table for a Script Manager in RAM. It has the number of the trap _ScriptUtil and
        ; the offset in the record for the address before the patch. The next word is the offset of
        ; XSCRIPTUTIL from ROMANPRINT. No instruction of the ROM reads this table.
         DC.W      $00B5,$0190,XSCRIPTUTIL-ROMANPRINT,0
