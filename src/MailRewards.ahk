; 信件獎勵. 座標以遊戲 Client 為基準.

DefaultMailRegion(x, y) {
    global app
    scale := app.height / 1440
    return [Max(0, x - Round(25 * scale)), Max(0, y - Round(25 * scale)),
        Min(app.width - 1, x + Round(236 * scale)), Min(app.height - 1, y + Round(22 * scale))]
}

ValidMailRegion(region) {
    global app
    if region.Length != 4 || !app.points.Has("mailClick")
        return false
    p := app.points["mailClick"]
    return region[1] >= 0 && region[2] >= 0
        && region[3] < app.width && region[4] < app.height
        && region[1] < region[3] && region[2] < region[4]
        && p[1] >= region[1] && p[1] <= region[3]
        && p[2] >= region[2] && p[2] <= region[4]
}

MailTemplateBinding(region) {
    global app
    p := app.points["mailClick"]
    return app.exe "|" app.width "|" app.height "|" p[1] "|" p[2] "|" region[1] "|" region[2] "|" region[3] "|" region[4]
}

ReadPngSize(path) {
    try {
        file := FileOpen(path, "r")
        header := Buffer(24, 0)
        try bytes := file.RawRead(header, 24)
        finally file.Close()
        if bytes != 24 || NumGet(header, 0, "UInt") != 0x474E5089
            return []
        if NumGet(header, 12, "UInt") != 0x52444849
            return []
        w := 0, h := 0
        loop 4 {
            w := (w << 8) | NumGet(header, 15 + A_Index, "UChar")
            h := (h << 8) | NumGet(header, 19 + A_Index, "UChar")
        }
        return [w, h]
    } catch {
        return []
    }
}

MailTemplateReady() {
    global app, configPath, mailTemplatePath
    r := app.mailRegion
    if !ValidMailRegion(r) || !FileExist(mailTemplatePath)
        return false
    if IniRead(configPath, "MailTemplate", "Binding", "") != MailTemplateBinding(r)
        return false
    size := ReadPngSize(mailTemplatePath)
    return size.Length = 2 && size[1] = r[3] - r[1] + 1 && size[2] = r[4] - r[2] + 1
}

LoadMailRegion() {
    global app, configPath
    if !app.points.Has("mailClick")
        return
    region := []
    try {
        for key in ["mailRegion_X1", "mailRegion_Y1", "mailRegion_X2", "mailRegion_Y2"]
            region.Push(Integer(IniRead(configPath, "Coordinates", key)))
        if ValidMailRegion(region) {
            app.mailRegion := region
            return
        }
    }
    app.mailRegion := DefaultMailRegion(app.points["mailClick"][1], app.points["mailClick"][2])
}

; 四條不攔截滑鼠的紅色邊框, 不改變遊戲焦點.
DrawMailBorder(x1, y1, x2, y2) {
    global mailPreview
    if !mailPreview.Length {
        loop 4 {
            edge := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20 +E0x08000000 -DPIScale")
            edge.BackColor := "FF3333"
            mailPreview.Push(edge)
        }
    }
    w := Max(3, x2 - x1 + 1)
    h := Max(3, y2 - y1 + 1)
    for index, rect in [[x1, y1, w, 3], [x1, y2 - 2, w, 3],
        [x1, y1, 3, h], [x2 - 2, y1, 3, h]] {
        mailPreview[index].Show("NA x" rect[1] " y" rect[2] " w" rect[3] " h" rect[4])
    }
}

HideMailPreview(*) {
    global mailPreview
    SetTimer(HideMailPreview, 0)
    for edge in mailPreview
        edge.Destroy()
    mailPreview := []
}

PreviewMailRegion() {
    global app
    HideMailPreview()
    if !ValidMailRegion(app.mailRegion)
        return
    WinGetClientPos(&x, &y,,, "ahk_id " app.hwnd)
    r := app.mailRegion
    DrawMailBorder(x + r[1], y + r[2], x + r[3], y + r[4])
    SetTimer(HideMailPreview, -3000)
}

CaptureDefaultMailTemplate() {
    global app, configPath
    app.selecting := true
    app.stop := false
    try {
        ToolTip()
        HideMailPreview()
        ; 重設定位後不再沿用先前的樣板.
        IniWrite("", configPath, "MailTemplate", "Binding")
        WaitGame(100)
        WinGetClientPos(&gx, &gy, &gw, &gh, "ahk_id " app.hwnd)
        CaptureMailTemplate(app.mailRegion, gx, gy, gw, gh)
    } finally {
        app.selecting := false
        UpdatePositions()
    }
}

CaptureMailTemplate(region, gx, gy, gw, gh) {
    global app, configPath, templateDir, mailTemplatePath
    if !ValidMailRegion(region)
        throw Error("辨識範圍無效，請重新定位。")
    regionW := region[3] - region[1] + 1
    regionH := region[4] - region[2] + 1
    if regionW < 20 || regionH < 8 || regionW > gw * 0.32 || regionH > gh * 0.08
        throw Error("請只框選完整信件標題，不要框選整封信件或其他區域。")
    CheckGame()
    WinGetClientPos(&cx, &cy, &cw, &ch, "ahk_id " app.hwnd)
    if cx != gx || cy != gy || cw != gw || ch != gh
        throw Error("遊戲視窗位置或尺寸已改變，請重新選取。")
    CheckMailPanel(region)
    DirCreate(templateDir)
    capturePath := templateDir "\mail-title.capture.png"
    try {
        if FileExist(capturePath)
            FileDelete(capturePath)
        CaptureScreenPng(gx + region[1], gy + region[2], regionW, regionH, capturePath)
        size := ReadPngSize(capturePath)
        if size.Length != 2 || size[1] != regionW || size[2] != regionH
            throw Error("擷取圖片尺寸不符，未儲存樣板。")
        CheckGame()
        WinGetClientPos(&cx, &cy, &cw, &ch, "ahk_id " app.hwnd)
        if cx != gx || cy != gy || cw != gw || ch != gh
            throw Error("遊戲視窗位置或尺寸已改變，請重新選取。")
        ; 先清除舊綁定, 確保任何寫入失敗都不會使用錯誤的樣板.
        IniWrite("", configPath, "MailTemplate", "Binding")
        FileMove(capturePath, mailTemplatePath, 1)
        app.mailRegion := region
        SaveConfig()
        IniWrite(MailTemplateBinding(region), configPath, "MailTemplate", "Binding")
    } finally {
        if FileExist(capturePath)
            try FileDelete(capturePath)
    }
}

SelectMailRegion() {
    global app
    if app.busy || app.selecting
        return
    if !app.points.Has("mailClick") || !WinActive("ahk_id " app.hwnd) {
        ToolTip("請先切至遊戲, 使用 Ctrl+Alt+4 定位「兌」字。")
        SetTimer(() => ToolTip(), -2500)
        return
    }
    app.selecting := true
    app.stop := false
    overlay := 0
    selected := []
    errorMessage := ""
    HideMailPreview()
    CoordMode "Mouse", "Screen"
    CoordMode "ToolTip", "Screen"
    try {
        WinGetClientPos(&gx, &gy, &gw, &gh, "ahk_id " app.hwnd)
        if gw != app.width || gh != app.height
            throw Error("遊戲尺寸已改變，請重新定位。")
        overlay := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale")
        overlay.BackColor := "000000"
        overlay.Show("x" gx " y" gy " w" gw " h" gh)
        WinSetTransparent(65, "ahk_id " overlay.Hwnd)
        ToolTip("只框選第一封黑底「兌換碼獎勵通知」完整標題，勿包含寶箱、紅點或時間。`n放開左鍵即擷取，Esc 取消。", gx + Round(gw * 0.55), gy + 20)
        deadline := A_TickCount + 30000
        while !GetKeyState("LButton", "P") {
            PollStopWork()
            if app.stop || GetKeyState("Esc", "P") || A_TickCount >= deadline || !WinActive("ahk_id " overlay.Hwnd)
                return
            Sleep 15
        }
        MouseGetPos(&sx, &sy)
        sx := Max(gx, Min(gx + gw - 1, sx))
        sy := Max(gy, Min(gy + gh - 1, sy))
        ToolTip()
        loop {
            PollStopWork()
            if app.stop || GetKeyState("Esc", "P") || A_TickCount >= deadline || !WinActive("ahk_id " overlay.Hwnd)
                return
            MouseGetPos(&ex, &ey)
            ex := Max(gx, Min(gx + gw - 1, ex))
            ey := Max(gy, Min(gy + gh - 1, ey))
            x1 := Min(sx, ex), y1 := Min(sy, ey)
            x2 := Max(sx, ex), y2 := Max(sy, ey)
            DrawMailBorder(x1, y1, x2, y2)
            if !GetKeyState("LButton", "P")
                break
            Sleep 25
        }
        selected := [x1 - gx, y1 - gy, x2 - gx, y2 - gy]
        if !ValidMailRegion(selected) {
            selected := []
            throw Error("範圍必須包含 Ctrl+Alt+4 設定的點擊座標。請只框選完整的「兌換碼獎勵通知」標題。")
        }
        WinGetClientPos(&cx, &cy, &cw, &ch, "ahk_id " app.hwnd)
        if cx != gx || cy != gy || cw != gw || ch != gh {
            selected := []
            throw Error("遊戲視窗位置或尺寸已改變，請重新選取。")
        }
        regionW := selected[3] - selected[1] + 1
        regionH := selected[4] - selected[2] + 1
        if regionW < 20 || regionH < 8 || regionW > gw * 0.32 || regionH > gh * 0.08
            throw Error("請只框選完整信件標題，不要框選整封信件或其他區域。")
        ; 先移除所有遮罩、紅框和提示, 再等畫面更新後截取遊戲.
        ToolTip()
        HideMailPreview()
        overlay.Destroy()
        overlay := 0
        WinActivate("ahk_id " app.hwnd)
        if !WinWaitActive("ahk_id " app.hwnd,, 2)
            throw Error("無法切回遊戲，未擷取樣板。")
        WaitGame(100)
        CaptureMailTemplate(selected, gx, gy, gw, gh)
        UpdatePositions()
        SoundBeep 1200, 100
        ToolTip("已擷取 (templates/)", gx + Round(gw * 0.55), gy + 20)
        SetTimer(() => ToolTip(), -1800)
    } catch as err {
        selected := []
        errorMessage := err.Message
    } finally {
        if selected.Length != 4
            ToolTip()
        HideMailPreview()
        restoreFocus := IsObject(overlay) && WinActive("ahk_id " overlay.Hwnd)
        if IsObject(overlay)
            overlay.Destroy()
        app.selecting := false
        CoordMode "Mouse", "Client"
        if restoreFocus && app.hwnd && WinExist("ahk_id " app.hwnd)
            WinActivate("ahk_id " app.hwnd)
        UpdatePositions()
    }
    ; 所有置頂遮罩與紅框都已移除, 再顯示錯誤訊息.
    if errorMessage != ""
        MsgBox(errorMessage, "範圍設定未完成", 4096)
}

ToggleHelp(*) {
    global showHelp, configPath
    showHelp := !showHelp
    ApplyHelpPreference()
    try WriteGuiFlag("SHOWTIP", showHelp)
    catch as err
        MsgBox("說明顯示設定儲存失敗：" err.Message)
}

ApplyHelpPreference(resize := true) {
    global showHelp, helpButton, codeHelp, mailHelp, helpText
    codeHelp.Visible := showHelp
    mailHelp.Visible := showHelp
    helpText.Visible := showHelp
    if showHelp
        helpButton.Text := "隱藏說明"
    if !showHelp
        helpButton.Text := "顯示說明"
    LayoutMailPanel(resize)
}

LayoutMailPanel(resize := true) {
    global ui, showHelp, codeHelpH, panelRows, mailHelp, mailHelpY, mailHelpH, mailStatus, mailStatusH, helpText
    shift := 0
    if !showHelp
        shift := codeHelpH
    for row in panelRows {
        if row[1].Hwnd = mailStatus.Hwnd || row[1].Hwnd = helpText.Hwnd
            continue
        MoveControlY(row[1], row[2] - shift)
    }
    y := mailHelpY - shift
    if showHelp
        y += mailHelpH + 8
    MoveControlY(mailStatus, y)
    if mailStatus.Visible
        y += mailStatusH + 6
    MoveControlY(helpText, y)
    if resize && WinExist("ahk_id " ui.Hwnd) && (WinGetStyle("ahk_id " ui.Hwnd) & 0x10000000) {
        ui.Show("AutoSize NA")
        ; 清除控制項移動後的殘影, 重新繪製背景與所有子控制項.
        DllCall("user32\RedrawWindow", "Ptr", ui.Hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x185)
    }
}

MoveControlY(ctrl, y) {
    ctrl.GetPos(, &currentY)
    if currentY != y
        ctrl.Move(, y)
}

SetMailStatus(message) {
    global app, mailStatus
    layoutChanged := (message != "") != mailStatus.Visible
    if message = "" {
        mailStatus.Visible := false
        mailStatus.Text := ""
    }
    if message != "" {
        mailStatus.Text := message "`n`n本次已領取信件：" app.mailReceiveCount " 封"
        mailStatus.Visible := true
    }
    if layoutChanged
        LayoutMailPanel()
}

; 使用 Windows 內建 GDI/GDI+ 擷取 PNG, 不需額外安裝套件.
CaptureScreenPng(x, y, w, h, path) {
    screenDC := DllCall("user32\GetDC", "Ptr", 0, "Ptr")
    if !screenDC
        throw Error("無法取得螢幕畫面。")
    memDC := 0, bitmap := 0, previous := 0
    try {
        memDC := DllCall("gdi32\CreateCompatibleDC", "Ptr", screenDC, "Ptr")
        bitmap := DllCall("gdi32\CreateCompatibleBitmap", "Ptr", screenDC, "Int", w, "Int", h, "Ptr")
        if !memDC || !bitmap
            throw Error("無法建立截圖緩衝區。")
        previous := DllCall("gdi32\SelectObject", "Ptr", memDC, "Ptr", bitmap, "Ptr")
        if !previous || previous = -1
            throw Error("無法選取截圖緩衝區。")
        if !DllCall("gdi32\BitBlt", "Ptr", memDC, "Int", 0, "Int", 0, "Int", w, "Int", h,
            "Ptr", screenDC, "Int", x, "Int", y, "UInt", 0x40CC0020, "Int")
            throw Error("螢幕截圖失敗。")
        if !CaptureHasContrast(memDC, w, h)
            throw Error("擷取畫面沒有足夠文字對比，請確認遊戲畫面可見。")
        DllCall("gdi32\SelectObject", "Ptr", memDC, "Ptr", previous, "Ptr")
        previous := 0
        SaveBitmapPng(bitmap, path)
    } finally {
        if previous && previous != -1
            DllCall("gdi32\SelectObject", "Ptr", memDC, "Ptr", previous, "Ptr")
        if bitmap
            DllCall("gdi32\DeleteObject", "Ptr", bitmap)
        if memDC
            DllCall("gdi32\DeleteDC", "Ptr", memDC)
        DllCall("user32\ReleaseDC", "Ptr", 0, "Ptr", screenDC)
    }
}

; 排除全黑、全白或其他幾乎沒有文字對比的截圖.
CaptureHasContrast(dc, w, h) {
    low := 255, high := 0
    stride := Max(1, Floor(h / 18))
    yy := 0
    while yy < h {
        xx := 0
        while xx < w {
            pixel := DllCall("gdi32\GetPixel", "Ptr", dc, "Int", xx, "Int", yy, "UInt")
            if pixel != 0xFFFFFFFF {
                level := ((pixel & 255) + ((pixel >> 8) & 255) + ((pixel >> 16) & 255)) / 3
                low := Min(low, level), high := Max(high, level)
                if high - low >= 70
                    return true
            }
            xx += stride
        }
        yy += stride
    }
    return false
}

SaveBitmapPng(bitmap, path) {
    inputSize := 16
    if A_PtrSize = 8
        inputSize := 24
    startup := Buffer(inputSize, 0)
    NumPut("UInt", 1, startup)
    ; 保持 DLL 載入直到 GDI+ 關閉, 避免 AHK 自動卸載 DLL 時崩潰.
    module := DllCall("kernel32\LoadLibraryW", "WStr", "gdiplus.dll", "Ptr")
    if !module
        throw Error("無法載入 GDI+。")
    token := 0, image := 0
    try {
        if DllCall("gdiplus\GdiplusStartup", "UPtr*", &token, "Ptr", startup.Ptr, "Ptr", 0, "UInt")
            throw Error("GDI+ 初始化失敗。")
        if DllCall("gdiplus\GdipCreateBitmapFromHBITMAP", "Ptr", bitmap, "Ptr", 0, "Ptr*", &image, "UInt")
            throw Error("無法轉換截圖。")
        encoder := Buffer(16, 0)
        if DllCall("ole32\CLSIDFromString", "WStr", "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "Ptr", encoder.Ptr, "Int")
            throw Error("無法取得 PNG 編碼器。")
        if DllCall("gdiplus\GdipSaveImageToFile", "Ptr", image, "WStr", path, "Ptr", encoder.Ptr, "Ptr", 0, "UInt")
            throw Error("PNG 樣板儲存失敗。")
    } finally {
        if image
            DllCall("gdiplus\GdipDisposeImage", "Ptr", image)
        if token
            DllCall("gdiplus\GdiplusShutdown", "UPtr", token)
        DllCall("kernel32\FreeLibrary", "Ptr", module)
    }
}

MailSearchRegion() {
    global app
    r := app.mailRegion
    pad := Max(2, Round(6 * app.height / 1440))
    return [Max(0, r[1] - pad), Max(0, r[2] - pad),
        Min(app.width - 1, r[3] + pad), Min(app.height - 1, r[4] + pad)]
}

; TOP 視窗如果遮擋辨識區, ImageSearch 會讀到助手而非遊戲.
MailRectsOverlap(x, y, w, h, left, top, right, bottom) {
    return x < right && x + w > left && y < bottom && y + h > top
}

MailPanelBlocks(x, y, w, h, region := []) {
    global app
    WinGetClientPos(&gx, &gy,,, "ahk_id " app.hwnd)
    if !region.Length
        region := MailSearchRegion()
    return MailRectsOverlap(x, y, w, h, gx + region[1], gy + region[2], gx + region[3] + 1, gy + region[4] + 1)
}

CheckMailPanel(region) {
    global ui, aot
    if !aot.Value || !(WinGetStyle("ahk_id " ui.Hwnd) & 0x10000000)
        return
    WinGetPos(&x, &y, &w, &h, "ahk_id " ui.Hwnd)
    if MailPanelBlocks(x, y, w, h, region)
        throw Error("TOP 視窗擋住信件辨識區，請移開助手後再試。")
}

PositionMailPanel() {
    global app, ui
    WinGetPos(&x, &y, &w, &h, "ahk_id " ui.Hwnd)
    if !MailPanelBlocks(x, y, w, h)
        return []
    WinGetClientPos(&gx, &gy, &gw, &gh, "ahk_id " app.hwnd)
    ; 優先使用未被遊戲佔用的螢幕, 保留 TOP, 工作完成後還原位置.
    loop MonitorGetCount() {
        MonitorGetWorkArea(A_Index, &l, &t, &r, &b)
        nx := l + 12, ny := t + 12
        if nx + w > r || ny + h > b
            continue
        if !MailRectsOverlap(nx, ny, w, h, gx, gy, gx + gw, gy + gh) {
            WinMove(nx, ny,,, "ahk_id " ui.Hwnd)
            return [x, y]
        }
    }
    ; 單螢幕時, 嘗試同一螢幕內不覆蓋辨識區的位置.
    loop MonitorGetCount() {
        MonitorGetWorkArea(A_Index, &l, &t, &r, &b)
        if w + 24 > r - l || h + 24 > b - t
            continue
        for nx in [r - w - 12, l + 12] {
            for ny in [Round((t + b - h) / 2), t + 12, b - h - 12] {
                if !MailPanelBlocks(nx, ny, w, h) {
                    WinMove(nx, ny,,, "ahk_id " ui.Hwnd)
                    return [x, y]
                }
            }
        }
    }
    throw Error("TOP 視窗擋住辨識區，請移開助手或取消 TOP 後再試。")
}

MailFirstTitle() {
    global app, mailTemplatePath
    CheckGame()
    region := MailSearchRegion()
    CheckMailPanel(region)
    ; 使用同一解析度下擷取的單一圖片, 允許數像素的細微位移.
    return ImageSearch(&mx, &my, region[1], region[2], region[3], region[4], "*55 " mailTemplatePath)
}

MailStep(step) {
    global app
    CheckGame()
    WinGetClientPos(&gx, &gy, &gw, &gh, "ahk_id " app.hwnd)
    CoordMode "ToolTip", "Screen"
    ; 固定顯示在遊戲右上區域, 避免遮擋左側信件標題.
    ToolTip(step "`n本次已領取信件：" app.mailReceiveCount " 封`nCtrl+Alt+0 停止工作",
        gx + Round(gw * 0.65), gy + Round(gh * 0.12))
}

ReceiveMailRewards() {
    global app, ui, listBox, oneButton, allButton, aot, getCodesButton, mailButton
    if app.busy || app.selecting
        return
    if !ValidMailRegion(app.mailRegion) {
        MsgBox("請在信箱第一封兌換碼獎勵通知的「兌」字定位 Ctrl+Alt+4。", "尚未校準")
        return
    }
    try {
        if !MailTemplateReady()
            throw Error("尚未擷取信件標題樣板，請先用 Ctrl+Alt+5 框選。")
        BindGame()
    } catch as err {
        SetMailStatus(err.Message)
        return
    }
    app.busy := true
    app.mode := "mail"
    app.stop := false
    for ctrl in [listBox, oneButton, allButton, aot, getCodesButton, mailButton]
        ctrl.Enabled := false
    SetMailStatus("正在領取兌換碼獎勵...")
    HideMailPreview()
    originalPanelPos := []
    try {
        CoordMode "Mouse", "Client"
        CoordMode "Pixel", "Client"
        ; TOP 勾選時保持助手可見, 只在遮擋辨識區時暫時移開.
        if aot.Value
            originalPanelPos := PositionMailPanel()
        if !aot.Value
            ui.Hide()
        WinActivate("ahk_id " app.hwnd)
        if !WinWaitActive("ahk_id " app.hwnd,, 3)
            throw Error("無法切回遊戲。")
        MailStep("準備領取信件獎勵...")
        WaitGame(800)
        loop {
            MailStep("[1/5] 辨識第一封信件標題...")
            ; 不點擊任何未辨識的信件. 第一封必須是黑底選取狀態.
            if !MailFirstTitle() {
                SetMailStatus("已遇非兌換碼信件或第一封標題辨識失敗。")
                break
            }
            ; 僅點擊 INI 記錄的定位點, 不再移動到其他位置.
            MailStep("[2/5] 點擊第一封信件...")
            ClickSaved("mailClick")
            WaitGame(350)
            if !MailFirstTitle() {
                SetMailStatus("點擊後第一封標題辨識失敗，停止領取。")
                break
            }
            ; 依序領取, 關閉獎勵畫面, 刪除. 不再辨識獎勵畫面.
            MailStep("[3/5] 按 Space 領取獎勵，等待 1500 ms...")
            Send "{Space}"
            WaitGame(1500)
            MailStep("[4/5] 按 Space 關閉獎勵畫面，等待 500 ms...")
            Send "{Space}"
            WaitGame(500)
            ; 刪除前仍須確認第一封是兌換碼信件, 避免操作其他信件.
            if !MailFirstTitle()
                throw Error("未確認回到兌換碼信件，停止領取。未執行刪除。")
            MailStep("[5/5] 按 X 刪除信件，等待 500 ms...")
            Send "x"
            WaitGame(500)
            ; 以完成一輪操作計數, 不再使用獎勵頁面樣板.
            app.mailReceiveCount += 1
            SetMailStatus("正在領取兌換碼獎勵...")
        }
    } catch as err {
        SetMailStatus(err.Message)
    } finally {
        app.busy := false
        app.mode := ""
        for ctrl in [listBox, oneButton, allButton, aot, getCodesButton, mailButton]
            ctrl.Enabled := true
        ToolTip()
        ui.Show("AutoSize")
        if originalPanelPos.Length = 2
            WinMove(originalPanelPos[1], originalPanelPos[2],,, "ahk_id " ui.Hwnd)
    }
}
