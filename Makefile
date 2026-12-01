# Darknova for macOS — run on a Mac with Xcode 15+ or Xcode Command Line Tools.

.PHONY: project open build app app-debug install test clean

project:            ## Generate Darknova.xcodeproj from project.yml
	xcodegen generate

open: project       ## Generate and open in Xcode
	open Darknova.xcodeproj

build: project      ## Debug build of Darknova.app (unsigned)
	xcodebuild -project Darknova.xcodeproj -scheme Darknova -configuration Debug \
		-derivedDataPath build CODE_SIGN_ALLOWED=NO build

app:                ## Release Darknova.app via swiftc (no Xcode needed) -> build/app
	chmod +x scripts/build-app.sh && scripts/build-app.sh

app-debug:          ## Debug Darknova.app via swiftc
	chmod +x scripts/build-app.sh && scripts/build-app.sh --debug

install: app        ## Copy build/app/Darknova.app to /Applications
	ditto build/app/Darknova.app /Applications/Darknova.app

test:               ## Run unit & Git integration tests in DarknovaKit
	cd DarknovaKit && swift test

clean:
	rm -rf build DarknovaKit/.build Darknova.xcodeproj
