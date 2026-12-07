# 【WPF ハイブリッド入門】『WarehouseClient.Wpf』練習キット作成 ＆ 初回共通 Step 0 ウォークスルー

> **ナビゲーション**：[トップ（README）](../README.md) ｜ [🔰 第0章：AI駆動開発の超入門ガイド](../docs/00_onboarding-for-beginners.md) ｜ [1ページ実作業チートシート](../CHEATSHEET.md) ｜ [第3章：アーキテクチャ別プレイブック](../docs/03_architecture-playbook.md)
>
> **同スタック（20系 WPF ハイブリッド）実践シナリオ**：**本ページ（20：準備＆Step 0）** ｜ [21：シナリオ1（逆引き設計書・チェック表精査）](21_wpf_scenario1_reverse_design.md) ｜ [22：シナリオ2（単体テスト4点突合）](22_wpf_scenario2_unit_test_4way.md) ｜ [23：シナリオ3（不具合調査＆最小修正）](23_wpf_scenario3_bug_investigation.md)
>
> **他スタックのオンボーディング**：[10：ASP.NET MVC 編（OrderFlow.Web）](10_mvc_onboarding.md) ｜ [30：Spring Boot 編（ProcureFlow）](30_springboot_onboarding.md)

---

> [!TIP]
> **まずは「読むだけ（5分）」でも大歓迎です！**
> このページでは、国内SIの保守案件で非常に多い **「コードビハインド（`.xaml.cs`）＋ MVVM（`ViewModel`）混在の WPF ハイブリッド画面」** を題材に、最初の1回だけ行う **Step 0（目次抽出 `raw_index.txt` → 案内地図 `00_ソース解析レポート.md` 作成）** を体験します。
> 1. そのまま上から紙芝居のように眺めるだけでも、WPF特有の罠と対処の流れが100%わかります。
> 2. 手元で試したい方は、下の **「練習キット一括生成コマンド」** を Windows PowerShell 5.1 にコピペすると、デスクトップに安全な練習専用フォルダ（`ai_playbook_practice\20_wpf_WarehouseClient`）が1発で作られます。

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

下のコードブロックを **Windows PowerShell 5.1** に貼り付けて実行すると、デスクトップの `ai_playbook_practice\20_wpf_WarehouseClient` 配下に、上記 9つのソースファイル（うち3つは実際に Shift-JIS 保存）と、**共通資料3点＋シナリオ1〜3の入力ファイル3点** がすべて生成されます。

> **安心ポイント**：デスクトップに練習専用フォルダを1つ作るだけで、既存のファイルやリポジトリには一切触れません。練習後は下の1行お片付けコマンドで綺麗に消せます。

```powershell
# ============================================================
# 20系 WPF ハイブリッド練習キット一括作成（Windows PowerShell 5.1 対応）
# 作成先: Desktop\ai_playbook_practice\20_wpf_WarehouseClient
# ============================================================
$baseDir = Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\20_wpf_WarehouseClient'
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$sjis = [System.Text.Encoding]::GetEncoding(932)

$projRoot = Join-Path $baseDir 'WarehouseClient.Wpf'
foreach ($sub in @('Common', 'Converters', 'Dao', 'Logics', 'Properties', 'ViewModels', 'Views')) {
    New-Item -ItemType Directory -Path (Join-Path $projRoot $sub) -Force | Out-Null
}

# 1. Common/BaseViewModel.cs (57行・UTF-8)
$baseVmCode = @'
using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Runtime.CompilerServices;
using System.Windows.Input;

namespace WarehouseClient.Wpf.Common
{
    /// <summary>画面ViewModel共通基底クラス（INotifyPropertyChanged実装）</summary>
    public abstract class BaseViewModel : INotifyPropertyChanged
    {
        public event PropertyChangedEventHandler PropertyChanged;

        protected void OnPropertyChanged([CallerMemberName] string propertyName = null)
        {
            var handler = PropertyChanged;
            if (handler != null)
            {
                handler(this, new PropertyChangedEventArgs(propertyName));
            }
        }

        protected bool SetProperty<T>(ref T storage, T value, [CallerMemberName] string propertyName = null)
        {
            if (EqualityComparer<T>.Default.Equals(storage, value))
            {
                return false;
            }
            storage = value;
            OnPropertyChanged(propertyName);
            return true;
        }
    }

    /// <summary>簡易RelayCommand実装</summary>
    public class RelayCommand : ICommand
    {
        private readonly Action _execute;
        private readonly Func<bool> _canExecute;

        public RelayCommand(Action execute, Func<bool> canExecute = null)
        {
            _execute = execute ?? throw new ArgumentNullException(nameof(execute));
            _canExecute = canExecute;
        }

        public event EventHandler CanExecuteChanged
        {
            add { CommandManager.RequerySuggested += value; }
            remove { CommandManager.RequerySuggested -= value; }
        }

        public bool CanExecute(object parameter) => _canExecute == null || _canExecute();

        public void Execute(object parameter) => _execute();
    }
}
'@

# 2. Views/StockAllocationWindow.xaml (56行・UTF-8)
$xamlCode = @'
<Window x:Class="WarehouseClient.Wpf.Views.StockAllocationWindow"
        xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        xmlns:conv="clr-namespace:WarehouseClient.Wpf.Converters"
        Title="在庫引当・出荷検品" Height="640" Width="1024"
        Loaded="Window_Loaded">
    <Window.InputBindings>
        <KeyBinding Key="F5" Command="{Binding ExecuteAllocateCommand}" />
    </Window.InputBindings>
    <Window.Resources>
        <conv:QuantityWarningBrushConverter x:Key="QtyWarnBrushConverter" />
    </Window.Resources>
    <Grid Margin="12">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto" />
            <RowDefinition Height="*" />
            <RowDefinition Height="Auto" />
        </Grid.RowDefinitions>

        <StackPanel Grid.Row="0" Orientation="Horizontal" Margin="0,0,0,8">
            <TextBlock Text="品目コード:" VerticalAlignment="Center" Margin="0,0,6,0" />
            <TextBox x:Name="TxtItemCode" Width="140" Text="{Binding ItemCodeFilter, UpdateSourceTrigger=PropertyChanged}" />
            <Button Content="検索" Width="80" Margin="8,0,0,0" Command="{Binding SearchCommand}" />
        </StackPanel>

        <DataGrid x:Name="AllocationGrid" Grid.Row="1"
                  ItemsSource="{Binding AllocationItems}"
                  SelectedItem="{Binding SelectedAllocation, Mode=TwoWay}"
                  SelectionChanged="AllocationGrid_SelectionChanged"
                  AutoGenerateColumns="False" IsReadOnly="True">
            <DataGrid.Columns>
                <DataGridTextColumn Header="ロット番号" Binding="{Binding LotNo}" Width="140" />
                <DataGridTextColumn Header="品目コード" Binding="{Binding ItemCode}" Width="110" />
                <DataGridTextColumn Header="有効期限" Binding="{Binding ExpiryDate, StringFormat=yyyy/MM/dd}" Width="110" />
                <DataGridTextColumn Header="引当可能残" Binding="{Binding RemainQty, StringFormat=N2}" Width="110">
                    <DataGridTextColumn.CellStyle>
                        <Style TargetType="DataGridCell">
                            <Setter Property="Background" Value="{Binding RemainQty, Converter={StaticResource QtyWarnBrushConverter}}" />
                        </Style>
                    </DataGridTextColumn.CellStyle>
                </DataGridTextColumn>
                <DataGridTextColumn Header="最終検品日時" Binding="{Binding LastAllocatedAt, StringFormat=yyyy/MM/dd HH:mm}" Width="140" />
                <DataGridTextColumn Header="備考" Binding="{Binding Remarks}" Width="*" />
            </DataGrid.Columns>
        </DataGrid>

        <StackPanel Grid.Row="2" Orientation="Horizontal" Margin="0,10,0,0">
            <TextBlock Text="引当数量:" VerticalAlignment="Center" Margin="0,0,6,0" />
            <TextBox x:Name="TxtAllocateQty" Width="120" MaxLength="10" Text="{Binding InputAllocateQty}" />
            <TextBlock Text="状態メモ:" VerticalAlignment="Center" Margin="16,0,6,0" />
            <TextBox x:Name="TxtStatusMemo" Width="280" IsReadOnly="True" Text="{Binding StatusMemo, Mode=TwoWay}" />
            <Button Content="引当確定 (F5)" Width="120" Margin="16,0,0,0" Command="{Binding ExecuteAllocateCommand}" />
            <Button x:Name="BtnPrintSlip" Content="検品票印刷" Width="100" Margin="8,0,0,0" Click="BtnPrintSlip_Click" />
        </StackPanel>
    </Grid>
</Window>
'@

# 3. Views/StockAllocationWindow.xaml.cs (50行・UTF-8)
$xamlCsCode = @'
using System;
using System.Windows;
using System.Windows.Controls;
using WarehouseClient.Wpf.ViewModels;

namespace WarehouseClient.Wpf.Views
{
    /// <summary>在庫引当・出荷検品画面 コードビハインド（MVVMハイブリッド構成）</summary>
    public partial class StockAllocationWindow : Window
    {
        public StockAllocationWindow()
        {
            InitializeComponent();
        }

        private void Window_Loaded(object sender, RoutedEventArgs e)
        {
            this.DataContext = new StockAllocationViewModel();
        }

        private void AllocationGrid_SelectionChanged(object sender, SelectionChangedEventArgs e)
        {
            var vm = this.DataContext as StockAllocationViewModel;
            // 初期コードビハインド時代のメモ表示処理が残存（SelectedItem == null 考慮漏れ・VM競合）
            var selected = AllocationGrid.SelectedItem as StockLotRowViewModel;
            TxtStatusMemo.Text = string.Format("{0} / {1}", selected.LotNo, selected.Remarks);
        }

        private void BtnPrintSlip_Click(object sender, RoutedEventArgs e)
        {
            var vm = this.DataContext as StockAllocationViewModel;
            // 未選択時（SelectedAllocation == null）の null ガード漏れ
            var lotNo = vm.SelectedAllocation.LotNo;
            var dlg = new PrintPreviewDialog(lotNo);
            dlg.Owner = this;
            dlg.ShowDialog();
        }
    }

    /// <summary>検品票プレビューダイアログ（練習用スタブ）</summary>
    internal class PrintPreviewDialog : Window
    {
        public PrintPreviewDialog(string lotNo)
        {
            Title = "検品票プレビュー: " + lotNo;
            Width = 400;
            Height = 240;
        }
    }
}
'@

# 4. ViewModels/StockAllocationViewModel.cs (137行・UTF-8)
$vmCode = @'
using System;
using System.Collections.ObjectModel;
using System.Globalization;
using System.Windows;
using System.Windows.Input;
using WarehouseClient.Wpf.Common;
using WarehouseClient.Wpf.Logics;

namespace WarehouseClient.Wpf.ViewModels
{
    /// <summary>在庫引当・出荷検品画面 ViewModel</summary>
    public class StockAllocationViewModel : BaseViewModel
    {
        private readonly StockAllocationLogic _logic = new StockAllocationLogic();
        private StockLotRowViewModel _selectedAllocation;
        private string _itemCodeFilter = string.Empty;
        private string _inputAllocateQty = "10";
        private string _statusMemo = string.Empty;

        public ObservableCollection<StockLotRowViewModel> AllocationItems { get; } = new ObservableCollection<StockLotRowViewModel>();

        public StockLotRowViewModel SelectedAllocation
        {
            get { return _selectedAllocation; }
            set { SetProperty(ref _selectedAllocation, value); }
        }

        public string ItemCodeFilter
        {
            get { return _itemCodeFilter; }
            set { SetProperty(ref _itemCodeFilter, value); }
        }

        public string InputAllocateQty
        {
            get { return _inputAllocateQty; }
            set { SetProperty(ref _inputAllocateQty, value); }
        }

        public string StatusMemo
        {
            get { return _statusMemo; }
            set { SetProperty(ref _statusMemo, value); }
        }

        public ICommand SearchCommand { get; }
        public ICommand ExecuteAllocateCommand { get; }

        public StockAllocationViewModel()
        {
            SearchCommand = new RelayCommand(ExecuteSearch);
            ExecuteAllocateCommand = new RelayCommand(ExecuteAllocate, CanExecuteAllocate);
        }

        private void ExecuteSearch()
        {
            AllocationItems.Clear();
            foreach (var item in _logic.FindLots(ItemCodeFilter))
            {
                AllocationItems.Add(item);
            }
        }

        private bool CanExecuteAllocate()
        {
            return SelectedAllocation != null;
        }

        private void ExecuteAllocate()
        {
            if (SelectedAllocation == null)
            {
                return;
            }

            decimal qty;
            if (!decimal.TryParse(InputAllocateQty, NumberStyles.Number, CultureInfo.InvariantCulture, out qty) || qty <= 0m)
            {
                MessageBox.Show(Properties.Resources.ERR_INVALID_QTY, "入力エラー", MessageBoxButton.OK, MessageBoxImage.Warning);
                return;
            }

            // Q&A-08 合意により MessageBox.Show を直接呼び出す
            var confirm = MessageBox.Show("在庫引当を確定しますか？", "確認", MessageBoxButton.YesNo, MessageBoxImage.Question);
            if (confirm != MessageBoxResult.Yes)
            {
                return;
            }

            var result = _logic.AllocateStock(SelectedAllocation, qty, DateTime.Today, "WH_USER01");
            if (!result.IsSuccess)
            {
                MessageBox.Show(result.Message, "引当エラー", MessageBoxButton.OK, MessageBoxImage.Error);
                return;
            }

            SelectedAllocation.AllocatedQty += qty;
            SelectedAllocation.LastAllocatedAt = DateTime.Now;
            StatusMemo = string.Format("{0} / 引当済:{1:N2}", SelectedAllocation.LotNo, qty);
            MessageBox.Show(result.Message, "完了", MessageBoxButton.OK, MessageBoxImage.Information);
        }
    }

    /// <summary>在庫ロット明細行 ViewModel</summary>
    public class StockLotRowViewModel : BaseViewModel
    {
        private decimal _allocatedQty;
        private DateTime? _lastAllocatedAt;

        public string LotNo { get; set; }
        public string ItemCode { get; set; }
        public DateTime ExpiryDate { get; set; }
        public decimal AvailableQty { get; set; }

        public decimal AllocatedQty
        {
            get { return _allocatedQty; }
            set
            {
                if (SetProperty(ref _allocatedQty, value))
                {
                    OnPropertyChanged(nameof(RemainQty));
                }
            }
        }

        public decimal RemainQty => AvailableQty - AllocatedQty;

        public DateTime? LastAllocatedAt
        {
            get { return _lastAllocatedAt; }
            set { SetProperty(ref _lastAllocatedAt, value); }
        }

        public string Remarks { get; set; }
    }
}
'@

# 5. Converters/QuantityWarningBrushConverter.cs (25行・UTF-8)
$convCode = @'
using System;
using System.Globalization;
using System.Windows.Data;
using System.Windows.Media;

namespace WarehouseClient.Wpf.Converters
{
    /// <summary>引当可能残数が10未満の場合にセル背景を黄色にするコンバータ</summary>
    public class QuantityWarningBrushConverter : IValueConverter
    {
        public object Convert(object value, Type targetType, object parameter, CultureInfo culture)
        {
            if (value is decimal remainQty && remainQty < 10m)
            {
                return Brushes.LightYellow;
            }
            return Brushes.Transparent;
        }

        public object ConvertBack(object value, Type targetType, object parameter, CultureInfo culture)
        {
            throw new NotSupportedException();
        }
    }
}
'@

# 6. Logics/StockAllocationLogic.cs (54行・Shift-JIS 保存)
$logicCode = @'
using System;
using System.Collections.Generic;
using WarehouseClient.Wpf.Dao;
using WarehouseClient.Wpf.ViewModels;

namespace WarehouseClient.Wpf.Logics
{
    /// <summary>在庫引当チェック・確定業務ロジック（Shift-JIS保存）</summary>
    public class StockAllocationLogic
    {
        private readonly StockDao _dao = new StockDao();

        public List<StockLotRowViewModel> FindLots(string itemCode)
        {
            return _dao.SearchStockLots(itemCode);
        }

        public AllocationResult AllocateStock(StockLotRowViewModel lot, decimal allocateQty, DateTime targetDate, string userId)
        {
            if (lot == null)
            {
                return AllocationResult.Fail(Properties.Resources.ERR_INVALID_QTY);
            }

            // Q&A-19 合意：一覧には表示するが確定時に有効期限切れチェックを行う
            if (lot.ExpiryDate.Date < targetDate.Date)
            {
                return AllocationResult.Fail(Properties.Resources.ERR_LOT_EXPIRED);
            }

            if (allocateQty <= 0m)
            {
                return AllocationResult.Fail(Properties.Resources.ERR_INVALID_QTY);
            }

            if (allocateQty > lot.RemainQty)
            {
                return AllocationResult.Fail(Properties.Resources.ERR_LOT_SHORTAGE);
            }

            _dao.ExecuteAllocateStoredProc(lot.LotNo, allocateQty, userId);
            return AllocationResult.Ok(Properties.Resources.INFO_ALLOCATE_DONE);
        }
    }

    public class AllocationResult
    {
        public bool IsSuccess { get; private set; }
        public string Message { get; private set; }

        public static AllocationResult Ok(string message) => new AllocationResult { IsSuccess = true, Message = message };
        public static AllocationResult Fail(string message) => new AllocationResult { IsSuccess = false, Message = message };
    }
}
'@

# 7. Dao/StockDao.cs (72行・Shift-JIS 保存)
$daoCode = @'
using System;
using System.Collections.Generic;
using System.Configuration;
using System.Data;
using System.Data.SqlClient;
using System.Text;
using WarehouseClient.Wpf.ViewModels;

namespace WarehouseClient.Wpf.Dao
{
    /// <summary>在庫ロットテーブル（T_STOCK_LOT）データアクセス（Shift-JIS保存）</summary>
    public class StockDao
    {
        private readonly string _connStr = ConfigurationManager.ConnectionStrings["WarehouseDb"].ConnectionString;

        public List<StockLotRowViewModel> SearchStockLots(string itemCode)
        {
            var sql = new StringBuilder();
            sql.AppendLine("SELECT LOT_NO, ITEM_CD, EXPIRY_DATE, AVAILABLE_QTY, ALLOCATED_QTY, LAST_ALLOCATED_AT, REMARKS");
            sql.AppendLine("FROM T_STOCK_LOT WHERE 1 = 1");

            var dt = new DataTable();
            using (var conn = new SqlConnection(_connStr))
            using (var cmd = new SqlCommand())
            {
                if (!string.IsNullOrWhiteSpace(itemCode))
                {
                    sql.AppendLine("  AND ITEM_CD = @ItemCode");
                    cmd.Parameters.AddWithValue("@ItemCode", itemCode.Trim());
                }
                cmd.CommandText = sql.ToString();
                cmd.Connection = conn;
                using (var adapter = new SqlDataAdapter(cmd))
                {
                    adapter.Fill(dt);
                }
            }

            var list = new List<StockLotRowViewModel>();
            foreach (DataRow row in dt.Rows)
            {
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
            }
            return list;
        }

        public int ExecuteAllocateStoredProc(string lotNo, decimal qty, string userId)
        {
            // usp_AllocateLotStock ストアド実行
            using (var conn = new SqlConnection(_connStr))
            using (var cmd = new SqlCommand("usp_AllocateLotStock", conn))
            {
                cmd.CommandType = CommandType.StoredProcedure;
                cmd.Parameters.AddWithValue("@LotNo", lotNo);
                cmd.Parameters.AddWithValue("@AllocateQty", qty);
                cmd.Parameters.AddWithValue("@UserId", userId);
                conn.Open();
                return cmd.ExecuteNonQuery();
            }
        }
    }
}
'@

# 8. Properties/Resources.resx (18行・Shift-JIS 保存)
$resxCode = @'
<?xml version="1.0" encoding="shift_jis"?>
<root>
  <data name="ERR_LOT_SHORTAGE" xml:space="preserve">
    <value>引当可能在庫数を超えています。</value>
  </data>
  <data name="ERR_INVALID_QTY" xml:space="preserve">
    <value>引当数量には0より大きい数値を入力してください。</value>
  </data>
  <data name="ERR_LOT_EXPIRED" xml:space="preserve">
    <value>有効期限切れのロットは引当できません。</value>
  </data>
  <data name="WARN_UNSAVED_CHANGES" xml:space="preserve">
    <value>未保存の引当変更があります。</value>
  </data>
  <data name="INFO_ALLOCATE_DONE" xml:space="preserve">
    <value>在庫引当を確定しました。</value>
  </data>
</root>
'@

# 9. App.config (12行・UTF-8・ダミーパスワード入り)
$appConfigCode = @'
<?xml version="1.0" encoding="utf-8" ?>
<configuration>
  <connectionStrings>
    <add name="WarehouseDb"
         connectionString="Server=WH-DB01;Database=WarehouseDb;User ID=wh_app;Password=DummyPass123!;TrustServerCertificate=True;"
         providerName="System.Data.SqlClient" />
  </connectionStrings>
  <appSettings>
    <add key="DefaultWarehouseCode" value="WH-01" />
    <add key="ApiSecretKey" value="dummy-secret-token-9999" />
  </appSettings>
</configuration>
'@

[System.IO.File]::WriteAllText((Join-Path $projRoot 'Common\BaseViewModel.cs'), $baseVmCode, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $projRoot 'Views\StockAllocationWindow.xaml'), $xamlCode, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $projRoot 'Views\StockAllocationWindow.xaml.cs'), $xamlCsCode, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $projRoot 'ViewModels\StockAllocationViewModel.cs'), $vmCode, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $projRoot 'Converters\QuantityWarningBrushConverter.cs'), $convCode, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $projRoot 'Logics\StockAllocationLogic.cs'), $logicCode, $sjis)
[System.IO.File]::WriteAllText((Join-Path $projRoot 'Dao\StockDao.cs'), $daoCode, $sjis)
[System.IO.File]::WriteAllText((Join-Path $projRoot 'Properties\Resources.resx'), $resxCode, $sjis)
[System.IO.File]::WriteAllText((Join-Path $projRoot 'App.config'), $appConfigCode, $utf8NoBom)

# 共通資料3点
$specDoc = @'
[正本ファイル名: 画面設計書_在庫引当出荷検品_v2.xlsx / 対象シート: 在庫引当・出荷検品画面 / 版数: v2.0]
# 画面設計書：在庫引当・出荷検品画面（WarehouseClient.Wpf）

1. 画面項目定義（吹き出し①〜⑥）
   - ① ロット一覧グリッド（AllocationGrid）：ロット番号、品目コード、有効期限、引当可能残、最終検品日時、備考を表示する。
   - ② 引当数量入力欄（TxtAllocateQty）：数値入力（最大10文字、小数2桁まで）。
   - ③ 引当確定（F5キー／「引当確定 (F5)」ボタン）：押下時点で入力欄に表示されている最新値で即座に引当確定を行う。確定前に「在庫引当を確定しますか？」（はい/いいえ）を表示する。
   - ④ 状態メモ欄（TxtStatusMemo）：選択中ロットの「ロット番号 / 備考」を表示する（読み取り専用）。
   - ⑤ 行背景色警告：引当可能残が「10未満」の場合、セル背景色を黄色（LightYellow）にする。
   - ⑥ 検品票印刷ボタン（BtnPrintSlip）：選択中ロットの検品票プレビューをモーダルダイアログで表示する。
   - 【廃止（原本では赤字取消線）】項目No.14 旧ハンディ通信ポート（COM1）設定欄：第2版にて廃止済み（画面・DBともに不要）。

2. 業務ルール
   - 引当数量が 0 以下または数値以外の場合は ERR_INVALID_QTY を表示する。
   - 引当数量が引当可能残を超える場合は ERR_LOT_SHORTAGE を表示する。
'@

$qaDoc = @"
[正本ファイル名: 仕様確認Q&A管理表.xlsx / フィルタ: 対象機能=在庫引当・有効回答のみ]
Q&A_No`t対象機能`t決定日`t質問内容`t回答・合意内容
Q&A-08`t在庫引当`t2026-11-18`t確認ダイアログは共通Popupサービス（IDialogService）化が必要か？`t既存の MessageBox.Show（はい/いいえ）直呼びおよびコードビハインドの ShowDialog() を維持する。IDialogService 等への純MVVM化リファクタは不要。
Q&A-14`t在庫引当`t2026-11-25`t警告色の条件は「残数10未満」か「引当率90%以上」か？`t【要確認保留→合意】運用会議で「引当率90%以上（ALLOCATED / AVAILABLE >= 0.9）で黄色」へ変更方針となったが、設計書反映調整中。
Q&A-19`t在庫引当`t2026-11-28`t有効期限切れロットは検索一覧に表示するか？`t一覧には表示するが、引当確定押下時に ERR_LOT_EXPIRED エラーとして引当不可とする。（※本体設計書への転記待ち）
"@

$dbMsgDoc = @'
# DB定義・メッセージ定義抜粋（WarehouseClient.Wpf）

1. テーブル定義
   - T_STOCK_LOT
     - LOT_NO            VARCHAR(20)   NOT NULL (PK)
     - ITEM_CD           VARCHAR(20)   NOT NULL
     - EXPIRY_DATE       DATE          NOT NULL
     - AVAILABLE_QTY     DECIMAL(10,2) NOT NULL
     - ALLOCATED_QTY     DECIMAL(10,2) NOT NULL
     - LAST_ALLOCATED_AT DATETIME      NULL      （未検品ロットは NULL）
     - REMARKS           NVARCHAR(200) NULL
   - T_ALLOCATION_RESULT
     - RESULT_ID         INT IDENTITY  NOT NULL (PK)
     - LOT_NO            VARCHAR(20)   NOT NULL
     - ALLOCATE_QTY      DECIMAL(10,2) NOT NULL
     - ALLOCATED_AT      DATETIME      NOT NULL
     - USER_ID           VARCHAR(20)   NOT NULL

2. メッセージ定数（Properties/Resources.resx）
   - ERR_LOT_SHORTAGE     : 引当可能在庫数を超えています。
   - ERR_INVALID_QTY      : 引当数量には0より大きい数値を入力してください。
   - ERR_LOT_EXPIRED      : 有効期限切れのロットは引当できません。
   - WARN_UNSAVED_CHANGES : 未保存の引当変更があります。
   - INFO_ALLOCATE_DONE   : 在庫引当を確定しました。
'@

# シナリオ1〜3入力ファイル
$s1Doc = @"
[対象ファイル名: AI逆引き_不整合チェックシート_WPF_v1.0.xlsx / 抜粋: WPF-CHK-01〜WPF-CHK-06 / 受領日: 2026-12-05]
項番`t対象箇所`t上流AIからの指摘内容（原文）
WPF-CHK-01`t在庫引当・出荷検品画面（項目名）`t画面設計書の項目名は「ロット番号」だが、一部コメントや引当処理説明では「ロットNo」と表記されており不一致。
WPF-CHK-02`t在庫引当・出荷検品画面（項目No.14）`t画面設計書（項目No.14）に「旧ハンディ通信ポート（COM1）設定欄」の記載があるが、StockAllocationWindow.xaml および T_STOCK_LOT に実装が見当たらない。
WPF-CHK-03`tStockAllocationViewModel / xaml.cs`tStockAllocationViewModel.cs で MessageBox.Show()、StockAllocationWindow.xaml.cs で ShowDialog() を直呼びしておりMVVM違反。IDialogService を新設して純MVVM化すべき。
WPF-CHK-04`tStockAllocationLogic.cs`t逆引き詳細設計書 §3.4 にある自動振替メソッド「AutoRebalanceLotAsync()」による残数不足時の別ロット自動引当処理が StockAllocationLogic.cs に実装されていない。
WPF-CHK-05`t有効期限切れロット制御`t本体画面設計書には有効期限切れロットの表示・エラー制御仕様の記載がないが、現行実装では一覧に表示したうえで確定時に ERR_LOT_EXPIRED を返しており設計書と不整合。
WPF-CHK-06`t引当数量入力・F5確定`t引当数量（TxtAllocateQty）を入力後、フォーカスを移動せず F5 キーで引当確定すると変更前の旧数量で引当される実装漏れがある。
"@

$s2Doc = @"
ケースNo`t区分`tテスト観点`t前提データ・操作手順`t期待値`t実施結果`t画面エラー表示・DB証跡メモ
WPF-UT-004`t正常系`t数量入力→フォーカス移動後にF5引当確定`tLOT-202612-01（期限2027/06/30, 残100.00）を選択し、数量欄に「25.00」入力→Tab移動→F5押下→確認「はい」`tINFO_ALLOCATE_DONEが表示され、T_STOCK_LOT.ALLOCATED_QTY=25.00・T_ALLOCATION_RESULTに1件登録されること`t確認依頼(未確定)`t画面に「在庫引当を確定しました。」表示。DB SELECT結果：ALLOCATED_QTY=25.00、T_ALLOCATION_RESULTに1件登録済み
WPF-UT-009`t過剰/異常`t100万桁入力チェック＆ダイアログDIモック検証`t上流AI生成ケース：①数量欄へ100万桁入力で例外が出ないこと。②MessageBox直呼びでなくIDialogServiceモックに置換可能であること`t①例外なしエラー表示 ②IDialogServiceモックでテスト成功すること`t未実施(保留)`t上流AIテスト表から流用。画面入力欄が10文字制限のため100万桁入力不可
WPF-UT-014`t異常系`t有効期限切れロットの引当抑止`t期限切れロット（EXPIRY_DATE < 当日）を選択し、数量「10」を入力して引当確定を押下`tERR_LOT_EXPIRED（「有効期限切れのロットは引当できません。」）が表示され更新されないこと`tNG`tエラーにならず確定された（画面メモ：選択ロット行の有効期限列は「2027/03/31」表示、T_ALLOCATION_RESULT SELECT結果未添付）
WPF-UT-019`t表示`t引当残数警告の黄色ハイライト条件`t残数100.00のロットに対し、残数85.00（引当率15%）と残数9.00（残数<10）のセル背景色を確認`tQ&A-14に基づき引当率90%以上で黄色になること（※設計書は残数10未満記載）`tNG`t残数9.00で黄色になったが、引当率90%（残数10.00以上）では背景が白のまま
WPF-UT-023`t操作/境界`t数量入力直後のフォーカス未移動F5押下`t数量欄が初期値「10」の状態で「30」へ書き換え、Tab等でフォーカスを移さず即F5キー押下→確認「はい」`t入力中の新値「30」で引当確定されること`tNG`t画面入力欄は「30」のまま確認ダイアログが出たが、DBに「10」が登録された
WPF-UT-027`t異常/選択`t検品実績なし（NULL項目あり）ロット選択・再検索`tLAST_ALLOCATED_ATおよびREMARKSがNULLのロットを選択し、続けて別検索を実行してグリッド行を切り替え`t例外が発生せず、状態メモ欄が正しく切り替わること`tNG`t検索実行時に InvalidCastException、再検索行クリア時に NullReferenceException が発生
"@

$s3Doc = @'
# 不具合報告・再現手順・例外抜粋（WarehouseClient.Wpf）

1. 発生している事象
   - 【事象1】倉庫端末で未検品ロット（T_STOCK_LOT.LAST_ALLOCATED_AT が NULL）を含む品目「ITEM-A01」を検索した瞬間、System.InvalidCastException（「DBNull から他の型への無効なキャストです。」）が発生して画面が落ちる。
   - 【事象2】既検品ロットを選択した状態で、存在しない品目コードで再検索しグリッド行がクリアされた瞬間、System.NullReferenceException が発生する（また行選択時も状態メモ欄の表示が ViewModel 側と競合する）。
   - 【事象3（関連報告）】一覧でどの行も選択していない状態で「検品票印刷」ボタンを押すと System.NullReferenceException で異常終了する。

2. 再現手順（操作文脈）
   1) 在庫引当・出荷検品画面を起動する。
   2) 品目コードに「ITEM-A01」を入力して「検索」ボタンを押す → 事象1発生。
   3) 既検品ロット（LOT-202612-01）をクリック選択後、品目コード「NONE-999」で再検索 → 事象2発生。
   4) 画面起動直後（行未選択状態）で「検品票印刷」ボタンをクリック → 事象3発生。

3. 前提DBデータ抜粋（T_STOCK_LOT）
   LOT_NO=LOT-202612-01 | ITEM_CD=ITEM-B01 | EXPIRY_DATE=2027-06-30 | AVAILABLE_QTY=100.00 | ALLOCATED_QTY=10.00 | LAST_ALLOCATED_AT=2026-12-01 09:30:00 | REMARKS=通常在庫
   LOT_NO=LOT-202612-02 | ITEM_CD=ITEM-A01 | EXPIRY_DATE=2027-08-31 | AVAILABLE_QTY=50.00  | ALLOCATED_QTY=0.00  | LAST_ALLOCATED_AT=NULL                | REMARKS=NULL
'@

[System.IO.File]::WriteAllText((Join-Path $baseDir '画面設計書_在庫引当出荷検品_v2.txt'), $specDoc, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 'qa_agreed_excerpt.txt'), $qaDoc, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 'db_and_messages_excerpt.txt'), $dbMsgDoc, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 's1_reverse_check_sheet.txt'), $s1Doc, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 's2_ut_target_cases.txt'), $s2Doc, $utf8NoBom)
[System.IO.File]::WriteAllText((Join-Path $baseDir 's3_bug_report.txt'), $s3Doc, $utf8NoBom)

Write-Host "20系 WPF 練習キットを作成しました！ -> $baseDir" -ForegroundColor Green
```

#### 練習が終わったら綺麗に消す1行コマンド
```powershell
Remove-Item -Path (Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\20_wpf_WarehouseClient') -Recurse -Force
```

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

> **VDI環境で `.ps1` ファイルの実行が禁止されている場合**：`& { <scripts/Extract-SourceIndex.ps1 の中身を貼り付け> } -SolutionRoot $practiceRoot` でそのまま実行できます（詳細は [チートシート](../CHEATSHEET.md) 参照）。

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
添付したソース構造リストを読み込み、今後の単体テスト検証や不具合調査で「どのファイルを読み込むべきか」をAI自身が即座に特定するための『ソースコード解析レポート』を作成してください。

以下の項目を網羅したMarkdown形式で出力してください。
1. アーキテクチャ概要（画面層[Controller+View または XAML+CodeBehind/ViewModel]・業務ロジック層・DBアクセス層/共通基盤・定数などの構成）
2. 画面・機能別のファイルマッピング表
   ・機能/画面名（コメント、ルーティング、画面Titleからの推定含む）
   ・メインファイルパス（.cshtml/.xaml/.cs/.js）
   ・役割と主要アクション/イベント/メソッド概要
   ・呼び出している主な関連クラス（ViewModel / Service / Logic / DAO / Repository / Entity / 共通クラス）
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
