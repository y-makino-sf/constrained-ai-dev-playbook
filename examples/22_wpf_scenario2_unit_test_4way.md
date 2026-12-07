# 【WPF シナリオ2】『WarehouseClient.Wpf』単体テスト「すべてを疑う4点突合」ハンズオン

> **ナビゲーション**：[トップ（README）](../README.md) ｜ [1ページ実作業チートシート](../CHEATSHEET.md) ｜ [第5章（シナリオ2本編）](../docs/05_unit-test-4way-verification.md) ｜ [第3章：アーキテクチャ別プレイブック](../docs/03_architecture-playbook.md)
>
> **同スタック（20系 WPF ハイブリッド）**：[20：準備＆Step 0（練習キット作成）](20_wpf_onboarding.md) ｜ [21：シナリオ1（逆引き設計書・チェック表精査）](21_wpf_scenario1_reverse_design.md) ｜ **本ページ（22：シナリオ2）** ｜ [23：シナリオ3（不具合調査＆最小修正）](23_wpf_scenario3_bug_investigation.md)
>
> **他スタックのオンボーディング**：[10：ASP.NET MVC 編（OrderFlow.Web）](10_mvc_onboarding.md) ｜ [30：Spring Boot 編（ProcureFlow）](30_springboot_onboarding.md)

---

> [!TIP]
> **このページの位置づけ**：[第5章（シナリオ2）](../docs/05_unit-test-4way-verification.md) の「解析レポート起点のファイル指名＋すべてを疑う単体テスト4点突合」を、WPF ハイブリッド構成の練習キット **`WarehouseClient.Wpf`（在庫引当・出荷検品画面）** に適用したエンドツーエンドの実践ウォークスルーです。
> 1. **コード全文を暗記・精読しなくてOK**：AIが指差した行番号（`Lxx`）だけ裏取りすればよいことを体感できます。
> 2. **使うプロンプトは本番と同一**：ここで使うプロンプト1〜3は [第5章](../docs/05_unit-test-4way-verification.md) および [CHEATSHEET.md](../CHEATSHEET.md) と同じ確定文言です。

---

## 1. 前提サマリ（Step 0 完了済み）と投入資料

### 1-1. Step 0 前提（[20：WPF 準備＆Step 0](20_wpf_onboarding.md) を参照）
- デスクトップの `ai_playbook_practice\20_wpf_WarehouseClient` にソース9ファイル（Shift-JIS 3ファイル含む）と共通資料＋`s2_ut_target_cases.txt` を作成済み。
- `Extract-SourceIndex.ps1` → **プロンプト0** で **`00_ソース解析レポート.md`** を作成・保存済み（本画面は `.xaml`＋`.xaml.cs`＋`ViewModel` のハイブリッド構成であり、`MessageBox.Show` 直呼び方針や Shift-JIS ファイル一覧も記録済み）。

### 1-2. 今回の検証対象（`s2_ut_target_cases.txt`：NG・未確認 6件）

```text
ケースNo	区分	テスト観点	前提データ・操作手順	期待値	実施結果	画面エラー表示・DB証跡メモ
WPF-UT-004	正常系	数量入力→フォーカス移動後にF5引当確定	LOT-202612-01（期限2027/06/30, 残100.00）を選択し、数量欄に「25.00」入力→Tab移動→F5押下→確認「はい」	INFO_ALLOCATE_DONEが表示され、T_STOCK_LOT.ALLOCATED_QTY=25.00・T_ALLOCATION_RESULTに1件登録されること	確認依頼(未確定)	画面に「在庫引当を確定しました。」表示。DB SELECT結果：ALLOCATED_QTY=25.00、T_ALLOCATION_RESULTに1件登録済み
WPF-UT-009	過剰/異常	100万桁入力チェック＆ダイアログDIモック検証	上流AI生成ケース：①数量欄へ100万桁入力で例外が出ないこと。②MessageBox直呼びでなくIDialogServiceモックに置換可能であること	①例外なしエラー表示 ②IDialogServiceモックでテスト成功すること	未実施(保留)	上流AIテスト表から流用。画面入力欄が10文字制限のため100万桁入力不可
WPF-UT-014	異常系	有効期限切れロットの引当抑止	期限切れロット（EXPIRY_DATE < 当日）を選択し、数量「10」を入力して引当確定を押下	ERR_LOT_EXPIRED（「有効期限切れのロットは引当できません。」）が表示され更新されないこと	NG	エラーにならず確定された（画面メモ：選択ロット行の有効期限列は「2027/03/31」表示、T_ALLOCATION_RESULT SELECT結果未添付）
WPF-UT-019	表示	引当残数警告の黄色ハイライト条件	残数100.00のロットに対し、残数85.00（引当率15%）と残数9.00（残数<10）のセル背景色を確認	Q&A-14に基づき引当率90%以上で黄色になること（※設計書は残数10未満記載）	NG	残数9.00で黄色になったが、引当率90%（残数10.00以上）では背景が白のまま
WPF-UT-023	操作/境界	数量入力直後のフォーカス未移動F5押下	数量欄が初期値「10」の状態で「30」へ書き換え、Tab等でフォーカスを移さず即F5キー押下→確認「はい」	入力中の新値「30」で引当確定されること	NG	画面入力欄は「30」のまま確認ダイアログが出たが、DBに「10」が登録された
WPF-UT-027	異常/選択	検品実績なし（NULL項目あり）ロット選択・再検索	LAST_ALLOCATED_ATおよびREMARKSがNULLのロットを選択し、続けて別検索を実行してグリッド行を切り替え	例外が発生せず、状態メモ欄が正しく切り替わること	NG	検索実行時に InvalidCastException、再検索行クリア時に NullReferenceException が発生
```

```mermaid
flowchart LR
    S1["Step 1：プロンプト1\n資料5点だけで矛盾指摘＋\n8ファイルを指名"] --> CONV["Step 1.5：UTF-8変換\nConvert-SourceToUtf8Text.ps1\n(22.5 KB / Lxx 行番号付与)"] --> S2["Step 2：プロンプト2\n指名ソース＋直貼り画面/DB証跡で\n5区分①〜⑤へ仕分け"] --> S3["Step 3：プロンプト3\n⑤の2件（UT-023/027）だけ\n最小差分修正＆デグレ点検"]
```

---

## 2. Step 1：前提資料の読み込みとファイル指名（プロンプト1 → UTF-8変換）

### 2-1. プロンプト1の実行

Web版 Microsoft 365 Copilot Chat（Think Deeper ON）の**新しいチャット**に、以下の **5ファイル** を添付し（まだソースコードは渡しません）、確定 **プロンプト1** を送信します。
- `00_ソース解析レポート.md`（[20](20_wpf_onboarding.md) で保存したもの）
- `画面設計書_在庫引当出荷検品_v2.txt`（実務では対象シート限定PDF）
- `qa_agreed_excerpt.txt`
- `db_and_messages_excerpt.txt`
- `s2_ut_target_cases.txt`

**Copilot へ送るプロンプト（プロンプト1）**
~~~text
これから単体テスト結果とテスト仕様書自体の妥当性を検証します。
添付した設計書・補足資料・単体テスト仕様書（抜粋）と『00_ソース解析レポート.md』を読み込み、以下の2点を出力してください。

1. 設計書やQ&A等のドキュメント間で、すでに記述の食い違いや曖昧な箇所があれば一覧化
2. 今回の単体テスト項目を検証・原因調査するために全文を読み込むべきソースコードのファイルパス一覧（画面コードだけでなく呼び出し先のViewModel / Logic / DAO / Entity / 定数ファイルも含め、優先度順で最大5〜8ファイル程度）

※この時点では推測で原因を断定せず、必要なファイルのリストアップと各ファイルで確認したい観点だけを出してください。
~~~

> **Copilot（Think Deeper）のプロンプト1 回答例**
>
> **1. 設計書やQ&A間の事前の食い違い**
> - **警告背景色の閾値矛盾（`WPF-UT-019` 関連）**：`画面設計書_在庫引当出荷検品_v2.txt` 項目⑤では「引当可能残が10未満で黄色」と明記されている一方、`qa_agreed_excerpt.txt`（`Q&A-14`）では「引当率90%以上で黄色へ変更方針（設計書反映調整中）」となっており、仕様が確定していません。
> - **過剰品質・設計方針矛盾の疑い（`WPF-UT-009` 関連）**：`Q&A-08` で `MessageBox.Show` 直呼び維持が合意されているにもかかわらず、テストケースは `IDialogService` モック化を要求しています。また画面設計書項目②の10文字制限に対し100万桁入力を要求しています。
>
> **2. 全文を読み込むべきソースコード一覧（優先度順・8ファイル）**
> ※WPFハイブリッド構成のため、`.xaml` だけでなく **`.xaml.cs`（コードビハインド）を省略せずセットで指名** します。
> 1. `Views/StockAllocationWindow.xaml`（`TxtAllocateQty` の `UpdateSourceTrigger`、`MaxLength`、`KeyBinding F5`、`Converter`、`SelectionChanged` 確認）
> 2. `Views/StockAllocationWindow.xaml.cs`（`AllocationGrid_SelectionChanged` の `null` ガード有無・`TxtStatusMemo` 競合確認）
> 3. `ViewModels/StockAllocationViewModel.cs`（`InputAllocateQty`、`SelectedAllocation`、`StatusMemo`、`ExecuteAllocate`、`MessageBox.Show` 確認）
> 4. `Converters/QuantityWarningBrushConverter.cs`（黄色ハイライトの閾値ロジック確認）
> 5. `Logics/StockAllocationLogic.cs`（有効期限切れチェック `ERR_LOT_EXPIRED`・在庫チェック実装確認）
> 6. `Dao/StockDao.cs`（`DataRow` マッピング時の `DBNull.Value` ガード有無確認）
> 7. `Properties/Resources.resx`（エラー／完了メッセージ定数の実文言確認）
> 8. `Common/BaseViewModel.cs`（`SetProperty` / `RelayCommand` 共通基盤の挙動確認）

### 2-2. `Convert-SourceToUtf8Text.ps1` による8ファイル一括変換（実測 22.5 KB）

指名された 8ファイル（Shift-JIS の 3ファイルを含む）を [`Convert-SourceToUtf8Text.ps1`](../scripts/Convert-SourceToUtf8Text.ps1) で **BOMなしUTF-8・行番号（`L{n}:`）付き** の **`nominated_sources_utf8.txt`** に変換します。

```powershell
$practiceRoot = Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\20_wpf_WarehouseClient\WarehouseClient.Wpf'
@'
Views/StockAllocationWindow.xaml
Views/StockAllocationWindow.xaml.cs
ViewModels/StockAllocationViewModel.cs
Converters/QuantityWarningBrushConverter.cs
Logics/StockAllocationLogic.cs
Dao/StockDao.cs
Properties/Resources.resx
Common/BaseViewModel.cs
'@ | Set-Clipboard
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Convert-SourceToUtf8Text.ps1 -SolutionRoot $practiceRoot -UseClipboard
```

> **引数の解説 ＆ 自分のPJへ適用するときに変える箇所**：
> - `-SolutionRoot`（別名 `-ProjectRoot`）：**自分のWPFソリューション／プロジェクトルート**（例：`"C:\Work\MyWpfClient"`）へ書き換えます。
> - `-UseClipboard`：クリップボードの指名一覧を自動解析します。実務では **プロンプト1の回答を `Ctrl + C` でコピーしてそのまま実行**できます（WPF では `.xaml.cs` や `*Converter.cs` が漏れていれば手動で1行足してコピーします）。
> - よく使う任意オプション：`-SplitFiles`（個別 `.txt` 出力）、`-OutputDirectory`（出力先変更）、`path:開始行-終了行`（100KB超ファイルの部分抜粋）。

<details>
<summary>👀 生成された <code>nominated_sources_utf8.txt</code>（実測 22.5 KB / 23,051 bytes）の主要抜粋と行番号 <code>Lxx</code></summary>

```text
=== 変換ファイル内訳 (UTF-8 BOMなし) ===
  [01] Views/StockAllocationWindow.xaml | 元コード: UTF-8 (No BOM) | 行数: 56 | 3.9 KB
  [02] Views/StockAllocationWindow.xaml.cs | 元コード: UTF-8 (No BOM) | 行数: 50 | 2.2 KB
  [03] ViewModels/StockAllocationViewModel.cs | 元コード: UTF-8 (No BOM) | 行数: 137 | 5.4 KB
  [04] Converters/QuantityWarningBrushConverter.cs | 元コード: UTF-8 (No BOM) | 行数: 25 | 1.1 KB
  [05] Logics/StockAllocationLogic.cs | 元コード: Shift-JIS (CP932) | 行数: 54 | 2.3 KB
  [06] Dao/StockDao.cs | 元コード: Shift-JIS (CP932) | 行数: 72 | 3.4 KB
  [07] Properties/Resources.resx | 元コード: Shift-JIS (CP932) | 行数: 18 | 0.9 KB
  [08] Common/BaseViewModel.cs | 元コード: UTF-8 (No BOM) | 行数: 57 | 2.2 KB
----------------------------------------
       合計出力サイズ    : 22.5 KB (23,051 bytes)
```

```text
==== FILE: Views/StockAllocationWindow.xaml (Encoding: UTF-8 (No BOM), Lines: 56) ====
L8:         <KeyBinding Key="F5" Command="{Binding ExecuteAllocateCommand}" />
...
L26:         <DataGrid x:Name="AllocationGrid" Grid.Row="1"
L27:                   ItemsSource="{Binding AllocationItems}"
L28:                   SelectedItem="{Binding SelectedAllocation, Mode=TwoWay}"
L29:                   SelectionChanged="AllocationGrid_SelectionChanged"
L30:                   AutoGenerateColumns="False" IsReadOnly="True">
...
L35:                 <DataGridTextColumn Header="引当可能残" Binding="{Binding RemainQty, StringFormat=N2}" Width="110">
L38:                             <Setter Property="Background" Value="{Binding RemainQty, Converter={StaticResource QtyWarnBrushConverter}}" />
...
L49:             <TextBox x:Name="TxtAllocateQty" Width="120" MaxLength="10" Text="{Binding InputAllocateQty}" />
L51:             <TextBox x:Name="TxtStatusMemo" Width="280" IsReadOnly="True" Text="{Binding StatusMemo, Mode=TwoWay}" />
L52:             <Button Content="引当確定 (F5)" Width="120" Margin="16,0,0,0" Command="{Binding ExecuteAllocateCommand}" />
L53:             <Button x:Name="BtnPrintSlip" Content="検品票印刷" Width="100" Margin="8,0,0,0" Click="BtnPrintSlip_Click" />
==== END FILE: Views/StockAllocationWindow.xaml ====

==== FILE: Views/StockAllocationWindow.xaml.cs (Encoding: UTF-8 (No BOM), Lines: 50) ====
L21:         private void AllocationGrid_SelectionChanged(object sender, SelectionChangedEventArgs e)
L22:         {
L23:             var vm = this.DataContext as StockAllocationViewModel;
L24:             // 初期コードビハインド時代のメモ表示処理が残存（SelectedItem == null 考慮漏れ・VM競合）
L25:             var selected = AllocationGrid.SelectedItem as StockLotRowViewModel;
L26:             TxtStatusMemo.Text = string.Format("{0} / {1}", selected.LotNo, selected.Remarks);
L27:         }
==== END FILE: Views/StockAllocationWindow.xaml.cs ====

==== FILE: Converters/QuantityWarningBrushConverter.cs (Encoding: UTF-8 (No BOM), Lines: 25) ====
L11:         public object Convert(object value, Type targetType, object parameter, CultureInfo culture)
L12:         {
L13:             if (value is decimal remainQty && remainQty < 10m)
L14:             {
L15:                 return Brushes.LightYellow;
L16:             }
L17:             return Brushes.Transparent;
L18:         }
==== END FILE: Converters/QuantityWarningBrushConverter.cs ====

==== FILE: Logics/StockAllocationLogic.cs (Encoding: Shift-JIS (CP932), Lines: 54) ====
L18:         public AllocationResult AllocateStock(StockLotRowViewModel lot, decimal allocateQty, DateTime targetDate, string userId)
L19:         {
...
L25:             // Q&A-19 合意：一覧には表示するが確定時に有効期限切れチェックを行う
L26:             if (lot.ExpiryDate.Date < targetDate.Date)
L27:             {
L28:                 return AllocationResult.Fail(Properties.Resources.ERR_LOT_EXPIRED);
L29:             }
L36:             if (allocateQty > lot.RemainQty)
L37:             {
L38:                 return AllocationResult.Fail(Properties.Resources.ERR_LOT_SHORTAGE);
L39:             }
==== END FILE: Logics/StockAllocationLogic.cs ====

==== FILE: Dao/StockDao.cs (Encoding: Shift-JIS (CP932), Lines: 72) ====
L40:             foreach (DataRow row in dt.Rows)
L41:             {
L42:                 list.Add(new StockLotRowViewModel
L43:                 {
L44:                     LotNo = row["LOT_NO"].ToString(),
...
L49:                     Remarks = row["REMARKS"].ToString(),
L50:                     // バグ：未検品ロットで LAST_ALLOCATED_AT が NULL（DBNull.Value）のとき InvalidCastException
L51:                     LastAllocatedAt = Convert.ToDateTime(row["LAST_ALLOCATED_AT"])
L52:                 });
L53:             }
==== END FILE: Dao/StockDao.cs ====
```
</details>

---

## 3. Step 2：すべてを疑う4点突合（プロンプト2）

### 3-1. 直貼り画面画像＋DB証跡の実務ルール
実案件で単体テスト証跡を突合する際は、Excel証跡ファイルをそのまま添付せず（Excel貼付画像はテキスト抽出時に無視されるため）、以下の2点を添えて送信します。
1. **画面キャプチャ直貼り**：証跡Excelやテスト画面を **`Win + Shift + S`** で切り取り、チャット欄へ直接 **`Ctrl + V`** で貼り付けます（1回 3〜5枚目安）。
2. **DB更新結果TSV**：`WPF-UT-004` や `WPF-UT-014` のようなDB更新系ケースでは、SSMS 等からコピーした `T_STOCK_LOT` / `T_ALLOCATION_RESULT` の SELECT 結果TSVを添えます。

（※この練習キットでは画面を実行しないため、`s2_ut_target_cases.txt` 右端の「画面エラー表示・DB証跡メモ」列を使って同じ突合を体験できます。）

### 3-2. プロンプト2の実行

Step 1 と**同じチャット欄**に `nominated_sources_utf8.txt`（22.5 KB）を添付し（実務では画面画像も `Ctrl + V` 直貼り）、確定 **プロンプト2** を送信します。

**Copilot へ送るプロンプト（プロンプト2）**
~~~text
指名されたソースファイルとエビデンス画像を添付しました。
先ほどの設計書・補足資料・単体テスト仕様書（抜粋）と突き合わせて検証してください。

【重要前提】
単体テスト仕様書自体（AI生成ケース含む）、テスト実施者の手順・前提データ理解、設計書の記述、ソースコードの「すべてに誤りや過剰品質の可能性がある」と疑ってゼロベースで検証してください。

対象ケースについて、1件ずつ以下の項目で表にまとめてください。
・ケースNo
・判定区分（①問題なし / ②テストケース・前提自体の誤り・過剰 / ③テスト実施ミス・エビデンス不備 / ④設計書間の矛盾・仕様要確認 / ⑤ソースの不具合）
・突合した根拠（設計書の記述、ソースのファイル名・該当処理、エビデンスの状態を突き合わせた理由）
・テスト担当者（またはPM）へそのまま返せるフィードバックコメント案

※判定にあたり追加で確認が必要な別ファイルがあれば、推測で進めずファイルパスを追加指名してください。
~~~

### 3-3. Copilot の回答例（5区分①〜⑤完全網羅・全6ケース）

| ケースNo | 判定区分 | 突合した根拠（設計書・ソース・画面/DB証跡） | テスト担当者（またはPM）へそのまま返せるフィードバックコメント案 |
| :--- | :--- | :--- | :--- |
| **WPF-UT-004** | **① 問題なし** | ・**設計書**：項目②③および `Resources.resx` L15 `INFO_ALLOCATE_DONE`（「在庫引当を確定しました。」）と一致。<br>・**ソース**：`StockAllocationWindow.xaml` L49・L52、`StockAllocationViewModel.cs` L69〜L101、`StockAllocationLogic.cs` L18〜L43 が正常動作（Tab移動で `LostFocus` が発火したため入力値 `25.00` が反映済み）。<br>・**証跡**：`INFO_ALLOCATE_DONE` 表示、DB SELECT結果 `ALLOCATED_QTY=25.00`、`T_ALLOCATION_RESULT` 1件登録の4点が整合。 | 【確認完了】画面設計書・C#実装・画面証跡・DB更新結果（`ALLOCATED_QTY=25.00`）の4点がすべて整合しています。本ケースは「OK」としてクローズしてください。 |
| **WPF-UT-009** | **② テストケース・前提自体の誤り・過剰** | ・**設計書/Q&A**：画面設計書項目②で数量欄は10文字制限（`MaxLength="10"`）であり100万桁入力はUI上不能。また `Q&A-08` にて「`MessageBox.Show` 直呼び維持・`IDialogService` 化不要」と合意済み。<br>・**ソース**：`StockAllocationWindow.xaml` L49 に `MaxLength="10"` 実装済み、`StockAllocationViewModel.cs` L84 は `Q&A-08` 準拠の実装。 | 【対象外化・ケース見直し依頼】`WPF-UT-009` は上流AI生成由来の過剰品質ケースです。①`MaxLength="10"` により100万桁入力は発生しない点、②`Q&A-08` で `MessageBox.Show` 直呼び維持が合意済み（`IDialogService` 化不要）である点の2点から、事前合意基準に基づき**対象外（②）**へ変更をお願いします。 |
| **WPF-UT-014** | **③ テスト実施ミス・エビデンス不備** | ・**ソース**：`StockAllocationLogic.cs` L26〜L29 に `if (lot.ExpiryDate.Date < targetDate.Date) return AllocationResult.Fail(Properties.Resources.ERR_LOT_EXPIRED);` が正しく実装済み（`Resources.resx` L9 も一致）。<br>・**証跡**：画面メモの選択ロット有効期限が **`2027/03/31`（未来日）** であり、有効期限切れデータでテストされていない。また抑止確認用の `T_ALLOCATION_RESULT` SELECT TSV も未添付。 | 【再テスト依頼】ソース（`StockAllocationLogic.cs` L26〜L29）には有効期限切れチェックが正しく実装されています。証跡上の選択ロット有効期限が未来日（`2027/03/31`）となっており、初期データ準備ミスと考えられます。`T_STOCK_LOT.EXPIRY_DATE` を過去日に設定したデータで再実施し、エラー画面画像と未更新の `T_ALLOCATION_RESULT` SELECT結果を添えてご返却ください。 |
| **WPF-UT-019** | **④ 設計書間の矛盾・仕様要確認** | ・**設計書間の矛盾**：画面設計書項目⑤は「引当可能残が **10未満** で黄色」と明記している一方、`Q&A-14` では「**引当率90%以上**（`ALLOCATED / AVAILABLE >= 0.9`）で黄色へ変更方針（設計書反映調整中）」とあり、正解仕様が未確定。<br>・**ソース**：`StockAllocationWindow.xaml` L38 は `RemainQty` 単体だけを `QuantityWarningBrushConverter.cs`（L13 `remainQty < 10m`）へ渡しており、本体設計書準拠の実装。 | 【PM/リーダーへ仕様確認】`WPF-UT-019` の警告色（黄色）条件について、画面設計書項目⑤（「残数10未満」）と `Q&A-14`（「引当率90%以上・設計書反映調整中」）で仕様が矛盾しています。現行コードは設計書側の「残数10未満」で実装されていますが、正式仕様を `Q&A-14` の「引当率90%以上」へ変更すべきかご判断をお願いします。 |
| **WPF-UT-023** | **⑤ ソースの不具合** | ・**設計書**：項目③「`F5` キー押下時点で入力欄に表示されている最新値で即座に引当確定する」仕様。<br>・**ソース**：`StockAllocationWindow.xaml` L49 `<TextBox x:Name="TxtAllocateQty" Width="120" MaxLength="10" Text="{Binding InputAllocateQty}" />` に **`UpdateSourceTrigger=PropertyChanged` が未指定**。WPF既定 `LostFocus` のため、フォーカス未移動のまま L8 `KeyBinding F5` を押すと `ViewModels/StockAllocationViewModel.cs` L34〜L38 に新値 `30` が渡らず旧値 `10` で登録される。 | 【ソース修正対象】XAMLバインディングの `UpdateSourceTrigger` 指定漏れによる不具合（⑤）です。`StockAllocationWindow.xaml` L49 に `UpdateSourceTrigger=PropertyChanged` が未設定のため、`F5` 押下時に古い値が使われます。次のプロンプト3で最小差分修正を行い、改修後に再テストを実施します。 |
| **WPF-UT-027** | **⑤ ソースの不具合** | ・**ソース（2箇所の複合バグ）**：<br>  1. `Dao/StockDao.cs` L51 で `Convert.ToDateTime(row["LAST_ALLOCATED_AT"])` を **`DBNull.Value` チェックなし** で呼び出しており、`LAST_ALLOCATED_AT IS NULL` の未検品ロット検索時に `InvalidCastException` が発生。<br>  2. `Views/StockAllocationWindow.xaml.cs` L25〜L26 の `AllocationGrid_SelectionChanged` が `SelectedItem` の **`null` ガードなし** で `selected.LotNo` を参照し、再検索の `AllocationItems.Clear()`（ViewModel L57）で選択解除された瞬間に `NullReferenceException` が発生。また `TxtStatusMemo.Text` 直書きで VM の `StatusMemo` と競合。 | 【ソース修正対象】`DataRow` の `DBNull` ガード漏れ、およびハイブリッドWPF特有の `.xaml.cs` `null` ガード漏れ・競合による不具合（⑤）です。`Dao/StockDao.cs` L44〜L52 と `Views/StockAllocationWindow.xaml.cs` L21〜L27 を既存作法のまま最小修正します。 |

---

## 4. Step 3：⑤ソース不具合 2件の最小差分修正＆デグレ点検（プロンプト3）

①〜④の 4件はコメントを返すだけで完了です。本当に直す必要がある **⑤ソースの不具合（`WPF-UT-023`, `WPF-UT-027`）だけ** について、同じチャット欄で **プロンプト3**（[第5章](../docs/05_unit-test-4way-verification.md) の確定プロンプト3に今回のケースNoと技術スタックを当てはめたもの）を送信します。

**Copilot へ送るプロンプト（プロンプト3）**
~~~text
判定で「⑤ソースの不具合」となったケースNo.[WPF-UT-023, WPF-UT-027]について、既存の実装方針（C# 7.3 / .NET Framework 4.8 / WPF ハイブリッド（コードビハインド＋MVVM混在））の作法を崩さずに修正する手順と、修正後のC#コード（変更前後の差分が分かる形）を出してください。デグレが起きやすい注意点もあわせて教えてください。
~~~

### 4-1. `WPF-UT-023` の最小差分修正（XAML 1属性追加）

- **修正ファイル**：`Views/StockAllocationWindow.xaml`（L49）

```xml
<!-- 【変更前】L49（既定の UpdateSourceTrigger=LostFocus により F5 押下時に未反映） -->
<TextBox x:Name="TxtAllocateQty" Width="120" MaxLength="10" Text="{Binding InputAllocateQty}" />

<!-- 【変更後】L49（入力即時反映させ、フォーカス未移動の F5 押下でも最新値で確定） -->
<TextBox x:Name="TxtAllocateQty" Width="120" MaxLength="10"
         Text="{Binding InputAllocateQty, UpdateSourceTrigger=PropertyChanged}" />
```

### 4-2. `WPF-UT-027` の最小差分修正（既存ハイブリッド・Shift-JIS作法厳守）

- **修正ファイル①**：`Dao/StockDao.cs`（L42〜L52）— Shift-JIS 保存を維持し `row.IsNull(...)` ガードを追加

```csharp
// 【変更前】L42-L52
list.Add(new StockLotRowViewModel
{
    LotNo = row["LOT_NO"].ToString(),
    ItemCode = row["ITEM_CD"].ToString(),
    ExpiryDate = Convert.ToDateTime(row["EXPIRY_DATE"]),
    AvailableQty = Convert.ToDecimal(row["AVAILABLE_QTY"]),
    AllocatedQty = Convert.ToDecimal(row["ALLOCATED_QTY"]),
    Remarks = row["REMARKS"].ToString(),
    // バグ：未検品ロットで LAST_ALLOCATED_AT が NULL（DBNull.Value）のとき InvalidCastException
    LastAllocatedAt = Convert.ToDateTime(row["LAST_ALLOCATED_AT"])
});

// 【変更後】L42-L52（DBNull.Value 安全ガード追加）
list.Add(new StockLotRowViewModel
{
    LotNo = row.IsNull("LOT_NO") ? string.Empty : row["LOT_NO"].ToString(),
    ItemCode = row.IsNull("ITEM_CD") ? string.Empty : row["ITEM_CD"].ToString(),
    ExpiryDate = Convert.ToDateTime(row["EXPIRY_DATE"]),
    AvailableQty = row.IsNull("AVAILABLE_QTY") ? 0m : Convert.ToDecimal(row["AVAILABLE_QTY"]),
    AllocatedQty = row.IsNull("ALLOCATED_QTY") ? 0m : Convert.ToDecimal(row["ALLOCATED_QTY"]),
    Remarks = row.IsNull("REMARKS") ? string.Empty : row["REMARKS"].ToString(),
    LastAllocatedAt = row.IsNull("LAST_ALLOCATED_AT") ? (DateTime?)null : Convert.ToDateTime(row["LAST_ALLOCATED_AT"])
});
```

- **修正ファイル②**：`Views/StockAllocationWindow.xaml.cs`（L21〜L27）— コードビハインド構造は維持したまま `null` ガードと `vm.StatusMemo` 統一を実施

```csharp
// 【変更前】L21-L27
private void AllocationGrid_SelectionChanged(object sender, SelectionChangedEventArgs e)
{
    var vm = this.DataContext as StockAllocationViewModel;
    // 初期コードビハインド時代のメモ表示処理が残存（SelectedItem == null 考慮漏れ・VM競合）
    var selected = AllocationGrid.SelectedItem as StockLotRowViewModel;
    TxtStatusMemo.Text = string.Format("{0} / {1}", selected.LotNo, selected.Remarks);
}

// 【変更後】L21-L35（最小差分：null ガード追加＋vm.StatusMemo 経由へ統一）
private void AllocationGrid_SelectionChanged(object sender, SelectionChangedEventArgs e)
{
    var vm = this.DataContext as StockAllocationViewModel;
    if (vm == null)
    {
        return;
    }

    var selected = AllocationGrid.SelectedItem as StockLotRowViewModel;
    if (selected == null)
    {
        vm.StatusMemo = string.Empty;
        return;
    }

    vm.StatusMemo = string.Format("{0} / {1}", selected.LotNo, selected.Remarks ?? string.Empty);
}
```

### 4-3. デグレ防止・横展開影響チェックリスト

| 点検観点 | 確認すべきファイル・箇所 | 再テスト観点（横展開） |
| :--- | :--- | :--- |
| **小数点入力途中の挙動** | `Views/StockAllocationWindow.xaml` L49 / `ViewModels/StockAllocationViewModel.cs` L34, L77 | `UpdateSourceTrigger=PropertyChanged` により `"12."` の入力途中にバインディング更新されても、`InputAllocateQty` は `string` 型で数値変換は `ExecuteAllocate`（L77）実行時のみのため入力阻害が起きないこと。 |
| **同一 `.xaml.cs` 内の類似 `null` バグ** | `Views/StockAllocationWindow.xaml.cs` L29〜L37（`BtnPrintSlip_Click`） | L33 `vm.SelectedAllocation.LotNo` にも未選択時の `null` ガードが漏れていないか（詳細は [23：シナリオ3](23_wpf_scenario3_bug_investigation.md) で横展開修正を実践）。 |
| **`LastAllocatedAt` の `null` 表示** | `Views/StockAllocationWindow.xaml` L42 | `LastAllocatedAt` が `null` のとき `StringFormat=yyyy/MM/dd HH:mm` が空欄で安全に表示されること。 |
| **Shift-JIS 保存ルール** | `Dao/StockDao.cs`（Shift-JIS CP932） | Visual Studio 等で編集・保存する際、既存エンコーディング（Shift-JIS）を維持して差分ノイズを防ぐこと。 |

---

## 5. WPF ハイブリッド現場の3つの鉄則

1. **`.xaml.cs` を絶対に外さない**：`Extract-SourceIndex.ps1` で `SelectionChanged=` や `Click=` の混在を可視化し、必ず `.xaml` ＋ `.xaml.cs` ＋ `ViewModel.cs` ＋ `Converter.cs` をセットで指名する。
2. **「画面に出ているのに古い値で登録される」は `UpdateSourceTrigger` を疑う**：`TextBox.Text` の既定値 `LostFocus` と `KeyBinding`（`F5`）の罠はロジック側だけ見ても見抜けない。
3. **既存ハイブリッド作法を守る指摘は②、実害バグだけ⑤**：`MessageBox.Show` 直呼びに対する「理想論リファクタ指摘」は②として切り捨て、真のバグ（`WPF-UT-023` / `WPF-UT-027`）の最小修正に集中する。
