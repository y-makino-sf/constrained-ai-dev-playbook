# 【WPF ハイブリッド入門】『WarehouseClient.Wpf』練習キット作成 ＆ 初回共通 Step 0 ウォークスルー

> **ナビゲーション**：[トップ（README）](../README.md) ｜ [🔰 第0章：AI駆動開発の超入門ガイド](../docs/00_onboarding-for-beginners.md) ｜ [1ページ実作業チートシート](../CHEATSHEET.md) ｜ [第3章：アーキテクチャ別プレイブック](../docs/03_architecture-playbook.md)
>
> **同スタック（20系 WPF ハイブリッド）実践シナリオ**：**本ページ（20：準備＆Step 0）** ｜ [21：シナリオ1（逆引き設計書・チェック表精査）](21_wpf_scenario1_reverse_design.md) ｜ [22：シナリオ2（単体テスト4点突合）](22_wpf_scenario2_unit_test_4way.md) ｜ [23：シナリオ3（不具合調査＆最小修正）](23_wpf_scenario3_bug_investigation.md)
>
> **他スタックのオンボーディング**：[10：ASP.NET MVC 編（OrderFlow.Web）](10_mvc_onboarding.md) ｜ [30：Spring Boot 編（ProcureFlow）](30_springboot_onboarding.md)

---

> [!TIP]
> **このページの2つの使い方（目的に合わせてお読みください）**
> - **① サンプルデータで実際に動かしたい方**：[セクション2](#2-練習準備練習キット一括生成コマンド全シナリオ共通) の折りたたみを開いて練習キットを作成し、[セクション3（Step 0）](#3-初回共通-step-0-ウォークスルー全シナリオの共通土台) → 好きなシナリオ（[21](21_wpf_scenario1_reverse_design.md) / [22](22_wpf_scenario2_unit_test_4way.md) / [23](23_wpf_scenario3_bug_investigation.md)）の順に体験してください。
> - **② サンプル説明を見ながら実際のPJへ適用したい方**：**セクション2はスキップ**してそのまま **[セクション3（Step 0）](#3-初回共通-step-0-ウォークスルー全シナリオの共通土台)** へ進んでください。各コマンドの下にある **「引数の解説」** と **「自分のPJではここを変える」** に沿ってパスを書き換えるだけで、そのまま実案件（コードビハインド＋MVVMハイブリッドWPF）に適用できます。

---

## 1. 今回の題材：『WarehouseClient.Wpf（在庫引当・出荷検品画面）』

### 1-1. 業務ルール（これだけ押さえればOK）
1. **在庫ロット検索**：品目コードで `T_STOCK_LOT` を検索し、一覧グリッド（ロット番号・品目・有効期限・引当可能残・最終検品日時・備考）を表示する。未検品ロットでは `LAST_ALLOCATED_AT`（最終検品日時）および `REMARKS`（備考）が `NULL` の場合がある。
2. **引当可能残の警告色**：画面設計書では「引当可能残が **10未満** でセル背景を黄色（`LightYellow`）」と定義（ただし運用会議の `Q&A-14` で「引当率90%以上で黄色」へ変更方針が出ている）。
3. **有効期限と数量チェック**：検索一覧には期限切れロットも表示するが、引当確定時に `EXPIRY_DATE < 当日` なら `ERR_LOT_EXPIRED` で抑止する。引当数量が 0 以下・数値外なら `ERR_INVALID_QTY`、残数超過なら `ERR_LOT_SHORTAGE` を出す。
4. **F5確定とハイブリッドUI**：数量欄入力後に `F5` キーまたは「引当確定 (F5)」ボタンで即座に入力中の最新値で確定する。確認ダイアログは既存作法どおり `MessageBox.Show`（`Q&A-08` 合意）、検品票印刷はコードビハインドの `ShowDialog()` で開く。

### 1-2. 登場するソースファイル（9ファイル・現場の典型的な罠入り）

| # | ファイルパス | 文字コード | 主な役割・注目ポイント | 仕込まれている現場の罠（各シナリオで発見！） |
| :---: | :--- | :---: | :--- | :--- |
| 1 | `Common/BaseViewModel.cs` | UTF-8 | `INotifyPropertyChanged`, `SetProperty`, `RelayCommand` | 共通基底クラス（既存作法として厳守対象） |
| 2 | `Views/StockAllocationWindow.xaml` | UTF-8 | `KeyBinding Key="F5"`, `DataGrid SelectionChanged=`, `QuantityWarningBrushConverter`, `BtnPrintSlip Click=` | `TxtAllocateQty`（L49）に **`UpdateSourceTrigger` 未指定バグ**（`F5` で旧値確定） |
| 3 | `Views/StockAllocationWindow.xaml.cs` | UTF-8 | `Window_Loaded`, `AllocationGrid_SelectionChanged`, `BtnPrintSlip_Click`（`ShowDialog`） | `AllocationGrid_SelectionChanged`（L21-L27）の **`null` ガード漏れ＆`TxtStatusMemo.Text` 直書き競合バグ**／`BtnPrintSlip_Click`（L33）の **未選択時 `null` ガード漏れ** |
| 4 | `ViewModels/StockAllocationViewModel.cs` | UTF-8 | `AllocationItems`, `SelectedAllocation`, `InputAllocateQty`, `StatusMemo`, `ExecuteAllocateCommand`, `MessageBox.Show` 確認 | `Q&A-08` 合意済みの `MessageBox.Show` 直呼び（L84）＋再検索時の `AllocationItems.Clear()`（L57） |
| 5 | `Converters/QuantityWarningBrushConverter.cs` | UTF-8 | `remainQty < 10m` で `LightYellow` | 設計書（残数10未満）通りに実装済み（`Q&A-14` と矛盾） |
| 6 | `Logics/StockAllocationLogic.cs` | **Shift-JIS** | 有効期限切れチェック `ERR_LOT_EXPIRED`、引当可能数超過 `ERR_LOT_SHORTAGE` | **Shift-JIS 保存**（そのまま読ませると文字化けするため変換必須） |
| 7 | `Dao/StockDao.cs` | **Shift-JIS** | `StringBuilder` SQL、`DataRow` マッピング、`usp_AllocateLotStock` 実行 | **Shift-JIS 保存** ＋ `LAST_ALLOCATED_AT` の **`DBNull.Value` 未ガード `Convert.ToDateTime` バグ**（L51） |
| 8 | `Properties/Resources.resx` | **Shift-JIS** | エラー／完了メッセージ定数 5件 | **Shift-JIS 保存**（文言突合の根拠） |
| 9 | `App.config` | UTF-8 | 接続文字列・アプリ設定 | **ダミーパスワード入り**（抽出・変換時の自動マスク体験用） |

---

## 2. 【練習準備】練習キット一括生成コマンド（全シナリオ共通）

> [!NOTE]
> **② サンプル説明を見ながら実際のPJへ適用したい方へ**：このセクションは練習用データ作成手順のため**スキップして構いません**。そのまま下の **[3. 初回共通 Step 0 ウォークスルー](#3-初回共通-step-0-ウォークスルー全シナリオの共通土台)** へ進んでください。

<details>
<summary>▶ ① サンプルデータで実際に動かしたい方はこちらをクリック（練習キット作成 ＆ お片付け手順）</summary>

デスクトップに練習専用フォルダ（`ai_playbook_practice\20_wpf_WarehouseClient`）を作成し、上記 **9つのソースファイル（うち3つは実際に Shift-JIS 保存）** ＋ **共通資料3ファイル＋3シナリオ用入力ファイル3ファイル（計15ファイル）** を一括生成します。既存の案件ファイルには一切触れません。

- **生成スクリプト本体**：[`examples/scripts/Setup-20WpfPracticeKit.ps1`](scripts/Setup-20WpfPracticeKit.ps1)

#### 方法A：リポジトリを clone 済みで `.ps1` を実行できる場合
リポジトリのルートフォルダで以下を実行します（出力先を変えたい場合は `-BaseDir "C:\Temp\my_practice"` を付けます）。

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\examples\scripts\Setup-20WpfPracticeKit.ps1
```

#### 方法B：ブラウザ閲覧・VDI・セキュリティ制限環境の場合（重要・ダウンロード時の注意）

> [!WARNING]
> **`.ps1` ファイルをブラウザからそのままダウンロードして実行するとブロックされるリスクがあります**
> 企業端末やVDIでは、ブラウザからダウンロードした `.ps1` に Windows の **Zone.Identifier（Mark of the Web）** が付与され、セキュリティ警告や `ExecutionPolicy`・エンドポイント保護によってそのまま実行できないことがあります。以下のいずれかの安全な方法で実行してください。

1. **自分でローカルに新規保存して実行する方法（推奨）**：
   - 上記リンク（[`Setup-20WpfPracticeKit.ps1`](scripts/Setup-20WpfPracticeKit.ps1)）をブラウザで開いて中身を全コピーする。
   - メモ帳やエディタを新規作成して貼り付け、**UTF-8（BOM付き）** でローカルフォルダに `Setup-20WpfPracticeKit.ps1` として保存する（Windows PowerShell 5.1 では日本語を含む `.ps1` を BOM なし保存すると文字化け・構文エラーになるため、BOM付きを推奨）。
   - 保存したフォルダで `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Setup-20WpfPracticeKit.ps1` を実行する。
2. **ファイル保存なしで PowerShell コンソールへ直貼り実行する方法（VDIで `.ps1` 保存禁止の場合）**：
   - [`Setup-20WpfPracticeKit.ps1`](scripts/Setup-20WpfPracticeKit.ps1) の中身をコピーし、PowerShell コンソールで `& {` に続けて貼り付け、`}` で閉じて Enter を押す。

#### 練習が終わったら綺麗に消す1行お片付けコマンド
```powershell
Remove-Item -Path (Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\20_wpf_WarehouseClient') -Recurse -Force
```

</details>

---
## 3. 初回共通 Step 0 ウォークスルー（全シナリオの共通土台）

ここからは、**Web版 Microsoft 365 Copilot Chat（職場アカウント）** をブラウザで開き、チャット欄の **「Think Deeper（深く考える）」** スイッチを ON にした状態で進めます。

Step 0 は **プロジェクト初回に1回だけ** 行う準備作業です。作成した **`00_ソース解析レポート.md`** は、続くシナリオ1（[21](21_wpf_scenario1_reverse_design.md)）・シナリオ2（[22](22_wpf_scenario2_unit_test_4way.md)）・シナリオ3（[23](23_wpf_scenario3_bug_investigation.md)）のすべてで共通の地図として使い回します。

### 3-1. `Extract-SourceIndex.ps1` を実行して `raw_index.txt` を作る

リポジトリのルートフォルダで以下のコマンドを実行し、デスクトップに **`raw_index.txt`**（BOMなしUTF-8）を生成します（ソースコードの改変は一切行われません）。

```powershell
$practiceRoot = Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\20_wpf_WarehouseClient\WarehouseClient.Wpf'
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Extract-SourceIndex.ps1 -SolutionRoot $practiceRoot
```

#### コマンド引数の解説

| 引数・オプション | 意味・役割 | 実務での変更要否 |
| :--- | :--- | :--- |
| `-NoProfile` | 個人のPowerShell設定プロファイルを読まずに起動し、環境差による誤動作を防ぐ | そのまま固定 |
| `-ExecutionPolicy Bypass` | この1回の実行だけスクリプト実行制限を一時緩和する（PCの恒久設定は変えない） | そのまま固定 |
| `-File .\scripts\Extract-SourceIndex.ps1` | 実行する抽出スクリプト本体（[`scripts/Extract-SourceIndex.ps1`](../scripts/Extract-SourceIndex.ps1)）のパス | 格納場所を変えた場合のみ変更 |
| `-SolutionRoot <パス>` | 走査対象WPFソリューション／プロジェクトのルートフォルダ（別名：`-ProjectRoot`） | **★ 自分のPJパスへ変更** |
| `-TargetSubFolder <相対パス>`（任意） | 出力が120KBを超える巨大ソリューションで、対象プロジェクト（例：`"WarehouseClient.Wpf"`）だけに絞る | 120KB超過警告が出たときに追加 |
| `-OutputPath <ファイルパス>`（任意） | `raw_index.txt` の出力先を変更したい場合に指定（省略時はデスクトップへ出力） | 出力先を変えたいときのみ追加 |

#### 自分のPJへ適用するときはここを変える

実際のWPF案件で実行するときは、**`-SolutionRoot` の後ろを自分のソリューション／WPFプロジェクトのルートフォルダに差し替えるだけ**です。

```powershell
# 例1：自分のWPFソリューション全体を対象にする場合
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Extract-SourceIndex.ps1 -SolutionRoot "C:\Work\MyWpfClient"

# 例2：複数プロジェクト構成で 120KB 超過警告が出たため、対象WPFプロジェクトだけに絞る場合
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Extract-SourceIndex.ps1 -SolutionRoot "C:\Work\MyWpfClient" -TargetSubFolder "MyWpfClient.App"
```

> **VDI環境で `.ps1` ファイルのダウンロード・実行が制限されている場合**：ブラウザから `.ps1` を直接ダウンロードするとブロックされることがあるため、[`CHEATSHEET.md`](../CHEATSHEET.md) の「VDI直貼り①」ブロックを使うか、[`Extract-SourceIndex.ps1`](../scripts/Extract-SourceIndex.ps1) の中身をコピーしてローカルに新規保存（UTF-8 BOM付き）してから実行してください。

<details>
<summary>👀 実際に出力される <code>raw_index.txt</code> の中身を見てみよう（実測 10.2 KB・Shift-JIS自動判別＆パスワード自動マスク済み）</summary>

[`Extract-SourceIndex.ps1`](../scripts/Extract-SourceIndex.ps1) を実行すると、XAMLの `{Binding}` / `SelectionChanged=` / `Click=` / `KeyBinding` と、コードビハインド・ViewModel・Shift-JISファイルの存在、さらに `App.config` の機密自動マスク結果が一目でわかる目次が出力されます。

```text
# Source Structure Index (raw_index.txt)
# Purpose: Input for Web M365 Copilot (Think Deeper) Prompt 0 -> 00_ソース解析レポート.md
# Scan Date       : 2026-12-08 06:05:52
# Solution Root   : ...\ai_playbook_practice\20_wpf_WarehouseClient\WarehouseClient.Wpf
# Scanned Files   : 9 files (Excluded auto-gen/library files: 0)
# By Extension    : .config: 1, .cs: 6, .resx: 1, .xaml: 1
# By Encoding     : Shift-JIS (CP932): 3, UTF-8 (No BOM): 6
# Total Size      : 10.2 KB (UTF-8 without BOM)

## Key Shared / Infrastructure / Resource Files (共通基盤・定数・設定ファイル一覧)
- App.config (UTF-8 (No BOM))
- Common/BaseViewModel.cs (UTF-8 (No BOM))
- Converters/QuantityWarningBrushConverter.cs (UTF-8 (No BOM))
- Properties/Resources.resx (Shift-JIS (CP932))

## Extracted File Signatures & Wiring (ファイル別構造・配線インデックス)

### [CONFIG] App.config (Encoding: UTF-8 (No BOM), Lines: 12)
  L4: [connectionStrings] name="WarehouseDb" connectionString="Server=WH-DB01;Database=WarehouseDb;User ID=***MASKED***;Password=***MASKED***;TrustServerCertificate=True;"
  L9: [appSettings] key="DefaultWarehouseCode" value="WH-01"
  L10: [appSettings] key="ApiSecretKey" value="***MASKED***"

### [CS] Common/BaseViewModel.cs (Encoding: UTF-8 (No BOM), Lines: 57)
  L7: namespace WarehouseClient.Wpf.Common
  L9: /// 画面ViewModel共通基底クラス（INotifyPropertyChanged実装）
  L10: public abstract class BaseViewModel : INotifyPropertyChanged
  L14: protected void OnPropertyChanged([CallerMemberName] string propertyName = null)
  L23: protected bool SetProperty<T>(ref T storage, T value, [CallerMemberName] string propertyName = null)
  L36: public class RelayCommand : ICommand
  L41: public RelayCommand(Action execute, Func<bool> canExecute = null)

### [CS] Converters/QuantityWarningBrushConverter.cs (Encoding: UTF-8 (No BOM), Lines: 25)
  L6: namespace WarehouseClient.Wpf.Converters
  L8: /// 引当可能残数が10未満の場合にセル背景を黄色にするコンバータ
  L9: public class QuantityWarningBrushConverter : IValueConverter
  L11: public object Convert(object value, Type targetType, object parameter, CultureInfo culture)
  L20: public object ConvertBack(object value, Type targetType, object parameter, CultureInfo culture)

### [CS] Dao/StockDao.cs (Encoding: Shift-JIS (CP932), Lines: 72)
  L9: namespace WarehouseClient.Wpf.Dao
  L11: /// 在庫ロットテーブル（T_STOCK_LOT）データアクセス（Shift-JIS保存）
  L12: public class StockDao
  L14: private readonly string _connStr = ConfigurationManager.ConnectionStrings["WarehouseDb"].ConnectionString;
  L16: public List<StockLotRowViewModel> SearchStockLots(string itemCode)
  L18: var sql = new StringBuilder();
  L19: sql.AppendLine("SELECT LOT_NO, ITEM_CD, EXPIRY_DATE, AVAILABLE_QTY, ALLOCATED_QTY, LAST_ALLOCATED_AT, REMARKS");
  L22: var dt = new DataTable();
  L40: foreach (DataRow row in dt.Rows)
  L57: public int ExecuteAllocateStoredProc(string lotNo, decimal qty, string userId)
  L61: using (var cmd = new SqlCommand("usp_AllocateLotStock", conn))

### [CS] Logics/StockAllocationLogic.cs (Encoding: Shift-JIS (CP932), Lines: 54)
  L6: namespace WarehouseClient.Wpf.Logics
  L8: /// 在庫引当チェック・確定業務ロジック（Shift-JIS保存）
  L9: public class StockAllocationLogic
  L11: private readonly StockDao _dao = new StockDao();
  L13: public List<StockLotRowViewModel> FindLots(string itemCode)
  L18: public AllocationResult AllocateStock(StockLotRowViewModel lot, decimal allocateQty, DateTime targetDate, string userId)
  L25: // Q&A-19 合意：一覧には表示するが確定時に有効期限切れチェックを行う

### [RESX] Properties/Resources.resx (Encoding: Shift-JIS (CP932), Lines: 18)
  L3: [ResxData] name="ERR_LOT_SHORTAGE" value="引当可能在庫数を超えています。"
  L6: [ResxData] name="ERR_INVALID_QTY" value="引当数量には0より大きい数値を入力してください。"
  L9: [ResxData] name="ERR_LOT_EXPIRED" value="有効期限切れのロットは引当できません。"
  L12: [ResxData] name="WARN_UNSAVED_CHANGES" value="未保存の引当変更があります。"
  L15: [ResxData] name="INFO_ALLOCATE_DONE" value="在庫引当を確定しました。"

### [CS] ViewModels/StockAllocationViewModel.cs (Encoding: UTF-8 (No BOM), Lines: 137)
  L9: namespace WarehouseClient.Wpf.ViewModels
  L11: /// 在庫引当・出荷検品画面 ViewModel
  L12: public class StockAllocationViewModel : BaseViewModel
  L14: private readonly StockAllocationLogic _logic = new StockAllocationLogic();
  L20: public ObservableCollection<StockLotRowViewModel> AllocationItems { get; } = new ObservableCollection<StockLotRowViewModel>();
  L46: public ICommand SearchCommand { get; }
  L47: public ICommand ExecuteAllocateCommand { get; }
  L79: MessageBox.Show(Properties.Resources.ERR_INVALID_QTY, "入力エラー", MessageBoxButton.OK, MessageBoxImage.Warning);
  L84: var confirm = MessageBox.Show("在庫引当を確定しますか？", "確認", MessageBoxButton.YesNo, MessageBoxImage.Question);
  L105: public class StockLotRowViewModel : BaseViewModel

### [XAML] Views/StockAllocationWindow.xaml (Encoding: UTF-8 (No BOM), Lines: 56)
  L1: <Window x:Class="WarehouseClient.Wpf.Views.StockAllocationWindow"
  L5: Title="在庫引当・出荷検品" Height="640" Width="1024"
  L6: Loaded="Window_Loaded">
  L8: <KeyBinding Key="F5" Command="{Binding ExecuteAllocateCommand}" />
  L22: <TextBox x:Name="TxtItemCode" Width="140" Text="{Binding ItemCodeFilter, UpdateSourceTrigger=PropertyChanged}" />
  L23: <Button Content="検索" Width="80" Margin="8,0,0,0" Command="{Binding SearchCommand}" />
  L26: <DataGrid x:Name="AllocationGrid" Grid.Row="1"
  L28: SelectedItem="{Binding SelectedAllocation, Mode=TwoWay}"
  L29: SelectionChanged="AllocationGrid_SelectionChanged"
  L38: <Setter Property="Background" Value="{Binding RemainQty, Converter={StaticResource QtyWarnBrushConverter}}" />
  L49: <TextBox x:Name="TxtAllocateQty" Width="120" MaxLength="10" Text="{Binding InputAllocateQty}" />
  L51: <TextBox x:Name="TxtStatusMemo" Width="280" IsReadOnly="True" Text="{Binding StatusMemo, Mode=TwoWay}" />
  L52: <Button Content="引当確定 (F5)" Width="120" Margin="16,0,0,0" Command="{Binding ExecuteAllocateCommand}" />
  L53: <Button x:Name="BtnPrintSlip" Content="検品票印刷" Width="100" Margin="8,0,0,0" Click="BtnPrintSlip_Click" />

### [CS] Views/StockAllocationWindow.xaml.cs (Encoding: UTF-8 (No BOM), Lines: 50)
  L6: namespace WarehouseClient.Wpf.Views
  L8: /// 在庫引当・出荷検品画面 コードビハインド（MVVMハイブリッド構成）
  L9: public partial class StockAllocationWindow : Window
  L16: private void Window_Loaded(object sender, RoutedEventArgs e)
  L18: this.DataContext = new StockAllocationViewModel();
  L21: private void AllocationGrid_SelectionChanged(object sender, SelectionChangedEventArgs e)
  L24: // 初期コードビハインド時代のメモ表示処理が残存（SelectedItem == null 考慮漏れ・VM競合）
  L29: private void BtnPrintSlip_Click(object sender, RoutedEventArgs e)
  L36: dlg.ShowDialog();
```
</details>

### 3-2. プロンプト0 を実行して『`00_ソース解析レポート.md`』を保存する

Web版 M365 Copilot Chat（Think Deeper ON）を開き、デスクトップの **`raw_index.txt`** を添付して、以下の **プロンプト0**（[第4章](../docs/04_reverse-design-verification.md) / [第5章](../docs/05_unit-test-4way-verification.md) と一言一句同じ本番プロンプト）を送信します。

**Copilot へ送るプロンプト（プロンプト0：添付 `raw_index.txt`）**
~~~text
添付したソース構造リストを読み込み、今後の設計書精査・単体テスト検証や不具合調査で「どのファイルを読み込むべきか」をAI自身が即座に特定するための『ソースコード解析レポート』を作成してください。

以下の項目を網羅したMarkdown形式で出力してください。
1. アーキテクチャ概要（画面層[Controller+View / XAML+CodeBehind/ViewModel / Spring MVC+Thymeleaf]・業務ロジック層・DBアクセス層/共通基盤・定数などの構成）
2. 画面・機能別のファイルマッピング表
   ・機能/画面名（コメント、ルーティング、画面Titleからの推定含む）
   ・メインファイルパス（.cshtml/.xaml/.html/.cs/.java/.js）
   ・役割と主要アクション/イベント/メソッド概要
   ・呼び出している主な関連クラス・設定（ViewModel / Form / Service / Logic / DAO / Mapper / Repository / Entity / 共通クラス）
3. 共通基盤・バリデーション・メッセージ定義・DB接続関連の重要ファイル一覧
~~~

#### 🤖 Copilotから返ってくる回答（`00_ソース解析レポート.md` 完成サンプル）

返ってきた Markdown をそのまま **`00_ソース解析レポート.md`** としてデスクトップ等に保存しておきます。

```markdown
# 00_ソース解析レポート（WarehouseClient.Wpf）

## 1. アーキテクチャ概要
- **技術基盤**: C# 7.3 / .NET Framework 4.8 / WPF デスクトップアプリ（DIコンテナ未使用）
- **画面層（コードビハインド＋MVVMハイブリッド構造）**:
  - `Views/StockAllocationWindow.xaml` + `Views/StockAllocationWindow.xaml.cs`（コードビハインド）と `ViewModels/StockAllocationViewModel.cs`（`: BaseViewModel`）が**同一画面内に混在**。
  - 検索・`F5`/引当確定ボタンは `RelayCommand` へ移行済みだが、`Window_Loaded` での `DataContext` 生成、`AllocationGrid_SelectionChanged` での `TxtStatusMemo` 直接操作、`BtnPrintSlip_Click` での `ShowDialog()` 直呼びが `.xaml.cs` 側に残存。
  - ViewModel 内の確認ダイアログは `MessageBox.Show()` を直呼びする方針。
- **業務ロジック層**: `Logics/StockAllocationLogic.cs` が `new StockDao()` を生成して呼び出す（DIなし）。
- **DBアクセス層**: `Dao/StockDao.cs` が `StringBuilder` によるパラメータ化動的SQL、`DataTable` / `DataRow` マッピング、およびストアドプロシージャ `usp_AllocateLotStock` を実行。
- **定数・文字コード**: メッセージ定数は `Properties/Resources.resx` で管理。`Logics/StockAllocationLogic.cs`、`Dao/StockDao.cs`、`Properties/Resources.resx` の3ファイルが **Shift-JIS（CP932）** のため、実コード投入時は `Convert-SourceToUtf8Text.ps1` で BOMなしUTF-8 化が必須。

## 2. 画面・機能別のファイルマッピング表
| 機能/画面名 | メインファイルパス | 役割と主要アクション/イベント/コマンド概要 | 主な関連クラス・リソース |
| :--- | :--- | :--- | :--- |
| 在庫引当・出荷検品画面 (`Title="在庫引当・出荷検品"`) | `Views/StockAllocationWindow.xaml`<br>`Views/StockAllocationWindow.xaml.cs` | `Window_Loaded` で VM 初期化、`AllocationGrid_SelectionChanged` で状態メモ操作、`BtnPrintSlip_Click` で検品票 `ShowDialog()`、`SearchCommand` / `F5` (`ExecuteAllocateCommand`) 実行 | `ViewModels/StockAllocationViewModel.cs`<br>`Converters/QuantityWarningBrushConverter.cs`<br>`Logics/StockAllocationLogic.cs`<br>`Dao/StockDao.cs`<br>`PrintPreviewDialog` |

## 3. 共通基盤・バリデーション・メッセージ定義・DB接続関連の重要ファイル一覧
- `Common/BaseViewModel.cs`: `INotifyPropertyChanged`（`OnPropertyChanged` / `SetProperty`）および `RelayCommand`
- `Converters/QuantityWarningBrushConverter.cs`: 引当可能残 `< 10m` 時の黄色ハイライト（`IValueConverter`）
- `Properties/Resources.resx`: `ERR_LOT_SHORTAGE` / `ERR_INVALID_QTY` / `ERR_LOT_EXPIRED` / `WARN_UNSAVED_CHANGES` / `INFO_ALLOCATE_DONE`
- `App.config`: 接続文字列 `WarehouseDb`・アプリ設定（投入時は自動マスク）
```

> 💡 **ここがポイント**：WPFハイブリッド案件で最初にこの地図を作っておくと、以降のどのシナリオでも **「`.xaml` と一緒に `.xaml.cs` も必ず指名する」「Shift-JIS 3ファイルを文字化けさせず変換する」** という判断が自動で効きます。

---

## 4. 次のステップ：3つの実践シナリオから好きなものを選ぼう

`00_ソース解析レポート.md` ができたら、あとは自分の今の課題に一番近いシナリオをどれでも選んで進めます（順番は問いません）。

```mermaid
flowchart TD
    S0["Step 0 完了\n00_ソース解析レポート.md\n＋ 練習キット作成済み"]
    S1["21：シナリオ1\n逆引き設計書・チェック表精査\n（区分A / B / C 一括仕分け）"]
    S2["22：シナリオ2\n単体テスト4点突合\n（5区分①〜⑤ ＋ 最小修正）"]
    S3["23：シナリオ3\n不具合調査＆最小差分修正\n（行トレース ＋ 類似バグ横展開）"]

    S0 --> S1
    S0 --> S2
    S0 --> S3
```

| 今のあなたの困りごと | 進むページ | 使う練習キット入力ファイル |
| :--- | :--- | :--- |
| 上流から大量の「逆引き不整合チェックシート」が降ってきて、表記ブレやQ&A漏れ・AIハルシネーションをまとめて仕分けたい | 👉 **[21：WPF シナリオ1（逆引き設計書・チェック表精査）](21_wpf_scenario1_reverse_design.md)** | `s1_reverse_check_sheet.txt`（`WPF-CHK-01`〜`06`） |
| 単体テストのNG／未確認報告が来ており、設計書・テスト表・証跡・ソースの4点すべてを疑って切り分けたい | 👉 **[22：WPF シナリオ2（単体テスト4点突合）](22_wpf_scenario2_unit_test_4way.md)** | `s2_ut_target_cases.txt`（`WPF-UT-004`〜`027`） |
| `InvalidCastException` や `NullReferenceException` 等の障害報告から原因を特定し、既存ハイブリッド構造を壊さず最小修正したい | 👉 **[23：WPF シナリオ3（不具合調査＆最小差分修正）](23_wpf_scenario3_bug_investigation.md)** | `s3_bug_report.txt`（事象1〜3） |

> **お片付けコマンド（全シナリオの練習が終わったら）**
> ```powershell
> Remove-Item -Path (Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\20_wpf_WarehouseClient') -Recurse -Force
> ```
