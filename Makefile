# Tako for macOS — run on a Mac with Xcode 15+ or Xcode Command Line Tools.

.PHONY: project open build app app-debug install test clean

project:            ## Generate Tako.xcodeproj from project.yml
	xcodegen generate

open: project       ## Generate and open in Xcode
	open Tako.xcodeproj

build: project      ## Debug build of Tako.app (unsigned)
	xcodebuild -project Tako.xcodeproj -scheme Tako -configuration Debug \
		-derivedDataPath build CODE_SIGN_ALLOWED=NO build

app:                ## Release Tako.app via swiftc (no Xcode needed) -> build/app
	chmod +x scripts/build-app.sh && scripts/build-app.sh

app-debug:          ## Debug Tako.app via swiftc
	chmod +x scripts/build-app.sh && scripts/build-app.sh --debug

install: app        ## Copy build/app/Tako.app to /Applications
	ditto build/app/Tako.app /Applications/Tako.app

test:               ## Run unit & Git integration tests in TakoKit
	cd TakoKit && swift test

clean:
	rm -rf build TakoKit/.build Tako.xcodeproj
