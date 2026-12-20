1. RISC-Vコアの検討

Xilinx廉値なボードを教えてください。

Artyに実装できる無料のインストラクションをカスタマイズできるVerilog 記述のRisc-v コアを幾つか教えてください。

PicoRV32を使うことにします。このコアでLinux を実行できますか？

ベアメタル開発を行うとして、ファームをクロス開発を行うツールチェインで必要なツールは？

PicoRV のメモリモデルでリセット直後、割り込みベクタ、標準的なスタック開始点のアドレスは？

プログラムは、0x0000_0000 から開始し、データは 0xffff_ffff までの領域に置くが妥当ですか？

了解。データは例えば 0xffff_0000 から 0xffff_ffff に置き、I/O は、0x8000_0000 から0xbfff_ffff に置く仕様は妥当？

PicoRV のキャッシュ構成は？

BRAMを使い、レイテンシを小さくするためにはどのような方法がある？

コアに直接つなげるBRAM の使い方でRAMクロックを反転させる、倍速度で駆動する、２バンク構成にするなどでレイテンシーを少なくできる？

picoRVのaddress lookahead 機能を使う場合の注意点は？

mem_ready でラッチしたほうが良い？

2. デザインの実装。

BRAMを２つ作成します。それぞれシングルポート、data 32bit、1K word、BRAM コアの出力を直接使う構成にします。名前は、rami, ramd とし、rami には初期値として、rami.coe を使います。rami.coe では値が設定できない部分は、0x0000_006f ( jmp PC+0)で埋めます。ramdはramd.coe を初期値として設定できない部分は0x0000_0000 で埋めます。rami をプログラム領域として使い、picorv32 の0x0000_0000 から0x0000_0400 に接続、ramd はスタック、ヒープとして使い、picorv32 の0xffff_fc000 - 0xffff_ffff に接続。

Xilinx smartconnector を１つ作成します。構成は、CPUに繋がるスレーブ側ポート１つと、I/Oに繋がるマスター側ポートを４つ準備します。

コア部分をつぎのようにします。picorrv32.v に含まれる module picorv32 と、module picorv32_axi_adapterとxilinx のsmartconnect とに繋がるように端子名、属性を追加するための接続モジュールを  picorv32_axi_connectorを作成しその３つをシリーズに接続します。picorv のアドレスの0x8000_0000 から0xbfff_ffff までをAXI に接続。アドレスがそれ以外の場合は、mem_ready をマスクします。picorv32 への割り込みは無し。

マスタ側には、４つのGPIO を繋ぎ、それぞれ１６ビット双方向にします。

