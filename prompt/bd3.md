# bd3 作業記録

picorv32 を使ったカスタムマイクロコントローラのブロックデザイン `bd3` を、Vivado プロジェクト `rv3` に作成した記録。作業日は 2026-12-29。

## 結果

- validate: エラー 0 件、Critical Warning 0 件
- シミュレーション: 31 us までエラーなく実行。CPU は `trap` を起こさず `rami` のプログラムを最後の自己ループ (`0x50`) まで実行した
- 未実施: 論理合成、配置配線、タイミング確認、実機確認
- 未確認: 読み書きしたデータの値、DRAM・GPIO・Ethernet・割り込みの動作 (テストベンチに DDR3 モデルなし)

## 環境

| 項目 | 内容 |
|---|---|
| ツール | Vivado 2025.2 |
| ボード | Digilent Arty A7-100T (`digilentinc.com:arty-a7-100:part0:1.1`) |
| FPGA | `xc7a100tcsg324-1` |
| CPU コア | YosysHQ/picorv32、コミット `ef203c2` (無変更) |

## ファイル

| ファイル | 内容 |
|---|---|
| `src/bd3.tcl` | BD 作成用 TCL (MIG 設定を含む) |
| `src/glue3.v` | グルーロジックとアダプタのラッパ |
| `src/picorv32_axi_connector.v` | AXI の端子名・属性変換 |
| `src/rami.coe`, `src/ramd.coe` | BRAM の初期値 |
| `src/board.xdc` | Digilent のマスター XDC。PMOD と `eth_ref_clk` の行を有効化 |
| `src/mig.prj` | ボード定義の MIG 設定を、入力クロック No Buffer に変更したもの |
| `src/tb_bd3.v` | テストベンチ (クロックとリセットのみ) |
| `picorv32/picorv32.v` | CPU コア。プロジェクトから参照 |
| `rv3/` | Vivado プロジェクト。トップは `bd3_wrapper` |

`bd3.tcl` を実行する前に、`glue3.v`、`picorv32_axi_connector.v`、`picorv32.v` をプロジェクトに追加しておく必要がある。COE は絶対パスで記録されている。

## 構成

```text
picorv32_0 --+-- rami_dec_0 -- rami
             +-- ramd_dec_0 -- ramd
             +-- mem_dec_0  (AXI 範囲と無効アクセスの判定)
             +-- picorv32_axi_adapter_0 -- picorv32_axi_connector_0 -- smartconnect_0
mem_mux_0  : mem_ready の生成と mem_rdata の選択
irq_dec_0  : 割り込み要因の割り当て

smartconnect_0 -- M00 axi_bram_ctrl_0 -- rama
               -- M01-M04 axi_gpio_a/b/c/d (PMOD A-D)
               -- M05 axi_ethernetlite_0
               -- M06 mig_7series_0 (DDR3)
```

### アドレスマップ

AXI アドレスは 30 ビット。CPU から見たアドレスは `0x8000_0000` を足した値。

| 領域 | CPU アドレス | AXI アドレス | サイズ |
|---|---|---|---|
| `rami` (読み出し専用) | `0x0000_0000` | - | 4 KB |
| `rama` | `0x8000_0000` | `0x0000_0000` | 4 KB |
| PMOD A | `0x8001_0000` | `0x0001_0000` | 4 KB |
| PMOD B | `0x8001_1000` | `0x0001_1000` | 4 KB |
| PMOD C | `0x8001_2000` | `0x0001_2000` | 4 KB |
| PMOD D | `0x8001_3000` | `0x0001_3000` | 4 KB |
| Ethernet | `0x9000_0000` | `0x1000_0000` | 8 KB |
| DRAM | `0xa000_0000` | `0x2000_0000` | 256 MB |
| `ramd` | `0xffff_f000` | - | 4 KB |

### クロック

| クロック | 周波数 | 用途 |
|---|---|---|
| `sys_clock` | 100 MHz | ボード入力 |
| `clk_out1` | 200 MHz (仮) | CPU、AXI、BRAM、割り込みデコーダ |
| `clk_out2` | 200 MHz | MIG 参照クロック |
| `clk_out3` | 100 MHz | MIG システムクロック |
| `clk_out4` | 25 MHz | Ethernet PHY (`eth_ref_clk`) |
| `ui_clk` | 約 81.25 MHz | MIG の AXI 側、SmartConnect の `aclk1` |

### リセット

- 外部 `reset` は Low アクティブ。`reset_inv_0` で反転して Clocking Wizard (High アクティブ) に供給
- `proc_sys_reset_0`: `clk_out1` に同期。CPU、GPIO、Ethernet、`rama` 用
- `proc_sys_reset_ui`: `ui_clk` に同期。SmartConnect、MIG の AXI 側用
- Clocking Wizard の `locked` は MIG の `sys_rst` に接続。`proc_sys_reset_0` の `dcm_locked` には、最後にロックする MIG の `mmcm_locked` を接続

### 割り込み

| 要因 | 内容 | 信号 |
|---|---|---|
| 0 | `trap` | レベル |
| 1, 2 | 不正命令など、不整列アクセス | picorv32 内部 |
| 3 | `rami` への書き込み | 1 サイクルのパルス |
| 4 | 未実装領域へのアクセス | 1 サイクルのパルス |
| 5 | DRAM キャリブレーション完了 | レベル、ワンショットあり |
| 8-11 | PMOD A-D の GPIO | レベル、ワンショットあり |
| 12 | Ethernet | エッジ、直結 |

picorv32 の設定は `ENABLE_IRQ=1`、`ENABLE_IRQ_TIMER=0`、`ENABLE_PCPI=0`。リセット直後はすべての割り込みがマスクされている。

## 指摘した矛盾・間違い

| 内容 | 対応 |
|---|---|
| 「ボードの標準」クロックの指定時に、ボードが未指定だった | 100 MHz と仮定。後のボード指定と一致 |
| Clocking Wizard のリセットは High アクティブ指定だが、ボードの RESET ボタンは Low アクティブ | `reset_inv` を追加 |
| マスター XDC は全行コメントで、ポート名も BD と異なる | 使う行だけ有効化し、BD の名前に変更 |
| `ramd.coe` の末尾に `;` がない | Vivado では読めたため未変更 |
| `trap` は CPU 停止を示すので、同じ CPU では割り込みとして処理できない | 指示どおり接続。機能はしない |
| `X_INTERFACE_IGNORE` は端子用の属性で、モジュール本体に付けても効果がない | 各端子にも付けた |
| 未割り当て AXI 領域へのアクセスはハングせず、SmartConnect が DECERR を返す | 対応なし。CPU からは正常終了に見える |
| ボード定義の MIG 設定が `sys_clock` 端子を直接使い、Clocking Wizard と衝突 | `src/mig.prj` を作成 |

## 作業中に起きた問題

- `glue3.v` にモジュールを追加しても Vivado が認識しなかった。ファイルをプロジェクトから外して追加し直すと解決した。ポートを変更した場合は `update_module_reference` も必要
- `apply_board_connection` が失敗したため、ボードインターフェイスは IP の設定と手動接続で対応した
- validate 時に BRAM の初期化ファイルを既定値に戻す警告 (BD 41-2180) が出るが、生成後の MIF は COE どおりだった
