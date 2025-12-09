.PHONY: build release install uninstall clean test run help

# Default target
all: build

# Build debug version
build:
	swift build

# Build optimized release version
release:
	swift build -c release

# Install to /usr/local/bin
install: release
	cp .build/release/mtg /usr/local/bin/mtg
	@echo "Installed mtg to /usr/local/bin/mtg"

# Remove from /usr/local/bin
uninstall:
	rm -f /usr/local/bin/mtg
	@echo "Removed mtg from /usr/local/bin"

# Clean build artifacts
clean:
	swift package clean
	rm -rf .build

# Run the debug build
run: build
	.build/debug/mtg

# Run with --detail flag
run-detail: build
	.build/debug/mtg --detail

# Run with --json flag
run-json: build
	.build/debug/mtg --json

# Quick test - run all output modes
test: build
	@echo "=== Default output ==="
	.build/debug/mtg
	@echo ""
	@echo "=== Detail output ==="
	.build/debug/mtg --detail
	@echo ""
	@echo "=== JSON output ==="
	.build/debug/mtg --json
	@echo ""
	@echo "=== No color output ==="
	.build/debug/mtg --no-color
	@echo ""
	@echo "=== Help output ==="
	.build/debug/mtg --help

# Show help
help:
	@echo "Available targets:"
	@echo "  make build      - Build debug version"
	@echo "  make release    - Build optimized release version"
	@echo "  make install    - Build release and install to /usr/local/bin"
	@echo "  make uninstall  - Remove from /usr/local/bin"
	@echo "  make clean      - Remove build artifacts"
	@echo "  make run        - Build and run (debug)"
	@echo "  make run-detail - Build and run with --detail"
	@echo "  make run-json   - Build and run with --json"
	@echo "  make test       - Build and run all output modes"
	@echo "  make help       - Show this help"
