@ Zynq-7000 CPU0 baslangic kodu: MMU + L1/L2 onbellek + VFP, isletim sistemi yok
    .syntax unified
    .cpu cortex-a9
    .fpu neon
    .arm
    .section .text.start,"ax"
    .global _start, warm_start
    .type _start, %function
    .type warm_start, %function
_start:
    cpsid   if, #0x13
    mrc     p15,0,r0,c1,c0,0
    bic     r0,r0,#0x1000           @ I
    bic     r0,r0,#0x0800           @ Z
    bic     r0,r0,#0x2000           @ V
    bic     r0,r0,#0x0007           @ C,A,M
    mcr     p15,0,r0,c1,c0,0
    isb
    mov     r0,#0
    mcr     p15,0,r0,c8,c7,0        @ TLB
    mcr     p15,0,r0,c7,c5,0        @ I$
    mcr     p15,0,r0,c7,c5,6        @ BP
    @ L1 D$ gecersiz kil: 256 set x 4 yol, 32 bayt satir
    mov     r1,#0
1:  mov     r2,#0
2:  orr     r3,r2,r1
    mcr     p15,0,r3,c7,c6,2
    add     r2,r2,#32
    cmp     r2,#0x2000
    blo     2b
    adds    r1,r1,#0x40000000
    bne     1b
    dsb
    ldr     r0,=vectors
    mcr     p15,0,r0,c12,c0,0
    @ hata kipleri icin yigin
    ldr     r0,=__exc_stack_top
    cps     #0x17
    mov     sp,r0
    cps     #0x1b
    mov     sp,r0
    cps     #0x13
    ldr     sp,=__stack_top
    @ VFP/NEON
    mrc     p15,0,r0,c1,c0,2
    orr     r0,r0,#0xf00000
    mcr     p15,0,r0,c1,c0,2
    isb
    mov     r0,#0x40000000
    vmsr    fpexc,r0
    bl      mmu_table_init
    ldr     r0,=mmu_table
    orr     r0,r0,#0x08             @ RGN=01 (WBWA)
    mcr     p15,0,r0,c2,c0,0
    mov     r0,#0
    mcr     p15,0,r0,c2,c0,2
    mov     r0,#1
    mcr     p15,0,r0,c3,c0,0
    dsb
    isb
    bl      l2_enable
    mrc     p15,0,r0,c1,c0,0
    ldr     r1,=0x1805              @ I Z C M
    orr     r0,r0,r1
    mcr     p15,0,r0,c1,c0,0
    dsb
    isb
    @ .data'nin temiz kopyasini sakla (Quit Game sonrasi yeniden baslatmak icin)
    ldr     r0,=__data_backup
    ldr     r1,=__data_start
    ldr     r2,=__data_end
1:  cmp     r1,r2
    ldrlo   r3,[r1],#4
    strlo   r3,[r0],#4
    blo     1b
warm_start:                         @ Quit Game buraya doner
    ldr     sp,=__stack_top
    ldr     r0,=__data_start
    ldr     r1,=__data_backup
    ldr     r2,=__data_end
1:  cmp     r0,r2
    ldrlo   r3,[r1],#4
    strlo   r3,[r0],#4
    blo     1b
    ldr     r0,=__bss_start
    ldr     r2,=__bss_end
    mov     r3,#0
1:  cmp     r0,r2
    strlo   r3,[r0],#4
    blo     1b
    bl      __libc_init_array
    bl      main
    b       exit

    .global _init, _fini
    .type _init, %function
    .type _fini, %function
_init: _fini:
    bx      lr

    .balign 32
vectors:
    b   v_hang
    b   v_und
    b   v_hang
    b   v_pabt
    b   v_dabt
    b   v_hang
    b   v_hang
    b   v_hang
v_hang: mov r0,#0
    mov r1,lr
    b   fault
v_und: mov r0,#1
    sub r1,lr,#4
    b   fault
v_pabt: mov r0,#2
    sub r1,lr,#4
    b   fault
v_dabt: mov r0,#3
    sub r1,lr,#8
    b   fault
