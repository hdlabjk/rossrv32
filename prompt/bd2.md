# rv2 / rv2_bd デザイン作業記録 (2026-12-25)

対象ボード: Digilent Arty A7-100T（`digilentinc.com:arty-a7-100:part0:1.1`）
対象デバイス: `xc7a100tcsg324-1`
Vivado: 2025.2
Vivado プロジェクト: `rv2/rv2.xpr`、Block Design: `rv2_bd`、トップ: `rv2_bd_wrapper`
再作成用プロンプト: `prompt/prompt2.md`

## 指示と作業内容

1. **ボードの認識**
   - Arty A7-100 v1.1 のボードファイルは Xilinx Board Store にインストール済みだったが、`board.repoPaths` に入っておらず `get_board_parts` に出なかった。
   - ユーザーの了承を得て `%APPDATA%\Xilinx\Vivado\Vivado_init.tcl` を新規作成し、
     `set_param board.repoPaths [list C:/Users/kikkawa/AppData/Roaming/Xilinx/Vivado/2025.2/xhub/board_store/xilinx_board_store]` を追加（全 Vivado プロジェクトに影響）。
   - 新しいセッションで認識されることを確認。

2. **XDC とプロジェクト**
   - Digilent 公式の `Arty-A7-100-Master.xdc` を `src/arty/` にダウンロードし、`constrs_1` に追加。
   - `create_project rv2 ./rv2 -part xc7a100tcsg324-1`、ボードパート設定、`create_bd_design rv2_bd`。
   - 使えるボードインターフェースは 20 個（sys_clock、reset、ddr3_sdram、eth_mii、eth_mdio_mdc、ja-jd、led_4bits、usb_uart など）。

3. **搭載デバイスの確認（Q&A）**
   - DDR3L 256MB（MT41K128M16、16bit）、10/100 Ethernet（TI DP83848J、MII、RJ45）。
   - Pmod は 4 個（JA、JD は標準、JB、JC は高速）。

4. **SmartConnect バスと DRAM / Ethernet / Pmod の接続**
   - マスター: ユーザーの選択で、仮のマスター `jtag_axi_0`（JTAG to AXI、AXI4）。CPU は後で差し替え。
   - `mig_0` のボード自動接続ルールが Vivado の Tcl エラー（`can't read "board_if"`）で失敗。
     ボードの `mig.prj` を `rv2/rv2.srcs/sources_1/bd/rv2_bd/ip/rv2_bd_mig_0_0/mig_a.prj` に複製し、
     SystemClock を No Buffer、ModuleName を `rv2_bd_mig_0_0` に変更、System_Clock のピン指定を削除して
     `CONFIG.XML_INPUT_FILE` に指定（DDR3 のピン・タイミングはボード設定のまま）。`ui_clk` は 81.25MHz、AXI データ幅 128bit。
   - `clk_wiz_0`: 入力 sys_clock（ボードルール）、リセット reset（ボードルール、Low アクティブ）。
     出力 `clk_mig_sys` 100MHz → MIG `sys_clk_i`、`clk_mig_ref` 200MHz → MIG `clk_ref_i`、`clk_eth_ref` 25MHz → 外部ポート `eth_ref_clk`。
     `locked` → MIG `sys_rst`。
   - `rst_ui`（proc_sys_reset）: `ui_clk`、`ui_clk_sync_rst`（ext_reset_in、High アクティブは自動伝搬）、`mmcm_locked`（dcm_locked）。
   - `smartconnect_0`: S00 x1、M00-M03 x4、`ui_clk` 1 系統。
   - `axi_ethernetlite_0`: MII / MDIO をボードルールで接続。
   - Pmod: `gpio_pmod_ab`（JA = GPIO、JB = GPIO2）、`gpio_pmod_cd`（JC、JD）。各 8bit 双方向、デュアルチャネル、割り込みあり。
     外部インターフェース `ja`-`jd`。
   - XDC: Pmod 32 行と `eth_ref_clk`（G18）を有効にし、ポート名を `ja_tri_io[n]` 等に変更。
   - 合成して確認: 全 101 ポートに LOC / IOSTANDARD があり、ピンの重複なし。DRC の CFGBVS-1 警告に対応して
     XDC の末尾に `CFGBVS VCCO`、`CONFIG_VOLTAGE 3.3` を追加。REQP-1709（MIG 内 PLL）は許容。

5. **アドレス設定**
   - 指示: MIG を 0xA000_0000、eth_mii を 0x9001_0000 に。GPIO が MIG の範囲と重なるため、ユーザーの選択で移動。
   - 最初の保存時に `save_bd_design` と Vivado 終了を並列に実行してしまい、保存されず、SmartConnect の生成物の一部が消えた。
     再設定・保存・`generate_target` で復旧し、`.bd` ファイルに新アドレスが入っていることを確認。

6. **GUI での確認**: GUI モードで Vivado を起動し、`rv2_bd` を開いた（レイアウトを自動整列して保存）。ユーザー確認で意図どおり。

7. **validate と端子の照合**
   - `validate_bd_design -force`: エラー・警告なし。
   - DDR3 48 本: 生成された MIG の XDC とボードの `mig.prj` でピン番号・IOSTANDARD が全一致。
   - 合成ネットリスト: `sys_clock` E3 / LVCMOS33、`reset` C2 / LVCMOS33、`eth_ref_clk` G18、`ddr3_sdram_ck_p[0]` U9 / DIFF_SSTL135、
     `ddr3_sdram_reset_n` K6 / SSTL135。
   - リセットの経路: RESET ボタン（C2）→ clk_wiz → locked → MIG `sys_rst` → `ui_clk_sync_rst` / `mmcm_locked` → `rst_ui`
     → `interconnect_aresetn`（SmartConnect）/ `peripheral_aresetn`（MIG `aresetn`、JTAG-AXI、Ethernet Lite、GPIO）。

8. **合成**
   - `synth_1`: エラー 0、クリティカル警告 0、警告 30（Ethernet Lite / GPIO の `ip2intc_irpt`、MIG の `ui_addn_clk_*` の未接続のみ）。
   - 使用率: LUT 13,090（20.7%）、レジスタ 15,346（12.1%）、BRAM 6.5（4.8%）、DSP 0、IOB 101（48.1%）、
     MMCM 2、PLL 1、BUFG 14。

9. **割り込みの検討（Q&A）**
   - Ethernet Lite の `ip2intc_irpt`（レベル、High）は picorv32 の irq に接続可能。irq[0]-[2] は picorv32 の内部要因
     （タイマー、EBREAK/ECALL/不正命令、バスエラー）と共用なので、外部割り込みは irq[3] 以降を推奨。
     rv1 の irq[1]（rami 書き込み）は不正命令などと同じ番号である点に注意。
   - MIG 7 Series には割り込み出力が無い。`init_calib_complete` は CPU のリセット解除条件か GPIO 入力として使うのがよい。

## 最終状態

| スレーブ | アドレス | サイズ |
|---|---|---|
| gpio_pmod_ab（JA/JB） | 0x9000_0000 | 64KB |
| axi_ethernetlite_0（eth_mii） | 0x9001_0000 | 64KB |
| gpio_pmod_cd（JC/JD） | 0x9002_0000 | 64KB |
| mig_0（DDR3） | 0xA000_0000 | 256MB |

- 作成・変更したファイル: `src/arty/Arty-A7-100-Master.xdc`、`rv2/`（プロジェクト一式、`rv2_bd.tcl`、MIG の `mig_a.prj`）、
  `%APPDATA%\Xilinx\Vivado\Vivado_init.tcl`（ワークスペース外）。
- validate、合成は成功。実装・ビットストリームは未実行。

## 残課題

- picorv32 を rv2 に移植し、jtag_axi_0 と差し替える（rv1 の構成、BRAM、割り込み）。
- Ethernet Lite / GPIO の割り込みを irq[3] 以降に接続。`init_calib_complete` で CPU のリセット解除を制御。
- `mig_a.prj` は MIG の再生成に必須（プロジェクト移動時に一緒に扱う）。
- 実装、タイミング確認、ビットストリーム生成、実機（JTAG-AXI）での DDR3 / GPIO の読み書き確認。
