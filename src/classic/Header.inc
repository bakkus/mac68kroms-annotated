; The values in the ROM header (MYROM.s) that are not the same in the SE, the SE FDHD and the Classic.
romCheckSum             EQU     $A49F9914 ; the sum of the 16-bit words from $000004 to $03FFFE (our name)
romWord14               EQU     $12F1     ; the word at $000014 (our name)
romSumEven              EQU     $00A3E7C4 ; the sum of all bytes at even addresses (our name)
romSumOdd               EQU     $00B5F5FC ; the sum of all bytes at odd addresses (our name)
