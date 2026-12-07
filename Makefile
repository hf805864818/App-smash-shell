BASEDIR = $(shell pwd)

# 依赖尚未解析时（干净克隆、首次本地编译）不能传 -disableAutomaticPackageResolution，
# 否则 xcodebuild 直接因“无法解析依赖”失败；只有 build/SourcePackages 里已有解析结果时才禁用自动解析。
# CI 环境由流水线先解析依赖，$(CI) 非空，此分支不生效，行为与原来一致。
SPM_STATE = $(BASEDIR)/build/SourcePackages/workspace-state.json

ifeq ($(CI),)
  ifneq ($(wildcard $(SPM_STATE)),)
    RESOLVE_FLAGS = -disableAutomaticPackageResolution
  endif
endif

all: ipa

ipa:
	@python3 tools/check_package_refs.py
	@/bin/zsh -o pipefail -c 'xcodebuild -project APP.xcodeproj -scheme APP -configuration Release -sdk iphoneos -derivedDataPath build $(RESOLVE_FLAGS) CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS="\$$(inherited) -disable-sandbox" 2>&1 | tee /tmp/app_build.log'
	mkdir -p build/Payload
	rsync -a --delete build/Build/Products/Release-iphoneos/APP.app/ build/Payload/APP.app/
	cd build && rm -f APP.ipa.tmp && zip -qry APP.ipa.tmp Payload && mv APP.ipa.tmp APP.ipa
	mv build/APP.ipa ./

l10n:
	@python3 tools/l10n_audit.py
	@python3 tools/gen_widget_strings.py --check

l10n-widget:
	@python3 tools/gen_widget_strings.py

order:
	@python3 tools/gen_order_file.py --binary build/Build/Products/Release-iphoneos/APP.app/APP --out APP/launch.order

order-verify:
	@nm -n build/Build/Products/Release-iphoneos/APP.app/APP | grep -E "3APP3AppV|12ThemeManager|12SettingsView" | head -12

orderfile-collect:
	@tools/orderfile/collect.sh build

orderfile-gen:
	@tools/orderfile/collect.sh gen

clean:
	xcodebuild -project APP.xcodeproj -scheme APP -configuration Release -sdk iphoneos -derivedDataPath build $(RESOLVE_FLAGS) CODE_SIGNING_ALLOWED=NO clean
	rm -f APP.ipa

.PHONY: all ipa l10n l10n-widget order order-verify orderfile-collect orderfile-gen clean

