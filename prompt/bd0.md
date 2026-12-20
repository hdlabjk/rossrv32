# bd0 デザイン作業記録 (2026-12-20)

対象デバイス: XC7A35T-1CPG236C (`xc7a35tcpg236-1`)
Vivado プロジェクト: `rv0/rv0.xpr`、Block Design: `bd0`

## 指示と作業内容

1. **Vivado プロジェクト rv0 / block design bd0 の作成**
   - `create_project rv0 ./rv0 -part xc7a35tcpg236-1`、`create_bd_design bd0`。

2. **picorv32 を GitHub から clone**
   - `YosysHQ/picorv32` を `rossrv32/picorv32` へ clone (Cygwin git, commit `ef203c2`)。

3. **picorv32/picorv32.v をプロジェクトに追加**

4. **BRAM 2 個 (rami, ramd) の作成と picorv32 lookahead 接続**
   - Block Memory Generator: Single Port RAM, Stand_Alone, 32bit x 1024 word, byte write enable,
     出力レジスタなし (読み出しレイテンシ 1)。
   - rami: `src/rami.coe`, 残りを `0x0000006f` で埋める。ramd: `src/ramd.coe`, 残りを `0x0` で埋める。
   - アドレス (確認の上 4KB に決定): rami `0x0000_0000-0x0000_0FFF`, ramd `0xFFFF_F000-0xFFFF_FFFF`。
   - STACKADDR は設定しない。

5. **進め方の指定**: 数ステップに分けて設計。validate・動作検証はデザイン終了まで行わない。
   bd は指示毎に同じ名前で保存。

6. **SmartConnect の追加**: `smartconnect_0` (S00_AXI x1, M00-M03_AXI x4)。

7. **コア部分の構成**: picorv32 → picorv32_axi_adapter → picorv32_axi_connector → SmartConnect。
   `0x8000_0000-0xBFFF_FFFF` のみ AXI へ。それ以外は mem_ready をマスク。割り込みなし。

8. **構成の修正**
   - BRAM glue は AXI につながず、clock/reset 以外は picorv32 にのみ接続。
   - AXI アドレスの glue は別モジュールにして picorv32 と picorv32_axi_adapter の間に挟む。
   - AXI と BRAM の調停: アドレスが BRAM 範囲になったサイクルで ena をアクティブにし、
     次のサイクルで mem_rdata を BRAM の dout に mux で切り替える。
   - mux と ena の FSM を含むモジュールを作り、ena / axi_rdata / BRAM dout を入力する。

9. **Clocking Wizard / System Reset の追加**
   - `clk_wiz_0`: 100MHz 入力、200MHz 出力、非同期 High アクティブリセット、locked 出力。
   - `rst_sys_0` (proc_sys_reset): 200MHz と locked を受ける。
   - 外部リセット `reset` (High アクティブ) 1 本を clk_wiz と rst_sys の両方が直接受ける。
   - その他の IP は clk_out1 (200MHz) と rst_sys のリセットを使用。

10. **GPIO 4 個の追加**
    - `gpio_0`-`gpio_3` (AXI GPIO, 8bit 双方向) を M00-M03 に接続、信号は外部ポート `gpio0`-`gpio3`。
    - アドレス: `0x8000_0000` / `0x8001_0000` / `0x8002_0000` / `0x8003_0000` (各 64KB)。
    - picorv32_axi_connector の adapter 側を AXI インターフェースから外し (X_INTERFACE_IGNORE)、
      `axi_connector/m_axi` を CPU 側の唯一の AXI アドレス空間にした。

11. **ソースの整理**
    - `src/picorv32_axi_connector.v`: connector 単体。
    - `src/glue.v`: `rv_bram_glue`, `rv_axi_glue`, `rv_mem_mux` の 3 モジュール。

12. **未接続端子の確認**: 要接続の端子なし (未使用出力と既定値で良い入力のみ)。

13. **デザイン終了 → validate とシミュレーション**
    - validate: エラー 0。警告 1 件 (`/axi_adapter/mem_axi` の不完全アドレスパス。adapter を
      ピン単位で接続しているためで実害なし) を残す。
    - シミュレーション: `$readmem` は使わず `rami.coe` の初期値のみで実行し、接続を確認。

## 最終構成

```
clk(100MHz) ─ clk_wiz_0 ─ clk_out1(200MHz) ─ 全 IP
reset ─┬─ clk_wiz_0/reset
       └─ rst_sys_0/ext_reset_in ─ peripheral_aresetn / interconnect_aresetn

                 ┌─ mem_glue (rv_bram_glue) ─ rami / ramd (ena, wea, addra, dina)
cpu (picorv32) ──┤  mem_la_*                        │ ena, douta
                 │                                  ▼
                 │                     mem_mux (rv_mem_mux) ─► cpu.mem_ready / mem_rdata
                 │                                  ▲ axi_ready / axi_rdata
                 └─ axi_glue (rv_axi_glue) ─► axi_adapter ─► axi_connector ─► smartconnect_0
                                                                                 ├ M00 ─ gpio_0 ─ gpio0
                                                                                 ├ M01 ─ gpio_1 ─ gpio1
                                                                                 ├ M02 ─ gpio_2 ─ gpio2
                                                                                 └ M03 ─ gpio_3 ─ gpio3
```

| 領域 | アドレス |
|---|---|
| rami (プログラム) | `0x0000_0000 - 0x0000_0FFF` |
| AXI (GPIO) | `0x8000_0000 - 0xBFFF_FFFF` (GPIO は `0x8000_0000 - 0x8003_FFFF`) |
| ramd (スタック/ヒープ) | `0xFFFF_F000 - 0xFFFF_FFFF` |

外部ポート: `clk`, `reset`, `trap`, `gpio0`-`gpio3` (トップは `bd0_wrapper`)。

## 検証結果

`sim/tb_bd0.v` (bd0_wrapper 全体、100MHz 入力、20us):

- MMCM lock 後に CPU リセット解除、`0x0` の `jal` で `0x20` へ。
- `0x40`/`0x44` をロード (`0fc31111`, `013c2222`)、OR した `0fff3333` を `0x48` にストアし読み戻し一致。
- `0x3c` の無限ループに到達。trap なし、停止アクセスなし。
- BRAM アクセスは lookahead により 1 サイクルで応答。

## ファイル

| ファイル | 内容 |
|---|---|
| `rv0/rv0.xpr` | Vivado プロジェクト |
| `rv0/rv0.srcs/sources_1/bd/bd0/bd0.bd` | Block Design |
| `src/glue.v` | rv_bram_glue / rv_axi_glue / rv_mem_mux |
| `src/picorv32_axi_connector.v` | AXI 接続モジュール |
| `src/rami.coe`, `src/ramd.coe` | BRAM 初期値 |
| `sim/tb_bd0.v` | テストベンチ (sim_1 のトップ) |
| `picorv32/` | YosysHQ/picorv32 (clone) |

## 残課題

- 200MHz でのタイミングは未確認 (lookahead の組み合わせ経路が厳しい可能性)。
- XDC (clk, reset, trap, gpio0-3 のピン割り当て) は未作成。
- GPIO は後でつなぎ直す予定。
- `ramd.coe` の内容は現在 `rami.coe` と同じ。
