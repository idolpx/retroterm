
; Copy ROM mem move to RAM below
    LDX #$3B
-	LDA $A3BF,X
    STA $A3BF,X
    DEX
    BPL -

; Use ROM mem move
; First loop:	move second section to $E000-
; Second loop:	move first section to $C000-

    SEI
    +DisRoms a

    LDX #$1A
.c0	LDY #$08		;<-
.c2	LDA _DATA1,X	;<-
    ;BEQ .c1
    STA $0058,Y
.c1	DEX				;<-
    DEY
    BPL .c2
    TXA
    PHA
    TYA
    PHA
    JSR $A3BF		; >>Open space in memory
    PLA
    TAY
    PLA
    TAX
    BPL .c0
    +EnKernal a
    CLI
!if _HARDTYPE_ = 56{
    JSR udetect
}
    JSR DrvDetect
    LDA #$00
    STA $0801
    STA $0802
    JSR earlysetup
    JMP CODESTART

!if _HARDTYPE_ = 56{
; Detect C64 model
udetect:
    SEI
    LDA #$FE
    AND $DC0E
    STA $DC0E
    LDA #$38
    STA $DC04
    LDA #$4F
    STA $DC05
    LDA $0314
    STA TIRQ
    LDA #<MIRQ
    STA $0314
    LDA $0315
    STA TIRQ+1
    LDA #>MIRQ
    STA $0315
;Wait for raster line zero
.z1	LDA $D012
    BNE .z1
    LDA $D011
    AND #$80
    BNE .z1
    STA Flg			;Clear test flag
    INC $DC0E		;Start timer
    CLI
.f1	LDY Flg
    BEQ .f1			;Wait for test flag
    LDA Ras
.s1	CMP #$0B		;PAL-B/G?
    BNE .n0
    ;yes, copy PAL-B TurboRX routine
    ;INC $D020
    ;LDX #$08

--	LDY #$08		;<-
-	LDA _DATA2,Y	;<-
    BEQ +
    STA $0058,Y
+	;DEX			;<-
    DEY
    BPL -
    ;TXA
    ;PHA
    JSR $A3BF		; >>Open space in memory
    ;PLA
    ;TAX
    ;BPL --
;
.n0	SEI
    LDA TIRQ		;Back to normal
    STA $0314
    LDA TIRQ+1
    STA $0315
    LDA #$FE
    AND $DC0E
    STA $DC0E
    LDA $02A6
    BEQ .n1
    LDA #$25
    STA $DC04
    LDA #$40
    BNE .n2
.n1	LDA #$95
    STA $DC04
    LDA #$42
.n2	STA $DC05
    INC $DC0E
    CLI
    RTS

MIRQ
    LDA $DC0D
    CMP #$81
    BNE .p1
    LDX Flg
    BNE .p1
    INC Flg
    LDA $D012
    STA Ras
    ;INC V_BORDER
.p1	JMP $ea81

TIRQ
    !byte 00,00
Flg
    !byte 00
Ras
    !byte 00	;PALG 11 NTSC 50 NTSCold 56 PALN 1

_DATA2		;Memory move parameters
!word	PALEND, _PALEND_
!byte	$00, $00, $00
!word	_PALSTART_
}
DELAYTIME !byte 00

;Detect present drives for devices 8-15
DrvDetect:
--	JSR chdrive
    LDA result
    BEQ ++			; Not found? continue with next device
    LDA #IDQTY
    STA IDtmp
-	LDA IDtmp
    ASL
    TAY
    LDA IDptr,Y
    LDX IDptr+1,Y
    JSR cmpstr
    BPL +			;If found ->
    DEC IDtmp		;not found, try next ID string
    BPL -
    ; found or out of ID strings
+	LDA device
    SEC
    SBC #$08
    TAX
    LDA IDtmp
    STA DRVlst,X

++	INC device
    LDA #$10
    CMP device
    BNE --

    ;Copy drive list
    SEI
    +DisKernal a
    LDX #$07
-	LDA DRVlst,X
    STA DRIVES,X
    DEX
    BPL -
    +EnKernal a
    CLI
    RTS

chdrive:
;first check if device present
    LDA #$00
    STA $90			; clear STATUS flags

    LDA device		; device number
    JSR $FFB1		; call LISTEN
    LDA #$6F		; secondary address 15 (command channel)
    JSR $FF93		; call SECLSN (SECOND)
    JSR $FFAE		; call UNLSN
    LDA $90			; get STATUS flags
    BNE .devnp		; device not present

    LDA #cmd_end-cmd
    LDX #<cmd
    LDY #>cmd
    JSR $FFBD		; call SETNAM

    LDA #$0F		; file number 15
    LDX device		; last used device number
    BNE +
    LDX #$08		; default to device 8
+	LDY #$0F		; secondary address 15
    JSR $FFBA		; call SETLFS

    JSR $FFC0		; call OPEN
    BCS ++			; if carry set, the file could not be opened
    LDX #$0F		; filenumber 15
    JSR $FFC6		; CHKIN file now used as input
    LDY #$03
-	JSR $FFB7		; call READST (read status byte)
    BNE +			; either EOF or read error
    JSR $FFCF		; call CHRIN (get a byte from file)
    DEY				; skip first 3 chars
    BNE -
-	JSR $FFB7		; call READST
    BNE +
    JSR $FFCF		; call CHRIN
    STA result,Y
    INY
    JMP -			; next byte
+
-	LDA #$00
    STA result,Y	; Null terminate result string
    LDA #$0F
    JSR $FFC3		; call CLOSE

    JMP $FFCC		; call CLRCHN
;	RTS
++
    ;... error handling for open errors ...
    LDY #$00
    BEQ -			; even if OPEN failed, the file has to be closed
.devnp
    LDY #$00
    STY result		; 'clear' result string
    RTS

cmpstr: ;Find substring, ID string addr in .a/.x. Return .x :$00 if found, $FF otherwise
    STA $FC
    STX $FD
    LDX #$FF
    STX match
    ; Iterate ID string until finding the 1st character of the substing
    LDY #$FF
--	INY
-	INX
    LDA ($FC),Y
    BEQ ++			; If null, exit
    CMP result,X
    BNE +
    ; match
    LDA #$00
    STA match
    BEQ --			; continue with the next character in both strings
    ; no match
+	LDA #$FF
    STA match
    LDA result,X
    BEQ ++			; end of ID string?
    LDY #$00		; reset substring index
    BEQ -
++	LDX match
    RTS