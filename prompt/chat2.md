rv3/bd3 デザイン作成プロンプト集

## 注意

|概要|プロンプト|
|----|----|
|IPのRTL変更|IPIで作成したIP、picorv32/picorv32.vは変更しない。|
|ポートの属性|端子の属性はRTLに記述します。推測させない。必要であれば薄いラッパで囲む。AXI端子の属性は、Language templateを調べてください。|
|グルーモジュール|グルーロジックはモジュールにする。グルーロジックは、src/glue03.vにまとめて保存してください。|
|ツール|git、pythonは、cygwin経由で使用してください。cyginは、c:\cygwinにあります。|
|保存|BD、RTLは、プロンプト指示を実行したたびに保存してください。|

## ボードの確認
|概要|プロンプト|
|----|----|
|ボード選択|Digilent Arty A7-100Tを使います。このボードにはどのFPGAが搭載されていますか？FPGA以外にはどのようなパーツが搭載されていますか？|
|端子配置|ボードのXDCは手に入りますか？クロック、外部端子の接続情報は十分にありますか？|
|workspace|workspaceをworkspaceはC:\cygwin64\home\kikkawa\src\rossrv32にします。|

## デザインの実装

|概要|プロンプト|
|----|----|
|プロジェクト作成|vivadoのプロジェクトrv3を作成しblock design bd3を準備してください。デザインを数ステップに分けてデザインを行います。validate、動作検証はデザインが終了するまで待ってください。bdは指示毎に同じ名前で保存してください。|
|RISC-Vコア|picorv32ディレクトリが無いのであればGitHub（YosysHQ/picorv32）からcloneしてください。既にある場合はcloneしません。picorv32/picorv32.vを参照でプロジェクトに追加してください。|
|クロック|Clocking Wizardを追加し、入力はボードの標準、出力は、picorv32、AXI、BRAM用に200MHzを供給します。他のIPで独立したクロックが必要な場合はclock wizardの出力を追加してください。Clocking WizardのリセットはHighアクティブにします。Processor System Reset（proc_sys_reset_0）を追加し、lockedを受けます。clockは仮にclock wizardの200MHzで駆動します。ボードからリセットを取り込み、clock wizardとsystem resetに供給します。今後追加する他のIPは、System Resetでリセットします。外部ポートに相応しい属性を設定します。これから作成するデザインは200MHzでは動作しないと思われますが、その対処は後で行います。|
|SRAM|Block Memory GeneratorでBRAMを2つ作成します。名前はrami、ramd。どちらもStand_Aloneモード、Single Port RAM、データ 32bit、1024 word、出力レジスタなし、ENAピンありにします。ramiは読みだし専用でsrc/rami.coeで初期化し、残りは0x0000_006f（jmp PC+0）で埋めます。ramdはバイト単位の書き込み可能でsrc/ramd.coeで初期化し、残りは0x0000_0000で埋めます。|
|AXIバス|Xilinx SmartConnectを1つ追加します。CPUにつながるスレーブ側ポートを1つ、I/Oにつながるマスター側ポートを７つ用意します。|
|コア接続|CPUコアには、rami、ramdとAXIを接続します。接続方法を(1)rami、ramd、(2)AXI、(3)無効なメモリアクセス処理、(4)データコンフリクト回避、(5)端子属性処理に分けて説明します。|
|rami/d|ramiは、0x0000_0000～0x0000_0fffまで、ramdは、0xffff_f000～0xffff_ffffに割り当てます。それぞれのメモリをアドレスデーコードするモジュールを２つ作成してください。address lookaheadを使います。|
|CPUAXI|AXIには、0x8000_000から0xbfff_ffffを割り当てます。AXIへは、picorv32→picorv32_axi_adapter→picorv32_axi_connector→SmartConnectS00_AXIのと直列接続します。ここでpicorv32_axi_connectorは、属性名、端子名を変換するためのほぼassign文のみのモジュールです。AXIインターフェイスの名前はCPUAXIにします。このモジュールのRTLは、他のglueロジックとは別にsrc/picorv32_axi_connector.vに保存してください。アドレスデコードするモジュールを作成してください。|
|割り込み設定|picorv2のtrapを割り込み要因の0、ramiへの書き込みを割り込み要因の１，メモリが実装されていない領域へのアクセスを要因の2にしてください。割り込み終了通知、PCPIは使いません。picorv32の端子を適切に処理してください。|
|端子属性|Vivadoがpicorv32_axi_adapterの端子名で混乱するので、薄いラッパで多い、端子の属性をignoreにしてください。AXI接続ポートだけではなく、モジュール本体、clock、reset端子に関しても属性を設定してください。|
|rdata振り分け|AXIとBRAMのコンフリクトは次のように解決します。picorv32のlook-aheadアドレスが有効で、アドレスがBRAMの範囲になったそのサイクルでBRAMのenaをアクティブにします。BRAMのenaがアクティブだった次のサイクルは、mem_rdataにBRAMのdoutをmuxで選択し、mem_readyを返します。それ以外はpicorv32_axi_adapterからのAXI応答（マスク済み）を選択します。このmem_ready作成と、mux部分をモジュールにしてください。アドレス範囲チェックはこれまで作成した３つのアドレスデーコーダから入力してください。|
|スレーブ概要|スレーブにはethernet、DRAM、BRAMとPMODA～Dを接続します。アドレスマップとBRAMの構成、IPとpicorvとの接続に分けて説明します。|
|アドレスマップ|BRAMは、0x8000_0000～0x8000_0fffまで、PMOD A～DをそれぞれGPIOで接続します。アドレスは、A、Ｂ、Ｃ、Ｄの順序で、0x8001_0000、0x8001_1000、0x8001_2000、0x8001_3000から64kとします。ethernetは、0x9000_0000から、MIGは、0xa000からにアサインします。アサインされていない領域へのアクセスはバスがハングしますが無視。|
|AXI BRAM|AXI bram contoller経由でBRAMを接続します。BRAMの名前はrama、single port、32bitx1K word、出力レジスタ無し。src/rama.coeで初期化、残りは0x0000で埋めます。|
|IP->core|GPIOからの割り込みを割り込み要因3、4、5、6、DRAMのキャリブレーション終了を割り込み要因７、ethernetからの割り込みを割り込み要因８に設定。それ以外の割り込みは使いません。system resetに共有するslowest clockを見直し、必要であれば更新してください。|
|結果の確認|接続が必要な端子は全て接続できていますか？validateで確認してください。シミュレーションが実行できることまで確認してください。シミュレーション結果の分析は必要ありません。|
|まとめ|今回の作業をprompt/bd3.mdに保存。bd3を作成するのに必要だったプロンプトをprompt/prompt3.mdに保存。bd3.mdに保存する時点までで使用したトークン、実行時間などの使用リソースをprompt/report3.mdに保存。そのあと、Vivadoを終了し、終了確認後にVSCodeを終了。|
