
load_drive:	!byte $FF	; Drive to use for preferences file

; Setup data here
; $00: RTS timing low
; $01: RTS timing high
; $02: ACIA base address high (even if not used)
; $03: Flags:
;		bit 0: Screen enable during turbo transfers
; $04: Early startup command baudrate:
;		  0: No early startup command
;		  1:  300 bauds
;		  2: 1200 bauds
;		  3: 2400 bauds
; $05-$2A: Null terminated startup command (38 chars max). Pad with 0s
; $2B-$51: Preset 1, null terminated, 0 padded
; $52-$78: Preset 2...
; $79-$9F: Preset 3...
; $A0-$C6: Preset 4...
; $C7-$ED: Preset 5...
setupdata:
!byte $56,$00,$DE,$00,$02
!text "ATF0B57600",$00
_sudf
!fill 43-(_sudf-setupdata),$00
_preset1
!text "ATD LU4FBU.DDNS.NET:6400",00
_p1f
!fill 39-(_p1f-_preset1),$00
_preset2
!text "ATDSOTANOMSXBBS.ORG:6400",00
_p2f
!fill 39-(_p2f-_preset2),$00
_preset3
!text "",00
_p3f
!fill 39-(_p3f-_preset3),$00
_preset4
!text "",00
_p4f
!fill 39-(_p4f-_preset4),$00
_preset5
!text "",00
_p5f
!fill 39-(_p5f-_preset5),$00
_sudend



; --- Load setup file
loadsetup:
    LDA #$02
    STA channel
    LDA _load_drive
    STA fdrive
    LDA #pfname_n-pfname
    LDX #<pfname
    LDY #>pfname
    JSR fopen
    BCS .oerr		; if carry set, an open error has happened
    LDX channel		; filenumber 2
    JSR $FFC6		; call CHKIN (file 2 now used as input)

    LDA #<_sudtmp
    STA $AE
    LDA #>_sudtmp
    STA $AF

    LDY #$00

-	JSR $FFB7		; call READST (read status byte)
    BNE .eof		; either EOF or read error
    JSR $FFCF		; call CHRIN (get a byte from file)
    STA ($AE),Y		; write byte to memory
    INC $AE
    BNE -
    INC $AF
    JMP -			; next byte

.eof
    CMP #$40		; end of file?
    BNE .oerr
    JSR fclose		; close file
    ; Copy setup preferences
    SEI
    +DisRoms a
    LDX #$EF
-	LDA _sudtmp-1,X
    STA setupdata-1,X
    DEX
    BNE -
    +EnKernal a
    CLI
    CLC				; Prefs loaded ok
    RTS

; handle open or read errors
.oerr
    LDA $90			; STatus
    BMI ++			; Device not present?
    JSR fclose
    JSR rechan
++	SEC				; Prefs load error
    RTS
