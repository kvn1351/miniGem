APP := miniGem.app
CONTENTS := $(APP)/Contents
CONFIG ?= release
AUTO_IDENTITY := $(shell security find-identity -p codesigning 2>/dev/null | sed -n 's/.*"\(miniGem Development\)".*/\1/p' | head -n 1)
ifeq ($(strip $(AUTO_IDENTITY)),)
AUTO_IDENTITY := -
endif
CODESIGN_IDENTITY ?= $(AUTO_IDENTITY)
DEVELOPER_DIR_ACTIVE := $(shell xcode-select -p 2>/dev/null)
CLT_TEST_PLUGIN := /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib
ifeq ($(DEVELOPER_DIR_ACTIVE),/Library/Developer/CommandLineTools)
SWIFT_TEST_FLAGS := $(if $(wildcard $(CLT_TEST_PLUGIN)),-Xswiftc -load-plugin-library -Xswiftc $(CLT_TEST_PLUGIN),)
endif

run: build
	-pkill -x miniGem
	open $(APP)

check-js:
	@if command -v node >/dev/null 2>&1; then \
		for f in Resources/*.js; do node --check "$$f" || exit 1; done; \
	fi

test: check-js
	swift test $(SWIFT_TEST_FLAGS)

build: check-js Resources/miniGem.icns
	swift build -c $(CONFIG)
	rm -rf $(APP)
	mkdir -p $(CONTENTS)/MacOS $(CONTENTS)/Resources
	cp "$$(swift build -c $(CONFIG) --show-bin-path)/miniGem" $(CONTENTS)/MacOS/
	cp Resources/Info.plist $(CONTENTS)/
	cp Resources/*.js Resources/miniGem.icns $(CONTENTS)/Resources/
	codesign --force --sign "$(CODESIGN_IDENTITY)" --timestamp=none $(APP)

install: build
	rm -rf /Applications/$(APP)
	ditto $(APP) /Applications/$(APP)

clean:
	rm -rf .build $(APP)

.PHONY: run check-js test build install clean
