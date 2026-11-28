#Requires AutoHotkey v2.0
#SingleInstance Force
Persistent
SetWorkingDir A_ScriptDir
FileEncoding "UTF-8"
DetectHiddenWindows true
; 不要全局 #UseHook，避免在未拦截时也一直装着键盘钩。

#Include lib\Json.ahk
#Include lib\HotkeyFormat.ahk
#Include lib\Defaults.ahk
#Include lib\Config.ahk
#Include lib\Ime.ahk
#Include lib\Profiles.ahk
#Include lib\SoftwareInventory.ahk
#Include lib\FocusWatcher.ahk
#Include lib\HotkeyDetect.ahk
#Include lib\HotkeyBlock.ahk
#Include lib\Startup.ahk
#Include lib\App.ahk
#Include lib\TrayUi.ahk
#Include lib\SettingsGui.ahk

; Ahk2Exe 需要字面量源路径才能把资源打进 exe。
EmbedResources(destDir) {
    DirCreate(destDir "\assets")
    DirCreate(destDir "\config")
    FileInstall "assets\icon.ico", destDir "\assets\icon.ico", 1
    FileInstall "assets\tray-on.ico", destDir "\assets\tray-on.ico", 1
    FileInstall "assets\tray-off.ico", destDir "\assets\tray-off.ico", 1
    FileInstall "assets\tray-en.ico", destDir "\assets\tray-en.ico", 1
    FileInstall "assets\tray-zh.ico", destDir "\assets\tray-zh.ico", 1
    FileInstall "assets\tray-override.ico", destDir "\assets\tray-override.ico", 1
    FileInstall "config\default-config.json", destDir "\config\default-config.json", 1
    FileInstall "config\known-hotkeys.json", destDir "\config\known-hotkeys.json", 1
}

App.Start()
