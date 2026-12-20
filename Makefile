APP := miniGem.app
CONTENTS := $(APP)/Contents
CONFIG ?= release
CODESIGN_IDENTITY ?= -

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
