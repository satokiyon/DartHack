<!-- Modified by NetHackJP contributor @satokiyon; latest change date: 2026-12-22. -->
# NetHackJP : NetHack 5.0 (非公式)日本語化プロジェクト

NetHackJPは、ローグライクゲームの金字塔 [NetHack](https://www.nethack.org/)5.0 を日本語で快適にプレイできるようにすることを目的とした非公式プロジェクトです。(対象OSはWindowsとLinuxのみ)

- [NetHackガイドブック](Guidebook/Guidebook_JP.md)

## スクリーンショット
<figure>
   <figcaption>Windows GUI版 Nevanda_5.0.0_32x32タイル使用</figcaption>
   <img width="1209" height="787" alt="2026-06-14_16h55_40" src="https://github.com/user-attachments/assets/021ab227-be59-469c-8243-099f6c57c640" />
</figure>

<figure>
   <figurecaption>Windows curses版。`OPTIONS=windowtype:curses,align_message:right`指定</figurecaption>
   <img width="1283" height="588" alt="2026-06-04_20h10_10" src="https://github.com/user-attachments/assets/58e277fb-4abd-46e6-a839-d7538497a446" />
</figure>

<figure>
   <figurecaption>Windows tty版</figurecaption>   
   <img width="1058" height="607" alt="2026-06-02_05h25_26" src="https://github.com/user-attachments/assets/ab664586-d185-4a1c-b23e-6807ec676d9a" />
</figure>

<figure>
   <figurecaption>Linux X11版 デフォルトタイル使用</figurecaption>
   <img width="1282" height="891" alt="2026-09-26_13h23_52" src="https://github.com/user-attachments/assets/68a5623f-e3b9-461c-b1c7-d6313dc67773" />
</figure>

<figure>
   <figurecaption>Linux Qt版 PixelHackタイル使用</figurecaption>
   <img width="1311" height="780" alt="2026-09-26_13h13_20" src="https://github.com/user-attachments/assets/50857768-a79b-4f10-9aeb-87f458424fb5" />
</figure>
---

## Youtube
- [NetHack再生リスト](https://www.youtube.com/playlist?list=PLKBNYid2v3B8)

---

## 🎮 プレイヤー向け情報（ゲームの始め方）

さっそくダウンロードして[NetHack](https://www.nethack.org/)を日本語で遊んでみてください!

### 1. 導入手順

ゲームをプレイするには、[GitHubのReleasesページ](https://github.com/satokiyon/NetHackJP/releases) からビルド済みのZIPファイル（Windows用およびLinux用）をダウンロードしてください。

※Android版をプレイしたい場合は[Google PlayのDartHackのページ](https://play.google.com/store/apps/details?id=jp.satokiyo.darthack)からインストールしてください

※最新の開発版をプレイしたい場合はご自身でビルドする必要があります（ビルド方法は後述の「開発者向け情報」を参照してください）。

#### Windows版 NetHackJP起動手順

※参考 : [NetHack 5.0.0 Windows Port](https://nethack.org/v500/ports/download-win.html)

1. ダウンロードしたZIPファイル（`NetHackJP-5.0.1-*-windows.zip`）をすべて展開してください。
   （※ZIPファイルの中にファイルがある状態で実行ファイルを起動しないでください）

2. 必要であれば、ご自身の環境に合わせてNetHackの設定ファイルを編集してください。
   NetHackに関連するフォルダの場所と名前は、次のコマンドで確認できます。
   ```cmd
   nethack.exe --showpath
   ```
   設定は `.nethackrc` を編集してください。一度NetHackを起動すると、`nethackrc.template` からコピーされて自動作成されます。
   その後、作成された `%USERPROFILE%\NetHackJP\.nethackrc` を編集してください。

3. 次のどちらかのファイルを起動してください。
   * **`NetHack.exe`** （コンソール版）
   * **`NetHackW.exe`** （GUI版）

#### Linux版 NetHackJP起動手順

1. [GitHubのReleasesページ](https://github.com/satokiyon/NetHackJP/releases) から最新の `NetHackJP-5.0.1-*-linux.zip` をダウンロードしてください。

2. ターミナルでZIPファイルを解凍し、展開されたフォルダへ移動します。
   ```bash
   unzip NetHackJP-5.0.1-*-linux.zip
   cd NetHackJP-5.0.1-*-linux
   ```

3. 必要に応じて実行権限が付与されているか確認・付与してください。
   ```bash
   chmod +x nethack nethackX11 nethackQt nethack.bin
   ```

   ※ GUI で Qt 版（Qt6）を使用する場合は、別途 `fcitx5-frontend-qt6` パッケージ（IM 入力用）と CJK フォント（`fonts-noto-cjk`）の導入を推奨します。

4. 次のいずれかのスクリプトを起動してください。
   * **`./nethack`** （コンソール版 TTY / ncurses）
   * **`./nethackX11`** （GUI版 X11 - 黒背景・白文字表示）
   * **`./nethackQt`** （GUI版 Qt6 - 日本語入力は `QT_IM_MODULE=fcitx` を自動設定）

※ GUIモード起動時に日本語や墓石の文字が白四角（豆腐文字）で表示される場合は、環境に日本語 CJK フォントパッケージを導入してください（例: `sudo apt update && sudo apt install -y fonts-noto-cjk`）。

#### Linux X11 GUI 版で fcitx5 / ibus による日本語入力を有効にするには
WSL / Linux で X11 版（`./nethackX11`）を起動し、`#名前` `#記念碑` `#虐殺` 等で日本語を入力する場合、別途 XIM（インプットメソッド）サーバの設定が必要です。

1. **fcitx5 環境**（Ubuntu / Debian 系の現行デフォルト）の場合:
   ```bash
   sudo apt install -y fcitx5 fcitx5-modules fcitx5-mozc fcitx5-frontend-gtk3
   # ~/.bashrc に追加（ログインシェルでも確実に効くよう ~/.profile にも）
   export GTK_IM_MODULE=fcitx
   export QT_IM_MODULE=fcitx
   export XMODIFIERS=@im=fcitx
   export SDL_IM_MODULE=fcitx

   # WSL (WSLg) の場合は Wayland との競合を防ぐため以下で起動:
   fcitx5 --disable=wayland,waylandim -d
   # 通常の Linux X11 の場合:
   # fcitx5 -d
   ```
2. **ibus 環境**（従来の Ubuntu）:
   ```bash
   export GTK_IM_MODULE=ibus
   export QT_IM_MODULE=ibus
   export XMODIFIERS=@im=ibus
   ibus-daemon -drx
   ```
3. X11 版を起動:
   ```bash
   XAPPLRESDIR=./playground ./playground/nethackX11
   ```
   起動直後に stderr に `XIM: connected to input method` と出れば fcitx5/ibus との接続に成功。`XIM: XOpenIM failed` と出る場合は上記環境変数やデーモンの起動状態を確認してください。

※ 起動時に `XIM: XOpenIM failed ... falling back to XLookupString (ASCII only)` と表示された場合でも、英語/ASCII の入力は動作します。fcitx5 を起動後に**新しいターミナル**で起動してください（既存ターミナルでは `~/.bashrc` が読み込まれません）。


- `.nethackrc` に設定できる各種オプションやゲーム内容に関する説明は、`Guidebook_JP.txt` ( [NetHackガイドブック](Guidebook/Guidebook_JP.md) )を参照してください。

---

### 2. 日本語入力と対応機能
Windows版およびLinux(X11)版では、ゲーム内での日本語入力・表示にネイティブ対応しています。英数字だけでなく、ひらがな・カタカナ・漢字を用いた自然な日本語入力が可能です。全角文字は自動的に適切に正規化されて処理されます。

以下の多くの場面で日本語と英語の双方が使用可能です。
* **主人公キャラの名前**（ゲーム開始時のキャラクター作成）
* **「願い（Wish）」でのアイテム指定**（防具、装飾品、武器、道具、複数個アイテム、死体・像等）
* **「虐殺（Genocide）」でのモンスター指定**（種族名、クラス記号、虐殺拒否）
* **制御された「自己変身（Polymorph）」でのモンスター指定**（種族名、クラス名、ランダム）
* **魔法のマーカーでの書き込み（Write）**（白紙の巻物・呪文書、未識別外見ラベル、call名）
* **「階層テレポート（Level Teleport）」での階層指定**（数値、移動記号、訪問済み特殊階層名、カスタム注釈）
* **宝物庫の金庫番（Guard）からの誰何に対する名乗り**（金庫番を欺く合言葉「クロイソス」等、自キャラ名）
* **アイテムやモンスターへの命名・呼称（`#name` / `#call`）**
* **地面への刻印（`#engrave`）**（魔除けの言葉「Elbereth」「エルベレス」や任意のメッセージ）
* **ダンジョン階層ごとのメモ・注釈（`#annotate`）**
* **図鑑・画面上の調査（`whatis` / `/` や `;`）**
* **持ち物や選択メニュー内のインクリメンタルフィルタ検索（`/`）**
* **ウィザードモード（デバッグ）での各種指定**（全階層テレポート、モンスター召喚、無制限の願い等）

※ 各入力シーンにおける詳細な仕様解説（願いの個数制限や階層テレポートの最新仕様など）や、日本語・英語それぞれの具体的な入力例については、**[NetHackJP 日英両対応入力ガイド](docs/input_guide_jp.md)** を参照してください。


---

### 3. タイルセット（画像）で遊ぶ
NetHack はテキスト（ASCII文字）だけでなく、美しいグラフィック（タイル）でプレイすることも可能です。

※NetHack 5.0対応のタイルセットを使用する必要があります

#### Windows版 設定手順
1. 好みのタイルセットをダウンロードし、BMP形式に変換します。
   * 参考リンク
     * [NetHackWiki Tileset 一覧](https://nethackwiki.com/wiki/Tileset)
     * [nethack-cocoa オリジナルタイルセット](https://github.com/glorat/nethack-cocoa/tree/main/win/cocoa/Resources/tiles)
     * [ZeldHack](https://lspixel.itch.io/zeldhack)
2. `.nethackrc` を開き、以下の例のように設定を追記または修正します。
   ```ini
   OPTIONS=map_mode:tiles
   OPTIONS=tile_file:Nevanda_5.0.0_v2_32x32.bmp
   OPTIONS=tile_width:32
   OPTIONS=tile_height:32
   ```
   * `tile_file`: 使用する BMP ファイル名（または絶対パス）を指定します。
   * `tile_width` / `tile_height`: タイルのピクセルサイズ（例: 32x32 なら `32`）を指定します。

##### タイル画像の配置場所
* 相対パスで指定する場合、実行ファイル（`NetHack.exe` / `NetHackW.exe`）と同じフォルダに置くのが確実です。
* サブフォルダに置く場合は `OPTIONS=tile_file:tiles/your_tiles.bmp` のように相対パスで指定できます。

#### Linux版 (X11 GUI) 設定手順
Linux版 (X11 GUI) でも、Windows版と同様に好みのタイルセット画像（XPM形式等）を `.nethackrc` で柔軟に指定できます。

1. 好みのタイルセット（XPM形式等）を用意し、実行ディレクトリ（解凍したフォルダ内）に配置します。
2. `.nethackrc` を開き、以下の例のように設定を追記または修正します。
   ```ini
   OPTIONS=windowtype:X11
   OPTIONS=map_mode:tiles
   OPTIONS=tile_file:x11tiles_32.xpm
   OPTIONS=tile_width:32
   OPTIONS=tile_height:32
   ```
   * `tile_file`: 使用するタイル画像ファイル名（またはパス）を指定します（省略時は既定の `x11tiles`）。
   * `tile_width` / `tile_height`: 1タイルのピクセルサイズ（例: 32x32 なら `32`）を指定します（省略時は画像サイズから自動判定）。
   * X11 リソース（`NetHack.ad` / `~/.Xresources` の `NetHack.tile_file`, `NetHack.tile_width`, `NetHack.tile_height`）での指定も可能です。

---

### 4. 効果音（サウンド）を鳴らす
NetHackでは、ゲーム内のメッセージに合わせてお好みの効果音（WAVファイル）を鳴らすことができます。

#### 設定手順
1. 効果音として使用したいWAVファイルを用意し、任意のフォルダ（例: `sounds`）に配置します。
2. `.nethackrc` を開き、以下の設定を追記または修正します。
   ```ini
   # 効果音ファイルが置かれているフォルダの絶対パスを指定します
   SOUNDDIR=C:\path\to\NetHackJP\sounds

   # SOUND=MESG "メッセージの正規表現" "ファイル名" 音量(0-100)
   SOUND=MESG "(ド♪)" "se_squeak_C.wav" 100
   SOUND=MESG "地雷が爆発した[!！]" "sepack/sepack_12_damage_floor.wav" 100
   SOUND=MESG "は(上|下)の階へ逃げた[!！]" "sepack/sepack_23_escape.wav" 100
   ```
   * `SOUNDDIR`: WAVファイルが格納されているベースとなるディレクトリを指定します。
   * `SOUND=MESG`: メッセージに対する効果音のマッチング設定です。
     * `"メッセージの正規表現"`: ゲーム内で表示されるメッセージ（正規表現が使用可能です）。
     * `"ファイル名"`: 再生するWAVファイル名（`SOUNDDIR` からの相対パス）。
     * `音量`: 0〜100 の数値で指定します。

---

### 5. GUIモードのレイアウトカスタマイズ (NetHackJP独自機能)
GUI版（`NetHackW.exe`）では、ステータスウィンドウやメッセージウィンドウの配置とサイズを自由にカスタマイズできます。特にステータスウィンドウを左右に配置した際、項目を縦に並べて表示する機能が追加されています。

#### 設定手順
`.nethackrc` を編集して以下のオプションを組み合わせます。

*   **ステータスウィンドウを縦並びにする**
    `OPTIONS=align_status:left` (または `right`) を指定すると、ステータス項目が縦1列に並びます。
    ※HP/最大HP、魔力/最大魔力、レベル/経験値は自動的に同じ行にグループ化され、見やすく表示されます。

*   **ウィンドウサイズを個別に指定する**
    以下の専用オプションを使用して、メッセージウィンドウとステータスウィンドウのサイズを独立して設定できます。
    *   `msw_msg_cols` / `msw_msg_rows`: メッセージウィンドウの幅（列）/ 高さ（行）
    *   `msw_stat_cols` / `msw_stat_rows`: ステータスウィンドウの幅（列）/ 高さ（行）
    ※従来の `term_cols` / `term_rows` も使用可能ですが、複数のウィンドウで異なる値を設定したい場合は上記の専用オプションを使用してください。

#### 設定例
```ini
# メッセージウィンドウを上側に6行分で表示
OPTIONS=align_message:top,msw_msg_rows:6

# ステータスを右側に幅15文字分で表示（縦並び）
OPTIONS=align_status:right,msw_stat_cols:15
```

設定例が `.nethackrc`（または `nethackrc.CUI`、`nethackrc.GUI`）に記載されていますので、そちらも参考にしてください。その他の詳細なオプション等については `Guidebook_JP.txt` ( [NetHackガイドブック](Guidebook/Guidebook_JP.md) )を参照してください。

----

### 6. セーブデータ一覧画面の表示とロード(NetHackJP独自機能)
ゲーム起動時に、セーブファイルが存在すればファイル一覧を表示し、その中から選択してゲームを再開できます。

名前を入力する際に空入力(Enterを押すだけなど)を10回繰り返すと、セーブファイル一覧が表示されます。

また、セーブデータから職業、種別、性別、属性を読み取るようにしました。オリジナルでは名前だけしか読めない場合があったのを暫定処置的に修正しています。なお、オリジナルがこの処理を変更・修正されればそれに追従する予定です。詳細は[DEVELOPMENT.md](DEVELOPMENT.md)に記載しています。

---

## 💖 プロジェクトの支援について

このプロジェクトは個人によって開発・保守されています。
もし本プロジェクトが気に入ったり、今後の継続的な開発を応援したいと感じていただけた場合は、
任意の支援(チップ)をいただけると大変励みになります。

[![Sponsor satokiyon](https://img.shields.io/badge/Sponsor-satokiyon-EA4AAA?style=flat-square&logo=github-sponsors&logoColor=white)](https://github.com/sponsors/satokiyon)

※開発活動への支援は上記のボタンや本リポジトリの「Sponsor」ボタンから行えます。


---

## 🛠️ 開発者向け情報 / 翻訳方針 / リポジトリ運用
開発者ビルドの手順、オブジェクト名ローカライズ方針、翻訳時のポイントやGit運用メモなどの開発者向けの情報は、[DEVELOPMENT.md](DEVELOPMENT.md) を参照してください。

---

## ⚖️ ライセンス
本リポジトリは、オリジナルの NetHack 同様、NetHack General Public License に準じます。
ライセンスに関する詳細な情報は以下を参照してください。

* ライセンス本文: [dat/license](dat/license)
* サブモジュール等の第三者コンポーネント: [THIRD_PARTY_NOTICES](THIRD_PARTY_NOTICES)

---

## 他の翻訳プロジェクト
* [JNetHack](https://github.com/jnethack): 言わずと知れたNetHack日本語版の偉大なる総本山
* [NetHack-wasm-webUI](https://github.com/e3sh/Nethack-wasm-webUI): ブラウザでプレイできる。日本語はリアルタイムに翻訳(辞書変換)して表示している。
* [NetHack-brass](https://github.com/youkan700/NetHack-brass): 3.4.3ベースを日本語化してさらにいろいろ改造したもの
* [NetHack-cn](https://nethack-cn.github.io/): NetHack中国語版
* [nethack-ru](https://github.com/Skadga/nethack-ru): NetHackロシア語版
* [Nethack500_Lubuntu2604](https://github.com/HackTechDev/Nethack500_Lubuntu2604): NetHackフランス語版
* [HanNetHack](https://github.com/timfr09/HanNetHack): NetHack韓国語版
* [NetHack-FA](https://github.com/Ahuracode/NetHack-FA): NetHackペルシャ語版
  * [NetHack-FA-Android](https://github.com/Ahuracode/NetHack-FA-Android): NetHackペルシャ語のAndroidポート
* [変愚蛮怒HD](https://higesho.github.io/): NetHack/NetHackJPを3D表示でプレイできる。他にも 変愚蛮怒・短愚蛮怒・幻想蛮怒・TOband・Sil-Q・FroxComposband・Angband・Umoria・Rogue 3.6・Rogue 5.4・RogueClone2・Dungeon Crawl Stone Soupがプレイできる。( [github](https://github.com/higesho/hengband-hd2d))
* [Rogue_5.4.5_JEC](https://github.com/leopard-gecko/rogue_5.4.5_jec): Rogue 5.4.5 日本語対応(NetHackではないが記載)
* [DartHack](https://github.com/satokiyon/DartHack): Android向け日本語アプリ
* …他にも見つけたら追記する

----

## NetHack攻略情報
* [hackaholic](https://nethack.go5.jp/): 通称「墓堀」
* [NetHack Wiki](https://nethackwiki.com/wiki/Main_Page)
* [NetHack Spoilers](https://davidbau.github.io/nethack-companion/spoilers/)
* [NetHack Spoilers日本語訳](https://satokiyon.github.io/nethack-companion-jp/spoilers/index.jp.html)
* ...他にも見つけたら追記する
----

## NetHack派生プロジェクト
* [NetHack学習環境(NLE)](https://github.com/NetHack-LE/nle): NetHackを強化学習対象とするためのインターフェース
* [nethack-mcp](https://github.com/NiJingzhe/nethack-mcp): 生成AIがNetHackをプレイするためのMCPサーバ
* [BALROG](https://balrogai.com/): LLMとVLMの長期タスクの性能をNetHackでベンチマークするプロジェクト
* [NetHackers](https://nethackers.dunnolab.ai/): NetHack 3.6.6を昇天できるボットを作ろうというプロジェクト
* …他にも見つけたら追記する

## その他の面白そうなNetHack
* [NetHack-3D](https://github.com/JamesIV4/nethack-3d): リッチなUIの2D/3Dだけでなく1人称視点でもNetHackが遊べる。VRデバイス(Meta Quest)でも遊べる。
* [VoxHack](https://github.com/MrEveryDay98/VoxHack): マインクラフト風のボクセルワールドを探検するような感覚でNetHackが遊べる。
* [NetHack Tiles Client](https://github.com/statico/nethack-tiles-client): 公開サーバやローカルサーバにssh接続してタイルセットでNetHackを遊べるクライアント。
* [Super-duper NetHack](https://store.steampowered.com/app/5716070/Superduper_NetHack/): 視界の範囲はリッチな3D表示、視界の外はアスキー表示という見た目がかっこいいNetHack
* [NethackModern](https://github.com/TheMetabee/NethackModern): 視覚効果などを追加したリッチな見た目のNetHack
* [NetHack Animated](https://ishmokin.itch.io/nethack-animated-mystery-dungeon-style): ゲームコントローラをつかって不思議のダンジョン風に操作できるNetHack

----

NetHack 5.0 の詳細については、[README](README) または [README.JP](README.JP) を参照してください。

