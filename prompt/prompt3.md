# rv3 / bd3 作成プロンプト

`bd3` の作成に必要だったプロンプトを、入力した順に原文のまま記録したもの。
設定の取り消しや記録の作成など、`bd3` の内容に影響しないものは除いた。

## 1. 共通の方針

|概要|プロンプト|
|----|----|
|コアとIPの扱い|RISC-Vで駆動するカスタムマイクコントローラを作成します。RISC-Vコアは、picorv32 を使用します。IPIで作成したIP、picorv32/picorv32.vは変更しない。端子の属性等の追加・変更が必要な場合は、薄いラッパを追加してください。|
|端子の属性|端子の属性はツールの推測に任せずにRTLに記述します。必要であれば薄いラッパで囲む。AXI端子の属性は、Language templateで確認してください。|
|Vivadoの版|パスに入っている2025.2だけを調べるように。|
|グルーロジック|グルーロジックはモジュールにする。グルーロジックは、src/glue3.vにまとめて保存してください。|
|ツール|git、pythonは、cygwin経由で使用してください。cyginは、c:\cygwin64にあります。|
|自己完結|自己完結なプロンプト群を作成したいので、作業が矛盾・エラーにならない限り過去の作業の参照は不要です。|

## 2. ボード

|概要|プロンプト|
|----|----|
|ボード選択|Digilent Arty A7-100Tを使います。このボードにはどのFPGAが搭載されていますか？FPGA以外にはどのようなパーツが搭載されていますか？|
|端子配置|ボードのXDC をダウンロードしsrc/board.xdcに保存してください。クロック、外部端子の接続情報は十分にありますか？|

## 3. デザイン

|概要|プロンプト|
|----|----|
|プロジェクト|vivadoのプロジェクトrv3を作成しblock design bd3を準備してください。デザインを数ステップに分けてデザインを行います。validate、動作検証はデザインが終了するまで待ってください。|
|クロック|Clocking Wizardを追加し、入力はボードの標準、出力は、picorv32、AXI、BRAM用に200MHzを供給します。他のIPで独立したクロックが必要な場合はclock wizardの出力を追加してください。Clocking WizardのリセットはHighアクティブにします。外部ポートに相応しい属性を設定します。これから作成するデザインは200MHzでは動作しないと思われますが、その対処は後で行います。|
|リセット|Processor System Reset（proc_sys_reset_0）を追加し、lockedを受けます。clockは仮にclock wizardの200MHzで駆動します。ボードからリセットを取り込み、clock wizardとsystem resetに供給します。今後追加する他のIPは、System Resetでリセットします。外部ポートに相応しい属性を設定します。|
|BRAM|Block Memory GeneratorでBRAMをrami,ramd,ramaの3つを作成します。３つともSingle Port RAM、データ 32bit、1024 word、出力レジスタなし、ENAピンありにします。ramiは読みだし専用picorv32に直接接続、src/rami.coeで初期化し、残りは0x0000_006f（jmp PC+0）で埋めます。ramdはバイト単位の書き込み可能picorv32に直接接続、src/ramd.coeで初期化し、残りは0x0000_0000で埋めます。ramaは、AXIにBRAM contoler 経由で接続します。src/rama.coeで初期化し、残りは0x0000_0000で埋めます。|
|AXIバス|Xilinx SmartConnectを1つ追加します。CPUにつながるスレーブ側ポートを1つ、I/Oにつながるマスター側ポートを７つ用意します。|
|コア接続の概要|CPUコアには、rami、ramdとAXIを接続します。接続方法を(1)rami、ramd、(2)AXI、(3)無効なメモリアクセス処理、(4)データコンフリクト回避、(5)端子属性処理に分けて説明します。|
|rami、ramd|ramiは、0x0000_0000～0x0000_0fffまで、ramdは、0xffff_f000～0xffff_ffffに割り当てます。それぞれのメモリをアドレスデーコードするモジュールを２つ作成してください。address lookaheadを使います。|
|AXI接続の概要|picorv32コアにAXI経由でIPを接続します。coreからAXIへの接続方法、その時に必要な追加モジュール、IPのAXI への接続方法に分けて指示します。|
|AXIマスタ|picorv32 とAXIは、picorv32→picorv32_axi_adapter→picorv32_axi_connector→SmartConnectS00_AXIと直列接続します。picorv32_axi_connectorに関しては、次に指示します。|
|CPUAXIと無効アクセス|picorv32の0x8000_0000から0xbfff_ffffをAXIに接続します。picorv32_axi_connectorは、属性名、端子名を変換するためのほぼassign文のみのモジュールです。AXIインターフェイスの名前はCPUAXIにします。このモジュールのRTLは、ラッパではなく、picorv32_axi_adapterと同じ階層に置くモジュールとします。他のglueロジックとは別にsrc/picorv32_axi_connector.vに保存してください。アドレスデコードするモジュールを作成してください。rami、ramd、AXIのどれに割り振らていないアドレスへのアクセスは、次に説明するように割り込みを発生させます。同時mem_ready をHにしてアクセスを無視します。ramiへの書き込みアクセスも割り込みを発生し、mem_readyをHにします。|
|割り込みデコーダ|割り込み信号をデコードするモジュールを作成します。picorv32のtrapを割り込み要因の0、ramiへの書き込みを割り込み要因の3，メモリが実装されていない領域へのアクセスを要因の4にしてください。割り込み終了通知、PCPIは使いません。picorv32の端子を適切に処理してください。|
|アダプタの端子属性|Vivadoがpicorv32_axi_adapterの端子名で混乱するので、薄いラッパで覆い、端子の属性をignoreにしてください。AXI接続ポートだけではなく、モジュール本体、clock、reset端子に関しても属性を設定してください。|
|読み出しデータの選択|AXIとBRAMのコンフリクトは次のように解決します。picorv32のlook-aheadアドレスが有効で、アドレスがBRAMの範囲になったそのサイクルでBRAMのenaをアクティブにします。BRAMのenaがアクティブだった次のサイクルは、mem_rdataにBRAMのdoutをmuxで選択し、mem_readyを返します。それ以外はpicorv32_axi_adapterからのAXI応答（マスク済み）を選択します。このmem_ready作成と、mux部分をモジュールにしてください。アドレス範囲チェックはこれまで作成した３つのアドレスデーコーダから入力してください。|
|スレーブの概要|スレーブにはAXI bram contoller経由でrama、PMODA～D、ethernet、DRAMを接続します。アドレスマップ、IPとpicorvとの接続に分けて説明します。|
|アドレスマップ|ramaは、0x8000_0000～0x8000_0fffまで、PMOD A～DをそれぞれGPIOで接続します。アドレスは、A、Ｂ、Ｃ、Ｄの順序で、0x8001_0000、0x8001_1000、0x8001_2000、0x8001_3000から4kとします。ethernetは、0x9000_0000から、MIGは、0xa000_0000からにアサインします。アサインされていない領域へのアクセスはバスがハングするかもしれませんが無視します。|
|IPの割り込み|GPIOからの割り込みを割り込み要因8、9、10、11、DRAMのキャリブレーション終了を割り込み要因5、ethernetからの割り込みを割り込み要因12に設定。それ以外の割り込みは使いません。IPからの信号がレベル性のものであればワンショットを入れます。割り込みはタイミングクリティカルではない予定なので、smartconnectのクロックと同じもので駆動。メタステーブル対策なし。先に指示した割り込み信号デコーダに追加します。system resetに供給するslowest clockを見直し、必要であれば更新してください。|

## 4. 確認

|概要|プロンプト|
|----|----|
|validateとシミュレーション|接続が必要な端子は全て接続できていますか？validateで確認してください。シミュレーションが実行できることまで確認してください。シミュレーション結果の分析は必要ありません。|

## 5. プロンプトに追記すると再現しやすくなる点

次の点はプロンプトに記載がなく、作業中に判断して決めた。別の環境で同じ結果を得るには、追記しておくとよい。

|対象|今回の内容|
|----|----|
|リセット|ボードのリセットボタン (C2、Low有効) を使い、Clocking Wizard用に反転するモジュールをglue3.vに置く|
|aux_reset_in|未接続のため、proc_sys_resetのC_AUX_RESET_HIGHを0にする|
|rama|COEで初期化するためStand_Aloneモードにする。MASTER_TYPE不一致のCRITICAL WARNINGは許容する|
|AXI BRAM Controller|AXI4-Lite、1ポート|
|picorv32|ENABLE_IRQ=1、ENABLE_IRQ_TIMER=0。その他は初期値|
|無効アクセスの応答|mem_muxに無効アクセスのreadyも入力する。読み出し値は0|
|SmartConnectのポート|7ポートの内訳は、rama、PMOD A～D、Ethernet、DRAM|
|Ethernet|AXI EthernetLiteを使う。サイズは64KB。PHYに25MHz (eth_ref_clk) を供給する|
|DRAM|MIGの入力クロックはNo Bufferの100MHz、基準クロックは独立した200MHz。サイズは256MB|
|MIGのリセット|ui_clkで動く専用のproc_sys_resetを追加する。sys_rstにはClocking Wizardのlockedをつなぐ|
|picorv32_axi_connector.v|既存ファイルが仕様を満たしていたため、そのまま使用した。ない場合は新規に作成する|
|前提となるファイル|picorv32/picorv32.v、src/rami.coe、src/ramd.coe、src/rama.coe|
