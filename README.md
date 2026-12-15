# HoopMate: Basketball Score

バスケットボールのスコア・スタッツ記録アプリ。放置された HoopStats
Basketball Scoring（Michael Rarick、最終更新2019-03-08、$4.99）の
実測された不満を直した改善版。
仕様書: `~/workspace/research_notes/app-clone-candidates/hoopmate-spec.md`
名称・UI・文言はオリジナル（Apple Guideline 4.3 回避）。

## 直した不満（元アプリのUS/JPレビュー実測、2026-12-15）

1. **時計が開始／停止できない**（US 2024-12、2022-11「プレイを入力しないと
   時計を止められない。下段のボタンも効かない」）
   → 時計はプレイ入力と完全に独立。大きな開始／停止ボタンを常時表示。
2. **時間調節が長押しで試合中にやる暇がない**（JP 2023-03）
   → ±10秒／±1分のボタンで即調整。長押し不要。
3. **ファールが見にくい**（JP 2023-03）
   → チームファール（現ピリオド）と個人ファールを常時大きく表示。
   4ファール以上の選手は赤表示。
4. **統計をメール送信できない／エクスポートで落ちる**（US 2023-12、JP 2023-11）
   → OS標準の共有シートでテキストのボックススコアを送信（無料）。
   ProはCSVファイル共有。独自メール実装はしない。
5. **古くて不具合が多い、フリーズ、データ消失**（US 2025-01、2018、2014）
   → SwiftUIで全面作り直し。タップごとに自動保存し、クラッシュしても
   試合データが消えない。統計はプレイ一覧から常に再計算。
6. **使い方が分からない**（US 2019）→ Helpタブにチュートリアルを常設。
7. **Twitter連携が死んでいる**（US 2021）→ 死んだ外部連携は入れない。
8. **日本語対応が欲しい**（JP 2017）→ 英語／日本語ローカライズ（121キー）。
9. 深い統計が愛されている → リバウンド攻守・アシスト・スティール・
   ブロック・ターンオーバー・シュート試投数・＋/−・出場時間まで記録可。

- iOS 17+ / iPhone + iPad / SwiftUI / サーバ不要・完全オフライン
  （データは端末内JSONに自動保存）
- 無料ダウンロード + 買い切り（非消耗型）Proアンロック $4.99（StoreKit 2）。サブスクなし
- 試合中の記録は全部無料（コートサイドでペイウォールに当たらない設計）

## プロジェクト構成

```
HoopMate/
├── HoopMate.xcodeproj/            # Xcode 16形式（フォルダ同期グループ使用）
├── HoopMate.storekit              # StoreKitローカルテスト用商品定義（Pro $4.99）
├── HoopMate/                      # アプリ本体（同期グループ配下は自動でターゲットに入る）
│   ├── HoopMateApp.swift          # @main、Store/GameStore を環境に注入
│   ├── ContentView.swift          # タブ（試合／チーム／履歴／ヘルプ）
│   ├── GameView.swift             # 試合セットアップ、スコアボード、時計、記録、プレイ記録
│   ├── TeamsView.swift            # 保存チーム一覧、ロスター編集
│   ├── HistoryView.swift          # 終了試合一覧、ボックススコア、共有（テキスト/CSV）
│   ├── HelpView.swift             # チュートリアル
│   ├── Components.swift           # 大ボタン、選手チップ、ボックススコア行
│   ├── Models.swift               # チーム/選手/試合/イベント、統計計算、書き出し
│   ├── GameStore.swift            # 状態管理、時計、自動保存（JSON）
│   ├── StoreManager.swift         # StoreKit 2 購入/復元/権利確認、無料/Pro制限
│   ├── PaywallView.swift          # Pro案内・購入画面
│   ├── Localizable.xcstrings      # en/ja 文字列カタログ（121キー、version付き）
│   └── Assets.xcassets            # AppIcon（仮：紺地にバスケットボール）、AccentColor
├── ci/AppIcon-1024.png.b64        # 仮アイコンのbase64（push方式でPNGが送れないため）
└── codemagic.yaml                 # Codemagic ビルドチェック（アイコン復元ステップ入り）
```

## 無料 / Pro の線引き（実装済み）

| 項目 | 無料 | Pro（$4.99買い切り） |
|---|---|---|
| 試合記録（全スタッツ）・時計・取り消し | 可 | 可 |
| 基本ボックススコア・テキスト共有 | 可 | 可 |
| 保存チーム | 2チームまで | 無制限 |
| 試合履歴 | 直近5試合 | 無制限 |
| 詳細スタッツ（成功率、STL/BLK/TO、＋/−、出場時間） | 不可 | 可 |
| CSVエクスポート | 不可 | 可 |

## 仕様の解釈メモ

- ショットクロックはMVP対象外（元アプリの不満にも無く、将来課題）。
- シュート位置の記録（ショットチャート）はMVP対象外。試投数と成功率で代替。
- 無料の履歴上限は、試合終了時に古いものから自動で整理される。

## Macで開いてビルドする手順

1. このフォルダをMacにコピーし、`HoopMate.xcodeproj` を Xcode 16 以降で開く。
2. ターゲット HoopMate の Signing & Capabilities で自分の開発チームを選択する
   （Bundle ID `com.hoopmate.app` は必要に応じて変更）。
3. StoreKitテスト: スキーム編集 > Run > Options > StoreKit Configuration で
   `HoopMate.storekit` を選択すると、実課金なしで購入フローを確認できる。
4. iPhone / iPad（iOS 17+）で実行する。

## 未検証事項（重要）

- **この開発環境はLinuxで Xcode / Swift が無いため、コンパイル確認は一切できていません。**
  ファイル構成・JSON妥当性・括弧バランス・既知の地雷パターンの静的チェックのみ実施済み。
  初回ビルド（Codemagic）で型エラー等が出る可能性があります。
- 時計のブザー音・振動、共有シートの実挙動は実機確認が必要です。

## 未完成 / 残タスク

- [ ] GitHub 空リポジトリ作成（本人）と push、Codemagic 登録
- [ ] Codemagic での初回ビルドとエラー修正、実機確認
- [ ] App Store Connect に Pro 商品（`com.hoopmate.pro.unlock`、非消耗型、$4.99）を登録
- [ ] AppIcon の正式デザイン（現在は仮のボールマーク）
- [ ] アプリ名 HoopMate の正式決定（仮名）
- [ ] App Store 用のプライバシーポリシー、スクリーンショット、説明文
