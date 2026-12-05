"""Regenerate the two portable Codex Appearance import strings."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
for variant, surface, ink, accent, add, remove, skill, code, contrast in [
    ('light', '#F4F3EB', '#233C3A', '#176D64', '#27745A', '#AE5144', '#6E5E91', 'one', 54),
    ('dark', '#16282C', '#D9E5DF', '#85CBB4', '#81C79A', '#E99D89', '#C4AFE1', 'og', 58),
]:
    theme = dict(surface=surface, ink=ink, accent=accent, accentSource='custom', contrast=contrast,
                 opaqueWindows=True, fonts=dict(ui='-apple-system, BlinkMacSystemFont, "PingFang SC", sans-serif',
                 content='-apple-system, BlinkMacSystemFont, "PingFang SC", sans-serif'),
                 semanticColors=dict(diffAdded=add, diffRemoved=remove, skill=skill))
    share = dict(variant=variant, theme=theme, codeThemeId=code)
    (ROOT / 'themes' / f'{variant}.txt').write_text('codex-theme-v1:' + json.dumps(share, ensure_ascii=False, separators=(',', ':')) + '\n')
