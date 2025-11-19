;///// Macros /////

a = 0
x = 1
y = 2

!macro DisKernal .r{	; Disable Kernal (X)
    !if .r = a{
        LDA #$35
        STA $01
    }
    !if .r = x{
        LDX #$35
        STX $01
    }
    !if .r = y{
        LDY #$35
        STY $01
    }
}

!macro DisRoms .r{	; Disable all ROMs (A)
    !if .r = a{
        LDA #$34
        STA $01
    }
    !if .r = x{
        LDX #$34
        STX $01
    }
    !if .r = y{
        LDY #$34
        STY $01
    }
}

!macro EnKernal .r{	; Enable Kernal (A)
    !if .r = a{
        LDA #$37
        STA $01
    }
    !if .r = x{
        LDX #$37
        STX $01
    }
    !if .r = y{
        LDY #$37
        STY $01
    }
}

!macro SetCursor .col, .row {
    CLC
    LDY #.col
    LDX #.row
    JSR PLOT
}

; .Y contains number of characters printed on exit
!macro StringOut .addr {
    LDA #<.addr
    LDY #>.addr
    JSR STROUT
}

!macro _Version_{	; Insert version number string
    !src "version.asm"
}
