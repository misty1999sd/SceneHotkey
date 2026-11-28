#Requires AutoHotkey v2.0

class SettingsGui {
    static G := 0
    static Visible := false
    static Tabs := 0
    static LblStatus := 0
    static LblFg := 0
    static LvRules := 0
    static LvKeys := 0
    static LblScan := 0
    static ChkStartup := 0
    static ChkRules := 0
    static EditMaster := 0
    static EditOverride := 0
    static DdlOverrideMode := 0
    static DdlBrand := 0
    static DdlStrategy := 0
    static ChkShiftGuard := 0
    static EditAllow := 0
    static DdlDefaultPolicy := 0
    static ChkDefaultHook := 0
    static EditSoftFilter := 0
    static ChkSoftRunning := 0
    static ChkSoftHideNoise := 0
    static LvSoftware := 0
    static LblSoftStatus := 0
    static LvSwAllow := 0
    static SoftRows := []
    static TabIndex := Map(
        "status", 1,
        "software", 2,
        "rules", 3,
        "allowlist", 4,
        "hotkeys", 5,
        "ime", 6,
        "about", 7
    )
    static _building := false

    static Show(tab := "", startScan := false) {
        if !SettingsGui.G
            SettingsGui.Build()
        SettingsGui.RefreshAll()
        SettingsGui.G.Show()
        SettingsGui.Visible := true
        if tab != "" && SettingsGui.TabIndex.Has(tab)
            SettingsGui.Tabs.Choose(SettingsGui.TabIndex[tab])
        if startScan
            SettingsGui.StartScan("standard")
        SettingsGui.EnsureSoftwareScan()
    }

    static Build() {
        g := Gui("+Resize +MinSize920x700", Defaults.AppName " 设置")
        g.SetFont("s9", "Microsoft YaHei UI")
        g.OnEvent("Close", SettingsGui.OnClose)
        g.OnEvent("Escape", SettingsGui.OnClose)
        SettingsGui.G := g

        SettingsGui.LblStatus := g.AddText("xm w880 h20", "")
        SettingsGui.LblFg := g.AddText("xm w880 h20 c666666", "")

        tabs := g.AddTab3("xm w900 h560", ["状态", "已安装软件", "规则", "软件白名单", "全局热键", "输入法", "关于"])
        SettingsGui.Tabs := tabs

        ; ---- 状态 ----
        tabs.UseTab(1)
        g.AddGroupBox("xm+10 ym+40 w870 h200", "总开关")
        SettingsGui.ChkRules := g.AddCheckbox("xp+16 yp+24 w830", "启用规则（总开关打开后，默认在任意软件里屏蔽其他应用的全局快捷键）")
        SettingsGui.ChkRules.OnEvent("Click", SettingsGui.OnToggleRules)
        g.AddText("xp y+12 w180", "总开关热键：")
        SettingsGui.EditMaster := g.AddEdit("x+8 yp-4 w220 ReadOnly", "")
        g.AddButton("x+8 yp-2 w90", "录制…").OnEvent("Click", (*) => SettingsGui.RecordInto("master"))
        g.AddText("xm+26 y+8 w840 c666666", "打开后：不论你正在用哪个软件，都会拦截其它程序的全局热键。系统按键放行名单（Alt+Tab、Win+L、截图等）和「软件白名单」里登记的热键始终可用。要让某个软件完全不被拦截，或要自动切输入法，请到「已安装软件」或「规则」里加例外。再按一次总开关可全部解除。默认 Ctrl+Alt+F12。")
        SettingsGui.ChkStartup := g.AddCheckbox("xm+26 y+12 w300", "开机启动")
        SettingsGui.ChkStartup.OnEvent("Click", SettingsGui.OnToggleStartup)

        g.AddGroupBox("xm+10 y+24 w870 h110", "当前前台")
        g.AddText("xp+16 yp+24 w840 vFgDetail", "尚未检测到窗口。")
        SettingsGui._fgDetail := g["FgDetail"]
        g.AddButton("xm+26 y+10 w160", "把当前应用加为规则…").OnEvent("Click", SettingsGui.OnAddApp)
        g.AddButton("x+8 w180", "加入软件白名单…").OnEvent("Click", SettingsGui.OnAllowForeground)

        g.AddText("xm+14 y+20 w870 c666666", "按键放行名单在「全局热键」页编辑。某个软件自己的全局热键请放到「软件白名单」，不必一个个捕获。")

        ; ---- 已安装软件 ----
        tabs.UseTab(2)
        SettingsGui.LblSoftStatus := g.AddText("xm+10 ym+40 w870 h32", "打开此页时会自动扫描本机已安装的软件。也可随时点「刷新」。")
        g.AddText("xm+10 y+6 w50", "搜索：")
        SettingsGui.EditSoftFilter := g.AddEdit("x+6 yp-4 w280")
        SettingsGui.EditSoftFilter.OnEvent("Change", SettingsGui.OnSoftFilterChange)
        SettingsGui.ChkSoftRunning := g.AddCheckbox("x+12 yp+4 w150 Checked", "包含正在运行")
        SettingsGui.ChkSoftRunning.OnEvent("Click", (*) => SettingsGui.RefreshSoftwareList())
        SettingsGui.ChkSoftHideNoise := g.AddCheckbox("x+8 yp w220 Checked", "隐藏系统更新和运行库")
        SettingsGui.ChkSoftHideNoise.OnEvent("Click", (*) => SettingsGui.RefreshSoftwareList())
        g.AddButton("x+8 yp-4 w70", "刷新").OnEvent("Click", (*) => SettingsGui.EnsureSoftwareScan(true))
        SettingsGui.LvSoftware := g.AddListView("xm+10 y+8 w870 h340 Grid -Multi", ["名称", "进程", "来源", "规则", "软件白名单"])
        SettingsGui.LvSoftware.OnEvent("DoubleClick", SettingsGui.OnSoftEditRule)
        g.AddButton("xm+10 y+8 w140", "编辑 / 添加规则").OnEvent("Click", SettingsGui.OnSoftEditRule)
        g.AddButton("x+8 w140", "加入软件白名单").OnEvent("Click", SettingsGui.OnSoftAddAllow)
        g.AddButton("x+8 w160", "添加前台应用…").OnEvent("Click", SettingsGui.OnAddApp)
        g.AddText("xm+10 y+8 w870 c666666", "从列表里选软件即可改拦截规则，不必挨个捕获窗口。游戏请设为「不拦截、不装钩」。")

        ; ---- 规则 ----
        tabs.UseTab(3)
        g.AddText("xm+10 ym+40 w730", "总开关打开后，默认在任意软件里屏蔽其他应用的全局快捷键。不必为每个软件建规则；只有要例外（例如游戏不拦截）或要自动切输入法时，才需要在下面添加。")
        g.AddText("xm+10 y+10 w130", "默认热键策略：")
        SettingsGui.DdlDefaultPolicy := g.AddDropDownList("x+8 yp-4 w400", [
            "拦截已探测/已知热键，放行除外",
            "只拦截默认黑名单",
            "不拦截热键"
        ])
        SettingsGui.DdlDefaultPolicy.OnEvent("Change", SettingsGui.OnSaveDefaultPolicy)
        SettingsGui.ChkDefaultHook := g.AddCheckbox("xm+10 y+8 w730", "默认允许使用键盘钩（与 Adobe 预置相同。关闭后，没有单独规则的应用将不会拦截热键）")
        SettingsGui.ChkDefaultHook.OnEvent("Click", SettingsGui.OnSaveDefaultPolicy)
        SettingsGui.LvRules := g.AddListView("xm+10 y+8 w870 h250 Grid -Multi", ["启用", "名称", "进程", "标题 / 窗口类", "类型", "热键", "输入法"])
        SettingsGui.LvRules.OnEvent("DoubleClick", (*) => SettingsGui.EditRule())
        g.AddButton("xm+10 y+8 w90", "添加").OnEvent("Click", (*) => SettingsGui.EditRule(true))
        g.AddButton("x+8 w140", "添加前台应用…").OnEvent("Click", SettingsGui.OnAddApp)
        g.AddButton("x+8 w90", "编辑").OnEvent("Click", (*) => SettingsGui.EditRule())
        g.AddButton("x+8 w90", "删除").OnEvent("Click", SettingsGui.OnDeleteRule)
        g.AddButton("x+8 w110", "启用 / 禁用").OnEvent("Click", SettingsGui.OnToggleRule)
        g.AddButton("x+8 w140", "恢复默认 Adobe 规则").OnEvent("Click", SettingsGui.OnRestoreAdobe)

        ; ---- 软件白名单 ----
        tabs.UseTab(4)
        g.AddText("xm+10 ym+40 w870 h36", "软件白名单里的应用，其已登记的全局热键在总开关打开时也始终放行。例如把微信加进来并写上 Ctrl+Alt+W，在 Photoshop 里仍能呼出微信。系统不知道某组热键属于谁，所以需要你指定（或让对照表自动填）。")
        SettingsGui.LvSwAllow := g.AddListView("xm+10 y+6 w870 h330 Grid -Multi", ["名称", "进程", "放行的全局热键"])
        SettingsGui.LvSwAllow.OnEvent("DoubleClick", SettingsGui.OnEditSwAllow)
        g.AddButton("xm+10 y+8 w160", "从已安装软件添加").OnEvent("Click", (*) => SettingsGui.Show("software"))
        g.AddButton("x+8 w100", "手动添加…").OnEvent("Click", SettingsGui.OnManualSwAllow)
        g.AddButton("x+8 w110", "编辑热键…").OnEvent("Click", SettingsGui.OnEditSwAllow)
        g.AddButton("x+8 w80", "移除").OnEvent("Click", SettingsGui.OnRemoveSwAllow)

        ; ---- 全局热键 ----
        tabs.UseTab(5)
        SettingsGui.LblScan := g.AddText("xm+10 ym+40 w870 h32", "尚未扫描。点「标准扫描」探测本机已注册的 RegisterHotKey，并列出系统与输入法热键。")
        SettingsGui.LvKeys := g.AddListView("xm+10 y+6 w870 h230 Grid", ["组合键", "来源", "状态", "默认拦截", "说明"])
        SettingsGui.LvKeys.OnEvent("DoubleClick", SettingsGui.OnKeyToggleBlock)
        g.AddButton("xm+10 y+8 w100", "标准扫描").OnEvent("Click", (*) => SettingsGui.StartScan("standard"))
        g.AddButton("x+8 w100", "完整扫描").OnEvent("Click", (*) => SettingsGui.StartScan("full"))
        g.AddButton("x+8 w100", "添加热键…").OnEvent("Click", SettingsGui.OnAddUserKey)
        g.AddButton("x+8 w110", "加入放行名单").OnEvent("Click", (*) => SettingsGui.KeyToList("allow"))
        g.AddButton("x+8 w110", "加入拦截名单").OnEvent("Click", (*) => SettingsGui.KeyToList("block"))
        g.AddButton("x+8 w90", "标为拦截").OnEvent("Click", SettingsGui.OnKeyToggleBlock)
        g.AddButton("x+8 w160", "加入到软件白名单…").OnEvent("Click", SettingsGui.OnKeyToSoftwareAllow)

        g.AddText("xm+10 y+12 w870", "系统按键放行名单（所有规则共用，例如 Alt+Tab、Win+L、截图）。每行一个，支持 Ctrl+Alt+F12 或 ^!F12。")
        SettingsGui.EditAllow := g.AddEdit("xm+10 y+4 w870 r3", "")
        g.AddButton("xm+10 y+6 w120", "保存放行名单").OnEvent("Click", SettingsGui.OnSaveAllow)

        ; ---- 输入法 ----
        tabs.UseTab(6)
        g.AddText("xm+16 ym+50 w850", "输入法切换是可选规则，不是本程序的全部功能。只有规则开启、且该应用勾选了「切换输入法」时才会自动切到英文。")
        g.AddText("xm+16 y+16 w160", "中文输入法品牌：")
        SettingsGui.DdlBrand := g.AddDropDownList("x+8 yp-4 w220", SettingsGui._BrandChoices())
        g.AddText("xm+16 y+12 w160", "切换策略：")
        SettingsGui.DdlStrategy := g.AddDropDownList("x+8 yp-4 w420", [
            "layout: 切到英文键盘（推荐，Shift 不再切换中英文）",
            "mode: 只把中文输入法打到英文模式"
        ])
        g.AddText("xm+16 y+16 w160", "临时中文热键：")
        SettingsGui.EditOverride := g.AddEdit("x+8 yp-4 w200 ReadOnly", "")
        g.AddButton("x+8 yp-2 w90", "录制…").OnEvent("Click", (*) => SettingsGui.RecordInto("override"))
        SettingsGui.DdlOverrideMode := g.AddDropDownList("x+8 yp w140", ["hold 按住有效", "toggle 按一下切换"])
        SettingsGui.ChkShiftGuard := g.AddCheckbox("xm+16 y+16 w700", "Shift 轻点防护：规则生效时若误触 Shift 把输入法切到中文，立即拉回英文。不会禁用 Photoshop 里作为修饰键的 Shift。游戏规则默认不启用。")
        g.AddButton("xm+16 y+16 w140", "保存输入法设置").OnEvent("Click", SettingsGui.OnSaveIme)
        g.AddText("xm+16 y+16 w850 c666666", "建议在 Windows 语言设置中保留「英语（美国）- 美国键盘」，布局切换会更稳。微软拼音可在按键设置里关掉「Shift 切换中英文」，与本程序互补。搜狗 / 微信等若开启「按程序记忆」，可能和自动切换打架，可先关掉再试。")

        ; ---- 关于 ----
        tabs.UseTab(7)
        about := Defaults.AppName "  " Defaults.Version "`n`n"
            . "思路：探测本机已安装软件和全局热键 → 总开关打开后，默认在任意软件里拦截其它应用的全局快捷键 → 用软件白名单放行某个软件的热键，用规则做例外（或给个别应用切换输入法）→ 再用总开关随时解除。`n`n"
            . "已安装软件来自：注册表卸载信息（HKLM / HKCU，含 32 位）、开始菜单快捷方式，以及可选的正在运行进程。扫描失败时列表可能为空，仍可手动添加或捕获前台窗口。`n`n"
            . "能探测到的热键：已通过 RegisterHotKey 注册的组合（不知道是哪个程序）；ImmGetHotKey 登记的 IME 热键；极少见的窗口激活热键；以及一份系统 / 常见软件对照表。`n`n"
            . "探测不到：PowerToys、AutoHotkey、许多启动器用低级键盘钩实现的快捷键；也无法用官方接口查出 RegisterHotKey 的持有进程。读取内核热键表需要驱动，本程序不做。因此软件白名单必须登记该软件的热键组合。`n`n"
            . "拦截方式：对需要屏蔽的组合安装键盘钩，不会吞掉整张键盘。没有单独规则时也使用默认拦截。游戏请先加「不拦截、不装钩」的例外规则，或关掉总开关，以免触发反作弊。Ctrl+Alt+Del、Win+L 等系统保留组合无法拦截。`n`n"
            . "配置文件：`n" Defaults.ConfigPath() "`n升级后会自动补上默认拦截策略和空的软件白名单。若行为不符合预期，也可以删除这个目录再启动，会按出厂默认重建。"
        g.AddEdit("xm+10 ym+40 w870 h360 ReadOnly Multi -VScroll", about)
        g.AddButton("xm+10 y+8 w140", "打开配置目录").OnEvent("Click", (*) => Run('explorer.exe "' Defaults.ConfigDir() '"'))

        tabs.UseTab(0)
        g.AddButton("xm y+8 w100 Default", "关闭").OnEvent("Click", SettingsGui.OnClose)
    }

    static _BrandChoices() {
        arr := []
        for b in Defaults.ImeBrandLabels()
            arr.Push(b["id"] ": " b["label"])
        return arr
    }

    static OnClose(*) {
        if SettingsGui.G
            SettingsGui.G.Hide()
        SettingsGui.Visible := false
    }

    static RefreshAll() {
        SettingsGui._building := true
        SettingsGui.RefreshStatus()
        SettingsGui.RefreshDefaultPolicy()
        SettingsGui.RefreshRules()
        SettingsGui.RefreshSoftwareList()
        SettingsGui.RefreshSwAllow()
        SettingsGui.RefreshKeys()
        SettingsGui.RefreshIme()
        SettingsGui.RefreshAllow()
        SettingsGui._building := false
    }

    static RefreshStatus() {
        if !SettingsGui.G
            return
        prevBuilding := SettingsGui._building
        SettingsGui._building := true
        SettingsGui.LblStatus.Text := App.StatusLine()
        info := App.CurrentInfo
        SettingsGui.LblFg.Text := "前台窗口：" info.Get("title", "") "  [" info.Get("class", "") "]"
        try SettingsGui._fgDetail.Text := "进程 " info.Get("exe", "") "　标题：" info.Get("title", "")
        SettingsGui.ChkRules.Value := App.RulesAreOn()
        SettingsGui.ChkStartup.Value := Startup.IsEnabled()
        try SettingsGui.EditMaster.Value := HotkeyFormat.Display(Config.Data["masterToggleHotkey"])
        SettingsGui._building := prevBuilding
    }

    static RefreshDefaultPolicy() {
        if !SettingsGui.DdlDefaultPolicy
            return
        policy := Config.Data.Get("defaultHotkeyPolicy", Defaults.DefaultHotkeyPolicy)
        SettingsGui.DdlDefaultPolicy.Value := policy = "block-list-only" ? 2 : (policy = "do-nothing" ? 3 : 1)
        if SettingsGui.ChkDefaultHook
            SettingsGui.ChkDefaultHook.Value := !!Config.Data.Get("defaultUseHook", true)
    }

    static OnSaveDefaultPolicy(*) {
        if SettingsGui._building
            return
        pols := ["block-known-except-allow", "block-list-only", "do-nothing"]
        idx := SettingsGui.DdlDefaultPolicy.Value
        if idx >= 1 && idx <= pols.Length
            Config.Data["defaultHotkeyPolicy"] := pols[idx]
        Config.Data["defaultUseHook"] := !!SettingsGui.ChkDefaultHook.Value
        Config.Save()
        App.ReloadFromSettings()
        SettingsGui.RefreshStatus()
    }

    static RefreshAllow() {
        if !SettingsGui.EditAllow
            return
        lines := ""
        for item in Config.Data.Get("defaultAllowlist", [])
            lines .= (lines = "" ? "" : "`r`n") HotkeyFormat.Display(item)
        SettingsGui.EditAllow.Value := lines
    }

    static RefreshRules() {
        if !SettingsGui.LvRules
            return
        lv := SettingsGui.LvRules
        lv.Delete()
        policies := Defaults.PolicyLabels()
        for rule in Config.Data["rules"] {
            if !(rule is Map)
                continue
            extra := ""
            if Trim(rule.Get("title", ""))
                extra := "标题: " rule["title"]
            if Trim(rule.Get("class", ""))
                extra .= (extra ? " / " : "") "类: " rule["class"]
            policy := rule.Get("hotkeyPolicy", "do-nothing")
            short := policy = "block-known-except-allow" ? "拦已知，放行除外"
                : (policy = "block-list-only" ? "只拦黑名单" : "不拦截")
            lv.Add("",
                rule.Get("enabled", true) ? "是" : "否",
                rule.Get("name", ""),
                rule.Get("exe", ""),
                extra,
                rule.Get("category", "custom"),
                short,
                rule.Get("imeSwitch", false) ? "是" : "否"
            )
        }
        loop 7
            lv.ModifyCol(A_Index, "AutoHdr")
        lv.ModifyCol(1, 48)
        lv.ModifyCol(7, 56)
    }

    static RefreshKeys() {
        if !SettingsGui.LvKeys
            return
        lv := SettingsGui.LvKeys
        lv.Delete()
        items := Config.Detected
        last := Config.Get("scan.lastScanAt", "")
        countReg := 0
        for item in items {
            if item is Map && (item.Get("source", "") = "probe" || item.Get("status", "") = "registered")
                countReg += 1
        }
        SettingsGui.LblScan.Text := (last != "" ? "上次扫描：" last "。 " : "尚未扫描。")
            . "当前列表 " items.Length " 项，其中探测到已注册 " countReg " 组。来源为「目录」的只是对照，不代表本机一定注册了。"
        srcName := Map(
            "probe", "探测",
            "ime", "输入法",
            "window", "窗口",
            "catalog-system", "系统目录",
            "catalog-software", "常见软件",
            "user", "用户添加",
            "catalog", "目录"
        )
        for item in items {
            if !(item is Map)
                continue
            src := item.Get("source", "")
            lv.Add("",
                item.Get("display", item.Get("combo", "")),
                srcName.Get(src, src),
                item.Get("status", ""),
                item.Get("blockByDefault", false) ? "是" : "否",
                item.Get("hint", "")
            )
        }
        lv.ModifyCol(1, 150)
        lv.ModifyCol(2, 90)
        lv.ModifyCol(3, 80)
        lv.ModifyCol(4, 70)
        lv.ModifyCol(5, 320)
    }

    static RefreshIme() {
        if !SettingsGui.DdlBrand
            return
        brand := Config.Get("ime.brand", "microsoft-pinyin")
        idx := 1
        for i, b in Defaults.ImeBrandLabels() {
            if b["id"] = brand
                idx := i
        }
        SettingsGui.DdlBrand.Value := idx
        SettingsGui.DdlStrategy.Value := (Config.Get("ime.strategy", "layout") = "mode") ? 2 : 1
        try SettingsGui.EditOverride.Value := HotkeyFormat.Display(Config.Data["imeOverride"]["hotkey"])
        SettingsGui.DdlOverrideMode.Value := (Config.Get("imeOverride.mode", "hold") = "toggle") ? 2 : 1
        SettingsGui.ChkShiftGuard.Value := Config.Get("ime.shiftTapGuard", true)
    }

    static OnToggleRules(*) {
        if SettingsGui._building
            return
        App.SetRulesEnabled(SettingsGui.ChkRules.Value)
        SettingsGui.RefreshStatus()
    }

    static OnToggleStartup(*) {
        if SettingsGui._building
            return
        Startup.Apply(!!SettingsGui.ChkStartup.Value)
        TrayUi.Refresh()
    }

    static OnSaveAllow(*) {
        lines := SettingsGui.EditAllow.Value
        list := []
        for line in StrSplit(lines, "`n", "`r") {
            line := Trim(line)
            if line = ""
                continue
            try list.Push(HotkeyFormat.Normalize(line))
            catch as err {
                MsgBox "无法识别：" line "`n" err.Message, Defaults.AppName, "Icon!"
                return
            }
        }
        Config.Data["defaultAllowlist"] := list
        Config.Save()
        App.ReloadFromSettings()
        SettingsGui.RefreshAllow()
        TrayTip "已保存放行名单", "共 " list.Length " 项。", 1
    }

    static OnSaveIme(*) {
        brands := Defaults.ImeBrandLabels()
        bi := SettingsGui.DdlBrand.Value
        if bi >= 1 && bi <= brands.Length
            Config.Data["ime"]["brand"] := brands[bi]["id"]
        Config.Data["ime"]["strategy"] := (SettingsGui.DdlStrategy.Value = 2) ? "mode" : "layout"
        Config.Data["ime"]["shiftTapGuard"] := !!SettingsGui.ChkShiftGuard.Value
        Config.Data["imeOverride"]["mode"] := (SettingsGui.DdlOverrideMode.Value = 2) ? "toggle" : "hold"
        Config.Save()
        App.ReloadFromSettings()
        TrayTip "已保存输入法设置", "", 1
    }

    static OnAddApp(*) {
        SettingsGui.G.Hide()
        rule := App.AddForegroundRule()
        SettingsGui.Show("rules")
        if rule is Map
            SettingsGui.EditRule(false, rule)
    }

    static _SelectedRule() {
        row := SettingsGui.LvRules.GetNext()
        if !row
            return ""
        name := SettingsGui.LvRules.GetText(row, 2)
        exe := SettingsGui.LvRules.GetText(row, 3)
        for rule in Config.Data["rules"] {
            if rule is Map && rule.Get("name", "") = name && rule.Get("exe", "") = exe
                return rule
        }
        return ""
    }

    static OnDeleteRule(*) {
        rule := SettingsGui._SelectedRule()
        if !(rule is Map)
            return
        if MsgBox("删除规则「" rule.Get("name", "") "」？", Defaults.AppName, "YesNo Icon?") != "Yes"
            return
        out := []
        for r in Config.Data["rules"] {
            if r != rule
                out.Push(r)
        }
        Config.Data["rules"] := out
        Config.Save()
        App.ReloadFromSettings()
        SettingsGui.RefreshRules()
    }

    static OnToggleRule(*) {
        rule := SettingsGui._SelectedRule()
        if !(rule is Map)
            return
        rule["enabled"] := !rule.Get("enabled", true)
        Config.Save()
        App.ReloadFromSettings()
        SettingsGui.RefreshRules()
    }

    static OnRestoreAdobe(*) {
        if MsgBox("将用默认 Adobe 规则替换当前所有 Adobe 分类规则，其它规则保留。继续？", Defaults.AppName, "YesNo Icon?") != "Yes"
            return
        factory := Defaults.LoadFactory()
        kept := []
        for r in Config.Data["rules"] {
            if !(r is Map) || r.Get("category", "") != "adobe"
                kept.Push(r)
        }
        for r in factory["rules"] {
            if r is Map && r.Get("category", "") = "adobe"
                kept.Push(r)
        }
        Config.Data["rules"] := kept
        Config.Save()
        App.ReloadFromSettings()
        SettingsGui.RefreshRules()
    }

    static StartScan(mode := "standard") {
        if HotkeyDetect.Scanning
            return
        if mode = "full" {
            if MsgBox("完整扫描会尝试更多组合（含 Ctrl+字母、Alt+字母）。扫描期间请不要打字。大约需要十几秒。开始？", Defaults.AppName, "YesNo Icon?") != "Yes"
                return
        }
        SettingsGui.Tabs.Choose(3)
        SettingsGui.LblScan.Text := "正在扫描，请勿打字…"
        items := HotkeyDetect.Scan(mode, (cur, total, curKey) => (
            SettingsGui.LblScan.Text := "正在扫描 " cur "/" total "  " curKey,
            SettingsGui.G.Hwnd  ; 保持引用
        ))
        Config.Detected := items
        Config.Data["scan"]["mode"] := mode
        Config.Data["scan"]["lastScanAt"] := Config.NowText()
        Config.Save()
        Config.SaveDetected()
        SettingsGui.RefreshKeys()
        App.ReloadFromSettings()
        TrayTip "扫描完成", "共 " items.Length " 项。可在列表里把某组标为拦截或加入放行。", 1
    }

    static _SelectedKey() {
        row := SettingsGui.LvKeys.GetNext()
        if !row
            return ""
        display := SettingsGui.LvKeys.GetText(row, 1)
        for item in Config.Detected {
            if item is Map && (item.Get("display", "") = display || item.Get("combo", "") = display)
                return item
        }
        return ""
    }

    static OnKeyToggleBlock(*) {
        item := SettingsGui._SelectedKey()
        if !(item is Map)
            return
        item["blockByDefault"] := !item.Get("blockByDefault", false)
        Config.SaveDetected()
        SettingsGui.RefreshKeys()
        App.ReloadFromSettings()
    }

    static KeyToList(which) {
        item := SettingsGui._SelectedKey()
        if !(item is Map)
            return
        combo := item["combo"]
        key := which = "allow" ? "defaultAllowlist" : "defaultBlocklist"
        list := Config.Data.Get(key, [])
        if !(list is Array)
            list := []
        exists := false
        for x in list {
            try {
                if HotkeyFormat.Normalize(x) = combo
                    exists := true
            }
        }
        if !exists
            list.Push(combo)
        Config.Data[key] := list
        if which = "block"
            item["blockByDefault"] := true
        if which = "allow"
            item["blockByDefault"] := false
        Config.Save()
        Config.SaveDetected()
        SettingsGui.RefreshKeys()
        SettingsGui.RefreshAllow()
        App.ReloadFromSettings()
    }

    static OnAddUserKey(*) {
        combo := SettingsGui.RecordHotkey()
        if combo = ""
            return
        item := Map(
            "combo", combo,
            "display", HotkeyFormat.Display(combo),
            "source", "user",
            "status", "user",
            "hint", "你手动添加的热键",
            "blockByDefault", true
        )
        if !Config.Data.Has("userHotkeys") || !(Config.Data["userHotkeys"] is Array)
            Config.Data["userHotkeys"] := []
        Config.Data["userHotkeys"].Push(item)
        Config.Detected.Push(item)
        Config.Save()
        Config.SaveDetected()
        SettingsGui.RefreshKeys()
        App.ReloadFromSettings()
    }

    static RecordInto(which) {
        combo := SettingsGui.RecordHotkey()
        if combo = ""
            return
        if which = "master" {
            Config.Data["masterToggleHotkey"] := combo
            SettingsGui.EditMaster.Value := HotkeyFormat.Display(combo)
        } else {
            Config.Data["imeOverride"]["hotkey"] := combo
            SettingsGui.EditOverride.Value := HotkeyFormat.Display(combo)
        }
        Config.Save()
        App.ReloadFromSettings()
    }

    static _recCaptured := ""
    static _recLabel := 0

    static RecordHotkey() {
        prompt := Gui("+AlwaysOnTop +ToolWindow", "录制热键")
        prompt.SetFont("s10", "Microsoft YaHei UI")
        prompt.AddText("w320", "请按下要使用的组合键。`nEsc 取消。")
        SettingsGui._recLabel := prompt.AddText("w320 h28", "等待按键…")
        SettingsGui._recCaptured := ""
        prompt.Show("AutoSize Center")
        ih := InputHook("B I T8")
        ih.KeyOpt("{All}", "N")
        ih.KeyOpt("{LCtrl}{RCtrl}{LAlt}{RAlt}{LShift}{RShift}{LWin}{RWin}", "N")
        ih.OnKeyDown := ObjBindMethod(SettingsGui, "_OnRecordKey")
        ih.Start()
        ih.Wait()
        prompt.Destroy()
        SettingsGui._recLabel := 0
        return SettingsGui._recCaptured
    }

    static _OnRecordKey(hook, vk, sc) {
        name := GetKeyName(Format("vk{:02X}sc{:03X}", vk, sc))
        if name = "Escape" {
            SettingsGui._recCaptured := ""
            hook.Stop()
            return
        }
        if name ~= "i)^(L|R)?(Control|Ctrl|Alt|Shift|Win|LWin|RWin)$"
            return
        mods := 0
        if GetKeyState("Ctrl", "P")
            mods |= 2
        if GetKeyState("Alt", "P")
            mods |= 1
        if GetKeyState("Shift", "P")
            mods |= 4
        if GetKeyState("LWin", "P") || GetKeyState("RWin", "P")
            mods |= 8
        try {
            SettingsGui._recCaptured := HotkeyFormat.ToAhkFromModsVk(mods, vk)
            if SettingsGui._recLabel
                SettingsGui._recLabel.Text := HotkeyFormat.Display(SettingsGui._recCaptured)
        }
        hook.Stop()
    }

    static EditRule(isNew := false, rule := "") {
        if !isNew && !(rule is Map)
            rule := SettingsGui._SelectedRule()
        if isNew && !(rule is Map)
            rule := Profiles.NewRule("", "", "", "新规则")
        if !(rule is Map)
            return

        d := Gui("+Owner" SettingsGui.G.Hwnd " +AlwaysOnTop", isNew ? "添加规则" : "编辑规则")
        d.SetFont("s9", "Microsoft YaHei UI")
        d.AddText("w80", "名称")
        eName := d.AddEdit("x+8 w280", rule.Get("name", ""))
        d.AddText("xm y+8 w80", "进程名")
        eExe := d.AddEdit("x+8 w280", rule.Get("exe", ""))
        d.AddText("xm y+8 w80", "标题包含")
        eTitle := d.AddEdit("x+8 w280", rule.Get("title", ""))
        d.AddText("xm y+8 w80", "窗口类")
        eClass := d.AddEdit("x+8 w280", rule.Get("class", ""))
        d.AddText("xm y+8 w80", "类型")
        ddlCat := d.AddDropDownList("x+8 w280", ["adobe", "game", "custom"])
        cat := rule.Get("category", "custom")
        ddlCat.Value := cat = "adobe" ? 1 : (cat = "game" ? 2 : 3)
        d.AddText("xm y+8 w80", "热键策略")
        ddlPol := d.AddDropDownList("x+8 w280", [
            "拦截已探测/已知热键，放行除外",
            "只拦截本规则黑名单",
            "不拦截热键"
        ])
        pol := rule.Get("hotkeyPolicy", "block-known-except-allow")
        ddlPol.Value := pol = "block-list-only" ? 2 : (pol = "do-nothing" ? 3 : 1)
        d.AddText("xm y+10 w80", "放行名单")
        eAllow := d.AddEdit("x+8 w280 r3", JoinCsvDisplay(rule.Get("allowlist", [])))
        d.AddText("xm y+8 w80", "拦截名单")
        eBlock := d.AddEdit("x+8 w280 r3", JoinCsvDisplay(rule.Get("blocklist", [])))
        chkEn := d.AddCheckbox("xm y+10 w360 Checked" (rule.Get("enabled", true) ? "1" : "0"), "启用这条规则")
        chkIme := d.AddCheckbox("xm y+6 w360 Checked" (rule.Get("imeSwitch", false) ? "1" : "0"), "规则开启时自动切到英文输入法")
        chkHook := d.AddCheckbox("xm y+6 w360 Checked" (rule.Get("useHook", true) ? "1" : "0"), "允许使用键盘钩拦截热键（游戏建议关闭）")
        d.AddText("xm y+8 w370 c666666", "进程名例如 Photoshop.exe。游戏请保持「不拦截热键」且不要勾键盘钩，只保留输入法切换更安全。")
        d.AddButton("xm y+12 w80 Default", "保存").OnEvent("Click", (*) => (
            SettingsGui._CommitRule(rule, isNew, eName, eExe, eTitle, eClass, ddlCat, ddlPol, eAllow, eBlock, chkEn, chkIme, chkHook),
            d.Destroy()
        ))
        d.AddButton("x+8 w80", "取消").OnEvent("Click", (*) => d.Destroy())
        d.Show()
    }

    static _CommitRule(rule, isNew, eName, eExe, eTitle, eClass, ddlCat, ddlPol, eAllow, eBlock, chkEn, chkIme, chkHook) {
        cats := ["adobe", "game", "custom"]
        pols := ["block-known-except-allow", "block-list-only", "do-nothing"]
        rule["name"] := Trim(eName.Value)
        rule["exe"] := Trim(eExe.Value)
        rule["title"] := Trim(eTitle.Value)
        rule["class"] := Trim(eClass.Value)
        rule["category"] := cats[ddlCat.Value]
        rule["hotkeyPolicy"] := pols[ddlPol.Value]
        try rule["allowlist"] := Config._NormList(StrSplit(eAllow.Value, "`n", "`r"))
        try rule["blocklist"] := Config._NormList(StrSplit(eBlock.Value, "`n", "`r"))
        rule["enabled"] := !!chkEn.Value
        rule["imeSwitch"] := !!chkIme.Value
        rule["useHook"] := !!chkHook.Value
        if rule["category"] = "game" && rule["useHook"] {
            if MsgBox("这条是游戏规则，却开启了键盘钩，部分反作弊可能会提示或封禁。仍然保存？", Defaults.AppName, "YesNo Icon!") != "Yes"
                rule["useHook"] := false
        }
        if isNew {
            already := false
            for r in Config.Data["rules"] {
                if r is Map && r.Get("id", "") = rule.Get("id", "")
                    already := true
            }
            if !already
                Config.Data["rules"].Push(rule)
        }
        Config.Save()
        App.ReloadFromSettings()
        SettingsGui.RefreshRules()
        SettingsGui.RefreshSoftwareList()
        SettingsGui.RefreshSwAllow()
    }

    static EnsureSoftwareScan(force := false) {
        if !force && SoftwareInventory.Items.Length
            return
        if SettingsGui.LblSoftStatus
            SettingsGui.LblSoftStatus.Text := "正在扫描本机已安装的软件，请稍候…"
        includeRunning := SettingsGui.ChkSoftRunning ? !!SettingsGui.ChkSoftRunning.Value : true
        hideNoise := SettingsGui.ChkSoftHideNoise ? !!SettingsGui.ChkSoftHideNoise.Value : true
        try SoftwareInventory.Scan(includeRunning, hideNoise)
        catch as err
            SoftwareInventory.LastError := err.Message
        SettingsGui.RefreshSoftwareList()
    }

    static OnSoftFilterChange(*) {
        SetTimer(ObjBindMethod(SettingsGui, "RefreshSoftwareList"), -200)
    }

    static RefreshSoftwareList(*) {
        if !SettingsGui.LvSoftware
            return
        lv := SettingsGui.LvSoftware
        lv.Delete()
        SettingsGui.SoftRows := []
        query := SettingsGui.EditSoftFilter ? SettingsGui.EditSoftFilter.Value : ""
        includeRunning := SettingsGui.ChkSoftRunning ? !!SettingsGui.ChkSoftRunning.Value : true
        hideNoise := SettingsGui.ChkSoftHideNoise ? !!SettingsGui.ChkSoftHideNoise.Value : true
        rows := SoftwareInventory.Filter(query, includeRunning, hideNoise)
        for item in rows {
            exe := item.Get("exe", "")
            rule := Profiles.FindByExe(exe)
            ruleText := ""
            if rule is Map
                ruleText := (rule.Get("enabled", true) ? "" : "停用 · ") rule.Get("name", exe)
            allowText := SoftwareAllow.HasExe(exe) ? "是" : ""
            lv.Add("", item.Get("name", ""), exe, item.Get("sources", ""), ruleText, allowText)
            SettingsGui.SoftRows.Push(item)
        }
        loop 5
            lv.ModifyCol(A_Index, "AutoHdr")
        lv.ModifyCol(1, 240)
        lv.ModifyCol(2, 160)
        n := SoftwareInventory.Items.Length
        shown := rows.Length
        msg := "已列出 " shown " / 共扫描到 " n " 项。"
        if SoftwareInventory.LastScanAt != ""
            msg .= " 扫描时间：" SoftwareInventory.LastScanAt "。"
        if SoftwareInventory.LastError != ""
            msg .= " " SoftwareInventory.LastError
        if SettingsGui.LblSoftStatus
            SettingsGui.LblSoftStatus.Text := msg
    }

    static _SelectedSoftware() {
        if !SettingsGui.LvSoftware
            return ""
        row := SettingsGui.LvSoftware.GetNext()
        if !row || row > SettingsGui.SoftRows.Length
            return ""
        return SettingsGui.SoftRows[row]
    }

    static OnSoftEditRule(*) {
        item := SettingsGui._SelectedSoftware()
        if !(item is Map) {
            MsgBox "请先在列表里选一个软件。", Defaults.AppName, "Iconi"
            return
        }
        exe := item.Get("exe", "")
        rule := Profiles.FindByExe(exe)
        if rule is Map {
            SettingsGui.EditRule(false, rule)
            return
        }
        rule := Profiles.NewRule(exe, "", "", item.Get("name", exe))
        SettingsGui.EditRule(true, rule)
    }

    static OnSoftAddAllow(*) {
        item := SettingsGui._SelectedSoftware()
        if !(item is Map) {
            MsgBox "请先在列表里选一个软件。", Defaults.AppName, "Iconi"
            return
        }
        SettingsGui._AddSoftwareAllow(item.Get("name", ""), item.Get("exe", ""), true)
    }

    static OnAllowForeground(*) {
        info := App.CurrentInfo
        exe := info.Get("exe", "")
        if exe = "" || Profiles.IsOurWindow(info.Get("hwnd", 0)) {
            MsgBox "当前没有可用的前台应用。", Defaults.AppName, "Icon!"
            return
        }
        name := info.Get("title", "")
        if name = ""
            name := exe
        SettingsGui._AddSoftwareAllow(name, exe, true)
    }

    static _AddSoftwareAllow(name, exe, editAfter := true) {
        exe := Profiles.NormExe(exe)
        if exe = "" {
            MsgBox "没有有效的进程名，无法加入软件白名单。", Defaults.AppName, "Icon!"
            return
        }
        rec := SoftwareAllow.FindByExe(exe)
        if rec is Map {
            if editAfter
                SettingsGui.EditSwAllow(rec)
            else
                MsgBox name " 已在软件白名单中。", Defaults.AppName, "Iconi"
            return
        }
        suggested := SoftwareInventory.SuggestHotkeys(name, exe)
        rec := SoftwareAllow.Upsert(name, exe, suggested)
        Config.Save()
        App.ReloadFromSettings()
        SettingsGui.RefreshSwAllow()
        SettingsGui.RefreshSoftwareList()
        if editAfter
            SettingsGui.EditSwAllow(rec)
        else if !suggested.Length
            TrayTip "已加入软件白名单", name " 还没有登记热键。请编辑并填上该软件的全局快捷键，否则无法放行。", 1
    }

    static RefreshSwAllow(*) {
        if !SettingsGui.LvSwAllow
            return
        lv := SettingsGui.LvSwAllow
        lv.Delete()
        for item in SoftwareAllow.List() {
            if !(item is Map)
                continue
            lv.Add("", item.Get("name", ""), item.Get("exe", ""), SoftwareAllow.Label(item))
        }
        lv.ModifyCol(1, 200)
        lv.ModifyCol(2, 160)
        lv.ModifyCol(3, 480)
    }

    static _SelectedSwAllow() {
        if !SettingsGui.LvSwAllow
            return ""
        row := SettingsGui.LvSwAllow.GetNext()
        if !row
            return ""
        name := SettingsGui.LvSwAllow.GetText(row, 1)
        exe := SettingsGui.LvSwAllow.GetText(row, 2)
        for item in SoftwareAllow.List() {
            if item is Map && item.Get("name", "") = name && Profiles.NormExe(item.Get("exe", "")) = Profiles.NormExe(exe)
                return item
        }
        return SoftwareAllow.FindByExe(exe)
    }

    static OnManualSwAllow(*) {
        d := Gui("+Owner" SettingsGui.G.Hwnd " +AlwaysOnTop", "手动加入软件白名单")
        d.SetFont("s9", "Microsoft YaHei UI")
        d.AddText("w80", "名称")
        eName := d.AddEdit("x+8 w280")
        d.AddText("xm y+8 w80", "进程名")
        eExe := d.AddEdit("x+8 w280")
        d.AddText("xm y+12 w370 c666666", "进程名例如 WeChat.exe。下一页再填写要放行的全局热键。")
        d.AddButton("xm y+12 w80 Default", "下一步").OnEvent("Click", (*) => (
            SettingsGui._ManualSwAllowNext(d, eName, eExe)
        ))
        d.AddButton("x+8 w80", "取消").OnEvent("Click", (*) => d.Destroy())
        d.Show()
    }

    static _ManualSwAllowNext(d, eName, eExe) {
        name := Trim(eName.Value)
        exe := Profiles.NormExe(eExe.Value)
        if exe = "" {
            MsgBox "请填写进程名。", Defaults.AppName, "Icon!"
            return
        }
        d.Destroy()
        SettingsGui._AddSoftwareAllow(name, exe, true)
    }

    static OnEditSwAllow(*) {
        rec := SettingsGui._SelectedSwAllow()
        if !(rec is Map) {
            MsgBox "请先选择一条软件白名单。", Defaults.AppName, "Iconi"
            return
        }
        SettingsGui.EditSwAllow(rec)
    }

    static EditSwAllow(rec) {
        d := Gui("+Owner" SettingsGui.G.Hwnd " +AlwaysOnTop", "编辑软件白名单热键")
        d.SetFont("s9", "Microsoft YaHei UI")
        d.AddText("w370", rec.Get("name", "") "  (" rec.Get("exe", "") ")")
        d.AddText("xm y+8 w370", "要放行的全局热键（每行一个）。对照表若能猜到会预先填上。")
        eKeys := d.AddEdit("xm y+6 w370 r6", JoinCsvDisplay(rec.Get("hotkeys", [])))
        d.AddButton("xm y+8 w100", "录制一组…").OnEvent("Click", (*) => SettingsGui._AppendRecorded(eKeys))
        d.AddButton("x+8 w100", "按对照表重填").OnEvent("Click", (*) => (
            eKeys.Value := JoinCsvDisplay(SoftwareInventory.SuggestHotkeys(rec.Get("name", ""), rec.Get("exe", "")))
        ))
        d.AddText("xm y+10 w370 c666666", "若不填写任何热键，把该软件放进白名单也不会有实际放行效果，因为系统不会告诉本程序「哪组快捷键属于它」。")
        d.AddButton("xm y+12 w80 Default", "保存").OnEvent("Click", (*) => (
            SettingsGui._CommitSwAllow(rec, eKeys),
            d.Destroy()
        ))
        d.AddButton("x+8 w80", "取消").OnEvent("Click", (*) => d.Destroy())
        d.Show()
    }

    static _AppendRecorded(eKeys) {
        combo := SettingsGui.RecordHotkey()
        if combo = ""
            return
        cur := Trim(eKeys.Value)
        line := HotkeyFormat.Display(combo)
        eKeys.Value := cur = "" ? line : cur "`r`n" line
    }

    static _CommitSwAllow(rec, eKeys) {
        rec["hotkeys"] := Config._NormList(StrSplit(eKeys.Value, "`n", "`r"))
        Config.Save()
        App.ReloadFromSettings()
        SettingsGui.RefreshSwAllow()
        SettingsGui.RefreshSoftwareList()
        if !rec["hotkeys"].Length
            TrayTip "白名单已保存", "还没有热键。请补上该软件的全局快捷键，否则无法放行。", 1
    }

    static OnRemoveSwAllow(*) {
        rec := SettingsGui._SelectedSwAllow()
        if !(rec is Map)
            return
        if MsgBox("从软件白名单移除「" rec.Get("name", "") "」？", Defaults.AppName, "YesNo Icon?") != "Yes"
            return
        SoftwareAllow.Remove(rec)
        Config.Save()
        App.ReloadFromSettings()
        SettingsGui.RefreshSwAllow()
        SettingsGui.RefreshSoftwareList()
    }

    static OnKeyToSoftwareAllow(*) {
        item := SettingsGui._SelectedKey()
        if !(item is Map) {
            MsgBox "请先在热键列表里选一组组合键。", Defaults.AppName, "Iconi"
            return
        }
        combo := item.Get("combo", "")
        d := Gui("+Owner" SettingsGui.G.Hwnd " +AlwaysOnTop", "把热键归入软件白名单")
        d.SetFont("s9", "Microsoft YaHei UI")
        d.AddText("w370", "将 " item.Get("display", combo) " 加入哪个软件？填写进程名（例如 WeChat.exe）。")
        d.AddText("xm y+8 w80", "名称")
        eName := d.AddEdit("x+8 w280")
        d.AddText("xm y+8 w80", "进程名")
        eExe := d.AddEdit("x+8 w280")
        d.AddButton("xm y+12 w80 Default", "保存").OnEvent("Click", (*) => (
            SettingsGui._CommitKeyToAllow(d, eName, eExe, combo)
        ))
        d.AddButton("x+8 w80", "取消").OnEvent("Click", (*) => d.Destroy())
        d.Show()
    }

    static _CommitKeyToAllow(d, eName, eExe, combo) {
        name := Trim(eName.Value)
        exe := Profiles.NormExe(eExe.Value)
        if exe = "" {
            MsgBox "请填写进程名。", Defaults.AppName, "Icon!"
            return
        }
        rec := SoftwareAllow.FindByExe(exe)
        hks := rec is Map ? rec.Get("hotkeys", []) : []
        if !(hks is Array)
            hks := []
        hks := Config._NormList(hks)
        try {
            n := HotkeyFormat.Normalize(combo)
            exists := false
            for x in hks
                if x = n
                    exists := true
            if !exists
                hks.Push(n)
        }
        if name = ""
            name := rec is Map ? rec.Get("name", exe) : exe
        SoftwareAllow.Upsert(name, exe, hks)
        Config.Save()
        App.ReloadFromSettings()
        SettingsGui.RefreshSwAllow()
        SettingsGui.RefreshSoftwareList()
        d.Destroy()
        TrayTip "已加入软件白名单", name " · " HotkeyFormat.Display(combo), 1
    }
}

JoinCsvDisplay(list) {
    if !(list is Array)
        return ""
    out := ""
    for item in list {
        try {
            out .= (out = "" ? "" : "`r`n") HotkeyFormat.Display(item)
        }
    }
    return out
}
