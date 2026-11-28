#Requires AutoHotkey v2.0

class Startup {
    static ShortcutPath() {
        return A_Startup "\" Defaults.AppNameEn ".lnk"
    }

    static IsEnabled() {
        return FileExist(Startup.ShortcutPath()) != ""
    }

    static Apply(enable) {
        path := Startup.ShortcutPath()
        if enable {
            target := A_IsCompiled ? A_ScriptFullPath : A_AhkPath
            args := A_IsCompiled ? "" : '"' A_ScriptFullPath '"'
            work := A_ScriptDir
            icon := AppPaths.Resource("assets\icon.ico")
            FileCreateShortcut(target, path, work, args, Defaults.AppName " — 按前台应用管理全局快捷键", icon)
        } else if FileExist(path) {
            FileDelete(path)
        }
        Config.Data["startWithWindows"] := enable ? true : false
        Config.Save()
    }

    static SyncFromConfig() {
        want := Config.Data.Get("startWithWindows", false)
        if want != Startup.IsEnabled()
            Startup.Apply(want)
    }
}
