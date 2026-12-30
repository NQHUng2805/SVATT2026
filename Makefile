# ══════════════════════════════════════════════════════════════════════════════
# Makefile — BOF Data Collection Module  (pure C rewrite)
# Target: Windows x64 COFF object file (Havoc / Cobalt Strike BOF)
# Toolchain: mingw-w64 cross-compiler (Linux → Windows)
#
# Usage:
#   make              
#   make debug        
#   make verify       → kiểm tra output .o (symbols, imports)
#   make clean        
#
#   sudo apt install mingw-w64 binutils-mingw-w64-x86-64
# ══════════════════════════════════════════════════════════════════════════════

CC      := x86_64-w64-mingw32-gcc
OBJDUMP := x86_64-w64-mingw32-objdump
NM      := x86_64-w64-mingw32-nm
SRC_DIR   := src
INC_DIR   := include
BUILD_DIR := build
SRC    := $(SRC_DIR)/datacollection.c
TARGET := $(BUILD_DIR)/datacollect.x64.o

# ── Compiler flags ─────────────────────────────────────────────────────────────
# -c                           : chỉ compile, không link (COFF .o)
# -O2                          : tối ưu hoá level 2
# -Wall                        : bật cảnh báo cơ bản
# -DBOF                        : bật #ifdef BOF trong beacon.h
# -D_WIN32_WINNT=0x0601        : target Windows 7+
# -DWIN32_LEAN_AND_MEAN        : giảm bloat từ windows.h
# -fno-stack-protector         : tránh __stack_chk_fail (không tồn tại trong BOF)
# -fno-asynchronous-unwind-tables : loại .eh_frame → giảm size .o
# -static-libgcc               : tránh phụ thuộc libgcc DLL
# -I$(INC_DIR)                 : tìm beacon.h ở ./include/
#
# C-only: không cần -std=c++17, -static-libstdc++, -fno-rtti, -fno-exceptions
# Tất cả string ops inline → không có MSVCRT$ external symbols ngoài WinAPI
CFLAGS := \
    -c \
    -O2 \
    -Wall \
    -Wno-unused-parameter \
    -DBOF \
    -D_WIN32_WINNT=0x0601 \
    -DWIN32_LEAN_AND_MEAN \
    -fno-stack-protector \
    -fno-asynchronous-unwind-tables \
    -static-libgcc \
    -fno-builtin \
    -mno-stack-arg-probe \
    -I$(INC_DIR)

# Debug variant
CFLAGS_DBG := $(filter-out -O2, $(CFLAGS)) -O0 -g -DDEBUG

.PHONY: all debug verify clean check-tools help

all: check-tools $(TARGET)
	@echo ""
	@echo "[+] Build thành công: $(TARGET)"
	@echo "    Chạy 'make verify' để kiểm tra output"

debug: check-tools $(BUILD_DIR)
	$(CC) $(CFLAGS_DBG) $(SRC) -o $(BUILD_DIR)/datacollect.x64.debug.o
	@echo "[+] Debug build: $(BUILD_DIR)/datacollect.x64.debug.o"

$(TARGET): $(SRC) | $(BUILD_DIR)
	$(CC) $(CFLAGS) $< -o $@

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

# ── Verify ────────────────────────────────────────────────────────────────────
verify: $(TARGET)
	@echo "══════════════════════════════════════════"
	@echo " [1] File format (phải là COFF x86-64)"
	@echo "══════════════════════════════════════════"
	file $(TARGET)

	@echo ""
	@echo "══════════════════════════════════════════"
	@echo " [2] Exported symbols (phải có 'go')"
	@echo "══════════════════════════════════════════"
	$(NM) $(TARGET) | grep " T "

	@echo ""
	@echo "══════════════════════════════════════════"
	@echo " [3] Undefined symbols"
	@echo "    Mong đợi: chỉ __imp_KERNEL32$... __imp_ADVAPI32$... __imp_Beacon*"
	@echo "    Cờ đỏ: __imp_strncpy, __imp_snprintf, __imp_strlen... (bare CRT)"
	@echo "══════════════════════════════════════════"
	$(NM) $(TARGET) | grep " U "

	@echo ""
	@echo "══════════════════════════════════════════"
	@echo " [4] BOF API imports (__imp_ symbols)"
	@echo "══════════════════════════════════════════"
	$(OBJDUMP) -t $(TARGET) | grep "__imp_" | awk '{print $$NF}' | sort

	@echo ""
	@echo "══════════════════════════════════════════"
	@echo " [5] Section sizes"
	@echo "══════════════════════════════════════════"
	$(OBJDUMP) -h $(TARGET) | grep -E "^  [0-9]"

check-tools:
	@command -v $(CC) >/dev/null 2>&1 || { \
		echo "[!] Thiếu: $(CC)"; \
		echo "    Cài đặt: sudo apt install mingw-w64"; \
		exit 1; \
	}
	@test -f $(INC_DIR)/beacon.h || { \
		echo "[!] Thiếu: $(INC_DIR)/beacon.h"; \
		exit 1; \
	}
	@test -f $(SRC) || { \
		echo "[!] Thiếu: $(SRC)"; \
		exit 1; \
	}

clean:
	rm -rf $(BUILD_DIR)

help:
	@echo "Targets:"
	@echo "  all      — Build release .o (default)"
	@echo "  debug    — Build với debug symbols"
	@echo "  verify   — Kiểm tra output .o (symbols, imports, sections)"
	@echo "  clean    — Xoá build/"
	@echo "  help     — Hiện menu này"
