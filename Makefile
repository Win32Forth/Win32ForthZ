# Win32ForthZ — 32-bit ITC Forth for Apple Silicon
# Public domain.

DEVELOPER_DIR ?= /Applications/Xcode-beta.app/Contents/Developer
export DEVELOPER_DIR

KDIR := Win32ForthZ/Kernel
BUILD := build

AS  := $(shell DEVELOPER_DIR=$(DEVELOPER_DIR) xcrun -sdk macosx --find as)
CC  := $(shell DEVELOPER_DIR=$(DEVELOPER_DIR) xcrun -sdk macosx --find cc)
SDK := $(shell DEVELOPER_DIR=$(DEVELOPER_DIR) xcrun -sdk macosx --show-sdk-path)

ASFLAGS := -arch arm64 -I$(KDIR)
CFLAGS  := -arch arm64 -isysroot $(SDK) -I$(KDIR) -Wall -Wextra -O2

.PHONY: all clean test test-asm test-host test-meta test-img test-inc test-does test-locals test-lib test-eval test-circle

all: $(BUILD)/w32z

$(BUILD):
	mkdir -p $(BUILD)

$(BUILD)/forth.o: $(KDIR)/forth.s $(KDIR)/kernel.fth | $(BUILD)
	cd $(KDIR) && $(AS) -arch arm64 -I. -o $(abspath $@) forth.s

$(BUILD)/kernel_host.o: $(KDIR)/kernel_host.c $(KDIR)/kernel_api.h | $(BUILD)
	$(CC) $(CFLAGS) -c -o $@ $(KDIR)/kernel_host.c

$(BUILD)/w32z_cli.o: $(KDIR)/w32z_cli.c $(KDIR)/kernel_api.h | $(BUILD)
	$(CC) $(CFLAGS) -c -o $@ $(KDIR)/w32z_cli.c

$(BUILD)/w32z: $(BUILD)/forth.o $(BUILD)/kernel_host.o $(BUILD)/w32z_cli.o
	$(CC) $(CFLAGS) -o $@ $^

$(BUILD)/tkernel_enter.o: $(KDIR)/tkernel_enter.s | $(BUILD)
	$(AS) -arch arm64 -o $@ $<

$(BUILD)/tkernel_load.o: $(KDIR)/tkernel_load.c | $(BUILD)
	$(CC) $(CFLAGS) -DW32Z_IMG_MAIN -c -o $@ $(KDIR)/tkernel_load.c

$(BUILD)/tkernel_load_lib.o: $(KDIR)/tkernel_load.c $(KDIR)/kernel_api.h | $(BUILD)
	$(CC) $(CFLAGS) -c -o $@ $(KDIR)/tkernel_load.c

$(BUILD)/tkernel_eval_cli.o: $(KDIR)/tkernel_eval_cli.c $(KDIR)/kernel_api.h | $(BUILD)
	$(CC) $(CFLAGS) -c -o $@ $(KDIR)/tkernel_eval_cli.c

$(BUILD)/w32z_img: $(BUILD)/tkernel_enter.o $(BUILD)/tkernel_load.o
	$(CC) $(CFLAGS) -o $@ $^
	codesign -s - --entitlements tools/w32z_img.entitlements -f $@

$(BUILD)/w32z_eval: $(BUILD)/tkernel_enter.o $(BUILD)/tkernel_load_lib.o $(BUILD)/tkernel_eval_cli.o
	$(CC) $(CFLAGS) -o $@ $^
	codesign -s - --entitlements tools/w32z_img.entitlements -f $@

test: $(BUILD)/w32z
	printf '2 3 + .\n5 SQUARE .\nWORDS\n' | $(BUILD)/w32z

test-asm: $(BUILD)/w32z
	cat $(KDIR)/asmarm.fth $(KDIR)/asmarm-test.fth | $(BUILD)/w32z

test-host: $(BUILD)/w32z
	$(BUILD)/w32z < $(KDIR)/host-test.fth

test-meta: $(BUILD)/w32z
	$(BUILD)/w32z < $(KDIR)/meta-run.fth
	test -s $(BUILD)/tkernel.img

test-img: test-meta $(BUILD)/w32z_img
	printf '2 3 + .\nBYE\n' | $(BUILD)/w32z_img $(BUILD)/tkernel.img

test-inc: test-img
	printf 'INCLUDE Win32ForthZ/Kernel/inc-probe.fth\n.\nINCLUDE Win32ForthZ/Kernel/tinc-ok.fth\nINC-OK .\nINCLUDE Win32ForthZ/Kernel/tinc-nest.fth\nINC-OK .\n.\nINCLUDE no-such.fth\nBYE\n' | $(BUILD)/w32z_img $(BUILD)/tkernel.img

test-does: test-img
	printf 'INCLUDE Win32ForthZ/Kernel/tdoes-test.fth\nBYE\n' | $(BUILD)/w32z_img $(BUILD)/tkernel.img

test-locals: test-img
	printf 'INCLUDE Win32ForthZ/Kernel/tlocals-test.fth\nBYE\n' | $(BUILD)/w32z_img $(BUILD)/tkernel.img

test-lib: test-img
	printf 'INCLUDE Win32ForthZ/Resources/Library/extend-mac.fth\nBYE\n' | $(BUILD)/w32z_img $(BUILD)/tkernel.img

test-eval: test-meta $(BUILD)/w32z_eval
	$(BUILD)/w32z_eval $(BUILD)/tkernel.img '2 3 + .'

# Image A (forth.s) writes B, B writes C, B and C match. Not part of `test`.
test-circle: test-meta $(BUILD)/w32z_img
	printf 'INCLUDE Win32ForthZ/Kernel/meta-self.fth\n' | $(BUILD)/w32z_img $(BUILD)/tkernel.img
	test -s $(BUILD)/tkernel-next.img
	mv $(BUILD)/tkernel-next.img $(BUILD)/tkernel-self.img
	printf 'INCLUDE Win32ForthZ/Kernel/meta-self.fth\n' | $(BUILD)/w32z_img $(BUILD)/tkernel-self.img
	cmp $(BUILD)/tkernel-self.img $(BUILD)/tkernel-next.img
	printf '2 3 + .\nBYE\n' | $(BUILD)/w32z_img $(BUILD)/tkernel-next.img

clean:
	rm -rf $(BUILD)
