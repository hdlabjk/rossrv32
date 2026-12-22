1. RISC-Vコアの検討

| 番号 | 質問と答え |
| ---- | ---- |
| Q1 | Xilinx廉値なボードを教えてください。|
| Digilent Cmod S7 | XC7S25-1CSGA225C（Spartan-7,17,320円〜20,033円|
| Digilent Cmod A7-35T | XC7A35T-1CPG236C（Artix-7),17,900円〜20,033円|
| Digilent Arty S7-25 | XC7S25-CSGA324（Spartan-7),23,401円〜36,030円|
| Digilent Basys 3 | XC7A35T-1CPG236C（Artix-7),29,800円〜35,100円 |
| Q2 | Digilent Cmod A7-35Tに実装できる無料のインストラクションをカスタマイズできるVerilog 記述のRisc-v コアを幾つか教えてください。|
| PicoRV32 | 単一のVerilogファイル（picorv32.v), 約1,000〜2,000 LUT）|
| VexRiscv | FPGA向けに最適化された高性能な32ビットRISC-Vコア|
| SERV | 世界最小クラスのビットシリアル方式（1ビットずつ演算）のVerilog記述RV32Iコアです。わずか数百LUT程度で実装できる|
| Q3 | PicoRV32を使うことにします。このコアでLinux を実行できますか？|
| A3 | 標準のLinuxカーネルは実行できません。|
| Q4 | ベアメタル開発を行うとして、ファームをクロス開発を行うツールチェインで必要なツールは？|
| A4 | RISC-V GNU Compiler Toolchain|
| Q5 | PicoRV のメモリモデルでリセット直後、割り込みベクタ、標準的なスタック開始点のアドレスは？|
|リセット直後（開始アドレス）|PROGADDR_RESET	32'h 0000_0000	リセット解除後に最初に命令をフェッチするアドレスです。|
|割り込みベクタ|PROGADDR_IRQ	32'h 0000_0010	割り込み発生時にジャンプするハンドラの先頭アドレスです。|
|標準的なスタック開始点|STACKADDR	32'h ffff_ffff	リセット時に x2（sp）レジスタへ自動ロードされる初期値です。|
| Q6 | プログラムは、0x0000_0000 から開始し、データは例えば 0xffff_0000 から 0xffff_ffff に置き、I/O は、0x8000_0000 から0xbfff_ffff に置く仕様は妥当？|
| A6 | はい、アドレスデコードが単純になり、非常に合理的で妥当なメモリマップです。|
| Q7 | PicoRV のキャッシュ構成は？|
| A7 | PicoRV32はキャッシュを一切搭載していません。|
| Q8 | PicoRVでレイテンシーを小さくするには？|
| mem_la_read / mem_la_write（先読み信号）の活用 | 同期RAM（BRAM）で1サイクルレイテンシー（実質ノーウェイトに近い動作）を実現できます。|
| 分散RAM（Distributed RAM / LUTRAM）の利用| 非常に小規模なデータ領域（数KB以下）であれば、0サイクルレイテンシーを実演できます。|
| Q9 | mem_la_readを使った場合mem_ready でラッチしたほうが良い？|
| A9 | はい、mem_ready はフリップフロップ（FF）で1サイクルラッチして返すのが基本かつ安全です。|


2. デザインの実装。


| 概要 | プロンプト |
| ---- | ---- |
| workspace 設定| workspace を c:\cygwin64\home\kikkawa\src\rossrv32 にします。|
| プロジェクト作成| XC7A35T-1CPG236Cを使ったデザインを作成します。vivadoのプロジェクトrv1 を作成し、block design bd0 を準備してください。数ステップに分けてデザインを行います。validate、動作検証はデザイン終了を終了するまで待ってください。bd は指示毎に同じ名前で保存してください。|
| rsic-v コアdownload | picorv32 ディレクトリが無いのであればgithub から picorv32 をclone してください。picorv32/picorv32.v をプロジェクトに追加してください。|
| クロック | clock wizard を追加し、100MHz 入力、200MHz 出力にします。clock wizard は、非同期high でリセット。system reset module を追加し、clock wizard の200MHz, locked を受けます。外部リセット信号でclock wizard, system reset をリセットします。リセットプライマリポートの属性を非同期highリセットにしてください。今後IPを追加した時には、200MHzのクロックを供給し、system reset からリセット信号を供給します。これから作成するデザインは200MHz では動作しないと思われる。その部分の対処は後で行う。 |
| SRAM | BRAMを２つ作成します。それぞれシングルポート、data 32bit、1K word、BRAM コアの出力を直接使う構成にします。名前は、rami, ramd とし、rami には初期値として、rami.coe を使います。rami.coe では値が設定できない部分は、0x0000_006f ( jmp PC+0)で埋めます。ramdはramd.coe を初期値として設定できない部分は0x0000_0000 で埋めます。rami をプログラム領域として使い、picorv32 の0x0000_0000 からはじまるよう接続、ramd はスタック、ヒープとして使い、picorv32 の0xffff_f000 - 0xffff_ffff に接続。picorv32 のaddress lookahead を使います。risc-v core <=> BRAM 部分のアドレスデコード処理をrami用、ramd用に分けてpicorv32 と BRAM の間に挟むモジュールにします。rami はread only にします。 ramiへの書き込み要求の処理は後で定義します。|
|AXIバス| Xilinx smartconnector を１つ作成します。構成は、CPUに繋がるスレーブ側ポート１つと、I/Oに繋がるマスター側ポートを5個準備します。 |
|コア接続|コア部分をつぎのようにします。picorv32.v に含まれる module picorv32 と、module picorv32_axi_adapterとxilinx のsmartconnect とに繋がるように端子名、属性を追加するための接続モジュールを  picorv32_axi_connectorを作成しその３つをシリーズに接続します。picorv のアドレスの0x8000_0000 から0xbfff_ffff までを２つのモジュールを介してAXI に接続。アドレスがそれ以外の場合は、mem_ready をマスクします。picorv32 への割り込みは後で指示します。risc-v <=> axi_adaptor 部分のアドレスデコード処理はBRAMのデコードとは独立したモジュールにします。アサインできていない部分へのアクセスは無視。data のコンフリクトは次のステップで解決します。PCPI は使いません。picorv32_axi_connectorはaddress editor で正しくAXIマスタとして認識されていますか？|
| rdata振り分け |AXIとBRAMのコンフリクトは以下のように解決。picorvのアドレスが有効で、アドレス範囲が BRAM のアドレス範囲になったそのサイクルで BRAM の ena をアクティブにする。BRAM のena がアクティブである次のサイクルは、mem_rdata はBRAM のdoutをmux で選択する。本作業で作成したrdata のコンフリクト解消mux部分を新たにmodule として作成。|
| 割り込み| trap を割り込み要因０、 rami への書き込みを割り込み要因1 とします。それ以外は使いません。割り込み終了はモニタしません。要因0は直接つなげるのでglue logic無し、要因1は、rami のアドレスデコードモジュールの信号とwre に当たるものを入力とする小さなglue logic module として定義。|
|スレーブ|スレーブには、BRAM と GPIOを接続します。詳細は次の２つのプロンプトで説明します。スレーブユニットが割り当てられていない領域へのアクセスは無視。|
|スレーブBRAM|BRAMは、シングルポート,データ32bit、1K word, src/rama.coe で初期化残りは０で初期化。アドレスは、0x8000_0000 から。|
|スレーブGPIO|GPIOを４つないでください。8bit 双方向とし、GPIOの信号はプライマリ入出力。アドレスは、0x9000_0000,0x9000_1000, 0x9000_2000, 0x9000_3000 からにします。|
| 結果の保存| BD は後で参照できるように保存されていますか？作成したpicorv32_axi_connectorをsrc/picorv32_axi_connector.v に保存、それ以外のモジュールをsrc/glue.v に保存してください。|
| 結果の確認 | 接続が必要な端子は全て接続できていますか？validate で確認してください。接続状況をテストしてください。sim が実行できることまで確認してください。sim 結果の分析は必要ありません。|
|まとめ|今回の作業をprompt/bd0.md に保存。bd0.md に保存する時点までで使用したトークン、実行時間などの使用リソースをprompt/report0.md に保存。そのあと、vivadoを終了し、修了確認後で、VSCode を終了。|

