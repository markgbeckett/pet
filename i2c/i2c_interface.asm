	;; PET user port addresses and constants
	DDRA 		= $E843
	PORA 		= $E841
	PIRA		= PORA
	UPORT_RD_MASK	= %00000000
	DDRA_WR_MASK	= %00000011 ; Only worry about PA0 and PA1

	;; I2C bitmask
	I2C_SDA 	= %00000001	; PA0  
	I2C_SCL 	= %00000010	; PA1
	I2C_QUIES       = I2C_SCL | I2C_SDA
	
	;; I2C error codes
	I2C_OKAY	= $00
	I2C_NOACK	= $01
	I2C_CLOCK_LO	= $02
	
	;;  Variables (zero-page)
	I2C_BANK	= $50 	; Previously written I2C port output
	I2C_ADDR	= $51	; Address of I2C device
	I2C_DATA	= $52	; Temp store for data to/ from I2C
	I2C_ACK		= $52	; Acknowledgement flag
	I2C_ERR		= $53	; Most recent error
	LOCN		= $54	; (2) Holds screen address
	ROW		= $56	; (1) Holds current print row
	COL		= $57	; (1) Holds current print column
	
!to "i2c_interface.prg",cbm
	;; BASIC loader
	;; 6502 SYS (1037)
	*=$0401
	!word end_of_stub
	!word 100
	!byte $9e
	!text "1037"
	!byte 0
end_of_stub:	
	!word 0

start:

	;; Test timing of pause
p_test: lda #0x00
	sta I2C_ACK

	jsr i2c_start

	jsr pause2s

	lda #$90
	sta I2C_DATA

	jsr i2c_write

	jsr pause2s
	
	jsr i2c_close
	
	brk

d_test:	jsr i2c_scan		; Look for connected devices
	brk			; Jump to TIM


	;; Pause 2 secs
pause2s:
	ldx #08

sloop:	txa
	pha
	ldy #00
	jsr pause
	pla
	tax
	dex
	bne sloop

	rts
	
	;; Pause for 1ms (based on 1MHz clock)
	;;
	;; On entry:
	;;
	;; On exit:
	;; - All registers preserved
	;; 
	;; Timing:
	;;  Including 'jsr', take 999 cycles ~ 1ms at 1MHz:
	;;   8 + 2 + 5(Y-1) + 4 + 14 = 994 (allowing 6 cycles for 'jsr')
	;;   => Y=194 (0xC2)
pause_1ms:	
	;; Save registers (8)
	pha			; (3)
	tya			; (2)
	pha			; (3)

	ldy #0xC2		; (2)

	;; Initialise loop (5*(Y-1)+4)
p1_loop:
	dey			; (2)
	bne p1_loop		; (3/2) +1 if branch across page

	;; Restore registers (8)
	pla			; (3)
	tay			; (2)
	pla			; (3)

	rts			; (6)

	;; Create a delay of ~Y milliseconds
	;;
	;; On entry:
	;;  Y - delay required
	;;
	;; On exit:
	;;  Y - 0
pause:	jsr pause_1ms		; (6)
	dey			; (2)
	bne pause		; (2/3)

	rts			; (6)

	;; Create a 200ms delay
	;;
	;; On entry:
	;;
	;; On exit:
	;;   Y - 0
pause20:
	ldy #20

	jmp pause
	
	;; Force SCL line low
	;;
	;; Relies on output on SCL line previously being set to 00.
	;;
	;; On entry:
	;;
	;; On exit:
	;;   A - undefined
i2c_scl_lo:
	lda DDRA		; Retrieve user-port dir status
	ora #I2C_SCL		; Set SCL line to write mode
	sta DDRA		; Update user-port dir ctrl

	rts
	
	;; Release SCL line high (that is, unless being held low
	;; by a device).
	;;
	;; On entry:
	;;
	;; On exit:
	;;   A - undefined
	;;   ZF = SCL status
i2c_scl_hi:
	lda DDRA		; Retrieve current status
	and #(0xFF-I2C_SCL)	; Set SCL line to be read
	sta DDRA

	jsr pause20		; Short wait

	lda PORA		; Retrieve SCL status
	and #I2C_SCL

	rts
	
	;; Set SDA line low
	;;
	;; Relies on output on SDA line previously being set to 00.
	;;
	;; On entry:
	;;
	;; On exit:
	;;   A - undefined
i2c_sda_lo:
	lda DDRA		; Retrieve user-port dir status
	ora #I2C_SDA		; Set SDA line to write model
	sta DDRA		; Update user-port dir ctrl

	rts

	;; Release SDA line, to let it go high, unless held low by a
	;; device
	;;
	;; On entry:
	;;
	;; On exit:
	;;   A - undefined
i2c_sda_hi:
	lda DDRA
	and #(0xFF-I2C_SDA)
	sta DDRA

	rts

	;; Initialise lines PA0 and PA1 on the PET User Port and set
	;; I2C interface to quiescent values (SCL and SDA floating)
	;; 
	;; On entry:
	;;
	;; On exit:
	;;   A - undefined
	;;   SCL and SDA lines - released by Controller
i2c_init:
	;; Set output values to be zero
	lda 0x00
	and #(0xFF-I2C_QUIES)	; Redundant, included for clarity
	sta PORA

	;; Then release the I2C lines
	lda DDRA
	and #(0xFF-DDRA_WR_MASK)
	sta DDRA

	rts

	
	;; Send start sequence to I2C devices
	;;
	;; Assumes both lines are floating, on entry.
	;;
	;; On entry:
	;;   SDA and SCL - floating
	;; 
	;; On exit:
	;;   A - undefined
	;;   SDA and SCL - pulled low on exit
i2c_start:
	;; Pull SDA line low
	jsr i2c_sda_lo
	jsr pause20

	;; Set SCL low (not officially part of Start)
	jsr i2c_scl_lo

	rts

	;; Send stop sequence to I2C devices
	;;
	;; Currently, lacks error checking (i.e., won't deal with a busy
	;; device)
	;;
	;; On entry:
	;;
	;; On exit:
	;;   A - undefined
	;;   SDA and SCL - released by controller
i2c_stop:	
	;; Force SDA low
	jsr i2c_sda_lo
	jsr pause20

	;; Release SCL (high)
	jsr i2c_scl_hi
	jsr pause20

	;; Release SDA (high)
	jsr i2c_sda_hi
	jsr pause20

	rts

	;; Wait for clock signal to be released by peripherals on the
	;; bus
	;;
	;; SCL assumed to have been released by controller on entry.
	;; 
	;; Will only return if clock goes high, or operation times out
	;;
	;; One entry:
	;;
	;; On exit:
	;; - Carry set, if successful, otherwise reset
	;; - A and Y corrupted
i2c_wait:
	ldy #0x00		; Will make 255 attempts before timing
				; out

iw_loop:
	;; Check SCL status
	lda PIRA		; Read port status
	and I2C_SCL		; Check if SCL is high
	bne iw_ack		; Exit, if so

	;; Check if timed out
	dey
	bne iw_loop
	
	clc			; Clear to indicate failure
	rts
	
iw_ack:
	sec			; Set to indicate success
	rts


	;; Read eight bits from I2C device, which has previously been connected
	;;
	;; On entry:
	;;  SCL - low (e.g., after i2c_start)
	;;  I2C_ACK - Zero, if read should be acknowledged
	;; 
	;; On exit:
	;;   I2C_DATA - byte read
i2c_read:
	jsr i2c_clear_err	; Reset error code
	
	;; Initialise data store, ready to hold data read
	lda #0x00
	sta I2C_DATA

	ldx #0x08		; Will read eight bits

	jsr i2c_sda_hi		; Release SDA line
	jsr pause20

ir_bit:	
	jsr i2c_scl_hi		; Release clock
	jsr i2c_wait		; Wait for Target to release clock
	bcc i2c_clock_lo	; Exit, if failed

	;; Read SDA line (SDA released above, meaning PA0 is in read
	;; mode)
	lda PORA

	;; Accumulate newly read bit into memory store
	ror			; Move bit read into Carry
	rol I2C_DATA		; Then into I2C_DATA

	jsr i2c_scl_lo		; Set clock low

	dex			; Next bit
	bne ir_bit

	;; Acknowledge transfer
	lda I2C_ACK		; Set SDA - will usually be 0 (for ACK)
	bne ir_noack

	jsr i2c_sda_lo		; Set data low
	jsr pause20

	jmp ir_pulse_clock

ir_noack:
	jsr i2c_sda_hi		; Release the SDA line
	jsr pause20

ir_pulse_clock:	
	jsr i2c_scl_hi		; Release SCL and wait for device to
	jsr i2c_wait		; release SCL

	jsr i2c_scl_lo		; Then pull SCL low

	;; Release SDA line
	jsr i2c_sda_hi
	
	rts


	;;  Write 8 bits to an I2C target device, previously addressed
	;; 
	;; On entry:
	;;  SCL - low (e.g., after i2c_start)
	;;  I2C_DATA - byte to write
	;; On exit:
	;;   I2C_ERR - outcome
	;;   CF - acknowledgement received
i2c_write:
	jsr i2c_clear_err	; Reset error code	

	ldx #0x08		; Counter for eight bits to send
	
iw_bit:	rol I2C_DATA		; Retrieve next bit into CF
	bcs iw_one
iw_zero:
	jsr i2c_sda_lo		; Write '0' bit
	jmp iw_cont
iw_one:	jsr i2c_sda_hi		; Write '1' bit

iw_cont:
	jsr i2c_scl_hi		; Release clock and wait
	jsr i2c_wait
	bcc i2c_clock_lo

	jsr pause20		; Allow time for target to read data

	jsr i2c_scl_lo		; Force clock low

	dex			; Check for more bits
	bne iw_bit

	;; Get acknowledgement
	jsr i2c_sda_hi		; Release SDA line
	jsr i2c_scl_hi		; Release clock
	jsr i2c_wait
	bcc i2c_noack

	jsr pause20		; Allow time for target to read data
	lda PORA		; Read data into CF
	ror

	php 			; Save status
	jsr i2c_scl_lo		; Force clock low
	plp			; Retrieve status
	
	rts

	;; Error handler for when no acknowledgement received
i2c_noack:
	lda #I2C_NOACK
	sta I2C_ERR

	rts
	
	;; Error handler for when wait for clock to be released times out
i2c_clock_lo:
	lda #I2C_CLOCK_LO
	sta I2C_ERR

	rts

i2c_clear_err:
	lda #I2C_OKAY
	sta I2C_ERR

	rts

	;; Attempt to engage a target device
	;;
	;; On entry:
	;;   I2C_ADDR - (8-bit) address of device to engage
	;; 
	;; On exit:
	;;   I2C_ERR - Outcome of operation
	;;   CF - Set for success/ reset if failed
i2c_open:	
	jsr i2c_start		; Issue start sequence

	lda I2C_ADDR		; Set data byte to address 
	sta I2C_DATA
	jsr i2c_write

	rts

	;; Disengage a target device and release bus
	;;
	;; On entry:
	;;
	;; On exit:
i2c_close:
	jmp i2c_stop

	;; Search for connect devices
	;;
	;; On entry:
	;;
	;; On exit:
	;;   All registers corrupted
	;;
	;; N.B. LM75A is configured to respond on ID 0x48
i2c_scan:
	lda #0x00		; Set up print location
	sta ROW
	sta COL
	sta I2C_ACK		; Turn on acknowledgements

	lda #0x48		; ID of LM75A sensor
	tay			; Start with device 1

	;; Set up addr
is_loop:
	tya			; Move current id into A
	pha			; Save device id
	
	clc			; Multiply by two and set as device
	rol			; addr
	sta I2C_ADDR

	pha			; Save address
	jsr i2c_open		; Attempt to connect to device
	pla			; Restore address
	
	bcs is_cont		; Skip if failed

	jsr print_num		; Print device address
	inc ROW			; Skip to next row
	
	pla			; Retrieve device id
	tay
	
is_cont:
	jsr i2c_close
	
	iny
	bpl is_loop

	rts


	;; Convert screen coordinates to a display address
	;;
	;; On entry:
	;;   ROW    - row number (0...24)
	;;   COL    - column number (0...39)
	;;
	;; On exit:
	;;   LOCN    - address computed (word)
	;;   A, X, Y - corrupted
c2a:	ldy ROW			; Retrieve row offset
	ldx COL			; Retrieve col offset

	lda ROWSTART_HI,y	; Retrieve high byte of row start
	sta LOCN+1 		; Store

	txa			; Move column offset into A
	clc			; Clear carry
	adc ROWSTART_LO,y	; Add to low byte of row start
	sta LOCN		; Store

	lda LOCN+1		; Deal with any carry to high byte
	adc #00
	sta LOCN+1

	rts

	;; Look-up table of screen address of first character
	;; in each of the 25 screen rows (low byte first)
ROWSTART_LO:
	!byte $00, $28, $50, $78, $A0, $C8, $F0, $18
	!byte $40, $68, $90, $B8, $E0, $08, $30, $58
	!byte $80, $A8, $D0, $F8, $20, $48, $70, $98
	!byte $C0

ROWSTART_HI:
	!byte $80, $80, $80, $80, $80, $80, $80, $81
	!byte $81, $81, $81, $81, $81, $82, $82, $82
	!byte $82, $82, $82, $82, $83, $83, $83, $83
	!byte $83	

	;; Print number to screen
	;;
	;; On entry:
	;;   LOCN, LOCN+1 - location to print to
	;;   A - number to print
	;;
	;; On exit:
	;; 
print_num:
	pha			; Save A for later
	
	jsr c2a			; Convert screen coords into address

	pla			; Retrieve and save number
	pha

	;; Isolate high digit
	and #$F0
	lsr
	lsr
	lsr
	lsr

	;; Translate to screen code
PN_LOOP:
	adc #48			; Carry will be cleared by previous shift
	ldy #00
	sta (LOCN),y

	;; Retrieve low byte
	pla

	and #$0F
	adc #48
	iny
	sta (LOCN),y
	
	rts
