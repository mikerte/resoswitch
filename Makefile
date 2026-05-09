APP_NAME := ResoSwitch
VERSION := $(shell cat VERSION)
BUILD_NUMBER := 7
BUILD_DIR := build
APP_DIR := $(BUILD_DIR)/$(APP_NAME).app
CONTENTS_DIR := $(APP_DIR)/Contents
MACOS_DIR := $(CONTENTS_DIR)/MacOS
RESOURCES_DIR := $(CONTENTS_DIR)/Resources
FRAMEWORKS_DIR := $(CONTENTS_DIR)/Frameworks
MODULE_CACHE := $(BUILD_DIR)/ModuleCache
DIST_DIR := dist
PKG_PATH := $(DIST_DIR)/$(APP_NAME)-$(VERSION).pkg
DMG_PATH := $(DIST_DIR)/$(APP_NAME)-$(VERSION).dmg
SIGN_STAMP := $(BUILD_DIR)/.signed
SPARKLE_FRAMEWORK := vendor/Sparkle.framework

.PHONY: all app clean dmg installer release run uninstall-local

all: app

app: $(SIGN_STAMP)

$(MACOS_DIR)/$(APP_NAME): src/ResoSwitch.m
	mkdir -p "$(MACOS_DIR)" "$(MODULE_CACHE)"
	clang -fobjc-arc \
		-fmodules -fmodules-cache-path="$(MODULE_CACHE)" \
		-framework AppKit \
		-framework CoreGraphics \
		-framework IOKit \
		-framework ServiceManagement \
		-mmacosx-version-min=13.0 \
		-o "$@" "$<"

$(CONTENTS_DIR)/Info.plist: resources/Info.plist.in resources/ResoSwitch.icns VERSION
	mkdir -p "$(CONTENTS_DIR)" "$(RESOURCES_DIR)"
	sed -e "s/@VERSION@/$(VERSION)/g" -e "s/@BUILD@/$(BUILD_NUMBER)/g" "$<" > "$@"
	cp resources/ResoSwitch.icns "$(RESOURCES_DIR)/ResoSwitch.icns"

$(SIGN_STAMP): $(MACOS_DIR)/$(APP_NAME) $(CONTENTS_DIR)/Info.plist
	if [ -d "$(SPARKLE_FRAMEWORK)" ]; then mkdir -p "$(FRAMEWORKS_DIR)" && ditto --norsrc "$(SPARKLE_FRAMEWORK)" "$(FRAMEWORKS_DIR)/Sparkle.framework"; fi
	codesign --force --deep --sign - "$(APP_DIR)"
	touch "$@"

run: all
	open "$(APP_DIR)"

installer: all
	sh scripts/build-installer.sh "$(APP_NAME)" "$(VERSION)" "$(APP_DIR)" "$(PKG_PATH)"

dmg: installer
	sh scripts/build-dmg.sh "$(APP_NAME)" "$(VERSION)" "$(PKG_PATH)" "$(DMG_PATH)"

release: installer dmg
	sh scripts/generate-appcast.sh "$(APP_NAME)" "$(VERSION)" "$(DMG_PATH)" "$(DIST_DIR)/appcast.xml"

uninstall-local:
	sh scripts/uninstall.sh

clean:
	-xattr -cr "$(BUILD_DIR)" "$(DIST_DIR)" 2>/dev/null
	-find "$(BUILD_DIR)" "$(DIST_DIR)" -exec xattr -d com.apple.provenance {} \; 2>/dev/null
	-rm -rf "$(BUILD_DIR)/ResoSwitch.app" "$(BUILD_DIR)/ModuleCache" "$(BUILD_DIR)"/installer-root-* "$(BUILD_DIR)/pkg-work" "$(BUILD_DIR)/dmg-root" "$(BUILD_DIR)/.signed" "$(DIST_DIR)"
