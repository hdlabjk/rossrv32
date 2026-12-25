rv2 / rv2_bd デザイン作成プロンプト集

Digilent Arty A7-100T 用の rv2 プロジェクトを作成した作業（2026-12-25）で使った指示を、判明した事項を反映して書き直したものです。
上から順に 1 行ずつ指示すると、同じデザインを再作成できます。
作業記録は `prompt/bd2.md`、使用リソースは `prompt/report2.md` を参照してください。

## 全体に共通する前提（最初に一度指示する）

| 概要 | プロンプト |
| ---- | ---- |
| 共通ルール | 以降の作業では次を守ってください。(1) workspace は C:\cygwin64\home\kikkawa\src\rossrv32。(2) git は Cygwin 経由で使う。(3) picorv32/picorv32.v など上流のファイルは変更しない。(4) 各指示の最後に BD rv2_bd を同じ名前で保存する。(5) Vivado の終了は、直前のコマンド（保存など）の完了を確認してから行う（保存と終了を並列に実行しない）。 |

## ボードの確認（Q&A）

| 概要 | プロンプト |
| ---- | ---- |
| ボード認識 | 新しいデザイン。Digilent Arty A7-100T を使います。Vivado でこのボードを認識できますか？ ボードファイルが Xilinx Board Store にインストール済みでも board.repoPaths に入っていない場合は、%APPDATA%\Xilinx\Vivado\Vivado_init.tcl に set_param board.repoPaths を追加して、どのセッションでも認識されるようにしてください。 |
| XDC | Digilent の公式マスター XDC（GitHub Digilent/digilent-xdc の Arty-A7-100-Master.xdc）を src/arty/ にダウンロードし、制約ファイルとして追加してください。 |
| プロジェクト作成 | Vivado プロジェクト rv2 をワークスペース直下の rv2/ に作成します。ボードパートは digilentinc.com:arty-a7-100:part0:1.1（xc7a100tcsg324-1）、block design は rv2_bd です。IPI でボードのリソース（Board タブ）を使えるようにしてください。 |
| 搭載デバイス | このボードには DRAM、Ethernet RJ45 が搭載されていますか？ また Pmod はいくつ接続できますか？ |

## デザインの実装

| 概要 | プロンプト |
| ---- | ---- |
| クロック | Clocking Wizard（clk_wiz_0）を追加し、入力はボードインターフェース sys_clock（100MHz、E3）、リセットはボードインターフェース reset（C2、Low アクティブ、resetn）にボードルールで接続します。出力は clk_mig_sys 100MHz、clk_mig_ref 200MHz、clk_eth_ref 25MHz の 3 本です。clk_eth_ref は外部出力ポート eth_ref_clk（Ethernet PHY の 25MHz 基準クロック、G18）に出します。 |
| DRAM | MIG 7 Series（mig_0）でボードの DDR3（ddr3_sdram）を接続します。Vivado 2025.2 では MIG のボード自動接続ルールが Tcl エラー（board_if 未定義）で失敗するため、ボードの mig.prj を MIG の IP ディレクトリに mig_a.prj として複製し、SystemClock を Single-Ended から No Buffer に変更、ModuleName を rv2_bd_mig_0_0 に変更、System_Clock のピン指定を削除したうえで、CONFIG.XML_INPUT_FILE に mig_a.prj を指定してください。DDR3 のピン・タイミングはボード設定のままとします。sys_clk_i に clk_mig_sys、clk_ref_i に clk_mig_ref、sys_rst（Low アクティブ）に clk_wiz_0 の locked を接続し、DDR3 インターフェースは外部ポート ddr3_sdram に出します。 |
| AXI クロック・リセット | AXI バス全体のクロックは MIG の ui_clk（81.25MHz）とします。Processor System Reset（rst_ui）を追加し、slowest_sync_clk に ui_clk、ext_reset_in に ui_clk_sync_rst（High アクティブ）、dcm_locked に mmcm_locked を接続します。SmartConnect の aresetn には interconnect_aresetn、それ以外の AXI IP の aresetn には peripheral_aresetn を接続します。 |
| AXI マスター | CPU は後で接続するため、仮のマスターとして JTAG to AXI Master（jtag_axi_0、AXI4）を置きます。 |
| AXI バス | SmartConnect（smartconnect_0）を追加します。スレーブ側 S00_AXI を 1 つ（jtag_axi_0 の M_AXI を接続）、マスター側 M00_AXI-M03_AXI を 4 つ、クロックは 1 系統にします。M00 に MIG、M01 に Ethernet、M02 と M03 に Pmod 用 GPIO を接続します。 |
| Ethernet | AXI Ethernet Lite（axi_ethernetlite_0）を追加し、MII をボードインターフェース eth_mii、MDIO を eth_mdio_mdc にボードルールで接続します。割り込み ip2intc_irpt は CPU 接続時まで未接続とします。 |
| Pmod | DRAM、Ethernet と競合しない範囲で Pmod を接続します。ボード定義の ja-jd は Digilent 独自の pmod_rtl 型で標準 IP では使えないため、AXI GPIO を 2 個（gpio_pmod_ab、gpio_pmod_cd）、それぞれデュアルチャネル、8bit 双方向、割り込みありで追加し、GPIO を外部インターフェース ja、jb（gpio_pmod_ab の GPIO / GPIO2）、jc、jd（gpio_pmod_cd の GPIO / GPIO2）に出します。マスター XDC の Pmod JA-JD の行（32 行）と eth_ref_clk の行を有効にし、ポート名を ja_tri_io[n] などラッパーの端子名に合わせてください。DDR3・Ethernet・クロック・リセットはボード定義から制約されるので XDC では有効にしません。XDC の末尾に CFGBVS VCCO と CONFIG_VOLTAGE 3.3 を追加します。 |
| アドレス | アドレスを次のように設定します。gpio_pmod_ab 0x9000_0000、axi_ethernetlite_0（eth_mii）0x9001_0000、gpio_pmod_cd 0x9002_0000（各 64KB）、MIG 0xA000_0000（256MB）。いずれも picorv32 の AXI 窓 0x8000_0000-0xBFFF_FFFF に収まります。 |
| ラッパー | BD を保存し、HDL ラッパー rv2_bd_wrapper を作成してトップにしてください。再作成用に write_bd_tcl で rv2/rv2_bd.tcl も書き出します。 |
| GUI 確認 | GUI で結果を確認したい。（Diagram、Address Editor、Board タブで確認） |
| 端子・validate | validate はできますか？ clock、DRAM の端子はボードの仕様に従っていますか？（ボードの part0_pins.xml、mig.prj と、生成された制約・合成ネットリストのピンを照合） リセットはどこにつながっていますか？ |
| 合成 | 合成してください。全体の使用率と警告の内容も報告してください。 |

## 次の段階に向けた確認（Q&A）

| 概要 | プロンプト |
| ---- | ---- |
| 割り込み | picorv32 を使う場合、ETH_MII から割り込みを受けることはできますか？ また MIG から割り込みを受けるメリットはありますか？（picorv32 の irq[0]-irq[2] は内部要因と共用なので外部割り込みは irq[3] 以降を推奨。MIG には割り込みが無く、init_calib_complete は CPU のリセット解除条件か GPIO 入力として使う） |
| まとめ | rv2 を作成するために必要なプロンプトを prompt/prompt2.md に保存、今回の作業を prompt/bd2.md に保存。bd2.md に保存する時点までで使用したトークン、実行時間などの使用リソースを prompt/report2.md に保存。そのあと、Vivado を終了し、終了確認後に VSCode を終了。 |
