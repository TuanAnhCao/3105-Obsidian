export THEOS=/home/tuananh/theos
ARCHS = arm64
DEBUG = 0
FINALPACKAGE = 1
FOR_RELEASE = 1
TARGET := iphone:clang:16.1:16.0

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = ThreeOneOSFive
ThreeOneOSFive_BUNDLE_NAME = 3105
ThreeOneOSFive_FILES = $(wildcard ThreeOneOSFive/*.swift) \
	$(wildcard ThreeOneOSFive/views/*.swift) \
	$(wildcard ThreeOneOSFive/helpers/*.swift) \
	$(wildcard ThreeOneOSFive/helpers/*.m) \
	$(wildcard ThreeOneOSFive/exploit/*.c) \
	$(wildcard ThreeOneOSFive/exploit/*.m) \
	$(wildcard ThreeOneOSFive/kexploit/*.m)

ThreeOneOSFive_SWIFT_BRIDGING_HEADER = ThreeOneOSFive/ThreeOneOSFive-Bridging-Header.h
ThreeOneOSFive_FRAMEWORKS = UIKit Foundation SwiftUI Combine CryptoKit ImageIO QuickLook Security UniformTypeIdentifiers IOSurface
ThreeOneOSFive_CFLAGS = -fobjc-arc -w -IThreeOneOSFive -IThreeOneOSFive/exploit -IThreeOneOSFive/kexploit -IThreeOneOSFive/helpers -I$(THEOS)/vendor/templates/ios/xpc_service/headers
ThreeOneOSFive_SWIFTFLAGS = -swift-version 5 -IThreeOneOSFive
ThreeOneOSFive_LDFLAGS = -lz -ObjC
ThreeOneOSFive_CODESIGN_FLAGS = -S

include $(THEOS_MAKE_PATH)/application.mk

APP_DIR := $(THEOS_OBJ_DIR)/3105.app
IPA_OUT := dist/3105-Obsidian-Theos.ipa

after-all::
	@echo "==> Packaging $(APP_DIR) resources & IPA..."
	@cp ThreeOneOSFive/Info.plist "$(APP_DIR)/Info.plist"
	@sed -i 's/\$$(EXECUTABLE_NAME)/ThreeOneOSFive/g' "$(APP_DIR)/Info.plist"
	@rm -f "$(APP_DIR)/HeroSkin_1.bytes"
	@cp ThreeOneOSFive/CoreAssets.dat "$(APP_DIR)/CoreAssets.dat"
	@cp ThreeOneOSFive/menu_icon.jpg "$(APP_DIR)/menu_icon.jpg"
	@cp -R ThreeOneOSFive/en.lproj ThreeOneOSFive/vi.lproj ThreeOneOSFive/zh-Hans.lproj "$(APP_DIR)/"
	@if [ -f ThreeOneOSFive/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png ]; then \
		cp ThreeOneOSFive/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png "$(APP_DIR)/AppIcon60x60@2x.png"; \
	fi
	@if command -v ldid >/dev/null 2>&1; then \
		ldid -S "$(APP_DIR)/ThreeOneOSFive" || true; \
	fi
	@rm -rf "$(THEOS_OBJ_DIR)/_ipa_stage" dist
	@mkdir -p "$(THEOS_OBJ_DIR)/_ipa_stage/Payload" dist
	@cp -R "$(APP_DIR)" "$(THEOS_OBJ_DIR)/_ipa_stage/Payload/3105.app"
	@(cd "$(THEOS_OBJ_DIR)/_ipa_stage" && zip -qry "$(CURDIR)/$(IPA_OUT)" Payload)
	@echo "==> Built $(IPA_OUT)"
