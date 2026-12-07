# 実践サンプル（WPF 編）：`WarehouseClient.Wpf` における解析レポート起点の単体テスト4点突合ウォークスルー

本サンプルは、[第5章（シナリオ2）](../docs/05_unit-test-4way-verification.md) で解説した「解析レポート起点のファイル指名＋すべてを疑う単体テスト4点突合」を、WPF のレガシー・ハイブリッド現場を想定した架空システム **`WarehouseClient.Wpf`（物流拠点向け 在庫引当・出荷検品クライアント）** に適用した**エンドツーエンドの実務シミュレーション**である。

> [!TIP]
> ### 🔰 AI駆動開発がはじめての方へ（このサンプルの位置づけ）
> 本ファイルは、実際のSI現場で遭遇する複数の罠（コードビハインド＋MVVM混在・Shift-JIS混在・`UpdateSourceTrigger` 起因のF5未反映・`DataRow` の `DBNull` 例外・独自DB基盤など）を詰め込んだ **「実戦フルスペック版（中上級編）」** です。
>
> **「まずは全体の流れをやさしく掴みたい・いきなりこのボリュームは少し身構えてしまう…」** という方は、先に以下の2つから読むのがおすすめです（合計15分ほどで全体像がスッキリ掴めます）。
> - 📖 **[第0章：AI駆動開発の超入門ガイド](../docs/00_onboarding-for-beginners.md)**（専門用語なしで仕組みと安全性をやさしく解説）
> - 🧪 **[【超入門ハンズオン】たった3ファイル・3ケースで体験するはじめてのAI突合](00_onboarding_hands_on_sample.md)**（手元で安全に試せる10分お試し練習キット付き）
>
> **この実戦サンプルの気楽な読み方（3つのコツ）**
> 1. **コード全文を暗記・精読しなくてOK**：これは「人間が全部のコードを読むため」ではなく、**「AIが指差した行番号だけ裏取りすればいい」** ことを体感するための見本です。
> 2. **6ケース全部を一度に理解しなくてOK**：ご自身の現場で今困っている状況に近い判定区分（①〜⑤）の行だけ拾い読みしてください。
> 3. **使うプロンプト自体は超入門編とまったく同じ4つだけ**：WPFハイブリッド構成になっても、人間がコピペする手順は **プロンプト0〜3** の4つから増えません。

**関連ガイド・スクリプト**
- 超入門ガイド・練習キット：[第0章：超入門ガイド](../docs/00_onboarding-for-beginners.md) / [超入門ハンズオン（3ファイル・3ケース）](00_onboarding_hands_on_sample.md)
- ASP.NET MVC 編の実践サンプル（実戦フルスペック版）：[sample_mvc_analysis_and_4way.md](sample_mvc_analysis_and_4way.md)
- アーキテクチャ別の罠と検証観点：[第3章：C# アーキテクチャ別プレイブック](../docs/03_csharp-architecture-playbook.md)
- 不具合調査・最小差分修正の詳細：[第6章（シナリオ3）：ファイル指名型の原因調査と最小差分修正](../docs/06_targeted-bug-investigation.md)
- コピペ用チートシート：[CHEATSHEET.md](../CHEATSHEET.md)

---

## 1. シナリオ前提と登場ファイル構成

### 1-1. 現場・システムの前提条件

| 項目 | 設定内容（典型的なエンタープライズ WPF 保守現場） |
| :--- | :--- |
| **対象システム** | `WarehouseClient.sln` / `WarehouseClient.Wpf`（在庫引当・出荷検品クライアント） |
| **技術スタック** | C# 7.3 / .NET Framework 4.8 / WPF デスクトップアプリ |
| **アーキテクチャ特徴** | 初期の**コードビハインド（`.xaml.cs` イベント直書き・`MessageBox.Show`・`ShowDialog`）**に、後続改修で **MVVM（`ViewModel` + `RelayCommand`）** を部分導入した**ハイブリッド構成** |
| **共通基盤・DB** | 社内独自基底クラス `Common/BaseViewModel.cs`、独自DBラッパー `Common/DbExecutor.cs`（ADO.NET + `StringBuilder` 動的SQL + ストアド `usp_AllocateLotStock` + 型なし `DataTable`/`DataRow`） |
| **利用環境・制約** | 倉庫内専用PC端末稼働（バーコードハンディ／`F5` キー操作対応）。開発端末は VDI（ZIP展開不可・拡張機能禁止・Web版 M365 Copilot Chat Think Deeper モードのみ利用可） |
| **文字コード混在** | 一部レガシーファイル（`Dao/StockDao.cs`、`Logics/StockAllocationLogic.cs`、`Properties/Resources.resx` 等）が **Shift-JIS（CP932）** で保存 |

### 1-2. 対象機能と主要ファイル・DBテーブル

- **対象画面**：在庫引当・出荷検品画面（`Views/StockAllocationWindow.xaml`）
- **主要テーブル**：
  - `T_STOCK_LOT`（`LOT_NO`, `ITEM_CD`, `WAREHOUSE_CD`, `EXPIRY_DATE`, `AVAILABLE_QTY DECIMAL(10,2)`, `ALLOCATED_QTY DECIMAL(10,2)`, `LAST_ALLOCATED_AT DATETIME NULL`, `REMARKS NVARCHAR(200) NULL`）
  - `T_ALLOCATION_RESULT`（引当検品実績）、`M_ITEM`（品目マスタ）、`M_WAREHOUSE`（倉庫マスタ）

---

## 2. Step 0 実例：`raw_index.txt` 抽出と『`00_ソース解析レポート.md`』の生成

> 💡 **このステップでやっていること（ひとこと要約）**：プロジェクト初回に1回だけ、PowerShellでXAMLやコードビハインド・ViewModelの配線目次（`raw_index.txt`）を作り、AIに全体の案内地図（`00_ソース解析レポート.md`）へまとめてもらいます。
> これにより、AIが「WPF＝純粋MVVM」と思い込んで `.xaml.cs` を見落とす事故を最初から防げます。

### 2-1. `Extract-CSharpSourceIndex.ps1` の実行と `raw_index.txt`（抜粋）

まず開発端末（PowerShell 5.1）で [Extract-CSharpSourceIndex.ps1](../scripts/Extract-CSharpSourceIndex.ps1) を実行し、デスクトップへ `raw_index.txt`（BOMなしUTF-8）を生成する。

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Extract-CSharpSourceIndex.ps1 -SolutionRoot "C:\Work\WarehouseClient"
```

出力された `raw_index.txt` の抜粋は以下の通り（XAML の `{Binding}`・`Converter`・`Command=` と `SelectionChanged=`/`Click=` の混在、および Shift-JIS ファイルの自動判別結果が 1 回で可視化されている）。

```text
# C# Solution Source Structure Index (raw_index.txt)
# Purpose: Input for Web M365 Copilot (Think Deeper) Prompt 0 -> 00_ソース解析レポート.md
# Scan Date       : 2026-12-07 10:15:30
# Solution Root   : C:\Work\WarehouseClient
# Scanned Files   : 18 files (Excluded auto-gen/library files: 14)
# By Extension    : .config: 1, .cs: 13, .resx: 1, .sql: 2, .xaml: 1
# By Encoding     : Shift-JIS (CP932): 7, UTF-8 (BOM): 9, UTF-8 (No BOM): 2
# Total Size      : 14.2 KB (14,541 bytes, UTF-8 without BOM)

## Key Shared / Infrastructure / Resource Files (共通基盤・定数・設定ファイル一覧)
- WarehouseClient.Wpf/App.config
- WarehouseClient.Wpf/Common/BaseViewModel.cs
- WarehouseClient.Wpf/Common/DbExecutor.cs
- WarehouseClient.Wpf/Properties/Resources.resx

## Extracted File Signatures & Wiring (ファイル別構造・配線インデックス)

### [CS] WarehouseClient.Wpf/Common/BaseViewModel.cs (Encoding: UTF-8 (BOM), Lines: 68)
  L6: public abstract class BaseViewModel : INotifyPropertyChanged
  L12: protected void OnPropertyChanged(string propertyName)
  L18: protected bool SetProperty<T>(ref T storage, T value, [CallerMemberName] string propertyName = null)
  L32: public class RelayCommand : ICommand

### [CS] WarehouseClient.Wpf/Common/DbExecutor.cs (Encoding: Shift-JIS (CP932), Lines: 112)
  L10: public class DbExecutor : IDisposable
  L25: public void BeginTran()
  L34: public void CommitTran()
  L42: public void RollbackTran()
  L54: public DataTable ExecuteQueryDataTable(string sql, Dictionary<string, object> parameters)
  L78: public int ExecuteStoredProc(string procName, Dictionary<string, object> parameters)

### [CS] WarehouseClient.Wpf/Converters/QuantityWarningBrushConverter.cs (Encoding: UTF-8 (BOM), Lines: 40)
  L10: public class QuantityWarningBrushConverter : IValueConverter
  L14: public object Convert(object value, Type targetType, object parameter, CultureInfo culture)
  L32: public object ConvertBack(object value, Type targetType, object parameter, CultureInfo culture)

### [CS] WarehouseClient.Wpf/Dao/StockDao.cs (Encoding: Shift-JIS (CP932), Lines: 95)
  L12: public class StockDao
  L22: public DataTable SearchStockLots(string itemCode, string warehouseCode)
  L30: var sql = new StringBuilder();
  L85: public int ExecuteAllocateStoredProc(string lotNo, decimal qty, string userId)
  L88: // usp_AllocateLotStock ストアド実行

### [CS] WarehouseClient.Wpf/Logics/StockAllocationLogic.cs (Encoding: Shift-JIS (CP932), Lines: 78)
  L14: public class StockAllocationLogic
  L20: _dao = new StockDao(executor);
  L30: public List<StockLotRowViewModel> FindLots(string itemCode, string warehouseCode)
  L38: public AllocationResult AllocateStock(StockLotRowViewModel lot, decimal allocateQty, DateTime targetDate, string userId)

### [RESX] WarehouseClient.Wpf/Properties/Resources.resx (Encoding: Shift-JIS (CP932), Lines: 52)
  L14: [ResxData] name="ERR_LOT_SHORTAGE" value="引当可能在庫数を超えています。"
  L18: [ResxData] name="ERR_INVALID_QTY" value="引当数量には0より大きい数値を入力してください。"
  L22: [ResxData] name="ERR_LOT_EXPIRED" value="有効期限切れのロットは引当できません。"
  L26: [ResxData] name="WARN_UNSAVED_CHANGES" value="未保存の引当変更があります。"
  L30: [ResxData] name="INFO_ALLOCATE_DONE" value="在庫引当を確定しました。"

### [CS] WarehouseClient.Wpf/ViewModels/StockAllocationViewModel.cs (Encoding: UTF-8 (BOM), Lines: 115)
  L15: public class StockAllocationViewModel : BaseViewModel
  L24: public ObservableCollection<StockLotRowViewModel> AllocationItems { get; set; }
  L26: public StockLotRowViewModel SelectedAllocation
  L28: public string InputAllocateQty
  L30: public string StatusMemo
  L40: SearchCommand = new RelayCommand(ExecuteSearch);
  L41: ExecuteAllocateCommand = new RelayCommand(ExecuteAllocate, CanExecuteAllocate);
  L68: private void ExecuteAllocate()
  L86: MessageBox.Show("在庫引当を確定しますか？", "確認", MessageBoxButton.YesNo, MessageBoxImage.Question)

### [XAML] WarehouseClient.Wpf/Views/StockAllocationWindow.xaml (Encoding: UTF-8 (BOM), Lines: 82)
  L1: <Window x:Class="WarehouseClient.Wpf.Views.StockAllocationWindow"
  L6: Title="在庫引当・出荷検品" Height="640" Width="1024"
  L7: Loaded="Window_Loaded">
  L11: <KeyBinding Key="F5" Command="{Binding ExecuteAllocateCommand}" />
  L17: <conv:QuantityWarningBrushConverter x:Key="QtyWarnBrushConverter" />
  L29: <DataGrid x:Name="AllocationGrid" ItemsSource="{Binding AllocationItems}" SelectedItem="{Binding SelectedAllocation, Mode=TwoWay}" SelectionChanged="AllocationGrid_SelectionChanged"
  L39: Binding="{Binding RemainQty, StringFormat=N2}"
  L42: Background="{Binding RemainQty, Converter={StaticResource QtyWarnBrushConverter}}"
  L58: <TextBox x:Name="TxtAllocateQty" Width="120" MaxLength="10" Text="{Binding InputAllocateQty}" />
  L63: <TextBox x:Name="TxtStatusMemo" Width="280" Text="{Binding StatusMemo, Mode=TwoWay}" />
  L69: <Button Content="引当確定 (F5)" Command="{Binding ExecuteAllocateCommand}" />
  L71: <Button x:Name="BtnPrintSlip" Content="検品票印刷" Click="BtnPrintSlip_Click" />

### [CS] WarehouseClient.Wpf/Views/StockAllocationWindow.xaml.cs (Encoding: UTF-8 (BOM), Lines: 72)
  L14: public partial class StockAllocationWindow : Window
  L18: private void Window_Loaded(object sender, RoutedEventArgs e)
  L21: this.DataContext = new StockAllocationViewModel();
  L35: private void AllocationGrid_SelectionChanged(object sender, SelectionChangedEventArgs e)
  L53: private void BtnPrintSlip_Click(object sender, RoutedEventArgs e)
  L59: dlg.ShowDialog();
```

### 2-2. プロンプト0 実行結果：『`00_ソース解析レポート.md`』完成サンプル

上記の `raw_index.txt` を Web版 M365 Copilot Chat（Think Deeper モード）へ添付し、全シナリオ共通の **プロンプト0** を実行して得られた出力をプロジェクトフォルダへ保存する（以降の全調査で使い回す）。

```markdown
# 00_ソース解析レポート（WarehouseClient.Wpf）

## 1. アーキテクチャ概要
- **技術基盤**: C# 7.3 / .NET Framework 4.8 / WPF デスクトップアプリ（DIコンテナ未使用）
- **画面層（ハイブリッド構造）**:
  - `.xaml` + `.xaml.cs`（コードビハインド）と `ViewModel`（`: BaseViewModel`）が**同一画面内に混在**している。
  - ボタン操作やショートカットキー（`F5`）は `RelayCommand` へ移行しつつ、`Window_Loaded` での `DataContext` 生成、`DataGrid.SelectionChanged` でのUIコントロール直接操作、`BtnPrintSlip_Click` での `ShowDialog()` 直呼びが `.xaml.cs` 側に残存。
  - ViewModel 内からも確認ダイアログで `MessageBox.Show()` を直接呼び出す実装方針。
- **業務ロジック層**: `*Logic.cs` が `DbExecutor` を受け取り、`new *Dao(executor)` を生成して呼び出す。
- **DBアクセス層・共通基盤**:
  - 社内独自ラッパー `Common/DbExecutor.cs` を使用（`BeginTran` / `CommitTran` / `RollbackTran` / `ExecuteQueryDataTable` / `ExecuteStoredProc`）。
  - `Dao` 層は `StringBuilder` によるパラメータ化動的SQL、およびストアドプロシージャ（`usp_AllocateLotStock` 等）＋型なし `DataTable`/`DataRow` 返却で構成。
- **定数・メッセージ定義・文字コード**: `Properties/Resources.resx` で管理。`.cs`/`.resx` の約半数が Shift-JIS（CP932）で保存されているため、Copilot投入時は必ず `Convert-SourceToUtf8Text.ps1` 経由で BOMなしUTF-8 化すること。

## 2. 画面・機能別のファイルマッピング表
| 機能/画面名 | メインファイルパス | 役割と主要アクション/イベント/コマンド概要 | 主な関連クラス・リソース |
| :--- | :--- | :--- | :--- |
| 在庫引当・出荷検品画面 (`Title="在庫引当・出荷検品"`) | `WarehouseClient.Wpf/Views/StockAllocationWindow.xaml`<br>`WarehouseClient.Wpf/Views/StockAllocationWindow.xaml.cs` | `Window_Loaded` で VM 初期化、`AllocationGrid_SelectionChanged` でメモ欄操作、`BtnPrintSlip_Click` で検品票 `ShowDialog()`、`F5`/`Command` で `ExecuteAllocateCommand` 実行 | `StockAllocationViewModel`<br>`QuantityWarningBrushConverter`<br>`StockAllocationLogic`<br>`StockDao`<br>`PrintPreviewDialog` |

## 3. 共通基盤・バリデーション・メッセージ定義・DB接続関連の重要ファイル一覧
- `WarehouseClient.Wpf/Common/BaseViewModel.cs`: `INotifyPropertyChanged`（`OnPropertyChanged`/`SetProperty`）および `RelayCommand` 実装
- `WarehouseClient.Wpf/Common/DbExecutor.cs`: 独自DB接続・トランザクション・ストアド実行ラッパー
- `WarehouseClient.Wpf/Converters/QuantityWarningBrushConverter.cs`: 引当残数に応じた背景色変換（`IValueConverter`）
- `WarehouseClient.Wpf/Properties/Resources.resx`: `ERR_LOT_SHORTAGE` / `ERR_INVALID_QTY` / `ERR_LOT_EXPIRED` / `WARN_UNSAVED_CHANGES` / `INFO_ALLOCATE_DONE`
- `WarehouseClient.Wpf/App.config`: 接続文字列・アプリ設定（投入時はマスク済版を使用）
```

---

## 3. Step 1 実例：前処理済み投入データ抜粋とプロンプト1出力

> 💡 **このステップでやっていること（ひとこと要約）**：小さく抜粋した設計書・Q&A・NGテスト6件と「案内地図」だけをAIに見せ、「この6件を調べるのに必要なファイルはどれ？」と **5〜8ファイルだけ指名** させます。
> 指名されたファイル一式（`.xaml.cs` 含む）をPowerShellで文字化けしないUTF-8 `.txt` へ変換して次の突合に備えます。

### 3-1. 前処理済み資料の準備（合計 100〜150KB 以内）

1. **画面設計書（対象シートのみPDF出力：`画面設計書_在庫引当出荷検品_v2.1.pdf`）**
   - 「在庫引当・出荷検品画面」シートのみ選択して PDF 化（「すべての列を1ページに印刷」「行高自動調整」適用、吹き出し番号①〜⑥と項目定義表を1枚の視覚情報として保持）。
   - 主要抜粋：吹き出し①「ロット一覧グリッド」、吹き出し②「引当数量入力欄（数値・小数2桁まで、10文字制限）」、吹き出し③「`F5` キーまたは確定ボタンで即座に入力値で引当確定」、吹き出し⑤「行背景色警告：**引当後の残数が10未満の場合に黄色**」、吹き出し⑥「検品票印刷（モーダル表示）」。
2. **`Q&A合意抜粋.txt`（有効行のみフィルタ、取消線行除外）**
   ```text
   Q&A_No	対象機能	決定日	質問内容	回答・合意内容
   Q&A-08	在庫引当	2026-11-18	確認ダイアログは業務標準の共通ポップアップか？	既存の MessageBox.Show（はい/いいえ）直呼びのままとする。IDialogService 等へのリファクタは不要。
   Q&A-14	在庫引当	2026-11-25	警告色の条件は「残数10未満」か「引当率90%以上」か？	【要確認保留→合意】運用会議で「引当率90%以上（ALLOCATED / AVAILABLE >= 0.9）で黄色」へ変更方針となったが、設計書反映調整中。
   Q&A-19	在庫引当	2026-11-28	有効期限切れロットは検索に出すか？	一覧には表示するが、引当確定押下時に ERR_LOT_EXPIRED エラーとして引当不可とする。
   ```
3. **`DB_メッセージ定義抜粋.txt`**
   - `T_STOCK_LOT`（`LOT_NO VARCHAR(20)`, `EXPIRY_DATE DATE`, `AVAILABLE_QTY DECIMAL(10,2)`, `ALLOCATED_QTY DECIMAL(10,2)`, `LAST_ALLOCATED_AT DATETIME NULL`, `REMARKS NVARCHAR(200) NULL`）、`T_ALLOCATION_RESULT`、および `Properties/Resources.resx` の5定数（`ERR_LOT_SHORTAGE`, `ERR_INVALID_QTY`, `ERR_LOT_EXPIRED`, `WARN_UNSAVED_CHANGES`, `INFO_ALLOCATE_DONE`）。
4. **`ut_target_cases.txt`（単体テスト仕様書から検証対象の NG・未確認 6件のみ TSV 抜粋）**
   ```text
   ケースNo	区分	テスト観点	前提データ・操作手順	期待値	実施結果	備考
   WPF-UT-004	正常系	数量入力→フォーカス移動後にF5引当確定	LOT-202612-01(期限2027/06/30, 残100.00)を選択し、数量欄に「25.00」入力→Tab移動→F5押下→確認「はい」	INFO_ALLOCATE_DONEが表示され、T_STOCK_LOT.ALLOCATED_QTY=25.00・T_ALLOCATION_RESULTに1件登録されること	確認依頼(未確定)	画面証跡・DB結果あり
   WPF-UT-009	過剰/異常	100万桁入力チェック＆ダイアログDIモック検証	上流AI生成ケース：①数量欄へ100万桁入力で例外が出ないこと。②MessageBox直呼びでなくIDialogServiceモックに置換可能であること。	①例外なしエラー表示 ②IDialogServiceモックでテスト成功すること	未実施(保留)	上流AIテスト表から流用
   WPF-UT-014	異常系	有効期限切れロットの引当抑止	期限切れロット(EXPIRY_DATE < 当日)を選択し、数量「10」を入力して引当確定を押下	ERR_LOT_EXPIRED（「有効期限切れのロットは引当できません。」）が表示され更新されないこと	NG	エラーにならず確定された（画面証跡貼付）
   WPF-UT-019	表示	引当残数警告の黄色ハイライト条件	残数100.00のロットに対し、引当残数が85.00（引当率15%、残数>=10）と9.00（残数<10）の境界表示を確認	Q&A-14に基づき引当率90%以上で黄色になること（※設計書は残数10未満記載）	NG	残数9で黄色、引当率90%でも白のまま
   WPF-UT-023	操作/境界	数量入力直後のフォーカス未移動F5押下	数量欄が初期値「10」の状態で「30」へ書き換え、Tab等でフォーカスを移さず即F5キー押下→確認「はい」	入力中の新値「30」で引当確定されること	NG	確認ダイアログは出たがDBに「10」が登録された
   WPF-UT-027	異常/選択	検品実績なし（NULL項目あり）ロット選択・再検索	LAST_ALLOCATED_ATおよびREMARKSがNULLのロットを選択し、続けて別検索を実行してグリッド行を切り替え	例外が発生せず、選択行のメモが正しく切り替わること	NG	InvalidCastException / NullReferenceException発生
   ```

### 3-2. プロンプト1の実行と Copilot の回答例（指名ファイル提示）

上記の4資料（`00_ソース解析レポート.md`、`画面設計書_在庫引当出荷検品_v2.1.pdf`、`Q&A合意抜粋.txt`、`DB_メッセージ定義抜粋.txt`、`ut_target_cases.txt`）を添付し、[第5章（シナリオ2）の確定プロンプト1](../docs/05_unit-test-4way-verification.md) を実行する。

> **Copilot（Think Deeper）のプロンプト1 回答例**
>
> **1. ドキュメント間の食い違い・曖昧箇所の事前検出**
> - **警告背景色の閾値矛盾（`WPF-UT-019` 関連）**：画面設計書PDF（吹き出し⑤）では「残数10未満で黄色」とある一方、`Q&A合意抜粋.txt`（Q&A-14）では「引当率90%以上で黄色（設計書反映調整中）」と記載されており、双方で判定条件が食い違っています。
> - **過剰品質・設計方針矛盾の疑い（`WPF-UT-009` 関連）**：`Q&A-08` では `MessageBox.Show` 直呼び維持が合意されているにもかかわらず、テストケース `WPF-UT-009` は `IDialogService` モック可能であることを要求しています。
>
> **2. 全文を読み込むべきソースコード一覧（優先度順・8ファイル）**
> ※WPFハイブリッド構成のため、`.xaml` だけでなく **`.xaml.cs`（コードビハインド）を省略せずセットで指名** します。
> 1. `WarehouseClient.Wpf/Views/StockAllocationWindow.xaml`（`{Binding}`、`UpdateSourceTrigger`、`Converter`、`KeyBinding`、`DataGrid` の `SelectionChanged` 定義確認）
> 2. `WarehouseClient.Wpf/Views/StockAllocationWindow.xaml.cs`（`AllocationGrid_SelectionChanged` のUI直書き処理・`null` ガード有無確認）
> 3. `WarehouseClient.Wpf/ViewModels/StockAllocationViewModel.cs`（`InputAllocateQty`、`SelectedAllocation`、`StatusMemo`、`ExecuteAllocate`、ダイアログ呼出確認）
> 4. `WarehouseClient.Wpf/Converters/QuantityWarningBrushConverter.cs`（黄色ハイライトの閾値ロジック確認）
> 5. `WarehouseClient.Wpf/Logics/StockAllocationLogic.cs`（有効期限チェック `ERR_LOT_EXPIRED`・在庫チェック実装確認）
> 6. `WarehouseClient.Wpf/Dao/StockDao.cs`（`DataRow` からの値取得時の `DBNull.Value` ガード・`StringBuilder` SQL確認）
> 7. `WarehouseClient.Wpf/Properties/Resources.resx`（エラー／完了メッセージ実文言確認）
> 8. `WarehouseClient.Wpf/Common/BaseViewModel.cs`（`SetProperty` / `RelayCommand` の挙動確認）

### 3-3. `Convert-SourceToUtf8Text.ps1` による指名ファイル一括変換と抜粋

Copilotが返した8ファイルの一覧をそのままコピーし、[Convert-SourceToUtf8Text.ps1](../scripts/Convert-SourceToUtf8Text.ps1) に渡して **BOMなしUTF-8** の `nominated_sources_utf8.txt` を生成する（Shift-JIS の `StockDao.cs` や `Resources.resx` も文字化けゼロで自動変換される）。

```powershell
$nominated = @'
WarehouseClient.Wpf/Views/StockAllocationWindow.xaml
WarehouseClient.Wpf/Views/StockAllocationWindow.xaml.cs
WarehouseClient.Wpf/ViewModels/StockAllocationViewModel.cs
WarehouseClient.Wpf/Converters/QuantityWarningBrushConverter.cs
WarehouseClient.Wpf/Logics/StockAllocationLogic.cs
WarehouseClient.Wpf/Dao/StockDao.cs
WarehouseClient.Wpf/Properties/Resources.resx
WarehouseClient.Wpf/Common/BaseViewModel.cs
'@
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Convert-SourceToUtf8Text.ps1 -SolutionRoot "C:\Work\WarehouseClient" -Paths $nominated
```

生成された `nominated_sources_utf8.txt`（合計 約19.8 KB — 100KB制限に対して十分安全圏）の主要抜粋（行番号 `L{n}:` 付き）：

```text
==== FILE: WarehouseClient.Wpf/Views/StockAllocationWindow.xaml (Encoding: UTF-8 (BOM), Lines: 82) ====
L1: <Window x:Class="WarehouseClient.Wpf.Views.StockAllocationWindow"
...
L10:     <Window.InputBindings>
L11:         <KeyBinding Key="F5" Command="{Binding ExecuteAllocateCommand}" />
L12:     </Window.InputBindings>
L16:     <Window.Resources>
L17:         <conv:QuantityWarningBrushConverter x:Key="QtyWarnBrushConverter" />
L18:     </Window.Resources>
...
L28:         <DataGrid x:Name="AllocationGrid"
L29:                   ItemsSource="{Binding AllocationItems}"
L30:                   SelectedItem="{Binding SelectedAllocation, Mode=TwoWay}"
L31:                   SelectionChanged="AllocationGrid_SelectionChanged"
L32:                   AutoGenerateColumns="False" IsReadOnly="True">
L38:             <DataGridTextColumn Header="引当可能残" Binding="{Binding RemainQty, StringFormat=N2}">
L41:                 <DataGridTextColumn.CellStyle>
L42:                     <Style TargetType="DataGridCell">
L43:                         <Setter Property="Background" Value="{Binding RemainQty, Converter={StaticResource QtyWarnBrushConverter}}" />
L44:                     </Style>
L45:                 </DataGridTextColumn.CellStyle>
L46:             </DataGridTextColumn>
...
L58:         <TextBox x:Name="TxtAllocateQty" Width="120" MaxLength="10" Text="{Binding InputAllocateQty}" />
L63:         <TextBox x:Name="TxtStatusMemo" Width="280" Text="{Binding StatusMemo, Mode=TwoWay}" />
L69:         <Button Content="引当確定 (F5)" Command="{Binding ExecuteAllocateCommand}" />
L71:         <Button x:Name="BtnPrintSlip" Content="検品票印刷" Click="BtnPrintSlip_Click" />
==== END FILE: WarehouseClient.Wpf/Views/StockAllocationWindow.xaml ====

==== FILE: WarehouseClient.Wpf/Views/StockAllocationWindow.xaml.cs (Encoding: UTF-8 (BOM), Lines: 72) ====
L35:         private void AllocationGrid_SelectionChanged(object sender, SelectionChangedEventArgs e)
L36:         {
L37:             var vm = this.DataContext as StockAllocationViewModel;
L38:             // 初期コードビハインド時代のメモ表示処理が残存（SelectedItem == null 考慮漏れ・VM競合）
L39:             var selected = AllocationGrid.SelectedItem as StockLotRowViewModel;
L44:             TxtStatusMemo.Text = string.Format("{0} / {1}", selected.LotNo, selected.Remarks);
L49:         }
==== END FILE: WarehouseClient.Wpf/Views/StockAllocationWindow.xaml.cs ====

==== FILE: WarehouseClient.Wpf/Converters/QuantityWarningBrushConverter.cs (Encoding: UTF-8 (BOM), Lines: 40) ====
L14:         public object Convert(object value, Type targetType, object parameter, CultureInfo culture)
L15:         {
L22:             if (value is decimal remainQty && remainQty < 10m)
L23:             {
L24:                 return Brushes.LightYellow;
L25:             }
L26:             return Brushes.Transparent;
L27:         }
==== END FILE: WarehouseClient.Wpf/Converters/QuantityWarningBrushConverter.cs ====

==== FILE: WarehouseClient.Wpf/Logics/StockAllocationLogic.cs (Encoding: Shift-JIS (CP932), Lines: 78) ====
L38:         public AllocationResult AllocateStock(StockLotRowViewModel lot, decimal allocateQty, DateTime targetDate, string userId)
L39:         {
L42:             if (lot.ExpiryDate.Date < targetDate.Date)
L43:             {
L44:                 return AllocationResult.Fail(Properties.Resources.ERR_LOT_EXPIRED);
L45:             }
L52:             if (allocateQty > lot.RemainQty)
L53:             {
L54:                 return AllocationResult.Fail(Properties.Resources.ERR_LOT_SHORTAGE);
L55:             }
==== END FILE: WarehouseClient.Wpf/Logics/StockAllocationLogic.cs ====

==== FILE: WarehouseClient.Wpf/Dao/StockDao.cs (Encoding: Shift-JIS (CP932), Lines: 95) ====
L68:                 list.Add(new StockLotRowViewModel
L69:                 {
L70:                     LotNo = row["LOT_NO"].ToString(),
L72:                     AvailableQty = Convert.ToDecimal(row["AVAILABLE_QTY"]),
L74:                     AllocatedQty = Convert.ToDecimal(row["ALLOCATED_QTY"]),
L76:                     Remarks = row["REMARKS"].ToString(),
L77:                     LastAllocatedAt = Convert.ToDateTime(row["LAST_ALLOCATED_AT"])
L78:                 });
==== END FILE: WarehouseClient.Wpf/Dao/StockDao.cs ====
```

---

## 4. Step 2 実例：プロンプト2出力（「すべてを疑う4点突合」結果テーブル）

> 💡 **このステップでやっていること（ひとこと要約）**：AIが指名した8ファイルの実ソースと、画面スクショ（`Win + Shift + S` → チャット欄へ `Ctrl + V` 直貼り）を渡し、「テスト・証跡・設計書・ソースのどこに誤りがあるか」を根拠付きで5区分へ一括仕分けしてもらいます。
> 人間は表に並んだファイル名と行番号を見て Yes/No を確認するだけで、不要な調査や過剰テストをすぐ切り分けられます。

`nominated_sources_utf8.txt` の添付に加え、`Win + Shift + S` で切り取った `WPF-UT-004`、`WPF-UT-014`、`WPF-UT-019`、`WPF-UT-023`、`WPF-UT-027` の画面証跡画像をチャット欄へ直接 `Ctrl + V` 貼付し、さらに `WPF-UT-004` のテスト後 `T_ALLOCATION_RESULT` / `T_STOCK_LOT` DB SELECT TSV を添えて、確定 **プロンプト2** を実行する。

> **Copilot（Think Deeper）のプロンプト2 回答例（5区分①〜⑤完全網羅・全6ケース）**

| ケースNo | 判定区分 | 突合した根拠（設計書・ソース・直貼り画像/DB証跡） | テスト担当者（またはPM）へそのまま返せるフィードバックコメント案 |
| :--- | :--- | :--- | :--- |
| **WPF-UT-004** | **① 妥当（問題なし）** | ・**設計書**：画面設計書PDF吹き出し②③および `Resources.resx` L30 `INFO_ALLOCATE_DONE`（「在庫引当を確定しました。」）と一致。<br>・**ソース**：`StockAllocationWindow.xaml` L58・L69、`StockAllocationViewModel.cs` L68〜L105、`StockAllocationLogic.cs` L38〜L60 の登録処理が正常動作（Tab移動で `LostFocus` が発火したため値反映済み）。<br>・**証跡**：直貼り画面画像で `INFO_ALLOCATE_DONE` 表示、添付の `T_STOCK_LOT` SELECT TSV で `ALLOCATED_QTY = 25.00`、`T_ALLOCATION_RESULT` 1件登録を確認。 | 【確認完了】画面設計書・C#実装・画面キャプチャ・DB更新結果（`ALLOCATED_QTY = 25.00`）の4点がすべて整合しています。本ケースは「OK」としてクローズしてください。 |
| **WPF-UT-009** | **② テストケース・前提自体の誤り・過剰品質** | ・**設計書/Q&A**：画面設計書吹き出し②で数量入力は数値10文字制限（`MaxLength="10"`）であり、倉庫端末運用で100万桁入力は発生し得ない。また `Q&A-08` にて確認ダイアログは「既存の `MessageBox.Show` 直呼び維持・`IDialogService` 化不要」と合意済み。<br>・**ソース**：`StockAllocationWindow.xaml` L58 に `MaxLength="10"` 実装済み、`StockAllocationViewModel.cs` L86 は `Q&A-08` 準拠の実装。 | 【対象外化・ケース見直し依頼】`WPF-UT-009` は上流AI生成由来の過剰品質ケースです。①`MaxLength="10"` により100万桁入力はUI上発生しない点、②`Q&A-08` で `MessageBox.Show` 直呼び維持が合意済み（`IDialogService` 化不要）である点の2点から、PM合意基準に基づき**テスト対象外（②）**へ変更をお願いします。 |
| **WPF-UT-014** | **③ テスト実施ミス・エビデンス不備** | ・**ソース**：`StockAllocationLogic.cs` L42〜L44 に `if (lot.ExpiryDate.Date < targetDate.Date) return AllocationResult.Fail(Properties.Resources.ERR_LOT_EXPIRED);` が正しく実装されている。<br>・**証跡画像**：チャット直貼りした `WPF-UT-014` の画面画像を読み取ると、選択中ロット行の「有効期限」列が **`2027/03/31`（未来日）** となっており、そもそも有効期限切れデータでテストされていない。また異常系抑止確認としての `T_ALLOCATION_RESULT` SELECT TSV も未添付。 | 【再テスト依頼】ソース（`StockAllocationLogic.cs` L42〜L44）には有効期限切れチェックが正しく実装されています。ご貼付の画面画像では選択ロットの有効期限が未来日（`2027/03/31`）になっており、初期データ準備ミスと考えられます。`T_STOCK_LOT.EXPIRY_DATE` を過去日に更新したデータで再実施し、エラー画面キャプチャおよび更新されていない `T_ALLOCATION_RESULT` のSELECT結果を添えてご返却ください。 |
| **WPF-UT-019** | **④ 設計書間の矛盾・仕様要確認** | ・**設計書間の矛盾**：画面設計書PDF（吹き出し⑤）では「引当後の**残数が10未満**で黄色」と明記されている一方、`Q&A-14` では「**引当率90%以上**（`ALLOCATED / AVAILABLE >= 0.9`）で黄色へ変更方針（設計書反映調整中）」と記載されており、正解仕様が確定していない。<br>・**ソース**：`StockAllocationWindow.xaml` L43 は単一の `RemainQty` だけを `QuantityWarningBrushConverter.cs`（L22 `remainQty < 10m`）へ渡しており、設計書PDF基準で実装されている。 | 【PM/リーダーへ仕様確認】`WPF-UT-019` の警告色（黄色）条件について、画面設計書PDF（吹き出し⑤：「残数10未満」）と `Q&A-14`（「引当率90%以上・設計書反映調整中」）で仕様が矛盾しています。現状コードは設計書PDF側の「残数10未満」で実装されていますが、正式仕様を `Q&A-14` の「引当率90%以上」へ変更（`IMultiValueConverter` 化または行ViewModelへの警告フラグ追加）すべきかご判断をお願いします。 |
| **WPF-UT-023** | **⑤ ソースの不具合（要修正）** | ・**設計書**：画面設計書吹き出し③で「`F5` キー押下時は即座に入力欄の最新値で引当確定する」仕様。<br>・**ソース**：`StockAllocationWindow.xaml` L58 `<TextBox x:Name="TxtAllocateQty" ... Text="{Binding InputAllocateQty}" />` に **`UpdateSourceTrigger=PropertyChanged` が指定されていない**。WPFの `TextBox.Text` は既定が `LostFocus` のため、`F5`（L11 `KeyBinding`）やフォーカスを奪わないコマンド発火では直前の入力値 `30` が `ViewModel.InputAllocateQty` に反映されず、古い値 `10` で実行される。<br>・**証跡**：直貼り画像で数量欄表示は `30` なのに確定処理・DBが `10` である現象と完全一致。 | 【ソース修正対象】バインディングの `UpdateSourceTrigger` 指定漏れによる不具合（⑤）です。`StockAllocationWindow.xaml` L58 に `UpdateSourceTrigger=PropertyChanged` が未設定のため、`TextBox` 入力直後にフォーカス移動せず `F5` を押すと古い値が使われます。次のプロンプト3にて最小差分修正コードを作成し、改修後に再テストを実施します。 |
| **WPF-UT-027** | **⑤ ソースの不具合（要修正）** | ・**ソース（2箇所の複合バグ）**：<br>  1. `StockAllocationWindow.xaml.cs` L39〜L44 の `AllocationGrid_SelectionChanged` が `SelectedItem` の **`null` ガードなし** で `selected.LotNo` にアクセスし、再検索等で選択解除された瞬間に `NullReferenceException` を起こす。さらにコードビハインドから `TxtStatusMemo.Text` を直接書き換えて `ViewModel.StatusMemo` と競合している。<br>  2. `StockDao.cs` L77 で `Convert.ToDateTime(row["LAST_ALLOCATED_AT"])` を **`DBNull.Value` チェックなし** で呼び出しており、`LAST_ALLOCATED_AT IS NULL` の未検品ロット読込時に `InvalidCastException` が発生する（L76 `row["REMARKS"]` もNULL時は `Convert.ToString` または `IsNull` ガード推奨）。 | 【ソース修正対象】ハイブリッドWPF特有のイベント競合・`null` ガード漏れ、および `DataRow` の `DBNull` 変換漏れによる不具合（⑤）です。`StockAllocationWindow.xaml.cs` L39〜L44 と `StockDao.cs` L76〜L77 を既存作法のまま最小修正します。修正後の再テストをお願いします。 |

---

## 5. Step 3 実例：プロンプト3出力（既存ハイブリッド構造厳守の最小差分）

> 💡 **このステップでやっていること（ひとこと要約）**：Step 2 で本当にコードのバグ（⑤ソースの不具合）と確定した2件だけを対象に、「今のハイブリッド構成（`.xaml.cs`＋`ViewModel`＋`DataTable`）を壊さない最小限の修正コード」と「横展開で確認すべきデグレ観点」をAIに出してもらいます。
> 大規模なMVVM純化やORM導入を避けつつ、安全・最小リスクでバグを直せます。

⑤ソース不具合と判定された `WPF-UT-023` と `WPF-UT-027` について、確定 **プロンプト3**（および [第6章（シナリオ3）の既存アーキテクチャ厳守制約](../docs/06_targeted-bug-investigation.md)）を実行する。

**ここで絶対に行わないこと（禁止例）**：
- `StockAllocationWindow.xaml.cs` を全廃して `Microsoft.Xaml.Behaviors.Wpf` の `EventToCommand` を導入する。
- `StockDao.cs` の `DataTable` / `DataRow` 処理を Dapper や Entity Framework へ書き換える。
- `MessageBox.Show` や `ShowDialog` を `IDialogService` へ全面リファクタリングする。

### 5-1. `WPF-UT-023` の最小差分修正（XAML 1行の修正）

- **修正ファイル**：`WarehouseClient.Wpf/Views/StockAllocationWindow.xaml`（L58）

```xml
<!-- 【変更前】L58（既定の UpdateSourceTrigger=LostFocus により F5 押下時に未反映） -->
<TextBox x:Name="TxtAllocateQty" Width="120" MaxLength="10" Text="{Binding InputAllocateQty}" />

<!-- 【変更後】L58（入力即時反映させ、フォーカス未移動の F5 / ツールバー押下でも最新値で確定） -->
<TextBox x:Name="TxtAllocateQty" Width="120" MaxLength="10"
         Text="{Binding InputAllocateQty, UpdateSourceTrigger=PropertyChanged}" />
```

### 5-2. `WPF-UT-027` の最小差分修正（`.xaml.cs` と `StockDao.cs` の既存作法厳守修正）

- **修正ファイル①**：`WarehouseClient.Wpf/Views/StockAllocationWindow.xaml.cs`（L35〜L49）
  - 既存のハイブリッド構造（`AllocationGrid_SelectionChanged` イベントの存在）は維持したまま、`null` ガードを追加し、UIコントロール直書き（`TxtStatusMemo.Text = ...`）をやめて `vm.StatusMemo` 経由でバインディングと整合させる。

```csharp
// 【変更前】L35-L49
private void AllocationGrid_SelectionChanged(object sender, SelectionChangedEventArgs e)
{
    var vm = this.DataContext as StockAllocationViewModel;
    // 初期コードビハインド時代のメモ表示処理が残存（SelectedItem == null 考慮漏れ・VM競合）
    var selected = AllocationGrid.SelectedItem as StockLotRowViewModel;
    TxtStatusMemo.Text = string.Format("{0} / {1}", selected.LotNo, selected.Remarks);
}

// 【変更後】L35-L52（最小差分：nullガード追加＋VMプロパティ経由へ統一しバインド競合解消）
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

- **修正ファイル②**：`WarehouseClient.Wpf/Dao/StockDao.cs`（L68〜L79）
  - 既存の `DataTable` / `DataRow` マッピング構造および C# 7.3 互換性をそのまま維持し、`row.IsNull(...)` による `DBNull.Value` ガードを追加する（`StockLotRowViewModel.LastAllocatedAt` が `DateTime?` である前提、もし非Nullableなら設計確認の上で型整合を取る）。

```csharp
// 【変更前】L68-L78
list.Add(new StockLotRowViewModel
{
    LotNo = row["LOT_NO"].ToString(),
    AvailableQty = Convert.ToDecimal(row["AVAILABLE_QTY"]),
    AllocatedQty = Convert.ToDecimal(row["ALLOCATED_QTY"]),
    Remarks = row["REMARKS"].ToString(),
    LastAllocatedAt = Convert.ToDateTime(row["LAST_ALLOCATED_AT"])
});

// 【変更後】L68-L81（DBNull.Value 安全ガード追加）
list.Add(new StockLotRowViewModel
{
    LotNo = row.IsNull("LOT_NO") ? string.Empty : row["LOT_NO"].ToString(),
    AvailableQty = row.IsNull("AVAILABLE_QTY") ? 0m : Convert.ToDecimal(row["AVAILABLE_QTY"]),
    AllocatedQty = row.IsNull("ALLOCATED_QTY") ? 0m : Convert.ToDecimal(row["ALLOCATED_QTY"]),
    Remarks = row.IsNull("REMARKS") ? string.Empty : row["REMARKS"].ToString(),
    LastAllocatedAt = row.IsNull("LAST_ALLOCATED_AT") ? (DateTime?)null : Convert.ToDateTime(row["LAST_ALLOCATED_AT"])
});
```

### 5-3. デグレ防止・横展開影響チェックリスト

| 点検観点 | 確認すべきファイル・箇所 | 再テスト観点（横展開） |
| :--- | :--- | :--- |
| **`UpdateSourceTrigger` 変更影響** | `StockAllocationWindow.xaml` L58 | 小数点入力途中（例：`"12."`）に `InputAllocateQty`（`string` 型）が毎打鍵更新されても、入力途中にエラー表示や自動リセットが走らないこと（数値変換が `ExecuteAllocate` 実行時のみであることを確認済み）。また同一画面・他画面の数値 `TextBox`（Fキー連動対象）にも同様の `LostFocus` 漏れがないか `raw_index.txt` で横断検索すること。 |
| **`StatusMemo` と `PrintPreviewDialog`** | `StockAllocationWindow.xaml.cs` L53〜L68（`BtnPrintSlip_Click`） | `AllocationGrid` で行未選択（`SelectedAllocation == null`）の状態で「検品票印刷」ボタンを押した際、L57 `vm.SelectedAllocation.LotNo` で `NullReferenceException` にならないか（未選択時はボタン非活性またはガードが必要か）を併せて確認する。 |
| **`LastAllocatedAt` の型変更波及** | `StockLotRowViewModel` 利用画面・`StockAllocationLogic.cs` | `LastAllocatedAt` を `DateTime?` として扱う場合、画面XAML上の `StringFormat` バインディングや別画面の比較ロジックで `.Value` 参照による例外が起きないか `raw_index.txt` で呼び出し元を確認する。 |
| **文字コード保存ルール** | `StockDao.cs`（Shift-JIS） | 既存が Shift-JIS（CP932）保存のファイルを Visual Studio で編集・保存する際、差分ノイズや文字化けを防ぐため既存エンコーディング方針に合わせて保存・ビルド確認すること。 |

---

## 6. まとめ：WPF ハイブリッド現場で効く3つの鉄則

1. **WPF では `.xaml.cs` を絶対に外さない**：Copilot に「WPF」とだけ伝えると純粋 MVVM を想定して `.xaml.cs` を読み落とす。`Extract-CSharpSourceIndex.ps1` で `SelectionChanged=` や `Click=` を可視化し、必ず `.xaml`＋`.xaml.cs`＋`ViewModel.cs`＋`Converter.cs` をセットで指名させる。
2. **「画面に値が出ているのに古い値で登録される」は `UpdateSourceTrigger` を真っ先に疑う**：`TextBox.Text` の既定値 `LostFocus` と `KeyBinding`（`F5` 等）／ツールバーの相性罠は、C# ロジックだけ見ても絶対に見つからない。
3. **既存ハイブリッド作法を守る指摘は②、実害バグだけ⑤**：`MessageBox.Show` 直呼びやコードビハインド残存に対する「理想論リファクタ指摘」は PM 合意の下で **②過剰品質** として切り捨て、開発者の工数を真のバグ（`WPF-UT-023` / `WPF-UT-027`）の最小修正へ集中させる。

---

**次のおすすめドキュメント**
- [トップページ（README.md）](../README.md) / [実作業用チートシート（CHEATSHEET.md）](../CHEATSHEET.md)
- [ASP.NET MVC 編実践サンプル（sample_mvc_analysis_and_4way.md）](sample_mvc_analysis_and_4way.md)
- [第5章（シナリオ2）：解析レポート起点のファイル指名＋単体テスト4点突合](../docs/05_unit-test-4way-verification.md)
