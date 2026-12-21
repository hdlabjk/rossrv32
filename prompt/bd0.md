# bd0 デザイン作業記録 (2026-12-21)

対象デバイス: XC7A35T-1CPG236C (`xc7a35tcpg236-1`)、ボード指定なし
Vivado: 2025.2
Vivado プロジェクト: `rv1/rv1.xpr`、Block Design: `bd0`
（前回 2026-12-20 の rv0 の記録は git の履歴 `335f2a1` を参照）

## 指示と作業内容

1. **workspace**: 指定の `c:\cygwin\...` は存在しないため、`C:\cygwin64\home\kikkawa\src\rossrv32` を使用。

2. **Vivado プロジェクト rv1 / block design bd0 の作成**
   - `create_project rv1 ./rv1 -part xc7a35tcpg236-1`、`create_bd_design bd0`。

3. **picorv32.v の追加**: `picorv32/` は既存のため clone せず、`picorv32/picorv32.v` を参照で追加。

4. **クロックとリセット**
   - `clk_wiz_0`: 入力 100MHz (`clk_in1`)、出力 `clk_out1` 200MHz、High アクティブリセット、locked。
   - `proc_sys_reset_0`: `clk_out1` と locked を受ける。外部ポート `reset` (POLARITY ACTIVE_HIGH) で
     clk_wiz と proc_sys_reset の両方をリセット。
   - 以降の IP は `clk_out1` と `peripheral_aresetn`（SmartConnect は `interconnect_aresetn`）を使用。

5. **BRAM rami / ramd と look-ahead デコーダ**
   - Block Memory Generator: Stand_Alone, Single Port RAM, 32bit x 1024 word, バイト書き込み,
     出力レジスタなし (レイテンシ 1)。
   - rami: `src/rami.coe`、残りを `0x0000006f`。ramd: `src/ramd.coe`、残りを `0x0`。
   - デコーダ `rv1_bram_dec` (`bram_dec`): rami `0x0000_0000-0x0000_0FFF` (読み出し専用、書き込み要求は
     `rami_wr_req`)、ramd `0xFFFF_F000-0xFFFF_FFFF`。

6. **SmartConnect**: `smartconnect_0` (S00_AXI x1, M00-M04_AXI x5)。

7. **コア接続**: cpu → `axi_decode` (`rv_axi_glue`, `0x8000_0000-0xBFFF_FFFF` のみ通す) →
   `axi_adapter` → `axi_connector` → SmartConnect S00_AXI。

8. **rdata 振り分け**: `rdata_mux` (`rv_mem_mux`)。BRAM の ena が立った次のサイクルで BRAM の dout を選択。
   BRAM とデコーダ間は dout 分岐のため個別信号で接続。

9. **割り込み**: `ENABLE_IRQ=1`, `ENABLE_IRQ_TIMER=0`。irq[0] = `trap`、irq[1] = `rv1_irq1_glue`
   (`rami_wr_req` と `mem_la_write`)、irq[31:2] = 0 (`irq_concat`, `irq_unused`)。eoi は未接続。

10. **スレーブ BRAM**: `axi_bram_ctrl_0` (シングルポート、32bit) + `rama` (Stand_Alone、`src/rama.coe`、残り 0)。
    コントローラの `bram_addr_a[11:2]` を `rama_addr_slice` (xlslice) で接続し、他は個別接続。
    アドレス `0x8000_0000` / 4KB。

11. **スレーブ GPIO**: `axi_gpio_0`-`axi_gpio_3` (8bit 双方向)、外部ポート `gpio_0`-`gpio_3`、
    アドレス `0x9000_0000` / `0x9000_1000` / `0x9000_2000` / `0x9000_3000` (各 4KB)。
    未割り当て領域を止める `rv1_axi_mapped_filter` (`axi_mapped_filter`) を axi_decode と adapter の間に追加。

12. **ソースの整理**
    - `src/picorv32_axi_connector.v`: connector のみ。
    - `src/glue.v`: `rv1_bram_dec`, `rv_axi_glue`, `rv_mem_mux`, `rv1_irq1_glue`, `rv1_axi_mapped_filter`,
      `picorv32_axi_adapter_wrap`（ほかに未使用の `rv_bram_glue`）。

13. **validate とシミュレーション**
    - 未接続だった `cpu/pcpi_wr`, `pcpi_rd`, `pcpi_wait`, `pcpi_ready` を xlconstant で 0 に固定。
    - テストベンチ `rv1/rv1.srcs/sim_1/new/tb_bd0.v` (bd0_wrapper、100MHz、reset 100ns 後に解除、2us)。
    - XSim で 2us まで実行できることを確認（結果の分析は行っていない）。

14. **AXI マスターの属性の修正（Address Editor の観点）**
    - connector の SmartConnect 側を、Language Template 形式の属性でインターフェース `CPUAXI`
      (aximm, master, AXI4-Lite 32bit) として定義。adapter 側の `s_axi_*` は X_INTERFACE_IGNORE。
    - インターフェース名変更でアドレス割り当てが外れたため、`CPUAXI` に 5 領域を再割り当て。
    - `picorv32_axi_adapter` には属性が無く、ポート名から AXI マスター `mem_axi` が推測されていた。
      このため Address Editor で CPUAXI が Incomplete に表示され、validate で BD 41-2670 が出ていた。
    - 切り分けとして `picorv32.v` に一時的に X_INTERFACE_IGNORE を付けて解消を確認した後、元に戻した。
    - 恒久対策として薄いラッパー `picorv32_axi_adapter_wrap` を追加し、AXI 側 17 ポートに
      X_INTERFACE_IGNORE を付けて `axi_adapter` を差し替え（26 本の接続を照合して維持）。
    - Address Editor: CPU 側マスターは `/axi_connector/CPUAXI` のみ、Incomplete / Unassigned なし、編集可能。
      0x0000_0000 への変更テストも可能だった（その後元に戻した）。
    - GUI 操作中に Vivado が 1 回終了したため、GUI モードで再起動して作業を継続。

15. **最終状態**
    - アドレス: `axi_bram_ctrl_0` 0x8000_0000 / 4KB、`axi_gpio_0`-`3` 0x9000_0000-0x9000_3000 / 各 4KB。
    - モジュール参照の Stale 0 件。validate の警告は Data2Mem の 1 件のみ（許容）。
    - シミュレーションは 2us まで実行可能。

## 残課題（保留）

- `rami.coe` が先頭 1 語しか反映されない（行末コメントの ';' がベクタ終端として扱われるためと推定）。
- 割り込みハンドラなどソフト側の対応、`trap` を割り込みに使う仕様の扱い、IRQ1 と内部例外（EBREAK など）の共用。
- 未割り当てアドレスアクセス時に CPU が停止する（応答しない）。
- 200MHz では動作しない見込み（コア構成とパイプライン段数の検討が必要）。
- AXI のエラー応答（BRESP/RRESP）を CPU に通知していない。
- ピン制約が未設定。
