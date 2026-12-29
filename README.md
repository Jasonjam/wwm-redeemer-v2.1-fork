# 燕雲兌換碼助手 v2.1-fork

## 下載與使用

1. [下載專案 ZIP](https://jasonjam.github.io/wwm-redeemer-v2.1-fork/download/) 並解壓縮。
2. 開啟解壓縮後的資料夾，執行 `build.bat`。
3. 編譯完成後，執行 `Yanyun_Redeemer.exe`。

## 座標定位說明

### 兌換碼定位

![兌換碼座標定位示意圖](assets/coord-guide.jpg)
定位1: 對準箭頭。  
定位2: 對準輸入框的右側。  
定位3: 對準"認"字的右半邊。

### 信件獎勵定位

![信件獎勵座標定位示意圖](assets/mail-guide.jpg)
定位4: 對準"兌"字。  
定位5: 如果無法辨認，再來定位5，正常會由定位4自動產生。

## 額外說明

### 原作者

- Threads：[@whiteskycat20210228](https://www.threads.com/@whiteskycat20210228/post/DgCPJJKDzCt?xmt=AQG04ToilKbMom3SAlhueP4cROBHmRwPn7-i0P9-7YQn-lZ6)

感謝原作者，這是基於原作者 [燕雲兌換碼助手 v2.1] 的二次修改。

## v2.1-fork 修改內容

- 啟動時自動要求管理員權限。
- 新增 TOP 視窗置頂功能。
- 改由 INI 儲存座標，往後開啟無需再重新定位。
- 調整"重複兌換序號"後的對應動作。
- 新增取得兌換碼頁面，[codes.yar.gg](https://codes.yar.gg/) 網站。
- 調整視窗尺寸、按鈕排列。
- 新增 build.bat 及 EXE 編譯配置 (免裝AHK)。
- 新增自動領取信件獎勵功能。
