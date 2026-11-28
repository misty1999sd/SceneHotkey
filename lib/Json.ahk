#Requires AutoHotkey v2.0
/**
 * 小型 JSON 读写。对象解析为 Map，数组解析为 Array。
 * 仅用于本程序配置，不依赖第三方库。
 */
class Json {
    static NullValue := Json.Null()

    static Parse(text) {
        parser := Json.Parser(String(text))
        val := parser.ParseValue()
        parser.SkipWs()
        if parser.i <= parser.n
            throw Error("JSON 在位置 " parser.i " 有多余内容")
        return val
    }

    static Stringify(val, pretty := true) {
        return Json._Dump(val, pretty, 0)
    }

    static IsNull(val) {
        return val is Json.Null
    }

    class Null {
        static __New() {
        }
    }

    class Parser {
        __New(text) {
            this.s := text
            this.n := StrLen(text)
            this.i := 1
            if this.n && Ord(SubStr(this.s, 1, 1)) = 0xFEFF
                this.i := 2
        }

        Peek() {
            return this.i <= this.n ? SubStr(this.s, this.i, 1) : ""
        }

        Next() {
            ch := this.Peek()
            this.i += 1
            return ch
        }

        SkipWs() {
            while this.i <= this.n {
                ch := SubStr(this.s, this.i, 1)
                if !InStr(" `t`r`n", ch)
                    break
                this.i += 1
            }
        }

        ParseValue() {
            this.SkipWs()
            ch := this.Peek()
            if ch = ""
                throw Error("JSON 意外结束")
            if ch = "{"
                return this.ParseObject()
            if ch = "["
                return this.ParseArray()
            if ch = '"'
                return this.ParseString()
            if ch = "t" || ch = "f"
                return this.ParseBool()
            if ch = "n"
                return this.ParseNull()
            if ch = "-" || (ch >= "0" && ch <= "9")
                return this.ParseNumber()
            throw Error("JSON 在位置 " this.i " 遇到意外字符: " ch)
        }

        ParseObject() {
            this.Next()  ; {
            obj := Map()
            obj.CaseSense := 1
            this.SkipWs()
            if this.Peek() = "}" {
                this.Next()
                return obj
            }
            loop {
                this.SkipWs()
                if this.Peek() != '"'
                    throw Error("JSON 对象键必须是字符串（位置 " this.i "）")
                key := this.ParseString()
                this.SkipWs()
                if this.Next() != ":"
                    throw Error("JSON 对象在位置 " this.i " 缺少冒号")
                obj[key] := this.ParseValue()
                this.SkipWs()
                sep := this.Next()
                if sep = "}"
                    return obj
                if sep != ","
                    throw Error("JSON 对象在位置 " this.i " 缺少逗号或右花括号")
            }
        }

        ParseArray() {
            this.Next()  ; [
            arr := []
            this.SkipWs()
            if this.Peek() = "]" {
                this.Next()
                return arr
            }
            loop {
                arr.Push(this.ParseValue())
                this.SkipWs()
                sep := this.Next()
                if sep = "]"
                    return arr
                if sep != ","
                    throw Error("JSON 数组在位置 " this.i " 缺少逗号或右方括号")
            }
        }

        ParseString() {
            if this.Next() != '"'
                throw Error("JSON 字符串未以引号开头")
            out := ""
            while this.i <= this.n {
                ch := this.Next()
                if ch = '"'
                    return out
                if ch = "\" {
                    esc := this.Next()
                    switch esc {
                        case '"', "\", "/":
                            out .= esc
                        case "b":
                            out .= Chr(8)
                        case "f":
                            out .= Chr(12)
                        case "n":
                            out .= "`n"
                        case "r":
                            out .= "`r"
                        case "t":
                            out .= "`t"
                        case "u":
                            hex := SubStr(this.s, this.i, 4)
                            if !RegExMatch(hex, "^[0-9A-Fa-f]{4}$")
                                throw Error("JSON 非法 Unicode 转义")
                            this.i += 4
                            out .= Chr(Integer("0x" hex))
                        default:
                            throw Error("JSON 非法转义: \" esc)
                    }
                } else {
                    out .= ch
                }
            }
            throw Error("JSON 字符串未闭合")
        }

        ParseBool() {
            if SubStr(this.s, this.i, 4) = "true" {
                this.i += 4
                return true
            }
            if SubStr(this.s, this.i, 5) = "false" {
                this.i += 5
                return false
            }
            throw Error("JSON 布尔值错误（位置 " this.i "）")
        }

        ParseNull() {
            if SubStr(this.s, this.i, 4) = "null" {
                this.i += 4
                return Json.NullValue
            }
            throw Error("JSON null 错误（位置 " this.i "）")
        }

        ParseNumber() {
            start := this.i
            if this.Peek() = "-"
                this.Next()
            if this.Peek() = "0" {
                this.Next()
            } else if this.Peek() >= "1" && this.Peek() <= "9" {
                while this.Peek() >= "0" && this.Peek() <= "9"
                    this.Next()
            } else {
                throw Error("JSON 数字错误（位置 " start "）")
            }
            if this.Peek() = "." {
                this.Next()
                if !(this.Peek() >= "0" && this.Peek() <= "9")
                    throw Error("JSON 小数格式错误")
                while this.Peek() >= "0" && this.Peek() <= "9"
                    this.Next()
            }
            ch := this.Peek()
            if ch = "e" || ch = "E" {
                this.Next()
                ch := this.Peek()
                if ch = "+" || ch = "-"
                    this.Next()
                if !(this.Peek() >= "0" && this.Peek() <= "9")
                    throw Error("JSON 指数格式错误")
                while this.Peek() >= "0" && this.Peek() <= "9"
                    this.Next()
            }
            token := SubStr(this.s, start, this.i - start)
            if InStr(token, ".") || InStr(token, "e") || InStr(token, "E")
                return Number(token)
            return Integer(token)
        }
    }

    static _Dump(val, pretty, level) {
        if val is Json.Null || val = Json.NullValue
            return "null"
        if val is String
            return Json._Esc(val)
        if val is Number {
            if val is Integer
                return String(val)
            ; 避免把 1.0 打成科学计数法得太难看
            return StrReplace(Format("{:.12g}", val), ",", ".")
        }
        if Type(val) = "ComValue" || Type(val) = "ComObject"
            return "null"
        if val is Array {
            if val.Length = 0
                return "[]"
            nl := pretty ? "`n" : ""
            ind := pretty ? Json._Indent(level + 1) : ""
            closer := pretty ? Json._Indent(level) : ""
            parts := []
            for item in val
                parts.Push(ind Json._Dump(item, pretty, level + 1))
            return "[" nl JoinCsv(parts, pretty ? ",`n" : ",") nl closer "]"
        }
        if val is Map {
            if val.Count = 0
                return "{}"
            nl := pretty ? "`n" : ""
            ind := pretty ? Json._Indent(level + 1) : ""
            closer := pretty ? Json._Indent(level) : ""
            parts := []
            for k, v in val
                parts.Push(ind Json._Esc(String(k)) (pretty ? ": " : ":") Json._Dump(v, pretty, level + 1))
            return "{" nl JoinCsv(parts, pretty ? ",`n" : ",") nl closer "}"
        }
        if IsObject(val) {
            ; 普通对象：枚举自有属性
            parts := []
            nl := pretty ? "`n" : ""
            ind := pretty ? Json._Indent(level + 1) : ""
            closer := pretty ? Json._Indent(level) : ""
            for k, v in val.OwnProps()
                parts.Push(ind Json._Esc(String(k)) (pretty ? ": " : ":") Json._Dump(v, pretty, level + 1))
            if parts.Length = 0
                return "{}"
            return "{" nl JoinCsv(parts, pretty ? ",`n" : ",") nl closer "}"
        }
        throw Error("无法序列化的类型: " Type(val))
    }

    static _Indent(level) {
        s := ""
        loop level
            s .= "  "
        return s
    }

    static _Esc(s) {
        out := ""
        loop parse s {
            ch := A_LoopField
            switch ch {
                case '"':
                    out .= "\""
                case "\":
                    out .= "\\"
                case "`n":
                    out .= "\n"
                case "`r":
                    out .= "\r"
                case "`t":
                    out .= "\t"
                case Chr(8):
                    out .= "\b"
                case Chr(12):
                    out .= "\f"
                default:
                    o := Ord(ch)
                    if o < 0x20
                        out .= Format("\u{:04x}", o)
                    else
                        out .= ch
            }
        }
        return '"' out '"'
    }
}

JoinCsv(parts, sep) {
    out := ""
    for i, p in parts
        out .= (i = 1 ? "" : sep) p
    return out
}
