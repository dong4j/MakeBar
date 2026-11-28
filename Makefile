# 本地开发入口。应用产物放在 .build/ 下。
.PHONY: build run project

build: project ## 构建 MakeBar.app
	xcodebuild -project MakeBar.xcodeproj -scheme MakeBar -configuration Debug -destination 'platform=macOS,arch=$(shell uname -m)' -derivedDataPath .build/xcode build

run: build ## 构建并启动菜单栏应用
	open .build/xcode/Build/Products/Debug/MakeBar.app

project: ## 生成 Xcode 工程
	xcodegen generate
