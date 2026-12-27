# sudo apt install gcc-arm-none-eabi libnewlib-arm-none-eabi make Cikti: ../prebuilt/doom.elf   (make TEST=1 -> QEMU surumu)
CC = arm-none-eabi-gcc
B := $(if $(TEST),build-qemu,build)
OUT := $(if $(TEST),$(B)/doom.elf,../prebuilt/doom.elf)
CFLAGS = -mcpu=cortex-a9 -mfpu=neon -mfloat-abi=hard -marm -O2 -g1 -std=gnu99 -fno-strict-aliasing \
  -fwrapv -fcommon -w -Wno-implicit-function-declaration -Wno-implicit-int -Wno-int-conversion -Wno-incompatible-pointer-types -MMD -DCMAP256 -DDOOMGENERIC_RESX=320 -DDOOMGENERIC_RESY=200 -DNORMALUNIX -DLINUX -Iport -Idoom $(if $(TEST),-DQEMU_TEST)
SRC := $(wildcard doom/*.c port/*.c) $(if $(TEST),qemu_input.c)
OBJ := $(SRC:%.c=$(B)/%.o) $(B)/port/start.o
$(OUT): $(OBJ) port/link.ld
	$(CC) $(CFLAGS) -nostartfiles -T port/link.ld -o $@ $(OBJ) -lm
$(B)/%.o: %.c ; @mkdir -p $(@D); $(CC) $(CFLAGS) -c $< -o $@
$(B)/%.o: %.S ; @mkdir -p $(@D); $(CC) $(CFLAGS) -c $< -o $@
clean: ; rm -rf build build-qemu
-include $(OBJ:.o=.d)
