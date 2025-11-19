
;///////////////////////////////////////////////////////////////////////////////////
; Second code section $E000->
;///////////////////////////////////////////////////////////////////////////////////

_EXTRACODE_
!pseudopc $E000{
EXTRACODE:

!if _HARDTYPE_ = 56 {
!ifdef _SYNTH_ {
USintDet:
    STA	TXBYTE		; Store .A in TXBYTE
    LDA	$DD00		; Save a copy of PRA (port A, CIA2)
    AND	#$FB		; Set TX to 0 (start bit)
    TAX				; copy to .X
SendStart_
    STA	$DD00		; *** Start bit starts here ***
;---------------------------------------------------------------------------------------
CalcB0_
    TXA				; 2 Get port A value back to .A
    ROR	TXBYTE		; 6 Copy TXBYTE bit 0 to the carry flag
    BCS	Bit0Is1_	; 2 if CARRY=1 continue on Bit0Is1
Bit0Is0_
    JMP	SendB0_		; 3 if CARRY=0, continue on SendB0
Bit0Is1_			; 1 One extra clock cycle if branching here
    ORA	#$04		; 2 Set .A bit 2
SendB0_
    STA	$DD00		; 4 Write port A
                    ; *** bit 0 starts here ***
;---------------------------------------------------------------------------------------
CalcB1_
    TXA				; 2 Get port A value back to .A
    ROR	TXBYTE		; 6 Copy TXBYTE bit 1 to the carry flag
    BCS	Bit1Is1_	; 2 if CARRY=1 continue on Bit1Is1
Bit1Is0_
    JMP	SendB1_		; 3 if CARRY=0, continue on SendB1
Bit1Is1_			; 1 One extra clock cycle if branching here
    ORA	#$04		; 2 Set .A bit 2
SendB1_
    STA	$DD00		; 4 Write port A
                    ; *** bit 1 starts here ***
;---------------------------------------------------------------------------------------
CalcB2_
    TXA				; 2 Get port A value back to .A
    ROR	TXBYTE		; 6 Copy TXBYTE bit 2 to the carry flag
    BCS	Bit2Is1_	; 2 if CARRY=1 continue on Bit2Is1
Bit2Is0_
    JMP	SendB2_		; 3 if CARRY=0, continue on SendB2
Bit2Is1_			; 1 One extra clock cycle if branching here
    ORA	#$04		; 2 Set .A bit 2
SendB2_
    STA	$DD00		; 4 Write port A
                    ; *** bit 2 starts here ***
;---------------------------------------------------------------------------------------
CalcB3_
    TXA				; 2 Get port A value back to .A
    ROR	TXBYTE		; 6 Copy TXBYTE bit 3 to the carry flag
    BCS	Bit3Is1_	; 2 if CARRY=1 continue on Bit3Is1
Bit3Is0_
    JMP	SendB3_		; 3 if CARRY=0, continue on SendB3
Bit3Is1_			; 1 One extra clock cycle if branching here
    ORA	#$04		; 2 Set .A bit 2
SendB3_
    STA	$DD00		; 4 Write port A
                    ; *** bit 3 starts here ***
;---------------------------------------------------------------------------------------
CalcB4_
    TXA				; 2 Get port A value back to .A
    ROR	TXBYTE		; 6 Copy TXBYTE bit 4 to the carry flag
    BCS	Bit4Is1_	; 2 if CARRY=1 continue on Bit4Is1
Bit4Is0_
    JMP	SendB4_		; 3 if CARRY=0, continue on SendB4
Bit4Is1_			; 1 One extra clock cycle if branching here
    ORA	#$04		; 2 Set .A bit 2
SendB4_
    STA	$DD00		; 4 Write port A
                    ; *** bit 4 starts here ***
;---------------------------------------------------------------------------------------
CalcB5_
    TXA				; 2 Get port A value back to .A
    ROR	TXBYTE		; 6 Copy TXBYTE bit 5 to the carry flag
    BCS	Bit5Is1_	; 2 if CARRY=1 continue on Bit5Is1
Bit5Is0_
    JMP	SendB5_		; 3 if CARRY=0, continue on SendB5
Bit5Is1_			; 1 One extra clock cycle if branching here
    ORA	#$04		; 2 Set .A bit 2
SendB5_
    STA	$DD00		; 4 Write port A
                    ; *** bit 5 starts here ***
;---------------------------------------------------------------------------------------
CalcB6_
    TXA				; 2 Get port A value back to .A
    ROR	TXBYTE		; 6 Copy TXBYTE bit 6 to the carry flag
    BCS	Bit6Is1_	; 2 if CARRY=1 continue on Bit6Is1
Bit6Is0_
    JMP	SendB6_		; 3 if CARRY=0, continue on SendB6
Bit6Is1_			; 1 One extra clock cycle if branching here
    ORA	#$04		; 2 Set .A bit 2
SendB6_
    STA	$DD00		; 4 Write port A
                    ; *** bit 6 starts here ***
;---------------------------------------------------------------------------------------
CalcB7_
    TXA				; 2 Get port A value back to .A
    ROR	TXBYTE		; 6 Copy TXTBYTE bit 7 to the carry flag
    BCS	Bit7Is1_	; 2 if CARRY=1 continue on Bit7Is1
Bit7Is0_
    JMP	SendB7_		; 3 if CARRY=0, continue on SendB7
Bit7Is1_			; 1 One extra clock cycle if branching here
    ORA	#$04		; 2 Set .A bit 2
SendB7_
    STA	$DD00		; 4 Write port A
                    ; *** bit 7 starts here ***
;---------------------------------------------------------------------------------------
CalcStop_
    TXA				; 2 Get port A value back to .A
    ORA	#$04		; 2 Set .A bit 2
    NOP				; 2
    NOP				; 2
    NOP				; 2
    NOP				; 2
    NOP				; 2
SendStop_
    STA	$DD00		; 4 *** Stop bit starts here ***

;///////////////////////////////////////////////////////////////////////////////////
; USintRX subroutine, receive a byte and store it on RXBYTE
;---------------------------------------------------------------------------------------

USintRX
    LDA	#$01		; 2 Set timer A to 300 ($012C) microseconds
    STA	$DC05		; 4
    LDA	#$2C		; 2
    STA	$DC04		; 4
    LDA	$DD0D		; 4 Clear interrupt flags (CIA2: NMI)
    LDA	#$09		; 2 Start timer A
    STA	$DC0E		; 4
    LDA	#$90		; 2 Enable interrupt (NMI) by FLAG2
    STA	$DD0D		; 4
WaitStrt_
    LDA	$DC0D		; 4 If timer A hasn't elapsed
    AND	#$01		; 2
    BEQ	WaitStrt_	; 2 loop to WaitStrt_ waiting for the start bit
CancelRX_
    LDA	#$10		; 2 Disable interrupt (NMI) by FLAG2
    STA	$DD0D		; 4
    LDA	#$00		; 2 Store 0 in RXBYTE
    STA	RXBYTE		; 4
    CLC				; 2 Set CARRY to 0 (no reception)
    RTS				; 6

; NMI routine
StartBit_			; 14 Cycles getting here
    NOP
    NOP
    ;SEI
    LDA	#$10		; 2 Disable interrupt (NMI) by FLAG2
    STA	$DD0D		; 4
ReadB0_
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    NOP				; 2
    JMP	*+3			; 3 Waste 3 clock cycles
ReadB1_
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    NOP				; 2
ReadB2_
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    LDA	#$00		; 2 Set RTS to 0 (and DTR to 0, enabling the voice synth)
    STA	$DD01		; 4
ReadB3_
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    NOP				; 2
    JMP	*+3			; 3 Waste 3 clock cycles
ReadB4_
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    NOP				; 2
    JMP	*+3			; 3 Waste 3 clock cycles
ReadB5_
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    LDA	$DD0D		; 4 Clear the interrupt flags (CIA2: NMI)
    NOP				; 2
ReadB6_
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    NOP				; 2
    JMP	*+3			; 3 Waste 3 clock cycles
ReadB7_
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    PLA				; 4 Remove the NMI call from the stack
    PLA				; 4
    PLA				; 4
    SEC				; 2 Set CARRY = 1 (a character was received)
    ;CLI
    RTS				; 6
}

;------------ Send Byte ----------------------------------------------------------------

SendByte
    TAX
-	LDA $D012		; Wait for a rasterline right after a badline
    AND #%00000111
    CMP #$04
    BNE -
    TXA

_SendByte			; Alternative entry point, for use with disabled screen
    STA	TXBYTE		; Store .A in TXBYTE
    LDA	$DD00		; Get PRA (puerto A, CIA2)
    AND	#$FB		; Set TX to 0 (start bit)
    TAX				; And copy to .X
SendStart
    STA	$DD00		; *** start bit starts here ***
;---------------------------------------------------------------------------------------
CalcB0
    TXA				; 2 Get port A value back to .A
    ROR	TXBYTE		; 6 Copy TXBYTE bit 0 to the carry flag
    BCS	Bit0Is1		; 2 if CARRY=1 continue on Bit0Is1
Bit0Is0
    JMP	SendB0		; 3 if CARRY=0, continue on SendB0
Bit0Is1				; 1 One extra clock cycle if branching here
    ORA	#$04		; 2 Set .A bit 2
SendB0
    STA	$DD00		; 4 Write port A
                    ; *** bit 0 starts here ***
;---------------------------------------------------------------------------------------
CalcB1
    TXA				; 2 Get port A value back to .A
    ROR	TXBYTE		; 6 Copy TXBYTE bit 1 to the carry flag
    BCS	Bit1Is1		; 2 i CARRY=1 continue on Bit1Is1
Bit1Is0
    JMP	SendB1		; 3 if CARRY=0, continue on SendB1
Bit1Is1				; 1 One extra clock cycle if branching here
    ORA	#$04		; 2 Set .A bit 2
SendB1
    STA	$DD00		; 4 Write port A
                    ; *** bit 1 starts here ***
;---------------------------------------------------------------------------------------
CalcB2
    TXA				; 2 Get port A value back to .A
    ROR	TXBYTE		; 6 Copy TXBYTE bit 2 to the carry flag
    BCS	Bit2Is1		; 2 if CARRY=1 continue on Bit2Is1
Bit2Is0
    JMP	SendB2		; 3 if CARRY=0, continue on SendB2
Bit2Is1				; 1 One extra clock cycle if branching here
    ORA	#$04		; 2 Set .A bit 2
SendB2
    STA	$DD00		; 4 Write port A
                    ; *** bit 2 starts here ***
;---------------------------------------------------------------------------------------
CalcB3
    TXA				; 2 Get port A value back to .A
    ROR	TXBYTE		; 6 Copy TXBYTE bit 3 to the carry flag
    BCS	Bit3Is1		; 2 if CARRY=1 continue on Bit3Is1
Bit3Is0
    JMP	SendB3		; 3 if CARRY=0, continue on SendB3
Bit3Is1				; 1 One extra clock cycle if branching here
    ORA	#$04		; 2 Set .A bit 2
SendB3
    STA	$DD00		; 4 Write port A
                    ; *** bit 3 starts here ***
;---------------------------------------------------------------------------------------
CalcB4
    TXA				; 2 Get port A value back to .A
    ROR	TXBYTE		; 6 Copy TXBYTE bit 4 to the carry flag
    BCS	Bit4Is1		; 2 if CARRY=1 continue on Bit4Is1
Bit4Is0
    JMP	SendB4		; 3 if CARRY=0, continue on SendB4
Bit4Is1				; 1 One extra clock cycle if branching here
    ORA	#$04		; 2 Set .A bit 2
SendB4
    STA	$DD00		; 4 Write port A
                    ; *** bit 4 starts here ***
;---------------------------------------------------------------------------------------
CalcB5
    TXA				; 2 Get port A value back to .A
    ROR	TXBYTE		; 6 Copy TXBYTE bit 5 to the carry flag
    BCS	Bit5Is1		; 2 if CARRY=1 continue on Bit5Is1
Bit5Is0
    JMP	SendB5		; 3 if CARRY=0, continue on SendB5
Bit5Is1				; 1 One extra clock cycle if branching here
    ORA	#$04		; 2 Set .A bit 2
SendB5
    STA	$DD00		; 4 Write port A
                    ; *** bit 5 starts here ***
;---------------------------------------------------------------------------------------
CalcB6
    TXA				; 2 Get port A value back to .A
    ROR	TXBYTE		; 6 C, para habilitar el RS232
    BCS Bit6Is1		; 2 if CARRY=1 continue on Bit6is1
Bit6Is0
    JMP SendB6		; 3 if CARRY=0, continue on SendB6
Bit6Is1				; 1 One extra clock cycle if branching here
    ORA	#$04		; 2 Set .A bit 2
SendB6
    STA	$DD00		; 4 Write port A
                    ; *** bit 6 starts here ***
;---------------------------------------------------------------------------------------
CalcB7
    TXA				; 2 Get port A value back to .A
    ROR	TXBYTE		; 6 Copy TXBYTE bit 7 to the carry flag
    BCS	Bit7Is1		; 2 if CARRY=1 continue on Bit7Is1
Bit7Is0
    JMP	SendB7		; 3 if CARRY=0, continue on SendB7
Bit7Is1				; 1 One extra clock cycle if branching here
    ORA	#$04		; 2 Set .A bit 2
SendB7
    STA	$DD00		; 4 Write port A
                    ; *** bit 7 starts here ***
;---------------------------------------------------------------------------------------
CalcStop
    TXA				; 2 Get port A value back to .A
    ORA	#$04		; 2 Set .A bit 2
    NOP				; 2
    NOP				; 2
    NOP				; 2
    NOP				; 2
    NOP				; 2
SendStop
    STA	$DD00		; 4 *** stop bit starts here ***
;---------------------------------------------------------------------------------------
    NOP				; 2
    NOP				; 2
    NOP				; 2
    NOP				; 2
    NOP				; 2
    NOP				; 2
    
    ;NOP			;<-
    ;NOP
    
    RTS

;---------------------------------------------------------------------------------------

;///////////////////////////////////////////////////////////////////////////////////
; ReadByte, receive a character and store it in RXBYTE
;---------------------------------------------------------------------------------------

ReadByte
    LDA	FLAGS1		; Ignore reception if the terminal is initializing
    AND	#%00000010
    BEQ	+
    JMP	CancelRX
readbytef
+	LDA	$DD0D		; 4 Clear the interrupt flags (CIA2: NMI)
    LDA	#$90		; 2 Enable interrupts (NMI) by FLAG2
    STA	$DD0D		; 4
    LDY	#$04
rb1h
    LDA	#$00		; 2 Set timer A to 64 ($0040) microseconds
    STA	$DC05		; 4
rb1l
    LDA	#$45		; 2
    STA	$DC04		; 4
    LDA	#$19		; 2 Force load and start timer A
    STA	$DC0E		; 4
    LDA	#$06		; 2 Set RTS to 1 (and DTR to 1, enabling RS232)
    STA	$DD01		; 4
WaitStrt1
    LDA	$DC0D		; 4 If timer A has not elapsed
    AND	#$01		; 2
    BEQ	WaitStrt1	; 2 loop to WaitStrt and wait for the start bit
    STY	$DD01		; 4 Set RTS to 0 (and keep DTR enabled)
    LDA	#$07		; 2 Set timer A to 2000 ($07D0) microseconds
    STA	$DC05		; 4
    LDA	#$D0		; 2	<<<<<
    STA	$DC04		; 4
    LDA	#$19		; 2 Force load and start timer A
    STA	$DC0E		; 4
WaitStrt2
    LDA	$DC0D		; 4 If timer A has not elapsed
    AND	#$01		; 2
    BEQ	WaitStrt2	; 2 loop to WaitStrt and wait for the start bit
CancelRX
    LDA	#$10		; 2 Disable interrupt (NMI) by FLAG2
    STA	$DD0D		; 4
    LDA	#$04		; 2 Set RTS to 0 (and keep DTR enabled)
    STA	$DD01		; 4
    LDA	#$18		; 2 Stop timer A
    STA	$DC0E		; 4
    LDA	$DC0D		; 4 Clear CIA1 interrupt flags
    LDA	#$00		; 2 Store 0 in RXBYTE
    STA	RXBYTE		; 4
    CLC				; 2 Clear the carry flag (no reception)
    RTS				; 6

ReadByteLong		; Waits a longer time for the 1st character of the frame
    ;LDA	FLAGS1	; Ignore reception if the terminal is initializing
    ;AND	#%00000010
    ;BEQ	+
    ;JMP	CancelRX
+	LDA	$DD0D		; 4 Clear the interrupt flags (CIA2: NMI)
    LDA	#$90		; 2 Enable interrupt (NMI) by FLAG2
    STA	$DD0D		; 4
    LDY	#$04
    LDA	#$40		; 2 Set timer A to 16384 ($4000) microseconds
    STA	$DC05		; 4
    LDA	#$01		; 2
    STA	$DC04		; 4
    ;LDA #$D0
    ;STA $DC05
    LDA	#$19		; 2 Force load and start timer A
    STA	$DC0E		; 4
    LDA	#$06		; 2 Set RTS to 1 (and DTR to 1, enabling RS232)
    STA	$DD01		; 4
    BNE WaitStrt1

; NMI routine
StartBit			;
    ;NOP
    ;NOP
    ;SEI
    STY	$DD01		; 4 Set RTS to 0 (keep DTR enabled)
    EOR $02			; 3
    NOP				; 2
    NOP				; 2
ReadB0
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    NOP				; 2
    JMP	*+3			; 3 Waste 3 clock cycles
ReadB1
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    NOP				; 2
    JMP	*+3			; 3 Waste 3 clock cycles
ReadB2
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    JMP	*+3			; 3 Waste 3 clock cycles
    JMP	*+3			; 3 Waste 3 clock cycles
ReadB3
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    NOP				; 2
    JMP	*+3			; 3 Waste 3 clock cycles
ReadB4
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    NOP				; 2
    JMP	*+3			; 3 Waste 3 clock cycles
ReadB5
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    JMP	*+3			; 3 Waste 3 clock cycles
    JMP	*+3			; 3 Waste 3 clock cycles
ReadB6
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    NOP				; 2
    JMP	*+3			; 3 Waste 3 clock cycles
ReadB7
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    PLA				; 4 Remove the NMI call from the stack
    PLA				; 4
    PLA				; 4
    LDA	#$18		; 2 Stop timer A
    STA	$DC0E		; 4
    LDA	$DC0D		; 4 Clear CIA1 interrupt flags
    SEC				; 2 Set the carry flag (character received)
    ;CLI
    RTS				; 6


;//////////////////////////////////////////////////////////////////////////////////////////
; TurboRX, receives a byte stream and plays it as nibbles through the SID volume register
;------------------------------------------------------------------------------------------

TurboRX
    LDA	#$00		; Set the keyboard matrix for direct reading
    STA	$DC03		; port b ddr (input)
    LDX	#$FF
    STX	$DC02		; port a ddr (output)
    STA	$DC00

    LDA	#$06		; 2 Set RTS to 1 (and DTR to 1)
    STA	$DD01		; 4
TurboLoop
    LDA	#$01		; 2 Wait for the start bit
TRXWaitSt			; 1 extra cycle if coming from the BNE
    BIT	$DD01		; 4 Text port B bit 0 (RX)
    BNE	TRXWaitSt	; 2 Loop if there's no start bit yet

    TXA				; 2
    AND	#$0F		; 2
    STA	SIDREG + 24	; 4 Play nibble

    TXA				; 2
    ROR				; 2
    ROR				; 2
    ROR				; 2
    TAX				; 2

TurboB0				; 1 One extra clock cycle if branching here
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    TXA				; 2
    ROR				; 2
    TAX				; 2 
TurboB1
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    NOP				; 2
    NOP				; 2
TurboB2
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    ;NOP			; 2
    TXA				; 2
    AND	#$0F		; 2
    TAX				; 2 
TurboB3
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    TXA				; 2
    STA	$D020		; 4 Change border color
TurboB4
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB

    STX	SIDREG + 24	; 4 Play the nibble
TurboB5
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    NOP				; 2
    NOP				; 2 
    NOP				; 2
TurboB6
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    NOP				; 2
    JMP	*+3			; 3 Waste 3 clock cycles
TurboB7
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    LDA	RXBYTE		; 4 Load received character into .A
    BEQ	TurboExit	; 2/3 Exit routine if received character was $00
    TAX				; 2
    BIT	$DC01		; 4 Check keyboard
    BMI	TurboLoop	; 4/2 Loop if not cancelled

; Send cancel character
    LDA	#$01		; 2 Wait for the start bit
TRXSend
    BIT	$DD01		; 4 Check port B bit 0 (RX)
    BNE	TRXSend		; 2 if RX = 1 (no start bit) loop to TRXSend
    ; Start bit
    LDA	$DD00		; 4 Read PRA (port A, CIA2)
    AND	#$FB		; 2 Set TX to 0 (start bit)
    STA	$DD00		; 4 Write port A (start bit)
    JMP	*+3			; 3 Waste 3 clock cycles
    LDA	$DD00		; 4 Read PRA wasting 4 cycles
    LDA	$DD00		; 4 Read PRA (port A, CIA2)
    ORA	#$04		; 2 Set .A bit 2
    STA	$DD00		; 4 Write port A (start bit ends here)
    ; Data
    LDY	#27			; 2
TRXDelay			; Waste time to send $00
    DEY				; 2
    BNE	TRXDelay	; 2 (+1 if branching to TRXDelay)
    LDA	#$FF		; Disable keyboard reading
    STA	$DC00
    JMP	TurboLoop	; 3 Loop back to play routine
TurboExit			; Exit
    LDA	#$04		; 2 Set RTS to 0 (Keep DTR on 1)
    STA	$DD01		; 4
    RTS

}

;////////////////////////////////////////////////
; SID streaming interrupt routine
;////////////////////////////////////////////////

c84_irq1:
    ;---
    PHA
    TXA
    PHA
    TYA
    PHA
    ;---

    SEI

    LDX #$FF
    STX $D019			; Clear interrupt flags
    INX
    STX $D01A			; Disable raster interrupts

c84start
    INC $D020
    
    ; Receive packet size
!if _HARDTYPE_ = 56 {
-	JSR ReadByteLong	; Receive a character from RS232 using a longer RTS pulse
} else {
-	JSR ReadByte
}
    BCC -	;ci1end2	; No character received, wait until the next frame
    LDA RXBYTE
    BEQ ci1exit			; Packet size = 0: exit streaming mode
    CMP #$FF
    BEQ -				; Check for sync character and retries to receive the packet size if found


    SEC
    SBC #$05			; substract register bitmap + 1
    STA STREAMCNT

    ; Receive SID register bitmap
    LDX #$03
-	JSR ReadByte
    BCC -
    LDA RXBYTE
    STA STREAMBM,X		; Save
    DEX
    BPL -

    ; Receive register values
    LDX STREAMCNT
    BMI +				; branch if there's no register data to receive

-	JSR ReadByte
    BCC -

    LDA RXBYTE
    STA SIDREGS,X		; Store in the buffer

    DEX
    BPL -

    ; LDA #00
    ; STA $D020
    ; Reply with STREAMCNT
    ;LDA #$05
    ;CLC
    ;ADC STREAMCNT
    ;+	JSR	SendByte
;---------------<<<
    ;BPL +
    ;LDA #$02
    ;STA STREAMFLAG

    ;<<<< SID Stuff here
    ; Check if any of the 'Hardrestart' flags is set
+	LDA STREAMBM+3
    AND #$FE			
    BEQ .srw
    LDY #$00
    ASL					; C = Voice 3 Gate HR
    BCC +
    STY $D412
+	ASL					; C = Voice 2 Gate HR
    BCC +
    STY $D40B
+	ASL					; C = Voice 1 Gate HR
    BCC +
    STY $D404
+	ASL					; C = Voice 3 ADSR HR
    BCC +
    STY $D413
    STY $D414
+	ASL					; C = Voice 2 ADSR HR
    BCC +
    STY $D40C
    STY $D40D
+	ASL					; C = Voice 1 ADSR HR
    BCC .srw
    STY $D405
    STY $D406
    BCS .srw

; SID IRQ Exit, here to save space
ci1exit
    STA STREAMFLAG		; Clear the streaming flag, exit streaming mode
    DEC $D020
ci1end2
    LDA #$01
    STA $D01A			; Enable raster interrupts
    CLI
    PLA
    TAY
    PLA
    TAX
    PLA
    RTI
;-------------------

; Write SID registers
.srw
    INC $D020
    LDA #$00			; Current register
    LDY STREAMCNT		; Number of registers to write-1
    BMI ci1end			; Exit loop if there's no registers to write
--	LDX #$03
    CLC
-	ROR STREAMBM,X
    DEX
    BPL -
    ; C contains the current register bit from the bitmap
    TAX
    BCS +				; Carry set, search and write the SID register
    ; Carry clear, skip to the next SID register, without reading value
    INX
    TXA
    BNE --				; Get the next bit from the bitmap

; Here .X = .A register/table index
; .Y register buffer index
+	PHA					; Save table index
    LDA regtable,X		; Get register from translation table
    TAX
    LDA SIDREGS,Y		; Get register value
sidwrite
    STA $D400,X			; And write it
    PLA					; Retreive table index
    TAX
    INX					; Increment the register number to be written
    TXA
    DEY					; Decrement the number of registers left to write
    BPL --
    ;BMI ci1end
;---------------------

ci1end
    DEC $D020
    DEC $D020

+	DEC SIDSTREAM_SYNC
    BNE ci1end2	;+		; If it is not time to send the sync character yet, go to the irq exit
    LDA #100			; Wait a 100 frames until next sync character
    STA SIDSTREAM_SYNC

    LDA STREAMFLAG		; Send the sync character
    ;CMP #$02
    ;BEQ +
!if _HARDTYPE_ = 56 {
    JSR _SendByte
} else {
_adata6
    STA	T232DATA
}
    JMP ci1end2			;c84start

    ;JMP $EA31

;-----------------------------------------
;Register translation table
;Specifies write order for SID registers
regtable:
    !for i, 0, 24 {!byte i}
    ;!fill 24,0

; Reset Register translation table
RTTReset:
    LDX #24
-	TXA
    STA regtable,x
    DEX
    BPL -
    RTS
;-----------------------------------------
; BEEP Sprites
SpriteSetup:
    LDX #$00	;Copy both sprites
-	LDA SPON,X
    STA $0340,X
    LDA #$FF
    STA $0380,X
    INX
    BPL -
    LDA #$00
    STA $D01C
    STA $D017
    STA $D01D
    LDA #$03
    STA $D010
    LDX #57
    STX $D001
    STX $D003
    INX
    STX $D000
    STX $D002
    LDX #$0D
    STX $D027	; Sprite 0 Cyan
    INX
    STX $07F8	; Speaker
    INX
    STX $07F9	; Background
    LDX #$0C
    STX $D028	; Sprite 1 Grey2

    LDA $07F8
    EOR #$03
    STA $07F8
    RTS


SPON:
!byte $00,$00,$00,$00,$00,$00,$00,$18
!byte $00,$00,$28,$18,$00,$48,$60,$00
!byte $89,$80,$01,$08,$00,$0e,$08,$00
!byte $12,$08,$00,$12,$08,$00,$12,$09
!byte $f8,$12,$08,$00,$12,$08,$00,$0e
!byte $08,$00,$01,$08,$00,$00,$89,$80
!byte $00,$48,$60,$00,$28,$18,$00,$18
!byte $00,$00,$00,$00,$00,$00,$00,$03

SPMUTE:
!byte $00,$00,$00,$00,$00,$00,$00,$18
!byte $00,$00,$28,$00,$00,$48,$00,$00
!byte $88,$00,$01,$08,$00,$0e,$09,$04
!byte $12,$08,$88,$12,$08,$50,$12,$08
!byte $20,$12,$08,$50,$12,$08,$88,$0e
!byte $09,$04,$01,$08,$00,$00,$88,$00
!byte $00,$48,$00,$00,$28,$00,$00,$18
!byte $00,$00,$00,$00,$00,$00,$00,$03

; List of detected drives. Filled at first startup
DRIVES:
!fill $08,$FF

!src "c64/rt_graphics.asm"

EXTRAEND
}
_EXTRAEND_
