APP := miniGem.app
CONTENTS := $(APP)/Contents
CONFIG ?= release
AUTO_IDENTITY := $(shell security find-identity -p codesigning 2>/dev/null | sed -n 's/.*"\(miniGem Development\)".*/\1/p' | head -n 1)
ifeq ($(strip $(AUTO_IDENTITY)),)
AUTO_IDENTITY := $(shell security find-identity -v -p codesigning 2>/dev/null | sed -n 's/.*"\([^"]*\)".*/\1/p' | head -n 1)
endif
ifeq ($(strip $(AUTO_IDENTITY)),)
AUTO_IDENTITY := -
endif
CODESIGN_IDENTITY ?= $(AUTO_IDENTITY)

run: build
	-pkill -x miniGem
	open $(APP)

build: Resources/miniGem.icns
	swift build -c $(CONFIG)
	mkdir -p $(CONTENTS)/MacOS $(CONTENTS)/Resources
	cp "$$(swift build -c $(CONFIG) --show-bin-path)/miniGem" $(CONTENTS)/MacOS/
	cp Resources/Info.plist $(CONTENTS)/
	cp Resources/*.js Resources/miniGem.icns $(CONTENTS)/Resources/
	codesign --force --sign "$(CODESIGN_IDENTITY)" --timestamp=none $(APP)

install: build
	ditto $(APP) /Applications/$(APP)

clean:
	rm -rf .build $(APP)

.PHONY: run build install clean
