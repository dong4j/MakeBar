# 本地开发入口。应用产物放在 .build/ 下。
.PHONY: build run test project

build: project ## 构建 MakeBar.app
	xcodebuild -project MakeBar.xcodeproj -scheme MakeBar -configuration Debug -destination 'platform=macOS,arch=$(shell uname -m)' -derivedDataPath .build/xcode build

run: build ## 构建并启动菜单栏应用
	open .build/xcode/Build/Products/Debug/MakeBar.app

test: project ## 运行 Core 逻辑测试
	xcodebuild test -project MakeBar.xcodeproj -scheme MakeBar -destination 'platform=macOS,arch=$(shell uname -m)' -derivedDataPath .build/xcode

project: ## 生成 Xcode 工程
	xcodegen generate
