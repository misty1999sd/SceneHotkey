#Requires AutoHotkey v2.0

class Defaults {
    static AppName := "场景热键"
    static AppNameEn := "SceneHotkey"
    static Version := "1.2.0"
    static ConfigDirName := "SceneHotkey"
    static MasterToggleDefault := "^!F12"
    ; 配置结构版本。2 = 默认在任意前台拦截；3 = 增加软件白名单。
    static ConfigSchemaVersion := 3
    static DefaultHotkeyPolicy := "block-known-except-allow"

    static ConfigDir() {
        return A_AppData "\" Defaults.ConfigDirName
    }

    static ConfigPath() {
        return Defaults.ConfigDir() "\config.json"
    }

    static DetectedPath() {
        return Defaults.ConfigDir() "\detected.json"
    }

    static FactoryPath() {
        return AppPaths.Resource("config\default-config.json")
    }

    static CatalogPath() {
        return AppPaths.Resource("config\known-hotkeys.json")
    }

    static LoadFactory() {
        path := Defaults.FactoryPath()
        if FileExist(path) {
            try {
                return Json.Parse(FileRead(path, "UTF-8"))
            } catch as err {
                throw Error("无法读取默认配置: " err.Message)
            }
        }
        throw Error("找不到默认配置文件: " path)
    }

    static LoadCatalog() {
        path := Defaults.CatalogPath()
        if !FileExist(path)
            return []
        try {
            data := Json.Parse(FileRead(path, "UTF-8"))
            if data is Map && data.Has("items")
                return data["items"]
        }
        return []
    }

    static ImeBrandLabels() {
        return [
            Map("id", "microsoft-pinyin", "label", "微软拼音"),
            Map("id", "microsoft-wubi", "label", "微软五笔"),
            Map("id", "sogou", "label", "搜狗输入法"),
            Map("id", "wechat", "label", "微信输入法"),
            Map("id", "qq", "label", "QQ 输入法"),
            Map("id", "baidu", "label", "百度输入法"),
            Map("id", "rime", "label", "小狼毫 / Rime"),
            Map("id", "other", "label", "其他（通用 TSF / IMM）")
        ]
    }

    static PolicyLabels() {
        return Map(
            "block-known-except-allow", "拦截已探测/已知全局热键，放行名单除外",
            "block-list-only", "只拦截本规则黑名单里的热键",
            "do-nothing", "不拦截热键（只做其他动作，例如切换输入法）"
        )
    }
}

/**
 * 脚本目录或编译后解出的资源路径。
 */
class AppPaths {
    static _res := ""

    static Init() {
        if AppPaths._res != ""
            return
        if A_IsCompiled {
            dest := Defaults.ConfigDir() "\app-res"
            DirCreate(dest)
            ; FileInstall 字面量在入口脚本 EmbedResources 中，供 Ahk2Exe 打包。
            EmbedResources(dest)
            AppPaths._res := dest
        } else {
            AppPaths._res := A_ScriptDir
        }
    }

    static Resource(rel) {
        AppPaths.Init()
        return AppPaths._res "\" rel
    }
}
