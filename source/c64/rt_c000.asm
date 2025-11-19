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

!src "c64/rt_com_rs232.asm"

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

!src "c64/rt_screen.asm"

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

    ;PLA				;<<<<<<<<<<<<<
    ;STA $D020			;<<<<<<<<<<<<

    JMP $EA31			; Jump into KERNAL's standard interrupt service routine.

;///////////////////////////////////////////////////////////////////////////////////
; SETUP SCREEN
;///////////////////////////////////////////////////////////////////////////////////

SETUP:
    +DisRoms a
    JSR _SETUP
    +EnKernal a
    JMP ExitIrq

!src "c64/rt_commands.asm"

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