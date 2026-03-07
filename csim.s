.syntax unified

.extern __estack

.section .ivt,"a",%progbits
.type ivt, %object
 ivt:
    .word __estack
    .word __reset
    .space 400
.size  ivt, .-ivt
.section .text

.thumb
.thumb_func
.global __reset
__reset:
    
    /*RCC*/
    ldr r0, RCC
    /*GPIO A mask*/
    mov r1,#1
    str r1,[r0,#48]
    /*GPIO AF setup*/
    ldr r3, GPIO
    ldr r1,MODER_MASK
    ldr r2,[r3]
    orr r1,r2
    str r1 ,[r3]
    str r1 ,[r3,#8]
    /*AF MASK*/
    mov r1, #0x770
    ldr r2,[r3,#36]
    orr r1,r2
    str r1 ,[r3,#36]
    
    /*USART1 enable*/
    mov r1,#0x10
    str r1,[r0,#68]

    ldr r12,USART1
    /*brr for 115200 with 16 mhz clock*/
    mov r1,#0x8B
    str r1, [r12,#8]
    mov r1,#0x200C
    str r1, [r12,#12]
init_check:
    ldr r0, [r12]
    tst r0, #0x40
    beq init_check
    b sim_start
.align 2
RCC:
.word 0x40023800
GPIO:
.word 0x40020000
MODER_MASK:
.word 0x280000
USART1:
.word 0x40011000
.ltorg


.thumb_func
sim_start:
    ldr sp,=__estack
    sub sp,#256
    /*readbuff*/
    mov r11,sp
    ldr r0,=start_str
    bl tx_str
    bl get_input
    bl parse_dec
    mov r8,#1
    mov r7,#1
    lsl r8,r0
    mov r6,r8
    lsl r7,r0
    sub r8,#1
    
    mov r1,r6,lsl #2
    push {r1}
    ldr r0,=start_str3
    bl tx_str
    bl get_input
    bl parse_dec
    pop {r1}
    lsl r1,r0
    lsl r6,r0
    mov r5,r0 
    sub sp,r1
    mov r9,sp
    mov r0,r6
    mov r1,sp
    mov r2,#1

init_tag_array:
    str r2,[r1],#4
    subs r0,#1
    bne init_tag_array

    ldr r0,=start_str2
    bl tx_str
    bl get_input
    bl parse_dec
    mov r10,r0
    lsl r8,r0
    lsl r7,r0
    sub r7,#1
    mvn r7,r7

    b interactive_start
.ltorg

.thumb_func
interactive_start:
    ldr r0,=interactive_str
    bl tx_str
interactive:
    bl get_input
    ldrb r3,[r11]
    cmp r3,#0x72
    beq sim_start
    cmp r3,#0x68
    beq interactive_start
    cmp r3,#0x74
    beq print_info
    add r1,r11,#2
    bl parse_hex
    cmp r3,#0x70
    it eq
    moveq r1,#0
    beq cache_inter
    cmp r3,#0x69
    it eq
    moveq r1,#1
    bne interactive
cache_inter:
    bl check_cache
    b interactive
print_info:
    ldr r0,=info_str
    bl tx_str
    bl print_info_func
    b interactive
cache_inter:
.ltorg


.thumb_func
print_info_func:
    push {r6-r8,r10,lr}
    mov r2,r9
    mov r7,#1
    lsl r7,r5
    mov r4,r6
    mov r6,#0
    mov r8,#0
head_loop:
    cmp r6,#0
    bne pi_loop
    bl print_nl
    mov r0,r8
    bl print_dec
    add r8,#1
    mov r6,r7
    bl print_nl
pi_loop:
    ldr r0,[r2],#4
    bl print_hex
    sub r6,#1
    subs r4,#1
    bne head_loop
    bl print_nl
    pop {r6-r8,r10,pc}

.thumb_func
check_cache:
    push {r6,lr}
    mov r6,r1
    mov r3,#1
    lsl r3,r5
    and r1,r0,r8
    lsr r1,r10
    lsl r1,#2
    lsl r1,r5
    mov r4,r1
check_loop:
    ldr r2,[r9,r4]
    and r0,r7
    eor r7,#1
    and r2,r7
    eor r7,#1
    cmp r2,r0
    beq success
    subs r3,#1
    add r4,#4
    bne check_loop
fail:
    cmp r6,#1
    beq exit
    cmp r5,#0
    ite eq
    streq r0,[r9,r1]
    blne cache_miss

    ldr r0,=miss_str
    b exit
success:
    cmp r6,#1
    beq inv
    cmp r5,#0
    it ne
    blne cache_hit
    ldr r0,=hit_str
    b exit
inv: 
    cmp r5,#0 
    orr r0,#1
    ite eq 
    streq r0,[r9,r1]
    blne invalidate
    ldr r0,=inv_str
exit:
    bl tx_str
    pop {r6,pc}
.ltorg


.thumb_func
invalidate:
    push {r0,r1,r4,r5,r6}
    sub r0,r4,r1
    /*r0 is the index of the way hit*/
    lsr r0,#2
    ldr r2,[r9,r1]
    ands r6,r2,#1
    lsr r2,#1
    mov r4,r5
    subs r4,#1
    mov r5,#0
inv_loop:
    mov r1,#1
    /*look at the index bits from the top*/
    lsr r3,r0,r4
    /*same idea as cache miss, traverse the plru tree*/
    lsl r1,r5
     
    lsl r5,#1
    ands r3,#1
    beq clear
    add r5,#2
    /*try to clear the bit if its 1 to point it away from the logic*/
    orr r2,r1
    b inv_cont
clear:
    add r5,#1
    /*try to toggle the bit */
    bic r2,r1
inv_cont:
    subs r4,#1
    bcs inv_loop
    lsl r2,#1
    pop {r0,r1,r4}
    cbnz r4, update_full
    orr r2,#1
    b inv_exit
update_full:
    orr r2,r6
    orr r0,#1
    str r0,[r9,r4]
inv_exit:
    pop {r5,r6}
    /*tag is preseved*/
    str r2,[r9,r1]
    bx lr

.thumb_func
cache_hit:
    push {r1,r5,r6}
    sub r0,r4,r1
    /*r0 is the index of the way hit*/
    lsr r0,#2
    ldr r2,[r9,r1]
    ands r6,r2,#1
    lsr r2,#1
    mov r4,r5
    subs r4,#1
    mov r5,#0
hit_loop:
    mov r1,#1
    /*look at the index bits from the top*/
    lsr r3,r0,r4
    /*same idea as cache miss, traverse the plru tree*/
    lsl r1,r5
     
    lsl r5,#1
    ands r3,#1
    beq toggle
    add r5,#2
    /*try to clear the bit if its 1 to point it away from the logic*/
    bic r2,r1
    b hit_cont
toggle:
    add r5,#1
    /*try to toggle the bit */
    orr r2,r1
hit_cont:
    subs r4,#1
    bcs hit_loop
    lsl r2,#1
    orr r2,r6
    pop {r1,r5,r6}
    /*tag is preseved*/
    str r2,[r9,r1]
    bx lr

.thumb_func
cache_miss:
    push {r0,r1,r5,r6}
    ldr r0,[r9,r1]
    ands r6,r0,#1
    lsr r0,#1
    
    mov r4,#1
    lsl r4,r5
    /*start with maximum possible value(index of the way)*/
    sub r4,#1

    mov r3,#0
    /*r5 holds log2(ways)*/
    mov r1,r5
    sub r1,#1
miss_loop:
    /*r2 stores the mask to check the plru bit*/
    mov r2,#1
    /*r3 stores the current plru node */
    lsl r2,r3
    /*index = 2(node) + i so we double r3 every iteration*/
    lsl r3,#1
    tst r2,r0
    bne right
    mov r5,#1
    lsl r5,r1
    /*if node 0 == 0 then the top bit is 0 if next node is 0 then top-1 bit is 0 so we toggle it here*/
    eor r4,r5
    add r3,#1
    b miss_cont
right:
    add r3,#2
miss_cont:
    /*toggle bits in the mask to point away*/
    eor r0,r2
    subs r1,#1   
    bcs miss_loop
    
    lsl r4,#2
    mov r3,r0
    lsl r3,#1
    cmp r4,#0
    it ne
    orrne r3,r6
    pop {r0,r1,r5,r6}
    beq update_zero 
    add r4,r1
    str r0,[r9,r4]
    ldr r0,[r9,r1]
    and r0,r7 
update_zero:
    orr r0,r3    
    str r0,[r9,r1]
    bx lr

.thumb_func
get_input:
    push {lr}
    mov r1,r11
    mov r2,#0
wait_rx:
    bl rx_byte
    cmp r0,#0x0D
    beq input_exit
    strb r0,[r1],#1
    add r2,#1
    cmp r2,#255
    beq sim_start
wait_tx:
    bl tx_byte
    b wait_rx
input_exit:
    mov r0,#0
    strb r0,[r1]
    bl print_nl
    pop {pc}

.thumb_func
print_nl:
    push {lr}
    mov r0,#0x0D
    bl tx_byte
    mov r0,#0xA
    bl tx_byte
    pop {pc}

.thumb_func
parse_hex:
    mov r0,#0
parse_hex_loop:
    ldrb r2,[r1],#1
    cmp r2,#0
    it eq
    bxeq lr
    cmp r2,#0x40
    ite lo
    sublo r2,#0x30
    subhs r2,#87
    lsl r0,#4
    orr r0,r2
    b parse_hex_loop

.thumb_func
print_hex:
    push {lr}
    mov r1,r0
    
    mov r10,#28
hex_loop:
    lsr r0,r1,r10
    and r0,#0xF
    cmp r0,#0xA
    ite lo
    addlo r0,#0x30
    addhs r0,#87
    bl tx_byte

    subs r10,#4
    bpl hex_loop
    mov r0,#0x20
    bl tx_byte
    pop {pc}

.thumb_func
print_dec:
    push {r2,lr}
    mov r3,sp
    sub sp,#16
    mov r1,#0
    mov r2,#10
    strb r1,[r3,#-1]!

dec_loop:
    udiv r10,r0,r2
    mls r1,r10,r2,r0
    add r1,#0x30
    strb r1,[r3,#-1]!
    mov r0,r10
    cmp r0,#0
    bne dec_loop
    mov r0,r3
    bl tx_str
    add sp,#16
    pop {r2,pc}
    
.thumb_func
parse_dec:
    mov r0,#0
    mov r1,r11
    mov r3,#10
parse_dec_loop:
    ldrb r2,[r1],#1
    cmp r2,#0
    it eq
    bxeq lr
    sub r2,#0x30
    mul r0,r3
    add r0,r2
    b parse_dec_loop

.thumb_func
tx_str:
    push {lr}
    mov r1,r0
tx_loop:
    ldrb r0,[r1],#1
    cmp r0,#0
    ite eq
    popeq {pc}
    blne tx_byte
    b tx_loop

.thumb_func
tx_byte:
    ldr r3,[r12]
    tst r3,#0x80
    beq tx_byte
    str r0,[r12,#4]
    bx lr

.thumb_func
rx_byte:
    ldr r3,[r12]
    tst r3,#0x20
    beq wait_rx
    ldr r0,[r12,#4]
    bx lr

.section .rodata
start_str:
    .asciz "CSIM \r\ninput log2(num of sets)\r\n"
start_str2:
    .asciz "input log2(size of line)\r\n"
start_str3:
    .asciz "input log2(number of ways)\r\n"
interactive_str:
    .asciz "h = print this str,t = print current tags, r = restart the application,i [addr] = invalidate addr , p [addr] = poke addr\r\n"
hit_str:
    .asciz "HIT!\r\n"
miss_str:
    .asciz "MISS!\r\n"
info_str:
    .asciz "Current tags are : \r\n"
inv_str:
    .asciz "Invalidated \r\n"
