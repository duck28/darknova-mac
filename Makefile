# OpenKraken for macOS — run on a Mac with Xcode 15+ or Xcode Command Line Tools.

.PHONY: project open build app app-debug install test clean

project:            ## Generate OpenKraken.xcodeproj from project.yml
	xcodegen generate

open: project       ## Generate and open in Xcode
	open OpenKraken.xcodeproj

build: project      ## Debug build of OpenKraken.app (unsigned)
	xcodebuild -project OpenKraken.xcodeproj -scheme OpenKraken -configuration Debug \
		-derivedDataPath build CODE_SIGN_ALLOWED=NO build

app:                ## Release OpenKraken.app via swiftc (no Xcode needed) -> build/app
	chmod +x scripts/build-app.sh && scripts/build-app.sh

app-debug:          ## Debug OpenKraken.app via swiftc
	chmod +x scripts/build-app.sh && scripts/build-app.sh --debug

install: app        ## Copy build/app/OpenKraken.app to /Applications
	ditto build/app/OpenKraken.app /Applications/OpenKraken.app

test:               ## Run unit & Git integration tests in OpenKrakenKit
	cd OpenKrakenKit && swift test

clean:
	rm -rf build OpenKrakenKit/.build OpenKraken.xcodeproj
