"""Check the prepared resident API with real sprite assets and engine lifecycle buses."""
from pathlib import Path
import argparse
import json
import sys


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--engine', type=Path, required=True)
    parser.add_argument('--lupa-path', type=Path)
    parser.add_argument('--report', type=Path)
    args = parser.parse_args()
    if args.lupa_path:
        sys.path.insert(0, str(args.lupa_path.resolve()))
    from lupa.lua51 import LuaRuntime as Lua51
    from lupa.lua53 import LuaRuntime as Lua53
    from lupa.luajit21 import LuaRuntime as Jit
    root = Path(__file__).resolve().parents[1]
    engine = args.engine.resolve()
    test = (root / 'tests/overworld_sprites.lua').read_text(encoding='utf-8')
    results = []
    for runtime, factory in [('lua51', Lua51), ('lua53', Lua53), ('luajit21', Jit)]:
        for game in ['red', 'blue', 'yellow', 'gold', 'silver', 'crystal',
                     'ruby', 'sapphire', 'emerald', 'firered', 'leafgreen']:
            vm = factory(unpack_returned_tuples=True)
            vm.execute('package.path=' + json.dumps(engine.as_posix() + '/?.lua;') + '..package.path')
            vm.globals().arg = vm.table_from([root.as_posix(), game])
            checks = vm.execute(test)
            results.append(dict(runtime=runtime, game=game, checks=checks, status='passed'))
    report = dict(status='passed', suites=len(results), checks=sum(r['checks'] for r in results),
                  source=str(root), engine=str(engine), fixtures=results,
                  scope='Actual canonical resolver, supplied PNG dimensions, prepared full/OAM geometry, '
                        'public entry wiring, cached IO, selected-art changes and loader/dispose invalidation. '
                        'Graphics calls are recorded; native pixel/depth integration is validated separately.')
    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    print(json.dumps({k: v for k, v in report.items() if k != 'fixtures'}))


if __name__ == '__main__':
    main()
