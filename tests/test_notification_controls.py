"""Isolated checks for the den-den-mushi control helpers.

busctl, the den-den-mushi CLI, and the notification/shell helpers are stubs on
a private PATH and HOME, so nothing reaches the real session bus or desktop.
"""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

REPO = Path(__file__).resolve().parents[1]

BUSCTL = '''#!/bin/bash
printf '%s\\n' "$*" >>"$MOCK_LOG"
if [[ $* == *" NameHasOwner "* ]]; then
  [[ ${MOCK_NEW_NAME:-0} == 1 ]] && echo "b true" || echo "b false"
  exit 0
fi
if [[ $4 == "$MOCK_FAIL_DEST" ]]; then
  echo "Call failed: mock failure" >&2
  exit 1
fi
echo '{"type":"s","data":["{}"]}'
'''

DDM = '''#!/bin/bash
if [[ ${MOCK_DND_EXIT:-0} != 0 ]]; then
  exit "$MOCK_DND_EXIT"
fi
printf '%s\\n' "${MOCK_DND_STATE-off}"
'''

RECORD = '''#!/bin/bash
printf '%s %s\\n' "$(basename "$0")" "$*" >>"$MOCK_LOG"
'''


class NotificationControlTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix='r2d2-notify-')
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.home = self.root / 'home'
        self.mocks = self.root / 'mocks'
        self.home.mkdir()
        self.mocks.mkdir()
        self.log = self.root / 'log'
        self.log.touch()
        for name, body in (('busctl', BUSCTL), ('r2-d2-notification-send', RECORD),
                           ('r2-d2-shell', RECORD)):
            self.write_mock(self.mocks / name, body)

    def write_mock(self, path, body):
        path.write_text(body)
        path.chmod(0o755)

    def run_script(self, name, *args, **mock_env):
        env = dict(os.environ, HOME=str(self.home), MOCK_LOG=str(self.log),
                   PATH=f'{self.mocks}:/usr/bin:/bin', **mock_env)
        return subprocess.run(['bash', str(REPO / 'bin' / name), *args],
                              env=env, text=True, capture_output=True, timeout=15)

    def calls(self):
        return self.log.read_text().splitlines()

    def destinations(self):
        return [line.split()[3] for line in self.calls()
                if ' NameHasOwner ' not in f' {line} ' and line.startswith('--user')]

    def test_settings_use_new_bus_name_when_owned(self):
        result = self.run_script('r2-d2-notification-settings', 'get', MOCK_NEW_NAME='1')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.destinations(), ['com.skyguy.DenDenMushi'])

    def test_settings_fall_back_to_notifications_name_for_older_daemon(self):
        result = self.run_script('r2-d2-notification-settings', 'dnd', 'on', MOCK_NEW_NAME='0')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.destinations(), ['org.freedesktop.Notifications'])

    def test_settings_do_not_retry_old_name_when_new_name_fails(self):
        result = self.run_script('r2-d2-notification-settings', 'get', MOCK_NEW_NAME='1',
                                 MOCK_FAIL_DEST='com.skyguy.DenDenMushi')
        self.assertEqual(result.returncode, 1)
        self.assertEqual(result.stdout.strip(), 'unavailable')
        self.assertEqual(self.destinations(), ['com.skyguy.DenDenMushi'])

    def install_daemon(self):
        local_bin = self.home / '.local/bin'
        local_bin.mkdir(parents=True)
        self.write_mock(local_bin / 'den-den-mushi', DDM)

    def toasts(self):
        return [line for line in self.calls() if line.startswith('r2-d2-notification-send ')]

    def test_toggle_reports_silenced_and_enabled(self):
        self.install_daemon()
        for state, word in (('on', 'Silenced'), ('off', 'Enabled')):
            with self.subTest(state=state):
                self.log.write_text('')
                result = self.run_script('r2-d2-toggle-notification-silencing', MOCK_DND_STATE=state)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(len(self.toasts()), 1)
                self.assertIn(word, self.toasts()[0])

    def test_toggle_failure_exits_nonzero_without_enabled_toast(self):
        self.install_daemon()
        result = self.run_script('r2-d2-toggle-notification-silencing', MOCK_DND_EXIT='1')
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('failed', result.stderr)
        self.assertFalse(any('Enabled' in line or 'Silenced' in line for line in self.toasts()))
        self.assertFalse(any(line.startswith('r2-d2-shell ') for line in self.calls()))

    def test_toggle_missing_daemon_exits_nonzero_without_enabled_toast(self):
        result = self.run_script('r2-d2-toggle-notification-silencing')
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('not installed', result.stderr)
        self.assertFalse(any('Enabled' in line or 'Silenced' in line for line in self.toasts()))

    def test_toggle_unexpected_state_exits_nonzero(self):
        self.install_daemon()
        result = self.run_script('r2-d2-toggle-notification-silencing', MOCK_DND_STATE='')
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse(any('Enabled' in line or 'Silenced' in line for line in self.toasts()))


class StylesheetSyncTests(unittest.TestCase):
    def test_fallback_stylesheet_matches_template_rules(self):
        import re
        template = (REPO / 'config/theme/templates/den-den-mushi.css').read_text()
        fallback = (REPO / 'config/den-den-mushi/style.css').read_text()
        rendered = re.sub(r'\{\{colors\.(\w+)\.default\.hex\}\}',
                          lambda m: re.search(r'@define-color ' + m.group(1) + r' (#[0-9a-f]{6});',
                                              fallback).group(1),
                          template)
        self.assertEqual(fallback, rendered)
        for rule in ('.card.low .edge', ':focus-visible', 'margin: -5px -6px',
                     '.actions flowboxchild', '.history-card.dismissed .title', '.no-motion *'):
            self.assertIn(rule, fallback)


if __name__ == '__main__':
    unittest.main()
