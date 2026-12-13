"""Create a per-route Markdown report from two expanded Flutter test logs."""
import re
import sys
from pathlib import Path

def results(path):
    log = Path(path).read_text()
    if "All tests passed!" not in log or re.search(r'^FAIL ',log,re.M):
        raise SystemExit(f"Check failure in {path}")
    return dict(re.findall(r'^PASS (\S+) (.*)$', log, re.M))

android, ios = map(results, sys.argv[1:3])
extra = []
for index, log in enumerate(sys.argv[3:]):
    if index >= 2:
        raise SystemExit('Expected full Android and iPad logs followed by optional Android and iPad reruns')
    selected = results(log)
    if not selected:
        raise SystemExit(f'Empty rerun {log}')
    (android, ios)[index].update(selected)
    extra.append(('Pixel 5a', 'iPad Pro')[index] + ' で再検証した画面は ' + '、'.join(f'`{route}`' for route in selected) + ' です。')

ids = re.findall(r"""['"]([^'"]+)['"]\s*:""", Path("lib/catalog.dart").read_text())
if not ids or set(ids) != android.keys() or set(ids) != ios.keys():
    raise SystemExit("The test logs must cover every catalog route")

def cell(status):
    if not status: return "成功"
    return "成功 · " + status.replace("|", "／")

print("""# MapLibre 実機テスト

各画面の自動テストが終了した時点の表示・状態を記録しました。画面によっては初期データとレイヤーの検証のみです。件数の違いには、画面寸法による表示範囲の違いが含まれます。背景地図にはオンラインスタイルを使用しました。

[実行コード](integration_test/catalog_test.dart) と [実装の相違点](README.md#android-版との相違点) も参照してください。画面ごとの「成功」は自動テストで検証した範囲を示します。

| 画面 ID | Pixel 5a | iPad Pro 11 インチ |
| --- | --- | --- |""")
for route in ids:
    if route == "gbif-japan":
        for logs in (android, ios):
            if not logs[route]:
                logs[route] = "プロキシ未設定時の案内と集計指標の切り替え"
    print(f"| `{route}` | {cell(android[route])} | {cell(ios[route])} |")

for note in extra:
    print('\n' + note)
