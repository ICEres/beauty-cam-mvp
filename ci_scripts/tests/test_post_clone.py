import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "ci_scripts/ci_post_clone.sh"


class PostCloneTests(unittest.TestCase):
    def test_installs_tools_and_bootstraps_workspace(self):
        self.assertEqual(
            self.run_hook(with_pods=True, installed_tools=False),
            ["brew install xcodegen", "xcodegen generate", "brew install cocoapods", "pod install"],
        )

    def test_reuses_installed_tools(self):
        self.assertEqual(
            self.run_hook(with_pods=True, installed_tools=True),
            ["xcodegen generate", "pod install"],
        )

    def test_skips_cocoapods_without_podfile(self):
        self.assertEqual(
            self.run_hook(with_pods=False, installed_tools=False),
            ["brew install xcodegen", "xcodegen generate"],
        )

    def run_hook(self, *, with_pods, installed_tools):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            checkout = root / "checkout with spaces"
            scripts = checkout / "ci_scripts"
            scripts.mkdir(parents=True)
            script = scripts / SCRIPT.name
            shutil.copy2(SCRIPT, script)
            if with_pods:
                (checkout / "Podfile").touch()

            bin_dir = root / "bin"
            bin_dir.mkdir()
            tools = root / "tools"
            tools.mkdir()
            for name in ("xcodegen", "pod"):
                tool = tools / name
                tool.write_text('#!/bin/sh\nset -eu\ntest "$PWD" = "$CHECKOUT"\n'
                                f'echo "{name} $*" >> "$CALL_LOG"\n')
                tool.chmod(0o755)
                if installed_tools:
                    (bin_dir / name).symlink_to(tool)

            brew = bin_dir / "brew"
            brew.write_text('#!/bin/sh\nset -eu\ntest "$PWD" = "$CHECKOUT"\n'
                            'echo "brew $*" >> "$CALL_LOG"\n'
                            'test "$1" = install\n'
                            'case "$2" in xcodegen) tool=xcodegen;; cocoapods) tool=pod;; esac\n'
                            '/bin/ln -s "$TOOLS/$tool" "$BIN_DIR/$tool"\n')
            brew.chmod(0o755)
            log = root / "calls"
            env = dict(os.environ, PATH=f"{bin_dir}:/usr/bin:/bin", CHECKOUT=str(checkout),
                       CALL_LOG=str(log), TOOLS=str(tools), BIN_DIR=str(bin_dir))
            subprocess.run([script], cwd=root, env=env, check=True)
            return log.read_text().splitlines()


if __name__ == "__main__":
    unittest.main()
