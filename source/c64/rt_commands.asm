
;///////////////////////////////////////////////////////////////////////////////////
; COMMANDS
;///////////////////////////////////////////////////////////////////////////////////

;///////////////////////////////////////////////////////////////////////////////////
; 128: Set the transfer memory pointer, requires 2 parameter
;      bytes: destination address (low, high)

Cmd80
    JSR GetFromPrBuffer	; Reads a byte from the print buffer
    STA BLOCKPTR		; and store it in BLOCKPTR
    JSR GetFromPrBuffer	; Reads a byte from the print buffer
    STA BLOCKPTR + 1	; and store it in BLOCKPTR + 1
    RTS 

;///////////////////////////////////////////////////////////////////////////////////
; 129: Select a preset address for memory transfer, 
;	   requires 1 parameter byte: Destiny address preset

Cmd81
    LDY #$00
    JSR GetFromPrBuffer	; Reads a byte from the print buffer
    ;EOR #$00
    BEQ Addr00			; If $00 go to Addr00
    CMP #$10
    BEQ Addr10			; If $10 go to Addr10
    CMP #$20
    BEQ Addr20			; If $20 go to Addr20
    INY					; Otherwise set BLOCKPTR to $0801 (BASIC text area)
    LDA #$08
-	STY BLOCKPTR
    STA BLOCKPTR + 1
    RTS 
Addr00
    ; Point BLOCKPTR to $0400 (1024)
    LDA #$04
    BNE -
Addr10
    ; Point BLOCKPTR to $2000 (8192)
    LDA #$20
    BNE -
Addr20
    ; Point BLOCKPTR to $D800 (55296)
    LDA #$D8
    BNE -

;///////////////////////////////////////////////////////////////////////////////////
; 130: Transfers a byte block to memory, requires 2 parameter bytes
;      Byte count (low, high)

Cmd82
    LDA #$00
    STA $D015			; Disable sprites
    LDA #$10			; Triangle wave on channel 1 / gate off
    STA SIDREG+4
    JSR GetFromPrBuffer	; Reads a byte from the print buffer
    TAY
    JSR GetFromPrBuffer	; Reads a byte from the print buffer
    TAX

; Check if transferring to the BASIC area
    LDA BLOCKPTR
    CMP #$01
    BNE +
    LDA BLOCKPTR + 1
    CMP #$08
    BNE +
    CLC
    TYA
    ADC BLOCKPTR
    STA $2D
    TXA
    ADC BLOCKPTR+1
    STA $2E				; Update Start of BASIC variables pointer

_Cmd82	;Alternative entry point
+	DEY
    CPY #$FF
    BNE +
    DEX
+	STY BYTECNT
    STX BYTECNT + 1
    LDA	$D020
    STA	BORDERCLR
    LDA	BLOCKPTR		; Copy BLOCKPTR pointer to C82Loop
    STA	C82Addr + 1
    LDA	BLOCKPTR + 1
    STA	C82Addr + 2
    LDA #$00			; Disable raster interrupts
    STA $D01A
    SEI					; Disable IRQs
    LDA	$DC0D			; Clear interrupt flags

!if _HARDTYPE_ = 56{
    +DisKernal x
}

-	LDA $D012
    CMP #251
    BNE -				; Waits for raster line 251

    LDA	$D011			; Disables VIC II screen
C82enable
    AND	#%01101111
    STA	$D011

C82Loop
    ; Timeout counter
    LDA	#$0A			; Count ~5.66 seconds
    STA TEMPCNT2		; H
    LDA #$00				; 0
    STA TEMPCNT1		; L

-	JSR	readbytef		; Receive a character from RS232
    BCS ++				; Byte received -> +
    LDA TEMPCNT1		; Decrement counter
    BNE +
    LDA TEMPCNT2
    BEQ C82End			; Zero, exit
    DEC TEMPCNT2
+	DEC TEMPCNT1
    BCC -				; Keep receiving

;	BCC	-				; Nothing received, retry
++	LDA	RXBYTE			; Store it in RAM
C82Addr
    STA	BUFFER			; (self-modifying code)
    INC	$D020
    INC	C82Addr + 1		; 6 Increment the memory pointer
    BNE	C82Next			; 2 
    INC	C82Addr + 2		; 6 
C82Next					; 1 if coming from the BNE
    LDA BYTECNT			; 4
    BNE +				; 2+1
    LDA BYTECNT+1		; 4
    BEQ C82End			; 2+1
    DEC BYTECNT+1		; 6
+	DEC BYTECNT			; 6
    JMP C82Loop			; 3

; 	LDY BYTECNT			; 4
; 	DEY					; 2
; 	CPY #$FF			; 2
; 	BNE C82Cont			; 2+1
; 	LDX BYTECNT+1		; 4
; 	DEX					; 2
; 	CPX #$FF			; 2
; 	BEQ	C82End			; 2 
; 	STX BYTECNT+1 		; 4
; C82Cont					; 1 if coming from the BNE
; 	STY BYTECNT			; 4
; 	JMP	C82Loop			; 3
C82End
    LDA	BORDERCLR
    STA	$D020
    LDA	$DC0D			; Clear the interrupt flags ***

!if _HARDTYPE_ = 56{
    +EnKernal a
}

    LDA	$D011			; Enable VIC II screen
    ORA	#%00010000
    STA	$D011
    LDA #$01
    STA $D01A			; Enable raster interrupts
    CLI					; Enable IRQs
    RTS 

;///////////////////////////////////////////////////////////////////////////////////
; 131: PCM audio streaming until receiving a NUL ($00) character

Cmd83
    LDA #$00		; Disable raster interrupts
    STA $D01A
    SEI
    ;LDA #$00
    STA $D015		; Disable sprites

!if _HARDTYPE_ = 56 {
    +DisKernal x
}
        ; LDA #$00
        ; STA SIDREG+$05	;AD 1
        ; STA SIDREG+$0C	;2
        ; STA SIDREG+$13	;3
        ; STA SIDREG+$15	;Filter lo
        ; LDA #$0F
        ; STA SIDREG+$06	;SR 1
        ; STA SIDREG+$0D	;2
        ; STA SIDREG+$14	;3
        ; LDA #$01
        ; STA SIDREG+$04	;CTRL 1
        ; STA SIDREG+$0B	;2
        ; STA SIDREG+$12	;3
        ; LDA #$10
        ; STA SIDREG+$16	;Filter hi
        ; LDA #%11110111
        ; STA SIDREG+$17	;Filter voices/resonance
    LDA #$FF		; Pulse wave / Gate On / Test bit On <- Digi Boost
    STA SIDREG+6
    STA SIDREG+13
    STA SIDREG+20
    LDA	#$49
    STA	SIDREG+4
    STA SIDREG+11
    STA SIDREG+18
    LDA	$D020
    STA	BORDERCLR

    LDA	#%01111111
    STA	$DC0D		; "Switch off" interrupts signals from CIA-1
    STA	$DD0D		; "Switch off" interrupts signals from CIA-2

    LDX	#$88

-	LDA $D012
    CMP #251
    BNE -			; Wait for raster line 251

    LDA	$D011		; Disable VIC II screen
    AND	#%01101111
    STA	$D011

    JSR	TurboRX		; Do the thing
!if _HARDTYPE_ = 56 {
    +EnKernal a
}
    CLI


    LDA	$D011		; Enable VIC II screen
    ORA	#%00010000
    STA	$D011
    LDA #$01
    STA $D01A		; Enable raster interrupts


    LDA	BORDERCLR
    STA	$D020
    ;Reinit the SID
    JSR InitSID
    LDA	$DC0D		; Clear CIA1 interrupt flags

    RTS

;///////////////////////////////////////////////////////////////////////////////////
; 132: SID streaming until receiving a 0 byte data block or interrupted by the user

Cmd84
    LDA #$00
    STA $D015		; Disable sprites
    ;LDA #$00		; Disable raster interrupts
    STA $D01A
    SEI
    LDA	#$10		; Triangle wave on channel 1 / gate off
    STA	SIDREG+4

    LDA $D011
    AND #$7F
    STA $D011
    LDA #$33		; Set raster interrupt to line 51
    STA $D012

    LDA #<c84_irq1
    STA $FFFE		;$0314
    LDA #>c84_irq1
    STA $FFFF		;$0315

    LDA #$01
    STA $D01A		; Enable raster interrupts
;
    LDA $D011
    AND #%01101111	; Disable the screen
    STA $D011
;

    LDA #$00		; Set keyboard matrix for direct access
    STA $DC03		; port b ddr (input)
    LDX #$FF
    STX $DC02		; port a ddr (output)
;	LDA #$00
    STA $DC00

-	LDA $DC01
    CMP #$FF
    BNE -			; Wait for the last key to be released

    +DisKernal x
    CLI
    INC STREAMFLAG

    LDA #50			; First sync will be sent after 50 frames at the start
    STA SIDSTREAM_SYNC

    ; Wait remote stop <<<<<<<<<
-	LDA STREAMFLAG
    ;BNE -
    BEQ +
;!if _HARDTYPE_ != 56 {
    ;JSR $F142		; Read the keyboard buffer
    LDA $DC01
    CMP #$FF
    BEQ -			; No key pressed, recheck STREAMFLAG
    LDA #$FF
    STA STREAMFLAG	; Abort stream
    ;JSR	SendByte
    ;STA T232DATA
    CMP #$03		; RUN/STOP?
;}
    BNE -
    LDA #$01		;exit to BASIC
    ORA FLAGS1
    STA FLAGS1
    DEC STREAMFLAG


+	LDA #$00		; Disable raster interrupts
    STA $D01A
    SEI

    LDA #$10
    ORA $D011
    AND #%01111111
    STA $D011		; Enable screen

    LDA #<Irq
    STA $0314
    LDA #>Irq		; Restore normal IRQ routine
    STA $0315

    +EnKernal a

    LDA #251
    STA $D012

    LDA #$01
    STA $D01A		; Enable raster interrupts

    ;Reinit the SID
    JSR InitSID

    CLI
    JMP CmdFE		; Exit command mode

SIDSTREAM_SYNC
!byte	$00


;////////////////////////////////////////////////////////////////////////////////////
; 133: Set the order the SID registers are written. 25 parameter bytes

Cmd85
    SEI
    +DisKernal x
    LDY #$00
--	TYA
    PHA
-	LDA $D012
    CMP #251
    BCC -
    JSR ReadByte
    BCC -
    PLA
    TAY
    LDA RXBYTE
    STA regtable,Y		; Store in the register table
    INY
    CPY #$19
    BNE --				; Repeat until all 25 parameters are read
    +EnKernal a
    CLI
    RTS

;////////////////////////////////////////////////////////////////////////////////////
; 134: Start a file transfer
Cmd86
    SEI
    +DisRoms a			;DisKernal
    JSR _Cmd86
    +EnKernal a
    CLI
    JMP CmdFE			; Exit command mode

;///////////////////////////////////////////////////////////////////////////////////
; 144: Returns to the default text mode, requires 3 parameter bytes
;      Page (not used), border color, background color

Cmd90
    JSR	GetFromPrBuffer	; Reads a byte from the print buffer
    ;Página - Descartado
    JSR	GetFromPrBuffer	; Reads a byte from the print buffer
    STA	$D020
    JSR	GetFromPrBuffer	; Reads a byte from the print buffer
    STA	$D021
    LDA	#22				; Switch to text mode (uppercase/lowercase)
    STA	$D018
    LDA	#$08			; Disable multicolor mode
    STA	$D016
    LDA	#$1F			; Clear bit 6 (extended color mode) and 5 (bitmap mode)
    AND	$D011
    STA	$D011
    RTS

;///////////////////////////////////////////////////////////////////////////////////
; 145: Switch to bitmap hires mode, requires 2 parameter bytes
;      Page (not used), border color

Cmd91
    JSR	GetFromPrBuffer	; Reads a byte from the print buffer
    JSR	GetFromPrBuffer	; Reads a byte from the print buffer
    STA	$D020
    LDA	#$08
    ORA	$D018
    STA	$D018
    LDA	#$08			; Disable multicolor
    STA	VMODE
    STA	$D016
    ; Switch to bitmap mode
    LDA #%00111011
    STA	$D011
    RTS

;///////////////////////////////////////////////////////////////////////////////////
; 146: Switch to bitmap multicolor mode, requires 3 parameter bytes
;      Page (not used), border color, background color

Cmd92
    JSR	GetFromPrBuffer	; Reads a byte from the print buffer
    JSR	GetFromPrBuffer	; Reads a byte from the print buffer
    STA	$D020
    JSR	GetFromPrBuffer	; Reads a byte from the print buffer
    STA	$D021
    LDA	$D018
    ORA	#$08
    STA	$D018
    LDA	#$18			; Set multicolor bitmap mode
    STA VMODE
    ; ORA	$D016
    STA	$D016
    ; Switch to bitmap mode
    LDA #%00111011
    STA	$D011
    RTS

;///////////////////////////////////////////////////////////////////////////////////
; 152: Clears the graphic screen
Cmd98
    SEI
    +DisKernal a
    JSR	BMCLR
    +EnKernal a
    CLI
    RTS

;///////////////////////////////////////////////////////////////////////////////////
; 153: Set Pen color
; Parameters: Pen, Color
Cmd99:
    JSR GetFromPrBuffer	; Pen
    TAY	; Save it
    JSR GetFromPrBuffer	; Color
    TAX
    TYA
    BNE +
    STX $D021			; Pen 0 (BG)
    STX UPBGC
    RTS
+	CMP #$01
    BNE +
    TXA
    ASL
    ASL
    ASL
    ASL					; Color to upper nibble
    TAX
    LDA FG_BG			; Pen 1 (FG)
    AND #$0F
    STX FG_BG
    ORA	FG_BG
    STA FG_BG
    LDA FG_MC1
    AND #$0F
    STX FG_MC1
    ORA FG_MC1
    STA FG_MC1
    RTS
+	CMP #$02
    BNE +
    LDA FG_MC1			; Pen 2 (MC1)
    AND #$F0
    STX FG_MC1
    ORA FG_MC1
    STA FG_MC1
    RTS
+	CMP #$03
    BNE +
    STX MC2			; Pen 3 (MC2)
+	RTS

;Color nibbles
FG_BG	!byte $10
FG_MC1	!byte $12
MC2		!byte $03

;///////////////////////////////////////////////////////////////////////////////////
; 154: Plot point
; Parameters: Pen, X(16bit), Y(16bit)
Cmd9A:
    LDX #$04
    JSR GetGfxParms
    JSR _bmmode			; Bitmap mode or split screen active?
    BEQ +
    SEI
    +DisKernal a
    JSR	BMPLOT			; Plot point
    +EnKernal a
    CLI
+	RTS

_bmmode:
    LDA $D011
    AND #$20
    BNE +				; Bitmap mode? yes -> exit
    LDA FLAGS1
    AND #$10			; Split screen enabled?
+	RTS

;///////////////////////////////////////////////////////////////////////////////////
; 155: Line
; Parameters: Pen, X1(16bit), Y1(16bit), X2(16bit), Y2(16bit)
Cmd9B:
    LDX #$08
    JSR GetGfxParms
    JSR _bmmode			; Bitmap mode or split screen active?
    BEQ +
    SEI
    +DisKernal a
    JSR	BMLINE			; Draw line
    +EnKernal a
    CLI
+	RTS

;///////////////////////////////////////////////////////////////////////////////////
; 156: Box
; Parameters: Pen, X1(16bit), Y1(16bit), X2(16bit), Y2(16bit), Fill
Cmd9C:
    LDX #$08
    JSR GetGfxParms
    JSR	GetFromPrBuffer	; Fill flag
    CLC
    BEQ +
    SEC
+	JSR _bmmode			; Bitmap mode or split screen active?
    BEQ +
    SEI
    +DisKernal a
    JSR BMRECT
    +EnKernal a
    CLI
+	RTS

;///////////////////////////////////////////////////////////////////////////////////
; 157: Circle
; Parameters: Pen, center X(16bit), center Y(16bit), radius X(16bit), radius Y(16bit)
Cmd9D:
    LDX #$08
    JSR GetGfxParms
    JSR _bmmode			; Bitmap mode or split screen active?
    BEQ +
    SEI
    +DisKernal a
    JSR BMELLIPSE
    +EnKernal a
    CLI
+	RTS

;///////////////////////////////////////////////////////////////////////////////////
; 158: Fill
; Parameters: Pen, X(16bit), Y(16bit)
Cmd9E:
    LDX #$04
    JSR GetGfxParms
+	JSR _bmmode			; Bitmap mode or split screen active?
    BEQ +
    SEI
    +DisKernal a
    JSR BMPAINT			; PAINT
    +EnKernal a
    CLI
+	RTS

; Get graphic command parameters
; Pen color and coordinates
; x = number of coordinates
GetGfxParms:
    STX .gp+1
    JSR GetFromPrBuffer	; Pen
    STA CCOL
    LDY #$00
-	JSR GetFromPrBuffer ; Get coordinates
    STA XPOS,Y
    INY
.gp	CPY #$04
    BNE -
    RTS

;///////////////////////////////////////////////////////////////////////////////////
; 160: Selects the screen as the output for the received characters
CmdA0
    LDA	FLAGS1
    AND	#%10111111	; Switch to screen mode, Setting FLAGS1 bit 6 to 0
    STA	FLAGS1		; and exits command mode
    JMP	CmdFE

;///////////////////////////////////////////////////////////////////////////////////
; 161: Selects the voice synthesizer as output for the received characters
CmdA1
    LDA	FLAGS1
    ORA	#%01000000	; Switch to voice mode, Setting FLAGS1 bit 6 to 1
    STA	FLAGS1		; and exits command mode
    JMP CmdFE

;///////////////////////////////////////////////////////////////////////////////////
; 162: Requests the terminal's ID and version

CmdA2
    SEI
!if _HARDTYPE_ = 56 {
    +DisKernal x
}
    LDY #00
    STY $D015		; Disable Sprites
-	LDA IDString,Y
!if _HARDTYPE_ = 56 {
    JSR SendByte
} else {
    JSR SendID
}
    INY
    CPY #24
    BNE -
!if _HARDTYPE_ = 56 {
    +EnKernal a
}
    CLI
    RTS             ;JMP	ExitIrq

;///////////////////////////////////////////////////////////////////////////////////
; 163: Queries terminal if a command is implemented, requires 1 parameter: Command #
;	   Returns number of parameters if command exist, or bit-7 = 1 if not.

CmdA3
    JSR GetFromPrBuffer ; Reads a byte from the print buffer / Command #
    SEI
    BPL +				; If it's not a command, replace with unimplemented command ($8F)
    CMP #MAXCMD+1
    BCC ++				; Is it less than or equal to the highest implemented command?
+	LDA #$8F			; Invalid command, replace with unimplemented command ($8F)
++	AND #%01111111		; -128
    TAY
    LDA CmdParTable,Y	; Get parameter count/Command implemented
!if _HARDTYPE_ = 56{
    +DisKernal x 
    JSR SendByte
    +EnKernal a
} else {
    JSR SendID
}
    CLI
    RTS


;///////////////////////////////////////////////////////////////////////////////////
; 176: Sets cursor position, requires two parameter bytes: Column, row
; 	   Relative to the current text window

CmdB0
    JSR StopCRSR
    JSR	GetFromPrBuffer	; Reads a byte from the print buffer / Column
    CMP #39				; Greater than 39?
    BCC	+				; No, save it, get row
    LDA #39				; Yes, force 39
+	PHA					; temp save
    JSR	GetFromPrBuffer	; Reads a byte from the print buffer / Row
    CLC					; 0.13 relative position
    ADC WTOP			; 0.13 relative position
    TAX
    CPX WBOTTOM			; Greater than WBOTTOM?
    BCC +				; No, continue
    LDX WBOTTOM			; Yes, force WBOTTOM
;+	CPX WTOP			; 0.12 absolute position
;	BCS +				; 0.12 absolute position
;	LDX WTOP			; 0.12 absolute position
+	PLA
    TAY					;LDY TEMP1
    CLC
    JSR $E50A			; Set cursor position
    JSR StartCRSR
    JMP	CmdFE			; Exit command mode


;///////////////////////////////////////////////////////////////////////////////////
; 177:	Fill a row with the selected character (screen code) cursor is not moved
;		Requires 2 parameter bytes: Row, screen_code

CmdB1
    JSR StopCRSR
    JSR GetFromPrBuffer ; Reads a byte from the print buffer / Row
    CMP #$24			; Greater than 24?
    BCC +				; No, continue
    LDA #$24			; Yes, force 24
+	TAX
    LDA $ECF0,X			; Get the row address low byte from the ROM table
    STA .cb11+1			; Screen
    STA .cb12+1			; ColorRAM
    LDA $D9,X
    AND #$03
    ORA #$04			; Row address high byte
    STA .cb11+2			; Screen
    EOR #$DC
    STA .cb12+2			; ColorRAM
    
    JSR GetFromPrBuffer ; Reads a byte from the print buffer / screen_code

    TAY					; Save screen_code

    ; Fill row
    LDX #39
.cb11
    STA $0400,X
    LDA $0286			; Current Color
.cb12
    STA $D800,X	
    TYA
    DEX
    BPL .cb11

    JMP StartCRSR
    
;	RTS



;///////////////////////////////////////////////////////////////////////////////////
; 178: Set the cursor enable status, requires a single parameter byte

CmdB2
    LDA FLAGS1
    ORA #%00001000
    TAY
    JSR	GetFromPrBuffer	; Reads a byte from the print buffer
    BNE	CrSr00			; IF not $00 continue on CrSr00
    JSR StopCRSR
    LDA FLAGS1
    AND #%11110111
    TAY
CrSr00
    STY FLAGS1
    RTS             	;JMP ExitIrq

;///////////////////////////////////////////////////////////////////////////////////
; 179: Split screen, requires 2 parameters, mode/row and background colors

UPBGC:
!byte $00				; Background color for the upper part of the split
BTBGC:
!byte $00				; Background color for the bottom part of the split
VMODE:
!byte $00				; Video mode for the upper part of the split

CmdB3
    JSR GetFromPrBuffer
    BEQ b3cancel
    BMI +
    LDX #%00001000
    BNE ++
+	LDX #%00011000
++	STX VMODE
    AND #$7F			; Remove mode bit
    STA WTOP			; Set text window
    ASL
    ASL
    ASL					; .A*8
    CLC
    ADC #$30			; +48 = Scanline-2
    STA SPLITRST
    JSR GetFromPrBuffer
    STA UPBGC
    LSR
    LSR
    LSR
    LSR
    STA BTBGC
    LDA #%00010000
    ORA FLAGS1
    STA FLAGS1
    LDY #$00
    LDX WTOP
    CLC
    JMP $E50A			; Set cursor position
;	RTS
b3cancel				; Cancel split screen
    JSR GetFromPrBuffer	; We had an orphan parameter before?
b3cancel2
    LDA #%11101111
    AND FLAGS1
    STA FLAGS1
    LDA #$00
    STA WTOP			; Set text window
    RTS

;---------------------------------
; Split screen interrupt routine

IrqB3:
    LDY BTBGC
    LDX $D012
-	CPX $D012
    BEQ -				; Synchronize jitter
    
    LDX #7				;2
-	DEX					;2
    BNE -				;3

    ;NOP				;<----
    ;LDY BTBGC			;4
    ;NOP
    ;NOP

    ;LDA #$FF			;2
    ROL $D019			;4
;<- 50-55
    NOP
    NOP
    LDA #%00011011		;2 Text mode
    STA $D011			;4
    LDA #%11001000		;2
    STA $D016			;4 Disable multicolor
    ;LDA BTBGC			;4
    LDA	#22				;2 Switch to text mode (uppercase/lowercase)
    STA	$D018			;4
    STY $D021			;4 Bottom section background color

    LDA #251			;2
    STA $D012			;4

    LDA #<Irq
    STA $0314
    LDA #>Irq
    STA $0315

    JMP $EA81


;///////////////////////////////////////////////////////////////////////////////////
; 180: Get cursor position, returns 2 bytes, column and row. Exit CMD mode

CmdB4
    SEI
    SEC
    JSR $E50A			; Get cursor position
    TXA
    SEC
    SBC WTOP
    PHA
    TYA					; Column
    SEC
    SBC WTOP
!if _HARDTYPE_ = 56{
    +DisKernal x 
    JSR SendByte
    +EnKernal a
} else {
    JSR SendID
}
    PLA					; Row
!if _HARDTYPE_ = 56{
    +DisKernal x 
    JSR SendByte
    +EnKernal a
} else {
    JSR SendID
}
    CLI
    JMP CmdFE

;///////////////////////////////////////////////////////////////////////////////////
; 181: Set text window, requires 2 parameters, top and bottom rows

CmdB5
    JSR GetFromPrBuffer
    BPL +
    LDA #$00
+	CMP #24
    BCC +
    LDA #24
+	STA WTOP
    JSR GetFromPrBuffer
    TAY
    BPL +
    LDY #$00
+	CPY #24
    BCC +
    LDY #24
+	INY
    STY WBOTTOM
    LDY #$00
    LDX WTOP
    CLC
    JMP $E50A		; Set cursor position
    ;RTS

;///////////////////////////////////////////////////////////////////////////////////
; 182: Scroll text window, requires 1 parameter: rows to scroll, signed byte
CmdB6
    JSR GetFromPrBuffer
    BEQ ++
    BPL +
    ;Scroll up
    EOR #$FF
    TAY
    INY
-	JSR WinScrollU
    DEY
    BNE -
    BEQ ++
+	TAY
-	JSR WinScroll
    DEY
    BNE -

++	RTS

;///////////////////////////////////////////////////////////////////////////////////
; 183: Set Ink color, requires 1 parameter: Color index
CmdB7
    JSR GetFromPrBuffer
    AND #$0F
    STA $0286
    JMP CmdFE

;///////////////////////////////////////////////////////////////////////////////////
; 254: Exit command mode, setting FLAGS1 bit 7 to 0
CmdFE
    LDA	FLAGS1		
    AND	#%01111111
    STA	FLAGS1
    RTS


; Commands routine pointer table, unimplemented commands point to CMDOFF
CmdTable:
    !word Cmd80,Cmd81,Cmd82,Cmd83,Cmd84,Cmd85,Cmd86,CmdFE,CmdFE,CmdFE,CmdFE,CmdFE,CmdFE,CmdFE,CmdFE,CmdFE
    !word Cmd90,Cmd91,Cmd92,CmdFE,CmdFE,CmdFE,CmdFE,CmdFE,Cmd98,Cmd99,Cmd9A,Cmd9B,Cmd9C,Cmd9D,Cmd9E,CmdFE
    !word CmdA0,CmdA1,CmdA2,CmdA3,CmdFE,CmdFE,CmdFE,CmdFE,CmdFE,CmdFE,CmdFE,CmdFE,CmdFE,CmdFE,CmdFE,CmdFE
    !word CmdB0,CmdB1,CmdB2,CmdB3,CmdB4,CmdB5,CmdB6,CmdB7

; Command parameter number table.
; bit-7 = 1 : Parameter not implemented
CmdParTable:
    !byte $02  ,$01  ,$02  ,$00  ,$00  ,$00  ,$00  ,$80  ,$80  ,$80  ,$80  ,$80  ,$80  ,$80  ,$80  ,$80
    !byte $03  ,$02  ,$03  ,$80  ,$80  ,$80  ,$80  ,$80  ,$00  ,$02  ,$05  ,$09  ,$0A  ,$09  ,$05  ,$80
    !byte $00  ,$00  ,$00  ,$01  ,$80  ,$80  ,$80  ,$80  ,$80  ,$80  ,$80  ,$80  ,$80  ,$80  ,$80  ,$80
    !byte $02  ,$02  ,$01  ,$02  ,$00  ,$02  ,$01  ,$01