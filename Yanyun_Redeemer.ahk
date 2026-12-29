#Requires AutoHotkey v2.0
#SingleInstance Force

if !A_IsAdmin {
    try {
        if A_IsCompiled
            Run("*RunAs " Chr(34) A_ScriptFullPath Chr(34))
        if !A_IsCompiled
            Run("*RunAs " Chr(34) A_AhkPath Chr(34) " /restart " Chr(34) A_ScriptFullPath Chr(34))
    } catch as err {
        MsgBox("無法取得管理員權限：" err.Message)
    }
    ExitApp()
}

InstallKeybdHook()
SendMode "Event"
SetKeyDelay 60, 60
CoordMode "Mouse", "Client"
CoordMode "Pixel", "Client"

; A single shared object owns calibration and execution state.
app := { points: Map(), hwnd: 0, width: 0, height: 0, busy: false, stop: false, exe: "", class: "", title: "", mode: "",
    mailRegion: [], mailReceiveCount: 0, selecting: false }
configPath := A_ScriptDir "\config.ini"
templateDir := A_ScriptDir "\templates"
mailTemplatePath := templateDir "\mail-title.png"
try DirCreate(templateDir)
A_IconTip := "燕雲兌換助手 v2.1-fork｜" ProcessExist()
ui := Gui(, "燕雲兌換助手 v2.1-fork｜程式 " ProcessExist())
ui.SetFont("s10", "Microsoft JhengHei")
ui.AddText("xm w350 r1", "兌換碼清單")
codeHelp := ui.AddText("xm y+0 w350 r1", "（每行一組，從最上面開始；取出後會立即刪除）")
codeHelp.GetPos(, , , &codeHelpH)
aot := ui.AddCheckbox("xm+370 ym w50", "TOP")
aot.OnEvent("Click", SaveTopPreference)
listBox := ui.AddEdit("xm y+22 w420 r10")
listBox.GetPos(&editX, &editY, &editW)
aot.GetPos(, , &topW)
aot.Move(editX + editW - topW + 4)
oneButton := ui.AddButton("xm y+8 w205 h36", "單組兌換碼")
oneButton.OnEvent("Click", (*) => Redeem(false))
allButton := ui.AddButton("x+10 w205 h36", "批量兌換碼")
allButton.OnEvent("Click", (*) => Redeem(true))
ui.AddButton("xm y+6 w205 h36", "停止工作").OnEvent("Click", (*) => StopWork())
getCodesButton := ui.AddButton("x+10 w205 h36", "取得兌換碼")
getCodesButton.OnEvent("Click", (*) => ShowGetCodesPage())
positionRows := Map()
AddShortcutRow("兌換箭頭", 1, "arrow", 8)
AddShortcutRow("輸入兌換碼空格", 2, "input")
AddShortcutRow("確認按鈕", 3, "confirm")
AddShortcutRow("顯示助手", 6)
AddShortcutRow("停止工作", 0)
positionText := ui.AddText("xm y+6 w420 r2")
statusText := ui.AddText("xm w420 r3", "請貼上清單，再切到遊戲校準三個位置。")
mailButton := ui.AddButton("xm y+6 w205 h36", "領取信件獎勵")
mailButton.OnEvent("Click", (*) => ReceiveMailRewards())
helpButton := ui.AddButton("x+10 yp w205 h36", "隱藏說明")
helpButton.OnEvent("Click", ToggleHelp)
AddShortcutRow("信件獎勵定位", 4, "mailClick", 8)
AddShortcutRow("辨識範圍", 5, "mailRegion")
mailHelp := ui.AddText("xm y+8 w420 Hidden", "請保持首封信為「兌換碼獎勵通知」。`n遇不符樣板時，程式將停止。")
mailHelp.GetPos(, &mailHelpY, , &mailHelpH)
mailStatus := ui.AddText("xm y+8 w420 r4 Hidden")
mailStatus.GetPos(, , , &mailStatusH)
helpText := ui.AddText("xm y+6 w420 Hidden", "`n定位請用上排數字鍵。`n開始兌換前請將遊戲留在有兌換箭頭的設定頁。按開始後自動切回遊戲。`n執行中切換到其他視窗會停止；請先單組試跑。")
panelRows := []
for ctrl in ui {
    ctrl.GetPos(, &ctrlY)
    if ctrlY >= editY
        panelRows.Push([ctrl, ctrlY])
}
showHelp := LoadHelpPreference()
ApplyHelpPreference(false)
mailPreview := []
ui.OnEvent("Close", ClosePanel)
A_TrayMenu.Add("顯示兌換助手 v2.1-fork", (*) => ShowPanel())
A_TrayMenu.Default := "顯示兌換助手 v2.1-fork"
LoadTopPreference()
LoadConfig()
UpdatePositions()
ui.Show("AutoSize")

^!1:: SavePoint("arrow")
^!2:: SavePoint("input")
^!3:: SavePoint("confirm")
^!4:: SavePoint("mailClick")
^!5:: SelectMailRegion()
$^!0:: StopWork()
$^!Numpad0:: StopWork()
$^!NumpadIns:: StopWork()
^!6:: ShowPanel()

ParseGuiFlag(value, defaultValue) {
    value := StrLower(Trim(value))
    if value = "true" || value = "1"
        return true
    if value = "false" || value = "0"
        return false
    return defaultValue
}

WriteGuiFlag(key, value) {
    global configPath
    flag := "false"
    if value
        flag := "true"
    IniWrite(flag, configPath, "GUI", key)
}

LoadHelpPreference() {
    global configPath
    legacy := IniRead(configPath, "GUI", "ShowHelp", "")
    value := ParseGuiFlag(IniRead(configPath, "GUI", "SHOWTIP", legacy), true)
    try {
        WriteGuiFlag("SHOWTIP", value)
        if legacy != ""
            IniDelete(configPath, "GUI", "ShowHelp")
    } catch as err {
        MsgBox("說明顯示設定儲存失敗：" err.Message)
    }
    return value
}

LoadTopPreference() {
    global configPath, aot
    aot.Value := ParseGuiFlag(IniRead(configPath, "GUI", "TOP", ""), false)
    ApplyTopPreference()
    try WriteGuiFlag("TOP", aot.Value)
    catch as err
        MsgBox("TOP 設定儲存失敗：" err.Message)
}

ApplyTopPreference() {
    global ui, aot
    if aot.Value
        ui.Opt("+AlwaysOnTop")
    if !aot.Value
        ui.Opt("-AlwaysOnTop")
}

SaveTopPreference(*) {
    global configPath, aot
    ApplyTopPreference()
    try WriteGuiFlag("TOP", aot.Value)
    catch as err
        MsgBox("TOP 設定儲存失敗：" err.Message)
}

ClosePanel(*) {
    global app
    if app.busy
        StopWork()
    if !app.busy
        ExitApp()
}

ShowPanel() {
    global ui, app
    if app.busy || app.selecting {
        StopWork()
        return
    }
    UpdatePositions()
    ui.Show("AutoSize")
}

StopWork() {
    global app, statusText
    app.stop := true
    if app.mode = "mail" {
        SetMailStatus("已要求停止領取。")
        return
    }
    if app.selecting
        return
    statusText.Text := "已要求停止工作。"
}

StopKeyDown(key, vk := 0) {
    if GetKeyState(key, "P")
        return true
    if vk && (DllCall("GetAsyncKeyState", "Int", vk, "Short") & 0x8000)
        return true
    return false
}

PollStopWork() {
    global app
    if app.stop || !(app.busy || app.selecting)
        return
    if !StopKeyDown("Ctrl", 0x11) || !StopKeyDown("Alt", 0x12)
        return
    ; 除了鍵盤 Hook, 同時檢查實際按鍵狀態, 避免遊戲前景時漏接停止鍵.
    if StopKeyDown("0", 0x30) || StopKeyDown("Numpad0", 0x60) || StopKeyDown("NumpadIns")
        StopWork()
}

AddShortcutRow(label, number, key := "", gap := 2) {
    global ui, positionRows
    ui.AddText("xm y+" gap " w108 h20", label)
    ui.AddText("x+0 yp w12 h20", ":")
    ui.AddText("x+0 yp w93 h20", "Ctrl+Alt+" number)
    if key != ""
        positionRows[key] := ui.AddText("x+0 yp w207 h20", "未設定")
}

UpdatePositions() {
    global app, positionText, positionRows
    for key, ctrl in positionRows {
        if key = "mailRegion" {
            ctrl.Text := "未擷取"
            if MailTemplateReady()
                ctrl.Text := "已擷取 (templates/)"
            continue
        }
        ctrl.Text := "未設定"
        if app.points.Has(key)
            ctrl.Text := "已設定(" app.points[key][1] ", " app.points[key][2] ")"
    }
    title := app.title != "" ? app.title "（已儲存）" : "未綁定"
    if app.hwnd && WinExist("ahk_id " app.hwnd)
        title := WinGetTitle("ahk_id " app.hwnd)
    positionText.Text := "綁定視窗：" title "`n程式編號：" ProcessExist()
}

SavePoint(key) {
    global app, statusText
    if app.busy || app.selecting
        return
    try {
        hwnd := WinExist("A")
        if !hwnd || WinGetPID("ahk_id " hwnd) = ProcessExist()
            throw Error("請先點遊戲取得焦點，再將滑鼠移到位置按校準鍵。")
        WinGetClientPos(, , &w, &h, "ahk_id " hwnd)
        MouseGetPos(&x, &y)
        if x < 0 || y < 0 || x >= w || y >= h
            throw Error("滑鼠不在目前遊戲視窗內容範圍內。")
        if key = "arrow" {
            if app.exe != WinGetProcessName("ahk_id " hwnd) || app.width != w || app.height != h {
                app.points.Clear()
                app.mailRegion := []
            }
            app.hwnd := hwnd
            app.width := w
            app.height := h
            app.exe := WinGetProcessName("ahk_id " hwnd)
            app.class := WinGetClass("ahk_id " hwnd)
            app.title := WinGetTitle("ahk_id " hwnd)
        }
        if key != "arrow" && (hwnd != app.hwnd || w != app.width || h != app.height) {
            throw Error("請先在同一遊戲視窗校準兌換箭頭；切換尺寸後需重新校準。")
        }
        app.points[key] := [x, y]
        if key = "mailClick"
            app.mailRegion := DefaultMailRegion(x, y)
        SaveConfig()
        UpdatePositions()
        if key = "mailClick" {
            CaptureDefaultMailTemplate()
            PreviewMailRegion()
            SoundBeep 1200, 100
            return
        }
        statusText.Text := "校準已記錄。程式編號：" ProcessExist()
        ToolTip("v2.1-fork 程式 " ProcessExist() "：已設定 " key "（" x ", " y "）")
        SoundBeep 1200, 100
        SetTimer(() => ToolTip(), -2000)
    } catch as err {
        statusText.Text := err.Message
        MsgBox(err.Message, "校準未完成")
    }
}

ReadQueue() {
    global listBox
    codes := []
    for line in StrSplit(listBox.Value, "`n", "`r") {
        code := Trim(line)
        if code != ""
            codes.Push(code)
    }
    return codes
}

QueueText(codes) {
    result := ""
    for code in codes
        result .= code "`r`n"
    return RTrim(result, "`r`n")
}

CheckGame() {
    global app
    PollStopWork()
    if app.stop
        throw Error("你已停止工作。")
    if !WinActive("ahk_id " app.hwnd)
        throw Error("遊戲失去焦點，工作已停止。")
    WinGetClientPos(, , &w, &h, "ahk_id " app.hwnd)
    if w != app.width || h != app.height
        throw Error("遊戲尺寸改變，工作已停止；請重新校準。")
}

WaitGame(ms) {
    deadline := A_TickCount + ms
    loop {
        CheckGame()
        if A_TickCount >= deadline
            break
        Sleep 30
    }
}

ClickSaved(key) {
    global app
    CheckGame()
    p := app.points[key]
    Click p[1], p[2]
}

Redeem(batch) {
    global app, ui, listBox, statusText, oneButton, allButton, aot, getCodesButton, mailButton
    if app.busy || app.selecting
        return
    for key in ["arrow", "input", "confirm"] {
        if !app.points.Has(key) {
            UpdatePositions()
            MsgBox("請先用 Ctrl+Alt+1／2／3 完成三個位置校準。", "尚未校準")
            return
        }
    }
    codes := ReadQueue()
    if !codes.Length {
        statusText.Text := "兌換碼清單已空，已停止工作。"
        return
    }
    for code in codes {
        if !RegExMatch(code, "^[A-Za-z0-9_-]+$") {
            MsgBox("清單請每行只放一組兌換碼。此行含有其他字元：`n" code)
            return
        }
    }
    app.busy := true
    app.mode := "redeem"
    app.stop := false
    HideMailPreview()
    mailButton.Enabled := false
    listBox.Enabled := false
    oneButton.Enabled := false
    allButton.Enabled := false
    aot.Enabled := false
    getCodesButton.Enabled := false
    savedClipboard := 0
    haveClipboard := false
    ownedClipboard := ""
    current := ""
    attempted := 0
    try {
        savedClipboard := ClipboardAll()
        haveClipboard := true
        BindGame()
        if !aot.Value
            ui.Hide()
        WinActivate "ahk_id " app.hwnd
        if !WinWaitActive("ahk_id " app.hwnd, , 3)
            throw Error("無法切回遊戲。")
        ToolTip("3 秒後開始；Ctrl+Alt+0 停止。")
        WaitGame(3000)
        while codes.Length {
            current := ""
            ; 1. Open the redemption dialog.
            ClickSaved("arrow")
            WaitGame(1000)
            ; 2. Focus the code field.
            ClickSaved("input")
            WaitGame(300)
            ; 3. Copy the first code, then delete it from the visible queue.
            CheckGame()
            A_Clipboard := ""
            A_Clipboard := codes[1]
            if !ClipWait(1)
                throw Error("複製兌換碼失敗；本組尚未從清單移除。")
            ownedClipboard := codes[1]
            CheckGame()
            current := codes.RemoveAt(1)
            listBox.Value := QueueText(codes)
            statusText.Text := "本次取出：" current "；剩餘 " codes.Length " 組。"
            ; 4. Paste one code into the focused field.
            Send "^a"
            WaitGame(150)
            Send "^v"
            WaitGame(500)
            ; 5. Capture dialog signature before confirmation.
            signature := DialogSignature()
            ; 5. Click confirmation.
            ClickSaved("confirm")
            attempted += 1
            ToolTip("已嘗試 " attempted " 組；剩餘 " codes.Length " 組。Ctrl+Alt+0 停止。")
            ; 6. Wait three seconds before the next iteration.
            WaitGame(3000)
            if DialogMatches(signature) {
                Send "{Esc}"
                WaitGame(500)
                if DialogMatches(signature)
                    throw Error("兌換視窗仍未關閉，已停止工作。")
            }
            if !batch
                break
        }
        statusText.Text := "本次已嘗試 " attempted " 組；剩餘 " codes.Length " 組。結果請以遊戲提示為準。"
    } catch as err {
        statusText.Text := err.Message
        if current != ""
            statusText.Text .= "`n最後取出的碼：" current "`n（已移出清單；請確認是否送出，必要時自行加回。）"
    } finally {
        ; Restore only if the clipboard still contains the last value we set.
        try {
            if haveClipboard && ownedClipboard != "" && A_Clipboard = ownedClipboard
                A_Clipboard := savedClipboard
        } catch {
            statusText.Text .= "`n剪貼簿未能還原。"
        }
        app.busy := false
        app.mode := ""
        mailButton.Enabled := true
        listBox.Enabled := true
        oneButton.Enabled := true
        allButton.Enabled := true
        aot.Enabled := true
        getCodesButton.Enabled := true
        ToolTip()
        UpdatePositions()
        ui.Show("AutoSize")
    }
}

; Sample the confirmation button at multiple points.
DialogSignature() {
    global app
    CheckGame()
    p := app.points["confirm"]
    samples := []
    for dx in [-18, -10, 10, 18] {
        for dy in [-5, 0, 5] {
            x := p[1] + dx
            y := p[2] + dy
            if x >= 0 && y >= 0 && x < app.width && y < app.height
                samples.Push([x, y, PixelGetColor(x, y)])
        }
    }
    if samples.Length < 6
        throw Error("確認按鈕太靠近視窗邊緣，無法辨識。")
    return samples
}

DialogMatches(samples) {
    CheckGame()
    matched := 0
    for sample in samples {
        actual := PixelGetColor(sample[1], sample[2])
        expected := sample[3]
        if Abs(((actual >> 16) & 255) - ((expected >> 16) & 255)) <= 20
        && Abs(((actual >> 8) & 255) - ((expected >> 8) & 255)) <= 20
        && Abs((actual & 255) - (expected & 255)) <= 20
            matched += 1
    }
    return matched >= Ceil(samples.Length * 0.75)
}

SaveConfig() {
    global app, configPath
    ; Remove stale coordinates when calibration changes.
    if FileExist(configPath)
        IniDelete(configPath, "Coordinates")
    IniWrite(app.exe, configPath, "Game", "Exe")
    IniWrite(app.class, configPath, "Game", "Class")
    IniWrite(app.title, configPath, "Game", "Title")
    IniWrite(app.width, configPath, "Game", "Width")
    IniWrite(app.height, configPath, "Game", "Height")
    for key, point in app.points {
        IniWrite(point[1], configPath, "Coordinates", key "_X")
        IniWrite(point[2], configPath, "Coordinates", key "_Y")
    }
    if app.mailRegion.Length = 4 {
        for index, key in ["mailRegion_X1", "mailRegion_Y1", "mailRegion_X2", "mailRegion_Y2"]
            IniWrite(app.mailRegion[index], configPath, "Coordinates", key)
    }
}

LoadConfig() {
    global app, configPath, statusText
    if !FileExist(configPath)
        return
    try {
        app.exe := IniRead(configPath, "Game", "Exe", "")
        if app.exe = ""
            return
        app.class := IniRead(configPath, "Game", "Class")
        app.title := IniRead(configPath, "Game", "Title", "")
        app.width := Integer(IniRead(configPath, "Game", "Width"))
        app.height := Integer(IniRead(configPath, "Game", "Height"))
        for key in ["arrow", "input", "confirm", "mailClick"] {
            x := IniRead(configPath, "Coordinates", key "_X", "")
            y := IniRead(configPath, "Coordinates", key "_Y", "")
            if x = "" || y = ""
                continue
            x := Integer(x)
            y := Integer(y)
            if x < 0 || y < 0 || x >= app.width || y >= app.height
                throw Error("INI 座標超出範圍。")
            app.points[key] := [x, y]
        }
        LoadMailRegion()
        try {
            BindGame()
            statusText.Text := "已載入 INI 座標，已綁定遊戲視窗。"
        } catch as err {
            statusText.Text := "已載入 INI 座標。`n" err.Message
        }
    } catch as err {
        app.points.Clear()
        app.mailRegion := []
        statusText.Text := "INI 讀取失敗：" err.Message
    }
}

BindGame() {
    global app
    if app.exe = ""
        throw Error("尚未儲存遊戲視窗資訊。")
    app.hwnd := 0
    matches := []
    preferred := []
    for hwnd in WinGetList("ahk_exe " app.exe) {
        try {
            WinGetClientPos(, , &w, &h, "ahk_id " hwnd)
            if w != app.width || h != app.height
                continue
            if WinGetTitle("ahk_id " hwnd) = ""
                continue
            matches.Push(hwnd)
            if WinGetTitle("ahk_id " hwnd) = app.title
                preferred.Push(hwnd)
        }
    }
    if preferred.Length = 1
        app.hwnd := preferred[1]
    if !app.hwnd && matches.Length = 1
        app.hwnd := matches[1]
    if !app.hwnd && matches.Length > 1
        throw Error("找到多個相同尺寸的遊戲視窗，請只保留一個後重試。座標已保留。")
    if !app.hwnd
        throw Error("找不到相同尺寸的遊戲視窗。請開啟遊戲或確認尺寸後重試。座標已保留。")
    app.class := WinGetClass("ahk_id " app.hwnd)
    app.title := WinGetTitle("ahk_id " app.hwnd)
}

#Include src\GetCodesPage.ahk
#Include src\MailRewards.ahk