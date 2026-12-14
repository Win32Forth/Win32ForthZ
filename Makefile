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

.PHONY: all clean test test-asm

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

test: $(BUILD)/w32z
	printf '2 3 + .\n5 SQUARE .\nWORDS\n' | $(BUILD)/w32z

test-asm: $(BUILD)/w32z
	cat $(KDIR)/asmarm.fth $(KDIR)/asmarm-test.fth | $(BUILD)/w32z

clean:
	rm -rf $(BUILD)
