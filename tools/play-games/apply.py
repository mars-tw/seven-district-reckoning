"""Install Play Games in a staged Android application module, never in a preview APK."""
import argparse, json, re
from pathlib import Path

ROOT = Path(__file__).resolve().parent
GAMES = json.loads((ROOT / "games.json").read_text("utf8"))

def install(module, package, test=False):
    cfg = GAMES[package]
    ids = [cfg['board'], *cfg['achievements']]
    if not test and not (cfg['approvedConfig'] and len(ids)==4 and len(set(ids))==4
                         and all(re.fullmatch(r'[\w-]{8,}', x) for x in ids)):
        raise ValueError(f"{package}: missing verified Console configuration")
    gradle = module/'build.gradle'
    base = module/'src/main' if (module/'src/main/AndroidManifest.xml').exists() else module
    manifest = base/'AndroidManifest.xml'
    xml = manifest.read_text('utf8')
    build = gradle.read_text('utf8')
    if 'com.google.android.gms.games.APP_ID' in xml and '<!-- mars-pgs -->' not in xml:
        raise ValueError('Existing PGS manifest needs manual reconciliation')
    if '<!-- mars-pgs -->' not in xml:
        if 'xmlns:tools=' not in xml:
            xml = xml.replace('<manifest', '<manifest xmlns:tools="http://schemas.android.com/tools"', 1)
        assert '</application>' in xml
        xml = xml.replace('</application>', '''<!-- mars-pgs -->
        <meta-data android:name="com.google.android.gms.games.APP_ID" android:value="@string/mars_games_id" />
        <provider android:name="com.google.android.gms.games.provider.PlayGamesInitProvider"
            android:authorities="${applicationId}.playgamesinitprovider" tools:node="remove" />
    </application>''')
    if '// mars-pgs' not in build:
        build += """
// mars-pgs
android.sourceSets.main.java.srcDir('mars-pgs/java')
android.sourceSets.main.res.srcDir('mars-pgs/res')
dependencies {
    implementation 'com.google.android.gms:play-services-games-v2:22.1.0'
}
"""
    dest = module/'mars-pgs'
    java = dest/'java/tw/mars/pgs'
    values = dest/'res/values'
    for path in (java, values):
        path.mkdir(exist_ok=True, parents=True)
    (values/'mars_games.xml').write_text(f'<resources><string name="mars_games_id" translatable="false">{cfg["number"]}</string></resources>', 'utf8')
    config = f"""package tw.mars.pgs;
final class GameConfig {{
    static final boolean LIVE = {str(not test).lower()};
    static final String PACKAGE = "{package}";
    static final String BOARD = "{cfg['board']}";
    static final String[] AWARDS = {{{', '.join(map(json.dumps,cfg['achievements']))}}};
    static final long[] LEVELS = {{{', '.join(map(str,cfg['thresholds']))}}};
}}
"""
    (java/'GameConfig.java').write_text(config,'utf8')
    (java/'PlayHost.java').write_bytes((ROOT/'PlayHost.java').read_bytes())
    manifest.write_text(xml,'utf8')
    gradle.write_text(build,'utf8')

if __name__ == '__main__':
    cli=argparse.ArgumentParser()
    cli.add_argument('module',type=Path)
    cli.add_argument('package',choices=GAMES)
    cli.add_argument('--test',action='store_true',help='Disable SDK traffic and score submission')
    install(**vars(cli.parse_args()))

