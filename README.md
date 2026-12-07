# constrained-ai-dev-playbook

**制約環境下のAI駆動開発（Constrained AI-Driven Development）実践プレイブック**
―― **Windows PowerShell 5.1 × Web版 Microsoft 365 Copilot Chat（職場アカウント / Think Deeperモード）** で、国内SI現場の **「非対称AIによるAI疲れ」** を終わらせる。

---

> [!IMPORTANT]
> ### 🔰 AI駆動開発・Copilot活用がはじめての方へ（15分オンボーディング導線）
> 「AI駆動開発って難しそう…」「いきなり本番案件のコードでPowerShellを動かすのは少し不安…」という方は、まず以下の2ステップから始めてみてください。**専門用語なし・手元で安全に試せる10分練習キット付き**で、合計15分ほどで全体の流れがスッキリ掴めます。
>
> 1. 📖 **[第0章：AI駆動開発の超入門ガイド（docs/00_onboarding-for-beginners.md）](docs/00_onboarding-for-beginners.md)** ―― なぜこの手順が安全でラクなのかを日常言葉で5分解説
> 2. 🧪 **技術スタック別オンボーディング（練習キット作成 ＋ 初回共通 Step 0）**：
>    - **[10: ASP.NET MVC オンボーディング（OrderFlow.Web）](examples/10_mvc_onboarding.md)**
>    - **[20: WPF オンボーディング（WarehouseClient.Wpf）](examples/20_wpf_onboarding.md)**
>    - **[30: Spring Boot オンボーディング（ProcureFlow.Boot）](examples/30_springboot_onboarding.md)**

---

> [!TIP]
> ### ⚡ 最速導線：今すぐVDI・客先リモート端末から実作業を回したい方へ
> ブラウザで **1ページ開くだけ** で、`.ps1` 保存・実行制限のあるVDI環境でもそのままコピー＆ペーストできる **PowerShell 5.1 スクリプト**、**投入データ前処理テーブル**、**全シナリオ（0〜3）確定プロンプト** が揃います。
>
> 👉 **[【実作業用】1ページ完結チートシート（CHEATSHEET.md）を開く](CHEATSHEET.md)**

---

> [!NOTE]
> ### 🛡️ PM・上長・品質管理（PMO）・ステークホルダーの方へ（チーム導入検討・説明資料）
> 「AIは嘘をつくのでは？」「丸投げで品質が下がらないか？」といった懸念に対し、専門用語を使わずに **4つの安全装置・品質トレーサビリティ・工数削減の仕組み・FAQ・5分説明テンプレート** をまとめた解説書を用意しています。
>
> 👉 **[第7章：PM・ステークホルダー向け「品質担保・安全性・生産性」解説ガイド（docs/07_pm-stakeholder-assurance-guide.md）](docs/07_pm-stakeholder-assurance-guide.md)**

---

## 1. 背景：非制約環境と制約環境の断絶、そして「非対称AIによるAI疲れ」

世の中で語られるAI駆動開発の多くは、Claude Code・GitHub Copilot Agent・Cursor のように「ローカルリポジトリ全走査・CLI自律実行・外部AI利用自由」な **非制約環境（Unconstrained Environment）** を前提としています。

しかし日本のエンタープライズ・SI開発現場（VDI・閉域網・客先リモート端末）では、セキュリティ統制上 **「ブラウザ上の Web版 Microsoft 365 Copilot Chat（職場アカウント / Think Deeperモード）のみ利用可」** という厳しい **制約環境（Constrained Environment）** が多数を占めます。

| 観点 | 非制約環境（Unconstrained） | 国内SIの制約環境（Constrained） |
| :--- | :--- | :--- |
| **利用可能なAI** | Claude Code / Copilot Agent / 各種外部API | **Web版 M365 Copilot Chat（Think Deeper）のみ**（外部AI・API全面遮断） |
| **IDE・拡張機能** | IDE統合エージェントが全ファイル横断・自動修正 | 拡張機能インストール不可。チャット欄への手動ファイル添付・画像貼付が前提 |
| **ソース取得・ツール** | Git全走査・ZIP/CLIツール・Python/Node自由導入 | ローカルフォルダ走査不可・**ZIP展開不可**・外部ツール不可（**Windows標準 PowerShell 5.1 のみ**） |
| **設計書・証跡・コード** | Markdown・自動テスト・UTF-8統一・クリーン設計 | 方眼紙Excel（赤字/取消線/吹き出し/非表示）・画像貼付Excel証跡・レガシーC#/Java（**Shift-JIS混在**） |

この断絶のなかで今もっとも現場を苦しめているのが、**「非対称AIによるAI疲れ」** です。PMや一部特権端末だけが高性能AIで「既存コードからの逆引き詳細設計書」「数十〜数百件の不整合チェックシート」「過剰品質な異常系テストケース」を数分で大量生成して現場へ投下し、制約環境の開発者が目視で1件ずつ突合・反論・手作業確認に追われる構造が生まれています。

```mermaid
flowchart TD
    Top["上流・PM・特権端末\n(高性能AI利用可)"] --> Out1["逆引き詳細設計書\n(ハルシネーション・推測補完が混入)"]
    Top --> Out2["数十〜数百件の不整合チェックシート\n(Q&A合意漏れ・表記ブレが大量混入)"]
    Top --> Out3["過剰品質な単体テスト仕様書\n(社内イントラ前提・UI制御を無視)"]

    Out1 --> Dev["制約環境の開発者\n(VDI / Web版M365 Copilotのみ)"]
    Out2 --> Dev
    Out3 --> Dev

    Dev --> Pain["Excel目視突合・過去Q&A手動検索・\n実害ゼロのノイズ潰し込みで疲弊"]
    Pain --> Risk["注意資源が枯渇し真の重大バグを見落とす\n＋既存作法無視のAI修正で差し戻しループ"]
```

本プレイブックは、こうした制約環境と非対称AIの現場において、**「Excelやソースを丸投げして自滅する」のではなく、制約に合わせて入力と検証プロトコルを設計し直す実践体系** を提供します。

---

## 2. 解決アプローチ：コーディングエージェントの裏側4段階パイプラインの手動再現

自律型コーディングエージェントも、実際には巨大なリポジトリを毎回丸ごとLLMへ送っているわけではありません。裏側では **「①Repo Map生成 → ②コンテキスト圧縮 → ③指名読み（Targeted Read） → ④多角的突合・検証」** の4段階でトークン予算を守っています。

本リポジトリは、この4段階パイプラインを **OS標準の Windows PowerShell 5.1 ＋ Web版 M365 Copilot Chat（Think Deeper）** で再現し、開発者の役割を「全件目視の作業者」から **「根拠付き判定に Yes / No を下す最終承認者」** へ転換します。

```mermaid
flowchart LR
    P1["① Repo Map生成\n(プロジェクト初回のみ)\nExtract-SourceIndex.ps1\n→ raw_index.txt\n→ 00_ソース解析レポート.md"] --> P2["② コンテキスト圧縮\n(総量 100〜150KB以内厳守)\n選択シートPDF / 有効Q&A抜粋\nNG行 5〜15件 TSV抜粋\n(内部RAGチャンク落ち回避)"]
    P2 --> P3["③ 指名読み (Targeted Read)\nプロンプト1でAIが\n重要ファイル 5〜8個を指名\n→ Convert-SourceToUtf8Text.ps1\n→ nominated_sources_utf8.txt"]
    P3 --> P4["④ 多角的突合・検証\n指名ソース(行番号付UTF-8)\n＋画面証跡(Win+Shift+S→Ctrl+V)\n→ 根拠付き判定表＆最小差分\n→ 人間は Yes / No を出すだけ"]
```

### 本プレイブックがカバーする3大実践シナリオ

| シナリオ | 解決する現場課題 | コア手法・出力成果物 | 詳細ガイド | ハンズオン（MVC / WPF / Spring Boot） |
| :--- | :--- | :--- | :--- | :--- |
| **シナリオ1：逆引き設計書・チェックシート精査** | 上流AIが生成した逆引き詳細設計書や大量の不整合チェックシートを短時間で仕分けたい | 優先順位（Q&A合意 ＞ 原本設計書 ＞ 逆引き）に基づき **区分A（実不整合）／区分B（Q&A未反映）／区分C（表記ブレ・過剰・ハルシネーション疑い）** へ一括仕分け＆PM回答案生成 | [第4章](docs/04_reverse-design-verification.md) | [11 MVC](examples/11_mvc_scenario1_reverse_design.md) / [21 WPF](examples/21_wpf_scenario1_reverse_design.md) / [31 Spring Boot](examples/31_springboot_scenario1_reverse_design.md) |
| **シナリオ2：単体テスト4点突合** | NG・未確認の単体テスト結果とAI生成含むテスト仕様書・証跡をゼロベースで精査したい | **すべてを疑う4点突合**（設計書・テスト仕様書・直貼り証跡・指名ソース）により **5区分（①妥当 ②ケース誤り・過剰 ③実施ミス・証跡不備 ④設計書矛盾 ⑤ソース不具合）** を判定＆フィードバック文案生成 | [第5章](docs/05_unit-test-4way-verification.md) | [12 MVC](examples/12_mvc_scenario2_unit_test_4way.md) / [22 WPF](examples/22_wpf_scenario2_unit_test_4way.md) / [32 Spring Boot](examples/32_springboot_scenario2_unit_test_4way.md) |
| **シナリオ3：ファイル指名型の不具合調査・最小修正** | エラー画面・再現手順から原因を特定し、既存作法を壊さず最小差分で修正したい | 仮説切り分け→MVC/WPF/Spring Boot必須ファイルセット指名→行単位トレース→**既存FW・基底クラス・DB基盤厳守の最小差分＆横展開デグレチェックリスト**出力 | [第6章](docs/06_targeted-bug-investigation.md) | [13 MVC](examples/13_mvc_scenario3_bug_investigation.md) / [23 WPF](examples/23_wpf_scenario3_bug_investigation.md) / [33 Spring Boot](examples/33_springboot_scenario3_bug_investigation.md) |

---

## 3. 5分クイックスタート（初回セットアップ〜最初の突合まで）

### Step 1：ソリューション／プロジェクト構造リスト（`raw_index.txt`）を抽出する（プロジェクト初回のみ）

対象プロジェクトから不要フォルダ（`bin`/`obj`/`packages`/`target`/`build`/`.gradle`/`node_modules`/外部JS等）を自動除外し、デスクトップへ **BOMなしUTF-8** の `raw_index.txt` を出力します。

#### パターンA：`.ps1` ファイルを実行できる環境
```powershell
# ルートフォルダを指定してデスクトップに raw_index.txt（BOMなしUTF-8）を生成する（-ProjectRoot も利用可）
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Extract-SourceIndex.ps1 -SolutionRoot "C:\Work\OrderFlow"

# 120KB超過の巨大ソリューション／マルチモジュールで対象プロジェクトのみに絞り込む場合
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Extract-SourceIndex.ps1 -SolutionRoot "C:\Work\OrderFlow" -TargetSubFolder "OrderFlow.Web"
```

#### パターンB：VDI環境で `.ps1` 保存・実行（ExecutionPolicy）が制限されている場合
ファイル保存なしで、PowerShell 5.1 コンソールへ `& { ... }` で直接貼り付けて実行できます（コピペ用完全版は [`CHEATSHEET.md`](CHEATSHEET.md) に収録）。

```powershell
# 1. ソリューション／プロジェクトフォルダへ移動
Set-Location "C:\Work\OrderFlow"

# 2. Extract-SourceIndex.ps1 の全文を & { ... } で囲んで貼り付け実行（ファイル保存・ExecutionPolicy変更不要）
& {
    # ←ここに scripts/Extract-SourceIndex.ps1 の中身をそのまま貼り付け
} -SolutionRoot "C:\Work\OrderFlow"
```

### Step 2：『`00_ソース解析レポート.md`』を作成する（プロジェクト初回のみ）

1. **Web版 Microsoft 365 Copilot Chat（職場アカウント / Think Deeperモード）** を開き、**Think Deeper** をONにする。
2. デスクトップの `raw_index.txt` を添付し、[`CHEATSHEET.md`](CHEATSHEET.md) の **【初回共通】プロンプト0** を送信する。
3. 出力されたMarkdownを **`00_ソース解析レポート.md`** として保存する（全シナリオ共通の「リポジトリ地図」として以後ずっと使い回せます）。

### Step 3：前処理した資料で「指名読み（Targeted Read）」→「根拠付き突合」を回す

1. **前処理（30秒・総量 100〜150KB 以内）**：
   - 画面設計書：複数機能ブックや吹き出し図形がある場合は **対象シートのみPDF出力**。
   - Q&A表・チェックシート・単体テスト仕様書：有効行・検証対象行（**5〜15件単位**）のみ可視セルコピー（`Alt + ;` → `Ctrl + C`）し、BOMなしUTF-8 `.txt` 保存（詳細は [第2章](docs/02_context-optimization.md)）。
2. **プロンプト1（調査対象ソースの指名）**：
   - `00_ソース解析レポート.md` と前処理済み資料を添付して対象シナリオのプロンプト1（S1-1 / プロンプト1 / S3-1）を送信し、AIに全文を読むべき **5〜8ファイル** を指名させる。
3. **指名ソースの一括UTF-8 `.txt` 化**：
   - Copilotが指名したファイル一覧をコピー（`Ctrl + C`）またはヒアストリング（`@' ～ '@`）に貼り付け、[`scripts/Convert-SourceToUtf8Text.ps1`](scripts/Convert-SourceToUtf8Text.ps1) で行番号（`L1:`）付き・機密マスク済み・**BOMなしUTF-8** の `nominated_sources_utf8.txt` を生成する。
   ```powershell
   # Copilotの指名リストをコピー（Ctrl+C）した状態でクリップボードから直接変換する場合（-UseClipboard）
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Convert-SourceToUtf8Text.ps1 -SolutionRoot "C:\Work\OrderFlow" -UseClipboard

   # ヒアストリング指定や個別ファイル出力（-SplitFiles）にも対応
   Set-Clipboard -Value $nominated
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Convert-SourceToUtf8Text.ps1 -SolutionRoot "C:\Work\OrderFlow" -UseClipboard -SplitFiles
   ```
4. **プロンプト2（多角的突合・検証）**：
   - `nominated_sources_utf8.txt` を添付し、画面証跡が必要な場合は証跡Excelを使わず **`Win + Shift + S` → チャット欄へ `Ctrl + V` 直貼り（1回3〜5枚目安）** してプロンプト2（S1-2 / プロンプト2 / S3-2）を送信。
   - 出力された「根拠付き判定表・そのまま返せる回答案」を確認し、人間は **Yes / No の最終承認** だけを行う。実不具合と確定したケースのみ **プロンプト3**（または S3-3）で既存作法厳守の最小差分を生成する。

---

## 4. サポート対象技術スタック

国内SI・業務システム開発現場で遭遇率の高い以下のレガシー〜ハイブリッド構成を標準サポートしています。各ドキュメントおよび実践サンプルでは、実在案件を一切含まない3つの架空基幹システムを用いて具体的な突合手順を解説しています。

- **C# / ASP.NET MVC（.NET Framework 4.x / ASP.NET Core MVC 混在）**
  - 架空リファレンス：**`OrderFlow.Web`**（社内基幹「受発注・出荷指示管理システム」）
  - 重点カバー：Fat Controller（行範囲スライス `:start-end` 対応）、`ModelState`/DataAnnotations と画面固有 jQuery 検証の二重乖離、`ViewBag`/`TempData`/`Session` の再詰め漏れ、`HiddenFor` 欠落・`disabled`/`[Bind]` による POST 値消失、独自 `BaseController` / `DbManager`、`StringBuilder` 動的SQL、Shift-JIS（CP932）混在
- **C# / WPF（コードビハインド主体レガシー〜MVVMハイブリッド混在）**
  - 架空リファレンス：**`WarehouseClient.Wpf`**（物流拠点向け「在庫引当・出荷検品クライアント」）
  - 重点カバー：`.xaml` + `.xaml.cs`（省略厳禁）+ `ViewModel` + `IValueConverter` 同時指名、`{Binding}` パス誤り（サイレント失敗）、`UpdateSourceTrigger=LostFocus` 起因のF5ショートカット未反映、`DataGrid` の `SelectedItem` nullガード漏れ、`ShowDialog()` / `MessageBox.Show()` 直呼びに対する過剰リファクタ却下、独自 `BaseViewModel` / `DbExecutor`、ストアド＋`DataRow` の `DBNull.Value` 例外
- **Java / Spring Boot（Spring MVC + Thymeleaf + MyBatis）**
  - 架空リファレンス：**`ProcureFlow.Boot`**（社内購買管理「購買・発注登録システム」）
  - 重点カバー：Controller + Form + Thymeleaf `.html` + 画面固有 `.js` + Service + **`*Mapper.xml`（省略厳禁）** 同時指名、`BindingResult`/業務エラー再描画時の `Model`（選択肢）再設定漏れ、`th:field` hidden（楽観排他 `version` 等）欠落、Bean Validation vs JS 二重検証乖離と `BigDecimal.compareTo` 境界値罠、`@Transactional(rollbackFor)` 漏れ、MyBatis XML `<if test="x == '1'">` OGNL 1文字比較罠、Shift-JIS 混在
- **Windows標準 PowerShell 5.1**
  - 外部モジュール不要・完全読み取り専用・外部通信ゼロ
  - `.ps1` スクリプト本体は Windows PowerShell 5.1 でのCP932誤認パースエラーを防ぐ **UTF-8（BOM付き）＋CRLF**、出力 `.txt` ファイル（`raw_index.txt` / `nominated_sources_utf8.txt` 等）はすべて **BOMなしUTF-8**
  - 入力ソースの **Shift-JIS（CP932）/ UTF-8（BOMあり・なし）/ UTF-16（LE・BE）自動判別**、および `100KB / 150KB` 超過サイズ警告を搭載

---

## 5. ドキュメント体系・ディレクトリ構成＆逆引き目次

```text
constrained-ai-dev-playbook/
├── README.md                                        # 本ファイル（全体概要・思想・クイックスタート・目次）
├── CHEATSHEET.md                                    # 【実作業用】1ページ完結 VDIコピペ用PS 5.1＆全プロンプト集
├── docs/
│   ├── 00_onboarding-for-beginners.md               # 🔰 第0章：AI駆動開発・Copilot活用の超入門ガイド
│   ├── 01_concept-and-pm-alignment.md               # 第1章：制約環境AI開発の思想・非対称AI疲れ・PM完了基準合意
│   ├── 02_context-optimization.md                   # 第2章：トークン制約(100〜150KB)とExcel/Q&A/テスト/証跡前処理
│   ├── 03_architecture-playbook.md                  # 第3章：ASP.NET MVC / WPF / Spring Boot 別の指名パターンと重点観点
│   ├── 04_reverse-design-verification.md            # 第4章（シナリオ1）：逆引き詳細設計書・チェックシート一括精査
│   ├── 05_unit-test-4way-verification.md            # 第5章（シナリオ2）：解析レポート起点＋単体テスト4点突合
│   ├── 06_targeted-bug-investigation.md             # 第6章（シナリオ3）：ファイル指名型原因調査と最小差分修正
│   └── 07_pm-stakeholder-assurance-guide.md         # 第7章：PM・関係者向け 品質担保・安全性・生産性解説＆FAQ
├── scripts/
│   ├── Extract-SourceIndex.ps1                      # MVC / WPF / Spring Boot 対応ソース構造リスト（raw_index.txt）抽出
│   └── Convert-SourceToUtf8Text.ps1                 # 指名ソース一式の行番号付きBOMなしUTF-8 .txt変換・機密マスク
└── examples/
    ├── 10_mvc_onboarding.md                         # 10系 MVC オンボーディング（OrderFlow.Web 練習キット＋Step 0）
    ├── 11_mvc_scenario1_reverse_design.md           # 11系 MVC シナリオ1：逆引き設計書・チェックシート精査
    ├── 12_mvc_scenario2_unit_test_4way.md           # 12系 MVC シナリオ2：単体テスト4点突合
    ├── 13_mvc_scenario3_bug_investigation.md        # 13系 MVC シナリオ3：ファイル指名型の不具合調査・最小修正
    ├── 20_wpf_onboarding.md                         # 20系 WPF オンボーディング（WarehouseClient.Wpf 練習キット＋Step 0）
    ├── 21_wpf_scenario1_reverse_design.md           # 21系 WPF シナリオ1：逆引き設計書・チェックシート精査
    ├── 22_wpf_scenario2_unit_test_4way.md           # 22系 WPF シナリオ2：単体テスト4点突合
    ├── 23_wpf_scenario3_bug_investigation.md        # 23系 WPF シナリオ3：ファイル指名型の不具合調査・最小修正
    ├── 30_springboot_onboarding.md                  # 30系 Spring Boot オンボーディング（ProcureFlow.Boot 練習キット＋Step 0）
    ├── 31_springboot_scenario1_reverse_design.md    # 31系 Spring Boot シナリオ1：逆引き設計書・チェックシート精査
    ├── 32_springboot_scenario2_unit_test_4way.md    # 32系 Spring Boot シナリオ2：単体テスト4点突合
    ├── 33_springboot_scenario3_bug_investigation.md # 33系 Spring Boot シナリオ3：ファイル指名型の不具合調査・最小修正
    └── scripts/
        ├── Setup-10MvcPracticeKit.ps1               # 10系 MVC 練習キット一括生成スクリプト
        ├── Setup-20WpfPracticeKit.ps1               # 20系 WPF 練習キット一括生成スクリプト
        └── Setup-30SpringBootPracticeKit.ps1        # 30系 Spring Boot 練習キット一括生成スクリプト
```

### 困りごと別・逆引きガイド

| 今の状況・やりたいこと | 最初に開くファイル |
| :--- | :--- |
| **🔰 AI駆動開発・M365 Copilot活用がはじめて**で、専門用語なしに仕組みと安全性をやさしく理解したい | [`docs/00_onboarding-for-beginners.md`](docs/00_onboarding-for-beginners.md) |
| **🔰 自分の担当技術で10分練習キットを試したい**（**MVC / WPF / Spring Boot オンボーディング**） | [`10 MVC`](examples/10_mvc_onboarding.md) / [`20 WPF`](examples/20_wpf_onboarding.md) / [`30 Spring Boot`](examples/30_springboot_onboarding.md) |
| VDIから今すぐスクリプトとプロンプトをコピペして作業を始めたい | [`CHEATSHEET.md`](CHEATSHEET.md) |
| PM・上流リーダーと「表記ブレ・過剰品質の切り捨て基準」を事前合意したい／返答テンプレが欲しい | [`docs/01_concept-and-pm-alignment.md`](docs/01_concept-and-pm-alignment.md) |
| Excel設計書（方眼紙・吹き出し・取消線）・Q&A・NG行5〜15件・証跡画像を正しく前処理したい | [`docs/02_context-optimization.md`](docs/02_context-optimization.md) |
| ASP.NET MVC / WPF / Spring Boot で「どのファイルセットを指名すればバグを見落とさないか」を知りたい | [`docs/03_architecture-playbook.md`](docs/03_architecture-playbook.md) |
| **シナリオ1**：上流AI製の逆引き詳細設計書・不整合チェックシートを一括精査（区分A/B/C）したい | [`docs/04_reverse-design-verification.md`](docs/04_reverse-design-verification.md)（[11](examples/11_mvc_scenario1_reverse_design.md) / [21](examples/21_wpf_scenario1_reverse_design.md) / [31](examples/31_springboot_scenario1_reverse_design.md)） |
| **シナリオ2**：単体テスト結果（NG/未確認）を「すべてを疑う4点突合」で5区分（①〜⑤）判定したい | [`docs/05_unit-test-4way-verification.md`](docs/05_unit-test-4way-verification.md)（[12](examples/12_mvc_scenario2_unit_test_4way.md) / [22](examples/22_wpf_scenario2_unit_test_4way.md) / [32](examples/32_springboot_scenario2_unit_test_4way.md)） |
| **シナリオ3**：不具合原因を行単位で特定し、既存アーキテクチャを壊さない最小差分修正とデグレ点検を行いたい | [`docs/06_targeted-bug-investigation.md`](docs/06_targeted-bug-investigation.md)（[13](examples/13_mvc_scenario3_bug_investigation.md) / [23](examples/23_wpf_scenario3_bug_investigation.md) / [33](examples/33_springboot_scenario3_bug_investigation.md)） |
| AIに懐疑的なPM・品質管理・顧客へ「なぜ丸投げではなく安全に品質と生産性が上がるのか」を説明・合意形成したい | [`docs/07_pm-stakeholder-assurance-guide.md`](docs/07_pm-stakeholder-assurance-guide.md) |
| ソリューション／プロジェクト全体の軽量インデックス（`raw_index.txt`）を抽出するスクリプト本体を見る | [`scripts/Extract-SourceIndex.ps1`](scripts/Extract-SourceIndex.ps1) |
| 指名された5〜8ファイルをBOMなしUTF-8 `.txt`（行番号・サイズ警告・機密マスク付）へ変換するスクリプト本体を見る | [`scripts/Convert-SourceToUtf8Text.ps1`](scripts/Convert-SourceToUtf8Text.ps1) |

---

## 6. セキュリティ・安全性ポリシー

本プレイブックおよび同梱スクリプトは、厳格な情報セキュリティ統制下のエンタープライズ現場で安心して導入できるよう、以下の安全設計を徹底しています。

1. **完全読み取り専用（Read-Only）**：[`Extract-SourceIndex.ps1`](scripts/Extract-SourceIndex.ps1) および [`Convert-SourceToUtf8Text.ps1`](scripts/Convert-SourceToUtf8Text.ps1) は、対象プロジェクトのソースコード・設計書を一切変更・削除しません。
2. **外部ネットワーク通信ゼロ・外部モジュール不要**：Windows標準の PowerShell 5.1 と .NET 標準クラスライブラリのみで完結しており、外部への通信や外部パッケージリポジトリからのモジュール取得を一切行いません。
3. **接続文字列・パスワード等の自動マスク**：`Web.config` / `App.config` / `appsettings.json` / `application.properties` / `application.yml` を処理する際、接続文字列やプロパティ内の `Password` / `Pwd` やシークレット系の設定値は既定（`-MaskSecrets $true`）で自動マスクします。
4. **職場アカウント（エンタープライズデータ保護）前提の運用**：すべてのプロンプトは、組織で認可された **Web版 Microsoft 365 Copilot Chat（職場アカウント）** 上での利用を前提としています。実務導入時は各プロジェクト・顧客の情報管理規程に従い、個人情報・本番認証情報・社外秘の顧客固有識別子を含めない前処理を徹底してください。
5. **公開サンプルの完全架空化**：本リポジトリ内のすべての解説・コード断片・画面例は架空の業務システム（`OrderFlow.Web` / `WarehouseClient.Wpf` / `ProcureFlow.Boot`）であり、実在する企業・個人・案件情報は一切含まれていません。
