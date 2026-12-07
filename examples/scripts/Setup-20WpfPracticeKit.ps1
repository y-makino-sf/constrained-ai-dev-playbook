<#
.SYNOPSIS
    20系 WPF ハイブリッド（WarehouseClient.Wpf）練習キット一括生成スクリプト（Windows PowerShell 5.1 対応）

.DESCRIPTION
    デスクトップ配下（既定：Desktop\ai_playbook_practice\20_wpf_WarehouseClient）に、オンボーディングおよびシナリオ1〜3で
    共通利用するサンプルソース・設計書・Q&A抜粋・各シナリオ入力ファイルを一括生成します。
    既存の案件ファイルには一切触れず、不要になったら出力フォルダごと削除できます。

    【セキュリティ制限環境（VDI等）でのご注意】
    ブラウザから .ps1 をそのままダウンロードすると Zone.Identifier ブロックや
    ExecutionPolicy により実行できない場合があります。その場合は、このファイルの中身を
    コピーしてローカルに新規保存（UTF-8 BOM付き推奨）してから実行するか、
    中身を PowerShell コンソールへ直接貼り付けて実行してください。

.PARAMETER BaseDir
    練習キットの出力先フォルダパス。省略時はデスクトップ配下の ai_playbook_practice\20_wpf_WarehouseClient に作成します。

.EXAMPLE
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\examples\scripts\Setup-20WpfPracticeKit.ps1

.EXAMPLE
    # 出力先を任意の作業フォルダに変更して作成する場合
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\examples\scripts\Setup-20WpfPracticeKit.ps1 -BaseDir "C:\Temp\my_practice"
#>
[CmdletBinding()]
param(
    [Parameter()]
    [string]$BaseDir = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'ai_playbook_practice\20_wpf_WarehouseClient')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
# ============================================================
# 20系 WPF ハイブリッド練習キット一括作成（Windows PowerShell 5.1 対応）
# 作成先: Desktop\ai_playbook_practice\20_wpf_WarehouseClient
# ============================================================
# 出力先はパラメータ -BaseDir（既定：デスクトップ配下）を使用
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
