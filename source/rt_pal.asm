
_PALSTART_
!if _HARDTYPE_ = 56 {
!pseudopc TurboRX{
; PALB alternative TurboRX routine
PALSTART

_TurboRX
    LDA	#$00		; Set the keyboard matrix for direct read
    STA	$DC03		; port b ddr (input)
    LDX	#$FF
    STX	$DC02		; port a ddr (output)
    STA	$DC00

    LDA	#$06		; 2 RTS to 1 (DTR = 1)
    STA	$DD01		; 4
_TurboLoop
    LDA	#$01		; 2 Wait for the start bit
_TRXWaitSt			; 1 extra cycle if branching here
    BIT	$DD01		; 4 Check port B bit 0 (RX)
    BNE	_TRXWaitSt	; 2 if RX = 1 (no start bit) loop to TRXWaitSt

    TXA				; 2
    AND	#$0F		; 2
    STA	SIDREG + 24	; 4

    TXA				; 2
    ROR				; 2
    ROR				; 2
    ROR				; 2
    TAX				; 2

_TurboB0			; 1 One extra clock cycle if branching here
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    TXA				; 2
    ROR				; 2
    TAX				; 2 
_TurboB1
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    ;NOP			; 2 <<<<<<<<<<<< TST PAL-B
    NOP				; 2
_TurboB2
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    ;NOP			; 2
    TXA				; 2
    AND	#$0F		; 2
    TAX				; 2 
_TurboB3
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    TXA				; 2
    STA	$D020		; 4 Change the border color
_TurboB4
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB

    STX	SIDREG + 24	; 4
_TurboB5
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    NOP				; 2
    ;NOP			; 2 <<<<<<<<<<<<<<<<<<<<<< PAL- B TST
    ;NOP			; 2 <<<<<<<<<<<<<<<<<<<<<< PAL TST
_TurboB6
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    NOP				; 2
    JMP	*+3			; 3 Waste 3 clock cycles
_TurboB7
    LDA	$DD01		; 4 Load port B into .A
    ROR				; 2 Copy bit 0 (RX) to the CARRY flag
    ROR	RXBYTE		; 6 Push the CARRY flag into RXBYTE's MSB
    LDA	RXBYTE		; 4 Load the received character into .A
    BEQ	_TurboExit	; 2/3
    TAX				; 2
    BIT	$DC01		; 4 Check keyboard
    BMI	_TurboLoop	; 4/2 Keep playing if there's no keypress

; Send cancel character
    LDA	#$01		; 2 Wait for the start bit
_TRXSend
    BIT	$DD01		; 4 Check port B bit 0 (RX)
    BNE	_TRXSend	; 2 if RX = 1 (no start bit) loop to TRXSend
    ; Start bit
    LDA	$DD00		; 4 Read PRA (puerto A, CIA2)
    AND	#$FB		; 2 Set TX to 0 (start bit)
    STA	$DD00		; 4 Write port A (start bit)
    JMP	*+3			; 3 Waste 3 clock cycles
    LDA	$DD00		; 4 Read PRA waste 4 cycles
    LDA	$DD00		; 4 Read PRA (port A, CIA2)
    ORA	#$04		; 2 Set .A bit 2
    STA	$DD00		; 4 Write port A (ends start bit)
    ; Data
    LDY	#26			; 2<<<<<<<<<<<<<<<<<<<<<< PAL TST change was #27
_TRXDelay			; Waste time sending $00
    DEY				; 2
    BNE	_TRXDelay	; 2 (+1 if branching to TRXDelay)
    LDA	#$FF		; Disable keyboard reading
    STA	$DC00
    JMP	TurboLoop	; 3
_TurboExit
    LDA	#$04		; 2 Set RTS to 0 (DTR = 1)
    STA	$DD01		; 4
    RTS

PALEND
}
}
_PALEND_
