#Requires AutoHotkey v2.0

class TrayUi {
    static Ready := false

    static Build() {
        A_TrayMenu.Delete()
        A_TrayMenu.Add("打开设置", (*) => SettingsGui.Show())
        A_TrayMenu.Add()
        A_TrayMenu.Add("开启规则", (*) => App.SetRulesEnabled(true))
        A_TrayMenu.Add("关闭规则", (*) => App.SetRulesEnabled(false))
        A_TrayMenu.Add("切换规则（总开关）", (*) => App.ToggleRules())
        A_TrayMenu.Add()
        A_TrayMenu.Add("添加当前前台应用…", (*) => TrayUi.AddApp())
        A_TrayMenu.Add("已安装软件", (*) => SettingsGui.Show("software"))
        A_TrayMenu.Add("软件白名单", (*) => SettingsGui.Show("allowlist"))
        A_TrayMenu.Add("扫描全局热键", (*) => SettingsGui.Show("hotkeys", true))
        A_TrayMenu.Add()
        A_TrayMenu.Add("开机启动", (*) => TrayUi.ToggleStartup())
        A_TrayMenu.Add()
        A_TrayMenu.Add("退出", (*) => App.ExitApp())
        A_TrayMenu.Default := "打开设置"
        A_TrayMenu.ClickCount := 1
        OnMessage(0x404, ObjBindMethod(TrayUi, "_OnTray"))
        TrayUi.Ready := true
        TrayUi.Refresh()
    }

    static _OnTray(wParam, lParam, *) {
        if lParam = 0x202  ; WM_LBUTTONUP
            SettingsGui.Show()
    }

    static Refresh() {
        if !TrayUi.Ready
            return
        kind := App.TrayKind()
        icon := Map(
            "on", "tray-on.ico",
            "off", "tray-off.ico",
            "en", "tray-en.ico",
            "zh", "tray-zh.ico",
            "ovr", "tray-override.ico"
        ).Get(kind, "tray-on.ico")
        path := AppPaths.Resource("assets\" icon)
        if FileExist(path)
            TraySetIcon(path)
        A_IconTip := Defaults.AppName "`n" App.StatusLine()
        try {
            if Startup.IsEnabled()
                A_TrayMenu.Check("开机启动")
            else
                A_TrayMenu.Uncheck("开机启动")
        }
        try {
            if App.RulesAreOn() {
                A_TrayMenu.Check("开启规则")
                A_TrayMenu.Uncheck("关闭规则")
            } else {
                A_TrayMenu.Uncheck("开启规则")
                A_TrayMenu.Check("关闭规则")
            }
        }
    }

    static AddApp() {
        rule := App.AddForegroundRule()
        if rule is Map {
            MsgBox "已添加规则： " rule["name"] "`n进程：" rule["exe"] "`n`n可在设置里改拦截方式、放行名单和输入法选项。", Defaults.AppName, "Iconi"
            SettingsGui.Show("rules")
        }
    }

    static ToggleStartup(*) {
        Startup.Apply(!Startup.IsEnabled())
        TrayUi.Refresh()
        if IsSet(SettingsGui) && SettingsGui.Visible
            SettingsGui.RefreshStatus()
    }
}
