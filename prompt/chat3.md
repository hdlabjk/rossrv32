rv3/bd3 デザイン作成プロンプト集

## 注意

|概要|プロンプト|
|----|----|
| |デザインの構成を複数プロンプトに分けて指定します。矛盾・間違いについては都度指摘してください。不足分については処理時間・トークン消費を減らすために確認する必要はありません。|
|IPのRTL変更|RISC-Vで駆動するカスタムマイクコントローラを作成します。RISC-Vコアは、picorv32 を使用します。IPIで作成したIP、picorv32/picorv32.vは変更しない。端子の属性等の追加・変更が必要な場合は、薄いラッパを追加してください。|
|ポートの属性|端子の属性はツールの推測に任せずにRTLに記述します。必要であれば薄いラッパで囲む。AXI端子の属性は、Language templateで確認してください。|
|グルーモジュール|グルーロジックはモジュールにします。グルーロジックは、src/glue3.vにまとめて保存してください。|
|ツール|git、pythonは、cygwin経由で使用してください。cyginは、c:\cygwin64にあります。|
|保存|BD、グルーロジックのRTLは、プロンプト指示を実行したたびに更新・保存してください。bd3作成用のTCLファイルは、src/bd3.tclに保存してください。|

## ボードの確認
|概要|プロンプト|
|----|----|
|ボード選択|Digilent Arty A7-100Tを使います。このボードにはどのFPGAが搭載されていますか？FPGA以外にはどのようなパーツが搭載されていますか？|
|端子配置|ボードのXDC をダウンロードしsrc/board.xdcに保存してください。クロック、外部端子の接続情報は十分にありますか？|
|workspace|workspaceをworkspaceはC:\cygwin64\home\kikkawa\src\rossrv32にします。|

## デザインの実装

|概要|プロンプト|
|----|----|
|プロジェクト|vivadoのプロジェクトrv3を作成しblock design bd3を準備してください。デザインを数ステップに分けてデザインを行います。validate、動作検証はデザインが終了するまで待ってください。|
|RISC-Vコア|picorv32ディレクトリが無いのであればGitHub（YosysHQ/picorv32）からcloneしてください。既にある場合はcloneしません。picorv32/picorv32.vを参照でプロジェクトに追加してください。|
|クロック|Clocking Wizardを追加し、入力はボードの標準、出力は、picorv32、AXI、BRAM用に200MHzを供給します。他のIPで独立したクロックが必要な場合はclock wizardの出力を追加してください。Clocking WizardのリセットはHighアクティブにします。外部ポートに相応しい属性を設定します。これから作成するデザインは200MHzでは動作しないと思われますが、その対処は後で行います。|
|リセット|Processor System Reset（proc_sys_reset_0）を追加し、lockedを受けます。clockは仮にclock wizardの200MHzで駆動します。ボードからリセットを取り込み、clock wizardとsystem resetに供給します。今後追加する他のIPは、System Resetでリセットします。外部ポートに相応しい属性を設定します。|
|SRAM|Block Memory GeneratorでBRAMをrami,ramd,ramaの3つを作成します。３つともSingle Port RAM、データ 32bit、1024 word、出力レジスタなし、ENAピンありにします。ramiは読みだし専用picorv32に直接接続、src/rami.coeで初期化し、残りは0x0000_006f（jmp PC+0）で埋めます。ramdはバイト単位の書き込み可能picorv32に直接接続、src/ramd.coeで初期化し、残りは0x0000_0000で埋めます。ramaは、AXIにBRAM contoler 経由で接続します。|
|AXIバス|Xilinx SmartConnectを1つ追加します。CPUにつながるスレーブ側ポートを1つ、I/Oにつながるマスター側ポートを７つ用意します。|
|コア接続|CPUコアには、rami、ramdとAXIを接続します。接続方法を(1)rami、ramd、(2)AXI、(3)無効なメモリアクセス処理、(4)データコンフリクト回避、(5)端子属性処理に分けて説明します。|
|rami/d|ramiは、0x0000_0000～0x0000_0fffまで、ramdは、0xffff_f000～0xffff_ffffに割り当てます。それぞれのメモリをアドレスデーコードするモジュールを２つ作成してください。address lookaheadを使います。|
|コア接続|picorv32コアにAXI経由でIPを接続します。coreからAXIへの接続方法、その時に必要な追加モジュール、IPのAXI への接続方法に分けて指示します。|
|AXIマスタ|picorv32 とAXIは、picorv32→picorv32_axi_adapter→picorv32_axi_connector→SmartConnectS00_AXIと直列接続します。picorv32_axi_connectorに関しては、次に指示します。|
|CPUAXI|picorv32の0x8000_0000から0xbfff_ffffをAXIに接続します。picorv32_axi_connectorは、属性名、端子名を変換するためのほぼassign文のみのモジュールです。AXIインターフェイスの名前はCPUAXIにアドレスのMSB側2ビットを無視し、アドレス幅を30bitにします。このモジュールのRTLは、ラッパではなく、picorv32_axi_adapterと同じ階層に置くモジュールとします。他のglueロジックとは別にsrc/picorv32_axi_connector.vに保存してください。アドレスデコードするモジュールを作成してください。rami、ramd、AXIのどれに割り振らていないアドレスへのアクセスは、次に説明するように割り込みを発生させます。同時mem_ready をHにしてアクセスを無視します。ramiへの書き込みアクセスも割り込みを発生し、mem_readyをHにします。|
|割り込み設定|割り込み信号をデコードするモジュールを作成します。picorv32のtrapを割り込み要因の0、ramiへの書き込みを割り込み要因の3，メモリが実装されていない領域へのアクセスを要因の4にしてください。割り込み終了通知、PCPIは使いません。picorv32の端子を適切に処理してください。|
|端子属性|Vivadoがpicorv32_axi_adapterの端子名で混乱するので、薄いラッパで覆い、端子の属性をignoreにしてください。AXI接続ポートだけではなく、モジュール本体、clock、reset端子に関しても属性を設定してください。|
|rdata振り分け|AXIとBRAMのコンフリクトは次のように解決します。picorv32のlook-aheadアドレスが有効で、アドレスがBRAMの範囲になったそのサイクルでBRAMのenaをアクティブにします。BRAMのenaがアクティブだった次のサイクルは、mem_rdataにBRAMのdoutをmuxで選択し、mem_readyを返します。それ以外はpicorv32_axi_adapterからのAXI応答（マスク済み）を選択します。このmem_ready作成と、mux部分をモジュールにしてください。アドレス範囲チェックはこれまで作成した３つのアドレスデーコーダから入力してください。|
|スレーブ概要|スレーブにはAXI bram contoller経由でrama、PMODA～D、ethernet、DRAMを接続します。アドレスマップ、IPとpicorvとの接続に分けて説明します。|
|アドレスマップ|ramaは、0x0000_0000～0x0000_0fffまで、PMOD A～DをそれぞれGPIOで接続します。アドレスは、A、Ｂ、Ｃ、Ｄの順序で、0x0001_0000、0x0001_1000、0x0001_2000、0x0001_3000から4kとします。ethernetは、0x1000_0000から、MIGは、0x2000_0000からにアサインします。アサインされていない領域へのアクセスはバスがハングするかもしれませんが無視します。|
|IP->core|GPIOからの割り込みを割り込み要因8、9、10、11、DRAMのキャリブレーション終了を割り込み要因5、ethernetからの割り込みを割り込み要因12に設定。それ以外の割り込みは使いません。IPからの信号がレベル性のものであればワンショットを入れます。割り込みはタイミングクリティカルではない予定なので、smartconnectのクロックと同じもので駆動。メタステーブル対策なし。先に指示した割り込み信号デコーダに追加します。system resetに供給するslowest clockを見直し、必要であれば更新してください。|
|結果の確認|接続が必要な端子は全て接続できていますか？validateで確認してください。シミュレーションが実行できることまで確認してください。シミュレーション結果の分析は必要ありません。|
|まとめ|今回の作業をprompt/bd3.mdに保存。bd3を作成するのに必要だったプロンプトをprompt/prompt3.mdに保存。bd3.mdに保存する時点までで使用したトークン、実行時間などの使用リソースをprompt/report3.mdに保存。そのあと、Vivadoを終了し、終了確認後にVSCodeを終了。|
