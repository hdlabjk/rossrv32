# chat0.md → chat1.md の変更点

`prompt/chat0.md`（2. デザインの実装）を、2026-12-21 の rv1 作成作業で判明した事項に基づいて `prompt/chat1.md` に書き直した。
主な変更点を以下にまとめる。

## 追加した指示

| 箇所 | 追加内容 | 理由 |
| ---- | ---- | ---- |
| 共通ルール（新設） | ポート名による推測をさせず Language Template の属性で明示する／上流ファイルは変更せずラッパーで属性を付ける／RTL 変更後はモジュール参照を更新し Stale を確認する／指示毎に bd0 を保存する／git は Cygwin 経由 | 推測されたインターフェースが他の部分と矛盾し、Address Editor で CPUAXI が Incomplete になった。RTL 変更後に 7 セルが Stale のまま残っていた。 |
| コア接続 (b) | adapter の薄いラッパー picorv32_axi_adapter_wrap を connector と同じ指示の中で定義し、AXI 側 17 ポートに X_INTERFACE_IGNORE を付ける | picorv32_axi_adapter に属性が無く、IP Integrator がポート名から AXI マスター mem_axi を推測し、接続されていないアドレス空間ができていた（BD 41-2670）。picorv32.v は変更しない方針のため、ラッパーで推測を止める。 |
| コア接続 (d) | Address Editor での確認項目（CPU 側マスターが CPUAXI だけ、Incomplete / Unassigned なし、編集可能） | 「AXI マスターとして正しく認識」の判定基準が不明瞭だった。 |
| スレーブ概要 | 未割り当て領域を止めるモジュール rv1_axi_mapped_filter をアドレス決定後に入れる | 「無視」の実装方法とタイミングが不明瞭だった。 |
| スレーブ BRAM | AXI BRAM Controller を使うこと、Stand_Alone + xlslice での個別接続、Data2Mem 警告の許容 | BRAM_Controller モードでは COE 初期化が設定できない。Stand_Alone ではコントローラとインターフェース接続できない（MASTER_TYPE 不一致）。 |
| 結果の確認 | 未使用入力（pcpi_*）の定数 0 固定、シミュレーション前の generate_target / export_ip_user_files、テストベンチの条件 | validate で未接続入力の CRITICAL WARNING が出た。モジュール更新後に SmartConnect のシミュレーションライブラリが見つからないエラーが出た。 |

## 変更した指示

| 箇所 | chat0.md | chat1.md | 理由 |
| ---- | ---- | ---- | ---- |
| workspace 設定 | c:\cygwin\home\kikkawa\src\rossrv32 | C:\cygwin64\home\kikkawa\src\rossrv32 | c:\cygwin は存在しない。 |
| プロジェクト作成 | ボード指定なしが無い／作成場所なし | 「ボードの指定はなし」、part 名 xc7a35tcpg236-1、作成場所 rv1/ を明記 | 指示内容を明確化。 |
| RISC-V コア | clone 先・既存時の扱いが曖昧 | 既存なら clone しない、元の場所を参照して追加 | 既に picorv32 があり、追加方法も不明瞭だった。 |
| クロック | ポート名・リセットの配り方が不明 | 外部ポート clk_in1 / reset、POLARITY ACTIVE_HIGH、peripheral_aresetn（SmartConnect は interconnect_aresetn）、インスタンス名 | proc_sys_reset の C_EXT_RESET_HIGH は読み取り専用で、reset ポートの極性から伝わる。 |
| SRAM | モード・バイト書き込み・アドレス範囲が不明 | Stand_Alone、バイト単位書き込み、4KB 窓（rami 0x0000_0000-0x0000_0FFF）、モジュール名 rv1_bram_dec、rami_wr_req 出力、COE で ';' コメントを使わない | 初期状態では BRAM_Controller モードになり COE が設定できなかった。rami.coe の行末 ';' コメントにより先頭 1 語しか読み込まれなかった（ramd.coe はコメントなしで 4 語とも反映）。 |
| AXI バス | 接続先が無い | aclk / aresetn の接続先、ポート名 | 明確化。 |
| コア接続 | 「端子名、属性を追加するための接続モジュール」（属性の付け方・付ける側が不明） | connector は assign のみ、adapter 側は X_INTERFACE_IGNORE、SmartConnect 側は Language Template 形式でインターフェース名 CPUAXI の AXI マスターとして定義 | 当初は m_axi という名前で一部の属性のみ付け、adapter 側との接続も推測に依存していた。属性を付ける側とインターフェース名をユーザーが後から指定した。 |
| rdata 振り分け | モジュール名なし | rv_mem_mux / rdata_mux、cpu の mem_ready / mem_rdata の供給元、BRAM dout の分岐方法 | 明確化。 |
| 割り込み | ENABLE_IRQ 等の設定が無い | ENABLE_IRQ=1、ENABLE_IRQ_TIMER=0、irq[31:2]=0 固定、モジュール名 rv1_irq1_glue | 明確化。 |
| スレーブ GPIO | インスタンス名・ポート名・範囲なし | axi_gpio_0-3、外部ポート gpio_0-3、各 4KB、単一チャネル、割り込みなし | 明確化。 |
| 結果の保存 | 「それ以外の３つのモジュール」 | 対象モジュール 6 個を列挙（ラッパーも glue.v）、プロジェクトの参照先と Stale 確認 | モジュール数が増えた。 |
| まとめ | 「修了確認後」 | 「終了確認後」 | 誤字。 |

## 削除・統合した指示

- 作業中の確認・質問（Address Editor の確認、SmartConnect スレーブポートの確認、0x0000_0000 へのアドレス変更テスト、incomplete path の説明、GUI 起動、一時的な picorv32.v 変更など）は、上記「コア接続 (d)」と共通ルールに統合した。
- 保留とした課題（割り込みハンドラなどのソフト側対応、未割り当てアドレスアクセス時の CPU 停止、200MHz 動作、AXI エラー応答の未通知、ピン制約）はプロンプトに含めていない。
