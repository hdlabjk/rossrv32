# rv3 / bd3 作業記録

picorv32 で動くカスタムマイクロコントローラを、Vivado IP Integrator で作成した記録。

- 作業日: 2026-12-26
- ボード: Digilent Arty A7-100T (`xc7a100tcsg324-1`、ボード定義 `digilentinc.com:arty-a7-100:part0:1.1`)
- ツール: Vivado 2025.2
- プロジェクト: `rv3/rv3.xpr`、ブロックデザイン: `bd3`

## 1. 状態

| 項目 | 状態 |
|---|---|
| ブロックデザイン | 完成、保存済み |
| validate | エラー 0 件、CRITICAL WARNING 1 件 (7 章) |
| シミュレーション | コンパイルから終了 (20.2 us) までエラーなし |
| 論理合成、配置配線、タイミング | 未実施 |
| 実機確認 | 未実施 |
| DRAM、Ethernet の動作 | 未確認 (モデルなし) |

## 2. ファイル

| ファイル | 内容 |
|---|---|
| `src/glue3.v` | グルーロジック、picorv32 とアダプタの薄いラッパ |
| `src/picorv32_axi_connector.v` | AXI の端子名と属性の変換。既存ファイルを変更せずに使用 (rv0、rv1 も参照) |
| `src/board.xdc` | Digilent のマスタ XDC。PMOD 32 ピン、`eth_ref_clk`、`CFGBVS`、`CONFIG_VOLTAGE` を有効化 |
| `src/mig3.prj` | MIG の設定。ボード標準から `SystemClock` を `No Buffer` に変更 |
| `src/tb3.v` | 最小限のテストベンチ (クロックとリセットのみ) |
| `src/rami.coe`, `src/ramd.coe`, `src/rama.coe` | BRAM の初期値 (変更なし) |
| `picorv32/picorv32.v` | CPU コア (変更なし、参照で追加) |

`rv3/` は `.gitignore` の `rv*/` に該当し、Git に記録されない。再現用の Tcl は作成していない。

## 3. 構成

```text
cpu (picorv32_wrap)
 |- look-ahead -> rami_dec -> rami --+
 |- look-ahead -> ramd_dec -> ramd --+-> mem_mux -> mem_ready / mem_rdata -> cpu
 |- look-ahead -> invalid_dec -------+
 |- mem_valid --> axi_dec -> axi_adapter (応答は mem_mux へ)
 |                             -> axi_connector (CPUAXI) -> smartconnect_0
 |- trap --> irq_dec -> irq -> cpu

smartconnect_0
 M00 axi_bram_ctrl_0 -> rama
 M01-M04 gpio_ja, gpio_jb, gpio_jc, gpio_jd
 M05 eth (AXI EthernetLite)
 M06 mig (DDR3L)
```

### glue3.v のモジュール

| モジュール | セル | 役割 |
|---|---|---|
| `glue_reset_inv` | `glue_reset_inv_0` | ボードリセット (Low 有効) を Clocking Wizard 用に反転 |
| `glue_rami_dec` | `rami_dec` | `rami` のアドレスデコード。読み出しのみ |
| `glue_ramd_dec` | `ramd_dec` | `ramd` のアドレスデコード。バイト書き込み対応 |
| `glue_axi_dec` | `axi_dec` | AXI 領域のときだけ `mem_valid` をアダプタに渡す |
| `glue_invalid_dec` | `invalid_dec` | 無効アクセスを検出し、`ready` と割り込み要因を出す |
| `glue_oneshot` | (`irq_dec` の内部) | レベル信号を 1 クロックのパルスに変換 |
| `glue_irq_dec` | `irq_dec` | 割り込み要因を `irq[31:0]` に割り当て |
| `glue_mem_mux` | `mem_mux` | `mem_ready` の生成と `mem_rdata` の選択 |
| `picorv32_wrap` | `cpu` | 端子属性の宣言、PCPI、`eoi`、トレース端子の処理 |
| `picorv32_axi_adapter_wrap` | `axi_adapter` | AXI 端子の自動推測を止める |

## 4. アドレスマップ

| 範囲 | サイズ | 接続先 |
|---|---|---|
| `0x0000_0000` - `0x0000_0fff` | 4 KB | `rami` (命令、読み出し専用) |
| `0x8000_0000` - `0x8000_0fff` | 4 KB | `rama` |
| `0x8001_0000` - `0x8001_0fff` | 4 KB | PMOD A (GPIO) |
| `0x8001_1000` - `0x8001_1fff` | 4 KB | PMOD B (GPIO) |
| `0x8001_2000` - `0x8001_2fff` | 4 KB | PMOD C (GPIO) |
| `0x8001_3000` - `0x8001_3fff` | 4 KB | PMOD D (GPIO) |
| `0x9000_0000` - `0x9000_ffff` | 64 KB | Ethernet |
| `0xa000_0000` - `0xafff_ffff` | 256 MB | DRAM (MIG) |
| `0xffff_f000` - `0xffff_ffff` | 4 KB | `ramd` (データ) |

- AXI 領域は `0x8000_0000` - `0xbfff_ffff`。この中の未割り当てアドレスには対策を入れていない。
- `rami` への書き込みと、`rami`、`ramd`、AXI のどれにも属さないアドレスへのアクセスは、割り込みを発生させて無視する。読み出し値は 0。

## 5. クロック、リセット、割り込み

### クロック

| クロック | 周波数 | 用途 |
|---|---|---|
| `clk_out1` | 200 MHz | CPU、AXI、BRAM、周辺 IP、割り込み |
| `clk_out2` | 100 MHz | MIG の入力クロック |
| `clk_out3` | 200 MHz | MIG の基準クロック (固定) |
| `clk_out4` | 25 MHz | Ethernet PHY (`eth_ref_clk`) |
| `mig/ui_clk` | 約 81.25 MHz | MIG の AXI 側、SmartConnect の `aclk1` |

### リセット

- ボードのリセットボタン (Low 有効) を、`proc_sys_reset_0` と、反転して `clk_wiz_0` に接続。
- `proc_sys_reset_0` は `clk_out1` で動作。リセットする回路がすべて `clk_out1` で動くため、`slowest_sync_clk` は変更していない。
- `proc_sys_reset_mig` は `ui_clk` で動作し、MIG の AXI 側だけをリセットする。
- MIG の `sys_rst` (Low 有効) には `clk_wiz_0/locked` を接続。
- CPU は DRAM のキャリブレーション終了を待たずに起動する。

### 割り込み

| 番号 | 要因 | ワンショット |
|---|---|---|
| 0 | `trap` | なし |
| 1, 2 | コア内部 (不正命令など、アドレス不整列) | - |
| 3 | `rami` への書き込み | 不要 (パルス) |
| 4 | 未実装領域へのアクセス | 不要 (パルス) |
| 5 | DRAM のキャリブレーション終了 | あり |
| 8, 9, 10, 11 | PMOD A, B, C, D の GPIO | あり |
| 12 | Ethernet | 不要 (IP が 1 クロックのパルスを出力) |

割り込みの開始アドレスは `0x0000_0010`。`ENABLE_IRQ=1`、`ENABLE_IRQ_TIMER=0`。

## 6. 設計上の判断

| 判断 | 理由 |
|---|---|
| BRAM は待ちなしで応答 | look-ahead は `mem_valid` の 1 クロック前に有効になるため、`ena` を 1 クロック遅らせた信号を `ready` に使える |
| `picorv32_axi` を使わない | BRAM をつなぐためのメモリ端子が外に出ていない |
| アダプタの前にアドレス判定を置く | `picorv32_axi_adapter` はすべてのアクセスを AXI に出す |
| MIG の基準クロックを CPU と分離 | CPU のクロックを後で下げても 200 MHz を保つため |
| MIG の入力を `No Buffer` に変更 | ボードの 100 MHz ピンを Clocking Wizard が使っているため |
| `rama` を `Stand_Alone` モードで使用 | `BRAM_Controller` モードでは COE で初期化できない |
| `rama` の `EN_SAFETY_CKT` を無効化 | BRAM Controller が `rsta_busy` を見ないため、リセット直後のアクセスを取りこぼさないようにする |
| `C_AUX_RESET_HIGH=0` を明示 | 未接続の `aux_reset_in` は 1 に固定され、High 有効のままだとリセットが解除されない |
| クロック属性に `FREQ_HZ` を書かない | 周波数を変えたときの不一致エラーを避けるため |

## 7. 残っている警告

- **CRITICAL WARNING `BD 41-237`:** `rama/BRAM_PORTA` と `axi_bram_ctrl_0/BRAM_PORTA` の `MASTER_TYPE` が不一致。種類の宣言の違いだけで、信号は正しく接続されている。`rama` の COE 初期化を優先して残した。
- **`BD 41-1306`:** `rami` と `ramd` の端子を 1 本ずつ接続したために出る。Tcl に書き出すと接続を再現できない可能性があると表示される。
- **`BD 41-2384`:** `rama/addra` (32 ビット) とコントローラ (12 ビット) の幅の違い。上位ビットは 0 に固定されている。

## 8. ソフトウェアの注意点

- リセット直後はすべての割り込みがマスクされている。`maskirq` 命令で許可する。
- GPIO と Ethernet の割り込みは、IP のレジスタでも許可が必要。
- `trap` に入ると CPU はリセットまで停止する。要因 0 の割り込み処理は実行されない。
- `rami` の最終ワード (`0x0000_0ffc`) に分岐命令を置かない。次のアドレスの先読みで要因 4 の割り込みが発生する。
- AXI のエラー応答は CPU に伝わらない。

## 9. シミュレーションの結果

- `rami`、`ramd`、`rama` の初期値と埋め値は、指定どおりに反映された。
- 終了時点で、CPU は `rami.coe` の最後の無限ループ (`0x50`) に到達しており、`trap` と未実装領域へのアクセスは発生していない。
- DDR3 と Ethernet PHY のモデルがないため、DRAM のキャリブレーションは完了しない。

## 10. 残作業

1. 論理合成とタイミングの確認。200 MHz では動作しない見込みのため、`clk_out1` の周波数を見直す。
2. DDR3 モデルを加えたシミュレーション (キャリブレーション、割り込み 5)。
3. 割り込みと無効アクセスの動作確認。
4. フラッシュの型番の確認。マニュアルは `S25FL128SAGMF100`、ボード定義は `N25Q128A13ESF40` で異なる。

## 11. 作業中に起きた問題

- **モジュールが見つからない:** `glue3.v` に追加した `glue_mem_mux` を Vivado が認識しなかった。RTL は正常で、プロジェクトを開き直すと解決した。
