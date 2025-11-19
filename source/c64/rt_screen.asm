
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
