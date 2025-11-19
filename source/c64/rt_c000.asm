_CODESTART_
!pseudopc $C000 {
    ;*= $C000

;///////////////////////////////////////////////////////////////////////////////////
; START
;///////////////////////////////////////////////////////////////////////////////////

CODESTART:
    JMP	MainPrg		; Program starts on MainPrg

!fill $2A, $00		; Space for variables
    ;*= $C02E

;///////////////////////////////////////////////////////////////////////////////////
; SUBROUTINES
;///////////////////////////////////////////////////////////////////////////////////

!if _HARDTYPE_ != 56 {
;///////////////////////////////////////////////////////////////////////////////////
; SendByte, .A: byte to be sent

SendByte
    RTS			; 2


;///////////////////////////////////////////////////////////////////////////////////
; ReadByte, receives a byte from rs232 and stores it in RXBYTE
;---------------------------------------------------------------------------------------

!if _HARDTYPE_ = 232{
    _RBdelay = $0056	; 86uS
}
!if _HARDTYPE_  = 1541{
    _RBdelay = $0137	; 311uS
}
!if _HARDTYPE_ = 38{
    _RBdelay = $0078	; 120uS
}

ReadByte
    LDA	FLAGS1		; Ignore reception if the terminal is starting up
    AND	#%00000010
    BNE	CancelRX
readbytef
rb1h:
    LDA #>_RBdelay
    STA $DD05
rb1l:
    LDA #<_RBdelay
    STA $DD04
    LDA	$DD0D		; 4 Clear interrupt bits(CIA2: NMI)
    LDA	#$19		; 2 Force load and start Timer A
    STA	$DD0E		; 4
EnRTS
    LDA	#%00001011	; no parity, no echo, no tx irq (rts=0, enables reception), no rx irq, rx enabled (dtr=0)
_acomm1
    STA	T232COMMAND
WaitRX1
    LDA	$DD0D		; 4 Timer A not elapsed yet
    AND	#$01		; 2
    BEQ	WaitRX1		; 2 back to WaitRX1 and waits to disable RTS at half a character

DisRTS
    LDA	#%00000011	; no parity, no echo, no tx irq (rts=1, disables reception), no rx irq, rx enabled (dtr=0)
_acomm2
    STA	T232COMMAND
!if _HARDTYPE_ = 232{
    LDY #$64		; 2
}
!if _HARDTYPE_ = 1541{
    LDY #$13
}
!if _HARDTYPE_ = 38{
    LDY #$64		; 2
}
WaitRX2				; wait for at least 1mS
_astat1
    LDA	T232STATUS	; 4 Byte received?
    AND	#%00001000	; 2
    BNE	Received	; 3 
    DEY				; 2
    BNE WaitRX2		; 3
;	LDA	$DD0D		; 4 if Timer A not elapsed
;	AND	#$01		; 2
;	BEQ	WaitRX2		; 2 back to WaitRX2
CancelRX
    LDA	#$00		; 2 Store 0 in RXBYTE
    STA	RXBYTE		; 4
    CLC			; 2 CARRY = 0 (no byte received)
    RTS			; 6
Received
_adata1
    LDA	T232DATA	; 4 .A= Received byte
    STA	RXBYTE		; stored in RXBYTE
    SEC			; 2 CARRY = 1 (byte received)
    RTS			; 6
}

!if _HARDTYPE_ != 56 {
;//////////////////////////////////////////////////////////////////////////////////////////
; TurboRX, receives a byte stream and plays it as nibbles through the SID volume register
;------------------------------------------------------------------------------------------

TurboRX
    LDA	#$00		; Set keyboard matrix for direct read
    STA	$DC03		; port b ddr (input)
    LDX	#$FF
    STX	$DC02		; port a ddr (output)
    STA	$DC00

    LDA	#%00001011	; no parity, no echo, no tx irq (rts=0, enable reception), no rx irq, rx enabled (dtr=0)
_acomm3
    STA	T232COMMAND
TurboLoop
    TXA				; 2 
    AND	#$0F		; 2
    STA	SIDREG + 24	; 4 Write the first sample to the SID
    STA	$D020		; 4 <-
;	LDA	#$00		; 2 Set Timer A to  75 ($004B) microseconds
;	STA	$DD05		; 4
;!if _HARDTYPE_ = 232 {
;	LDA	#$4B		; 2
;}
;!if _HARDTYPE_ = 38 {
;DD04_1:
;    LDA #$60
;}
;	STA	$DD04		; 4
;	LDA	$DD0D		; 4 Clear interrupt register (CIA2: NMI)
;	LDA	#$19		; 2 Force load and start Timer A
;	STA	$DD0E		; 4 <-26 total cycles

    TXA				; 2 Prepare second sample
    ROR				; 2
    ROR				; 2
    ROR				; 2
    ROR				; 2
    AND	#$0F		; 2
    TAX				; 2	<-18 cycles until here
TRXWait1
; Wait 86 - 16 - 18 cycles for 11520Khz
; Wait 130 - 16 - 18 cycles for 7680KHz
!if _HARDTYPE_ = 232 {
    LDY #$0A	; 2
}
!if (_HARDTYPE_ = 38) OR (_HARDTYPE_ = 1541) {
    LDY #$12
}
-	DEY			; 2
    BNE -		

;	LDA	$DD0D		; 4 If Timer A didnt elapse
;	AND	#$01		; 2
;	BEQ	TRXWait1	; 2 go back to TRXWait1 and wiat
    STX	SIDREG + 24	; 4 Write second sample
    STX	$D020		; 4
TRXWait2
-
_astat2
    LDA	T232STATUS	; 4 Wait for a character
    AND	#%00001000	; 2
    BEQ	-			; 3
_adata2
    LDA	T232DATA	; 4 .A = Received character
    TAX				; 2

    BIT $DC01		; 4 Key press?
    BMI +			; 3
    LDA #$FF		; Yes, send $FF
_adata3
    STA T232DATA
+	BNE	TurboLoop	; 3

TurboExit
    LDA	#%00000011	; no parity, no echo, no tx irq (rts=1, reception disabled), no rx irq, rx enabled (dtr=0)
_acomm4
    STA	T232COMMAND
    RTS

;////////////////////////////
; Init ACIA
;////////////////////////////
ACIAinit:
    LDA	#%00000010	; no parity, no echo, no tx irq (rts=1), no rx irq, rx disabled (dtr=1)
_acomm5
    STA	T232COMMAND
!if _HARDTYPE_ = 232 {
    LDA	#%00010000	; 1 stop bit, 8 data bits, enhanced speed
}
!if (_HARDTYPE_ = 38) OR (_HARDTYPE_ = 1541) {
    LDA #%00011111	; 1 stop bit, 8 data bits, baud rate generator, 38400 bps
}
_actrl1
    STA	T232CONTROL
!if _HARDTYPE_ = 232 {
    LDA	#%00000010	; 57600 bps
_aspd1
    STA	T232ENSPEED
}
    RTS
}

;///////////////////////////////////////////////////////////////////////////////////
; Main Program
;///////////////////////////////////////////////////////////////////////////////////

MainPrg
    JSR $E544		; Clear Screen (Makes sure the Screen link table is valid from here on)
    LDA	#%01111111
    STA	$DC0D		; "Switch off" interrupts signals from CIA-1
    STA	$DD0D		; "Switch off" interrupts signals from CIA-2
    SEI				; Disable IRQs
    LDA	#$00
    STA	CMDFlags	; Reset Command flags
    LDA	$DC0D		; Clear interrupt register (CIA1: IRQ)
    LDA	$DD0D		; (CIA2: NMI)
!if _HARDTYPE_ = 56 {
!ifdef _SYNTH_ {
    LDA	#<StartBit_	; Set the NMI vector to StartBit_ (microsint detection)
    STA	$FFFA		;$0318
    LDA	#>StartBit_
    STA	$FFFB		;$0319
}
}
!if _HARDTYPE_ = 56 {
    LDA	#$06		; Set PB1 (RTS) and PB2 (DTR) as outputs
    STA	$DD03
    LDA #$02
    STA	$DD01		; 4
} ;else {
;	LDA	#$04		; 2 Set RTS to 1 (and DTR to 0)
;}

    JSR InitSID

    LDA	#$08		; Set Timer A mode to one-shot 
    STA	$DD0E
    LDA	#$00
    STA	$D020
    STA	$D021

!if _HARDTYPE_ != 56{
    JSR ACIAinit	; Init ACIA
}
    LDX	#$16

-	LDA	#$00		; Init the voice, print and reception buffers
    STA SPBUFFERCNT,X
    DEX
    BPL -

    LDA	#%00001010	; Initializing the terminal, DTR disable, cursor enabled
    STA	FLAGS1
    LDA	#32			; Writes an space as initial character under the cursor
    STA	CRSRCHAR
    LDA	#$01		; Init BLOCKPTR to $0801 (BASIC text area)
    STA	BLOCKPTR
    LDA	#$08
    STA	BLOCKPTR+1
    LDA #25
    STA WBOTTOM

!ifdef _SYNTH_ {
!if _HARDTYPE_ = 56 {
;///////////////////////////////////////////////////////////////////////////////////
; Microsint detection
;///////////////////////////////////////////////////////////////////////////////////

ChkUSint
;JMP	ConfigVIC
    LDA #$00		; Disable raster interrupt
    STA $D01A
    LDA	$D011		; Disable VIC II screen
    AND	#$EF
    STA	$D011

;	LDA	#$00		; Enables de voice synth on ReadByte
;	STA	RBDTR

    +DisKernal x

    LDA	#0			; Send NUL
    JSR	SendByte
    LDA	#0			; Send NUL
    JSR	SendByte
    LDA	#27			; Send ESC
    JSR	USintDet	; Receive reply (if echo is disabled, there'll be no reply)
    LDA	#"V"		; Send "V"
    JSR	USintDet	; Receive reply, if it is not "H", continues on ConfigVIC
    LDA	RXBYTE
    CMP	#$48
    BNE	ConfigVIC
    STA	VERSION		; Stores "H" in VERSION
;	JSR	CHROUT
    LDA	#0			; Sends NUL
    JSR	USintDet
    LDA	RXBYTE		; Stores the reply in VERSION+1 ("R"|"D")
    STA	VERSION+1
;	JSR	CHROUT
    LDA	#0			; Sends NUL
    JSR	USintDet
    LDA	RXBYTE		; Stores the reply in VERSION+2 ("4"|"6"|"1")
    STA	VERSION+2
;	TAX
;	LDA	#$00
;	JSR	$BDCD
    LDA	#0			; Sends NUL
    JSR	USintDet
    LDA	RXBYTE		; Stores the reply in VERSION+3 (version 1)
    STA	VERSION+3
;	TAX
;	LDA	#$00
;	JSR	$BDCD
    LDA	#0			; Sends NUL
    JSR	USintDet
    LDA	RXBYTE		; Stores the reply in VERSION+4 (version 2)
    STA	VERSION+4
;	TAX
;	LDA	#$00
;	JSR	$BDCD
    LDA	#0			; Sends NUL
    JSR	USintDet
    LDA	RXBYTE		; Stores the reply in VERSION+5 (version 3)
    STA	VERSION+5
    LDA	#127		; Sends DEL (empties the buffer)
    JSR	SendByte
    LDA	#0			; Envia el caracter NUL
    JSR	SendByte
    LDA	FLAGS1		; Set flag enabling microsint voice messages
    ORA	#%00000100
    STA	FLAGS1
}
}

ConfigVIC
!if _HARDTYPE_ = 56 {
    +EnKernal a
    LDA	#<StartBit	; Sets the NMI vector to StartBit (ReadByte)
    STA	$FFFA		;$0318
    LDA	#>StartBit
    STA $FFFB		;$0319
    LDA	#$04		; Sets RTS to 0 and DTR to 1, to enable RS232
    STA	$DD01
}
    LDA	#$10		; Enables VIC II screen
    ORA	$D011
    AND	#%01111111	; Clear most significant bit in VIC's raster register
    STA	$D011
    LDA	#251		; Set the raster line number where interrupt should occur
    STA	$D012
    LDA	#<Irq		; Set the interrupt vector to point to interrupt service routine below
    ;STA $FFFE
    STA	$0314
    LDA	#>Irq
    ;STA $FFFF
    STA	$0315
    LDA	#%00000001	; Enable raster interrupt signals from VIC
    STA	$D01A

    CLI
!ifdef _SYNTH_ {
    LDA	FLAGS1		; If voice messages are disabled, continues on +
    AND	#%00000100
    BEQ	+
    LDX	#<VersionSp	; Pointer to VersionSp string
    ;STA	SCopyLoop + 1
    LDY	#>VersionSp
    ;STA	SCopyLoop + 2
    JSR	SpeakText	; and it's added to the voice buffer
}
+	LDX	#<Version	; Pointer to the Version string (RETROTERM...)
    ;STA	AddTLoop + 1
    LDY	#>Version
    ;STA	AddTLoop + 2
    JSR	AddText		; and it's added to the print buffer
    LDA	#1			; Speed: 1 character per frame
    STA	PRSPEED
    STA	TIMER1
    ;JSR	StopCRSR
    JSR	PrintBuffer	; Process the print buffer
    ;JSR	StartCRSR

    JSR WaitNoChar	; Waits for one frame and turns off the sound

    LDA	#100		; Wait 2 seconds
    STA	PRSPEED
    STA	TIMER1
    LDA	#0			; Inits the cursor timer so it starts in the ON state
    STA	CRSRTIMER
Wait1	
    JSR	BlinkCRSR	; Process the cursor blinking
    LDA	TIMER1
    BNE	Wait1
!ifdef _SYNTH_ {
    LDA	FLAGS1		; If voice messages are disabled, continues on NoSpeech
    AND	#%00000100
    BNE	+
    JMP	NoSpeech
+	LDX	#<Sp00		; Pointer to the Sp00 string
    ;STA	SCopyLoop + 1
    LDY	#>Sp00
    ;STA	SCopyLoop + 2
    JSR	SpeakText	; and it's added to the voice buffer
    LDX	#<Msg00		; Pointer to the Msg00 string (MICROSINT DETECTADO)
    ;STA	AddTLoop + 1
    LDY	#>Msg00
    ;STA	AddTLoop + 2
    JSR	AddText		; and it's added to the print buffer
    LDA	#1			; Speed: 1 character per frame
    STA	PRSPEED
    STA	TIMER1
    ;JSR	StopCRSR
    JSR	PrintBuffer	; Process the print buffer
    ;JSR	StartCRSR

    JSR WaitNoChar	; Waits for one frame and turns off the sound

    LDA	#75			; Wait 1.5 seconds
    STA	PRSPEED
    STA	TIMER1
    LDA	#0			; Inits the cursor timer so it starts in the ON state
    STA	CRSRTIMER
Wait2	
    JSR	BlinkCRSR	; Process the cursor blinking
    LDA	TIMER1
    BNE	Wait2

    LDX	#<Sp01		; Pointer to the Sp01 string
    ;STA	SCopyLoop + 1
    LDY	#>Sp01
    ;STA	SCopyLoop + 2
    JSR	SpeakText	; and it's added to the voice buffer
    LDX	#<Msg01		; Pointer to the Msg01 string
    ;STA	AddTLoop + 1
    LDY	#>Msg01
    ;STA	AddTLoop + 2
    JSR	AddText		; and it's added to the print buffer
    LDA	#1			; Speed: 1 character per frame
    STA	PRSPEED
    STA	TIMER1
    ;JSR	StopCRSR
    JSR	PrintBuffer	; Process the print buffer
    ;JSR	StartCRSR

    JSR WaitNoChar	; Waits for one frame and turns off the sound

    LDA	#25			; Waits 1/2 a second
    STA	PRSPEED
    STA	TIMER1
    LDA	#0			; Inits the cursor timer so it starts in the ON state
    STA	CRSRTIMER
Wait3
    JSR	BlinkCRSR	; Process the cursor blinking
    LDA	TIMER1
    BNE	Wait3
}

NoSpeech

    SEI
    +DisKernal x
    JSR SpriteSetup
    ; LDA $07F8
    ; EOR #$03
    ; STA $07F8
    +EnKernal a
    CLI

    LDX	#<Msg06		; Pointer to the Msg06 string (credits/Turbo56K version)
    ;STA	AddTLoop + 1
    LDY	#>Msg06
    ;STA	AddTLoop + 2
    JSR	AddText		; and it's added to the print buffer
    LDA	#0			; Speed: max
    STA	PRSPEED
    STA	TIMER1
    ;JSR	StopCRSR
    JSR	PrintBuffer	; Process the print buffer

    LDA	#0			; Inits the cursor timer so it starts in the ON state
    STA	CRSRTIMER
    LDA	FLAGS1		; The terminal has finished its initialization
    AND	#%11111101
    STA	FLAGS1
PrintRX
    LDA	PRBUFFERCNT	; If the print buffer is empty, continue on Blink
    BNE +
    LDA TIMER1		; If TIMER1 = 0 turn off the print beep
    BNE +
    JSR NoChar
    BNE Blink
    ;BEQ	Blink
+	LDA	TIMER1		; If we're not printing (TIMER1<>0), continue on Blink
    BNE	Blink
    ;JSR	StopCRSR
    JSR NoChar
    JSR	PrintBuffer	; Process the print buffer
    ;JSR	StartCRSR
    INC TIMER1
Blink
    LDA	#%00000001	; Check if we must return to BASIC
    AND	FLAGS1
    BEQ	+
    JMP	ExitPrg		; if so, continue on ExitPrg to exit the program
+	JSR	BlinkCRSR	; else, process the cursor blink
    JMP	PrintRX		; and return to PrintRX

;///////////////////////////////////////////////////////////////////////////////////
; Init the SID
;///////////////////////////////////////////////////////////////////////////////////
InitSID
    +DisKernal x
    JSR RTTReset	; Reset register order for SID streaming
    +EnKernal a
    LDA	#$00		; Inits the SID
    STA	SIDREG+24	; Volumen = 0
    ;LDA	#$00	; Attack/decay = 0/0 on channels 1 & 2
    STA	SIDREG+5
    STA	SIDREG+12
    STA	SIDREG+13	; Sustain = 0 / Release = 0 on channels 2 (click) & 3 (Bell)
    STA	SIDREG+20
    STA SIDREG+23	; Filter disabled
    STA SIDREG+14
    LDA #$A0
    STA SIDREG+15	; Channel 3 (Bell) = ~2497 Hz
    LDA #09			; Attack/decay = 0/9 on channel 3
    STA	SIDREG+19
    LDA	#$F0		; Sustain = 15 / Release = 0 on channel 1 (beeps)
    STA	SIDREG+6
    LDA	#$10		; Triangle wave on channel 1 / gate off
    STA	SIDREG+4
    LDA	#$80		; Noise on channel 2 / gate off
    STA	SIDREG+11
    LDA	#$14		; Triangle wave on canal 3 (Bell) / ring modulation / gate off
    STA	SIDREG+18
    LDA	#$0F		; Channel 2 (click) frequency = 229,758 Hz
    STA	SIDREG+7
    STA	SIDREG+8
    
    LDX	#$FF		; Delay
--	LDY #$7F
-	DEY
    BNE	-
    DEX
    BNE --
    ;LDA	#$0F		; Volumen = 15
    STA	SIDREG+24
    RTS

;///////////////////////////////////////////////////////////////////////////////////
; Process the cursor blink
;///////////////////////////////////////////////////////////////////////////////////

BlinkCRSR
    LDA FLAGS1
    AND #%00001000
    BEQ BlinkEnd
    LDA	CRSRTIMER	; If it isn't the momento to reverse the cursor (CRSRTIMER<>0), continue on BlinkEnd
    BNE	BlinkEnd
    LDA	#20		; If CRSRTIMER got to 0, we renew it
    STA	CRSRTIMER
    LDX CRSRCOLOR
    LDY	CURRCOLUMN
    LDA	#%10000000	; and reverse the character under the cursor
    EOR	(CURRLINEPTR), Y
    STA	(CURRLINEPTR), Y
    BPL +
    LDX $0286
+   TXA
    STA ($F3),Y     ; Present color
BlinkEnd
    RTS

;///////////////////////////////////////////////////////////////////////////////////
; Disables the cursor, and restores the character under it
;///////////////////////////////////////////////////////////////////////////////////

StopCRSR
    LDY	CURRCOLUMN
    LDA	CRSRCHAR
    STA	(CURRLINEPTR), Y
    LDA CRSRCOLOR
    STA ($F3),Y
    RTS

;///////////////////////////////////////////////////////////////////////////////////
; Enables the cursor, and saves the character under it
;///////////////////////////////////////////////////////////////////////////////////

StartCRSR
    LDY	CURRCOLUMN
    LDA	(CURRLINEPTR), Y
    STA	CRSRCHAR
    LDA ($F3),Y
    STA CRSRCOLOR
    LDA	#0		; Inits the cursor timer so it starts in the ON state
    STA	CRSRTIMER
    RTS

;///////////////////////////////////////////////////////////////////////////////////
; Screen print routine, prints the full buffer
;///////////////////////////////////////////////////////////////////////////////////

PrintBuffer
    JSR StopCRSR
.pb0
    LDA	PRBUFFERCNT	; If the buffer is empty, continues on PrintEnd
    BEQ PrintEnd
    ;BNE +
    ;LDA #$01
    ;STA TIMER1
-	;LDA TIMER1		; If it's not the time to print (TIMER1<>0), waits
    ;BNE -
    ;JSR NoChar		; Mutes the print beep
    ;BNE	PrintEnd
+	LDA	TIMER1		; If its not the time to print (TIMER1<>0), returns to .pb0
    BNE	.pb0
    LDX	PRINDEXOUT
    ;LDA	#%11000000	; Checks the flags states
    BIT	FLAGS1
    BMI .pb2        ; Command mode? -> Parse comnands
    BVS	.pb4		; Voice mode, continue on .PB4
    LDA	PrBuffer, X
    CMP #$FF		; Check for commands
    BEQ .pb1

    CMP #$FE		; Check for command mode exit <- Captures extraneous $FE characters
    BEQ .pb2

    JSR	CharOut		;CHROUT replacement routine (Codebase)
    LDA SNDSTATUS
    BNE ++
    JSR Beep		; Print beep
++	INC	PRINDEXOUT
    DEC	PRBUFFERCNT
    LDA	PRSPEED		; Renew TIMER1 with PRSPEED
    STA	TIMER1
    JMP	.pb0		; Return to .pb0 to process the rest of the buffer
PrintEnd
;	LDA TEMPCNT2
;-	CMP TEMPCNT2
;	BEQ -
;	JSR NoChar
    JMP StartCRSR
;	RTS
; // Enter command mode
.pb1
    INC PRINDEXOUT
    DEC PRBUFFERCNT	; Skip the $FF character
    LDA FLAGS1
    ORA #%10000000  ; Enters command mode
    STA FLAGS1
    BNE .pb0
; Parse commands
.pb2
    JSR NoChar		; Mutes the print beep
    INC PRINDEXOUT
    DEC PRBUFFERCNT	; Update pointers	
    LDA PrBuffer,X
    BPL +			; Invalid command (bit7=0)
    CMP #MAXCMD+1
    BCC ++			; Is it less than or equal to the highest implemented command ($B6)?
+	LDA #$8F		; Invalid command, replace with unimplemented command ($8F)
++	AND #%01111111	; -128
    ASL
    TAY
    LDA CmdTable+1,Y
    STA .pb3+2
    LDA CmdTable,Y  ; Point the JSR to the command address (self-modifying) 
    STA .pb3+1
.pb3
    JSR CmdFE       ; Command call<<<<
    LDA #$00
    STA CMDFlags	; Command completed, reset CMDFlags
    JMP .pb0		; Return to .pb0 to process the rest of the buffer

.pb4                ; Insert byte into the voice buffer
    JSR NoChar		; Mute the print beep
    LDA PrBuffer,X
    CMP #$FF		; Check for commands
    BEQ .pb1
    INC PRINDEXOUT
    DEC PRBUFFERCNT
!ifdef _SYNTH_ {
    JSR AddToSpBuffer
}
    JMP .pb0

;///////////////////////////////////////////////////////////////////////////////////
; CHROUT replacement, equivalent to the Kernal routine but no quote mode, 40
; logical columns and text window support
; Petscii -> Screen code by Mace (from Codebase64)
;///////////////////////////////////////////////////////////////////////////////////
CharOut
    CMP #$20		; if A<32 then...
    BCC ddCtrl      ; Control characters->

    CMP #$60		; if A<96 then...
    BCC dd1

    CMP #$80		; if A<128 then...
    BCC dd2

    CMP #$a0		; if A<160 then...
    BCC ddCtrl      ; Control characters->

    CMP #$c0		; if A<192 then...
    BCC dd4

    CMP #$ff		; if A<255 then...
    BCC ddRev

    LDA #$7e		; A=255, then A=126
    BNE ddEnd

dd2	AND #$5f		; if A=96..127 then strip bits 5 and 7
    BNE ddEnd

dd4	EOR #$c0		; if A=160..191 then flip bits 6 and 7
    BNE ddEnd

dd1 AND #$3f		; if A=32..95 then strip bits 6 and 7
    BPL ddEnd		; <- you could also do .byte $0c here

ddRev
    EOR #$80		; flip bit 7 (reverse on when off and vice versa)
ddEnd
    LDX $C7
    BEQ +
    ORA #$80        ; Inverse video

+   LDY CURRCOLUMN
    LDX CURRLINE
    STA (CURRLINEPTR),Y	; Write character to screen
    JSR UCRAM           ; Update Color RAM (Was $E4DA, not working with older Kernals)
    INY
    CPY #40             ; Reached right border?
    BNE cu1				; No, go update screen pointers
    LDY #00             ; Wrap to column 0
    INX
    CPX WBOTTOM         ; Pass bottom window border?
    BCC cu1            	; No, go update screen pointers
    DEX
    JSR WinScroll       ; Scroll text window

cu1 STY CURRCOLUMN
    STX CURRLINE
    JSR $E9F0           ; Set start of line (.X = line)
    JSR $EA24           ; Synchronize color RAM pointer
ce0 RTS
ddCtrl ;Control chars
    CMP #$13			; Check for HOME
    BNE +				; No, next
    LDX WTOP
    LDY #$00
    BEQ cu1
+	CMP #$93			; Check for CLEAR
    BNE +				; No, next
    LDX WBOTTOM
-   DEX
    JSR $E9FF			; Clear Line
    CPX WTOP
    BNE -
    LDX WTOP
    LDY #$00
    BEQ cu1
+	CMP #$91			; Check for Cursor UP
    BNE +				; No, next
    LDX CURRLINE
    CPX WTOP			; Cursor at the top of the text window?
    BEQ ce0				; Yes, do nothing
    DEX
    BPL cu1+2
+	CMP #$11			; Check for Cursor DOWN
    BNE +				; No, next
    LDX CURRLINE
    INX
    CPX WBOTTOM     	; Cursor beyond the bottom of the text window?
    BNE cu1+2			; No, update pointers
    DEX
    JSR WinScroll		; Yes, scroll text window
    BNE cu1+2
+	CMP #$9D			; Check for Cursor LEFT
    BNE ++				; No, next
    LDX CURRLINE
    LDY CURRCOLUMN
    DEY
    BPL cu1         	; Cursor still on same row -> update pointers
    CPX WTOP
    BEQ +           	; Cursor is already at the text window's HOME
    DEX
    LDY #38         	; < 39-1, to be incremented to the correct value further ahead
+   INY             	; 38 to 39 if going up a row, 255 to 0 if already at HOME
    BPL cu1         	; update pointers
++  CMP #$1D        	; Check for Cursor RIGHT
    BNE +           	; No, next
    LDX CURRLINE
    LDY CURRCOLUMN
    INY
    CPY #40         	; Beyond column 40?
    BNE cu1         	; No, update pointers
    LDY #$00
    INX
    CPX WBOTTOM     	; Do we need to scroll?
    BNE cu1         	; No, update pointers
    JSR WinScroll
    DEX
    BPL cu1
+   CMP #$0D        	; Check for RETURN
    BEQ +
    CMP #$8D        	; Check for SHIFT-RETURN
    BNE ++
;+	LDA SNDSTATUS
    ;BPL +
    ;JSR Beep			; Play beep if SNDSTATUS = $80
+   LDX CURRLINE
    LDY #0
    STY $C7
    INX
    CPX WBOTTOM     	; Beyond the text window's bottom?
    BEQ +
    JMP cu1         	; No, move cursor
+   DEX
    JSR WinScroll   	; Yes, scroll
+   JMP cu1
++  CMP #$14        	; Check for DELETE
    BNE ++          	; No, next
    LDX CURRLINE
    LDY CURRCOLUMN
    BEQ +           	; If already on column 0, branch
    DEY
    STY CURRCOLUMN
-   INY
    LDA (CURRLINEPTR),Y
    DEY
    STA (CURRLINEPTR),Y
    INY
    LDA ($F3),Y
    DEY
    STA ($F3),Y
    INY
    CPY #39
    BNE -
    LDA #$20        	; Space
    STA (CURRLINEPTR),Y
    LDA $0286
    STA ($F3),Y
-   JMP cu1+2
+   CPX WTOP
;    BNE +           	; At HOME?
    BEQ +				; Yes, do nothing <<<<<<<<<<<<<<<<<<<<<
    ;RTS             	; Yes, do nothing
;+
    LDY #39
    STY CURRCOLUMN
    DEX
    STX CURRLINE
    JSR $E9F0       	; Update pointers
    JSR $EA24
    LDA #$20        	; Space
    STA (CURRLINEPTR),Y
    LDA $0286
    STA ($F3),Y
+   RTS
++  CMP #$94        	; Check for INSERT
    BNE ++           	; No, siguiente
    LDY #39
    LDA (CURRLINEPTR),Y
    CMP #$20        	; Space in the row's last column?
    BEQ +           
-   RTS             	; No, do nothing
+   CPY CURRCOLUMN  	; Cursor at the last column?
    BEQ -	            ; Yes, do nothing
-   DEY
    LDA (CURRLINEPTR),Y
    INY
    STA (CURRLINEPTR),Y
    DEY
    LDA ($F3),Y
    INY
    STA ($F3),Y
    DEY
    CPY CURRCOLUMN
    BNE -
    LDA #$20
    STA (CURRLINEPTR),Y
    LDA $0286
    STA ($F3),Y
    RTS
++  CMP #$12        	; Check for RVSON
    BNE +           	; No, next
    LDA #$01
    STA $C7         	; Reverse ON
    RTS
+   CMP #$92        	; Check for RVSOFF
    BNE +           	; No, next
    LDA #$00
    STA $C7         	; Reverse OFF
    RTS
+   CMP #$08        	; Check disable CBM+SHIFT
    BNE +           	; No, next
    LDA #$80
    STA $0291
    RTS
+   CMP #$09        	; Check enable CBM+SHIFT
    BNE +           	; No, next
    LDA #$00
    STA $0291
    RTS
+   CMP #$0E        	; Check switch to Uppercase/Lowercase
    BNE +
    LDA $D018
    ORA #$02
    BNE ++
+   CMP #$8E        	; Check switch to Uppercase/Graphics
    BNE +
    LDA $D018
    AND #$FD
++  STA $D018
    RTS
+	CMP #$07			; Check for BELL
    BNE +
    LDA #$14			; Mute sound
    STA SIDREG+18
    LDA #$15			; And turn it on again
    STA SIDREG+18
    RTS	
+   JMP $E8CB       	; Check colors (Kernal)
;    RTS

; --- Patch for old Kernal ---
; Update color RAM
UCRAM
    LDA $0286
    STA ($F3),Y
    RTS
; -----------------------------

;///////////////////////////////////////////////////////////////////////////////////
; Text window scroll
;///////////////////////////////////////////////////////////////////////////////////
WinScroll
    TXA
    PHA
    TYA
    PHA

    LDX WBOTTOM
    DEX
    STX .ws+1
    LDX WTOP
    DEX

-   INX
    JSR $E9F0       ; Set start of line
.ws CPX #$18        ; Self modifying - Text window's bottom
    BCS +
    LDA $ECF1,X
    STA $AC
    LDA $DA,X
    JSR $E9C8       ; Move screen row
    BMI -           ; Continue until reaching WBOTTOM

+   JSR $E9FF       ; Clear screen row

    PLA
    TAY
    PLA
    TAX
    RTS

;///////////////////////////////////////////////////////////////////////////////////
; Text window scroll up
;///////////////////////////////////////////////////////////////////////////////////
WinScrollU
; 	TXA
; 	PHA
    TYA
    PHA
    LDX WTOP
    STX .wu+1
    LDX WBOTTOM
    DEX
-	JSR $E9F0		; Set start of row
    DEX
    LDA $ECF0,x
    STA $AC
    LDA $D9,x
    JSR $E9C8		; Move a screen row
.wu	CPX #$00		; Self modifying - Text window's top
    BNE -
    JSR $E9FF		; Clear screen row
    PLA
    TAY
; 	PLA
; 	TAX
    RTS

;///////////////////////////////////////////////////////////////////////////////////
; Insert a 0 ended string into the print buffer
;///////////////////////////////////////////////////////////////////////////////////

AddText
    STX	AddTLoop + 1
    STY	AddTLoop + 2

    LDX	#$00			; Inits .X to 0
AddTLoop
    LDA	PrBuffer, X		; Reads a byte from the string
    BNE	AddTLoop1		; if 0, returns
    RTS
AddTLoop1
    JSR	AddToPrBuffer	; otherwise calls AddToPrBuffer to insert the byte into the print buffer
    INX					; Next character
    JMP	AddTLoop		; and loops

;///////////////////////////////////////////////////////////////////////////////////
; Insert a 0 ended string into the voice buffer
;///////////////////////////////////////////////////////////////////////////////////
!ifdef _SYNTH_ {
SpeakText
    STX	SCopyLoop + 1
    STY	SCopyLoop + 2

    LDX	#$00			; Inits .X to 0
SCopyLoop
    LDA	SpBuffer, X		; Reads a byte from the string
    BNE	SCopyLoop1		; if 0, returns
    RTS
SCopyLoop1
    JSR	AddToSpBuffer	; otherwise calls AddToSpBuffer to insert the byte into the voice buffer
    INX					; Next character
    JMP	SCopyLoop		; and loops

;///////////////////////////////////////////////////////////////////////////////////
; Inserts the character in .A, to the voice buffer
;///////////////////////////////////////////////////////////////////////////////////

AddToSpBuffer
    STA	SPBYTE		; Saves the character in SPBYTE
    LDY	SPINDEXIN	; Loads .Y with SPINDEXIN
ChkSpBuffer
    LDA	SPBUFFERCNT	; If SPBUFFERCNT=255 (buffer full) waits until a space is open
    EOR	#$FF
    BEQ	ChkSpBuffer
    SEI				; Disable IRQs
    LDA	SPBYTE		; Store SPBYTE in the next free space in the voice buffer (SpBuffer)
    STA	SpBuffer, Y
    INC	SPINDEXIN	; Increment SPINDEXIN
    INC	SPBUFFERCNT	; and SPBUFFERCNT
    CLI				; Enable IRQs
    RTS
}
;///////////////////////////////////////////////////////////////////////////////////
; Get a character from the print buffer
;///////////////////////////////////////////////////////////////////////////////////
GetFromPrBuffer
    LDA PRBUFFERCNT
    BEQ GetFromPrBuffer ; Wait for a character in the print buffer
    LDX PRINDEXOUT
    INC PRINDEXOUT
    DEC PRBUFFERCNT     ; Update pointers
    LDA PrBuffer,X		; Get character
    RTS

;////////////////////////////////////////////////////////////////////////////////////
; Insert the character in .A, to the print buffer
;///////////////////////////////////////////////////////////////////////////////////

AddToPrBuffer
    PHA
    LDY	PRINDEXIN	; Loads .Y with PRINDEXIN
-	LDA	PRBUFFERCNT	; If PRBUFFERCNT=255 (buffer full) waits until a space is open
    EOR	#$FF
    BEQ	-
    SEI				; Disable IRQs
    PLA
    STA	PrBuffer, Y
    INC	PRINDEXIN	; Increment PRINDEXIN
    INC	PRBUFFERCNT	; and PRBUFFERCNT
    CLI				; Enable IRQs
    RTS

;///////////////////////////////////////////////////////////////////////////////////
; Wait for the voice buffer to be emptied
;///////////////////////////////////////////////////////////////////////////////////

; WaitSpeak
; 	LDA	SPBUFFERCNT	; Wait for SPBUFFERCNT = 0
; 	BNE	WaitSpeak
; 	RTS

;///////////////////////////////////////////////////////////////////////////////////
; Wait for the print buffer to be emptied
;///////////////////////////////////////////////////////////////////////////////////

; WaitPrint
; 	LDA	PRBUFFERCNT	; Wait for PRBUFFERCNT = 0
; 	BNE	WaitPrint
; 	RTS

;///////////////////////////////////////////////////////////////////////////////////
; Exit to BASIC
;///////////////////////////////////////////////////////////////////////////////////

ExitPrg
    SEI				; Disable IRQs
    LDA	#$10		; Triangle wave on channel 1 / gate off
    STA	SIDREG+4
!if _HARDTYPE_ != 56 {
    LDA	#%00000010	; no parity, no echo, no tx irq (rts=1), no rx irq, rx disabled (dtr=1)
_acomm6
    STA	T232COMMAND
}
    +EnKernal a
    LDA	#%01111111
    STA	$DC0D		; "Switch off" interrupts signals from CIA-1
    STA	$DD0D		; "Switch off" interrupts signals from CIA-2
    LDA	#$31		; Restores the default IRQ vector
    STA	$0314
    LDA	#$EA
    STA	$0315
    LDA	#%00000000	; Disable raster interrupt signals from VIC
    STA	$D01A
    LDA	$DC0D		; Clear the interrupt flags (CIA1: IRQ)
    LDA	$DD0D		; (CIA2: NMI)
    LDA	#$47		; Restores the default NMI vector
    STA	$0318
    LDA	#$FE
    STA	$0319
    LDA	#32			; Setups CIA1 Timer A to generate the system IRQ
    STA	$DC04
    LDA	#78
    STA	$DC05
    LDA	#1
    STA	$DC0E
    LDA	#%10000001
    STA	$DC0D
    LDA	#0			; Empties the keyboard buffer
    STA	$C6
    STA $D010		; Clear sprites x-coord MSB
    CLI				; Enable IRQs
    ;JSR $A660		; Call BASIC CLR 
    LDA $2D
    STA $31
    LDA $2E
    STA $32			; Restore BASIC array pointer 

    ; Print exit message
    +StringOut Msg05

    LDA	#20			; Switch to text mode
    STA	$D018
    LDA	#$08		; Disable multicolor mode
    STA	$D016
    LDA #%00011011	; Text mode
    STA $D011
    JMP $E386		; Restart BASIC
    ;RTS				; Exit to BASIC

;///////////////////////////////////////////////////////////////////////////////////
; Play print beep
;///////////////////////////////////////////////////////////////////////////////////
Beep:
    ;LDA	PRBUFFERCNT	; If the print buffer is empty, continue on NoChar
    ;BEQ	NoChar
    LDA	#$0F		; Volumen = 15 (max)
    STA	SIDREG+24
    LDA	TEMPCNT1	; If TEMPCNT1 is odd, continue on DoBeep2
    AND	#$01
    BNE	DoBeep2
    LDA	#$A4		; Channel 1 frequency = 671 Hz
    STA	SIDREG
    LDA	#$3F
    STA	SIDREG+1
    LDA	#$11		; Triangle wave on channel 1 / gate on
    STA	SIDREG+4
    BNE	DoBpEnd		; Continue on DoBpEnd
DoBeep2
    LDA	#$E5		; Channel 1 frequency = 1219 Hz
    STA	SIDREG
    LDA	#$4F
    STA	SIDREG+1
    LDA	#$11		; Triangle wave on channel 1 / gate on
    STA	SIDREG+4
    LDA	#$81		; Noise on channel 2 / gate on
    STA	SIDREG+11
DoBpEnd
    INC	TEMPCNT1
    ;JMP	Speak
    RTS

WaitNoChar
    LDA TEMPCNT2
-	CMP TEMPCNT2
    BEQ -			; Wait for one frame
NoChar
    LDA	#$10		; Triangle wave on channel 1 / gate off
    STA	SIDREG+4
    RTS


;///////////////////////////////////////////////////////////////////////////////////
; Main IRQ routine
;///////////////////////////////////////////////////////////////////////////////////

Irq:

!if _HARDTYPE_ = 56 {
    +DisKernal x
}
    ;LDA	$D020		;<<<<<<<<<<<<<<<<
    ;PHA				;<<<<<<<<<<<<<<<<

    INC	TEMPCNT2

    BNE ChkTimer1
    LDA #$00
    STA $D015			; Disable sprites

ChkTimer1
    LDA	TIMER1			; if TIMER1 != 0, decrement it
    BEQ	ChkTimer2
    DEC	TIMER1
ChkTimer2
    LDA FLAGS1
    AND #%00001000		; Check if the cursor is enabled
    BEQ EndTimers
    LDA	CRSRTIMER		; if CRSRTIMER !=0, decrement it
    BEQ	EndTimers
    DEC	CRSRTIMER
EndTimers

;///////////////////////////////////////////////////////////////////////////////////
; Receive up to 3 characters from RS232

ReadBytes
    LDA	#%00000000		; Disable raster interrupt signals from VIC
    STA	$D01A
    LDA	$D011			; Disable VIC II screen
    AND	#%01101111
    STA	$D011

    LDX	#3				; Character count
ReadBLoop
    LDA	PRBUFFERCNT		; If the print buffer is full, continue on Speak
    EOR #$FF
    BEQ	Speak

    LDA #%00001111		; Z = 0 if there's no parameters left to receive
    BIT CMDFlags		; Check command flags
    BVC +				; If we're not waiting for parameters, receive character
    BEQ Speak			; If we were waiting for parameters but all were received, do not receive more characters
                        ; until the command is completed
+	JSR	ReadByte		; Receive a character from RS232
    BCC	Speak  			; If none is received, continue on Speak
    LDA	RXBYTE			; Get the received character
    JSR	AddToPrBuffer	; Insert it into the print buffer
    ;INC $D020		;<<<<<<<<<<<<<<<<<<<

    ;LDA #%00001111		; Z = 0 if there's no parameters left to receive
    BIT CMDFlags		; Check command flags
    BMI .cmdchk			; If the last character was CMDON, check which command was received
    BVS +				; Branch if we're waiting for parameters
    LDA RXBYTE			; Not waiting for command or parameters
    BPL ++				; If bit 7 is not set, it isn't a command
    BIT FLAGS1			; If bit 7 is set, check that we are in command mode
    BMI .cmdchk			; Yes, it is a command
    EOR #$FF			; Check if the received character is CMDON
    BEQ .cmdon			;BNE ++
    CMP #$01			; Check if the character is an extraneous CMDOFF
    BNE ++
    LDA #$00			; Last received characters is an extraneous CMDOFF
    BEQ +++
.cmdon
    LDA #%10000000		; Last received character is CMDON
+++	STA CMDFlags		; Set CMDFlags
    BNE ++
+	DEC CMDFlags		; A parameter character was received, decrement counter

-
++	DEX					; Decrementa X
    BNE	ReadBLoop		; if != 0, return to ReadBLoop
    BEQ Speak			; Continue on Speak

.cmdchk					; Check the received command and set CMDFlags accordingly
    LDA RXBYTE			; Get the received character
    BPL +				; Invalid command (bit 7 unset)
    CMP #MAXCMD+1
    BCC ++				; Is it less than or equal to the highest implemented command ($B6)?
+	LDA #$8F			; Invalid command, replace with unimplemented command ($8F)
++	AND #%01111111		; -128
    TAY
    LDA CmdParTable,Y	; Parameter count
    AND #%00001111		; Clear unwanted bits
    ORA #%01000000		; Enable parameter wait
    STA CMDFlags		; Set CMDFlags
    BNE -				; Continue the loop

Speak
!if _HARDTYPE_ = 56 {
!ifdef _SYNTH_ {
    LDA	SPBUFFERCNT		; If the voice buffer is empty, continue on SpeakEnd
    BEQ	SpeakEnd
    LDA	#$00			; 2 Set RTS to 0 (and DTR to 0, enabling the voice synthesizer)
    STA	$DD01			; 4
    LDX	SPINDEXOUT
    LDA	FLAGS1			; If the voice synth is disabled, ignores the reception
    AND	#%00000100
    BEQ	+
    LDA	SpBuffer, X		; Get a character from the voice buffer
    JSR	SendByte		; and sends it to the voice synth
    LDA	#0
    JSR	SendByte		; and sends it to the voice synth
+	INC	SPINDEXOUT
    DEC	SPBUFFERCNT
SpeakEnd
    LDA	#$04			; 2 Set RTS to 0 (and DTR to 1, enabling RS232)
    STA	$DD01			; 4
}
}

ChkKey
!if _HARDTYPE_ = 56{
    +EnKernal a
}
    JSR	$F142			; Read the keyboard buffer
    BEQ	ExitIrq			; If there's no key pressed, continue on ExitIrq
    CMP	#$03			; Check for RUN STOP
    BNE	+
    LDA	#%00000001		; If it is STOP, setup exit to BASIC
    ORA	FLAGS1
    STA	FLAGS1
    LDA	#$FF			; STOP was pressed
    STA	$91
    JMP	ExitIrq			; and continues to ExitIrq to exit the IRQ routine
+	CMP	#$8D			; Check for SHIFT + RETURN
    BNE	+
    LDA	#$0A			; if so, convert it to LF
    BNE ++
+	CMP #$A7			; CBM+M?
    BNE +
    LDA #$FF
    EOR SNDSTATUS		; Toggle keybeep enabled status
    STA SNDSTATUS
    LDA #$03
    STA $D015			;Enable Sprites
    STA TEMPCNT2
    EOR $07F8
    STA $07F8
    BNE ExitIrq
+	CMP #$8C			; F8?
    BNE +
    LDX $028D			; Shift Keys flag
    CPX #$02			; C= pressed?
    BNE +
    ;Test terminal not in command mode
    BIT CMDFlags
    BVS ExitIrq
    LDA #>SETUP			; Modify Stack
    PHA
    LDA #<SETUP
    PHA
    LDA #$00			
    PHA
    RTI
    ;BNE ExitIrq
+	
++
    BIT CMDFlags
    BVS ExitIrq			; If running a command, do not send anything
!if _HARDTYPE_ = 56 {
    +DisKernal x
    JSR SendByte		; otherwise, send the typed character by RS232
    +EnKernal a
} else {
_adata4
    STA T232DATA		; Store the typed character on the transmit register, to be sent in the next interrupt
}

ExitIrq
    LDA #$FF			; Clear the interrupt flags
    STA $D019
    LDA #%00000001		; Enable raster interrupt signals from VIC
    STA $D01A
    LDA FLAGS1
    AND #%00010000		; Is screen split enabled?
    BEQ +
    LDA SPLITRST
    STA $D012
    LDA #<IrqB3
    STA $0314
    LDA #>IrqB3
    STA $0315
    LDA VMODE
    STA $D016			; Switch to hires or multicolor mode
    LDA UPBGC
    STA $D021			; Upper section background color
    LDA #%00011111
    STA $D018
    LDA #%00111010		;%00111011	; Enable bitmap mode
    BNE ++
+	LDA $D011			; Enable VIC II screen
    AND #%01111111
    ORA #$10
++	STA $D011

    ;PLA			;<<<<<<<<<<<<<
    ;STA $D020	;<<<<<<<<<<<<

    JMP $EA31			; Jump into KERNAL's standard interrupt service routine.

;///////////////////////////////////////////////////////////////////////////////////
; SETUP SCREEN
;///////////////////////////////////////////////////////////////////////////////////

SETUP:
    +DisRoms a
    JSR _SETUP
    +EnKernal a
    JMP ExitIrq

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

;///////////////////////////////////////////////////////////////////////////////////


IDString:
!if _HARDTYPE_ = 38 {
    !text "RTRETROTERM-SL "
    +_Version_
    !text "   "
}
!if _HARDTYPE_ = 1541 {
    !text "RTRETROTERM-SLU "
    +_Version_
    !text "  "
}
!if (_HARDTYPE_ = 232) OR (_HARDTYPE_ = 56) {
    !text "RTRETROTERM "
    +_Version_
    !text "      "
}
    !byte $00,$08	;Turbo56K version, subversion

!if _HARDTYPE_ != 56 {
    ; NOTE: THIS WILL FAIL WITH A WDC 6551!!!!
    ; Tx empty flag is stuck
SendID
_adata5
    STA	T232DATA	; Store the character in the transmit register
    LDA	#%00001011	; no parity, no echo, no tx irq (rts=0, receive enable), no rx irq, rx enabled (dtr=0)
_acomm7
    STA	T232COMMAND
_astat3
-	LDA	T232STATUS	; Wait for the character to be transmitted
    AND	#%00010000
    BEQ	-
    LDA	#%00000011	; no parity, no echo, no tx irq (rts=1, receive disable), no rx irq, rx enabled (dtr=0)
_acomm8
    STA	T232COMMAND
    RTS
}

;///////////////////////////////////////////////////////////////////////////////////
; Startup text
;///////////////////////////////////////////////////////////////////////////////////

Credits

Version
    !byte $93, $99, $0E
!if _HARDTYPE_ = 232 {
    !text "retroterm turbo232 VER "
    +_Version_
    !text"    57600,8n1"
}
!if _HARDTYPE_ = 38 {
    !text "retroterm swiftlink VER "
    +_Version_
    !text "   38400,8n1"
}
!if _HARDTYPE_ = 1541 {
    !text "retroterm ultimate VER "
    +_Version_
    !text "    38400,8n1"
}
!if _HARDTYPE_ = 56 {
    !text "retroterm VERSION "
    +_Version_
    !text "         57600,8n1"
}
    !byte $05, $00

!ifdef _SYNTH_ {
VersionSp
;	!byte $0D
    !text "ret'roterm  version ser2opuntocat2orse,,"
    !byte $00
Msg00
    !byte $0D
    !text "microsint detectado."
    !byte $0D, $00
Msg01
    !text "mensajes de voz activados."
    !byte $0D, $00
}
Msg05
    !byte $93, $8E
    !text "EXITING TO BASIC..."
    !byte $0D
    !text "SYS 49152 TO RUN RETROTERM AGAIN"
    !byte $0D, $0D, $00
Msg06
    !byte $0D
    !text "(c)2025 pastbytes/durandal"
    !byte $0D		;, $00
Msg07
    !byte $9a
    !text "turbo56k V0.7"
    !byte $0D, $05, $00

!ifdef _SYNTH_ {
Sp00
    !text "mik'rosint detektado,"
    !byte $00
Sp01
    !text "mensajesdevos,aktivados,"
    !byte $00
}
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

;///////////////////////////////////////////////////////////////////////////////////
; Buffers (Reception + print + voice)
;///////////////////////////////////////////////////////////////////////////////////

ENDOFCODE

!ifdef _SYNTH_{
    _LIMIT_ = $CDFF
} else {
    _LIMIT_ = $CEFF
}

!if ENDOFCODE > _LIMIT_ {
    !error "ERROR - Part 1 data beyond _LIMIT_"
}

}
_ENDOFCODE_